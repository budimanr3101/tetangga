'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';
import {
  PlusIcon,
  TrashIcon,
  PencilIcon,
  ArrowTrendingUpIcon,
  WalletIcon,
  BanknotesIcon,
  ReceiptRefundIcon,
  HomeIcon,
  WrenchIcon,
  ShieldCheckIcon,
  XMarkIcon,
  CheckIcon,
  TagIcon,
  ExclamationTriangleIcon,
  ArrowLeftIcon,
} from '@heroicons/react/24/outline';

interface ExpCategory {
  id: string;
  name: string;
  description: string | null;
  is_active: boolean;
  created_at?: string;
}

interface Expenditure {
  id: string;
  description: string;
  amount: number;
  expenditure_date: string;
  category_id: string;
  proof_image_url: string | null;
  created_at: string;
  iuran_expenditure_categories: { name: string } | null;
}

const categoryIcon = (name?: string) => {
  const n = name?.toLowerCase() ?? '';
  if (n.includes('keamanan')) return ShieldCheckIcon;
  if (n.includes('kebersihan')) return HomeIcon;
  if (n.includes('perbaikan')) return WrenchIcon;
  return ReceiptRefundIcon;
};

const categoryColor = (name?: string) => {
  const n = name?.toLowerCase() ?? '';
  if (n.includes('keamanan')) return 'bg-amber-50 text-amber-600 border-amber-200';
  if (n.includes('kebersihan')) return 'bg-sky-50 text-sky-600 border-sky-200';
  if (n.includes('perbaikan')) return 'bg-purple-50 text-purple-600 border-purple-200';
  return 'bg-slate-50 text-slate-600 border-slate-200';
};

export default function ExpendituresPage() {
  const [expenditures, setExpenditures] = useState<Expenditure[]>([]);
  const [categories, setCategories] = useState<ExpCategory[]>([]);
  const [loading, setLoading] = useState(true);
  const [showForm, setShowForm] = useState(false);
  const [form, setForm] = useState({ description: '', amount: '', category_id: '', date: '' });
  const [submitting, setSubmitting] = useState(false);
  const [balance, setBalance] = useState({ collected: 0, spent: 0, remaining: 0 });
  const [tenantId, setTenantId] = useState<string | null>(null);

  // Category CRUD state
  const [showCategoryModal, setShowCategoryModal] = useState(false);
  const [categoryForm, setCategoryForm] = useState<{ id: string | null; name: string; description: string; is_active: boolean }>({
    id: null, name: '', description: '', is_active: true,
  });
  const [savingCategory, setSavingCategory] = useState(false);

  useEffect(() => { load(); }, []);

  async function load() {
    setLoading(true);
    const supabase = createClient();

    const { data: { user } } = await supabase.auth.getUser();
    let tId: string | null = null;
    if (user) {
      const { data: profile } = await supabase.from('profiles').select('tenant_id').eq('id', user.id).single();
      tId = profile?.tenant_id as string | null;
      setTenantId(tId);
    }

    // Fetch expenditures
    const { data: exps } = await supabase
      .from('iuran_expenditures')
      .select('*, iuran_expenditure_categories(name)')
      .order('expenditure_date', { ascending: false });

    // Fetch categories with tenant filter
    let cats: ExpCategory[] = [];
    if (tId) {
      const { data: allCats } = await supabase
        .from('iuran_expenditure_categories')
        .select('id, name, description, is_active, created_at')
        .eq('tenant_id', tId)
        .order('name', { ascending: true });
      cats = (allCats ?? []) as ExpCategory[];
    }

    // Calculate balance
    const { data: payments } = await supabase.from('iuran_payments').select('amount');
    const totalCollected = (payments ?? []).reduce((sum, p) => sum + (Number(p.amount) ?? 0), 0);
    const totalSpent = (exps ?? []).reduce((sum, e) => sum + (Number(e.amount) ?? 0), 0);

    setExpenditures((exps as unknown as Expenditure[]) ?? []);
    setCategories(cats);
    setBalance({ collected: totalCollected, spent: totalSpent, remaining: totalCollected - totalSpent });
    setLoading(false);
  }

  // --- CATEGORY CRUD ---
  function openAddCategory() {
    setCategoryForm({ id: null, name: '', description: '', is_active: true });
    setShowCategoryModal(true);
  }

  function openEditCategory(cat: ExpCategory) {
    setCategoryForm({
      id: cat.id,
      name: cat.name,
      description: cat.description ?? '',
      is_active: cat.is_active,
    });
    setShowCategoryModal(true);
  }

  async function saveCategory() {
    if (!categoryForm.name.trim() || !tenantId) return;
    setSavingCategory(true);

    const supabase = createClient();
    try {
      const payload = {
        tenant_id: tenantId,
        name: categoryForm.name.trim(),
        description: categoryForm.description.trim() || null,
        is_active: categoryForm.is_active,
      };

      if (categoryForm.id) {
        await supabase.from('iuran_expenditure_categories').update(payload).eq('id', categoryForm.id);
      } else {
        await supabase.from('iuran_expenditure_categories').insert(payload);
      }

      setShowCategoryModal(false);
      load();
    } catch (e) {
      alert(`Gagal: ${e}`);
    } finally {
      setSavingCategory(false);
    }
  }

  async function deleteCategory(id: string) {
    if (!confirm('Yakin ingin menghapus kategori ini? Semua pengeluaran dengan kategori ini tidak akan terpengaruh.')) return;
    const supabase = createClient();
    await supabase.from('iuran_expenditure_categories').delete().eq('id', id);
    load();
  }

  async function toggleCategoryActive(cat: ExpCategory) {
    const supabase = createClient();
    await supabase
      .from('iuran_expenditure_categories')
      .update({ is_active: !cat.is_active })
      .eq('id', cat.id);
    load();
  }

  // --- EXPENDITURE CRUD ---
  async function handleDelete(id: string) {
    if (!confirm('Yakin ingin menghapus pengeluaran ini?')) return;
    const supabase = createClient();
    await supabase.from('iuran_expenditures').delete().eq('id', id);
    load();
  }

  async function handleSave() {
    if (!form.description.trim() || !form.amount || !form.category_id || !form.date || !tenantId) return;
    setSubmitting(true);

    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) { setSubmitting(false); return; }

    await supabase.from('iuran_expenditures').insert({
      tenant_id: tenantId,
      category_id: form.category_id,
      description: form.description.trim(),
      amount: parseInt(form.amount),
      expenditure_date: form.date,
      recorded_by: user.id,
    });

    setForm({ description: '', amount: '', category_id: '', date: '' });
    setShowForm(false);
    setSubmitting(false);
    load();
  }

  function formatRupiah(amount: number) {
    return `Rp ${amount.toLocaleString('id-ID')}`;
  }

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <div className="w-8 h-8 border-2 border-primary border-t-transparent rounded-full animate-spin" />
      </div>
    );
  }

  return (
    <div className="max-w-6xl mx-auto space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-2">
          <Link
            href="/iuran"
            className="inline-flex items-center justify-center w-9 h-9 rounded-xl bg-[#F9FAFB] border border-[#E5E7EB] text-[#6B7280] hover:text-[#111827] hover:border-primary hover:shadow-sm transition-all"
            aria-label="Kembali"
          >
            <ArrowLeftIcon className="w-4 h-4" />
          </Link>
          <div>
            <h1 className="text-xl font-bold text-[#111827] tracking-tight">Pengeluaran</h1>
            <p className="text-sm text-[#6B7280] mt-0.5">Catat, kelola kategori, dan pantau pengeluaran kas</p>
          </div>
        </div>
        <button
          onClick={() => setShowForm(!showForm)}
          className="inline-flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl hover:bg-primary-dark shadow-sm transition-colors"
        >
          <PlusIcon className="w-4 h-4" />
          {showForm ? 'Tutup Form' : 'Catat Pengeluaran'}
        </button>
      </div>
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
        <div className="bg-white rounded-2xl border border-[#E5E7EB] shadow-sm p-5 flex items-center gap-4">
          <div className="w-11 h-11 rounded-xl bg-emerald-50 flex items-center justify-center shrink-0">
            <BanknotesIcon className="w-5 h-5 text-emerald-600" />
          </div>
          <div>
            <p className="text-xs text-[#6B7280] font-medium">Total Terkumpul</p>
            <p className="text-lg font-bold text-emerald-600">{formatRupiah(balance.collected)}</p>
          </div>
        </div>
        <div className="bg-white rounded-2xl border border-[#E5E7EB] shadow-sm p-5 flex items-center gap-4">
          <div className="w-11 h-11 rounded-xl bg-red-50 flex items-center justify-center shrink-0">
            <ArrowTrendingUpIcon className="w-5 h-5 text-red-600" />
          </div>
          <div>
            <p className="text-xs text-[#6B7280] font-medium">Total Pengeluaran</p>
            <p className="text-lg font-bold text-red-600">{formatRupiah(balance.spent)}</p>
          </div>
        </div>
        <div className="bg-white rounded-2xl border border-[#E5E7EB] shadow-sm p-5 flex items-center gap-4">
          <div className="w-11 h-11 rounded-xl bg-primary-50 flex items-center justify-center shrink-0">
            <WalletIcon className="w-5 h-5 text-primary" />
          </div>
          <div>
            <p className="text-xs text-[#6B7280] font-medium">Sisa Kas</p>
            <p className={`text-lg font-bold ${balance.remaining >= 0 ? 'text-primary' : 'text-red-600'}`}>
              {formatRupiah(balance.remaining)}
            </p>
          </div>
        </div>
      </div>

      {/* Add expenditure form */}
      {showForm && (
        <div className="bg-white rounded-2xl border border-[#E5E7EB] shadow-sm p-5 space-y-4">
          <div className="flex items-center gap-2 mb-1">
            <div className="h-3.5 w-0.5 rounded-full bg-primary" />
            <h2 className="text-sm font-bold text-[#6B7280] tracking-wide">Catat Pengeluaran</h2>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-semibold text-[#374151] mb-1.5">Deskripsi</label>
              <input
                type="text"
                value={form.description}
                onChange={e => setForm({ ...form, description: e.target.value })}
                placeholder="Bayar listrik taman"
                className="w-full px-3.5 py-2.5 bg-[#F9FAFB] border border-[#E5E7EB] rounded-xl text-sm focus:outline-none focus:ring-2 focus:ring-primary focus:border-transparent placeholder:text-[#9CA3AF] transition-all"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-[#374151] mb-1.5">Jumlah (Rp)</label>
              <input
                type="number"
                value={form.amount}
                onChange={e => setForm({ ...form, amount: e.target.value })}
                placeholder="500000"
                className="w-full px-3.5 py-2.5 bg-[#F9FAFB] border border-[#E5E7EB] rounded-xl text-sm focus:outline-none focus:ring-2 focus:ring-primary focus:border-transparent placeholder:text-[#9CA3AF] transition-all"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-[#374151] mb-1.5">Kategori</label>
              <select
                value={form.category_id}
                onChange={e => setForm({ ...form, category_id: e.target.value })}
                className="w-full px-3.5 py-2.5 bg-[#F9FAFB] border border-[#E5E7EB] rounded-xl text-sm focus:outline-none focus:ring-2 focus:ring-primary focus:border-transparent transition-all appearance-none cursor-pointer"
                style={{ backgroundImage: `url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' fill='none' viewBox='0 0 20 20'%3E%3Cpath stroke='%236B7280' stroke-linecap='round' stroke-linejoin='round' stroke-width='1.5' d='M6 8l4 4 4-4'/%3E%3C/svg%3E")`, backgroundRepeat: 'no-repeat', backgroundPosition: 'right 0.75rem center', backgroundSize: '1.25rem' }}
              >
                <option value="">Pilih kategori</option>
                {categories
                  .filter(c => c.is_active)
                  .map(c => (
                    <option key={c.id} value={c.id}>{c.name}</option>
                  ))}
              </select>
              {categories.filter(c => c.is_active).length === 0 && (
                <div className="flex items-center gap-1.5 mt-1.5 text-[11px] text-red-500 font-medium">
                  <ExclamationTriangleIcon className="w-3.5 h-3.5" />
                  Belum ada kategori aktif. Tambahkan kategori di bawah.
                </div>
              )}
            </div>
            <div>
              <label className="block text-xs font-semibold text-[#374151] mb-1.5">Tanggal</label>
              <input
                type="date"
                value={form.date}
                onChange={e => setForm({ ...form, date: e.target.value })}
                className="w-full px-3.5 py-2.5 bg-[#F9FAFB] border border-[#E5E7EB] rounded-xl text-sm focus:outline-none focus:ring-2 focus:ring-primary focus:border-transparent transition-all"
              />
            </div>
          </div>
          <div className="flex gap-2">
            <button
              onClick={handleSave}
              disabled={submitting || categories.filter(c => c.is_active).length === 0}
              className="px-5 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl hover:bg-primary-dark disabled:opacity-40 transition-colors shadow-sm"
            >
              {submitting ? 'Menyimpan...' : 'Simpan'}
            </button>
            <button
              onClick={() => setShowForm(false)}
              className="px-5 py-2.5 border border-[#E5E7EB] text-sm font-medium text-[#374151] rounded-xl hover:bg-[#F3F4F6] transition-colors"
            >
              Batal
            </button>
          </div>
        </div>
      )}

      {/* Categories CRUD Section */}
      <div className="space-y-3">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <div className="h-3.5 w-0.5 rounded-full bg-primary" />
            <h2 className="text-xs font-bold text-[#6B7280] tracking-wide uppercase">Kelola Kategori</h2>
          </div>
          <button
            onClick={openAddCategory}
            className="inline-flex items-center gap-1.5 px-3 py-1.5 bg-white border border-[#E5E7EB] text-xs font-semibold text-[#374151] rounded-lg hover:bg-[#F9FAFB] hover:border-primary hover:text-primary transition-all shadow-sm"
          >
            <TagIcon className="w-3.5 h-3.5" />
            Tambah Kategori
          </button>
        </div>

        {categories.length === 0 ? (
          <div className="bg-white rounded-2xl border border-[#E5E7EB] shadow-sm p-8 text-center">
            <div className="w-14 h-14 rounded-2xl bg-[#F3F4F6] mx-auto mb-4 flex items-center justify-center">
              <TagIcon className="w-7 h-7 text-[#9CA3AF]" />
            </div>
            <p className="text-sm font-semibold text-[#374151]">Belum ada kategori pengeluaran</p>
            <p className="text-xs text-[#9CA3AF] mt-0.5 mb-4">Tambahkan kategori untuk mulai mencatat pengeluaran</p>
            <button
              onClick={openAddCategory}
              className="inline-flex items-center gap-2 px-4 py-2 bg-primary text-white text-sm font-medium rounded-xl hover:bg-primary-dark transition-colors shadow-sm"
            >
              <PlusIcon className="w-4 h-4" />
              Tambah Kategori Pertama
            </button>
          </div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
            {categories.map(cat => {
              const Icon = categoryIcon(cat.name);
              return (
                <div
                  key={cat.id}
                  className={`relative bg-white rounded-2xl border p-4 flex items-start gap-3 transition-all ${
                    cat.is_active ? 'border-[#E5E7EB] shadow-sm' : 'border-dashed border-[#E5E7EB] opacity-60'
                  }`}
                >
                  {/* Left accent */}
                  <div className={`absolute left-0 top-4 bottom-4 w-1 rounded-full ${cat.is_active ? 'bg-primary' : 'bg-slate-200'}`} />

                  <div className={`w-10 h-10 rounded-xl flex items-center justify-center shrink-0 border ${categoryColor(cat.name)}`}>
                    <Icon className="w-5 h-5" />
                  </div>

                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2 flex-wrap">
                      <h3 className={`text-sm font-bold truncate ${cat.is_active ? 'text-[#111827]' : 'text-[#9CA3AF]'}`}>
                        {cat.name}
                      </h3>
                      {cat.is_active ? (
                        <span className="inline-flex items-center gap-1 text-[10px] font-bold px-2 py-0.5 rounded-md bg-emerald-50 text-emerald-600 border border-emerald-200">
                          <CheckIcon className="w-2.5 h-2.5" /> Aktif
                        </span>
                      ) : (
                        <span className="inline-flex items-center gap-1 text-[10px] font-bold px-2 py-0.5 rounded-md bg-slate-50 text-slate-400 border border-slate-200">
                          Nonaktif
                        </span>
                      )}
                    </div>
                    {cat.description && (
                      <p className="text-xs text-[#6B7280] mt-0.5 leading-relaxed">{cat.description}</p>
                    )}
                  </div>

                  {/* Actions */}
                  <div className="flex items-center gap-1 shrink-0">
                    <button
                      onClick={() => toggleCategoryActive(cat)}
                      className="p-1.5 rounded-lg hover:bg-[#F3F4F6] transition-colors"
                      title={cat.is_active ? 'Nonaktifkan' : 'Aktifkan'}
                    >
                      <div className={`w-9 h-5 rounded-full border transition-colors flex items-center ${
                        cat.is_active
                          ? 'bg-primary border-primary shadow-[0_0_6px_rgba(13,148,136,0.3)]'
                          : 'bg-slate-200 border-slate-300'
                      }`}>
                        <div className={`w-4 h-4 rounded-full bg-white shadow-sm transition-transform ${
                          cat.is_active ? 'translate-x-[18px]' : 'translate-x-[1px]'
                        }`} />
                      </div>
                    </button>
                    <button
                      onClick={() => openEditCategory(cat)}
                      className="p-1.5 rounded-lg hover:bg-[#F3F4F6] text-[#6B7280] hover:text-primary transition-colors"
                      title="Edit"
                    >
                      <PencilIcon className="w-3.5 h-3.5" />
                    </button>
                    <button
                      onClick={() => deleteCategory(cat.id)}
                      className="p-1.5 rounded-lg hover:bg-red-50 text-[#6B7280] hover:text-red-500 transition-colors"
                      title="Hapus"
                    >
                      <TrashIcon className="w-3.5 h-3.5" />
                    </button>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Expenditure list */}
      <div className="space-y-2">
        <div className="flex items-center gap-2">
          <div className="h-3.5 w-0.5 rounded-full bg-primary" />
          <h2 className="text-xs font-bold text-[#6B7280] tracking-wide uppercase">Riwayat Pengeluaran</h2>
        </div>

        <div className="bg-white rounded-2xl border border-[#E5E7EB] shadow-sm overflow-hidden">
          {expenditures.length === 0 ? (
            <div className="p-10 text-center">
              <div className="w-14 h-14 rounded-2xl bg-[#F3F4F6] mx-auto mb-4 flex items-center justify-center">
                <ReceiptRefundIcon className="w-7 h-7 text-[#9CA3AF]" />
              </div>
              <p className="text-sm font-semibold text-[#374151]">Belum ada pengeluaran</p>
              <p className="text-xs text-[#9CA3AF] mt-0.5">Catat pengeluaran pertama Anda</p>
            </div>
          ) : (
            <div className="divide-y divide-[#F3F4F6]">
              {expenditures.map(exp => {
                const catName = exp.iuran_expenditure_categories?.name ?? '-';
                const Icon = categoryIcon(catName);
                return (
                  <div key={exp.id} className="px-5 py-4 flex items-center gap-4 hover:bg-[#FAFAFA] transition-colors">
                    <div className={`w-10 h-10 rounded-xl flex items-center justify-center shrink-0 border ${categoryColor(catName)}`}>
                      <Icon className="w-5 h-5" />
                    </div>
                    <div className="flex-1 min-w-0">
                      <p className="text-sm font-bold text-[#111827] truncate">{exp.description}</p>
                      <div className="flex items-center gap-2 mt-1 flex-wrap">
                        <span className={`inline-flex items-center gap-1 text-[11px] font-semibold px-2 py-0.5 rounded-lg border ${categoryColor(catName)}`}>
                          {catName}
                        </span>
                        <span className="text-[11px] text-[#9CA3AF]">
                          {new Date(exp.expenditure_date).toLocaleDateString('id-ID', {
                            day: 'numeric', month: 'short', year: 'numeric',
                          })}
                        </span>
                      </div>
                    </div>
                    <div className="text-right shrink-0">
                      <p className="text-sm font-bold text-red-600">{formatRupiah(exp.amount)}</p>
                      <button
                        onClick={() => handleDelete(exp.id)}
                        className="text-[11px] text-red-400 hover:text-red-600 mt-0.5 font-medium"
                      >
                        Hapus
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </div>
      </div>

      {/* Category Modal */}
      {showCategoryModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4" onClick={() => setShowCategoryModal(false)}>
          <div className="absolute inset-0 bg-black/30 backdrop-blur-sm" />
          <div
            className="relative bg-white rounded-2xl border border-[#E5E7EB] shadow-xl w-full max-w-md p-6 space-y-4"
            onClick={e => e.stopPropagation()}
          >
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <div className="w-8 h-8 rounded-lg bg-primary-50 flex items-center justify-center">
                  <TagIcon className="w-4 h-4 text-primary" />
                </div>
                <h3 className="text-base font-bold text-[#111827]">
                  {categoryForm.id ? 'Edit Kategori' : 'Tambah Kategori'}
                </h3>
              </div>
              <button
                onClick={() => setShowCategoryModal(false)}
                className="p-1.5 rounded-lg hover:bg-[#F3F4F6] text-[#6B7280] transition-colors"
              >
                <XMarkIcon className="w-5 h-5" />
              </button>
            </div>

            <div className="space-y-3">
              <div>
                <label className="block text-xs font-semibold text-[#374151] mb-1.5">Nama Kategori</label>
                <input
                  type="text"
                  value={categoryForm.name}
                  onChange={e => setCategoryForm({ ...categoryForm, name: e.target.value })}
                  placeholder="Keamanan"
                  className="w-full px-3.5 py-2.5 bg-[#F9FAFB] border border-[#E5E7EB] rounded-xl text-sm focus:outline-none focus:ring-2 focus:ring-primary focus:border-transparent placeholder:text-[#9CA3AF] transition-all"
                />
              </div>
              <div>
                <label className="block text-xs font-semibold text-[#374151] mb-1.5">Deskripsi (opsional)</label>
                <input
                  type="text"
                  value={categoryForm.description}
                  onChange={e => setCategoryForm({ ...categoryForm, description: e.target.value })}
                  placeholder="Biaya satpam dan keamanan"
                  className="w-full px-3.5 py-2.5 bg-[#F9FAFB] border border-[#E5E7EB] rounded-xl text-sm focus:outline-none focus:ring-2 focus:ring-primary focus:border-transparent placeholder:text-[#9CA3AF] transition-all"
                />
              </div>
              <div className="flex items-center justify-between bg-[#F9FAFB] rounded-xl p-3 border border-[#E5E7EB]">
                <div>
                  <p className="text-sm font-semibold text-[#374151]">Status Aktif</p>
                  <p className="text-xs text-[#6B7280]">Kategori akan muncul di pilihan pengeluaran</p>
                </div>
                <button
                  onClick={() => setCategoryForm({ ...categoryForm, is_active: !categoryForm.is_active })}
                  className="relative w-11 h-6 rounded-full border transition-colors"
                  style={{
                    backgroundColor: categoryForm.is_active ? '#0D9488' : '#E5E7EB',
                    borderColor: categoryForm.is_active ? '#0D9488' : '#E5E7EB',
                    boxShadow: categoryForm.is_active ? '0 0 6px rgba(13,148,136,0.3)' : 'none',
                  }}
                >
                  <div
                    className="absolute top-[2px] w-5 h-5 rounded-full bg-white shadow-sm transition-transform"
                    style={{ transform: categoryForm.is_active ? 'translateX(22px)' : 'translateX(1px)' }}
                  />
                </button>
              </div>
            </div>

            <div className="flex gap-2 pt-1">
              <button
                onClick={saveCategory}
                disabled={savingCategory || !categoryForm.name.trim()}
                className="flex-1 px-4 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl hover:bg-primary-dark disabled:opacity-40 transition-colors shadow-sm"
              >
                {savingCategory ? 'Menyimpan...' : 'Simpan'}
              </button>
              <button
                onClick={() => setShowCategoryModal(false)}
                className="px-4 py-2.5 border border-[#E5E7EB] text-sm font-medium text-[#374151] rounded-xl hover:bg-[#F3F4F6] transition-colors"
              >
                Batal
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
