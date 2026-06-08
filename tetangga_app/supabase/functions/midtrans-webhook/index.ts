// Supabase Edge Function: Midtrans Payment Notification Webhook
// POST /midtrans-webhook
// Called by Midtrans when payment status changes

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { crypto } from "https://deno.land/std@0.168.0/crypto/mod.ts";

const MIDTRANS_SERVER_KEY = Deno.env.get("MIDTRANS_SERVER_KEY") ?? "";

serve(async (req) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  try {
    const body = await req.json();

    const {
      order_id,
      transaction_status,
      fraud_status,
      payment_type,
      transaction_id,
      va_numbers,
      signature_key,
      status_code,
      gross_amount,
    } = body;

    // Verify signature from Midtrans
    // signature_key = SHA512(order_id + status_code + gross_amount + server_key)
    const signatureInput = `${order_id}${status_code}${gross_amount}${MIDTRANS_SERVER_KEY}`;
    const encoder = new TextEncoder();
    const data = encoder.encode(signatureInput);
    const hashBuffer = await crypto.subtle.digest("SHA-512", data);
    const hashArray = Array.from(new Uint8Array(hashBuffer));
    const expectedSignature = hashArray.map(b => b.toString(16).padStart(2, "0")).join("");

    if (signature_key && signature_key !== expectedSignature) {
      console.error("Invalid signature — possible server key mismatch or tampered request", {
        order_id,
        expected: expectedSignature.substring(0, 20) + "...",
        received: signature_key.substring(0, 20) + "...",
        server_key_set: Boolean(MIDTRANS_SERVER_KEY),
        server_key_prefix: MIDTRANS_SERVER_KEY ? MIDTRANS_SERVER_KEY.substring(0, 10) + "..." : "EMPTY",
      });
      // IMPORTANT: Return 200 even on signature failure. Midtrans requires 200
      // acknowledgment — returning non-200 causes infinite retries + warning emails.
      // We log the error and skip processing, but don't block Midtrans.
      return new Response(JSON.stringify({ status: "ok", note: "signature_mismatch" }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }

    // Map Midtrans status to our status
    let status: string;
    if (transaction_status === "capture" || transaction_status === "settlement") {
      status = fraud_status === "deny" ? "deny" : "settlement";
    } else if (transaction_status === "pending") {
      status = "pending";
    } else if (transaction_status === "expire") {
      status = "expire";
    } else if (transaction_status === "cancel") {
      status = "cancel";
    } else if (transaction_status === "deny") {
      status = "deny";
    } else if (transaction_status === "refund" || transaction_status === "partial_refund") {
      status = "refund";
    } else {
      status = transaction_status;
    }

    // Get VA number if available
    const vaNumber = va_numbers?.[0]?.va_number ?? null;

    // Update transaction in database
    const serviceClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? ""
    );

    const updateData: Record<string, unknown> = {
      status,
      payment_type: payment_type ?? null,
      va_number: vaNumber,
      midtrans_transaction_id: transaction_id ?? null,
      raw_notification: body,
      updated_at: new Date().toISOString(),
    };

    if (status === "settlement") {
      updateData.paid_at = new Date().toISOString();
    }

    const { data: transaction, error: updateError } = await serviceClient
      .from("payment_transactions")
      .update(updateData)
      .eq("order_id", order_id)
      .select("tenant_id, resident_id, category_id, amount, period_start, period_end, items")
      .maybeSingle();

    if (updateError) {
      console.error("Failed to update transaction:", updateError);
      // Still return 200 to acknowledge receipt (Midtrans requirement)
      return new Response(JSON.stringify({ status: "ok", note: "update_failed" }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }

    if (!transaction) {
      console.log(`Order ${order_id} not found in database — possibly a test notification`);
      return new Response(JSON.stringify({ status: "ok", note: "order_not_found" }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }

    // If payment is settled, create iuran_payments rows for each bill in the
    // transaction. Multi-bill (items[]) takes precedence; fall back to the
    // legacy single-bill columns when items is empty.
    if (status === "settlement" && transaction) {
      type Item = {
        category_id: string;
        period_start: string;
        period_end: string;
        amount: number;
      };

      const itemsRaw = (transaction as Record<string, unknown>).items;
      const items: Item[] = Array.isArray(itemsRaw) && itemsRaw.length > 0
        ? (itemsRaw as Item[])
        : [{
            category_id: transaction.category_id,
            period_start: transaction.period_start,
            period_end: transaction.period_end,
            amount: transaction.amount,
          }];

      const today = new Date().toISOString().split("T")[0];
      const paymentRows = items.map((it) => ({
        tenant_id: transaction.tenant_id,
        resident_id: transaction.resident_id,
        category_id: it.category_id,
        amount: it.amount,
        period_start: it.period_start,
        period_end: it.period_end,
        payment_date: today,
        recorded_by: transaction.resident_id, // self-paid
        payment_method: 'midtrans' as const,
      }));

      const { error: paymentError } = await serviceClient
        .from("iuran_payments")
        .upsert(paymentRows, {
          onConflict: "tenant_id,resident_id,category_id,period_start",
        });

      if (paymentError) {
        console.error("Failed to record payments:", paymentError);
      } else {
        console.log(`Settled ${paymentRows.length} payment(s) for order ${order_id}`);
      }
    }

    // Return 200 to acknowledge receipt (Midtrans requires this)
    return new Response(JSON.stringify({ status: "ok" }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  } catch (error) {
    console.error("Webhook error:", error);
    // Always return 200 to Midtrans to prevent retry loops
    return new Response(JSON.stringify({ status: "ok", note: "internal_error" }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  }
});
