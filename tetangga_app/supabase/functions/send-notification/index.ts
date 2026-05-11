import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface SendNotificationRequest {
  tenant_id: string;
  scope: "user" | "role" | "broadcast";
  recipients: string[];
  title: string;
  body: string;
  notification_type: string;
  data?: Record<string, unknown>;
}

interface DeviceToken {
  token: string;
  user_id: string;
}

/**
 * Supabase Edge Function: send-notification
 *
 * Dispatches push notifications via Firebase Cloud Messaging (FCM).
 *
 * Flow:
 * 1. Receives scope (user/role/broadcast), recipients, and message content
 * 2. Queries device_tokens for matching recipients (filtered by tenant)
 * 3. Checks notification_preferences (skips disabled unless emergency)
 * 4. Sends via FCM HTTP v1 API
 * 5. Removes invalid tokens on failure
 * 6. Returns { sent, failed } counts
 */
serve(async (req: Request) => {
  try {
    if (req.method !== "POST") {
      return new Response(JSON.stringify({ error: "Method not allowed" }), {
        status: 405,
        headers: { "Content-Type": "application/json" },
      });
    }

    const {
      tenant_id,
      scope,
      recipients,
      title,
      body,
      notification_type,
      data,
    } = (await req.json()) as SendNotificationRequest;

    if (!tenant_id || !scope || !title || !body) {
      return new Response(
        JSON.stringify({
          error: "tenant_id, scope, title, and body are required",
        }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
      {
        auth: { autoRefreshToken: false, persistSession: false },
      }
    );

    // 1. Resolve recipient user IDs based on scope
    let userIds: string[] = [];

    if (scope === "user") {
      userIds = recipients;
    } else if (scope === "role") {
      const roleName = recipients[0];
      const { data: roleUsers, error: roleError } = await supabaseAdmin
        .from("user_roles")
        .select("user_id")
        .eq("tenant_id", tenant_id)
        .eq("role_name", roleName);

      if (roleError) {
        return new Response(
          JSON.stringify({ error: "Failed to resolve role recipients", details: roleError }),
          { status: 500, headers: { "Content-Type": "application/json" } }
        );
      }
      userIds = (roleUsers ?? []).map((r: { user_id: string }) => r.user_id);
    } else if (scope === "broadcast") {
      const { data: allUsers, error: usersError } = await supabaseAdmin
        .from("profiles")
        .select("id")
        .eq("tenant_id", tenant_id)
        .eq("status", "active");

      if (usersError) {
        return new Response(
          JSON.stringify({ error: "Failed to resolve broadcast recipients", details: usersError }),
          { status: 500, headers: { "Content-Type": "application/json" } }
        );
      }
      userIds = (allUsers ?? []).map((u: { id: string }) => u.id);
    }

    if (userIds.length === 0) {
      return new Response(
        JSON.stringify({ sent: 0, failed: 0 }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
    }

    // 2. Check notification preferences (skip disabled unless emergency)
    const isEmergency = notification_type === "emergency";
    if (!isEmergency) {
      const { data: prefs } = await supabaseAdmin
        .from("notification_preferences")
        .select("user_id, enabled_types")
        .in_("user_id", userIds)
        .eq("tenant_id", tenant_id);

      if (prefs && prefs.length > 0) {
        const disabledUserIds = new Set<string>();
        for (const pref of prefs) {
          const enabledTypes = pref.enabled_types as string[] | null;
          if (enabledTypes && !enabledTypes.includes(notification_type)) {
            disabledUserIds.add(pref.user_id);
          }
        }
        userIds = userIds.filter((id) => !disabledUserIds.has(id));
      }
    }

    if (userIds.length === 0) {
      return new Response(
        JSON.stringify({ sent: 0, failed: 0 }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
    }

    // 3. Get device tokens for resolved users
    const { data: tokens, error: tokensError } = await supabaseAdmin
      .from("device_tokens")
      .select("token, user_id")
      .in_("user_id", userIds)
      .eq("tenant_id", tenant_id);

    if (tokensError) {
      return new Response(
        JSON.stringify({ error: "Failed to fetch device tokens", details: tokensError }),
        { status: 500, headers: { "Content-Type": "application/json" } }
      );
    }

    const deviceTokens = (tokens ?? []) as DeviceToken[];

    if (deviceTokens.length === 0) {
      return new Response(
        JSON.stringify({ sent: 0, failed: 0 }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
    }

    // 4. Send via FCM
    const fcmServerKey = Deno.env.get("FCM_SERVER_KEY") ?? "";
    let sent = 0;
    let failed = 0;
    const invalidTokens: string[] = [];

    for (const deviceToken of deviceTokens) {
      try {
        const fcmResponse = await fetch(
          "https://fcm.googleapis.com/fcm/send",
          {
            method: "POST",
            headers: {
              "Content-Type": "application/json",
              Authorization: `key=${fcmServerKey}`,
            },
            body: JSON.stringify({
              to: deviceToken.token,
              notification: { title, body },
              data: {
                ...data,
                notification_type,
                tenant_id,
              },
            }),
          }
        );

        const fcmResult = await fcmResponse.json();

        if (fcmResult.success === 1) {
          sent++;
        } else {
          failed++;
          // Check for invalid token errors
          if (fcmResult.results?.[0]?.error === "InvalidRegistration" ||
              fcmResult.results?.[0]?.error === "NotRegistered") {
            invalidTokens.push(deviceToken.token);
          }
        }
      } catch {
        failed++;
      }
    }

    // 5. Remove invalid tokens
    if (invalidTokens.length > 0) {
      await supabaseAdmin
        .from("device_tokens")
        .delete()
        .in_("token", invalidTokens);
    }

    return new Response(
      JSON.stringify({ sent, failed }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: "Internal server error", details: String(err) }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});
