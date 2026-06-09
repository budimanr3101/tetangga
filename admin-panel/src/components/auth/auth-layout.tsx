'use client';

import Image from 'next/image';
import { ReactNode } from 'react';
import { HomeIcon } from '@heroicons/react/24/outline';
import loginImage from '@/app/login/img.jpeg';
import Waves from '@/components/backgrounds/waves';

interface AuthLayoutProps {
  children: ReactNode;
  title?: string;
  subtitle?: string;
  showBrand?: boolean;
}

export function AuthLayout({ children, title, subtitle, showBrand = true }: AuthLayoutProps) {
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

        {showBrand && (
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
        )}
      </div>

      {/* Right: Animated Waves + Form */}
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
          <div className="bg-white/75 backdrop-blur-2xl border border-white/70 rounded-2xl shadow-[0_20px_60px_rgba(13,148,136,0.12),0_4px_16px_rgba(0,0,0,0.04)] p-7 lg:p-9">
            {title && (
              <div className="mb-6">
                <div className="flex items-center gap-3 mb-4">
                  <div className="w-10 h-10 rounded-xl bg-primary/10 flex items-center justify-center">
                    <HomeIcon className="w-5 h-5 text-primary" />
                  </div>
                  <h2 className="text-2xl font-bold text-text-primary tracking-tight">
                    {title}
                  </h2>
                </div>
                {subtitle && (
                  <p className="text-sm text-text-secondary mt-1">{subtitle}</p>
                )}
              </div>
            )}
            {children}
          </div>
        </div>
      </div>
    </div>
  );
}
