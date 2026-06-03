'use client';

import { useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import { swalSuccess, swalError } from '@/lib/swal';
import {
  BanknotesIcon,
  ChevronRightIcon,
  CheckCircleIcon,
  ExclamationCircleIcon,
  MagnifyingGlassIcon,
  ArrowTopRightOnSquareIcon,
  ArrowLeftIcon,
} from '@heroicons/react/24/outline';

interface Category {
  id: string;
  name: string;
  amount: number;
  frequency: string;
}

/** A category that has a published billing period for the selected month. */
interface BilledCategory {
  categoryId: string;
  name: string;
  amount: number;
  frequency: string;
  periodStart: string; // YYYY-MM-DD (first of month)
  periodEnd: string; // YYYY-MM-DD (last day of month)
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
}

const MONTHS = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

const pad = (n: number) => n.toString().padStart(2, '0');

export default function PaymentsPage() {
  const tenantId = useTenantId();
  const supabase = useMemo(() => createClient(), []);

  const today = new Date();
  const [month, setMonth] = useState(today.getMonth() + 1);
  const [year, setYear] = useState(today.getFullYear());

  const [residents, setResidents] = useState<Resident[]>([]);
  const [categoriesById, setCategoriesById] = useState<Map<string, Category>>(new Map());
  const [billed, setBilled] = useState<BilledCategory[]>([]);
  const [payments, setPayments] = useState<PaymentRecord[]>([]);

  const [loadingMeta, setLoadingMeta] = useState(true);
  const [loadingMonth, setLoadingMonth] = useState(false);

  // Which billed category is currently expanded for recording.
  const [openCategoryId, setOpenCategoryId] = useState<string | null>(null);
  const [selected, setSelected] = useState<Set<string>>(new Set());
  const [search, setSearch] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const monthStart = `${year}-${pad(month)}-01`;

  // Load residents + category lookup once per tenant.
  useEffect(() => {
    if (!tenantId) return;
    let cancelled = false;
    (async () => {
      setLoadingMeta(true);
      const [{ data: res }, { data: cats }] = await Promise.all([
        supabase
          .from('profiles')
          .select('id, display_name, unit_label, phone')
          .eq('tenant_id', tenantId)
          .eq('status', 'active')
          .order('unit_label'),
        supabase
          .from('iuran_categories')
          .select('id, name, amount, frequency')
          .eq('tenant_id', tenantId),
      ]);
      if (cancelled) return;
      setResidents((res as Resident[]) ?? []);
      const map = new Map<string, Category>();
      ((cats as Category[]) ?? []).forEach(c => map.set(c.id, c));
      setCategoriesById(map);
      setLoadingMeta(false);
    })();
    return () => { cancelled = true; };
  }, [tenantId, supabase]);

  // Load billed categories + payments whenever the month changes.
  useEffect(() => {
    if (!tenantId || categoriesById.size === 0) return;
    let cancelled = false;
    (async () => {
      setLoadingMonth(true);
      setOpenCategoryId(null);
      setSelected(new Set());

      const [{ data: periods }, { data: pays }] = await Promise.all([
        supabase
          .from('iuran_billing_periods')
          .select('category_id, period_start, period_end')
          .eq('tenant_id', tenantId)
          .eq('period_start', monthStart),
        supabase
          .from('iuran_payments')
          .select('resident_id, category_id')
          .eq('tenant_id', tenantId)
          .eq('period_start', monthStart),
      ]);
      if (cancelled) return;

      const billedList: BilledCategory[] = (periods ?? [])
        .map(p => {
          const cat = categoriesById.get(p.category_id as string);
          if (!cat) return null;
          return {
            categoryId: cat.id,
            name: cat.name,
            amount: cat.amount,
            frequency: cat.frequency,
            periodStart: p.period_start as string,
            periodEnd: p.period_end as string,
          };
        })
        .filter((b): b is BilledCategory => b !== null)
        .sort((a, b) => a.name.localeCompare(b.name));

      setBilled(billedList);
      setPayments((pays as PaymentRecord[]) ?? []);
      setLoadingMonth(false);
    })();
    return () => { cancelled = true; };
  }, [tenantId, supabase, monthStart, categoriesById]);

  // Set of "resident|category" keys that are already paid.
  const paidKeys = useMemo(() => {
    const s = new Set<string>();
    payments.forEach(p => s.add(`${p.resident_id}|${p.category_id}`));
    return s;
  }, [payments]);

  function isPaid(residentId: string, categoryId: string) {
    return paidKeys.has(`${residentId}|${categoryId}`);
  }

  function paidCountFor(categoryId: string) {
    return residents.reduce((n, r) => (isPaid(r.id, categoryId) ? n + 1 : n), 0);
  }

  function handleToggleCategory(categoryId: string) {
    if (openCategoryId === categoryId) {
      setOpenCategoryId(null);
    } else {
      setOpenCategoryId(categoryId);
    }
    setSelected(new Set());
    setSearch('');
  }

  function toggleResident(residentId: string) {
    setSelected(prev => {
      const next = new Set(prev);
      if (next.has(residentId)) next.delete(residentId);
      else next.add(residentId);
      return next;
    });
  }

  const openCategory = billed.find(b => b.categoryId === openCategoryId) ?? null;

  // Residents relevant to the open category, split & filtered by search.
  const { unpaidResidents, paidResidents } = useMemo(() => {
    const q = search.trim().toLowerCase();
    const match = (r: Resident) =>
      !q ||
      r.display_name.toLowerCase().includes(q) ||
      r.unit_label.toLowerCase().includes(q) ||
      r.phone.includes(q);

    const unpaid: Resident[] = [];
    const paid: Resident[] = [];
    if (openCategory) {
      residents.forEach(r => {
        if (!match(r)) return;
        if (isPaid(r.id, openCategory.categoryId)) paid.push(r);
        else unpaid.push(r);
      });
    }
    return { unpaidResidents: unpaid, paidResidents: paid };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [openCategory, residents, paidKeys, search]);

  function selectAllUnpaid() {
    if (selected.size === unpaidResidents.length) {
      setSelected(new Set());
    } else {
      setSelected(new Set(unpaidResidents.map(r => r.id)));
    }
  }

  async function handleRecord() {
    if (!tenantId || !openCategory || selected.size === 0) return;
    setSubmitting(true);

    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      setSubmitting(false);
      await swalError('Sesi tidak valid', 'Silakan login ulang.');
      return;
    }

    const paymentDate = new Date().toISOString().split('T')[0];
    const rows = Array.from(selected).map(residentId => ({
      tenant_id: tenantId,
      resident_id: residentId,
      category_id: openCategory.categoryId,
      amount: openCategory.amount,
      period_start: openCategory.periodStart,
      period_end: openCategory.periodEnd,
      payment_date: paymentDate,
      recorded_by: user.id,
    }));

    const { data, error } = await supabase.functions.invoke('record-iuran-payments', {
      body: { payments: rows },
    });

    const errMsg = (error?.message || data?.error || '').toString();
    if (errMsg) {
      if (errMsg.includes('duplicate') || errMsg.includes('unique')) {
        await swalError('Sebagian sudah tercatat', 'Beberapa warga sudah punya catatan pembayaran untuk iuran & bulan ini.');
      } else {
        await swalError('Gagal mencatat', errMsg || 'Terjadi kesalahan. Coba lagi.');
      }
      setSubmitting(false);
      return;
    }

    const count = rows.length;
    // Refresh payments for the month so badges & counts update.
    const { data: refreshed } = await supabase
      .from('iuran_payments')
      .select('resident_id, category_id')
      .eq('tenant_id', tenantId)
      .eq('period_start', monthStart);
    setPayments((refreshed as PaymentRecord[]) ?? []);
    setSelected(new Set());
    setSubmitting(false);

    await swalSuccess(
      `${count} pembayaran tercatat`,
      `${openCategory.name} — ${MONTHS[month - 1]} ${year}.`,
    );
  }

  if (!tenantId && !loadingMeta) {
    return <NoTenantSelected />;
  }

  const yearOptions = [today.getFullYear() - 1, today.getFullYear(), today.getFullYear() + 1];

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div className="flex items-center gap-2">
        <Link
          href="/iuran"
          className="inline-flex items-center justify-center w-9 h-9 rounded-xl bg-surface-sunken border border-border text-text-tertiary hover:text-text-primary hover:border-primary hover:shadow-sm transition-all"
          aria-label="Kembali"
        >
          <ArrowLeftIcon className="w-4 h-4" />
        </Link>
        <div>
          <p className="eyebrow">Iuran</p>
          <h1 className="text-2xl font-semibold text-text-primary tracking-tight mt-1">Catat Pembayaran</h1>
          <p className="text-sm text-text-secondary mt-0.5">
            Pilih bulan, lihat iuran yang ditagihkan, lalu catat warga yang membayar
          </p>
        </div>
      </div>

      {/* Step 1 — Pilih bulan */}
      <div className="card-surface p-5">
        <div className="flex items-center gap-2 mb-3">
          <span className="flex h-6 w-6 items-center justify-center rounded-full bg-primary text-white text-xs font-semibold">1</span>
          <h2 className="text-sm font-semibold text-text-primary">Pilih Bulan</h2>
        </div>
        <div className="grid grid-cols-2 gap-3 max-w-md">
          <div>
            <label className="block text-xs font-medium text-text-secondary mb-1">Bulan</label>
            <select
              value={month}
              onChange={e => setMonth(Number(e.target.value))}
              className="w-full px-3 py-2.5 border border-border rounded-btn text-sm text-text-primary bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary cursor-pointer"
            >
              {MONTHS.map((m, i) => <option key={m} value={i + 1}>{m}</option>)}
            </select>
          </div>
          <div>
            <label className="block text-xs font-medium text-text-secondary mb-1">Tahun</label>
            <select
              value={year}
              onChange={e => setYear(Number(e.target.value))}
              className="w-full px-3 py-2.5 border border-border rounded-btn text-sm text-text-primary bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary cursor-pointer"
            >
              {yearOptions.map(y => <option key={y} value={y}>{y}</option>)}
            </select>
          </div>
        </div>
      </div>

      {/* Step 2 — Iuran bulan itu */}
      <div className="card-surface p-5">
        <div className="flex items-center gap-2 mb-4">
          <span className="flex h-6 w-6 items-center justify-center rounded-full bg-primary text-white text-xs font-semibold">2</span>
          <h2 className="text-sm font-semibold text-text-primary">
            Iuran {MONTHS[month - 1]} {year}
          </h2>
        </div>

        {loadingMeta || loadingMonth ? (
          <div className="space-y-2">
            {[1, 2].map(i => (
              <div key={i} className="h-16 bg-surface-variant rounded-card animate-pulse-soft" />
            ))}
          </div>
        ) : billed.length === 0 ? (
          <div className="text-center py-10">
            <div className="mx-auto w-12 h-12 rounded-full bg-surface-variant flex items-center justify-center mb-3">
              <BanknotesIcon className="w-6 h-6 text-text-tertiary" />
            </div>
            <p className="text-sm text-text-secondary">Belum ada tagihan untuk {MONTHS[month - 1]} {year}</p>
            <p className="text-xs text-text-tertiary mt-1">Terbitkan tagihan dulu agar bisa mencatat pembayaran</p>
            <Link
              href="/iuran/publish"
              className="inline-flex items-center gap-1.5 mt-4 px-4 py-2 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark transition-colors cursor-pointer"
            >
              <ArrowTopRightOnSquareIcon className="w-4 h-4" />
              Terbitkan Tagihan
            </Link>
          </div>
        ) : (
          <div className="space-y-2">
            {billed.map(b => {
              const paid = paidCountFor(b.categoryId);
              const total = residents.length;
              const pct = total === 0 ? 0 : Math.round((paid / total) * 100);
              const isOpen = openCategoryId === b.categoryId;
              return (
                <div key={b.categoryId} className="border border-border rounded-card overflow-hidden">
                  {/* Category row */}
                  <button
                    onClick={() => handleToggleCategory(b.categoryId)}
                    className="w-full flex items-center gap-3 px-4 py-3 hover:bg-surface-sunken transition-colors cursor-pointer text-left"
                  >
                    <ChevronRightIcon className={`w-4 h-4 text-text-tertiary flex-shrink-0 transition-transform ${isOpen ? 'rotate-90' : ''}`} />
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-2">
                        <p className="text-sm font-semibold text-text-primary truncate">{b.name}</p>
                        <span className="text-xs text-text-tertiary">({b.frequency})</span>
                      </div>
                      <p className="text-xs text-text-tertiary mt-0.5 tabular-nums">Rp {b.amount.toLocaleString('id-ID')} / warga</p>
                    </div>
                    {/* Progress */}
                    <div className="flex items-center gap-3 flex-shrink-0">
                      <div className="hidden sm:block w-24 h-1.5 rounded-full bg-surface-variant overflow-hidden">
                        <div
                          className={`h-full rounded-full ${pct === 100 ? 'bg-success' : 'bg-primary'}`}
                          style={{ width: `${pct}%` }}
                        />
                      </div>
                      <span className="text-xs font-medium text-text-secondary tabular-nums w-16 text-right">
                        {paid}/{total} bayar
                      </span>
                    </div>
                  </button>

                  {/* Step 3 — Expanded resident list */}
                  {isOpen && (
                    <div className="border-t border-border bg-surface-sunken/40">
                      <div className="flex items-center gap-2 px-4 pt-3">
                        <span className="flex h-5 w-5 items-center justify-center rounded-full bg-primary text-white text-[10px] font-semibold">3</span>
                        <p className="text-xs font-medium text-text-secondary">Pilih warga yang membayar</p>
                      </div>

                      {/* Search */}
                      <div className="px-4 pt-3">
                        <div className="relative max-w-xs">
                          <MagnifyingGlassIcon className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-text-tertiary" />
                          <input
                            type="text"
                            placeholder="Cari nama / unit..."
                            value={search}
                            onChange={e => setSearch(e.target.value)}
                            className="w-full pl-9 pr-3 py-2 border border-border rounded-btn text-sm bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary placeholder:text-text-tertiary"
                          />
                        </div>
                      </div>

                      {/* Unpaid section */}
                      <div className="px-4 pt-3">
                        <div className="flex items-center justify-between mb-1.5">
                          <p className="text-[11px] font-semibold uppercase tracking-wider text-amber-700">
                            Belum Bayar ({unpaidResidents.length})
                          </p>
                          {unpaidResidents.length > 0 && (
                            <button
                              onClick={selectAllUnpaid}
                              className="text-xs font-medium text-primary hover:text-primary-dark cursor-pointer"
                            >
                              {selected.size === unpaidResidents.length ? 'Batal semua' : 'Pilih semua'}
                            </button>
                          )}
                        </div>
                        {unpaidResidents.length === 0 ? (
                          <p className="text-xs text-text-tertiary py-3 text-center">
                            Semua warga sudah bayar untuk iuran ini 🎉
                          </p>
                        ) : (
                          <div className="max-h-64 overflow-y-auto rounded-btn border border-border bg-white divide-y divide-divider">
                            {unpaidResidents.map(r => {
                              const checked = selected.has(r.id);
                              return (
                                <label
                                  key={r.id}
                                  className={`flex items-center gap-3 px-3 py-2.5 cursor-pointer transition-colors ${checked ? 'bg-primary-50' : 'hover:bg-surface-sunken'}`}
                                >
                                  <input
                                    type="checkbox"
                                    checked={checked}
                                    onChange={() => toggleResident(r.id)}
                                    className="w-4 h-4 text-primary rounded border-border focus:ring-primary/40 cursor-pointer"
                                  />
                                  <ExclamationCircleIcon className="w-4 h-4 text-amber-500 flex-shrink-0" />
                                  <div className="min-w-0 flex-1">
                                    <span className="text-sm text-text-primary">{r.display_name}</span>
                                    <span className="text-xs text-text-tertiary ml-2">{r.unit_label}</span>
                                  </div>
                                </label>
                              );
                            })}
                          </div>
                        )}
                      </div>

                      {/* Paid section (read-only) */}
                      {paidResidents.length > 0 && (
                        <div className="px-4 pt-3">
                          <p className="text-[11px] font-semibold uppercase tracking-wider text-emerald-700 mb-1.5">
                            Sudah Bayar ({paidResidents.length})
                          </p>
                          <div className="max-h-40 overflow-y-auto rounded-btn border border-border bg-white divide-y divide-divider">
                            {paidResidents.map(r => (
                              <div key={r.id} className="flex items-center gap-3 px-3 py-2.5">
                                <CheckCircleIcon className="w-4 h-4 text-emerald-500 flex-shrink-0" />
                                <div className="min-w-0 flex-1">
                                  <span className="text-sm text-text-secondary">{r.display_name}</span>
                                  <span className="text-xs text-text-tertiary ml-2">{r.unit_label}</span>
                                </div>
                                <span className="text-xs font-medium text-emerald-700">Lunas</span>
                              </div>
                            ))}
                          </div>
                        </div>
                      )}

                      {/* Record action */}
                      <div className="px-4 py-4 flex items-center gap-3">
                        <button
                          onClick={handleRecord}
                          disabled={submitting || selected.size === 0}
                          className="inline-flex items-center gap-2 px-5 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark active:scale-[0.98] disabled:opacity-40 disabled:cursor-not-allowed transition-all duration-150 cursor-pointer"
                        >
                          {submitting ? (
                            <>
                              <svg className="w-4 h-4 animate-spin" fill="none" viewBox="0 0 24 24">
                                <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" />
                                <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z" />
                              </svg>
                              Menyimpan...
                            </>
                          ) : (
                            <>
                              <BanknotesIcon className="w-4 h-4" />
                              Catat Pembayaran ({selected.size})
                            </>
                          )}
                        </button>
                        {selected.size > 0 && (
                          <p className="text-xs text-text-tertiary tabular-nums">
                            Total: Rp {(selected.size * openCategory!.amount).toLocaleString('id-ID')}
                          </p>
                        )}
                      </div>
                    </div>
                  )}
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Helper link to tracker */}
      {billed.length > 0 && (
        <p className="text-xs text-text-tertiary">
          Butuh lihat riwayat lengkap atau batalkan pembayaran?{' '}
          <Link href="/iuran/tracker" className="text-primary hover:text-primary-dark font-medium">
            Buka Tracker Pembayaran
          </Link>
        </p>
      )}
    </div>
  );
}
