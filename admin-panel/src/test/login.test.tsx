import { render, screen } from '@testing-library/react';
import { describe, it, expect, vi } from 'vitest';

vi.mock('next/navigation', () => ({
  useRouter: () => ({ push: vi.fn(), refresh: vi.fn(), back: vi.fn() }),
  usePathname: () => '/login',
}));

vi.mock('@/lib/supabase/client', () => ({
  createClient: () => ({
    auth: {
      signInWithPassword: vi.fn().mockResolvedValue({ data: { user: null }, error: { message: 'Invalid' } }),
      signOut: vi.fn(),
    },
    from: () => ({ select: () => ({ eq: () => ({ data: [] }) }) }),
  }),
}));

describe('Login Page', () => {
  it('renders login form with phone and username tabs', async () => {
    const { default: LoginPage } = await import('@/app/login/page');
    render(<LoginPage />);

    expect(screen.getByText('Tetangga Admin')).toBeInTheDocument();
    expect(screen.getByText('No. Telepon')).toBeInTheDocument();
    expect(screen.getByText('Username')).toBeInTheDocument();
    expect(screen.getByText('Masuk')).toBeInTheDocument();
  });

  it('shows password field', async () => {
    const { default: LoginPage } = await import('@/app/login/page');
    render(<LoginPage />);

    // Use placeholder text since label is not associated via htmlFor
    expect(screen.getByPlaceholderText('••••••••')).toBeInTheDocument();
  });

  it('shows phone input by default', async () => {
    const { default: LoginPage } = await import('@/app/login/page');
    render(<LoginPage />);

    expect(screen.getByPlaceholderText('+628xxxxxxxxxx')).toBeInTheDocument();
  });
});
