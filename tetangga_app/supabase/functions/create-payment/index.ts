// Supabase Edge Function: Create Midtrans Payment Transaction
// POST /create-payment
// Body: { category_id, period_start, period_end, amount }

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

    // Parse request body
    const { category_id, period_start, period_end, amount } = await req.json();

    if (!category_id || !period_start || !period_end || !amount) {
      return new Response(JSON.stringify({ error: "Missing required fields" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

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

    // Get category name
    const { data: category } = await serviceClient
      .from("iuran_categories")
      .select("name")
      .eq("id", category_id)
      .single();

    // Generate unique order ID
    const orderId = `IURAN-${profile.tenant_id.slice(0, 8)}-${user.id.slice(0, 8)}-${Date.now()}`;

    // Create Midtrans Snap transaction
    const midtransPayload = {
      transaction_details: {
        order_id: orderId,
        gross_amount: amount,
      },
      item_details: [
        {
          id: category_id,
          price: amount,
          quantity: 1,
          name: `${category?.name ?? "Iuran"} (${period_start})`,
        },
      ],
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

    // Call Midtrans Snap API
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

    // Save transaction to database
    const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();

    await serviceClient.from("payment_transactions").insert({
      tenant_id: profile.tenant_id,
      resident_id: user.id,
      category_id,
      amount,
      period_start,
      period_end,
      order_id: orderId,
      snap_token: midtransResult.token,
      status: "pending",
      expires_at: expiresAt,
    });

    return new Response(
      JSON.stringify({
        snap_token: midtransResult.token,
        redirect_url: midtransResult.redirect_url,
        order_id: orderId,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  } catch (error) {
    console.error("Error:", error);
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
