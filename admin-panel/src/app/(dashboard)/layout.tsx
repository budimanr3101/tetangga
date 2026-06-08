import { Sidebar } from '@/components/sidebar';
import RouteLoadingIndicator from '@/components/route-loading-indicator';
import { createServerSupabaseClient } from '@/lib/supabase/server';
import { redirect } from 'next/navigation';

export default async function DashboardLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const supabase = createServerSupabaseClient();

  const { data: { user } } = await supabase.auth.getUser();

  if (!user) {
    redirect('/login');
  }

  // Parallel fetch: roles, profile, tenant name
  const userId = user.id;

  const [rolesResult, profileResult, platformAdminResult] = await Promise.all([
    supabase.from('user_roles').select('role_name').eq('user_id', userId),
    supabase.from('profiles').select('tenant_id').eq('id', userId).maybeSingle(),
    supabase.from('platform_admins').select('user_id').eq('user_id', userId).maybeSingle(),
  ]);

  const roles = rolesResult.data ?? [];
  const profile = profileResult.data;
  const isPlatformAdmin = !!platformAdminResult.data;

  const isTenantAdmin = roles.some(
    (r) => r.role_name === 'admin' || r.role_name === 'super_admin'
  );

  if (!isTenantAdmin && !isPlatformAdmin) {
    redirect('/login');
  }

  // Get tenant name in parallel if needed
  let tenantName = isPlatformAdmin ? 'Admin Panel' : 'Komunitas';
  let effectiveTenantId = profile?.tenant_id;

  if (effectiveTenantId) {
    const { data: tenant } = await supabase
      .from('tenants')
      .select('name')
      .eq('id', effectiveTenantId)
      .single();
    tenantName = tenant?.name ?? 'Komunitas';
  }

  return (
    <div className="min-h-screen bg-background">
      <RouteLoadingIndicator />
      <Sidebar isPlatformAdmin={isPlatformAdmin} tenantName={tenantName} />
      <main className="lg:pl-64">
        <div className="px-4 sm:px-6 lg:px-8 py-6 pt-16 lg:pt-8">
          {children}
        </div>
      </main>
    </div>
  );
}
