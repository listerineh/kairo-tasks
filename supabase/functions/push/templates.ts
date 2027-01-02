// The words of every push, by type and language. The catalog itself lives in
// private.notification_types; templates_test.ts checks that both match.

export type Locale = "es" | "en";

export interface TemplateInput {
  /** Who did it, or null when nobody did (or their account is gone). */
  actor: string | null;
  /** The task's title, or null when it no longer exists. */
  task: string | null;
  /** How many times it happened while unread; for a reaction, how many people. */
  count: number;
  /** What was reacted to: a task, a goal, a streak or a whole day. */
  about?: string;
  /** The length of that streak. */
  days?: number;
  /** The group it is about. */
  group?: string;
}

export interface Copy {
  title: string;
  body: string;
}

type Template = (i: TemplateInput) => Copy;

const es: Record<string, Template> = {
  friend_request: ({ actor }) => ({
    title: `${actor ?? "Alguien"} quiere ser tu amigo`,
    body: "Responde cuando quieras",
  }),
  friend_accepted: ({ actor }) => ({
    title: `${actor ?? "Alguien"} aceptó tu solicitud`,
    body: "Ya pueden compartir tareas",
  }),
  nudge: ({ actor, task, count }) => ({
    title: count > 1
      ? `${actor ?? "Alguien"} te dio ${count} empujoncitos`
      : `${actor ?? "Alguien"} te dio un empujoncito`,
    body: task ?? "Una tarea",
  }),
  task_shared: ({ actor, task }) => ({
    title: `${actor ?? "Alguien"} compartió una tarea`,
    body: task ?? "Una tarea",
  }),
  task_completed: ({ actor, task }) => ({
    title: `${actor ?? "Alguien"} completó una tarea`,
    body: task ?? "Una tarea",
  }),
  task_unshared: ({ actor, task }) => ({
    title: `${actor ?? "Alguien"} dejó de compartir`,
    body: task ?? "Una tarea",
  }),
  reaction: ({ actor, task, count, about, days }) => ({
    title: count > 1
      ? `${actor ?? "Alguien"} y ${count - 1} más reaccionaron`
      : `${actor ?? "Alguien"} reaccionó`,
    body: about === "streak" && days
      ? `A tu racha de ${days} días`
      : task ?? "A lo que lograste en un día",
  }),
  group_invite: ({ actor, group }) => ({
    title: `${actor ?? "Alguien"} te invitó a un grupo`,
    body: group ?? "Responde cuando quieras",
  }),
  system: () => ({ title: "Kairo", body: "Tienes una novedad" }),
};

const en: Record<string, Template> = {
  friend_request: ({ actor }) => ({
    title: `${actor ?? "Someone"} wants to be your friend`,
    body: "Answer whenever you like",
  }),
  friend_accepted: ({ actor }) => ({
    title: `${actor ?? "Someone"} accepted your request`,
    body: "You can share tasks now",
  }),
  nudge: ({ actor, task, count }) => ({
    title: count > 1
      ? `${actor ?? "Someone"} nudged you ${count} times`
      : `${actor ?? "Someone"} nudged you`,
    body: task ?? "A task",
  }),
  task_shared: ({ actor, task }) => ({
    title: `${actor ?? "Someone"} shared a task`,
    body: task ?? "A task",
  }),
  task_completed: ({ actor, task }) => ({
    title: `${actor ?? "Someone"} completed a task`,
    body: task ?? "A task",
  }),
  task_unshared: ({ actor, task }) => ({
    title: `${actor ?? "Someone"} stopped sharing`,
    body: task ?? "A task",
  }),
  reaction: ({ actor, task, count, about, days }) => ({
    title: count > 1
      ? `${actor ?? "Someone"} and ${count - 1} more reacted`
      : `${actor ?? "Someone"} reacted`,
    body: about === "streak" && days
      ? `To your ${days}-day streak`
      : task ?? "To what you got done in a day",
  }),
  group_invite: ({ actor, group }) => ({
    title: `${actor ?? "Someone"} invited you to a group`,
    body: group ?? "Answer whenever you like",
  }),
  system: () => ({ title: "Kairo", body: "You have news" }),
};

export const templates: Record<Locale, Record<string, Template>> = { es, en };

/** What the push says; with `hidden`, nothing about who or what. */
export function render(
  type: string,
  locale: string,
  input: TemplateInput,
  hidden: boolean,
): Copy {
  const language = templates[locale === "en" ? "en" : "es"];
  // A type newer than this function still gets a sensible text.
  const template = hidden ? language.system : language[type] ?? language.system;
  return template(input);
}
