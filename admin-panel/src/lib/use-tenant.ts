'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { getActiveTenantId, setActiveTenantId, clearActiveTenantId } from '@/lib/tenant-context';
import { syncTenantClaims } from '@/lib/tenant-claims';

/**
 * Hook that returns the active tenant ID for queries.
 * 
 * For platform admins: uses localStorage (can switch without affecting profile)
 * For regular admins: uses their profile's tenant_id
 * 
 * Validates that the stored tenant is still active (not deactivated).
 * If the stored tenant is deactivated, clears it and returns null.
 * 
 * Returns null while loading or when no tenant is selected.
 */
export function useTenantId(): string | null {
  const [tenantId, setTenantId] = useState<string | null>(null);

  useEffect(() => {
    async function resolve() {
      const supabase = createClient();
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;

      const { data: platformAdmin } = await supabase
        .from('platform_admins')
        .select('user_id')
        .eq('user_id', user.id)
        .maybeSingle();
      const isPlatformAdmin = !!platformAdmin;

      // Platform admins MUST use localStorage override — their profile tenant_id is the platform tenant
      // and won't have any real data. If localStorage is empty they need to switch.
      if (isPlatformAdmin) {
        const stored = getActiveTenantId();
        if (stored) {
          const { data: tenant } = await supabase
            .from('tenants')
            .select('id, settings')
            .eq('id', stored)
            .single();
          if (!tenant || (tenant.settings as any)?.deactivated_at) {
            clearActiveTenantId();
            setTenantId(null);
            return;
          }
          try {
            await syncTenantClaims(supabase, stored, user);
          } catch (error) {
            console.warn('Failed to sync tenant claims:', error);
          }
          setTenantId(stored);
        } else {
          setTenantId(null);
        }
        return;
      }

      // Regular tenant admin: always use profile tenant_id. This prevents a
      // stale platform-admin localStorage value from changing tenant-admin data.
      const { data: profile } = await supabase
        .from('profiles')
        .select('tenant_id')
        .eq('id', user.id)
        .maybeSingle();

      if (profile?.tenant_id) {
        const { data: tenant } = await supabase
          .from('tenants')
          .select('id, settings')
          .eq('id', profile.tenant_id)
          .single();
        if (!tenant || (tenant.settings as any)?.deactivated_at) {
          setTenantId(null);
          return;
        }
        setTenantId(profile.tenant_id);
        setActiveTenantId(profile.tenant_id);
      } else {
        clearActiveTenantId();
        setTenantId(null);
      }
    }

    resolve();
  }, []);

  return tenantId;
}
