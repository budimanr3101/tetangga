'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { useState, useEffect } from 'react';
import { createClient } from '@/lib/supabase/client';
import { getActiveTenantId } from '@/lib/tenant-context';
import {
  HomeIcon,
  UsersIcon,
  MegaphoneIcon,
  BanknotesIcon,
  CubeIcon,
  TagIcon,
  Cog6ToothIcon,
  BuildingOfficeIcon,
  ArrowsRightLeftIcon,
  ArrowPathIcon,
  Bars3Icon,
  XMarkIcon,
  ArrowRightOnRectangleIcon,
} from '@heroicons/react/24/outline';

const NAV_ITEMS = [
  { label: 'Dashboard', href: '/', icon: HomeIcon },
  { label: 'Warga', href: '/residents', icon: UsersIcon },
  { label: 'Pengumuman', href: '/announcements', icon: MegaphoneIcon },
  { label: 'Iuran', href: '/iuran', icon: BanknotesIcon },
  { label: 'Modul', href: '/modules', icon: CubeIcon },
  { label: 'Tags', href: '/tags', icon: TagIcon },
  { label: 'Pengaturan', href: '/settings', icon: Cog6ToothIcon },
];

const PLATFORM_NAV_ITEMS = [
  { label: 'Switch Tenant', href: '/platform/switch', icon: ArrowPathIcon },
  { label: 'Tenants', href: '/platform/tenants', icon: BuildingOfficeIcon },
  { label: 'Transfer Log', href: '/platform/transfers', icon: ArrowsRightLeftIcon },
];

interface SidebarProps {
  isPlatformAdmin?: boolean;
  tenantName?: string;
}

export function Sidebar({ isPlatformAdmin = false, tenantName = 'Komunitas' }: SidebarProps) {
  const pathname = usePathname();
  const router = useRouter();
  const [mobileOpen, setMobileOpen] = useState(false);
  const [displayTenantName, setDisplayTenantName] = useState(tenantName);
  const [hasTenant, setHasTenant] = useState<boolean>(true);

  // Currently logged-in user — shown at the bottom of the sidebar so the admin
  // always knows which account they're operating as (useful when juggling
  // multiple admin / platform accounts).
  const [currentUser, setCurrentUser] = useState<{
    name: string;
    email: string;
    role: string;
  } | null>(null);

  useEffect(() => {
    async function loadCurrentUser() {
      const supabase = createClient();
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;

      const { data: profile } = await supabase
        .from('profiles')
        .select('display_name')
        .eq('id', user.id)
        .maybeSingle();

      // Resolve the highest-privilege role label for display.
      let roleLabel = 'Admin';
      if (isPlatformAdmin) {
        roleLabel = 'Platform Admin';
      } else {
        const { data: roles } = await supabase
          .from('user_roles')
          .select('role_name')
          .eq('user_id', user.id);
        const roleNames = (roles ?? []).map(r => r.role_name as string);
        if (roleNames.includes('super_admin')) roleLabel = 'Super Admin';
        else if (roleNames.includes('admin')) roleLabel = 'Admin';
        else if (roleNames.length > 0) roleLabel = roleNames[0];
      }

      setCurrentUser({
        name: (profile?.display_name as string) || user.email?.split('@')[0] || 'Pengguna',
        email: user.email ?? '',
        role: roleLabel,
      });
    }
    loadCurrentUser();
  }, [isPlatformAdmin]);

  useEffect(() => {
    async function checkTenant() {
      const storedId = getActiveTenantId();

      if (!storedId) {
        // No tenant stored — for platform admins, show "Admin Panel"
        if (isPlatformAdmin) {
          setHasTenant(false);
          setDisplayTenantName('Admin Panel');
        }
        return;
      }

      // Validate the stored tenant is still active
      const supabase = createClient();
      const { data: tenant } = await supabase
        .from('tenants')
        .select('id, name, settings')
        .eq('id', storedId)
        .single();

      if (!tenant || (tenant.settings as any)?.deactivated_at) {
        // Tenant deactivated or not found
        setHasTenant(false);
        setDisplayTenantName('Admin Panel');
        return;
      }

      setHasTenant(true);
      setDisplayTenantName(tenant.name);
    }

    checkTenant();
  }, [isPlatformAdmin, tenantName]);

  const isActive = (href: string) => {
    if (href === '/') return pathname === '/';
    return pathname.startsWith(href);
  };

  async function handleLogout() {
    const supabase = createClient();
    await supabase.auth.signOut();
    router.push('/login');
    router.refresh();
  }

  const navContent = (
    <>
      {/* Header */}
      <div className="px-5 py-6 border-b border-sidebar-border">
        <div className="flex items-center gap-3">
          <div className="w-9 h-9 rounded-btn bg-gradient-to-br from-primary-light to-primary-dark flex items-center justify-center flex-shrink-0 shadow-sm ring-1 ring-white/10">
            <span className="text-white font-bold text-sm">
              {displayTenantName.charAt(0).toUpperCase()}
            </span>
          </div>
          <div className="min-w-0">
            <h2 className="text-sm font-semibold text-white truncate">{displayTenantName}</h2>
            <p className="text-xs text-sidebar-muted">
              {hasTenant ? 'Admin Panel' : 'Platform Admin'}
            </p>
          </div>
        </div>
      </div>

      {/* Main nav */}
      <nav className="flex-1 px-3 py-4 space-y-0.5 overflow-y-auto" aria-label="Main navigation">
        {/* Tenant-specific nav items — only show when a tenant is active */}
        {hasTenant && NAV_ITEMS.map((item) => {
          const Icon = item.icon;
          const active = isActive(item.href);
          return (
            <Link
              key={item.href}
              href={item.href}
              onClick={() => setMobileOpen(false)}
              className={`group relative flex items-center gap-3 px-3 py-2.5 rounded-btn text-sm font-medium transition-colors duration-150 cursor-pointer ${
                active
                  ? 'bg-white/10 text-white'
                  : 'text-slate-400 hover:bg-sidebar-hover hover:text-white'
              }`}
              aria-current={active ? 'page' : undefined}
            >
              {active && (
                <span className="absolute left-0 top-1/2 -translate-y-1/2 h-5 w-1 rounded-r-full bg-primary-light" aria-hidden="true" />
              )}
              <Icon className={`w-[18px] h-[18px] flex-shrink-0 ${active ? 'text-primary-light' : 'text-slate-500 group-hover:text-slate-300'}`} />
              {item.label}
            </Link>
          );
        })}

        {/* Platform section (super admin only) */}
        {isPlatformAdmin && (
          <>
            <div className="pt-5 pb-2 px-3">
              <p className="text-[11px] font-semibold text-sidebar-muted uppercase tracking-wider">
                Platform
              </p>
            </div>
            {PLATFORM_NAV_ITEMS.map((item) => {
              const Icon = item.icon;
              const active = isActive(item.href);
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  onClick={() => setMobileOpen(false)}
                  className={`group relative flex items-center gap-3 px-3 py-2.5 rounded-btn text-sm font-medium transition-colors duration-150 cursor-pointer ${
                    active
                      ? 'bg-white/10 text-white'
                      : 'text-slate-400 hover:bg-sidebar-hover hover:text-white'
                  }`}
                  aria-current={active ? 'page' : undefined}
                >
                  {active && (
                    <span className="absolute left-0 top-1/2 -translate-y-1/2 h-5 w-1 rounded-r-full bg-primary-light" aria-hidden="true" />
                  )}
                  <Icon className={`w-[18px] h-[18px] flex-shrink-0 ${active ? 'text-primary-light' : 'text-slate-500 group-hover:text-slate-300'}`} />
                  {item.label}
                </Link>
              );
            })}
          </>
        )}
      </nav>

      {/* Logout button + current user */}
      <div className="px-3 py-4 border-t border-sidebar-border space-y-2">
        {currentUser && (
          <div className="flex items-center gap-3 px-3 py-2 rounded-btn bg-white/5">
            <div className="w-8 h-8 rounded-full bg-primary/20 flex items-center justify-center flex-shrink-0">
              <span className="text-xs font-semibold text-white">
                {currentUser.name.charAt(0).toUpperCase()}
              </span>
            </div>
            <div className="min-w-0 flex-1">
              <p className="text-xs font-medium text-white truncate">{currentUser.name}</p>
              <p className="text-[10px] text-sidebar-muted truncate">{currentUser.role}</p>
            </div>
          </div>
        )}
        <button
          onClick={handleLogout}
          className="flex items-center gap-3 px-3 py-2.5 rounded-btn text-sm font-medium text-slate-400 hover:bg-red-500/10 hover:text-red-400 transition-colors duration-150 w-full cursor-pointer"
        >
          <ArrowRightOnRectangleIcon className="w-[18px] h-[18px] flex-shrink-0" />
          Keluar
        </button>
      </div>
    </>
  );

  return (
    <>
      {/* Mobile hamburger button */}
      <button
        type="button"
        onClick={() => setMobileOpen(true)}
        className="lg:hidden fixed top-4 left-4 z-50 p-2.5 rounded-btn bg-white shadow-card border border-border cursor-pointer focus-ring"
        aria-label="Open menu"
      >
        <Bars3Icon className="w-5 h-5 text-text-primary" />
      </button>

      {/* Mobile overlay */}
      {mobileOpen && (
        <div
          className="lg:hidden fixed inset-0 z-40 bg-black/40 backdrop-blur-sm animate-fade-in"
          onClick={() => setMobileOpen(false)}
          aria-hidden="true"
        />
      )}

      {/* Mobile sidebar */}
      <aside
        className={`lg:hidden fixed inset-y-0 left-0 z-50 w-64 bg-sidebar flex flex-col transform transition-transform duration-200 ease-out ${
          mobileOpen ? 'translate-x-0' : '-translate-x-full'
        }`}
        aria-label="Sidebar navigation"
      >
        <button
          type="button"
          onClick={() => setMobileOpen(false)}
          className="absolute top-5 right-4 p-1 cursor-pointer"
          aria-label="Close menu"
        >
          <XMarkIcon className="w-5 h-5 text-sidebar-muted" />
        </button>
        {navContent}
      </aside>

      {/* Desktop sidebar */}
      <aside
        className="hidden lg:flex lg:flex-col lg:w-64 lg:fixed lg:inset-y-0 bg-sidebar shadow-sidebar"
        aria-label="Sidebar navigation"
      >
        {navContent}
      </aside>
    </>
  );
}
