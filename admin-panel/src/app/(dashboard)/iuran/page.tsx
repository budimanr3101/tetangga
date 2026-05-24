'use client';

import Link from 'next/link';
import { BanknotesIcon, TagIcon, ArrowTrendingDownIcon, DocumentTextIcon, ClipboardDocumentCheckIcon } from '@heroicons/react/24/outline';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';

export default function IuranPage() {
  const tenantId = useTenantId();

  if (!tenantId) {
    return <NoTenantSelected />;
  }

  const sections = [
    { label: 'Kategori Iuran', href: '/iuran/categories', icon: TagIcon, desc: 'Kelola jenis iuran dan jumlah per tenant' },
    { label: 'Tracker Pembayaran', href: '/iuran/tracker', icon: ClipboardDocumentCheckIcon, desc: 'Pantau status bayar warga per bulan & kategori' },
    { label: 'Catat Pembayaran', href: '/iuran/payments', icon: BanknotesIcon, desc: 'Catat pembayaran warga (individual/bulk)' },
    { label: 'Pengeluaran', href: '/iuran/expenditures', icon: ArrowTrendingDownIcon, desc: 'Catat pengeluaran kas komunitas' },
    { label: 'Terbitkan Tagihan', href: '/iuran/publish', icon: DocumentTextIcon, desc: 'Broadcast tagihan ke semua warga' },
  ];

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-xl font-bold text-slate-900">Iuran</h1>
        <p className="text-sm text-slate-500 mt-1">Kelola keuangan komunitas</p>
      </div>
      <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
        {sections.map(s => {
          const Icon = s.icon;
          return (
            <Link key={s.href} href={s.href} className="group bg-white rounded-xl border border-slate-200 shadow-sm p-5 hover:border-teal-300 hover:shadow-md transition-all">
              <div className="w-10 h-10 rounded-lg bg-teal-50 flex items-center justify-center mb-3 group-hover:bg-teal-100 transition-colors">
                <Icon className="w-5 h-5 text-teal-600" />
              </div>
              <h3 className="text-sm font-semibold text-slate-900">{s.label}</h3>
              <p className="text-xs text-slate-500 mt-1">{s.desc}</p>
            </Link>
          );
        })}
      </div>
    </div>
  );
}
