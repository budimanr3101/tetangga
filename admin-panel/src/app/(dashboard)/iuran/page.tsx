'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import {
  BanknotesIcon,
  TagIcon,
  ArrowTrendingDownIcon,
  DocumentTextIcon,
  ClipboardDocumentCheckIcon,
  ArrowRightIcon,
} from '@heroicons/react/24/outline';

interface DashboardStat {
  label: string;
  value: string;
  icon: React.ElementType;
  color: string;
  bg: string;
  ring: string;
}

export default function IuranPage() {
  const tenantId = useTenantId();
  const [loading, setLoading] = useState(true);
  const [stats, setStats] = useState<DashboardStat[]>([]);

  useEffect(() => {
    if (tenantId) loadStats();
  }, [tenantId]);

  async function loadStats() {
    if (!tenantId) return;
    const supabase = createClient();

    const now = new Date();
    const y = now.getFullYear();
    const m = now.getMonth() + 1;
    const pad = (n: number) => n.toString().padStart(2, '0');
    const monthStart = `${y}-${pad(m)}-01`;
    const monthEnd = `${y}-${pad(m)}-${new Date(y, m, 0).getDate()}`;

    const [{ count: catCount }, { count: resCount }, { data: payData }, { data: expData }] =
      await Promise.all([
        supabase.from('iuran_categories').select('*', { count: 'exact', head: true }).eq('tenant_id', tenantId),
        supabase.from('profiles').select('*', { count: 'exact', head: true }).eq('tenant_id', tenantId).eq('status', 'active'),
        supabase.from('iuran_payments').select('amount').eq('tenant_id', tenantId).gte('payment_date', monthStart).lte('payment_date', monthEnd),
        supabase.from('iuran_expenditures').select('amount').eq('tenant_id', tenantId).gte('expenditure_date', monthStart).lte('expenditure_date', monthEnd),
      ]);

    const income = (payData ?? []).reduce((s, r) => s + (r.amount ?? 0), 0);
    const expense = (expData ?? []).reduce((s, r) => s + (r.amount ?? 0), 0);

    setStats([
      {
        label: 'Kategori Iuran',
        value: String(catCount ?? 0),
        icon: TagIcon,
        color: 'text-primary',
        bg: 'bg-primary-50',
        ring: 'ring-primary-200',
      },
      {
        label: 'Warga Aktif',
        value: String(resCount ?? 0),
        icon: ClipboardDocumentCheckIcon,
        color: 'text-blue-600',
        bg: 'bg-blue-50',
        ring: 'ring-blue-200',
      },
      {
        label: 'Pemasukan Bulan Ini',
        value: `Rp ${income.toLocaleString('id-ID')}`,
        icon: BanknotesIcon,
        color: 'text-emerald-600',
        bg: 'bg-emerald-50',
        ring: 'ring-emerald-200',
      },
      {
        label: 'Pengeluaran Bulan Ini',
        value: `Rp ${expense.toLocaleString('id-ID')}`,
        icon: ArrowTrendingDownIcon,
        color: 'text-rose-600',
        bg: 'bg-rose-50',
        ring: 'ring-rose-200',
      },
    ]);
    setLoading(false);
  }

  if (!tenantId && !loading) {
    return <NoTenantSelected />;
  }

  const sections = [
    {
      label: 'Kategori Iuran',
      href: '/iuran/categories',
      icon: TagIcon,
      desc: 'Kelola jenis iuran beserta nominal per periode',
      color: 'bg-primary',
      iconColor: 'text-primary',
      iconBg: 'bg-primary-50',
    },
    {
      label: 'Tracker Pembayaran',
      href: '/iuran/tracker',
      icon: ClipboardDocumentCheckIcon,
      desc: 'Pantau status bayar warga per bulan & per kategori iuran',
      color: 'bg-blue-500',
      iconColor: 'text-blue-600',
      iconBg: 'bg-blue-50',
    },
    {
      label: 'Catat Pembayaran',
      href: '/iuran/payments',
      icon: BanknotesIcon,
      desc: 'Catat pembayaran warga (individual atau bulk sekaligus)',
      color: 'bg-emerald-500',
      iconColor: 'text-emerald-600',
      iconBg: 'bg-emerald-50',
    },
    {
      label: 'Pengeluaran',
      href: '/iuran/expenditures',
      icon: ArrowTrendingDownIcon,
      desc: 'Catat seluruh pengeluaran kas dan operasional komunitas',
      color: 'bg-rose-500',
      iconColor: 'text-rose-600',
      iconBg: 'bg-rose-50',
    },
    {
      label: 'Terbitkan Tagihan',
      href: '/iuran/publish',
      icon: DocumentTextIcon,
      desc: 'Broadcast tagihan ke semua warga aktif via notifikasi',
      color: 'bg-amber-500',
      iconColor: 'text-amber-600',
      iconBg: 'bg-amber-50',
    },
  ];

  return (
    <div className="space-y-6 animate-fade-in">
      {/* Header */}
      <div className="flex items-end justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold text-text-primary tracking-tight">Iuran</h1>
          <p className="text-sm text-text-secondary mt-0.5">Kelola keuangan komunitas dalam satu dashboard</p>
        </div>
      </div>

      {/* Stats Overview */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        {loading
          ? Array.from({ length: 4 }).map((_, i) => (
              <div key={i} className="bg-white rounded-xl border border-border p-4 animate-pulse-soft">
                <div className="h-8 w-16 bg-surface-variant rounded-md" />
                <div className="h-3 w-24 bg-surface-variant rounded mt-2" />
              </div>
            ))
          : stats.map((stat) => {
              const Icon = stat.icon;
              return (
                <div
                  key={stat.label}
                  className="bg-white rounded-xl border border-border p-4 shadow-card flex items-center gap-3
                  hover:shadow-card-hover hover:border-border-strong transition-all duration-200"
                >
                  <div className={`w-10 h-10 rounded-xl flex items-center justify-center shrink-0 ring-1 ${stat.bg} ${stat.ring}`}>
                    <Icon className={`w-5 h-5 ${stat.color}`} />
                  </div>
                  <div className="min-w-0">
                    <p className="text-lg font-bold text-text-primary tracking-tight">{stat.value}</p>
                    <p className="text-[11px] text-text-tertiary leading-tight mt-0.5">{stat.label}</p>
                  </div>
                </div>
              );
            })}
      </div>

      {/* Navigation Grid */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        {sections.map((s) => {
          const Icon = s.icon;
          return (
            <Link
              key={s.href}
              href={s.href}
              className="group relative bg-white rounded-xl border border-border shadow-card p-5 overflow-hidden
                hover:shadow-card-hover hover:border-border-strong hover:-translate-y-0.5
                transition-all duration-200 cursor-pointer"
            >
              {/* Accent strip */}
              <div className={`absolute top-0 left-0 w-full h-1 ${s.color}`} />

              <div className="flex items-start justify-between mb-4">
                <div className={`w-11 h-11 rounded-xl ${s.iconBg} flex items-center justify-center group-hover:scale-105 transition-transform duration-300`}>
                  <Icon className={`w-5 h-5 ${s.iconColor}`} />
                </div>
                <div className="p-1.5 rounded-lg text-text-tertiary group-hover:text-primary group-hover:bg-primary-50 transition-colors duration-150">
                  <ArrowRightIcon className="w-4 h-4 transition-transform duration-200 group-hover:translate-x-0.5" />
                </div>
              </div>

              <h3 className="text-[15px] font-bold text-text-primary group-hover:text-primary transition-colors duration-200">
                {s.label}
              </h3>
              <p className="text-xs text-text-secondary mt-1 leading-relaxed">
                {s.desc}
              </p>
            </Link>
          );
        })}
      </div>

      {/* Quick Tips */}
      <div className="bg-primary-50 border border-primary-100 rounded-xl p-4 flex items-start gap-3">
        <div className="w-8 h-8 rounded-lg bg-primary/10 flex items-center justify-center shrink-0 mt-0.5">
          <BanknotesIcon className="w-4 h-4 text-primary" />
        </div>
        <div>
          <p className="text-sm font-semibold text-text-primary">Tips mengelola iuran</p>
          <p className="text-xs text-text-secondary mt-0.5 leading-relaxed">
            Pastikan kategori iuran sudah dibuat terlebih dahulu sebelum mencatat pembayaran. Gunakan menu
            <strong> Terbitkan Tagihan </strong>untuk mengingatkan warga yang belum membayar.
          </p>
        </div>
      </div>
    </div>
  );
}
