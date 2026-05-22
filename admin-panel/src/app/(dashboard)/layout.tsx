import { Sidebar } from '@/components/sidebar';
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

  // Get user roles and tenant info
  const userId = user.id;

  const { data: roles } = await supabase
    .from('user_roles')
    .select('role_name')
    .eq('user_id', userId);

  const isAdmin = roles?.some(
    (r) => r.role_name === 'admin' || r.role_name === 'super_admin'
  );

  if (!isAdmin) {
    redirect('/login');
  }

  const isPlatformAdmin = roles?.some(r => r.role_name === 'super_admin') ?? false;

  // Get tenant name
  const { data: profile } = await supabase
    .from('profiles')
    .select('tenant_id')
    .eq('id', userId)
    .single();

  // Get tenant name — check for platform admin override via cookie/header
  let tenantName = 'Komunitas';
  let effectiveTenantId = profile?.tenant_id;

  // Note: localStorage is client-side only. Layout is server-side.
  // The sidebar will show profile's tenant name. Client-side pages use useTenantId() for data.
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
      <Sidebar isPlatformAdmin={isPlatformAdmin} tenantName={tenantName} />
      <main className="lg:pl-64">
        <div className="px-4 sm:px-6 lg:px-8 py-6 pt-16 lg:pt-8">
          {children}
        </div>
      </main>
    </div>
  );
}
