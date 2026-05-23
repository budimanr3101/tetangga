'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';

interface Category {
  id: string;
  name: string;
  amount: number;
  frequency: string;
}

interface PublishedBill {
  category_name: string;
  period: string;
  total_residents: number;
  paid_count: number;
  total_amount: number;
}

export default function PublishBillPage() {
  const tenantId = useTenantId();
  const [categories, setCategories] = useState<Category[]>([]);
  const [published, setPublished] = useState<PublishedBill[]>([]);
  const [loading, setLoading] = useState(true);
  const [publishing, setPublishing] = useState(false);
  const [message, setMessage] = useState('');

  // Form
  const [selectedCategory, setSelectedCategory] = useState('');
  const [periodMonth, setPeriodMonth] = useState(new Date().getMonth() + 1);
  const [periodYear, setPeriodYear] = useState(new Date().getFullYear());

  useEffect(() => { if (tenantId) load(); }, [tenantId]);

  async function load() {
    if (!tenantId) return;
    const supabase = createClient();

    // Load categories
    const { data: cats } = await supabase
      .from('iuran_categories')
      .select('id, name, amount, frequency')
      .eq('tenant_id', tenantId)
      .eq('is_active', true);

    setCategories((cats ?? []) as Category[]);

    // Load recent published bills (payments grouped by category + period)
    const { data: payments } = await supabase
      .from('iuran_payments')
      .select('category_id, period_start, amount, iuran_categories(name)')
      .eq('tenant_id', tenantId)
      .order('period_start', { ascending: false })
      .limit(100);

    // Group by category + period
    const billMap = new Map<string, PublishedBill>();
    (payments ?? []).forEach((p: Record<string, unknown>) => {
      const catName = (p.iuran_categories as { name: string } | null)?.name ?? '-';
      const period = (p.period_start as string).substring(0, 7); // YYYY-MM
      const key = `${catName}-${period}`;
      const existing = billMap.get(key);
      if (existing) {
        existing.paid_count++;
        existing.total_amount += (p.amount as number) ?? 0;
      } else {
        billMap.set(key, {
          category_name: catName,
          period,
          total_residents: 0,
          paid_count: 1,
          total_amount: (p.amount as number) ?? 0,
        });
      }
    });

    setPublished(Array.from(billMap.values()).slice(0, 10));
    setLoading(false);
  }

  async function handlePublish() {
    if (!selectedCategory || !tenantId) return;
    setPublishing(true);
    setMessage('');

    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) { setPublishing(false); return; }

    const category = categories.find(c => c.id === selectedCategory);
    if (!category) { setPublishing(false); return; }

    // Get all active residents in this tenant
    const { data: residents } = await supabase
      .from('profiles')
      .select('id')
      .eq('tenant_id', tenantId)
      .eq('status', 'active');

    if (!residents || residents.length === 0) {
      setMessage('Tidak ada warga aktif di tenant ini');
      setPublishing(false);
      return;
    }

    const periodStart = `${periodYear}-${String(periodMonth).padStart(2, '0')}-01`;
    const periodEnd = new Date(periodYear, periodMonth, 0).toISOString().split('T')[0];

    // Generate payment records for all residents (upsert to avoid duplicates)
    const payments = residents.map((r: { id: string }) => ({
      tenant_id: tenantId,
      resident_id: r.id,
      category_id: selectedCategory,
      amount: category.amount,
      period_start: periodStart,
      period_end: periodEnd,
      payment_date: new Date().toISOString().split('T')[0],
      recorded_by: user.id,
    }));

    // Insert — duplicates will be rejected by unique constraint
    const { data, error } = await supabase.functions.invoke('record-iuran-payments', {
      body: { payments },
    });

    if (error) {
      const message = error.message || data?.error || '';
      if (message.includes('duplicate') || message.includes('unique')) {
        setMessage(`Tagihan sudah pernah diterbitkan untuk periode ini. ${residents.length} warga sudah tercatat.`);
      } else {
        setMessage(`Gagal: ${message || 'Terjadi kesalahan'}`);
      }
    } else if (data?.error) {
      if (data.error.includes('duplicate') || data.error.includes('unique')) {
        setMessage(`Tagihan sudah pernah diterbitkan untuk periode ini. ${residents.length} warga sudah tercatat.`);
      } else {
        setMessage(`Gagal: ${data.error}`);
      }
    } else {
      setMessage(`Berhasil menerbitkan tagihan ke ${residents.length} warga untuk ${category.name} periode ${periodMonth}/${periodYear}`);
    }

    setPublishing(false);
    load();
  }

  const months = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

  if (loading) {
    return (
      <div>
        <h1 className="text-xl font-bold text-slate-900">Terbitkan Tagihan</h1>
        <p className="text-sm text-slate-500 mt-1">Memuat...</p>
      </div>
    );
  }

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-xl font-bold text-slate-900">Terbitkan Tagihan</h1>
        <p className="text-sm text-slate-500 mt-1">Broadcast tagihan iuran ke semua warga aktif</p>
      </div>

      {/* Publish form */}
      <div className="bg-white rounded-xl border border-slate-200 shadow-sm p-6 space-y-5 mb-6">
        <h2 className="text-base font-semibold text-slate-900">Buat Tagihan Baru</h2>

        {categories.length === 0 ? (
          <p className="text-sm text-slate-500">Belum ada kategori iuran. Buat kategori terlebih dahulu.</p>
        ) : (
          <>
            <div>
              <label className="block text-sm font-medium text-slate-700 mb-1.5">Kategori Iuran</label>
              <select value={selectedCategory} onChange={e => setSelectedCategory(e.target.value)} className="w-full px-3 py-2.5 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500">
                <option value="">Pilih kategori</option>
                {categories.map(c => (
                  <option key={c.id} value={c.id}>{c.name} — Rp {c.amount.toLocaleString('id-ID')}</option>
                ))}
              </select>
            </div>

            <div className="grid grid-cols-2 gap-4">
              <div>
                <label className="block text-sm font-medium text-slate-700 mb-1.5">Bulan</label>
                <select value={periodMonth} onChange={e => setPeriodMonth(Number(e.target.value))} className="w-full px-3 py-2.5 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500">
                  {months.map((m, i) => (
                    <option key={i} value={i + 1}>{m}</option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-sm font-medium text-slate-700 mb-1.5">Tahun</label>
                <select value={periodYear} onChange={e => setPeriodYear(Number(e.target.value))} className="w-full px-3 py-2.5 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500">
                  {[2025, 2026, 2027].map(y => (
                    <option key={y} value={y}>{y}</option>
                  ))}
                </select>
              </div>
            </div>

            {/* Preview */}
            {selectedCategory && (
              <div className="p-4 bg-teal-50 rounded-lg border border-teal-100">
                <p className="text-sm text-teal-800">
                  Akan menerbitkan tagihan <strong>{categories.find(c => c.id === selectedCategory)?.name}</strong> sebesar <strong>Rp {categories.find(c => c.id === selectedCategory)?.amount.toLocaleString('id-ID')}</strong> untuk periode <strong>{months[periodMonth - 1]} {periodYear}</strong> ke semua warga aktif.
                </p>
              </div>
            )}

            {message && (
              <p className={`text-sm ${message.startsWith('Berhasil') ? 'text-teal-600' : 'text-red-600'}`}>{message}</p>
            )}

            <button
              onClick={handlePublish}
              disabled={!selectedCategory || publishing}
              className="px-6 py-2.5 bg-teal-500 text-white text-sm font-medium rounded-lg hover:bg-teal-600 disabled:opacity-40 disabled:cursor-not-allowed transition-colors"
            >
              {publishing ? 'Menerbitkan...' : 'Terbitkan Tagihan'}
            </button>
          </>
        )}
      </div>

      {/* Published history */}
      <div className="bg-white rounded-xl border border-slate-200 shadow-sm p-6">
        <h2 className="text-base font-semibold text-slate-900 mb-4">Riwayat Tagihan</h2>
        {published.length === 0 ? (
          <p className="text-sm text-slate-400 text-center py-4">Belum ada tagihan yang diterbitkan</p>
        ) : (
          <div className="space-y-3">
            {published.map((bill, i) => (
              <div key={i} className="flex items-center justify-between p-3 rounded-lg border border-slate-100">
                <div>
                  <p className="text-sm font-medium text-slate-900">{bill.category_name}</p>
                  <p className="text-xs text-slate-500">{bill.period}</p>
                </div>
                <div className="text-right">
                  <p className="text-sm font-semibold text-teal-600">Rp {bill.total_amount.toLocaleString('id-ID')}</p>
                  <p className="text-xs text-slate-400">{bill.paid_count} terbayar</p>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
