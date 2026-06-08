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
  ArrowLeftStartOnRectangleIcon,
  QuestionMarkCircleIcon,
} from '@heroicons/react/24/outline';
import { ConfirmDialog } from '@/components/confirm-dialog';

const NAV_ITEMS = [
  { label: 'Dashboard', href: '/', icon: HomeIcon },
  { label: 'Warga', href: '/residents', icon: UsersIcon },
  { label: 'Pengumuman', href: '/announcements', icon: MegaphoneIcon },
  { label: 'Iuran', href: '/iuran', icon: BanknotesIcon },
  { label: 'Tags', href: '/tags', icon: TagIcon },
  { label: 'Pengaturan', href: '/settings', icon: Cog6ToothIcon },
];

const PLATFORM_NAV_ITEMS = [
  { label: 'Modules', href: '/modules', icon: CubeIcon },
  { label: 'Pilih Komunitas', href: '/platform/switch', icon: ArrowPathIcon },
  { label: 'Komunitas', href: '/platform/tenants', icon: BuildingOfficeIcon },
  { label: 'Transfer', href: '/platform/transfers', icon: ArrowsRightLeftIcon },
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
  const [currentUser, setCurrentUser] = useState<{
    name: string;
    email: string;
    role: string;
  } | null>(null);
  const [logoutOpen, setLogoutOpen] = useState(false);
  const [loggingOut, setLoggingOut] = useState(false);

  // Lock body scroll when mobile sidebar is open
  useEffect(() => {
    if (mobileOpen) {
      document.body.style.overflow = 'hidden';
    } else {
      document.body.style.overflow = '';
    }
    return () => { document.body.style.overflow = ''; };
  }, [mobileOpen]);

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

      let roleLabel = 'Admin';
      if (isPlatformAdmin) {
        roleLabel = 'Platform Admin';
      } else {
        const { data: roles } = await supabase
          .from('user_roles')
          .select('role_name')
          .eq('user_id', user.id);
        const roleNames = (roles ?? []).map((r: { role_name: string }) => r.role_name);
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
      if (!isPlatformAdmin) {
        setHasTenant(true);
        setDisplayTenantName(tenantName);
        return;
      }

      const storedId = getActiveTenantId();

      if (!storedId) {
        setHasTenant(false);
        setDisplayTenantName('Admin Panel');
        return;
      }

      const supabase = createClient();
      const { data: tenant } = await supabase
        .from('tenants')
        .select('id, name, settings')
        .eq('id', storedId)
        .single();

      if (!tenant || (tenant.settings as any)?.deactivated_at) {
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
    setLoggingOut(true);
    const supabase = createClient();
    await supabase.auth.signOut();
    setLoggingOut(false);
    setLogoutOpen(false);
    router.push('/login');
    router.refresh();
  }

  function NavItem({ item }: { item: (typeof NAV_ITEMS)[0] }) {
    const Icon = item.icon;
    const active = isActive(item.href);
    return (
      <Link
        href={item.href}
        prefetch={true}
        onClick={() => setMobileOpen(false)}
        className={`group relative flex items-center gap-3 pl-3.5 pr-3 py-2.5 rounded-btn text-[13px] font-medium transition-all duration-200 cursor-pointer active:scale-[0.98] select-none
          ${active
            ? 'bg-sidebar-active text-white shadow-[inset_2px_0_0_rgba(13,148,136,0.5)]'
            : 'text-sidebar-muted hover:bg-sidebar-hover hover:text-white hover:translate-x-0.5'
          }`}
        aria-current={active ? 'page' : undefined}
      >
        <div className={`w-7 h-7 rounded-lg flex items-center justify-center transition-colors duration-200 shrink-0 ${active ? 'bg-primary/20' : 'bg-transparent group-hover:bg-white/5'}`}>
          <Icon className={`w-[17px] h-[17px] transition-colors duration-200 ${active ? 'text-primary-light' : 'text-sidebar-muted group-hover:text-white'}`} />
        </div>
        <span className="relative">
          {item.label}
          {active && (
            <span className="absolute -bottom-0.5 left-0 right-0 h-[1.5px] bg-primary-light rounded-full opacity-50" />
          )}
        </span>
      </Link>
    );
  }

  function PlatformNavItem({ item }: { item: (typeof PLATFORM_NAV_ITEMS)[0] }) {
    const Icon = item.icon;
    const active = isActive(item.href);
    return (
      <Link
        href={item.href}
        prefetch={true}
        onClick={() => setMobileOpen(false)}
        className={`group relative flex items-center gap-3 pl-3.5 pr-3 py-2.5 rounded-btn text-[13px] font-medium transition-all duration-200 cursor-pointer active:scale-[0.98] select-none
          ${active
            ? 'bg-sidebar-active text-white shadow-[inset_2px_0_0_rgba(13,148,136,0.5)]'
            : 'text-sidebar-muted hover:bg-sidebar-hover hover:text-white hover:translate-x-0.5'
          }`}
        aria-current={active ? 'page' : undefined}
      >
        <div className={`w-7 h-7 rounded-lg flex items-center justify-center transition-colors duration-200 shrink-0 ${active ? 'bg-primary/20' : 'bg-transparent group-hover:bg-white/5'}`}>
          <Icon className={`w-[17px] h-[17px] transition-colors duration-200 ${active ? 'text-primary-light' : 'text-sidebar-muted group-hover:text-white'}`} />
        </div>
        <span className="relative">
          {item.label}
          {active && (
            <span className="absolute -bottom-0.5 left-0 right-0 h-[1.5px] bg-primary-light rounded-full opacity-50" />
          )}
        </span>
      </Link>
    );
  }

  const navContent = (
    <>
      {/* Header */}
      <div className="px-5 pt-6 pb-5 border-b border-sidebar-border">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 rounded-btn bg-primary flex items-center justify-center flex-shrink-0 shadow-[0_0_12px_rgba(13,148,136,0.4)] ring-1 ring-white/10">
            <span className="text-white font-bold text-sm">
              {displayTenantName.charAt(0).toUpperCase()}
            </span>
          </div>
          <div className="min-w-0 flex-1">
            <h2 className="text-sm font-bold text-white tracking-tight truncate">{displayTenantName}</h2>
            <p className="text-[11px] text-sidebar-muted font-medium mt-0.5">
              {hasTenant ? 'Admin Panel' : 'Platform Admin'}
            </p>
          </div>
        </div>
      </div>

      {/* Main nav */}
      <nav className="flex-1 px-2.5 py-4 overflow-y-auto overflow-x-hidden" aria-label="Main navigation">
        {/* Tenant-specific nav items */}
        {hasTenant && (
          <div className="space-y-0.5">
            {NAV_ITEMS.map(item => <NavItem key={item.href} item={item} />)}
          </div>
        )}

        {/* Platform section (super admin only) */}
        {isPlatformAdmin && (
          <div className="mt-6">
            <div className="flex items-center gap-3 px-1 mb-2.5">
              <div className="h-px flex-1 bg-sidebar-border" />
              <p className="text-[10px] font-bold text-sidebar-muted uppercase tracking-[0.12em]">Platform</p>
              <div className="h-px flex-1 bg-sidebar-border" />
            </div>
            <div className="space-y-0.5">
              {PLATFORM_NAV_ITEMS.map(item => <PlatformNavItem key={item.href} item={item} />)}
            </div>
          </div>
        )}
      </nav>

      {/* Bottom: User + Logout */}
      <div className="px-2.5 py-4 border-t border-sidebar-border space-y-2">
        {currentUser && (
          <div className="flex items-center gap-3 px-2.5 py-2.5 rounded-btn bg-white/[0.06] border border-white/[0.06]">
            <div className="w-9 h-9 rounded-btn bg-primary/20 ring-1 ring-primary/20 flex items-center justify-center flex-shrink-0">
              <span className="text-xs font-bold text-primary-light">
                {currentUser.name.charAt(0).toUpperCase()}
              </span>
            </div>
            <div className="min-w-0 flex-1">
              <p className="text-[12px] font-semibold text-white truncate">{currentUser.name}</p>
              <p className="text-[10px] text-sidebar-muted truncate">{currentUser.role}</p>
            </div>
          </div>
        )}
        <button
          onClick={() => setLogoutOpen(true)}
          className="flex items-center gap-3 pl-3.5 pr-3 py-2.5 rounded-btn text-[13px] font-medium text-sidebar-muted
            hover:bg-red-500/10 hover:text-red-400 hover:translate-x-0.5
            active:scale-[0.98] transition-all duration-200 w-full cursor-pointer select-none"
        >
          <ArrowRightOnRectangleIcon className="w-[17px] h-[17px] flex-shrink-0" />
          Keluar
        </button>

        {/* Logout confirm dialog */}
        <ConfirmDialog
          open={logoutOpen}
          onClose={() => setLogoutOpen(false)}
          onConfirm={handleLogout}
          title="Keluar?"
          message={`Anda yakin ingin keluar dari aplikasi${currentUser ? ` sebagai ${currentUser.name}` : ''}?`}
          confirmLabel="Keluar"
          variant="destructive"
          loading={loggingOut}
        />
      </div>
    </>
  );

  return (
    <>
      {/* Mobile hamburger */}
      <button
        type="button"
        onClick={() => setMobileOpen(true)}
        className="lg:hidden fixed top-4 left-4 z-50 p-2.5 rounded-btn bg-white shadow-card-hover border border-border cursor-pointer
          active:scale-[0.96] transition-all duration-150"
        aria-label="Open menu"
      >
        <Bars3Icon className="w-5 h-5 text-text-primary" />
      </button>

      {/* Mobile overlay */}
      {mobileOpen && (
        <div
          className="lg:hidden fixed inset-0 z-40 bg-black/50 backdrop-blur-sm animate-fade-in"
          onClick={() => setMobileOpen(false)}
          aria-hidden="true"
        />
      )}

      {/* Mobile sidebar */}
      <aside
        className={`lg:hidden fixed inset-y-0 left-0 z-50 w-64 bg-sidebar flex flex-col
          transition-all duration-300 ease-out
          ${mobileOpen ? 'translate-x-0' : '-translate-x-full'}`}
        style={{ boxShadow: mobileOpen ? '8px 0 24px rgba(0,0,0,0.2)' : undefined }}
        aria-label="Sidebar navigation"
      >
        <button
          type="button"
          onClick={() => setMobileOpen(false)}
          className="absolute top-5 right-4 p-1.5 rounded-lg text-sidebar-muted hover:text-white hover:bg-white/10 cursor-pointer transition-colors duration-150"
          aria-label="Close menu"
        >
          <XMarkIcon className="w-5 h-5" />
        </button>
        {navContent}
      </aside>

      {/* Desktop sidebar */}
      <aside
        className="hidden lg:flex lg:flex-col lg:w-64 lg:fixed lg:inset-y-0 bg-sidebar"
        style={{ boxShadow: '2px 0 16px rgba(0,0,0,0.12)' }}
        aria-label="Sidebar navigation"
      >
        {navContent}
      </aside>
    </>
  );
}
