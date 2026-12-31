import { NextResponse } from "next/server";
import { createClient } from "../../../lib/supabase/server";

export async function GET() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  const { data, error } = await supabase.from("leads").select("id,contact_name,company_name,service,estimated_value,status,created_at").order("created_at", { ascending: false });
  if (error) return NextResponse.json({ error: "Could not load leads." }, { status: 500 });
  return NextResponse.json({ leads: data });
}

export async function POST(request: Request) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  const body = await request.json().catch(() => null);
  if (!body || typeof body.contact_name !== "string" || typeof body.service !== "string" || !body.contact_name.trim() || !body.service.trim()) return NextResponse.json({ error: "Contact name and service are required." }, { status: 400 });
  const { data: organizationId, error: organizationError } = await supabase.rpc("current_user_org_id");
  if (organizationError || !organizationId) return NextResponse.json({ error: "No workspace is attached to this account. Run the database schema and sign up again." }, { status: 409 });
  const { data, error } = await supabase.from("leads").insert({ organization_id: organizationId, contact_name: body.contact_name.trim(), service: body.service.trim(), estimated_value: Math.max(0, Number(body.estimated_value) || 0), status: "new" }).select().single();
  if (error) return NextResponse.json({ error: "Could not create lead." }, { status: 500 });
  return NextResponse.json({ lead: data }, { status: 201 });
}

export async function PATCH(request: Request) {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  const body = await request.json().catch(() => null);
  if (!body || typeof body.id !== "string" || !["new", "quoted", "won", "lost"].includes(body.status)) return NextResponse.json({ error: "Invalid lead update." }, { status: 400 });
  const { data, error } = await supabase.from("leads").update({ status: body.status }).eq("id", body.id).select().single();
  if (error || !data) return NextResponse.json({ error: "Could not update lead." }, { status: 404 });
  return NextResponse.json({ lead: data });
}
