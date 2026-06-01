'use client';

import { useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import { ConfirmDialog } from '@/components/confirm-dialog';
import {
  ArrowLeftIcon,
  MagnifyingGlassIcon,
  CheckCircleIcon,
  ExclamationCircleIcon,
  ChatBubbleLeftIcon,
  ArrowDownTrayIcon,
  PhotoIcon,
} from '@heroicons/react/24/outline';

interface Category {
  id: string;
  name: string;
  amount: number;
  frequency: 'monthly' | 'quarterly' | 'annual' | 'one-time';
  unit_type_amounts?: Record<string, number> | null;
}

interface Resident {
  id: string;
  display_name: string;
  unit_label: string;
  phone: string;
}

interface PaymentRow {
  id: string;
  resident_id: string;
  amount: number;
  payment_date: string;
  proof_image_url: string | null;
  period_start: string;
  period_end: string;
}

type StatusFilter = 'all' | 'paid' | 'unpaid';

const MONTHS = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

/**
 * Compute the canonical (period_start, period_end) for a given category
 * frequency and the user-selected month/year. Stored as YYYY-MM-DD strings to
 * match the `iuran_payments.period_start/period_end` DATE columns.
 *
 * For non-monthly frequencies the month selector represents:
 * - quarterly: the first month of the quarter the selected month falls in
 * - annual:    the entire selected year (month is ignored)
 * - one-time:  collapses to a single-day period on the 1st of the month
 */
function computePeriod(
  freq: Category['frequency'],
  year: number,
  month: number, // 1..12
): { start: string; end: string; label: string } {
  const pad = (n: number) => n.toString().padStart(2, '0');
  if (freq === 'annual') {
    return {
      start: `${year}-01-01`,
      end: `${year}-12-31`,
      label: `Tahun ${year}`,
    };
  }
  if (freq === 'quarterly') {
    const quarter = Math.floor((month - 1) / 3); // 0..3
    const startMonth = quarter * 3 + 1;
    const endMonth = startMonth + 2;
    const lastDay = new Date(year, endMonth, 0).getDate();
    return {
      start: `${year}-${pad(startMonth)}-01`,
      end: `${year}-${pad(endMonth)}-${pad(lastDay)}`,
      label: `Q${quarter + 1} ${year}`,
    };
  }
  if (freq === 'one-time') {
    return {
      start: `${year}-${pad(month)}-01`,
      end: `${year}-${pad(month)}-01`,
      label: `${MONTHS[month - 1]} ${year}`,
    };
  }
  // monthly
  const lastDay = new Date(year, month, 0).getDate();
  return {
    start: `${year}-${pad(month)}-01`,
    end: `${year}-${pad(month)}-${pad(lastDay)}`,
    label: `${MONTHS[month - 1]} ${year}`,
  };
}

function residentAmount(category: Category | null, resident: Resident): number {
  if (!category) return 0;
  // Future: could resolve `unit_type_amounts` based on resident.unit_data;
  // for now we fall back to the category default amount.
  return category.amount;
}

function csvEscape(value: string): string {
  if (/[",\n]/.test(value)) return `"${value.replace(/"/g, '""')}"`;
  return value;
}

export default function TrackerPage() {
  const tenantId = useTenantId();
  const supabase = useMemo(() => createClient(), []);

  const today = new Date();
  const [categories, setCategories] = useState<Category[]>([]);
  const [residents, setResidents] = useState<Resident[]>([]);
  const [payments, setPayments] = useState<PaymentRow[]>([]);
  const [selectedCategoryId, setSelectedCategoryId] = useState('');
  const [year, setYear] = useState<number>(today.getFullYear());
  const [month, setMonth] = useState<number>(today.getMonth() + 1);
  const [statusFilter, setStatusFilter] = useState<StatusFilter>('all');
  const [search, setSearch] = useState('');
  const [loadingMeta, setLoadingMeta] = useState(true);
  const [loadingPayments, setLoadingPayments] = useState(false);
  const [actingId, setActingId] = useState<string | null>(null);
  const [error, setError] = useState('');

  const [confirmDialog, setConfirmDialog] = useState<{
    open: boolean;
    title: string;
    message: string;
    variant: 'primary' | 'destructive';
    onConfirm: () => void | Promise<void>;
  }>({ open: false, title: '', message: '', variant: 'primary', onConfirm: () => {} });
  const [dialogLoading, setDialogLoading] = useState(false);

  const selectedCategory = useMemo(
    () => categories.find(c => c.id === selectedCategoryId) ?? null,
    [categories, selectedCategoryId],
  );

  const period = useMemo(() => {
    if (!selectedCategory) return null;
    return computePeriod(selectedCategory.frequency, year, month);
  }, [selectedCategory, year, month]);

  // Load categories + residents on mount
  useEffect(() => {
    if (!tenantId) return;
    let cancelled = false;
    (async () => {
      setLoadingMeta(true);
      const [{ data: cats }, { data: res }] = await Promise.all([
        supabase
          .from('iuran_categories')
          .select('id, name, amount, frequency, unit_type_amounts')
          .eq('tenant_id', tenantId)
          .eq('is_active', true)
          .order('name'),
        supabase
          .from('profiles')
          .select('id, display_name, unit_label, phone')
          .eq('tenant_id', tenantId)
          .eq('status', 'active')
          .order('unit_label'),
      ]);
      if (cancelled) return;
      const safeCats = (cats as Category[]) ?? [];
      setCategories(safeCats);
      setResidents((res as Resident[]) ?? []);
      // Default to first monthly category, otherwise first active.
      if (!selectedCategoryId && safeCats.length > 0) {
        const defaultCat = safeCats.find(c => c.frequency === 'monthly') ?? safeCats[0];
        setSelectedCategoryId(defaultCat.id);
      }
      setLoadingMeta(false);
    })();
    return () => {
      cancelled = true;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [tenantId]);

  // Reload payments when (category, period) changes
  useEffect(() => {
    if (!tenantId || !selectedCategory || !period) {
      setPayments([]);
      return;
    }
    let cancelled = false;
    (async () => {
      setLoadingPayments(true);
      setError('');
      const { data, error: fetchErr } = await supabase
        .from('iuran_payments')
        .select('id, resident_id, amount, payment_date, proof_image_url, period_start, period_end')
        .eq('tenant_id', tenantId)
        .eq('category_id', selectedCategory.id)
        .eq('period_start', period.start);
      if (cancelled) return;
      if (fetchErr) setError(fetchErr.message);
      setPayments((data as PaymentRow[]) ?? []);
      setLoadingPayments(false);
    })();
    return () => {
      cancelled = true;
    };
  }, [tenantId, selectedCategory, period, supabase]);

  const paidByResidentId = useMemo(() => {
    const map = new Map<string, PaymentRow>();
    payments.forEach(p => map.set(p.resident_id, p));
    return map;
  }, [payments]);

  const filteredResidents = useMemo(() => {
    const q = search.trim().toLowerCase();
    return residents.filter(r => {
      const isPaid = paidByResidentId.has(r.id);
      if (statusFilter === 'paid' && !isPaid) return false;
      if (statusFilter === 'unpaid' && isPaid) return false;
      if (q) {
        return (
          r.display_name.toLowerCase().includes(q) ||
          r.unit_label.toLowerCase().includes(q) ||
          r.phone.includes(q)
        );
      }
      return true;
    });
  }, [residents, paidByResidentId, statusFilter, search]);

  const stats = useMemo(() => {
    const total = residents.length;
    const paid = paidByResidentId.size;
    const unpaid = total - paid;
    const collected = payments.reduce((sum, p) => sum + (p.amount ?? 0), 0);
    const expected = selectedCategory
      ? residents.reduce((sum, r) => sum + residentAmount(selectedCategory, r), 0)
      : 0;
    const compliancePct = total === 0 ? 0 : Math.round((paid / total) * 100);
    return { total, paid, unpaid, collected, expected, compliancePct };
  }, [residents, paidByResidentId, payments, selectedCategory]);

  async function markAsPaid(resident: Resident) {
    if (!tenantId) {
      setError('Tenant belum dipilih');
      return;
    }
    if (!selectedCategory) {
      setError('Pilih kategori iuran terlebih dahulu');
      return;
    }
    if (!period) {
      setError('Periode tidak valid');
      return;
    }
    setActingId(resident.id);
    setError('');
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      setError('Sesi tidak valid');
      setActingId(null);
      return;
    }
    const amount = residentAmount(selectedCategory, resident);
    const today = new Date().toISOString().split('T')[0];
    const { data, error: invokeErr } = await supabase.functions.invoke('record-iuran-payments', {
      body: {
        payments: [{
          tenant_id: tenantId,
          resident_id: resident.id,
          category_id: selectedCategory.id,
          amount,
          period_start: period.start,
          period_end: period.end,
          payment_date: today,
          recorded_by: user.id,
        }],
      },
    });
    if (invokeErr || data?.error) {
      const msg = (invokeErr?.message ?? data?.error ?? '').toString();
      if (msg.includes('duplicate') || msg.includes('unique')) {
        setError(`${resident.display_name} sudah tercatat membayar untuk periode ini`);
      } else {
        setError(`Gagal mencatat: ${msg || 'Terjadi kesalahan'}`);
      }
      setActingId(null);
      return;
    }
    // Refetch payments for the period so the row flips to "Lunas".
    const { data: refreshed, error: refreshErr } = await supabase
      .from('iuran_payments')
      .select('id, resident_id, amount, payment_date, proof_image_url, period_start, period_end')
      .eq('tenant_id', tenantId)
      .eq('category_id', selectedCategory.id)
      .eq('period_start', period.start);
    if (refreshErr) {
      setError(`Tersimpan, tapi gagal memuat ulang: ${refreshErr.message}`);
    }
    setPayments((refreshed as PaymentRow[]) ?? []);
    setActingId(null);
  }

  function confirmUnmark(resident: Resident, payment: PaymentRow) {
    setConfirmDialog({
      open: true,
      title: 'Batalkan Pembayaran',
      message: `Hapus catatan pembayaran "${selectedCategory?.name}" untuk ${resident.display_name} pada ${period?.label}? Tindakan ini akan menghapus record pembayaran.`,
      variant: 'destructive',
      onConfirm: async () => {
        setDialogLoading(true);
        setError('');
        const { error: delErr } = await supabase
          .from('iuran_payments')
          .delete()
          .eq('id', payment.id);
        if (delErr) {
          setError(`Gagal menghapus: ${delErr.message}`);
        } else {
          setPayments(prev => prev.filter(p => p.id !== payment.id));
        }
        setDialogLoading(false);
        setConfirmDialog(d => ({ ...d, open: false }));
      },
    });
  }

  function sendWhatsApp(resident: Resident) {
    if (!selectedCategory || !period) return;
    const amount = residentAmount(selectedCategory, resident);
    const waPhone = resident.phone.startsWith('0') ? '62' + resident.phone.slice(1) : resident.phone;
    const text =
      `Halo ${resident.display_name}, ini pengingat pembayaran iuran *${selectedCategory.name}* untuk periode *${period.label}* sebesar *Rp ${amount.toLocaleString('id-ID')}*. ` +
      `Mohon segera lakukan pembayaran ke admin RT. Terima kasih!`;
    window.open(`https://wa.me/${waPhone}?text=${encodeURIComponent(text)}`, '_blank');
  }

  function exportCsv() {
    if (!selectedCategory || !period) return;
    const header = ['Nama', 'Unit', 'No HP', 'Status', 'Tanggal Bayar', 'Jumlah'];
    const rows = filteredResidents.map(r => {
      const p = paidByResidentId.get(r.id);
      return [
        csvEscape(r.display_name),
        csvEscape(r.unit_label),
        csvEscape(r.phone),
        p ? 'Lunas' : 'Belum Bayar',
        p ? p.payment_date : '',
        p ? p.amount.toString() : residentAmount(selectedCategory, r).toString(),
      ].join(',');
    });
    const blob = new Blob([[header.join(','), ...rows].join('\n')], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `iuran-${selectedCategory.name}-${period.label}.csv`.replace(/\s+/g, '-').toLowerCase();
    document.body.appendChild(a);
    a.click();
    document.body.removeChild(a);
    URL.revokeObjectURL(url);
  }

  if (!tenantId && !loadingMeta) {
    return <NoTenantSelected />;
  }

  // Year selector range: from 2 years ago to current year + 1
  const currentYear = today.getFullYear();
  const yearOptions = [currentYear - 2, currentYear - 1, currentYear, currentYear + 1];

  return (
    <div className="space-y-5">
      <div className="flex items-center gap-2">
        <Link
          href="/iuran"
          className="p-1.5 rounded-btn hover:bg-slate-100 text-slate-500 hover:text-slate-700 transition-colors cursor-pointer"
          aria-label="Kembali"
        >
          <ArrowLeftIcon className="w-4 h-4" />
        </Link>
        <div>
          <h1 className="text-xl font-semibold text-slate-900">Tracker Pembayaran</h1>
          <p className="text-sm text-slate-500 mt-0.5">Pantau warga yang sudah dan belum bayar per periode</p>
        </div>
      </div>

      {/* Filters */}
      <div className="bg-white rounded-xl border border-slate-200 shadow-sm p-4">
        <div className="grid grid-cols-1 sm:grid-cols-4 gap-3">
          <div>
            <label className="block text-xs font-medium text-slate-700 mb-1">Kategori Iuran</label>
            <select
              value={selectedCategoryId}
              onChange={e => setSelectedCategoryId(e.target.value)}
              className="w-full px-3 py-2 border border-slate-200 rounded-btn text-sm bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary cursor-pointer"
              disabled={loadingMeta}
            >
              {categories.length === 0 && <option value="">Belum ada kategori aktif</option>}
              {categories.map(c => (
                <option key={c.id} value={c.id}>
                  {c.name} — Rp {c.amount.toLocaleString('id-ID')} ({c.frequency})
                </option>
              ))}
            </select>
          </div>

          <div>
            <label className="block text-xs font-medium text-slate-700 mb-1">Bulan</label>
            <select
              value={month}
              onChange={e => setMonth(Number(e.target.value))}
              className="w-full px-3 py-2 border border-slate-200 rounded-btn text-sm bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary cursor-pointer disabled:opacity-50"
              disabled={selectedCategory?.frequency === 'annual'}
            >
              {MONTHS.map((m, i) => (
                <option key={m} value={i + 1}>{m}</option>
              ))}
            </select>
          </div>

          <div>
            <label className="block text-xs font-medium text-slate-700 mb-1">Tahun</label>
            <select
              value={year}
              onChange={e => setYear(Number(e.target.value))}
              className="w-full px-3 py-2 border border-slate-200 rounded-btn text-sm bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary cursor-pointer"
            >
              {yearOptions.map(y => (
                <option key={y} value={y}>{y}</option>
              ))}
            </select>
          </div>

          <div className="flex items-end">
            <button
              onClick={exportCsv}
              disabled={!selectedCategory || filteredResidents.length === 0}
              className="w-full inline-flex items-center justify-center gap-2 px-3 py-2 border border-slate-200 rounded-btn text-sm font-medium text-slate-700 hover:bg-slate-50 disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer transition-colors"
            >
              <ArrowDownTrayIcon className="w-4 h-4" />
              Ekspor CSV
            </button>
          </div>
        </div>
        {period && (
          <p className="text-xs text-slate-500 mt-3">
            Periode: <span className="font-medium text-slate-700">{period.label}</span>
            <span className="text-slate-400"> · {period.start} s/d {period.end}</span>
          </p>
        )}
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        <StatCard label="Total Warga" value={stats.total.toString()} tone="default" />
        <StatCard
          label="Sudah Bayar"
          value={`${stats.paid} (${stats.compliancePct}%)`}
          tone="success"
        />
        <StatCard label="Belum Bayar" value={stats.unpaid.toString()} tone="warning" />
        <StatCard
          label="Terkumpul / Target"
          value={`Rp ${stats.collected.toLocaleString('id-ID')} / Rp ${stats.expected.toLocaleString('id-ID')}`}
          tone="default"
          small
        />
      </div>

      {/* Search + tabs */}
      <div className="flex flex-col sm:flex-row gap-3">
        <div className="relative flex-1 max-w-sm">
          <MagnifyingGlassIcon className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400" />
          <input
            type="text"
            placeholder="Cari nama, unit, atau No HP..."
            value={search}
            onChange={e => setSearch(e.target.value)}
            className="w-full pl-9 pr-3 py-2 border border-slate-200 rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary placeholder:text-slate-400"
          />
        </div>
        <div className="flex gap-1 border-b border-slate-200 sm:border-none">
          {([
            { key: 'all', label: `Semua (${stats.total})` },
            { key: 'paid', label: `Sudah Bayar (${stats.paid})` },
            { key: 'unpaid', label: `Belum Bayar (${stats.unpaid})` },
          ] as const).map(tab => (
            <button
              key={tab.key}
              onClick={() => setStatusFilter(tab.key)}
              className={`px-3 py-2 text-sm font-medium border-b-2 transition-colors cursor-pointer whitespace-nowrap ${
                statusFilter === tab.key
                  ? 'border-primary text-primary'
                  : 'border-transparent text-slate-500 hover:text-slate-900'
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>
      </div>

      {error && (
        <div className="p-3 bg-red-50 border border-red-100 rounded-btn text-sm text-error">{error}</div>
      )}

      {/* Table */}
      <div className="bg-white rounded-xl border border-slate-200 shadow-sm overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-slate-200 bg-slate-50">
                <th className="text-left px-5 py-3 font-medium text-slate-500 text-xs uppercase tracking-wider">Nama</th>
                <th className="text-left px-5 py-3 font-medium text-slate-500 text-xs uppercase tracking-wider">Unit</th>
                <th className="text-left px-5 py-3 font-medium text-slate-500 text-xs uppercase tracking-wider">Status</th>
                <th className="text-left px-5 py-3 font-medium text-slate-500 text-xs uppercase tracking-wider">Tanggal Bayar</th>
                <th className="text-right px-5 py-3 font-medium text-slate-500 text-xs uppercase tracking-wider">Jumlah</th>
                <th className="text-right px-5 py-3 font-medium text-slate-500 text-xs uppercase tracking-wider">Aksi</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {!selectedCategory ? (
                <tr><td colSpan={6} className="px-5 py-10 text-center text-slate-400">Pilih kategori iuran terlebih dahulu</td></tr>
              ) : loadingMeta || loadingPayments ? (
                <tr><td colSpan={6} className="px-5 py-10 text-center text-slate-400">Memuat data...</td></tr>
              ) : filteredResidents.length === 0 ? (
                <tr><td colSpan={6} className="px-5 py-10 text-center text-slate-400">Tidak ada warga yang cocok</td></tr>
              ) : (
                filteredResidents.map(r => {
                  const p = paidByResidentId.get(r.id);
                  const amount = p?.amount ?? residentAmount(selectedCategory, r);
                  return (
                    <tr key={r.id} className="hover:bg-slate-50 transition-colors">
                      <td className="px-5 py-3">
                        <p className="font-medium text-slate-900">{r.display_name}</p>
                        <p className="text-xs text-slate-400 mt-0.5 tabular-nums">{r.phone}</p>
                      </td>
                      <td className="px-5 py-3 text-slate-600">{r.unit_label}</td>
                      <td className="px-5 py-3">
                        {p ? (
                          <span className="inline-flex items-center gap-1 px-2 py-0.5 text-xs font-medium rounded-pill bg-emerald-50 text-emerald-700 border border-emerald-200">
                            <CheckCircleIcon className="w-3.5 h-3.5" />
                            Lunas
                          </span>
                        ) : (
                          <span className="inline-flex items-center gap-1 px-2 py-0.5 text-xs font-medium rounded-pill bg-amber-50 text-amber-700 border border-amber-200">
                            <ExclamationCircleIcon className="w-3.5 h-3.5" />
                            Belum Bayar
                          </span>
                        )}
                      </td>
                      <td className="px-5 py-3 text-slate-600 tabular-nums">
                        {p ? new Date(p.payment_date).toLocaleDateString('id-ID') : '—'}
                      </td>
                      <td className="px-5 py-3 text-right text-slate-900 tabular-nums">
                        Rp {amount.toLocaleString('id-ID')}
                      </td>
                      <td className="px-5 py-3">
                        <div className="flex items-center justify-end gap-1">
                          {p ? (
                            <>
                              {p.proof_image_url && (
                                <a
                                  href={p.proof_image_url}
                                  target="_blank"
                                  rel="noopener noreferrer"
                                  title="Lihat bukti"
                                  className="p-1.5 text-slate-400 hover:text-primary hover:bg-primary/5 rounded transition-colors cursor-pointer"
                                >
                                  <PhotoIcon className="w-4 h-4" />
                                </a>
                              )}
                              <button
                                onClick={() => confirmUnmark(r, p)}
                                disabled={dialogLoading}
                                className="text-xs px-2 py-1 bg-red-50 text-red-700 rounded hover:bg-red-100 disabled:opacity-50 cursor-pointer"
                              >
                                Batalkan
                              </button>
                            </>
                          ) : (
                            <>
                              <button
                                onClick={() => sendWhatsApp(r)}
                                title="Kirim pengingat WA"
                                className="p-1.5 text-slate-400 hover:text-green-600 hover:bg-green-50 rounded transition-colors cursor-pointer"
                              >
                                <ChatBubbleLeftIcon className="w-4 h-4" />
                              </button>
                              <button
                                onClick={() => markAsPaid(r)}
                                disabled={actingId === r.id}
                                className="text-xs px-2 py-1 bg-emerald-50 text-emerald-700 rounded hover:bg-emerald-100 disabled:opacity-50 cursor-pointer font-medium"
                              >
                                {actingId === r.id ? 'Menyimpan...' : 'Tandai Lunas'}
                              </button>
                            </>
                          )}
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      <ConfirmDialog
        open={confirmDialog.open}
        onClose={() => setConfirmDialog(d => ({ ...d, open: false }))}
        onConfirm={confirmDialog.onConfirm}
        title={confirmDialog.title}
        message={confirmDialog.message}
        variant={confirmDialog.variant}
        loading={dialogLoading}
      />
    </div>
  );
}

function StatCard({
  label,
  value,
  tone,
  small,
}: {
  label: string;
  value: string;
  tone: 'default' | 'success' | 'warning';
  small?: boolean;
}) {
  const toneClass =
    tone === 'success'
      ? 'text-emerald-700'
      : tone === 'warning'
        ? 'text-amber-700'
        : 'text-slate-900';
  return (
    <div className="bg-white rounded-xl border border-slate-200 shadow-sm p-4">
      <p className="text-xs font-medium text-slate-500">{label}</p>
      <p className={`mt-1 ${small ? 'text-sm' : 'text-lg'} font-semibold ${toneClass}`}>{value}</p>
    </div>
  );
}
