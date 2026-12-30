// Pure logic of storage-cleanup, so it can be tested without Supabase.

export interface CleanupDeps {
  /** Up to 1,000 orphaned file names, oldest first. */
  orphans(): Promise<string[]>;
  /** Removes files from the task-photos bucket. */
  remove(names: string[]): Promise<void>;
  log(level: "info" | "error", data: Record<string, unknown>): Promise<void>;
}

export async function cleanup(deps: CleanupDeps): Promise<number> {
  const names = await deps.orphans();
  if (names.length > 0) await deps.remove(names);
  await deps.log("info", { removed: names.length });
  return names.length;
}
