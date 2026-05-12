import Link from 'next/link';
import { BanknotesIcon, TagIcon, ArrowTrendingDownIcon } from '@heroicons/react/24/outline';

export default function IuranPage() {
  const sections = [
    { label: 'Kategori Iuran', href: '/iuran/categories', icon: TagIcon, desc: 'Kelola jenis iuran' },
    { label: 'Catat Pembayaran', href: '/iuran/payments', icon: BanknotesIcon, desc: 'Catat pembayaran warga' },
    { label: 'Pengeluaran', href: '/iuran/expenditures', icon: ArrowTrendingDownIcon, desc: 'Catat pengeluaran kas' },
  ];

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-2xl font-bold text-[#111827]">Iuran</h1>
        <p className="text-sm text-[#6B7280] mt-1">Kelola keuangan komunitas</p>
      </div>
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        {sections.map(s => {
          const Icon = s.icon;
          return (
            <Link key={s.href} href={s.href} className="bg-white rounded-card border border-[#E5E7EB] p-5 hover:shadow-card transition-shadow">
              <Icon className="w-8 h-8 text-primary mb-3" />
              <h3 className="text-sm font-semibold text-[#111827]">{s.label}</h3>
              <p className="text-xs text-[#6B7280] mt-1">{s.desc}</p>
            </Link>
          );
        })}
      </div>
    </div>
  );
}
