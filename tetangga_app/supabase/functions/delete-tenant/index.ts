import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

/**
 * Hard-delete a tenant and ALL related data.
 * 
 * DESTRUCTIVE OPERATION — caller must be platform admin.
 * 
 * Request body: { tenant_id: string }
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

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: "Missing authorization header" }),
        { status: 401, headers: corsHeaders }
      );
    }

    const { tenant_id } = await req.json();
    if (!tenant_id) {
      return new Response(
        JSON.stringify({ error: "Missing tenant_id" }),
        { status: 400, headers: corsHeaders }
      );
    }

    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
      { auth: { autoRefreshToken: false, persistSession: false } }
    );

    // Verify caller is platform admin
    const token = authHeader.replace("Bearer ", "");
    const { data: { user: caller } } = await supabaseAdmin.auth.getUser(token);
    if (!caller) {
      return new Response(
        JSON.stringify({ error: "Invalid authorization token" }),
        { status: 401, headers: corsHeaders }
      );
    }

    const { data: platformAdmin } = await supabaseAdmin
      .from("platform_admins")
      .select("user_id")
      .eq("user_id", caller.id)
      .maybeSingle();

    if (!platformAdmin) {
      return new Response(
        JSON.stringify({ error: "Only platform admins can delete tenants" }),
        { status: 403, headers: corsHeaders }
      );
    }

    const summary: Record<string, number> = {};

    // Get all user_ids in this tenant first
    const { data: tenantProfiles } = await supabaseAdmin
      .from("profiles")
      .select("id")
      .eq("tenant_id", tenant_id);
    const userIds = (tenantProfiles ?? []).map((p: any) => p.id);

    // Helper: try delete table, catch missing-table errors
    const tryDelete = async (table: string, column = "tenant_id"): Promise<number> => {
      try {
        const { count, error } = await supabaseAdmin
          .from(table)
          .delete({ count: "exact" })
          .eq(column, tenant_id);
        if (error) {
          console.warn(`Delete ${table} failed: ${error.message}`);
          return 0;
        }
        return count ?? 0;
      } catch (e) {
        console.warn(`Delete ${table} threw: ${String(e)}`);
        return 0;
      }
    };

    // 1. Tenant-scoped data
    summary.papan_warga_comments = await tryDelete("papan_warga_comments");
    summary.papan_warga_posts = await tryDelete("papan_warga_posts");
    summary.pengumuman_read_receipts = await tryDelete("pengumuman_read_receipts");
    summary.pengumuman_announcements = await tryDelete("pengumuman_announcements");
    summary.iuran_payments = await tryDelete("iuran_payments");
    summary.iuran_billing_periods = await tryDelete("iuran_billing_periods");
    summary.iuran_reminder_config = await tryDelete("iuran_reminder_config");
    summary.iuran_expenditures = await tryDelete("iuran_expenditures");
    summary.iuran_categories = await tryDelete("iuran_categories");
    summary.iuran_expenditure_categories = await tryDelete("iuran_expenditure_categories");
    summary.pre_registered_residents = await tryDelete("pre_registered_residents");
    summary.papan_warga_tags = await tryDelete("papan_warga_tags");
    summary.role_definitions = await tryDelete("role_definitions");
    summary.event_log = await tryDelete("event_log");
    summary.device_tokens = await tryDelete("device_tokens");
    summary.notification_preferences = await tryDelete("notification_preferences");

    // 2. User-scoped data (only for users in this tenant)
    if (userIds.length > 0) {
      // notifications by recipient_id
      try {
        const { count } = await supabaseAdmin
          .from("notifications")
          .delete({ count: "exact" })
          .in("recipient_id", userIds);
        summary.notifications = count ?? 0;
      } catch { /* table may not exist */ }

      // laporan_darurat
      try {
        const { count } = await supabaseAdmin
          .from("laporan_darurat")
          .delete({ count: "exact" })
          .in("reporter_id", userIds);
        summary.laporan_darurat = count ?? 0;
      } catch { /* ignore */ }

      // payment_transactions
      try {
        const { count } = await supabaseAdmin
          .from("payment_transactions")
          .delete({ count: "exact" })
          .in("resident_id", userIds);
        summary.payment_transactions = count ?? 0;
      } catch { /* ignore */ }

      // account_transfer_log
      try {
        const { count } = await supabaseAdmin
          .from("account_transfer_log")
          .delete({ count: "exact" })
          .in("user_id", userIds);
        summary.account_transfer_log = count ?? 0;
      } catch { /* ignore */ }
    }

    // 3. user_roles
    summary.user_roles = await tryDelete("user_roles");

    // 4. profiles
    summary.profiles = await tryDelete("profiles");

    // 5. Delete auth users (only if they don't have profiles in OTHER tenants)
    let authUsersDeleted = 0;
    for (const userId of userIds) {
      const { data: otherProfiles } = await supabaseAdmin
        .from("profiles")
        .select("id")
        .eq("id", userId);

      if (!otherProfiles || otherProfiles.length === 0) {
        // No other profile, safe to delete auth user
        const { error: delErr } = await supabaseAdmin.auth.admin.deleteUser(userId);
        if (!delErr) {
          authUsersDeleted++;
        }
      }
    }
    summary.auth_users = authUsersDeleted;

    // 6. Finally delete the tenant
    const { error: tenantError } = await supabaseAdmin
      .from("tenants")
      .delete()
      .eq("id", tenant_id);

    if (tenantError) {
      return new Response(
        JSON.stringify({ error: "Failed to delete tenant", details: tenantError.message, summary }),
        { status: 500, headers: corsHeaders }
      );
    }

    summary.tenant = 1;

    return new Response(
      JSON.stringify({ success: true, deleted: summary }),
      { status: 200, headers: corsHeaders }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: corsHeaders }
    );
  }
});
