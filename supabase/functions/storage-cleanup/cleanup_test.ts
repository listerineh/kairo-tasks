import { assertEquals } from "jsr:@std/assert@1";
import { cleanup } from "./cleanup.ts";

Deno.test("removes the orphans and logs how many", async () => {
  const removed: string[][] = [];
  const logs: unknown[] = [];
  const n = await cleanup({
    orphans: async () => ["a/t/1.jpg", "a/t/1_thumb.jpg"],
    remove: async (names) => {
      removed.push(names);
    },
    log: async (_level, data) => {
      logs.push(data);
    },
  });
  assertEquals(n, 2);
  assertEquals(removed, [["a/t/1.jpg", "a/t/1_thumb.jpg"]]);
  assertEquals(logs, [{ removed: 2 }]);
});

Deno.test("does not call remove when nothing is orphaned", async () => {
  let calls = 0;
  const n = await cleanup({
    orphans: async () => [],
    remove: async () => {
      calls++;
    },
    log: async () => {},
  });
  assertEquals(n, 0);
  assertEquals(calls, 0);
});
