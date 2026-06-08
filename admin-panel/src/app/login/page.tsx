'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { useForm } from 'react-hook-form';
import Image from 'next/image';
import { createClient } from '@/lib/supabase/client';
import { getActiveTenantId, setActiveTenantId } from '@/lib/tenant-context';
import { syncTenantClaims } from '@/lib/tenant-claims';
import {
  HomeIcon,
  EnvelopeIcon,
  LockClosedIcon,
  EyeIcon,
  EyeSlashIcon,
  ExclamationTriangleIcon,
  ArrowPathIcon,
  ArrowRightIcon,
} from '@heroicons/react/24/outline';
import loginImage from './img.jpeg';
import Waves from '@/components/backgrounds/waves';

type LoginForm = {
  email: string;
  password: string;
};

export default function LoginPage() {
  const router = useRouter();
  const [showPassword, setShowPassword] = useState(false);
  const [serverError, setServerError] = useState('');

  const {
    register,
    handleSubmit,
    formState: { errors, isSubmitting },
  } = useForm<LoginForm>({ mode: 'onBlur' });

  async function onSubmit(data: LoginForm) {
    setServerError('');

    const supabase = createClient();

    try {
      const { data: authData, error: authError } =
        await supabase.auth.signInWithPassword({
          email: data.email,
          password: data.password,
        });

      if (authError) {
        setServerError('Email atau password salah.');
        return;
      }

      const userId = authData.user?.id;
      if (!userId) {
        setServerError('Sesi tidak valid.');
        return;
      }

      // Check if platform admin first (tenant-independent)
      const { data: platformAdmin } = await supabase
        .from('platform_admins')
        .select('user_id')
        .eq('user_id', userId)
        .maybeSingle();

      if (platformAdmin) {
        const activeTenantId = getActiveTenantId();
        if (activeTenantId) {
          try {
            await syncTenantClaims(supabase, activeTenantId, authData.user);
          } catch {
            setServerError('Gagal menyiapkan akses tenant. Pilih komunitas ulang.');
            router.push('/platform/switch');
            router.refresh();
            return;
          }
          router.push('/');
        } else {
          router.push('/platform/switch');
        }
        router.refresh();
        return;
      }

      // Not platform admin — check tenant-level admin role
      const { data: profile } = await supabase
        .from('profiles')
        .select('tenant_id')
        .eq('id', userId)
        .maybeSingle();

      if (!profile) {
        await supabase.auth.signOut();
        setServerError('Profil tidak ditemukan. Hubungi platform admin.');
        return;
      }

      const { data: roles } = await supabase
        .from('user_roles')
        .select('role_name')
        .eq('user_id', userId)
        .eq('tenant_id', profile.tenant_id);

      const isAdmin = roles?.some(
        (r) => r.role_name === 'admin' || r.role_name === 'super_admin'
      );

      if (!isAdmin) {
        await supabase.auth.signOut();
        setServerError('Akses ditolak. Hanya admin yang dapat masuk.');
        return;
      }

      setActiveTenantId(profile.tenant_id);
      router.push('/');
      router.refresh();
    } catch {
      setServerError('Terjadi kesalahan. Coba lagi.');
    }
  }

  return (
    <div className="min-h-screen flex flex-col lg:flex-row">
      {/* Left: Brand + Image */}
      <div className="relative flex items-center justify-center h-56 lg:h-auto lg:w-[52%] lg:min-h-screen overflow-hidden">
        <Image
          src={loginImage}
          alt="Komunitas warga Indonesia — Tetangga"
          fill
          priority
          className="object-cover"
          sizes="(max-width: 1024px) 100vw, 52vw"
        />
        <div className="absolute inset-0 bg-slate-900/85" />

        <div className="relative z-10 max-w-md px-6 py-6 lg:px-14 animate-fade-in">
          <div className="text-center lg:text-left">
            <div className="w-12 h-12 lg:w-16 lg:h-16 rounded-2xl bg-white/15 backdrop-blur-md mx-auto lg:mx-0 mb-4 flex items-center justify-center shadow-lg ring-1 ring-white/20">
              <HomeIcon className="w-6 h-6 lg:w-8 lg:h-8 text-white" />
            </div>
            <h1 className="text-xl lg:text-5xl font-bold text-white tracking-tight leading-snug drop-shadow-[0_2px_12px_rgba(0,0,0,0.8)]">
              Kelola komunitas
              <br className="hidden lg:block" />
              {' '}dengan mudah.
            </h1>
            <p className="mt-2 lg:mt-4 text-sm lg:text-base text-white/85 max-w-sm mx-auto lg:mx-0 leading-relaxed drop-shadow-[0_1px_6px_rgba(0,0,0,0.7)]">
              Panel administrasi untuk mengatur perumahan, pengumuman, iuran, dan kebutuhan warga lainnya.
            </p>
          </div>
        </div>
      </div>

      {/* Right: Animated Waves + Premium Login Form */}
      <div className="relative flex flex-1 items-start lg:items-center justify-center px-5 py-8 lg:px-12 overflow-hidden bg-[#F0F4F4]">
        {/* ReactBits Waves Background */}
        <Waves
          lineColor="rgba(13,148,136,0.12)"
          waveAmpX={16}
          waveAmpY={8}
          xGap={16}
          yGap={40}
          className="z-0"
        />

        {/* Decorative glow orbs */}
        <div className="pointer-events-none absolute top-[-60px] right-[-60px] w-48 h-48 bg-primary/30 rounded-full blur-[80px]" />
        <div className="pointer-events-none absolute bottom-[-40px] left-[-40px] w-40 h-40 bg-primary/20 rounded-full blur-[64px]" />
        <div className="pointer-events-none absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-64 h-64 bg-primary/10 rounded-full blur-[96px]" />

        {/* Form Card */}
        <div className="relative z-10 w-full max-w-[420px] animate-slide-up">
          {/* Glass card */}
          <div className="bg-white/75 backdrop-blur-2xl border border-white/70 rounded-2xl shadow-[0_20px_60px_rgba(13,148,136,0.12),0_4px_16px_rgba(0,0,0,0.04)] p-7 lg:p-9">
            {/* Header */}
            <div className="mb-7">
              <div className="flex items-center gap-3 mb-4">
                <div className="w-10 h-10 rounded-xl bg-primary/10 flex items-center justify-center">
                  <HomeIcon className="w-5 h-5 text-primary" />
                </div>
                <h2 className="text-2xl font-bold text-text-primary tracking-tight">
                  Selamat datang
                </h2>
              </div>
              <p className="text-sm text-text-secondary mt-1">
                Masukkan kredensial admin panel Anda.
              </p>
            </div>

            <form onSubmit={handleSubmit(onSubmit)} className="space-y-5" noValidate>
              {/* Email */}
              <div className="group">
                <label
                  htmlFor="email"
                  className="block text-sm font-semibold text-text-primary mb-2"
                >
                  Email address
                </label>
                <div className="relative">
                  <div className="pointer-events-none absolute inset-y-0 left-0 flex items-center pl-3.5">
                    <EnvelopeIcon className="h-[18px] w-[18px] text-text-tertiary group-focus-within:text-primary transition-colors duration-200" />
                  </div>
                  <input
                    id="email"
                    type="email"
                    autoComplete="email"
                    placeholder="admin@email.com"
                    className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 pl-10 pr-4 text-sm text-text-primary
                      placeholder:text-text-tertiary/70
                      shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                      focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                      focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                      transition-all duration-200"
                    {...register('email', {
                      required: 'Email wajib diisi',
                      pattern: {
                        value: /^[^\s@]+@[^\s@]+\.[^\s@]+$/,
                        message: 'Format email tidak valid',
                      },
                    })}
                  />
                </div>
                {errors.email && (
                  <p className="mt-1.5 text-xs font-medium text-error flex items-center gap-1" role="alert">
                    <span className="inline-block w-1 h-1 rounded-full bg-error" />
                    {errors.email.message}
                  </p>
                )}
              </div>

              {/* Password */}
              <div className="group">
                <div className="flex items-center justify-between mb-2">
                  <label
                    htmlFor="password"
                    className="block text-sm font-semibold text-text-primary"
                  >
                    Password
                  </label>
                  <a
                    href="#"
                    className="text-xs font-medium text-primary hover:text-primary-dark transition-colors duration-150"
                    onClick={(e) => {
                      e.preventDefault();
                    }}
                  >
                    Lupa password?
                  </a>
                </div>
                <div className="relative">
                  <div className="pointer-events-none absolute inset-y-0 left-0 flex items-center pl-3.5">
                    <LockClosedIcon className="h-[18px] w-[18px] text-text-tertiary group-focus-within:text-primary transition-colors duration-200" />
                  </div>
                  <input
                    id="password"
                    type={showPassword ? 'text' : 'password'}
                    autoComplete="current-password"
                    placeholder="••••••••"
                    className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 pl-10 pr-10 text-sm text-text-primary
                      placeholder:text-text-tertiary/70
                      shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                      focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                      focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                      transition-all duration-200"
                    {...register('password', {
                      required: 'Password wajib diisi',
                    })}
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword((v) => !v)}
                    className="absolute inset-y-0 right-0 flex items-center pr-3.5 text-text-tertiary hover:text-text-secondary transition-colors duration-150 cursor-pointer"
                    aria-label={showPassword ? 'Sembunyikan password' : 'Tampilkan password'}
                  >
                    {showPassword ? (
                      <EyeSlashIcon className="h-[18px] w-[18px]" />
                    ) : (
                      <EyeIcon className="h-[18px] w-[18px]" />
                    )}
                  </button>
                </div>
                {errors.password && (
                  <p className="mt-1.5 text-xs font-medium text-error flex items-center gap-1" role="alert">
                    <span className="inline-block w-1 h-1 rounded-full bg-error" />
                    {errors.password.message}
                  </p>
                )}
              </div>

              {/* Server Error */}
              {serverError && (
                <div
                  className="flex items-start gap-2.5 p-3 bg-red-50/80 border border-red-200/60 rounded-xl backdrop-blur-sm"
                  role="alert"
                >
                  <ExclamationTriangleIcon className="h-4 w-4 text-error mt-0.5 flex-shrink-0" />
                  <p className="text-sm font-medium text-red-700 leading-relaxed">
                    {serverError}
                  </p>
                </div>
              )}

              {/* Submit Button */}
              <button
                type="submit"
                disabled={isSubmitting}
                className="group relative w-full bg-primary text-white font-semibold py-2.5 rounded-xl
                  shadow-[0_4px_16px_rgba(13,148,136,0.35),0_1px_3px_rgba(0,0,0,0.1)]
                  hover:shadow-[0_6px_24px_rgba(13,148,136,0.45),0_2px_4px_rgba(0,0,0,0.1)]
                  hover:-translate-y-[1px]
                  active:scale-[0.98] active:translate-y-0
                  disabled:opacity-70 disabled:cursor-not-allowed disabled:hover:translate-y-0
                  transition-all duration-200 cursor-pointer flex items-center justify-center gap-2"
              >
                {isSubmitting ? (
                  <>
                    <ArrowPathIcon className="h-4 w-4 animate-spin" />
                    Memproses…
                  </>
                ) : (
                  <>
                    Masuk ke Panel
                    <ArrowRightIcon className="h-4 w-4 transition-transform duration-200 group-hover:translate-x-0.5" />
                  </>
                )}
              </button>
            </form>

            {/* Footer */}
            <p className="text-center text-xs text-text-tertiary/80 mt-6">
              Hanya admin yang memiliki akses ke panel ini
            </p>
          </div>
        </div>
      </div>
    </div>
  );
}
