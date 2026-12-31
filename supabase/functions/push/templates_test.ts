import { assert, assertEquals } from "jsr:@std/assert@1";
import { render, templates } from "./templates.ts";

// The types that push, read from the migration that defines the catalog.
const sql = Deno.readTextFileSync(
  new URL("../../migrations/20261230000004_notifications.sql", import.meta.url),
);
const pushed = [...sql.matchAll(/^ {2}\('(\w+)', '\w+', true\)/gm)].map((m) => m[1]);

Deno.test("every type that pushes has a text in both languages", () => {
  assert(pushed.length >= 7);
  for (const locale of ["es", "en"] as const) {
    assertEquals(Object.keys(templates[locale]).sort(), [...pushed].sort());
  }
});

Deno.test("no text breaks when the person or the task is gone", () => {
  for (const type of pushed) {
    for (const locale of ["es", "en"]) {
      const { title, body } = render(type, locale, { actor: null, task: null, count: 1 }, false);
      assert(title.length > 0 && body.length > 0);
      assertEquals(`${title}${body}`.includes("null"), false);
    }
  }
});

Deno.test("an unknown type and language still say something", () => {
  assertEquals(
    render("from_the_future", "fr", { actor: null, task: null, count: 1 }, false).title,
    "Kairo",
  );
});
