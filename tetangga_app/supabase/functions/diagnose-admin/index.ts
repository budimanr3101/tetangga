import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

serve(async (req: Request) => {
  const corsHeaders = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Content-Type": "application/json",
  };

  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const body = await req.json();
    const action = body.action || "diagnose";

    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
      { auth: { autoRefreshToken: false, persistSession: false } }
    );

    if (action === "assign_role") {
      const { user_id, tenant_id, role_name } = body;
      const { data, error } = await supabaseAdmin
        .from("user_roles")
        .upsert({ user_id, tenant_id, role_name }, { onConflict: "user_id,tenant_id,role_name" })
        .select();
      return new Response(
        JSON.stringify({ success: !error, data, error: error?.message }),
        { status: 200, headers: corsHeaders }
      );
    }

    if (action === "check_rls") {
      // Simulate what a user sees by signing in as them
      const email = body.email;
      const password = body.password;
      
      const userClient = createClient(
        Deno.env.get("SUPABASE_URL") ?? "",
        Deno.env.get("SUPABASE_ANON_KEY") ?? "",
      );

      const { data: authData, error: authError } = await userClient.auth.signInWithPassword({
        email, password
      });

      if (authError) {
        return new Response(
          JSON.stringify({ error: `Auth failed: ${authError.message}` }),
          { status: 400, headers: corsHeaders }
        );
      }

      // Now query as this user (RLS enforced)
      const tenantId = body.tenant_id || "a0000000-0000-0000-0000-000000000001";
      
      const { data: profiles, error: profilesErr } = await userClient
        .from("profiles")
        .select("id, display_name, phone, tenant_id, status")
        .eq("tenant_id", tenantId);

      const { data: roles, error: rolesErr } = await userClient
        .from("user_roles")
        .select("user_id, role_name, tenant_id")
        .eq("tenant_id", tenantId);

      // Also check what get_tenant_id() would return for this user
      const { data: rpcResult } = await userClient.rpc("get_tenant_id");

      await userClient.auth.signOut();

      return new Response(
        JSON.stringify({
          user_id: authData.user?.id,
          jwt_tenant_id: authData.user?.app_metadata?.tenant_id || null,
          get_tenant_id_result: rpcResult,
          profiles_visible: profiles?.length ?? 0,
          profiles,
          profiles_error: profilesErr?.message,
          roles_visible: roles?.length ?? 0,
          roles,
          roles_error: rolesErr?.message,
        }, null, 2),
        { status: 200, headers: corsHeaders }
      );
    }

    // Default diagnose
    const tenantId = body.tenant_id || "a0000000-0000-0000-0000-000000000001";
    const { data: profiles } = await supabaseAdmin
      .from("profiles").select("id, tenant_id, display_name, phone, status").eq("tenant_id", tenantId);
    const { data: roles } = await supabaseAdmin
      .from("user_roles").select("user_id, tenant_id, role_name").eq("tenant_id", tenantId);
    return new Response(
      JSON.stringify({ profiles, roles }, null, 2),
      { status: 200, headers: corsHeaders }
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), { status: 500, headers: corsHeaders });
  }
});
