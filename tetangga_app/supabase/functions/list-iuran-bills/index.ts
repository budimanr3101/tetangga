import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    if (req.method !== "POST") {
      return new Response(JSON.stringify({ error: "Method not allowed" }), {
        status: 405,
        headers: corsHeaders,
      });
    }

    const authHeader = req.headers.get("Authorization") ?? "";
    const token = authHeader.replace("Bearer ", "");

    if (!token) {
      return new Response(JSON.stringify({ error: "Missing authorization token" }), {
        status: 401,
        headers: corsHeaders,
      });
    }

    const { tenant_id } = (await req.json()) as { tenant_id?: string };

    if (!tenant_id) {
      return new Response(JSON.stringify({ error: "tenant_id is required" }), {
        status: 400,
        headers: corsHeaders,
      });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const { data: userData, error: userError } = await userClient.auth.getUser(token);

    if (userError || !userData.user) {
      return new Response(JSON.stringify({ error: "Invalid session" }), {
        status: 401,
        headers: corsHeaders,
      });
    }

    const userId = userData.user.id;

    const { data: platformAdmin } = await adminClient
      .from("platform_admins")
      .select("user_id")
      .eq("user_id", userId)
      .maybeSingle();

    const { data: tenantRoles } = await adminClient
      .from("user_roles")
      .select("role_name")
      .eq("user_id", userId)
      .eq("tenant_id", tenant_id)
      .in("role_name", ["admin", "super_admin"]);

    const canView = Boolean(platformAdmin) || Boolean(tenantRoles?.length);

    if (!canView) {
      return new Response(JSON.stringify({ error: "Akses ditolak. Hanya admin yang dapat melihat tagihan." }), {
        status: 403,
        headers: corsHeaders,
      });
    }

    // Query billing periods (published bills) with payment counts
    const { data: billingPeriods, error: bpError } = await adminClient
      .from("iuran_billing_periods")
      .select("category_id, period_start, period_end, due_date, iuran_categories(name)")
      .eq("tenant_id", tenant_id)
      .order("period_start", { ascending: false })
      .limit(50);

    if (bpError) {
      return new Response(JSON.stringify({ error: bpError.message, code: bpError.code }), {
        status: 400,
        headers: corsHeaders,
      });
    }

    // Get total active residents (select instead of count/head to avoid Deno edge function count bugs)
    const { data: residentRows, error: residentError } = await adminClient
      .from("profiles")
      .select("id")
      .eq("tenant_id", tenant_id)
      .eq("status", "active");

    const totalResidents = residentError ? 0 : (residentRows?.length ?? 0);

    // For each billing period, count how many payments exist
    const bills = [];
    for (const bp of (billingPeriods ?? [])) {
      const categoryName = (bp.iuran_categories as any)?.name ?? "-";

      const { data: paymentRows, error: paymentError } = await adminClient
        .from("iuran_payments")
        .select("resident_id, amount, payment_date, payment_method, proof_image_url")
        .eq("tenant_id", tenant_id)
        .eq("category_id", bp.category_id)
        .eq("period_start", bp.period_start);

      const paidCount = paymentError ? 0 : (paymentRows?.length ?? 0);
      const payments = paymentError ? [] : (paymentRows ?? []);

      // Get category amount for total calculation
      const { data: catData } = await adminClient
        .from("iuran_categories")
        .select("amount")
        .eq("id", bp.category_id)
        .single();

      const amount = catData?.amount ?? 0;

      bills.push({
        category_name: categoryName,
        category_id: bp.category_id,
        period: bp.period_start.substring(0, 7),
        period_start: bp.period_start,
        total_residents: totalResidents,
        paid_count: paidCount ?? 0,
        total_amount: amount * totalResidents,
        payments,
      });
    }

    return new Response(JSON.stringify({ bills }), {
      status: 200,
      headers: corsHeaders,
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: "Internal server error", details: String(err) }), {
      status: 500,
      headers: corsHeaders,
    });
  }
});
