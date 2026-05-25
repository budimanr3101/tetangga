// Supabase Edge Function: Create Midtrans Payment Transaction
// POST /create-payment
//
// Body shape A (single-bill, backward compatible):
//   { category_id, period_start, period_end, amount }
//
// Body shape B (multi-bill, new):
//   { items: [ { category_id, period_start, period_end, amount }, ... ] }
//
// When `items` is provided it takes precedence. Single-bill body is wrapped
// into a 1-item array internally so downstream logic stays uniform.

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const MIDTRANS_SERVER_KEY = Deno.env.get("MIDTRANS_SERVER_KEY") ?? "";
const MIDTRANS_IS_PRODUCTION = Deno.env.get("MIDTRANS_IS_PRODUCTION") === "true";
const MIDTRANS_BASE_URL = MIDTRANS_IS_PRODUCTION
  ? "https://app.midtrans.com/snap/v1"
  : "https://app.sandbox.midtrans.com/snap/v1";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

interface BillItem {
  category_id: string;
  period_start: string;
  period_end: string;
  amount: number;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // Get user from auth header
    const supabaseClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_ANON_KEY") ?? "",
      { global: { headers: { Authorization: req.headers.get("Authorization")! } } }
    );

    const { data: { user }, error: authError } = await supabaseClient.auth.getUser();
    if (authError || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Parse body — accept either single-bill or items[] shape
    const body = await req.json();
    let items: BillItem[];

    if (Array.isArray(body.items) && body.items.length > 0) {
      items = body.items.map((it: BillItem) => ({
        category_id: it.category_id,
        period_start: it.period_start,
        period_end: it.period_end,
        amount: Number(it.amount),
      }));
    } else if (body.category_id && body.period_start && body.period_end && body.amount) {
      // Backward compatible single-bill shape
      items = [{
        category_id: body.category_id,
        period_start: body.period_start,
        period_end: body.period_end,
        amount: Number(body.amount),
      }];
    } else {
      return new Response(JSON.stringify({ error: "Missing required fields" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Validate every item
    for (const it of items) {
      if (!it.category_id || !it.period_start || !it.period_end || !it.amount || it.amount <= 0) {
        return new Response(JSON.stringify({ error: "Invalid item in payload" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    const totalAmount = items.reduce((sum, it) => sum + it.amount, 0);

    // Get user profile
    const serviceClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? ""
    );

    const { data: profile } = await serviceClient
      .from("profiles")
      .select("tenant_id, display_name, phone, unit_label")
      .eq("id", user.id)
      .single();

    if (!profile) {
      return new Response(JSON.stringify({ error: "Profile not found" }), {
        status: 404,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Look up category names so the Midtrans page shows proper labels
    const uniqueCategoryIds = Array.from(new Set(items.map((it) => it.category_id)));
    const { data: categories } = await serviceClient
      .from("iuran_categories")
      .select("id, name")
      .in("id", uniqueCategoryIds);

    const categoryNameById = new Map<string, string>(
      (categories ?? []).map((c: { id: string; name: string }) => [c.id, c.name])
    );

    // Generate unique order ID. The "MULTI" tag helps webhook logs.
    const tag = items.length > 1 ? "MULTI" : "IURAN";
    const orderId = `${tag}-${profile.tenant_id.slice(0, 8)}-${user.id.slice(0, 8)}-${Date.now()}`;

    // Build Midtrans item_details from our items
    const midtransItems = items.map((it) => ({
      id: `${it.category_id}-${it.period_start}`,
      price: it.amount,
      quantity: 1,
      name: `${categoryNameById.get(it.category_id) ?? "Iuran"} (${it.period_start})`,
    }));

    const midtransPayload = {
      transaction_details: {
        order_id: orderId,
        gross_amount: totalAmount,
      },
      item_details: midtransItems,
      customer_details: {
        first_name: profile.display_name,
        phone: profile.phone,
      },
      callbacks: {
        finish: "tetangga://payment/finish",
      },
      expiry: {
        unit: "hours",
        duration: 24,
      },
    };

    const authString = btoa(`${MIDTRANS_SERVER_KEY}:`);
    const midtransResponse = await fetch(`${MIDTRANS_BASE_URL}/transactions`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "Authorization": `Basic ${authString}`,
        "Accept": "application/json",
      },
      body: JSON.stringify(midtransPayload),
    });

    const midtransResult = await midtransResponse.json();

    if (!midtransResponse.ok || !midtransResult.token) {
      console.error("Midtrans error:", midtransResult);
      return new Response(JSON.stringify({ error: "Failed to create payment", details: midtransResult }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();

    // Persist the transaction. The parent columns hold the FIRST item for
    // legacy compatibility. The full list lives in `items` JSONB.
    const firstItem = items[0];
    await serviceClient.from("payment_transactions").insert({
      tenant_id: profile.tenant_id,
      resident_id: user.id,
      category_id: firstItem.category_id,
      amount: totalAmount,
      period_start: firstItem.period_start,
      period_end: firstItem.period_end,
      order_id: orderId,
      snap_token: midtransResult.token,
      status: "pending",
      expires_at: expiresAt,
      items: items, // full list for the webhook to settle
    });

    return new Response(
      JSON.stringify({
        snap_token: midtransResult.token,
        redirect_url: midtransResult.redirect_url,
        order_id: orderId,
        item_count: items.length,
        total_amount: totalAmount,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error:", error);
    return new Response(JSON.stringify({ error: (error as Error).message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
