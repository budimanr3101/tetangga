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
  category_id: string;
  period: string;
  period_start: string;
  total_residents: number;
  paid_count: number;
  total_amount: number;
}

/** Bills grouped by month for the accordion view */
interface MonthGroup {
  label: string; // "Juni 2026"
  periodStart: string; // "2026-06-01" for querying
  bills: PublishedBill[];
  totalAmount: number;
  totalPaid: number;
  totalResidents: number;
}

interface Resident {
  id: string;
  display_name: string;
  unit_label: string;
  phone: string;
}

interface PaymentRecord {
  resident_id: string;
  category_id: string;
  amount: number;
  payment_date: string;
}

const MONTHS = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

export default function PublishBillPage() {
  const tenantId = useTenantId();
  const [categories, setCategories] = useState<Category[]>([]);
  const [published, setPublished] = useState<PublishedBill[]>([]);
  const [loading, setLoading] = useState(true);
  const [publishing, setPublishing] = useState(false);
  const [message, setMessage] = useState('');

  // Form — multi-select categories
  const [selectedCategories, setSelectedCategories] = useState<string[]>([]);
  const [periodMonth, setPeriodMonth] = useState(new Date().getMonth() + 1);
  const [periodYear, setPeriodYear] = useState(new Date().getFullYear());

  // History accordion state
  const [expandedMonth, setExpandedMonth] = useState<string | null>(null);
  const [monthResidents, setMonthResidents] = useState<Resident[]>([]);
  const [monthPayments, setMonthPayments] = useState<PaymentRecord[]>([]);
  const [loadingDetail, setLoadingDetail] = useState(false);

  useEffect(() => { if (tenantId) load(); }, [tenantId]);

  async function load() {
    if (!tenantId) return;
    const supabase = createClient();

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

  function toggleCategory(id: string) {
    setSelectedCategories(prev =>
      prev.includes(id) ? prev.filter(c => c !== id) : [...prev, id]
    );
  }

  function selectAllCategories() {
    if (selectedCategories.length === categories.length) {
      setSelectedCategories([]);
    } else {
      setSelectedCategories(categories.map(c => c.id));
    }
  }

  // Group published bills by month (period field = "YYYY-MM")
  const monthGroups: MonthGroup[] = (() => {
    const map = new Map<string, PublishedBill[]>();
    for (const bill of published) {
      // Group by period (YYYY-MM) so all categories in same month are together
      const key = bill.period || bill.period_start?.substring(0, 7) || 'unknown';
      const existing = map.get(key) ?? [];
      existing.push(bill);
      map.set(key, existing);
    }

    return Array.from(map.entries())
      .map(([period, bills]) => {
        // Parse period label from "YYYY-MM"
        let label = period;
        const match = period.match(/^(\d{4})-(\d{2})/);
        if (match) {
          const y = parseInt(match[1]);
          const m = parseInt(match[2]);
          label = `${MONTHS[m - 1]} ${y}`;
        }

        // Use the first day of the month as periodStart for querying payments
        const periodStart = `${period}-01`;
        const totalAmount = bills.reduce((s, b) => s + b.total_amount, 0);
        const totalPaid = bills.reduce((s, b) => s + b.paid_count, 0);
        const totalResidents = bills[0]?.total_residents ?? 0;

        return { label, periodStart, bills, totalAmount, totalPaid, totalResidents };
      })
      .sort((a, b) => b.periodStart.localeCompare(a.periodStart)); // newest first
  })();

  async function handleToggleMonth(periodStart: string) {
    if (expandedMonth === periodStart) {
      setExpandedMonth(null);
      setMonthResidents([]);
      setMonthPayments([]);
      return;
    }

    setExpandedMonth(periodStart);
    setLoadingDetail(true);

    if (!tenantId) { setLoadingDetail(false); return; }

    const supabase = createClient();

    // Load all active residents + payments for this period
    const [{ data: residents }, { data: payments }] = await Promise.all([
      supabase
        .from('profiles')
        .select('id, display_name, unit_label, phone')
        .eq('tenant_id', tenantId)
        .eq('status', 'active')
        .order('unit_label'),
      supabase
        .from('iuran_payments')
        .select('resident_id, category_id, amount, payment_date')
        .eq('tenant_id', tenantId)
        .eq('period_start', periodStart),
    ]);

    setMonthResidents((residents ?? []) as Resident[]);
    setMonthPayments((payments ?? []) as PaymentRecord[]);
    setLoadingDetail(false);
  }

  async function handlePublish() {
    if (selectedCategories.length === 0 || !tenantId) return;
    setPublishing(true);
    setMessage('');

    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) { setPublishing(false); return; }

    const periodStart = `${periodYear}-${String(periodMonth).padStart(2, '0')}-01`;
    const periodEnd = new Date(periodYear, periodMonth, 0).toISOString().split('T')[0];
    // Due date = end of the month (residents should pay by then)
    const dueDate = periodEnd;

    // "Terbitkan Tagihan" creates billing period records — NOT payment records.
    // Payment records are only created when admin explicitly records a payment
    // via "Catat Pembayaran" or "Tracker → Tandai Lunas".
    const billingPeriods = selectedCategories.map(catId => ({
      tenant_id: tenantId,
      category_id: catId,
      period_start: periodStart,
      period_end: periodEnd,
      due_date: dueDate,
    }));

    // Upsert to iuran_billing_periods (ignore if already exists for this period)
    const { error } = await supabase
      .from('iuran_billing_periods')
      .upsert(billingPeriods, {
        onConflict: 'tenant_id,category_id,period_start',
        ignoreDuplicates: true,
      });

    const selectedNames = selectedCategories
      .map(id => categories.find(c => c.id === id)?.name)
      .filter(Boolean)
      .join(', ');

    if (error) {
      const msg = error.message || '';
      if (msg.includes('duplicate') || msg.includes('unique')) {
        setMessage(`Tagihan sudah pernah diterbitkan untuk periode ini.`);
      } else {
        setMessage(`Gagal: ${msg || 'Terjadi kesalahan'}`);
      }
    } else {
      setMessage(
        `Berhasil menerbitkan tagihan ${selectedNames} ` +
        `periode ${MONTHS[periodMonth - 1]} ${periodYear}. ` +
        `Warga akan melihat tagihan ini di app. Pembayaran dicatat terpisah.`
      );
      setSelectedCategories([]);
    }

    setPublishing(false);
    load();
  }

  // Compute total for preview
  const selectedTotal = selectedCategories.reduce((sum, id) => {
    const cat = categories.find(c => c.id === id);
    return sum + (cat?.amount ?? 0);
  }, 0);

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
        <p className="text-sm text-slate-500 mt-1">Broadcast tagihan iuran ke semua warga aktif. Bisa pilih lebih dari 1 kategori untuk diterbitkan bersamaan.</p>
      </div>

      {/* Publish form */}
      <div className="bg-white rounded-xl border border-slate-200 shadow-sm p-6 space-y-5 mb-6">
        <h2 className="text-base font-semibold text-slate-900">Buat Tagihan Baru</h2>

        {categories.length === 0 ? (
          <p className="text-sm text-slate-500">Belum ada kategori iuran. Buat kategori terlebih dahulu.</p>
        ) : (
          <>
            {/* Multi-select categories */}
            <div>
              <div className="flex items-center justify-between mb-2">
                <label className="text-sm font-medium text-slate-700">
                  Kategori Iuran ({selectedCategories.length}/{categories.length} dipilih)
                </label>
                <button
                  type="button"
                  onClick={selectAllCategories}
                  className="text-xs text-teal-600 hover:text-teal-700 font-medium cursor-pointer"
                >
                  {selectedCategories.length === categories.length ? 'Batal Semua' : 'Pilih Semua'}
                </button>
              </div>
              <div className="border border-slate-200 rounded-lg divide-y divide-slate-100 max-h-56 overflow-y-auto">
                {categories.map(c => {
                  const isSelected = selectedCategories.includes(c.id);
                  return (
                    <label
                      key={c.id}
                      className={`flex items-center gap-3 px-4 py-3 cursor-pointer transition-colors ${
                        isSelected ? 'bg-teal-50/60' : 'hover:bg-slate-50'
                      }`}
                    >
                      <input
                        type="checkbox"
                        checked={isSelected}
                        onChange={() => toggleCategory(c.id)}
                        className="w-4 h-4 text-teal-600 rounded border-slate-300 focus:ring-teal-500/20"
                      />
                      <div className="flex-1 min-w-0">
                        <span className="text-sm font-medium text-slate-900">{c.name}</span>
                        <span className="text-xs text-slate-400 ml-2">({c.frequency})</span>
                      </div>
                      <span className="text-sm font-semibold text-slate-700 tabular-nums">
                        Rp {c.amount.toLocaleString('id-ID')}
                      </span>
                    </label>
                  );
                })}
              </div>
            </div>

            {/* Period */}
            <div className="grid grid-cols-2 gap-4">
              <div>
                <label className="block text-sm font-medium text-slate-700 mb-1.5">Bulan</label>
                <select
                  value={periodMonth}
                  onChange={e => setPeriodMonth(Number(e.target.value))}
                  className="w-full px-3 py-2.5 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500 cursor-pointer"
                >
                  {MONTHS.map((m, i) => (
                    <option key={i} value={i + 1}>{m}</option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-sm font-medium text-slate-700 mb-1.5">Tahun</label>
                <select
                  value={periodYear}
                  onChange={e => setPeriodYear(Number(e.target.value))}
                  className="w-full px-3 py-2.5 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500 cursor-pointer"
                >
                  {[2025, 2026, 2027].map(y => (
                    <option key={y} value={y}>{y}</option>
                  ))}
                </select>
              </div>
            </div>

            {/* Preview */}
            {selectedCategories.length > 0 && (
              <div className="p-4 bg-teal-50 rounded-lg border border-teal-100 space-y-2">
                <p className="text-sm font-medium text-teal-800">
                  Ringkasan tagihan untuk {MONTHS[periodMonth - 1]} {periodYear}:
                </p>
                <ul className="space-y-1">
                  {selectedCategories.map(id => {
                    const cat = categories.find(c => c.id === id);
                    if (!cat) return null;
                    return (
                      <li key={id} className="flex items-center justify-between text-sm text-teal-700">
                        <span>{cat.name}</span>
                        <span className="font-semibold tabular-nums">Rp {cat.amount.toLocaleString('id-ID')}</span>
                      </li>
                    );
                  })}
                </ul>
                {selectedCategories.length > 1 && (
                  <div className="pt-2 border-t border-teal-200 flex items-center justify-between text-sm font-bold text-teal-900">
                    <span>Total per warga</span>
                    <span className="tabular-nums">Rp {selectedTotal.toLocaleString('id-ID')}</span>
                  </div>
                )}
                <p className="text-xs text-teal-600 mt-1">
                  Akan diterbitkan ke semua warga aktif di komunitas ini.
                </p>
              </div>
            )}

            {message && (
              <p className={`text-sm ${message.startsWith('Berhasil') ? 'text-teal-600' : 'text-red-600'}`}>{message}</p>
            )}

            <button
              onClick={handlePublish}
              disabled={selectedCategories.length === 0 || publishing}
              className="px-6 py-2.5 bg-teal-500 text-white text-sm font-medium rounded-lg hover:bg-teal-600 disabled:opacity-40 disabled:cursor-not-allowed transition-colors cursor-pointer"
            >
              {publishing
                ? 'Menerbitkan...'
                : `Terbitkan ${selectedCategories.length} Tagihan`
              }
            </button>
          </>
        )}
      </div>

      {/* Published history — grouped by month */}
      <div className="bg-white rounded-xl border border-slate-200 shadow-sm p-6">
        <h2 className="text-base font-semibold text-slate-900 mb-4">Riwayat Tagihan</h2>
        {monthGroups.length === 0 ? (
          <p className="text-sm text-slate-400 text-center py-4">Belum ada tagihan yang diterbitkan</p>
        ) : (
          <div className="space-y-2">
            {monthGroups.map(group => {
              const isExpanded = expandedMonth === group.periodStart;
              return (
                <div key={group.periodStart} className="border border-slate-200 rounded-lg overflow-hidden">
                  {/* Month header — clickable */}
                  <button
                    onClick={() => handleToggleMonth(group.periodStart)}
                    className="w-full flex items-center justify-between px-4 py-3 bg-slate-50 hover:bg-slate-100 transition-colors cursor-pointer"
                  >
                    <div className="flex items-center gap-3">
                      <svg
                        className={`w-4 h-4 text-slate-400 transition-transform ${isExpanded ? 'rotate-90' : ''}`}
                        fill="none" viewBox="0 0 24 24" strokeWidth={2} stroke="currentColor"
                      >
                        <path strokeLinecap="round" strokeLinejoin="round" d="M8.25 4.5l7.5 7.5-7.5 7.5" />
                      </svg>
                      <div className="text-left">
                        <p className="text-sm font-semibold text-slate-900">{group.label}</p>
                        <p className="text-xs text-slate-500">{group.bills.length} kategori diterbitkan</p>
                      </div>
                    </div>
                    <div className="text-right">
                      <p className="text-sm font-semibold text-teal-600 tabular-nums">
                        Rp {group.totalAmount.toLocaleString('id-ID')}
                      </p>
                      <p className="text-xs text-slate-400">
                        {group.totalPaid}/{group.totalResidents} terbayar
                      </p>
                    </div>
                  </button>

                  {/* Expanded detail */}
                  {isExpanded && (
                    <div className="border-t border-slate-200 px-4 py-4 space-y-4">
                      {/* Category breakdown */}
                      <div>
                        <p className="text-xs font-medium text-slate-500 uppercase tracking-wider mb-2">Kategori</p>
                        <div className="space-y-1.5">
                          {group.bills.map(bill => (
                            <div key={bill.category_id} className="flex items-center justify-between text-sm">
                              <span className="text-slate-700">{bill.category_name}</span>
                              <div className="flex items-center gap-3">
                                <span className="text-xs text-slate-400">{bill.paid_count}/{bill.total_residents} bayar</span>
                                <span className="font-medium text-slate-900 tabular-nums">Rp {bill.total_amount.toLocaleString('id-ID')}</span>
                              </div>
                            </div>
                          ))}
                        </div>
                      </div>

                      {/* Resident payment status */}
                      {loadingDetail ? (
                        <p className="text-xs text-slate-400 text-center py-2">Memuat detail warga...</p>
                      ) : monthResidents.length > 0 ? (
                        <div>
                          <p className="text-xs font-medium text-slate-500 uppercase tracking-wider mb-2">Status Warga</p>
                          <div className="overflow-x-auto">
                            <table className="w-full text-xs">
                              <thead>
                                <tr className="border-b border-slate-100">
                                  <th className="text-left py-2 pr-2 font-medium text-slate-500">Nama</th>
                                  <th className="text-left py-2 pr-2 font-medium text-slate-500">Unit</th>
                                  {group.bills.map(bill => (
                                    <th key={bill.category_id} className="text-center py-2 px-1 font-medium text-slate-500 whitespace-nowrap">
                                      {bill.category_name}
                                    </th>
                                  ))}
                                </tr>
                              </thead>
                              <tbody className="divide-y divide-slate-50">
                                {monthResidents.map(r => (
                                  <tr key={r.id} className="hover:bg-slate-50">
                                    <td className="py-2 pr-2 text-slate-900 font-medium whitespace-nowrap">{r.display_name}</td>
                                    <td className="py-2 pr-2 text-slate-500">{r.unit_label}</td>
                                    {group.bills.map(bill => {
                                      const paid = monthPayments.some(
                                        p => p.resident_id === r.id && p.category_id === bill.category_id
                                      );
                                      return (
                                        <td key={bill.category_id} className="text-center py-2 px-1">
                                          {paid ? (
                                            <span className="inline-flex items-center justify-center w-5 h-5 rounded-full bg-emerald-100 text-emerald-600">
                                              <svg className="w-3 h-3" fill="none" viewBox="0 0 24 24" strokeWidth={3} stroke="currentColor">
                                                <path strokeLinecap="round" strokeLinejoin="round" d="M4.5 12.75l6 6 9-13.5" />
                                              </svg>
                                            </span>
                                          ) : (
                                            <span className="inline-flex items-center justify-center w-5 h-5 rounded-full bg-amber-100 text-amber-600">
                                              <svg className="w-3 h-3" fill="none" viewBox="0 0 24 24" strokeWidth={3} stroke="currentColor">
                                                <path strokeLinecap="round" strokeLinejoin="round" d="M6 18L18 6M6 6l12 12" />
                                              </svg>
                                            </span>
                                          )}
                                        </td>
                                      );
                                    })}
                                  </tr>
                                ))}
                              </tbody>
                            </table>
                          </div>
                        </div>
                      ) : null}
                    </div>
                  )}
                </div>
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
}
