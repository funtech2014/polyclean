// Admin-callable: invoke with `supabase.functions.invoke('send-test-reminder', body: {userId})`.
// Mirrors the old Firebase `sendTestReminder` callable function. Not currently
// wired into any screen in the app (the original wasn't either) — available
// for manual testing via the Supabase CLI or dashboard.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { sendFcmMulticast, ServiceAccount } from "../_shared/fcm.ts";
import { isPointInPolygon, distanceToPolygonEdge } from "../_shared/geofence.ts";

const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const fcmServiceAccount: ServiceAccount = JSON.parse(Deno.env.get("FCM_SERVICE_ACCOUNT")!);

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });
}

Deno.serve(async (req) => {
  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return json({ success: false, message: "Authentication required." }, 401);

    // Client scoped to the caller's own JWT, used only to identify who's calling.
    const callerClient = createClient(supabaseUrl, serviceRoleKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user } } = await callerClient.auth.getUser();
    if (!user) return json({ success: false, message: "Authentication required." }, 401);

    const admin = createClient(supabaseUrl, serviceRoleKey);

    const { data: callerProfile } = await admin.from("profiles").select("role").eq("id", user.id).maybeSingle();
    if (!callerProfile || callerProfile.role !== "admin") {
      return json({ success: false, message: "Administrator permissions are required." }, 403);
    }

    const { userId: targetUserId } = await req.json();
    if (!targetUserId) {
      return json({ success: false, message: "Recipient 'userId' is required." }, 400);
    }

    const { data: targetUser } = await admin
      .from("profiles")
      .select('id, "lastLat", "lastLng", "fcmTokens"')
      .eq("id", targetUserId)
      .maybeSingle();
    if (!targetUser) {
      return json({ success: false, message: `User ${targetUserId} not found.` }, 404);
    }

    const lat = targetUser.lastLat;
    const lng = targetUser.lastLng;
    if (lat == null || lng == null) {
      return json({ success: false, message: "Target user has no recorded location." });
    }

    const { data: campuses } = await admin
      .from("campuses")
      .select('id, name, polygon, "campusBufferMetres"');

    let matchedCampusName: string | null = null;
    for (const campus of campuses ?? []) {
      const polygon = campus.polygon as { latitude: number; longitude: number }[];
      if (!polygon || polygon.length === 0) continue;
      const buffer = campus.campusBufferMetres ?? 0;
      if (isPointInPolygon(lat, lng, polygon) || distanceToPolygonEdge(lat, lng, polygon) <= buffer) {
        matchedCampusName = campus.name;
        break;
      }
    }

    if (!matchedCampusName) {
      return json({ success: false, message: `User is outside of campus bounds (Last location: ${lat}, ${lng}).` });
    }

    const tokens: string[] = targetUser.fcmTokens ?? [];
    const title = "Test Campus Clean Reminder 🌿";
    const body = `Hey! Spot some litter on campus? Let's keep ${matchedCampusName} sparkling clean!`;

    await admin.from("notifications").insert({
      id: crypto.randomUUID(),
      userId: targetUserId,
      title,
      body,
      type: "announcement",
      isRead: false,
      skipPush: true,
      createdAt: new Date().toISOString(),
    });

    if (tokens.length === 0) {
      return json({
        success: false,
        message: `User qualifies on ${matchedCampusName}, but has no registered FCM push tokens.`,
      });
    }

    const results = await sendFcmMulticast(fcmServiceAccount, tokens, title, body);
    const successCount = results.filter((r) => r.success).length;

    return json({
      success: true,
      message: `Test reminder dispatched. Successfully sent to ${successCount} of ${tokens.length} devices on ${matchedCampusName}.`,
    });
  } catch (e) {
    console.error("send-test-reminder error", e);
    return json({ success: false, message: String(e) }, 500);
  }
});
