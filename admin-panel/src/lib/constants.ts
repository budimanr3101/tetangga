// Shared constants for the admin panel

export const NAV_ITEMS = [
  { label: 'Dashboard', href: '/', icon: 'HomeIcon' },
  { label: 'Warga', href: '/residents', icon: 'UsersIcon' },
  { label: 'Pengumuman', href: '/announcements', icon: 'MegaphoneIcon' },
  { label: 'Iuran', href: '/iuran', icon: 'BanknotesIcon' },
  { label: 'Modul', href: '/modules', icon: 'CubeIcon' },
  { label: 'Tags', href: '/tags', icon: 'TagIcon' },
  { label: 'Pengaturan', href: '/settings', icon: 'Cog6ToothIcon' },
] as const;

export const PLATFORM_NAV_ITEMS = [
  { label: 'Tenants', href: '/platform/tenants', icon: 'BuildingOfficeIcon' },
  { label: 'Transfer Log', href: '/platform/transfers', icon: 'ArrowsRightLeftIcon' },
] as const;
