import { assertEquals } from "jsr:@std/assert@1";
import { classify, drain, type DrainDeps, type PushMessage, type SendResult } from "./drain.ts";

const msg = (id: number, user: string, reads = 1): PushMessage => ({
  msg_id: id,
  read_ct: reads,
  message: { user_id: user, title: "t", body: "b" },
});

function fake(
  messages: PushMessage[],
  results: Record<string, SendResult | "throw">,
  tokens: Record<string, string | null>,
) {
  const calls = { removed: [] as number[], archived: [] as number[], cleared: [] as string[] };
  const deps: DrainDeps = {
    read: async () => messages,
    tokenFor: async (u) => tokens[u] ?? null,
    send: async (token) => {
      const r = results[token];
      if (r === "throw") throw new Error("network");
      return r;
    },
    clearToken: async (u, token) => {
      calls.cleared.push(`${u}:${token}`);
    },
    remove: async (ids) => {
      calls.removed.push(...ids);
    },
    archive: async (ids) => {
      calls.archived.push(...ids);
    },
    log: async () => {},
  };
  return { deps, calls };
}

Deno.test("a sent push is removed from the queue", async () => {
  const { deps, calls } = fake([msg(1, "u")], { tok: "sent" }, { u: "tok" });
  const s = await drain(deps);
  assertEquals(s.sent, 1);
  assertEquals(calls.removed, [1]);
});

Deno.test("a stale token is cleared and the push dropped", async () => {
  const { deps, calls } = fake([msg(1, "u")], { tok: "stale_token" }, { u: "tok" });
  await drain(deps);
  assertEquals(calls.cleared, ["u:tok"]);
  assertEquals(calls.removed, [1]);
});

Deno.test("a failed or thrown send stays queued for a retry", async () => {
  const { deps, calls } = fake(
    [msg(1, "u"), msg(2, "v")],
    { a: "failed", b: "throw" },
    { u: "a", v: "b" },
  );
  const s = await drain(deps);
  assertEquals(s.retried, 2);
  assertEquals(calls.removed, []);
});

Deno.test("a message read more than 5 times is archived without sending", async () => {
  const { deps, calls } = fake([msg(1, "u", 6)], { tok: "sent" }, { u: "tok" });
  const s = await drain(deps);
  assertEquals(s.archived, 1);
  assertEquals(calls.archived, [1]);
  assertEquals(calls.removed, []);
});

Deno.test("no token: nothing to send, dropped", async () => {
  const { deps, calls } = fake([msg(1, "u")], {}, {});
  const s = await drain(deps);
  assertEquals(s.dropped, 1);
  assertEquals(calls.removed, [1]);
});

Deno.test("a token that cannot be read keeps the push queued, the rest go on", async () => {
  const { deps, calls } = fake([msg(1, "u"), msg(2, "v")], { b: "sent" }, { v: "b" });
  const tokenFor = deps.tokenFor;
  deps.tokenFor = async (u) => {
    if (u === "u") throw new Error("rpc missing");
    return await tokenFor(u);
  };
  const s = await drain(deps);
  assertEquals(s.retried, 1);
  assertEquals(s.sent, 1);
  assertEquals(calls.removed, [2]);
});

Deno.test("classify maps FCM responses", () => {
  assertEquals(classify(200, "{}"), "sent");
  assertEquals(classify(404, '{"error":{"status":"NOT_FOUND"}}'), "stale_token");
  assertEquals(classify(400, '{"details":[{"errorCode":"UNREGISTERED"}]}'), "stale_token");
  assertEquals(classify(400, "The registration token is not a valid FCM registration token"), "stale_token");
  assertEquals(classify(503, "unavailable"), "failed");
  assertEquals(classify(429, "quota"), "failed");
});
