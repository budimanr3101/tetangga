import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface CreateUserRequest {
  email: string;
  password: string;
  tenant_id: string;
  display_name: string;
  phone: string;
  unit_label: string;
  unit_data?: Record<string, string>;
  role: string; // 'super_admin' | 'admin' | 'resident'
}

/**
 * Supabase Edge Function: create-user
 *
 * Creates a new auth user + profile + role assignment without affecting
 * the caller's session. Used by platform admin to create tenant admins.
 *
 * Requires SUPABASE_SERVICE_ROLE_KEY (admin client).
 *
 * Request body:
 * - email (required): Email for auth login
 * - password (required): Initial password
 * - tenant_id (required): Tenant to assign user to
 * - display_name (required): User's display name
 * - phone (required): Phone number
 * - unit_label (required): Unit/address label
 * - unit_data (optional): Structured unit data
 * - role (required): Role to assign
 */
serve(async (req: Request) => {
  // CORS headers
  const corsHeaders = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Content-Type": "application/json",
  };

  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    if (req.method !== "POST") {
      return new Response(
        JSON.stringify({ error: "Method not allowed" }),
        { status: 405, headers: corsHeaders }
      );
    }

    // Verify authorization (must be authenticated admin)
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: "Missing authorization header" }),
        { status: 401, headers: corsHeaders }
      );
    }

    const body = (await req.json()) as CreateUserRequest;
    const { email, password, tenant_id, display_name, phone, unit_label, unit_data, role } = body;

    // Validate required fields
    if (!email || !password || !tenant_id || !display_name || !phone || !unit_label || !role) {
      return new Response(
        JSON.stringify({ error: "Missing required fields: email, password, tenant_id, display_name, phone, unit_label, role" }),
        { status: 400, headers: corsHeaders }
      );
    }

    // Create admin client with service role key
    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
      {
        auth: {
          autoRefreshToken: false,
          persistSession: false,
        },
      }
    );

    // Verify caller is admin/platform_admin
    const token = authHeader.replace("Bearer ", "");
    const { data: { user: caller }, error: callerError } = await supabaseAdmin.auth.getUser(token);
    
    if (callerError || !caller) {
      return new Response(
        JSON.stringify({ error: "Invalid authorization token" }),
        { status: 401, headers: corsHeaders }
      );
    }

    // Check caller has admin role or is platform admin
    const { data: callerRoles } = await supabaseAdmin
      .from("user_roles")
      .select("role_name")
      .eq("user_id", caller.id);

    const { data: platformAdmin } = await supabaseAdmin
      .from("platform_admins")
      .select("id")
      .eq("user_id", caller.id)
      .maybeSingle();

    const isAdmin = callerRoles?.some(r => ["admin", "super_admin"].includes(r.role_name));
    const isPlatformAdmin = platformAdmin !== null;

    if (!isAdmin && !isPlatformAdmin) {
      return new Response(
        JSON.stringify({ error: "Insufficient permissions" }),
        { status: 403, headers: corsHeaders }
      );
    }

    // 1. Create auth user
    const { data: authData, error: authError } = await supabaseAdmin.auth.admin.createUser({
      email,
      password,
      email_confirm: true, // Skip email verification
    });

    if (authError) {
      return new Response(
        JSON.stringify({ error: "Failed to create auth user", details: authError.message }),
        { status: 400, headers: corsHeaders }
      );
    }

    const userId = authData.user.id;

    // 2. Create profile
    const { error: profileError } = await supabaseAdmin
      .from("profiles")
      .insert({
        id: userId,
        tenant_id,
        display_name,
        phone,
        unit_label,
        unit_data: unit_data ?? {},
        status: "active",
        has_claimed: true,
      });

    if (profileError) {
      // Rollback: delete auth user
      await supabaseAdmin.auth.admin.deleteUser(userId);
      return new Response(
        JSON.stringify({ error: "Failed to create profile", details: profileError.message }),
        { status: 400, headers: corsHeaders }
      );
    }

    // 3. Assign role
    const { error: roleError } = await supabaseAdmin
      .from("user_roles")
      .insert({
        user_id: userId,
        tenant_id,
        role_name: role,
      });

    if (roleError) {
      // Rollback: delete profile and auth user
      await supabaseAdmin.from("profiles").delete().eq("id", userId);
      await supabaseAdmin.auth.admin.deleteUser(userId);
      return new Response(
        JSON.stringify({ error: "Failed to assign role", details: roleError.message }),
        { status: 400, headers: corsHeaders }
      );
    }

    return new Response(
      JSON.stringify({
        success: true,
        user_id: userId,
        email,
        display_name,
        role,
      }),
      { status: 200, headers: corsHeaders }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: "Internal server error", details: String(err) }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});
