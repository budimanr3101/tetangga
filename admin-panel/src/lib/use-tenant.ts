'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { getActiveTenantId, setActiveTenantId } from '@/lib/tenant-context';

/**
 * Hook that returns the active tenant ID for queries.
 * 
 * For platform admins: uses localStorage (can switch without affecting profile)
 * For regular admins: uses their profile's tenant_id
 * 
 * Returns null while loading.
 */
export function useTenantId(): string | null {
  const [tenantId, setTenantId] = useState<string | null>(null);

  useEffect(() => {
    async function resolve() {
      // Check localStorage first (platform admin override)
      const stored = getActiveTenantId();
      if (stored) {
        setTenantId(stored);
        return;
      }

      // Fallback: get from profile
      const supabase = createClient();
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;

      const { data: profile } = await supabase
        .from('profiles')
        .select('tenant_id')
        .eq('id', user.id)
        .single();

      if (profile?.tenant_id) {
        setTenantId(profile.tenant_id);
        // Also store in localStorage for consistency
        setActiveTenantId(profile.tenant_id);
      }
    }

    resolve();
  }, []);

  return tenantId;
}
