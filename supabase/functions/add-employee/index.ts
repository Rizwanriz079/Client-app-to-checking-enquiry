import { createClient } from "npm:@supabase/supabase-js@2";
const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (status: number, message: string) =>
  Response.json({ message }, { status, headers });
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers });
  if (req.method !== "POST") return reply(405, "POST required");
  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return reply(401, "Sign in again");
  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: { user }, error } = await caller.auth.getUser(authorization.slice(7));
    if (error || !user) return reply(401, "Sign in again");
    const grant = await caller.rpc("ashcrest_can_provision");
    if (grant.error || grant.data !== true) return reply(403, "Employee creation not authorized");
    const { login, password, role, department, name, rights } = await req.json();
    if (![login, password, name, department].every(v => typeof v === "string" && v.trim())
        || password.length < 12 || new TextEncoder().encode(password).length > 72
        || !["Employee","Manager","Admin","Sales"].includes(role)
        || !Array.isArray(rights) || !rights.every(v => typeof v === "string")) {
      return reply(400, "Check employee details and temporary password");
    }
    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    // The database trigger creates the unlinked employee in this same transaction.
    const result = await admin.auth.admin.createUser({
      email: login.trim().toLowerCase(), password, email_confirm: false,
      app_metadata: { ashcrest_invitation: { issuer: user.id, role, department, name, rights } },
    });
    if (result.error) return reply(409, "Check the email, password policy and existing staff");
    return reply(201, "Employee created");
  } catch {
    return reply(500, "Could not provision employee");
  }
});
