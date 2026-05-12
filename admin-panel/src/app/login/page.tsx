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
      // Sign in with email/phone + password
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

      // Verify user has admin/super_admin role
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
    <div className="min-h-screen flex items-center justify-center bg-[#F9FAFB] px-4">
      <div className="w-full max-w-sm">
        <div className="text-center mb-8">
          <h1 className="text-2xl font-bold text-[#111827]">Tetangga Admin</h1>
          <p className="text-sm text-[#6B7280] mt-1">
            Masuk ke panel administrasi komunitas
          </p>
        </div>

        <div className="bg-white rounded-card p-6 shadow-card border border-[#E5E7EB]">
          {/* Login method toggle */}
          <div className="flex mb-6 bg-[#F3F4F6] rounded-btn p-1">
            <button
              type="button"
              onClick={() => setLoginMethod('phone')}
              className={`flex-1 py-2 text-sm font-medium rounded-btn transition-colors ${
                loginMethod === 'phone'
                  ? 'bg-white text-[#111827] shadow-sm'
                  : 'text-[#6B7280]'
              }`}
            >
              No. Telepon
            </button>
            <button
              type="button"
              onClick={() => setLoginMethod('username')}
              className={`flex-1 py-2 text-sm font-medium rounded-btn transition-colors ${
                loginMethod === 'username'
                  ? 'bg-white text-[#111827] shadow-sm'
                  : 'text-[#6B7280]'
              }`}
            >
              Username
            </button>
          </div>

          <form onSubmit={handleLogin} className="space-y-4">
            <div>
              <label className="block text-sm font-medium text-[#374151] mb-1.5">
                {loginMethod === 'phone' ? 'Nomor Telepon' : 'Username'}
              </label>
              <input
                type={loginMethod === 'phone' ? 'tel' : 'text'}
                value={identifier}
                onChange={(e) => setIdentifier(e.target.value)}
                placeholder={loginMethod === 'phone' ? '+628xxxxxxxxxx' : 'username'}
                required
                className="w-full px-3 py-2.5 border border-[#E5E7EB] rounded-btn text-sm
                  focus:outline-none focus:ring-2 focus:ring-primary focus:border-primary
                  placeholder:text-[#9CA3AF]"
              />
            </div>

            <div>
              <label className="block text-sm font-medium text-[#374151] mb-1.5">
                Password
              </label>
              <input
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder="••••••••"
                required
                className="w-full px-3 py-2.5 border border-[#E5E7EB] rounded-btn text-sm
                  focus:outline-none focus:ring-2 focus:ring-primary focus:border-primary
                  placeholder:text-[#9CA3AF]"
              />
            </div>

            {error && (
              <p className="text-sm text-error">{error}</p>
            )}

            <button
              type="submit"
              disabled={loading}
              className="w-full h-11 bg-primary text-white font-medium text-sm rounded-btn
                hover:bg-primary-dark transition-colors disabled:opacity-50"
            >
              {loading ? 'Memproses...' : 'Masuk'}
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}
