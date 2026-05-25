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
  const [selectedCategoryIds, setSelectedCategoryIds] = useState<string[]>([]);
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

    const { data: billData } = await supabase.functions.invoke('list-iuran-bills', {
      body: { tenant_id: tenantId },
    });

    setPublished((billData?.bills ?? []) as PublishedBill[]);
    setLoading(false);
  }

  async function handlePublish() {
    if (selectedCategoryIds.length === 0 || !tenantId) return;
    setPublishing(true);
    setMessage('');

    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) { setPublishing(false); return; }

    const selectedCategories = categories.filter(c => selectedCategoryIds.includes(c.id));
    if (selectedCategories.length === 0) { setPublishing(false); return; }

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

    // Generate payment records for all selected categories and active residents.
    const payments = selectedCategories.flatMap(category =>
      residents.map((r: { id: string }) => ({
        tenant_id: tenantId,
        resident_id: r.id,
        category_id: category.id,
        amount: category.amount,
        period_start: periodStart,
        period_end: periodEnd,
        payment_date: new Date().toISOString().split('T')[0],
        recorded_by: user.id,
      })),
    );

    // Insert — duplicates will be rejected by unique constraint
    const { data, error } = await supabase.functions.invoke('record-iuran-payments', {
      body: { payments },
    });

    if (error) {
      const message = error.message || data?.error || '';
      if (message.includes('duplicate') || message.includes('unique')) {
        setMessage(`Tagihan sudah pernah diterbitkan untuk periode ini. ${selectedCategories.length} kategori dan ${residents.length} warga sudah tercatat.`);
      } else {
        setMessage(`Gagal: ${message || 'Terjadi kesalahan'}`);
      }
    } else if (data?.error) {
      if (data.error.includes('duplicate') || data.error.includes('unique')) {
        setMessage(`Tagihan sudah pernah diterbitkan untuk periode ini. ${selectedCategories.length} kategori dan ${residents.length} warga sudah tercatat.`);
      } else {
        setMessage(`Gagal: ${data.error}`);
      }
    } else {
      const insertedCount = data?.inserted_count ?? data?.count ?? 0;
      const duplicateCount = data?.duplicate_count ?? 0;

      if (insertedCount === 0 && duplicateCount > 0) {
        setMessage(`Semua tagihan yang dipilih sudah pernah diterbitkan untuk periode ${periodMonth}/${periodYear}.`);
      } else if (duplicateCount > 0) {
        setMessage(`Berhasil menerbitkan ${insertedCount} tagihan baru. ${duplicateCount} tagihan sudah pernah diterbitkan dan dilewati.`);
      } else {
        setMessage(`Berhasil menerbitkan ${selectedCategories.length} kategori tagihan ke ${residents.length} warga untuk periode ${periodMonth}/${periodYear}`);
      }
    }

    setPublishing(false);
    load();
  }

  function toggleCategory(categoryId: string) {
    setSelectedCategoryIds(current =>
      current.includes(categoryId)
        ? current.filter(id => id !== categoryId)
        : [...current, categoryId],
    );
  }

  const selectedCategories = categories.filter(c => selectedCategoryIds.includes(c.id));
  const selectedTotal = selectedCategories.reduce((total, category) => total + category.amount, 0);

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
              <div className="flex items-center justify-between mb-2">
                <label className="block text-sm font-medium text-slate-700">Kategori Iuran</label>
                <span className="text-xs text-slate-400">{selectedCategoryIds.length} dipilih</span>
              </div>
              <div className="space-y-2 rounded-lg border border-slate-200 p-3">
                {categories.map(c => {
                  const checked = selectedCategoryIds.includes(c.id);

                  return (
                    <label key={c.id} className={`flex cursor-pointer items-center justify-between rounded-lg border px-3 py-2.5 transition-colors ${checked ? 'border-teal-200 bg-teal-50' : 'border-slate-100 hover:bg-slate-50'}`}>
                      <span className="flex items-center gap-3">
                        <input
                          type="checkbox"
                          checked={checked}
                          onChange={() => toggleCategory(c.id)}
                          className="h-4 w-4 rounded border-slate-300 text-teal-600 focus:ring-teal-500"
                        />
                        <span className="text-sm font-medium text-slate-800">{c.name}</span>
                      </span>
                      <span className="text-sm text-slate-500">Rp {c.amount.toLocaleString('id-ID')}</span>
                    </label>
                  );
                })}
              </div>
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
            {selectedCategories.length > 0 && (
              <div className="p-4 bg-teal-50 rounded-lg border border-teal-100">
                <p className="text-sm text-teal-800 leading-6">
                  Akan menerbitkan <strong>{selectedCategories.length} kategori</strong> tagihan sebesar <strong>Rp {selectedTotal.toLocaleString('id-ID')}</strong> per warga untuk periode <strong>{months[periodMonth - 1]} {periodYear}</strong> ke semua warga aktif.
                </p>
                <p className="mt-2 text-xs text-teal-700">{selectedCategories.map(c => c.name).join(', ')}</p>
              </div>
            )}

            {message && (
              <p className={`text-sm ${message.startsWith('Berhasil') ? 'text-teal-600' : 'text-red-600'}`}>{message}</p>
            )}

            <button
              onClick={handlePublish}
              disabled={selectedCategoryIds.length === 0 || publishing}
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
