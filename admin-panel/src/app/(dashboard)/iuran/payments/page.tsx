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
  PhotoIcon,
  XMarkIcon,
  ArrowUpTrayIcon,
  EyeIcon,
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
  id: string;
  resident_id: string;
  category_id: string;
  proof_image_url: string | null;
  payment_method?: 'manual' | 'midtrans';
  recorded_by: string | null;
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

  // Image preview modal
  const [imagePreview, setImagePreview] = useState<{ open: boolean; url: string }>({ open: false, url: '' });

  // Proof images for paid residents only
  const [uploadingProof, setUploadingProof] = useState(false);
  const [editingProofResidentId, setEditingProofResidentId] = useState<string | null>(null);

  // Locally tracked payments explicitly reviewed by admin ( visual-only, not persisted )
  const [reviewedIds, setReviewedIds] = useState<Set<string>>(new Set());
  const toggleReviewed = (id: string) => {
    setReviewedIds(prev => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  };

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
          .select('id, resident_id, category_id, proof_image_url, payment_method, recorded_by')
          .eq('tenant_id', tenantId)
          .eq('period_start', monthStart),
      ]);
      if (cancelled) return;

      const billedList: BilledCategory[] = (periods ?? [])
        .map((p: { category_id: string; period_start: string; period_end: string }) => {
          const cat = categoriesById.get(p.category_id);
          if (!cat) return null;
          return {
            categoryId: cat.id,
            name: cat.name,
            amount: cat.amount,
            frequency: cat.frequency,
            periodStart: p.period_start,
            periodEnd: p.period_end,
          };
        })
        .filter((b: BilledCategory | null): b is BilledCategory => b !== null)
        .sort((a: BilledCategory, b: BilledCategory) => a.name.localeCompare(b.name));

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

  async function handleUpdateProof(residentId: string, file: File) {
    if (!tenantId || !openCategory || !residentId) return;
    setUploadingProof(true);
    setEditingProofResidentId(residentId);

    const ext = file.name.split('.').pop() || 'jpg';
    const path = `iuran-payment-proofs/${residentId}_${Date.now()}.${ext}`;
    const { error: uploadErr } = await supabase.storage
      .from('post-images')
      .upload(path, file, { contentType: file.type });
    if (uploadErr) {
      setUploadingProof(false);
      setEditingProofResidentId(null);
      await swalError('Gagal mengunggah', uploadErr.message);
      return;
    }
    const { data: urlData } = supabase.storage.from('post-images').getPublicUrl(path);
    const proofUrl = urlData.publicUrl;

    const payment = payments.find(
      p => p.resident_id === residentId && p.category_id === openCategory.categoryId,
    );
    if (!payment) {
      setUploadingProof(false);
      setEditingProofResidentId(null);
      await swalError('Data tidak ditemukan', 'Pencatatan tidak ditemukan untuk warga ini.');
      return;
    }

    // Use edge function to bypass RLS for update
    const { data: updateData, error: updateErr } = await supabase.functions.invoke('update-payment-proof', {
      body: { payment_id: payment.id, proof_image_url: proofUrl },
    });

    setUploadingProof(false);
    setEditingProofResidentId(null);

    if (updateErr || updateData?.error) {
      await swalError('Gagal menyimpan', (updateErr?.message || updateData?.error) || 'Terjadi kesalahan.');
      return;
    }

    // Refresh payments state locally
    setPayments(prev =>
      prev.map(p =>
        p.id === payment.id ? { ...p, proof_image_url: proofUrl } : p,
      ),
    );
    await swalSuccess('Bukti tersimpan', 'Bukti pembayaran berhasil diperbarui.');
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
      proof_image_url: null,
      payment_method: 'manual',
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
      .select('id, resident_id, category_id, proof_image_url, payment_method, recorded_by')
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

                      {/* Paid section (can add/edit proof) */}
                      {paidResidents.length > 0 && (
                        <div className="px-4 pt-3">
                          {/* Summary chips */}
                          {(() => {
                            const verified = paidResidents.filter(r => {
                              const p = payments.find(pay => pay.resident_id === r.id && pay.category_id === openCategory?.categoryId);
                              return !!(p?.proof_image_url || p?.payment_method === 'midtrans');
                            }).length;
                            const pending = paidResidents.length - verified;
                            return (
                              <div className="flex items-center gap-2 mb-2">
                                <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-emerald-50 text-emerald-700 text-[11px] font-medium border border-emerald-100">
                                  <CheckCircleIcon className="w-3 h-3" />
                                  Lengkap {verified}/{paidResidents.length}
                                </span>
                                {pending > 0 && (
                                  <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-amber-50 text-amber-700 text-[11px] font-medium border border-amber-100">
                                    <ExclamationCircleIcon className="w-3 h-3" />
                                    Menunggu verifikasi {pending}/{paidResidents.length}
                                  </span>
                                )}
                              </div>
                            );
                          })()}
                          <p className="text-[11px] font-semibold uppercase tracking-wider text-emerald-700 mb-1.5">
                            Sudah Bayar ({paidResidents.length})
                          </p>
                          <div className="max-h-40 overflow-y-auto rounded-btn border border-border bg-white divide-y divide-divider">
                            {paidResidents.map(r => {
                              const payment = payments.find(p => p.resident_id === r.id && p.category_id === openCategory?.categoryId);
                              const proofUrl = payment?.proof_image_url;
                              const isEditing = editingProofResidentId === r.id;
                              return (
                                <div key={r.id} className="flex items-center gap-3 px-3 py-2.5">
                                  <CheckCircleIcon className="w-4 h-4 text-emerald-500 flex-shrink-0" />
                                  <div className="min-w-0 flex-1">
                                    <span className="text-sm text-text-secondary">{r.display_name}</span>
                                    <span className="text-xs text-text-tertiary ml-2">{r.unit_label}</span>
                                    {payment?.proof_image_url || payment?.payment_method === 'midtrans' ? (
                                      <span className="ml-1.5 inline-flex items-center gap-0.5 px-1.5 py-0 rounded-full bg-emerald-50 text-emerald-700 text-[10px] font-medium border border-emerald-100">
                                        <CheckCircleIcon className="w-2.5 h-2.5" />
                                        Terverifikasi
                                      </span>
                                    ) : (
                                      <span className="ml-1.5 inline-flex items-center gap-0.5 px-1.5 py-0 rounded-full bg-amber-50 text-amber-700 text-[10px] font-medium border border-amber-100">
                                        <ExclamationCircleIcon className="w-2.5 h-2.5" />
                                        Menunggu Verifikasi
                                      </span>
                                    )}
                                    {payment?.payment_method === 'midtrans' ? (
                                      <span className="ml-1.5 inline-flex items-center gap-0.5 px-1.5 py-0 rounded-full bg-sky-50 text-sky-700 text-[10px] font-medium border border-sky-100">
                                        <svg className="w-2.5 h-2.5" viewBox="0 0 24 24" fill="currentColor"><path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm-1 17.93c-3.95-.49-7-3.85-7-7.93 0-.62.08-1.21.21-1.79L9 15v1c0 1.1.9 2 2 2v1.93zm6.9-2.54c-.26-.81-1-1.39-1.9-1.39h-1v-3c0-.55-.45-1-1-1H8v-2h2c.55 0 1-.45 1-1V7h2c1.1 0 2-.9 2-2v-.41c2.93 1.19 5 4.06 5 7.41 0 2.08-.8 3.97-2.1 5.39z"/></svg>
                                        Payment Gateway
                                      </span>
                                    ) : (
                                      <span className="ml-1.5 inline-flex items-center gap-0.5 px-1.5 py-0 rounded-full bg-slate-100 text-slate-600 text-[10px] font-medium border border-slate-200">
                                        <svg className="w-2.5 h-2.5" viewBox="0 0 24 24" fill="currentColor"><path d="M11.8 10.9c-2.27-.59-3-1.2-3-2.15 0-1.09 1.01-1.85 2.7-1.85 1.78 0 2.44.85 2.5 2.1h2.21c-.07-1.72-1.12-3.3-3.21-3.81V3h-3v2.16c-1.94.42-3.5 1.68-3.5 3.61 0 2.31 1.91 3.46 4.7 4.13 2.5.6 3 1.48 3 2.41 0 .69-.49 1.79-2.7 1.79-2.06 0-2.87-.92-2.98-2.1h-2.2c.12 2.19 1.76 3.42 3.68 3.83V21h3v-2.15c1.95-.37 3.5-1.5 3.5-3.55 0-2.84-2.43-3.81-4.7-4.4z"/></svg>
                                        Manual
                                      </span>
                                    )}
                                    {payment?.recorded_by && (
                                      <span className="block text-[10px] text-text-tertiary mt-0.5">
                                        Oleh: {residents.find(re => re.id === payment?.recorded_by)?.display_name || 'Admin'}
                                      </span>
                                    )}
                                  </div>
                                  {payment?.payment_method !== 'midtrans' && (
                                    proofUrl ? (
                                      <div className="flex items-center gap-1.5">
                                        <img
                                          src={proofUrl}
                                          alt="Bukti"
                                          className="w-6 h-6 rounded object-cover border border-slate-200 cursor-pointer"
                                          onClick={() => setImagePreview({ open: true, url: proofUrl })}
                                        />
                                        <span className="text-[11px] text-text-tertiary cursor-default">Lihat</span>
                                        <label className="text-[11px] font-medium text-primary hover:text-primary-dark cursor-pointer ml-0.5">
                                          Ubah
                                          <input
                                            type="file"
                                            accept="image/jpeg,image/png,image/webp"
                                            className="hidden"
                                            onChange={e => {
                                              const f = e.target.files?.[0];
                                              if (f) handleUpdateProof(r.id, f);
                                            }}
                                          />
                                        </label>
                                        <button
                                          type="button"
                                          className={`ml-1 transition-colors ${payment && payment.id && reviewedIds.has(payment.id) ? 'text-sky-600' : 'text-slate-400 hover:text-slate-600'}`}
                                          title={payment && payment.id && reviewedIds.has(payment.id) ? 'Sudah dicek' : 'Tandai sudah dicek'}
                                          onClick={() => {
                                            if (payment?.id) toggleReviewed(payment.id);
                                          }}
                                        >
                                          <EyeIcon className="w-4 h-4" />
                                        </button>
                                      </div>
                                    ) : (
                                      <div className="flex items-center gap-1.5">
                                        <label className="inline-flex items-center gap-1 text-[11px] font-medium text-primary hover:text-primary-dark cursor-pointer">
                                          {isEditing ? (
                                            <svg className="w-3.5 h-3.5 animate-spin" fill="none" viewBox="0 0 24 24">
                                              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" />
                                              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z" />
                                            </svg>
                                          ) : (
                                            <ArrowUpTrayIcon className="w-3.5 h-3.5" />
                                          )}
                                          Unggah bukti
                                          <input
                                            type="file"
                                            accept="image/jpeg,image/png,image/webp"
                                            className="hidden"
                                            onChange={e => {
                                              const f = e.target.files?.[0];
                                              if (f) handleUpdateProof(r.id, f);
                                            }}
                                          />
                                        </label>
                                      </div>
                                    )
                                  )}
                                </div>
                              );
                            })}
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
                          {submitting || uploadingProof ? (
                            <>
                              <svg className="w-4 h-4 animate-spin" fill="none" viewBox="0 0 24 24">
                                <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" />
                                <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z" />
                              </svg>
                              {uploadingProof ? 'Mengunggah bukti...' : 'Menyimpan...'}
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

      {/* Image Preview Modal */}
      {imagePreview.open && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setImagePreview({ open: false, url: '' })}>
          <div className="absolute inset-0 bg-black/50 backdrop-blur-sm" />
          <div className="relative max-w-3xl w-full" onClick={e => e.stopPropagation()}>
            <button
              onClick={() => setImagePreview({ open: false, url: '' })}
              className="absolute -top-10 right-0 p-2 rounded-full bg-white/10 text-white hover:bg-white/20 transition-colors"
            >
              <XMarkIcon className="w-5 h-5" />
            </button>
            <img
              src={imagePreview.url}
              alt="Bukti pembayaran"
              className="w-full max-h-[80vh] object-contain rounded-2xl shadow-2xl border border-white/10"
            />
          </div>
        </div>
      )}
    </div>
  );
}
