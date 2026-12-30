// Pure logic of the push queue drain, so it can be tested without Supabase
// or FCM (docs/specs/groups-goals/SPEC-supabase-platform.md, slice 3).

export interface PushMessage {
  msg_id: number;
  read_ct: number;
  message: {
    user_id: string;
    title: string;
    body: string;
    data?: Record<string, unknown>;
  };
}

/** What FCM said about one send. */
export type SendResult = "sent" | "stale_token" | "failed";

export interface DrainDeps {
  read(): Promise<PushMessage[]>;
  tokenFor(userId: string): Promise<string | null>;
  send(token: string, msg: PushMessage["message"]): Promise<SendResult>;
  /** Forgets `token`, unless the person has registered a newer one. */
  clearToken(userId: string, token: string): Promise<void>;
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

  for (const m of await deps.read()) {
    if (m.read_ct > maxReads) {
      dead.push(m.msg_id);
      summary.archived++;
      continue;
    }
    let result: SendResult;
    let token: string | null;
    try {
      token = await deps.tokenFor(m.message.user_id);
    } catch {
      // The token could not be read: keep the push for a retry.
      summary.retried++;
      continue;
    }
    if (!token) {
      // Nobody to send to (signed out, notifications off): nothing to retry.
      done.push(m.msg_id);
      summary.dropped++;
      continue;
    }
    try {
      result = await deps.send(token, m.message);
    } catch {
      result = "failed";
    }
    if (result === "sent") {
      done.push(m.msg_id);
      summary.sent++;
    } else if (result === "stale_token") {
      await deps.clearToken(m.message.user_id, token);
      done.push(m.msg_id);
      summary.dropped++;
    } else {
      // Left in the queue: it is visible again after its timeout.
      summary.retried++;
    }
  }

  if (done.length > 0) await deps.remove(done);
  if (dead.length > 0) {
    await deps.archive(dead);
    await deps.log("error", { archived: dead });
  }
  return summary;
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
