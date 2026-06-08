/**
 * Tenant context for platform admins.
 * 
 * Platform admins can "observe" any tenant without changing their own profile.
 * The active tenant ID is stored in localStorage so it persists across page loads.
 * Tenant admins should not trust this value; they always use their profile tenant.
 * 
 * Regular admins always use their own profile's tenant_id.
 */

const STORAGE_KEY = 'tetangga_active_tenant_id';

export function getActiveTenantId(): string | null {
  if (typeof window === 'undefined') return null;
  return localStorage.getItem(STORAGE_KEY);
}

export function setActiveTenantId(tenantId: string): void {
  if (typeof window === 'undefined') return;
  localStorage.setItem(STORAGE_KEY, tenantId);
}

export function clearActiveTenantId(): void {
  if (typeof window === 'undefined') return;
  localStorage.removeItem(STORAGE_KEY);
}
