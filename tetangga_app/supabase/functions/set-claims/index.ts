import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

interface SetClaimsRequest {
  user_id: string;
  tenant_id: string;
}

/**
 * Supabase Edge Function: set-claims
 *
 * Updates a user's JWT app_metadata with tenant_id and roles.
 * Called after successful login/registration to enrich the JWT
 * with tenant context for RLS policies.
 *
 * Requires the SUPABASE_SERVICE_ROLE_KEY to use the Admin client.
 */
serve(async (req: Request) => {
  // Handle CORS preflight
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    if (req.method !== "POST") {
      return new Response(JSON.stringify({ error: "Method not allowed" }), {
        status: 405,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { user_id, tenant_id } = (await req.json()) as SetClaimsRequest;

    if (!user_id || !tenant_id) {
      return new Response(
        JSON.stringify({ error: "user_id and tenant_id are required" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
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

    // Fetch user's roles for this tenant
    const { data: userRoles, error: rolesError } = await supabaseAdmin
      .from("user_roles")
      .select("role_name")
      .eq("user_id", user_id)
      .eq("tenant_id", tenant_id);

    if (rolesError) {
      return new Response(
        JSON.stringify({
          error: "Failed to fetch roles",
          details: rolesError,
        }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    const roles = (userRoles ?? []).map(
      (r: { role_name: string }) => r.role_name
    );

    // Platform admins always get super_admin role injected regardless of tenant mapping
    const { data: platformAdmin } = await supabaseAdmin
      .from("platform_admins")
      .select("user_id")
      .eq("user_id", user_id)
      .maybeSingle();

    if (platformAdmin && !roles.includes("super_admin")) {
      roles.push("super_admin");
    }

    // Update user's app_metadata with tenant_id and roles
    const { error: updateError } =
      await supabaseAdmin.auth.admin.updateUserById(user_id, {
        app_metadata: {
          tenant_id: tenant_id,
          roles: roles,
        },
      });

    if (updateError) {
      return new Response(
        JSON.stringify({
          error: "Failed to update claims",
          details: updateError,
        }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    return new Response(
      JSON.stringify({
        success: true,
        tenant_id: tenant_id,
        roles: roles,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: "Internal server error", details: String(err) }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
