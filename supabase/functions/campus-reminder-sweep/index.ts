// Scheduled via a Supabase Dashboard Cron Job (Database → Cron Jobs), 6x/day.
// Mirrors the old Firebase `campusReminderSweep` scheduled function.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { sendFcmMulticast, ServiceAccount } from "../_shared/fcm.ts";
import { isPointInPolygon, distanceToPolygonEdge } from "../_shared/geofence.ts";

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const fcmServiceAccount: ServiceAccount = JSON.parse(Deno.env.get("FCM_SERVICE_ACCOUNT")!);

Deno.serve(async (_req) => {
  const supabase = createClient(supabaseUrl, serviceRoleKey);

  const lagosDate = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Africa/Lagos",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(new Date());

  const { data: users, error: usersError } = await supabase
    .from("profiles")
    .select('id, "lastRemindedOn", "lastLocationAt", "lastLat", "lastLng", "fcmTokens"')
    .eq("dailyRemindersOn", true)
    .eq("isActive", true);

  if (usersError || !users || users.length === 0) {
    return new Response(JSON.stringify({ reminded: 0 }), { status: 200 });
  }

  const { data: campuses } = await supabase
    .from("campuses")
    .select('id, name, polygon, "campusBufferMetres"');
  if (!campuses || campuses.length === 0) {
    return new Response(JSON.stringify({ reminded: 0 }), { status: 200 });
  }

  const twelveHoursAgo = Date.now() - 12 * 60 * 60 * 1000;
  let reminded = 0;

  for (const user of users) {
    if (user.lastRemindedOn === lagosDate) continue;

    const lastLocationAt = user.lastLocationAt ? new Date(user.lastLocationAt).getTime() : null;
    if (!lastLocationAt || lastLocationAt < twelveHoursAgo) continue;

    const lat = user.lastLat;
    const lng = user.lastLng;
    if (lat == null || lng == null) continue;

    let matchedCampusName: string | null = null;
    for (const campus of campuses) {
      const polygon = campus.polygon as { latitude: number; longitude: number }[];
      if (!polygon || polygon.length === 0) continue;
      const buffer = campus.campusBufferMetres ?? 0;
      if (isPointInPolygon(lat, lng, polygon) || distanceToPolygonEdge(lat, lng, polygon) <= buffer) {
        matchedCampusName = campus.name;
        break;
      }
    }
    if (!matchedCampusName) continue;

    // Atomic claim so overlapping runs can't double-remind the same user.
    const { data: claimed } = await supabase.rpc("try_mark_reminded", {
      p_user_id: user.id,
      p_date_key: lagosDate,
    });
    if (!claimed) continue;

    const title = "Campus Clean Reminder 🌿";
    const body = `Hey! Spot some litter on campus? Let's keep ${matchedCampusName} sparkling clean today!`;

    await supabase.from("notifications").insert({
      id: crypto.randomUUID(),
      userId: user.id,
      title,
      body,
      type: "announcement",
      isRead: false,
      skipPush: true,
      createdAt: new Date().toISOString(),
    });

    const tokens: string[] = user.fcmTokens ?? [];
    if (tokens.length > 0) {
      const results = await sendFcmMulticast(fcmServiceAccount, tokens, title, body);
      const toPrune = results.filter((r) => r.shouldPrune).map((r) => r.token);
      if (toPrune.length > 0) {
        const remaining = tokens.filter((t) => !toPrune.includes(t));
        await supabase.from("profiles").update({ fcmTokens: remaining }).eq("id", user.id);
      }
    }

    reminded++;
  }

  return new Response(JSON.stringify({ reminded }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});
