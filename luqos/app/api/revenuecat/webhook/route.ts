import { NextResponse } from "next/server";
import { createClient as createSupabaseAdmin } from "@supabase/supabase-js";

export async function POST(request: Request) {
  const expected = process.env.REVENUECAT_WEBHOOK_AUTHORIZATION;
  const supplied = request.headers.get("authorization");
  if (!expected || supplied !== expected) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!url || !serviceKey) return NextResponse.json({ error: "Server is not configured." }, { status: 503 });
  const payload = await request.json().catch(() => null);
  const event = payload?.event;
  if (!event || typeof event.app_user_id !== "string" || !event.app_user_id.includes("-")) return NextResponse.json({ received: true, ignored: true });
  const admin = createSupabaseAdmin(url, serviceKey, { auth: { autoRefreshToken: false, persistSession: false } });
  const { data: userData, error: userError } = await admin.auth.admin.getUserById(event.app_user_id);
  if (userError || !userData.user) return NextResponse.json({ received: true, ignored: true });
  const active = String(event.type).toUpperCase() !== "EXPIRATION" && Array.isArray(event.entitlement_ids) && event.entitlement_ids.includes("luqos_pro") && (!event.expiration_at_ms || Number(event.expiration_at_ms) > Date.now());
  const { error } = await admin.from("billing_subscriptions").upsert({
    user_id: userData.user.id,
    app_user_id: event.app_user_id,
    product_id: event.product_id ?? null,
    entitlement_ids: event.entitlement_ids ?? [],
    is_active: active && (event.entitlement_ids ?? []).includes("luqos_pro"),
    expires_at: event.expiration_at_ms ? new Date(Number(event.expiration_at_ms)).toISOString() : null,
    last_event_type: event.type ?? "UNKNOWN",
    updated_at: new Date().toISOString()
  }, { onConflict: "user_id" });
  if (error) return NextResponse.json({ error: "Could not synchronize subscription." }, { status: 500 });
  return NextResponse.json({ received: true });
}
