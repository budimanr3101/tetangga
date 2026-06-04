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
  ArchiveBoxIcon,
  ChartBarIcon,
} from '@heroicons/react/24/outline';

export default function IuranPage() {
  const tenantId = useTenantId();
  const [loading, setLoading] = useState(true);
  const [catCount, setCatCount] = useState(0);
  const [resCount, setResCount] = useState(0);
  const [kas, setKas] = useState(0);
  const [pendingCount, setPendingCount] = useState(0);

  useEffect(() => {
    if (tenantId) load();
  }, [tenantId]);

  async function load() {
    if (!tenantId) return;
    setLoading(true);
    const supabase = createClient();

    // Static counts
    const [{ count: cc }, { count: rc }, { count: pc }] = await Promise.all([
      supabase.from('iuran_categories').select('*', { count: 'exact', head: true }).eq('tenant_id', tenantId),
      supabase.from('profiles').select('*', { count: 'exact', head: true }).eq('tenant_id', tenantId).eq('status', 'active'),
      supabase.from('profiles').select('*', { count: 'exact', head: true }).eq('tenant_id', tenantId).eq('status', 'pending'),
    ]);
    setCatCount(cc ?? 0);
    setResCount(rc ?? 0);
    setPendingCount(pc ?? 0);

    // Kas = total income - total expense (all time)
    const [{ data: allPay }, { data: allExp }] = await Promise.all([
      supabase.from('iuran_payments').select('amount').eq('tenant_id', tenantId),
      supabase.from('iuran_expenditures').select('amount').eq('tenant_id', tenantId),
    ]);
    const totalIncome = (allPay ?? []).reduce((s: number, r: { amount?: number }) => s + (r.amount ?? 0), 0);
    const totalExpense = (allExp ?? []).reduce((s: number, r: { amount?: number }) => s + (r.amount ?? 0), 0);
    setKas(totalIncome - totalExpense);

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
    {
      label: 'Laporan Keuangan',
      href: '/iuran/report',
      icon: ChartBarIcon,
      desc: 'Lihat grafik, trend, dan rekap pemasukan & pengeluaran',
      color: 'bg-indigo-500',
      iconColor: 'text-indigo-600',
      iconBg: 'bg-indigo-50',
    },
  ];

  const statCards = [
    {
      label: 'Kategori Iuran',
      value: String(catCount),
      sub: `${pendingCount} menunggu verifikasi`,
      icon: TagIcon,
    },
    {
      label: 'Warga Aktif',
      value: String(resCount),
      sub: 'seluruh warga terverifikasi',
      icon: ClipboardDocumentCheckIcon,
    },
    {
      label: 'Saldo Kas',
      value: `Rp ${Math.abs(kas).toLocaleString('id-ID')}`,
      sub: kas >= 0 ? 'Kas masih positif' : 'Kas minus, perlu perhatian',
      icon: ArchiveBoxIcon,
    },
  ];

  return (
    <div className="space-y-6 animate-fade-in">
      {/* Header */}
      <div className="flex items-end justify-between">
        <div>
          <h1 className="text-2xl font-bold text-text-primary tracking-tight">Iuran</h1>
          <p className="text-sm text-text-secondary mt-0.5">Kelola keuangan komunitas dalam satu dashboard</p>
        </div>
      </div>

      {/* Stats Overview — flat summary panels */}
      <div>
        <div className="flex items-center gap-2 mb-3">
          <div className="w-1 h-4 rounded-full bg-primary" />
          <h2 className="text-xs font-semibold text-text-secondary uppercase tracking-wider">Ringkasan Iuran</h2>
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
          {loading
            ? Array.from({ length: 3 }).map((_, i) => (
                <div key={i} className="bg-slate-50 rounded-xl border border-dashed border-slate-200 p-4 animate-pulse-soft">
                  <div className="flex items-center gap-3">
                    <div className="w-9 h-9 bg-surface-variant rounded-lg shrink-0" />
                    <div className="space-y-1.5 min-w-0">
                      <div className="h-3 bg-surface-variant rounded w-20" />
                      <div className="h-7 bg-surface-variant rounded w-16" />
                    </div>
                  </div>
                </div>
              ))
            : statCards.map((stat) => {
                const Icon = stat.icon;
                return (
                  <div
                    key={stat.label}
                    className="relative flex items-center gap-3 bg-white rounded-xl border border-border p-4 overflow-hidden"
                  >
                    {/* Left accent bar */}
                    <div className="absolute left-0 top-0 bottom-0 w-1 rounded-l-xl bg-primary" />
                    {/* Icon */}
                    <div className="w-10 h-10 rounded-lg bg-primary-50 flex items-center justify-center shrink-0 ring-1 ring-primary-200">
                      <Icon className="w-5 h-5 text-primary" />
                    </div>
                    {/* Text */}
                    <div className="min-w-0">
                      <p className="text-[11px] font-semibold text-text-tertiary uppercase tracking-wider">
                        {stat.label}
                      </p>
                      <p className="text-xl font-bold text-text-primary tracking-tight tabular-nums mt-0.5">
                        {stat.value}
                      </p>
                      <p className="text-[11px] mt-0.5 leading-tight text-text-tertiary">
                        {stat.sub}
                      </p>
                    </div>
                  </div>
                );
              })}
        </div>
      </div>

      {/* Divider */}
      <div className="flex items-center gap-3">
        <div className="flex-1 h-px bg-border" />
        <span className="text-[11px] font-medium text-text-tertiary uppercase tracking-wider whitespace-nowrap">Menu Layanan</span>
        <div className="flex-1 h-px bg-border" />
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
    </div>
  );
}
