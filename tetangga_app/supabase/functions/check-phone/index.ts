import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface CheckPhoneRequest {
  phone: string;
  tenant_id?: string; // Optional — if omitted, searches across all tenants
}

/**
 * Supabase Edge Function: check-phone
 *
 * Checks the status of a phone number for the login flow.
 * Returns one of:
 * - "unclaimed": Phone is pre-registered but not yet claimed (show Set Password screen)
 * - "needs_reset": Phone has a profile with has_claimed=false (show Set Password screen)
 * - "active": Phone has an active account (show Login screen)
 * - "not_found": Phone not registered (show "Hubungi admin" message)
 *
 * Request body:
 * - phone (required): Phone number to check
 * - tenant_id (optional): Tenant context. If omitted, searches all tenants by phone.
 *
 * Response always includes `tenant_id` when a match is found, so the client
 * can use it for subsequent calls (claim-account, login).
 */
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
    if (req.method !== "POST") {
      return new Response(
        JSON.stringify({ error: "Method not allowed" }),
        { status: 405, headers: corsHeaders }
      );
    }

    const body = (await req.json()) as CheckPhoneRequest;
    const { phone, tenant_id } = body;

    if (!phone) {
      return new Response(
        JSON.stringify({ error: "Missing required field: phone" }),
        { status: 400, headers: corsHeaders }
      );
    }

    // Normalize phone
    let normalizedPhone = phone.replace(/[\s\-\(\)]/g, "");
    if (normalizedPhone.startsWith("+62")) {
      normalizedPhone = "0" + normalizedPhone.slice(3);
    } else if (normalizedPhone.startsWith("62")) {
      normalizedPhone = "0" + normalizedPhone.slice(2);
    }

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

    // Build query for profiles — with or without tenant_id filter
    let profileQuery = supabaseAdmin
      .from("profiles")
      .select("id, tenant_id, display_name, unit_label, has_claimed")
      .eq("phone", normalizedPhone);

    if (tenant_id) {
      profileQuery = profileQuery.eq("tenant_id", tenant_id);
    }

    const { data: profile } = await profileQuery.maybeSingle();

    if (profile) {
      // Get the auth user's actual email
      const { data: authData } = await supabaseAdmin.auth.admin.getUserById(profile.id);
      const userEmail = authData?.user?.email ?? null;

      if (profile.has_claimed === false) {
        return new Response(
          JSON.stringify({
            status: "needs_reset",
            tenant_id: profile.tenant_id,
            display_name: profile.display_name,
            unit_label: profile.unit_label,
            email: userEmail,
          }),
          { status: 200, headers: corsHeaders }
        );
      }
      return new Response(
        JSON.stringify({
          status: "active",
          tenant_id: profile.tenant_id,
          display_name: profile.display_name,
          unit_label: profile.unit_label,
          email: userEmail,
        }),
        { status: 200, headers: corsHeaders }
      );
    }

    // Build query for pre-registered residents
    let preRegQuery = supabaseAdmin
      .from("pre_registered_residents")
      .select("id, tenant_id, display_name, unit_label")
      .eq("phone", normalizedPhone)
      .eq("has_claimed", false);

    if (tenant_id) {
      preRegQuery = preRegQuery.eq("tenant_id", tenant_id);
    }

    const { data: preReg } = await preRegQuery.maybeSingle();

    if (preReg) {
      return new Response(
        JSON.stringify({
          status: "unclaimed",
          tenant_id: preReg.tenant_id,
          display_name: preReg.display_name,
          unit_label: preReg.unit_label,
        }),
        { status: 200, headers: corsHeaders }
      );
    }

    // Not found
    return new Response(
      JSON.stringify({
        status: "not_found",
      }),
      { status: 200, headers: corsHeaders }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: "Internal server error", details: String(err) }),
      { status: 500, headers: corsHeaders }
    );
  }
});
