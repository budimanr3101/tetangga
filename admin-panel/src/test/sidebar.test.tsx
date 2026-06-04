// @ts-nocheck
import { render, screen } from '@testing-library/react';
import { describe, it, expect, vi } from 'vitest';
import { Sidebar } from '@/components/sidebar';

vi.mock('next/navigation', () => ({
  usePathname: () => '/',
  useRouter: () => ({ push: vi.fn(), refresh: vi.fn() }),
}));

vi.mock('@/lib/supabase/client', () => ({
  createClient: () => ({
    auth: { signOut: vi.fn().mockResolvedValue({}) },
  }),
}));

describe('Sidebar', () => {
  it('renders main navigation items', () => {
    render(<Sidebar tenantName="Test Community" />);

    // Sidebar renders both mobile + desktop, so use getAllBy
    expect(screen.getAllByText('Test Community').length).toBeGreaterThan(0);
    expect(screen.getAllByText('Dashboard').length).toBeGreaterThan(0);
    expect(screen.getAllByText('Warga').length).toBeGreaterThan(0);
    expect(screen.getAllByText('Pengumuman').length).toBeGreaterThan(0);
    expect(screen.getAllByText('Iuran').length).toBeGreaterThan(0);
    expect(screen.getAllByText('Modul').length).toBeGreaterThan(0);
    expect(screen.getAllByText('Tags').length).toBeGreaterThan(0);
    expect(screen.getAllByText('Pengaturan').length).toBeGreaterThan(0);
  });

  it('does not show platform section for non-platform admins', () => {
    render(<Sidebar isPlatformAdmin={false} tenantName="Test" />);

    expect(screen.queryByText('Platform')).not.toBeInTheDocument();
    expect(screen.queryByText('Tenants')).not.toBeInTheDocument();
  });

  it('shows platform section for platform admins', () => {
    render(<Sidebar isPlatformAdmin={true} tenantName="Test" />);

    expect(screen.getAllByText('Platform').length).toBeGreaterThan(0);
    expect(screen.getAllByText('Tenants').length).toBeGreaterThan(0);
    expect(screen.getAllByText('Transfer Log').length).toBeGreaterThan(0);
  });
});
