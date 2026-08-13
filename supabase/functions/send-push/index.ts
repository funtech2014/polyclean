// Triggered by a Supabase Database Webhook on INSERT into public.notifications.
// Mirrors the old Firebase `onNotificationCreated` Cloud Function: looks up the
// recipient's FCM tokens and pushes, honouring `skipPush`, then prunes dead tokens.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { sendFcmMulticast, ServiceAccount } from "../_shared/fcm.ts";

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const fcmServiceAccount: ServiceAccount = JSON.parse(Deno.env.get("FCM_SERVICE_ACCOUNT")!);

Deno.serve(async (req) => {
  try {
    const payload = await req.json();
    const record = payload.record;
    if (!record || record.skipPush === true) {
      return new Response("skipped", { status: 200 });
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey);
    const { data: profile, error } = await supabase
      .from("profiles")
      .select('"fcmTokens"')
      .eq("id", record.userId)
      .maybeSingle();

    if (error || !profile) {
      return new Response("no recipient", { status: 200 });
    }

    const tokens: string[] = profile.fcmTokens ?? [];
    if (tokens.length === 0) {
      return new Response("no tokens", { status: 200 });
    }

    const results = await sendFcmMulticast(fcmServiceAccount, tokens, record.title, record.body);
    const toPrune = results.filter((r) => r.shouldPrune).map((r) => r.token);
    if (toPrune.length > 0) {
      const remaining = tokens.filter((t) => !toPrune.includes(t));
      await supabase.from("profiles").update({ fcmTokens: remaining }).eq("id", record.userId);
    }

    return new Response("ok", { status: 200 });
  } catch (e) {
    console.error("send-push error", e);
    return new Response("error", { status: 500 });
  }
});
