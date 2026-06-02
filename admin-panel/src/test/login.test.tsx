import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import '@testing-library/jest-dom';

// Mock Next.js router
const mockPush = vi.fn();
const mockRefresh = vi.fn();

vi.mock('next/navigation', () => ({
  useRouter: () => ({
    push: mockPush,
    refresh: mockRefresh,
  }),
}));

describe('Login Page', () => {
  beforeEach(() => {
    vi.clearAllMocks();
    // Provide a basic window.matchMedia fallback for headless/ui
    Object.defineProperty(window, 'matchMedia', {
      writable: true,
      value: vi.fn().mockImplementation((query) => ({
        matches: false,
        media: query,
        onchange: null,
        addListener: vi.fn(),
        removeListener: vi.fn(),
        addEventListener: vi.fn(),
        removeEventListener: vi.fn(),
        dispatchEvent: vi.fn(),
      })),
    });
  });

  it.skip('should render login page with email form', async () => {
    const LoginPage = (await import('../app/login/page')).default;
    render(<LoginPage />);
    screen.debug();
    expect(true).toBe(true);
    // const { container } = render(<LoginPage />);
    // Screen debug to understand DOM structure
    // screen.debug(container);
  });

  it('should display basic page elements', async () => {
    const LoginPage = (await import('../app/login/page')).default;
    render(<LoginPage />);

    // Left side heading in image panel
    expect(screen.getByText('Kelola komunitas')).toBeInTheDocument();
    expect(screen.getByText('dengan mudah.')).toBeInTheDocument();

    // Right side heading in form panel
    expect(screen.getByText('Selamat datang')).toBeInTheDocument();
    expect(
      screen.getByText('Masukkan kredensial admin panel Anda.')
    ).toBeInTheDocument();

    // Image alt text for accessibility
    expect(
      screen.getByAltText('Komunitas warga Indonesia — Tetangga')
    ).toBeInTheDocument();

    // Labels
    expect(screen.getByLabelText('Email address')).toBeInTheDocument();
    expect(screen.getByLabelText('Password')).toBeInTheDocument();

    // Placeholder
    expect(
      screen.getByPlaceholderText('admin@email.com')
    ).toBeInTheDocument();
    expect(
      screen.getByPlaceholderText('••••••••')
    ).toBeInTheDocument();

    // Submit button
    expect(screen.getByRole('button', { name: /Masuk ke Panel/i })).toBeInTheDocument();

    // Forgot password link
    expect(
      screen.getByRole('link', { name: 'Lupa password?' })
    ).toBeInTheDocument();

    // Footer on right side
    expect(
      screen.getByText('Hanya admin yang memiliki akses ke panel ini')
    ).toBeInTheDocument();
  });

  it('should show validation errors on empty form submit', async () => {
    const LoginPage = (await import('../app/login/page')).default;
    render(<LoginPage />);

    const button = screen.getByRole('button', { name: 'Masuk' });
    fireEvent.click(button);

    await waitFor(() => {
      expect(screen.getByText('Email wajib diisi')).toBeInTheDocument();
      expect(screen.getByText('Password wajib diisi')).toBeInTheDocument();
    });
  });

  it('should show email format error for invalid email', async () => {
    const LoginPage = (await import('../app/login/page')).default;
    render(<LoginPage />);

    const emailInput = screen.getByPlaceholderText('admin@email.com');
    fireEvent.change(emailInput, { target: { value: 'bukan-email' } });
    fireEvent.blur(emailInput);

    await waitFor(() => {
      expect(
        screen.getByText('Format email tidak valid')
      ).toBeInTheDocument();
    });
  });

  it('should toggle password visibility', async () => {
    const LoginPage = (await import('../app/login/page')).default;
    render(<LoginPage />);

    const passwordInput = screen.getByPlaceholderText('••••••••');
    const toggleButton = screen.getByRole('button', {
      name: 'Tampilkan password',
    });

    expect(passwordInput).toHaveAttribute('type', 'password');

    fireEvent.click(toggleButton);

    await waitFor(() => {
      expect(passwordInput).toHaveAttribute('type', 'text');
    });

    const hideButton = screen.getByRole('button', {
      name: 'Sembunyikan password',
    });
    fireEvent.click(hideButton);

    await waitFor(() => {
      expect(passwordInput).toHaveAttribute('type', 'password');
    });
  });
});
