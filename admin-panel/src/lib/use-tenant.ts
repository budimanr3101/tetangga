'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { getActiveTenantId, setActiveTenantId, clearActiveTenantId } from '@/lib/tenant-context';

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

      // Check localStorage first (platform admin override)
      const stored = getActiveTenantId();
      if (stored) {
        // Validate that the stored tenant is still active
        const { data: tenant } = await supabase
          .from('tenants')
          .select('id, settings')
          .eq('id', stored)
          .single();

        if (!tenant || (tenant.settings as any)?.deactivated_at) {
          // Tenant is deactivated or doesn't exist — clear it
          clearActiveTenantId();
          setTenantId(null);
          return;
        }

        setTenantId(stored);
        return;
      }

      // Fallback: get from profile
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;

      const { data: profile } = await supabase
        .from('profiles')
        .select('tenant_id')
        .eq('id', user.id)
        .single();

      if (profile?.tenant_id) {
        // Validate that the profile's tenant is still active
        const { data: tenant } = await supabase
          .from('tenants')
          .select('id, settings')
          .eq('id', profile.tenant_id)
          .single();

        if (!tenant || (tenant.settings as any)?.deactivated_at) {
          // Tenant is deactivated — don't set it
          setTenantId(null);
          return;
        }

        setTenantId(profile.tenant_id);
        // Also store in localStorage for consistency
        setActiveTenantId(profile.tenant_id);
      }
    }

    resolve();
  }, []);

  return tenantId;
}
