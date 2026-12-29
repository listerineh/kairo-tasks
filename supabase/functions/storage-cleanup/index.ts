import { createClient } from "npm:@supabase/supabase-js@2";
import { cleanup } from "./cleanup.ts";

// Removes task-photos files that no task_photos row points at (a failed
// delete, an upload whose row never arrived). Called weekly by the
// kairo-orphan-photos cron job with the internal key.

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  const internalKey = Deno.env.get("FCM_INTERNAL_KEY");
  if (!internalKey || req.headers.get("x-fcm-internal-key") !== internalKey) {
    return json(401, { error: "Unauthorized" });
  }

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false } },
  );

  const log = async (level: "info" | "error", data: Record<string, unknown>) => {
    await admin.from("logs").insert({
      level,
      message: "job.orphan_photos",
      data,
      device_os: "server",
      app_version: "supabase",
    });
  };

  try {
    const removed = await cleanup({
      orphans: async () => {
        const { data, error } = await admin.rpc("orphan_task_photo_files", {
          p_limit: 1000,
        });
        if (error) throw error;
        return (data ?? []).map((r: { name: string }) => r.name);
      },
      remove: async (names) => {
        const { error } = await admin.storage.from("task-photos").remove(names);
        if (error) throw error;
      },
      log,
    });
    return json(200, { removed });
  } catch (e) {
    await log("error", { error: String(e) });
    return json(500, { error: "Cleanup failed" });
  }
});
