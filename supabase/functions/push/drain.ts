// Pure logic of the push queue drain, so it can be tested without Supabase
// or FCM (docs/specs/groups-goals/SPEC-notifications.md, sections 3 to 6).

import { render } from "./templates.ts";

export interface Device {
  id: string;
  token: string;
  locale: string;
}

export interface PushNotification {
  id: string;
  type: string;
  category: string;
  actor_id: string | null;
  actor: string | null;
  task_id: string | null;
  data: {
    task_title?: string;
    count?: number;
    about?: string;
    days?: number;
    group_name?: string;
  };
  group_key: string;
  hide_content: boolean;
  unread: number;
}

/** One row of `push_batch`. */
export interface PushItem {
  msg_id: number;
  read_ct: number;
  /** Null when it must not be sent any more (read, deleted, turned off). */
  notification: PushNotification | null;
  devices: Device[];
}

/** What FCM said about one send. */
export type SendResult = "sent" | "stale_token" | "failed";

export interface DrainDeps {
  read(): Promise<PushItem[]>;
  /** Sends one FCM v1 `message`. */
  send(message: Record<string, unknown>): Promise<SendResult>;
  clearToken(token: string): Promise<void>;
  /** Keeps the message queued, only for these devices. */
  retryFor(id: number, deviceIds: string[]): Promise<void>;
  remove(ids: number[]): Promise<void>;
  archive(ids: number[]): Promise<void>;
  log(level: "info" | "error", data: Record<string, unknown>): Promise<void>;
}

/** A message read more than this many times is archived. */
export const maxReads = 5;

export interface DrainSummary {
  sent: number;
  dropped: number;
  retried: number;
  archived: number;
}

export async function drain(deps: DrainDeps): Promise<DrainSummary> {
  const summary: DrainSummary = { sent: 0, dropped: 0, retried: 0, archived: 0 };
  const done: number[] = [];
  const dead: number[] = [];

  for (const item of await deps.read()) {
    if (item.read_ct > maxReads) {
      dead.push(item.msg_id);
      summary.archived++;
      continue;
    }
    const { notification, devices } = item;
    if (!notification || devices.length === 0) {
      done.push(item.msg_id);
      summary.dropped++;
      continue;
    }

    const results = await Promise.all(devices.map(async (device) => {
      try {
        return await deps.send(buildMessage(notification, device));
      } catch {
        return "failed" as const;
      }
    }));
    const missed: string[] = [];
    for (const [i, result] of results.entries()) {
      if (result === "sent") summary.sent++;
      if (result === "failed") missed.push(devices[i].id);
      if (result === "stale_token") {
        summary.dropped++;
        await deps.clearToken(devices[i].token);
      }
    }
    if (missed.length === 0) {
      done.push(item.msg_id);
    } else {
      // Left in the queue: it is visible again after its timeout.
      summary.retried++;
      if (missed.length < devices.length) await deps.retryFor(item.msg_id, missed);
    }
  }

  if (done.length > 0) await deps.remove(done);
  if (dead.length > 0) {
    await deps.archive(dead);
    await deps.log("error", { archived: dead });
  }
  return summary;
}

/** Reminders and what a person did to you are high; the rest can wait. */
const calm = new Set(["streak", "focus", "system"]);

/** The FCM v1 message for one device. The data carries ids, never text. */
export function buildMessage(
  n: PushNotification,
  device: Device,
): Record<string, unknown> {
  const { title, body } = render(n.type, device.locale, {
    actor: n.actor,
    task: n.data.task_title ?? null,
    count: n.data.count ?? 1,
    about: n.data.about,
    days: n.data.days,
    group: n.data.group_name,
  }, n.hide_content);
  const high = !calm.has(n.category);
  const data: Record<string, string> = { type: n.type, notification_id: n.id };
  if (n.task_id) data.task_id = n.task_id;
  if (n.actor_id) data.actor_id = n.actor_id;

  return {
    token: device.token,
    notification: { title, body },
    data,
    android: {
      priority: high ? "high" : "normal",
      collapse_key: n.group_key,
      notification: {
        channel_id: `kairo_${n.category}`,
        // The same tag replaces the notification instead of adding one.
        tag: n.group_key,
        sound: "default",
      },
    },
    apns: {
      headers: {
        "apns-priority": high ? "10" : "5",
        // At most 64 bytes, or APNs rejects the push.
        "apns-collapse-id": n.group_key.slice(0, 64),
      },
      payload: {
        aps: { sound: "default", badge: n.unread, "thread-id": n.category },
      },
    },
  };
}

/** Maps an FCM v1 error response to a result. */
export function classify(status: number, body: string): SendResult {
  if (status >= 200 && status < 300) return "sent";
  if (
    status === 404 || body.includes("UNREGISTERED") ||
    (status === 400 && body.includes("registration token"))
  ) {
    return "stale_token";
  }
  return "failed";
}
