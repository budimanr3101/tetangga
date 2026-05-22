import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

/**
 * Temporary utility function to reset a test account for end-to-end testing.
 * Deletes auth user, profile, user_roles, and resets pre_registered_residents.
 * 
 * DELETE THIS AFTER TESTING.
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
    const body = await req.json();
    const phone = body.phone || "08978582311";
    const tenantId = body.tenant_id || "0cae912e-2c36-4009-bcd5-3aa3b6164c54";

    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
      { auth: { autoRefreshToken: false, persistSession: false } }
    );

    const email = `${phone}@tetangga.app`;
    const results: string[] = [];

    // 1. Find and delete auth user
    const { data: usersData } = await supabaseAdmin.auth.admin.listUsers();
    const authUser = usersData?.users?.find((u: any) => u.email === email);
    
    if (authUser) {
      // Delete user_roles
      await supabaseAdmin
        .from("user_roles")
        .delete()
        .eq("user_id", authUser.id);
      results.push("Deleted user_roles");

      // Delete profile
      await supabaseAdmin
        .from("profiles")
        .delete()
        .eq("id", authUser.id);
      results.push("Deleted profile");

      // Delete auth user
      await supabaseAdmin.auth.admin.deleteUser(authUser.id);
      results.push(`Deleted auth user: ${email}`);
    } else {
      results.push("No auth user found");
    }

    // 2. Reset pre_registered_residents back to unclaimed
    const { data: updated, error: updateError } = await supabaseAdmin
      .from("pre_registered_residents")
      .update({ 
        has_claimed: false, 
        claimed_by: null,
        updated_at: new Date().toISOString() 
      })
      .eq("phone", phone)
      .eq("tenant_id", tenantId)
      .select();

    if (updateError) {
      results.push(`Error resetting pre_reg: ${updateError.message}`);
    } else if (updated && updated.length > 0) {
      results.push(`Reset pre_registered: ${updated[0].display_name}`);
    } else {
      // No existing pre_reg, create one
      const { error: insertError } = await supabaseAdmin
        .from("pre_registered_residents")
        .insert({
          tenant_id: tenantId,
          display_name: "budiman",
          phone: phone,
          unit_label: "Blok U no.15",
          unit_data: {},
          role_name: "resident",
          has_claimed: false,
          created_by: "00000000-0000-0000-0000-000000000000",
        });
      if (insertError) {
        results.push(`Error inserting pre_reg: ${insertError.message}`);
      } else {
        results.push("Created new pre_registered record");
      }
    }

    return new Response(
      JSON.stringify({ success: true, results }),
      { status: 200, headers: corsHeaders }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: corsHeaders }
    );
  }
});
