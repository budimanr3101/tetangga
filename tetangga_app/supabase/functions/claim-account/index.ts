import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface ClaimAccountRequest {
  phone: string;
  password: string;
  tenant_id: string;
}

/**
 * Supabase Edge Function: claim-account
 *
 * Called by mobile app when a pre-registered resident sets their password
 * for the first time. Creates an auth user, links it to the pre_registered
 * record, creates a profile, and assigns the role.
 *
 * Flow:
 * 1. Lookup pre_registered_residents by phone + tenant_id
 * 2. Create auth user with email = "08xxx@tetangga.app"
 * 3. Create profile linked to auth user
 * 4. Assign role from pre_registered record
 * 5. Mark pre_registered as claimed
 * 6. Return session tokens for auto-login
 *
 * Request body:
 * - phone (required): Phone number (08xx format)
 * - password (required): Password chosen by resident
 * - tenant_id (required): Tenant ID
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

    const body = (await req.json()) as ClaimAccountRequest;
    const { phone, password, tenant_id } = body;

    if (!phone || !password || !tenant_id) {
      return new Response(
        JSON.stringify({ error: "Missing required fields: phone, password, tenant_id" }),
        { status: 400, headers: corsHeaders }
      );
    }

    if (password.length < 6) {
      return new Response(
        JSON.stringify({ error: "Password minimal 6 karakter" }),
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

    // Create admin client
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

    // 1. Lookup pre-registered resident
    const { data: preReg, error: lookupError } = await supabaseAdmin
      .from("pre_registered_residents")
      .select("*")
      .eq("tenant_id", tenant_id)
      .eq("phone", normalizedPhone)
      .eq("has_claimed", false)
      .maybeSingle();

    if (lookupError) {
      return new Response(
        JSON.stringify({ error: "Database error", details: lookupError.message }),
        { status: 500, headers: corsHeaders }
      );
    }

    if (!preReg) {
      return new Response(
        JSON.stringify({ error: "No HP belum terdaftar. Hubungi admin RT Anda." }),
        { status: 404, headers: corsHeaders }
      );
    }

    // 2. Create auth user with phone-based email
    const fakeEmail = `${normalizedPhone}@tetangga.app`;

    const { data: authData, error: authError } = await supabaseAdmin.auth.admin.createUser({
      email: fakeEmail,
      password,
      email_confirm: true,
      user_metadata: {
        phone: normalizedPhone,
        full_name: preReg.display_name,
        username: preReg.display_name,
      },
    });

    let userId: string;

    if (authError) {
      // Check if user already exists
      if (authError.message.includes("already been registered") || 
          authError.message.includes("already exists")) {
        // User exists — try to find them and update password
        const { data: existingUsers } = await supabaseAdmin.auth.admin.listUsers();
        const existingUser = existingUsers?.users?.find(
          (u: any) => u.email === fakeEmail
        );

        if (existingUser) {
          // Update password for existing user
          const { error: updateError } = await supabaseAdmin.auth.admin.updateUserById(
            existingUser.id,
            { password }
          );
          if (updateError) {
            return new Response(
              JSON.stringify({ error: "Akun sudah pernah dibuat. Coba login dengan password Anda." }),
              { status: 409, headers: corsHeaders }
            );
          }
          userId = existingUser.id;
        } else {
          return new Response(
            JSON.stringify({ error: "Akun sudah pernah dibuat. Coba login dengan password Anda." }),
            { status: 409, headers: corsHeaders }
          );
        }
      } else {
        return new Response(
          JSON.stringify({ error: "Failed to create account", details: authError.message }),
          { status: 400, headers: corsHeaders }
        );
      }
    } else {
      userId = authData.user.id;
    }

    // 3. Create profile (upsert to handle retry scenarios)
    const { error: profileError } = await supabaseAdmin
      .from("profiles")
      .upsert({
        id: userId,
        tenant_id,
        display_name: preReg.display_name,
        phone: normalizedPhone,
        unit_label: preReg.unit_label,
        unit_data: preReg.unit_data || {},
        status: "active",
        has_claimed: true,
      }, { onConflict: "id" });

    if (profileError) {
      // Rollback: only delete auth user if we just created it (not if it already existed)
      if (!authError) {
        await supabaseAdmin.auth.admin.deleteUser(userId);
      }
      return new Response(
        JSON.stringify({ error: "Failed to create profile", details: profileError.message }),
        { status: 400, headers: corsHeaders }
      );
    }

    // 4. Assign role
    const { error: roleError } = await supabaseAdmin
      .from("user_roles")
      .insert({
        user_id: userId,
        tenant_id,
        role_name: preReg.role_name || "resident",
      });

    if (roleError) {
      // Non-critical, log but continue
      console.error("Failed to assign role:", roleError.message);
    }

    const { data: userRoles } = await supabaseAdmin
      .from("user_roles")
      .select("role_name")
      .eq("user_id", userId)
      .eq("tenant_id", tenant_id);

    const roles = (userRoles ?? []).map((role: { role_name: string }) => role.role_name);

    const { error: claimsError } = await supabaseAdmin.auth.admin.updateUserById(
      userId,
      {
        app_metadata: {
          tenant_id,
          roles,
        },
      }
    );

    if (claimsError) {
      return new Response(
        JSON.stringify({ error: "Failed to set tenant claims", details: claimsError.message }),
        { status: 400, headers: corsHeaders }
      );
    }

    // 5. Mark pre_registered as claimed
    await supabaseAdmin
      .from("pre_registered_residents")
      .update({
        has_claimed: true,
        claimed_by: userId,
        updated_at: new Date().toISOString(),
      })
      .eq("id", preReg.id);

    // 6. Sign in to get session tokens
    const { data: signInData, error: signInError } = await supabaseAdmin.auth.admin.generateLink({
      type: "magiclink",
      email: fakeEmail,
    });

    // Alternative: just return success and let client sign in
    // Since we can't easily return a session from admin API,
    // we'll return the credentials for the client to sign in
    return new Response(
      JSON.stringify({
        success: true,
        user_id: userId,
        email: fakeEmail,
        display_name: preReg.display_name,
        unit_label: preReg.unit_label,
        message: "Akun berhasil diaktifkan! Silakan login.",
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
