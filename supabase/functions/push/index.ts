import { createClient } from "npm:@supabase/supabase-js@2";
import { GoogleAuth } from "npm:google-auth-library@9";
import { classify, drain, type PushItem } from "./drain.ts";

// Drains the `push` queue: sends each notification to every device of the
// person in its language, removes the sent ones, clears stale tokens, and
// leaves failures for a later retry. Called by
// the kairo-push-drain cron job with the internal key.

const json = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

const serviceAccount = JSON.parse(Deno.env.get("FCM_SERVICE_ACCOUNT") ?? "{}");
const auth = new GoogleAuth({
  credentials: serviceAccount,
  scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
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
  const accessToken = (await (await auth.getClient()).getAccessToken()).token;
  if (!accessToken) return json(500, { error: "No FCM access token" });

  const summary = await drain({
    read: async () => {
      const { data, error } = await admin.rpc("push_batch", { p_qty: 50, p_vt: 60 });
      if (error) throw error;
      return (data ?? []) as PushItem[];
    },
    send: async (message) => {
      const res = await fetch(
        `https://fcm.googleapis.com/v1/projects/${serviceAccount.project_id}/messages:send`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({ message }),
        },
      );
      return classify(res.status, await res.text());
    },
    clearToken: async (token) => {
      await admin.rpc("push_clear_token", { p_token: token });
    },
    retryFor: async (id, deviceIds) => {
      await admin.rpc("push_retry", { p_id: id, p_device_ids: deviceIds });
    },
    remove: async (ids) => {
      await admin.rpc("push_delete", { p_ids: ids });
    },
    archive: async (ids) => {
      await admin.rpc("push_archive", { p_ids: ids });
    },
    log: async (level, data) => {
      await admin.from("logs").insert({
        level,
        message: "push.drain",
        data,
        device_os: "server",
        app_version: "supabase",
      });
    },
  });

  return json(200, { ...summary });
});
