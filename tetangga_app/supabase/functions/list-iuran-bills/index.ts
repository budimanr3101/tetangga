import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

interface PaymentRow {
  category_id: string;
  period_start: string;
  amount: number;
  iuran_categories: { name: string } | null;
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

    const { data: payments, error } = await adminClient
      .from("iuran_payments")
      .select("category_id, period_start, amount, iuran_categories(name)")
      .eq("tenant_id", tenant_id)
      .order("period_start", { ascending: false })
      .limit(100);

    if (error) {
      return new Response(JSON.stringify({ error: error.message, code: error.code }), {
        status: 400,
        headers: corsHeaders,
      });
    }

    const billMap = new Map<string, {
      category_name: string;
      period: string;
      total_residents: number;
      paid_count: number;
      total_amount: number;
    }>();

    ((payments ?? []) as PaymentRow[]).forEach((payment) => {
      const categoryName = payment.iuran_categories?.name ?? "-";
      const period = payment.period_start.substring(0, 7);
      const key = `${payment.category_id}-${period}`;
      const existing = billMap.get(key);

      if (existing) {
        existing.paid_count += 1;
        existing.total_amount += payment.amount ?? 0;
      } else {
        billMap.set(key, {
          category_name: categoryName,
          period,
          total_residents: 0,
          paid_count: 1,
          total_amount: payment.amount ?? 0,
        });
      }
    });

    return new Response(JSON.stringify({ bills: Array.from(billMap.values()).slice(0, 10) }), {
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
