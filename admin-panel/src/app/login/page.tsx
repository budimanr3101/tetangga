'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';

export default function LoginPage() {
  const router = useRouter();
  const [loginMethod, setLoginMethod] = useState<'phone' | 'username'>('phone');
  const [identifier, setIdentifier] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  async function handleLogin(e: React.FormEvent) {
    e.preventDefault();
    setError('');
    setLoading(true);

    const supabase = createClient();

    try {
      const credential = loginMethod === 'phone' ? identifier : `${identifier}@tetangga.local`;

      const { data, error: authError } = await supabase.auth.signInWithPassword({
        email: credential,
        password,
      });

      if (authError) {
        setError('Login gagal. Periksa kembali kredensial Anda.');
        setLoading(false);
        return;
      }

      const userId = data.user?.id;
      if (!userId) {
        setError('Sesi tidak valid.');
        setLoading(false);
        return;
      }

      const { data: roles } = await supabase
        .from('user_roles')
        .select('role_name')
        .eq('user_id', userId);

      const isAdmin = roles?.some(
        (r) => r.role_name === 'admin' || r.role_name === 'super_admin'
      );

      if (!isAdmin) {
        await supabase.auth.signOut();
        setError('Akses ditolak. Hanya admin yang dapat masuk.');
        setLoading(false);
        return;
      }

      router.push('/');
      router.refresh();
    } catch {
      setError('Terjadi kesalahan. Coba lagi.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="min-h-screen flex items-center justify-center bg-gradient-to-br from-slate-50 via-white to-primary-50 px-4">
      <div className="w-full max-w-sm animate-fade-in">
        {/* Logo & header */}
        <div className="text-center mb-8">
          <div className="w-12 h-12 rounded-card bg-primary mx-auto mb-4 flex items-center justify-center shadow-card">
            <svg className="w-6 h-6 text-white" fill="none" viewBox="0 0 24 24" strokeWidth={2} stroke="currentColor">
              <path strokeLinecap="round" strokeLinejoin="round" d="M2.25 12l8.954-8.955c.44-.439 1.152-.439 1.591 0L21.75 12M4.5 9.75v10.125c0 .621.504 1.125 1.125 1.125H9.75v-4.875c0-.621.504-1.125 1.125-1.125h2.25c.621 0 1.125.504 1.125 1.125V21h4.125c.621 0 1.125-.504 1.125-1.125V9.75M8.25 21h8.25" />
            </svg>
          </div>
          <h1 className="text-xl font-semibold text-text-primary">Tetangga Admin</h1>
          <p className="text-sm text-text-secondary mt-1">
            Masuk ke panel administrasi
          </p>
        </div>

        {/* Login card */}
        <div className="bg-white rounded-card p-6 shadow-card-elevated border border-border">
          {/* Login method toggle */}
          <div className="flex mb-6 bg-surface-variant rounded-btn p-1">
            <button
              type="button"
              onClick={() => setLoginMethod('phone')}
              className={`flex-1 py-2 text-sm font-medium rounded-[6px] transition-all duration-200 cursor-pointer ${
                loginMethod === 'phone'
                  ? 'bg-white text-text-primary shadow-sm'
                  : 'text-text-secondary hover:text-text-primary'
              }`}
            >
              No. Telepon
            </button>
            <button
              type="button"
              onClick={() => setLoginMethod('username')}
              className={`flex-1 py-2 text-sm font-medium rounded-[6px] transition-all duration-200 cursor-pointer ${
                loginMethod === 'username'
                  ? 'bg-white text-text-primary shadow-sm'
                  : 'text-text-secondary hover:text-text-primary'
              }`}
            >
              Username
            </button>
          </div>

          <form onSubmit={handleLogin} className="space-y-4">
            <div>
              <label htmlFor="identifier" className="block text-sm font-medium text-text-primary mb-1.5">
                {loginMethod === 'phone' ? 'Nomor Telepon' : 'Username'}
              </label>
              <input
                id="identifier"
                type={loginMethod === 'phone' ? 'tel' : 'text'}
                value={identifier}
                onChange={(e) => setIdentifier(e.target.value)}
                placeholder={loginMethod === 'phone' ? '+628xxxxxxxxxx' : 'username'}
                required
                className="w-full px-3.5 py-2.5 border border-border rounded-btn text-sm text-text-primary
                  focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
                  placeholder:text-text-tertiary transition-colors duration-150"
              />
            </div>

            <div>
              <label htmlFor="password" className="block text-sm font-medium text-text-primary mb-1.5">
                Password
              </label>
              <input
                id="password"
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder="••••••••"
                required
                className="w-full px-3.5 py-2.5 border border-border rounded-btn text-sm text-text-primary
                  focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
                  placeholder:text-text-tertiary transition-colors duration-150"
              />
            </div>

            {error && (
              <div className="flex items-center gap-2 p-3 bg-red-50 border border-red-100 rounded-btn">
                <svg className="w-4 h-4 text-error flex-shrink-0" fill="none" viewBox="0 0 24 24" strokeWidth={2} stroke="currentColor">
                  <path strokeLinecap="round" strokeLinejoin="round" d="M12 9v3.75m9-.75a9 9 0 11-18 0 9 9 0 0118 0zm-9 3.75h.008v.008H12v-.008z" />
                </svg>
                <p className="text-sm text-red-700">{error}</p>
              </div>
            )}

            <button
              type="submit"
              disabled={loading}
              className="w-full h-11 bg-primary text-white font-medium text-sm rounded-btn
                hover:bg-primary-dark active:scale-[0.98] transition-all duration-150
                disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer
                focus:outline-none focus-visible:ring-2 focus-visible:ring-primary/40 focus-visible:ring-offset-2"
            >
              {loading ? (
                <span className="flex items-center justify-center gap-2">
                  <svg className="w-4 h-4 animate-spin" fill="none" viewBox="0 0 24 24">
                    <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" />
                    <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z" />
                  </svg>
                  Memproses...
                </span>
              ) : 'Masuk'}
            </button>
          </form>
        </div>

        <p className="text-center text-xs text-text-tertiary mt-6">
          Hanya admin yang memiliki akses ke panel ini
        </p>
      </div>
    </div>
  );
}
