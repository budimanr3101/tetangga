import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

/**
 * Apply RLS fix for platform admin multi-tenant access.
 * Run once then delete.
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
    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
      { auth: { autoRefreshToken: false, persistSession: false } }
    );

    const results: string[] = [];

    // Execute SQL to add platform admin bypass policies
    const sql = `
      -- Platform admins can view all profiles
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'profiles' AND policyname = 'Platform admins can view all profiles') THEN
          CREATE POLICY "Platform admins can view all profiles" ON profiles FOR SELECT USING (is_platform_admin());
        END IF;
      END $$;

      -- Platform admins can view all roles
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'user_roles' AND policyname = 'Platform admins can view all roles') THEN
          CREATE POLICY "Platform admins can view all roles" ON user_roles FOR SELECT USING (is_platform_admin());
        END IF;
      END $$;

      -- Platform admins can view all posts
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'papan_warga_posts' AND policyname = 'Platform admins can view all posts') THEN
          CREATE POLICY "Platform admins can view all posts" ON papan_warga_posts FOR SELECT USING (is_platform_admin());
        END IF;
      END $$;

      -- Platform admins can view all comments
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'papan_warga_comments' AND policyname = 'Platform admins can view all comments') THEN
          CREATE POLICY "Platform admins can view all comments" ON papan_warga_comments FOR SELECT USING (is_platform_admin());
        END IF;
      END $$;

      -- Platform admins can manage all pre_registered
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'pre_registered_residents' AND policyname = 'Platform admins full access') THEN
          CREATE POLICY "Platform admins full access" ON pre_registered_residents FOR ALL USING (is_platform_admin());
        END IF;
      END $$;

      -- Platform admins can view all announcements
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'pengumuman_announcements' AND policyname = 'Platform admins can view all announcements') THEN
          CREATE POLICY "Platform admins can view all announcements" ON pengumuman_announcements FOR SELECT USING (is_platform_admin());
        END IF;
      END $$;

      -- Admins can view profiles in tenants where they have admin/super_admin role
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'profiles' AND policyname = 'Admins can view profiles in assigned tenants') THEN
          CREATE POLICY "Admins can view profiles in assigned tenants" ON profiles FOR SELECT USING (
            tenant_id IN (SELECT ur.tenant_id FROM user_roles ur WHERE ur.user_id = auth.uid() AND ur.role_name IN ('admin', 'super_admin'))
          );
        END IF;
      END $$;

      -- Admins can view roles in assigned tenants
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'user_roles' AND policyname = 'Admins can view roles in assigned tenants') THEN
          CREATE POLICY "Admins can view roles in assigned tenants" ON user_roles FOR SELECT USING (
            tenant_id IN (SELECT ur.tenant_id FROM user_roles ur WHERE ur.user_id = auth.uid() AND ur.role_name IN ('admin', 'super_admin'))
          );
        END IF;
      END $$;

      -- Admins can view posts in assigned tenants
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'papan_warga_posts' AND policyname = 'Admins can view posts in assigned tenants') THEN
          CREATE POLICY "Admins can view posts in assigned tenants" ON papan_warga_posts FOR SELECT USING (
            tenant_id IN (SELECT ur.tenant_id FROM user_roles ur WHERE ur.user_id = auth.uid() AND ur.role_name IN ('admin', 'super_admin'))
          );
        END IF;
      END $$;

      -- Admins can manage pre_registered in assigned tenants
      DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE tablename = 'pre_registered_residents' AND policyname = 'Admins can manage pre_registered in assigned tenants') THEN
          CREATE POLICY "Admins can manage pre_registered in assigned tenants" ON pre_registered_residents FOR ALL USING (
            tenant_id IN (SELECT ur.tenant_id FROM user_roles ur WHERE ur.user_id = auth.uid() AND ur.role_name IN ('admin', 'super_admin'))
          );
        END IF;
      END $$;

      -- Ensure budimanr3101 (UjangRembo31) is in platform_admins
      INSERT INTO platform_admins (user_id) 
      VALUES ('4c166ebb-96d6-4d0c-b381-e107ce4e304f')
      ON CONFLICT (user_id) DO NOTHING;
    `;

    const { error } = await supabaseAdmin.rpc('exec_sql', { sql_text: sql });
    
    if (error) {
      // Try individual statements if rpc doesn't exist
      // Fallback: insert platform_admin directly
      const { error: paError } = await supabaseAdmin
        .from("platform_admins")
        .upsert({ user_id: "4c166ebb-96d6-4d0c-b381-e107ce4e304f" }, { onConflict: "user_id" });
      
      results.push(paError ? `platform_admins error: ${paError.message}` : "platform_admins: UjangRembo31 added");
      results.push(`RPC exec_sql not available: ${error.message}`);
      results.push("Please run the SQL migration manually via Supabase Dashboard SQL Editor");
    } else {
      results.push("All policies applied successfully");
    }

    return new Response(
      JSON.stringify({ results }),
      { status: 200, headers: corsHeaders }
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: corsHeaders }
    );
  }
});
