import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface RevokeSessionsRequest {
  user_id: string;
  new_email?: string;
}

/**
 * Supabase Edge Function: revoke-sessions
 *
 * Revokes all sessions for a given user and optionally updates their email.
 * Used during account transfers to invalidate old sessions after a phone
 * number change.
 *
 * Requires the SUPABASE_SERVICE_ROLE_KEY to use the Admin client.
 *
 * Request body:
 * - user_id (required): The UUID of the user whose sessions to revoke
 * - new_email (optional): If provided, updates the user's auth email
 */
serve(async (req: Request) => {
  try {
    // Only allow POST
    if (req.method !== "POST") {
      return new Response(JSON.stringify({ error: "Method not allowed" }), {
        status: 405,
        headers: { "Content-Type": "application/json" },
      });
    }

    const { user_id, new_email } = (await req.json()) as RevokeSessionsRequest;

    if (!user_id) {
      return new Response(
        JSON.stringify({ error: "user_id is required" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    // Create admin client with service role key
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

    // Update email if provided (phone-to-email mapping change)
    if (new_email) {
      const { error: updateError } =
        await supabaseAdmin.auth.admin.updateUserById(user_id, {
          email: new_email,
        });

      if (updateError) {
        return new Response(
          JSON.stringify({
            error: "Failed to update email",
            details: updateError.message,
          }),
          { status: 500, headers: { "Content-Type": "application/json" } }
        );
      }
    }

    // Revoke all sessions for the user (global sign out)
    const { error: signOutError } =
      await supabaseAdmin.auth.admin.signOut(user_id, "global");

    if (signOutError) {
      return new Response(
        JSON.stringify({
          error: "Failed to revoke sessions",
          details: signOutError.message,
        }),
        { status: 500, headers: { "Content-Type": "application/json" } }
      );
    }

    return new Response(
      JSON.stringify({
        success: true,
        user_id: user_id,
        email_updated: !!new_email,
        sessions_revoked: true,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: "Internal server error", details: String(err) }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});
