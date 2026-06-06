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
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;

      // Check if user is a platform admin (super_admin or in platform_admins table)
      const { data: roles } = await supabase
        .from('user_roles')
        .select('role_name')
        .eq('user_id', user.id);
      const isSuperAdmin = roles?.some((r: { role_name: string }) => r.role_name === 'super_admin') ?? false;
      let isPlatformAdmin = isSuperAdmin;
      if (!isPlatformAdmin) {
        const { data: pa } = await supabase.from('platform_admins').select('*').eq('user_id', user.id);
        isPlatformAdmin = !!pa && pa.length > 0;
      }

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
          setTenantId(stored);
        } else {
          setTenantId(null);
        }
        return;
      }

      // Regular admin: check localStorage first (in case they switched), then fallback to profile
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
        setTenantId(stored);
        return;
      }

      // Fallback: get from profile
      const { data: profile } = await supabase
        .from('profiles')
        .select('tenant_id')
        .eq('id', user.id)
        .single();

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
      }
    }

    resolve();
  }, []);

  return tenantId;
}
