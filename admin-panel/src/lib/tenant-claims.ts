import type { SupabaseClient, User } from '@supabase/supabase-js';

/**
 * Keep the authenticated JWT tenant claim aligned with the tenant selected by
 * a platform admin. Several RLS policies use get_tenant_id(), so localStorage
 * alone is not enough; the session must be refreshed after app_metadata changes.
 */
export async function syncTenantClaims(
  supabase: SupabaseClient,
  tenantId: string,
  user?: User | null
) {
  const activeUser = user ?? (await supabase.auth.getUser()).data.user;
  if (!activeUser) return;

  if (activeUser.app_metadata?.tenant_id === tenantId) {
    return;
  }

  const { error: claimsError } = await supabase.functions.invoke('set-claims', {
    body: { user_id: activeUser.id, tenant_id: tenantId },
  });

  if (claimsError) {
    throw new Error(claimsError.message);
  }

  const { error: refreshError } = await supabase.auth.refreshSession();
  if (refreshError) {
    throw new Error(refreshError.message);
  }
}
