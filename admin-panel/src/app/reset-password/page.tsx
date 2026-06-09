'use client';

import { useEffect, useState } from 'react';
import { useForm } from 'react-hook-form';
import { useRouter } from 'next/navigation';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';
import { AuthLayout } from '@/components/auth/auth-layout';
import {
  LockClosedIcon,
  ArrowPathIcon,
  CheckCircleIcon,
  ExclamationTriangleIcon,
} from '@heroicons/react/24/outline';

 type ResetForm = {
  password: string;
  confirmPassword: string;
};

export default function ResetPasswordPage() {
  const router = useRouter();
  const [serverError, setServerError] = useState('');
  const [success, setSuccess] = useState(false);
  const [checking, setChecking] = useState(true);

  const {
    register,
    handleSubmit,
    watch,
    formState: { errors, isSubmitting },
  } = useForm<ResetForm>({ mode: 'onBlur' });

  const password = watch('password');

  useEffect(() => {
    async function checkSession() {
      const supabase = createClient();
      const { data: { session } } = await supabase.auth.getSession();
      if (!session) {
        router.replace('/login?error=session_expired');
        return;
      }
      setChecking(false);
    }
    checkSession();
  }, [router]);

  async function onSubmit(data: ResetForm) {
    setServerError('');
    const supabase = createClient();

    const { error } = await supabase.auth.updateUser({
      password: data.password,
    });

    if (error) {
      setServerError(error.message || 'Gagal mengubah password.');
      return;
    }

    setSuccess(true);
    setTimeout(() => {
      router.push('/login');
    }, 3000);
  }

  if (checking) {
    return (
      <AuthLayout showBrand={false}>
        <div className="flex items-center justify-center py-12">
          <ArrowPathIcon className="w-8 h-8 animate-spin text-primary" />
        </div>
      </AuthLayout>
    );
  }

  return (
    <AuthLayout
      title="Reset Password"
      subtitle="Buat password baru untuk akun Anda."
    >
      {success ? (
        <div className="flex flex-col items-center gap-3 py-4 text-center">
          <div className="w-12 h-12 rounded-full bg-emerald-50 flex items-center justify-center">
            <CheckCircleIcon className="w-6 h-6 text-emerald-600" />
          </div>
          <p className="text-sm text-text-secondary">
            Password berhasil diubah! Anda akan diarahkan ke halaman login.
          </p>
          <Link
            href="/login"
            className="text-sm font-medium text-primary hover:text-primary-dark transition-colors"
          >
            Ke Login Sekarang
          </Link>
        </div>
      ) : (
        <form onSubmit={handleSubmit(onSubmit)} className="space-y-5" noValidate>
          {/* Password */}
          <div className="group">
            <label
              htmlFor="password"
              className="block text-sm font-semibold text-text-primary mb-2"
            >
              Password Baru
            </label>
            <div className="relative">
              <div className="pointer-events-none absolute inset-y-0 left-0 flex items-center pl-3.5">
                <LockClosedIcon className="h-[18px] w-[18px] text-text-tertiary group-focus-within:text-primary transition-colors duration-200" />
              </div>
              <input
                id="password"
                type="password"
                autoComplete="new-password"
                placeholder="••••••••"
                className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 pl-10 pr-4 text-sm text-text-primary
                  placeholder:text-text-tertiary/70
                  shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                  focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                  focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                  transition-all duration-200"
                {...register('password', {
                  required: 'Password wajib diisi',
                  minLength: { value: 6, message: 'Password minimal 6 karakter' },
                })}
              />
            </div>
            {errors.password && (
              <p className="mt-1.5 text-xs font-medium text-error flex items-center gap-1" role="alert">
                <span className="inline-block w-1 h-1 rounded-full bg-error" />
                {errors.password.message}
              </p>
            )}
          </div>

          {/* Confirm Password */}
          <div className="group">
            <label
              htmlFor="confirmPassword"
              className="block text-sm font-semibold text-text-primary mb-2"
            >
              Konfirmasi Password
            </label>
            <div className="relative">
              <div className="pointer-events-none absolute inset-y-0 left-0 flex items-center pl-3.5">
                <LockClosedIcon className="h-[18px] w-[18px] text-text-tertiary group-focus-within:text-primary transition-colors duration-200" />
              </div>
              <input
                id="confirmPassword"
                type="password"
                autoComplete="new-password"
                placeholder="••••••••"
                className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 pl-10 pr-4 text-sm text-text-primary
                  placeholder:text-text-tertiary/70
                  shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                  focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                  focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                  transition-all duration-200"
                {...register('confirmPassword', {
                  required: 'Konfirmasi password wajib diisi',
                  validate: (value) =>
                    value === password || 'Password tidak cocok',
                })}
              />
            </div>
            {errors.confirmPassword && (
              <p className="mt-1.5 text-xs font-medium text-error flex items-center gap-1" role="alert">
                <span className="inline-block w-1 h-1 rounded-full bg-error" />
                {errors.confirmPassword.message}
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

          {/* Submit */}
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
              <>Simpan Password Baru</>
            )}
          </button>
        </form>
      )}
    </AuthLayout>
  );
}
