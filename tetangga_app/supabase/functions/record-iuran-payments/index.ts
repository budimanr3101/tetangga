import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

interface PaymentInput {
  tenant_id: string;
  resident_id: string;
  category_id: string;
  amount: number;
  period_start: string;
  period_end: string;
  payment_date: string;
  recorded_by?: string;
}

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

    const { payments } = (await req.json()) as { payments?: PaymentInput[] };

    if (!payments || payments.length === 0) {
      return new Response(JSON.stringify({ error: "payments is required" }), {
        status: 400,
        headers: corsHeaders,
      });
    }

    const tenantId = payments[0].tenant_id;
    const hasMixedTenants = payments.some((payment) => payment.tenant_id !== tenantId);

    if (hasMixedTenants) {
      return new Response(JSON.stringify({ error: "All payments must use same tenant_id" }), {
        status: 400,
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
      .eq("tenant_id", tenantId)
      .in("role_name", ["admin", "super_admin"]);

    const canRecord = Boolean(platformAdmin) || Boolean(tenantRoles?.length);

    if (!canRecord) {
      return new Response(JSON.stringify({ error: "Akses ditolak. Hanya admin yang dapat mencatat iuran." }), {
        status: 403,
        headers: corsHeaders,
      });
    }

    const sanitizedPayments = payments.map((payment) => ({
      tenant_id: payment.tenant_id,
      resident_id: payment.resident_id,
      category_id: payment.category_id,
      amount: payment.amount,
      period_start: payment.period_start,
      period_end: payment.period_end,
      payment_date: payment.payment_date,
      recorded_by: userId,
    }));

    const billingPeriods = Array.from(
      new Map(
        payments.map((payment) => [
          `${payment.tenant_id}-${payment.category_id}-${payment.period_start}`,
          {
            tenant_id: payment.tenant_id,
            category_id: payment.category_id,
            period_start: payment.period_start,
            period_end: payment.period_end,
            due_date: payment.period_end,
          },
        ]),
      ).values(),
    );

    const { error: billingError } = await adminClient
      .from("iuran_billing_periods")
      .upsert(billingPeriods, { onConflict: "tenant_id,category_id,period_start", ignoreDuplicates: true });

    if (billingError) {
      return new Response(JSON.stringify({ error: billingError.message, code: billingError.code }), {
        status: 400,
        headers: corsHeaders,
      });
    }

    const { data, error } = await adminClient
      .from("iuran_payments")
      .insert(sanitizedPayments)
      .select("id");

    if (error) {
      return new Response(JSON.stringify({ error: error.message, code: error.code }), {
        status: 400,
        headers: corsHeaders,
      });
    }

    return new Response(JSON.stringify({ success: true, count: data?.length ?? 0 }), {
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
