'use client';

import Link from 'next/link';
import { usePathname, useRouter } from 'next/navigation';
import { useState } from 'react';
import { createClient } from '@/lib/supabase/client';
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
      <div className="px-4 py-5 border-b border-[#E5E7EB]">
        <h2 className="text-lg font-semibold text-[#111827] truncate">{tenantName}</h2>
        <p className="text-xs text-[#6B7280] mt-0.5">Admin Panel</p>
      </div>

      {/* Main nav */}
      <nav className="flex-1 px-3 py-4 space-y-1 overflow-y-auto">
        {NAV_ITEMS.map((item) => {
          const Icon = item.icon;
          const active = isActive(item.href);
          return (
            <Link
              key={item.href}
              href={item.href}
              onClick={() => setMobileOpen(false)}
              className={`flex items-center gap-3 px-3 py-2.5 rounded-btn text-sm font-medium transition-colors ${
                active
                  ? 'bg-primary/10 text-primary'
                  : 'text-[#6B7280] hover:bg-[#F3F4F6] hover:text-[#111827]'
              }`}
            >
              <Icon className="w-5 h-5 flex-shrink-0" />
              {item.label}
            </Link>
          );
        })}

        {/* Platform section (super admin only) */}
        {isPlatformAdmin && (
          <>
            <div className="pt-4 pb-2 px-3">
              <p className="text-xs font-medium text-[#9CA3AF] uppercase tracking-wider">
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
                  className={`flex items-center gap-3 px-3 py-2.5 rounded-btn text-sm font-medium transition-colors ${
                    active
                      ? 'bg-primary/10 text-primary'
                      : 'text-[#6B7280] hover:bg-[#F3F4F6] hover:text-[#111827]'
                  }`}
                >
                  <Icon className="w-5 h-5 flex-shrink-0" />
                  {item.label}
                </Link>
              );
            })}
          </>
        )}
      </nav>

      {/* Logout button */}
      <div className="px-3 py-4 border-t border-[#E5E7EB]">
        <button
          onClick={handleLogout}
          className="flex items-center gap-3 px-3 py-2.5 rounded-btn text-sm font-medium text-[#6B7280] hover:bg-red-50 hover:text-error transition-colors w-full"
        >
          <ArrowRightOnRectangleIcon className="w-5 h-5 flex-shrink-0" />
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
        className="lg:hidden fixed top-4 left-4 z-50 p-2 rounded-btn bg-white shadow-card border border-[#E5E7EB]"
        aria-label="Open menu"
      >
        <Bars3Icon className="w-5 h-5 text-[#111827]" />
      </button>

      {/* Mobile overlay */}
      {mobileOpen && (
        <div
          className="lg:hidden fixed inset-0 z-40 bg-black/30"
          onClick={() => setMobileOpen(false)}
        />
      )}

      {/* Mobile sidebar */}
      <aside
        className={`lg:hidden fixed inset-y-0 left-0 z-50 w-64 bg-white border-r border-[#E5E7EB] flex flex-col transform transition-transform duration-200 ${
          mobileOpen ? 'translate-x-0' : '-translate-x-full'
        }`}
      >
        <button
          type="button"
          onClick={() => setMobileOpen(false)}
          className="absolute top-4 right-4 p-1"
          aria-label="Close menu"
        >
          <XMarkIcon className="w-5 h-5 text-[#6B7280]" />
        </button>
        {navContent}
      </aside>

      {/* Desktop sidebar */}
      <aside className="hidden lg:flex lg:flex-col lg:w-64 lg:fixed lg:inset-y-0 bg-white border-r border-[#E5E7EB]">
        {navContent}
      </aside>
    </>
  );
}
