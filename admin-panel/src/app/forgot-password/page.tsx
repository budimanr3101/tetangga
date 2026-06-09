'use client';

import { useState } from 'react';
import { useForm } from 'react-hook-form';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';
import { AuthLayout } from '@/components/auth/auth-layout';
import {
  EnvelopeIcon,
  ArrowPathIcon,
  ArrowLeftIcon,
  CheckCircleIcon,
  ExclamationTriangleIcon,
} from '@heroicons/react/24/outline';

 type ForgotForm = {
  email: string;
};

export default function ForgotPasswordPage() {
  const [serverError, setServerError] = useState('');
  const [sent, setSent] = useState(false);

  const {
    register,
    handleSubmit,
    formState: { errors, isSubmitting },
  } = useForm<ForgotForm>({ mode: 'onBlur' });

  async function onSubmit(data: ForgotForm) {
    setServerError('');
    const supabase = createClient();

    const { error } = await supabase.auth.resetPasswordForEmail(data.email, {
      redirectTo: `${window.location.origin}/auth/callback?type=recovery`,
    });

    if (error) {
      setServerError(error.message || 'Gagal mengirim link reset password.');
      return;
    }

    setSent(true);
  }

  return (
    <AuthLayout
      title="Lupa Password?"
      subtitle="Masukkan email admin Anda, kami akan kirim link reset password."
    >
      {sent ? (
        <div className="flex flex-col items-center gap-3 py-4 text-center">
          <div className="w-12 h-12 rounded-full bg-emerald-50 flex items-center justify-center">
            <CheckCircleIcon className="w-6 h-6 text-emerald-600" />
          </div>
          <p className="text-sm text-text-secondary">
            Link reset password sudah dikirim ke email Anda. Silakan cek inbox atau folder spam.
          </p>
          <Link
            href="/login"
            className="text-sm font-medium text-primary hover:text-primary-dark transition-colors"
          >
            Kembali ke Login
          </Link>
        </div>
      ) : (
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
              <>Kirim Link Reset</>
            )}
          </button>

          <div className="text-center">
            <Link
              href="/login"
              className="inline-flex items-center gap-1 text-sm font-medium text-primary hover:text-primary-dark transition-colors"
            >
              <ArrowLeftIcon className="w-4 h-4" />
              Kembali ke Login
            </Link>
          </div>
        </form>
      )}
    </AuthLayout>
  );
}
