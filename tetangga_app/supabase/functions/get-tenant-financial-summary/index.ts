// Edge Function: get-tenant-financial-summary
// Returns aggregated income, expense, balance, and expenditure list for a tenant.
// Uses service_role to bypass RLS so residents can see community-wide totals.

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient, SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.39.5";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, serviceRoleKey);

    // Get tenant_id from request body
    const body = await req.json().catch(() => ({}));
    const tenantId = body.tenant_id;

    if (!tenantId) {
      return new Response(
        JSON.stringify({ error: "tenant_id is required" }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // Income (all payments in tenant)
    const { data: payData } = await supabase
      .from("iuran_payments")
      .select("amount")
      .eq("tenant_id", tenantId);

    const totalIncome = (payData ?? []).reduce(
      (sum: number, row: { amount?: number }) => sum + (row.amount ?? 0),
      0,
    );

    // Expense (all expenditures in tenant)
    const { data: expData } = await supabase
      .from("iuran_expenditures")
      .select("amount")
      .eq("tenant_id", tenantId);

    const totalExpense = (expData ?? []).reduce(
      (sum: number, row: { amount?: number }) => sum + (row.amount ?? 0),
      0,
    );

    // Monthly payments list for chart (all payments in tenant)
    const { data: payments } = await supabase
      .from("iuran_payments")
      .select("amount, period_start")
      .eq("tenant_id", tenantId)
      .order("period_start", { ascending: false })
      .limit(200);

    // Expenditure list (latest 50)
    const { data: expenditures } = await supabase
      .from("iuran_expenditures")
      .select("id, description, amount, expenditure_date, iuran_expenditure_categories(name)")
      .eq("tenant_id", tenantId)
      .order("expenditure_date", { ascending: false })
      .limit(50);

    return new Response(
      JSON.stringify({
        total_income: totalIncome,
        total_expense: totalExpense,
        balance: totalIncome - totalExpense,
        payments: payments ?? [],
        expenditures: expenditures ?? [],
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (error) {
    console.error("Error in get-tenant-financial-summary:", error);
    return new Response(
      JSON.stringify({ error: "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
