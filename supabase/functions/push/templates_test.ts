import { assert, assertEquals } from "jsr:@std/assert@1";
import { render, templates } from "./templates.ts";

// The types that push, read from the migrations that fill the catalog.
const migrations = new URL("../../migrations/", import.meta.url);
const pushed = [...Deno.readDirSync(migrations)].flatMap(({ name }) => {
  if (!name.endsWith(".sql")) return [];
  const sql = Deno.readTextFileSync(new URL(name, migrations));
  return [...sql.matchAll(/insert into private\.notification_types[^]*?;\n/g)]
    .flatMap(([insert]) => [...insert.matchAll(/^ {2}\('(\w+)', '\w+', true\)/gm)])
    .map((m) => m[1]);
});

Deno.test("every type that pushes has a text in both languages", () => {
  assert(pushed.length >= 8);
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

Deno.test("a reaction says who, how many and to what", () => {
  const say = (input: Partial<Parameters<typeof render>[2]>, hidden = false) => {
    const { title, body } = render(
      "reaction",
      "es",
      { actor: "Ana", task: null, count: 1, ...input },
      hidden,
    );
    return `${title} · ${body}`;
  };
  assertEquals(say({ task: "Regar", about: "task" }), "Ana reaccionó · Regar");
  assertEquals(say({ task: "Regar", count: 4 }), "Ana y 3 más reaccionaron · Regar");
  assertEquals(say({ about: "streak", days: 7 }), "Ana reaccionó · A tu racha de 7 días");
  assertEquals(say({ about: "day" }), "Ana reaccionó · A lo que lograste en un día");
  assertEquals(say({ task: "Regar" }, true), "Kairo · Tienes una novedad");
});

Deno.test("an invitation says who and which group, unless it is hidden", () => {
  const input = { actor: "Ana", task: null, count: 1, group: "Casa" };
  assertEquals(render("group_invite", "es", input, false), {
    title: "Ana te invitó a un grupo",
    body: "Casa",
  });
  assertEquals(render("group_invite", "es", input, true), {
    title: "Kairo",
    body: "Tienes una novedad",
  });
});
