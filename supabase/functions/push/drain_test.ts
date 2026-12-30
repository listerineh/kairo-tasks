import { assertEquals } from "jsr:@std/assert@1";
import {
  buildMessage,
  classify,
  type Device,
  drain,
  type DrainDeps,
  type PushItem,
  type PushNotification,
  type SendResult,
} from "./drain.ts";

const nudge: PushNotification = {
  id: "n1",
  type: "nudge",
  category: "social",
  actor_id: "ana",
  actor: "Ana",
  task_id: "t1",
  data: { task_title: "Comprar café" },
  group_key: "nudge:t1",
  hide_content: false,
  unread: 3,
};
const device = (token: string, locale = "es"): Device => ({ id: `id-${token}`, token, locale });
const item = (
  id: number,
  devices: Device[],
  notification: PushNotification | null = nudge,
  reads = 1,
): PushItem => ({ msg_id: id, read_ct: reads, notification, devices });

function fake(items: PushItem[], results: Record<string, SendResult | "throw"> = {}) {
  const calls = {
    sent: [] as string[],
    removed: [] as number[],
    archived: [] as number[],
    cleared: [] as string[],
    retries: [] as [number, string[]][],
  };
  const deps: DrainDeps = {
    read: () => Promise.resolve(items),
    send: (message) => {
      const token = message.token as string;
      calls.sent.push(token);
      const r = results[token] ?? "sent";
      return r === "throw" ? Promise.reject(new Error("network")) : Promise.resolve(r);
    },
    clearToken: (token) => Promise.resolve(void calls.cleared.push(token)),
    retryFor: (id, ids) => Promise.resolve(void calls.retries.push([id, ids])),
    remove: (ids) => Promise.resolve(void calls.removed.push(...ids)),
    archive: (ids) => Promise.resolve(void calls.archived.push(...ids)),
    log: () => Promise.resolve(),
  };
  return { deps, calls };
}

Deno.test("a push reaches every device and leaves the queue", async () => {
  const { deps, calls } = fake([item(1, [device("phone"), device("tablet")])]);
  const s = await drain(deps);
  assertEquals(calls.sent, ["phone", "tablet"]);
  assertEquals(s.sent, 2);
  assertEquals(calls.removed, [1]);
});

Deno.test("a rejected token is cleared, the other device still gets it", async () => {
  const { deps, calls } = fake(
    [item(1, [device("old"), device("phone")])],
    { old: "stale_token" },
  );
  await drain(deps);
  assertEquals(calls.cleared, ["old"]);
  assertEquals(calls.removed, [1]);
});

Deno.test("a retry is only for the devices that missed it", async () => {
  const { deps, calls } = fake(
    [item(1, [device("phone"), device("tablet")])],
    { tablet: "failed" },
  );
  const s = await drain(deps);
  assertEquals(s.retried, 1);
  assertEquals(calls.retries, [[1, ["id-tablet"]]]);
  assertEquals(calls.removed, []);
});

Deno.test("when every device fails the message just stays queued", async () => {
  const { deps, calls } = fake([item(1, [device("phone")])], { phone: "throw" });
  await drain(deps);
  assertEquals(calls.retries, []);
  assertEquals(calls.removed, []);
});

Deno.test("read, turned off or without devices: dropped, not sent", async () => {
  const { deps, calls } = fake([item(1, [device("phone")], null), item(2, [])]);
  const s = await drain(deps);
  assertEquals(s.dropped, 2);
  assertEquals(calls.sent, []);
  assertEquals(calls.removed, [1, 2]);
});

Deno.test("a message read more than 5 times is archived without sending", async () => {
  const { deps, calls } = fake([item(1, [device("phone")], nudge, 6)]);
  await drain(deps);
  assertEquals(calls.archived, [1]);
  assertEquals(calls.sent, []);
});

// deno-lint-ignore no-explicit-any
const message = (n: PushNotification, locale = "es") => buildMessage(n, device("x", locale)) as any;

Deno.test("each device gets its language", () => {
  assertEquals(message(nudge).notification, {
    title: "Ana te dio un empujoncito",
    body: "Comprar café",
  });
  assertEquals(message(nudge, "en").notification.title, "Ana nudged you");
});

Deno.test("hidden content says nothing about who or what", () => {
  const m = JSON.stringify(message({ ...nudge, hide_content: true }));
  assertEquals(m.includes("Ana"), false);
  assertEquals(m.includes("café"), false);
});

Deno.test("the data carries ids, never text", () => {
  assertEquals(message(nudge).data, {
    type: "nudge",
    notification_id: "n1",
    task_id: "t1",
    actor_id: "ana",
  });
});

Deno.test("repeats replace each other, one channel per category", () => {
  const m = message(nudge);
  assertEquals(m.android.notification.tag, "nudge:t1");
  assertEquals(m.apns.headers["apns-collapse-id"], "nudge:t1");
  assertEquals(m.android.notification.channel_id, "kairo_social");
  assertEquals(m.apns.payload.aps.badge, 3);
  const uuid = crypto.randomUUID();
  const long = message({ ...nudge, group_key: `task_completed:${uuid}` });
  assertEquals(long.apns.headers["apns-collapse-id"], `task_completed:${uuid}`);
});

Deno.test("classify maps FCM responses", () => {
  assertEquals(classify(200, "{}"), "sent");
  assertEquals(classify(404, '{"error":{"status":"NOT_FOUND"}}'), "stale_token");
  assertEquals(classify(400, '{"details":[{"errorCode":"UNREGISTERED"}]}'), "stale_token");
  assertEquals(
    classify(400, "The registration token is not a valid FCM registration token"),
    "stale_token",
  );
  assertEquals(classify(503, "unavailable"), "failed");
  assertEquals(classify(429, "quota"), "failed");
});
