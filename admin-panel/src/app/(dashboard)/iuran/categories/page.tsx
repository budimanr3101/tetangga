'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import {
  PlusIcon,
  ArrowLeftIcon,
  PencilSquareIcon,
  PowerIcon,
  CheckCircleIcon,
  XCircleIcon,
  TagIcon,
  BanknotesIcon,
  CalendarIcon,
  DocumentTextIcon,
  XMarkIcon,
} from '@heroicons/react/24/outline';

interface Category {
  id: string;
  name: string;
  description: string | null;
  amount: number;
  frequency: string;
  unit_type_amounts: Record<string, number> | null;
  is_active: boolean;
}

const FREQ_LABELS: Record<string, string> = {
  monthly: 'Bulanan',
  quarterly: 'Triwulan',
  annual: 'Tahunan',
  'one-time': 'Sekali',
};

const FREQ_COLORS: Record<string, string> = {
  monthly: 'bg-blue-50 text-blue-600 ring-blue-200',
  quarterly: 'bg-amber-50 text-amber-600 ring-amber-200',
  annual: 'bg-emerald-50 text-emerald-600 ring-emerald-200',
  'one-time': 'bg-purple-50 text-purple-600 ring-purple-200',
};

export default function CategoriesPage() {
  const [categories, setCategories] = useState<Category[]>([]);
  const [loading, setLoading] = useState(true);
  const [showForm, setShowForm] = useState(false);
  const [editId, setEditId] = useState<string | null>(null);
  const [form, setForm] = useState({ name: '', description: '', amount: '', frequency: 'monthly' });
  const tenantId = useTenantId();

  useEffect(() => { if (tenantId) load(); }, [tenantId]);

  async function load() {
    if (!tenantId) return;
    setLoading(true);
    const supabase = createClient();
    const { data } = await supabase
      .from('iuran_categories')
      .select('*')
      .eq('tenant_id', tenantId)
      .order('name');
    setCategories((data as Category[]) ?? []);
    setLoading(false);
  }

  async function handleSave() {
    if (!form.name.trim() || !form.amount || !tenantId) return;
    const supabase = createClient();

    const payload = {
      tenant_id: tenantId,
      name: form.name.trim(),
      description: form.description.trim() || null,
      amount: parseInt(form.amount),
      frequency: form.frequency,
    };

    if (editId) {
      await supabase.from('iuran_categories').update(payload).eq('id', editId);
    } else {
      await supabase.from('iuran_categories').insert(payload);
    }

    resetForm();
    load();
  }

  async function toggleActive(id: string, current: boolean) {
    const supabase = createClient();
    await supabase.from('iuran_categories').update({ is_active: !current }).eq('id', id);
    load();
  }

  function startEdit(cat: Category) {
    setEditId(cat.id);
    setForm({
      name: cat.name,
      description: cat.description ?? '',
      amount: String(cat.amount),
      frequency: cat.frequency,
    });
    setShowForm(true);
  }

  function resetForm() {
    setForm({ name: '', description: '', amount: '', frequency: 'monthly' });
    setEditId(null);
    setShowForm(false);
  }

  function formatRupiah(amount: number) {
    return `Rp ${amount.toLocaleString('id-ID')}`;
  }

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div className="flex items-center gap-3">
          <Link
            href="/iuran"
            className="p-2 rounded-btn border border-border bg-white hover:bg-surface-sunken hover:border-border-strong transition-colors cursor-pointer"
          >
            <ArrowLeftIcon className="w-4 h-4 text-text-secondary" />
          </Link>
          <div>
            <h1 className="text-2xl font-bold text-text-primary tracking-tight">Kategori Iuran</h1>
            <p className="text-sm text-text-secondary mt-0.5">Kelola jenis iuran komunitas</p>
          </div>
        </div>
        <button
          onClick={() => { resetForm(); setShowForm(true); }}
          className="inline-flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark active:scale-[0.98] transition-all duration-150 cursor-pointer"
        >
          <PlusIcon className="w-4 h-4" /> Tambah Kategori
        </button>
      </div>

      {/* Form */}
      {showForm && (
        <div className="bg-white rounded-xl border border-border shadow-card p-5 space-y-4 animate-fade-in">
          <div className="flex items-center gap-2 mb-1">
            <div className="w-1 h-4 rounded-full bg-primary" />
            <h3 className="text-sm font-semibold text-text-primary">
              {editId ? 'Edit Kategori' : 'Tambah Kategori Baru'}
            </h3>
            <button onClick={resetForm} className="ml-auto p-1 rounded hover:bg-slate-100 text-text-tertiary hover:text-text-primary transition-colors cursor-pointer">
              <XMarkIcon className="w-4 h-4" />
            </button>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-medium text-text-secondary mb-1">Nama Kategori</label>
              <input
                type="text"
                value={form.name}
                onChange={e => setForm({...form, name: e.target.value})}
                placeholder="Iuran Keamanan"
                className="w-full px-3 py-2 border border-border rounded-btn text-sm bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary placeholder:text-text-tertiary transition-colors"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-text-secondary mb-1">Jumlah (Rp)</label>
              <input
                type="number"
                value={form.amount}
                onChange={e => setForm({...form, amount: e.target.value})}
                placeholder="150000"
                className="w-full px-3 py-2 border border-border rounded-btn text-sm bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary placeholder:text-text-tertiary transition-colors"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-text-secondary mb-1">Frekuensi</label>
              <select
                value={form.frequency}
                onChange={e => setForm({...form, frequency: e.target.value})}
                className="w-full px-3 py-2 border border-border rounded-btn text-sm bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary cursor-pointer"
              >
                <option value="monthly">Bulanan</option>
                <option value="quarterly">Triwulan</option>
                <option value="annual">Tahunan</option>
                <option value="one-time">Sekali</option>
              </select>
            </div>
            <div>
              <label className="block text-xs font-medium text-text-secondary mb-1">Deskripsi (opsional)</label>
              <input
                type="text"
                value={form.description}
                onChange={e => setForm({...form, description: e.target.value})}
                placeholder="Opsional"
                className="w-full px-3 py-2 border border-border rounded-btn text-sm bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary placeholder:text-text-tertiary transition-colors"
              />
            </div>
          </div>
          <div className="flex gap-2 pt-1">
            <button
              onClick={handleSave}
              className="px-5 py-2 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark active:scale-[0.98] transition-all duration-150 cursor-pointer"
            >
              Simpan
            </button>
            <button
              onClick={resetForm}
              className="px-5 py-2 border border-border text-sm font-medium text-text-secondary rounded-btn hover:bg-surface-sunken hover:border-border-strong transition-colors cursor-pointer"
            >
              Batal
            </button>
          </div>
        </div>
      )}

      {/* List */}
      <div>
        <div className="flex items-center gap-2 mb-3">
          <div className="w-1 h-4 rounded-full bg-primary" />
          <h2 className="text-xs font-semibold text-text-secondary uppercase tracking-wider">
            Daftar Kategori ({categories.length})
          </h2>
        </div>

        <div className="space-y-2.5">
          {loading ? (
            Array.from({ length: 3 }).map((_, i) => (
              <div key={i} className="bg-white rounded-xl border border-border p-4 animate-pulse-soft">
                <div className="flex items-center gap-3">
                  <div className="w-10 h-10 bg-surface-variant rounded-lg shrink-0" />
                  <div className="space-y-1.5 min-w-0 flex-1">
                    <div className="h-4 bg-surface-variant rounded w-32" />
                    <div className="h-3 bg-surface-variant rounded w-24" />
                  </div>
                  <div className="h-8 w-16 bg-surface-variant rounded" />
                </div>
              </div>
            ))
          ) : categories.length === 0 ? (
            <div className="bg-white rounded-xl border border-border shadow-card p-8 text-center">
              <TagIcon className="w-10 h-10 text-text-tertiary mx-auto mb-3" />
              <p className="text-sm text-text-secondary font-medium">Belum ada kategori</p>
              <p className="text-xs text-text-tertiary mt-1">Klik tombol &quot;Tambah Kategori&quot; untuk membuat yang pertama</p>
            </div>
          ) : (
            categories.map(cat => (
              <div
                key={cat.id}
                className="group relative bg-white rounded-xl border border-border p-4 hover:shadow-card-hover hover:border-border-strong transition-all duration-200"
              >
                <div className={`absolute left-0 top-0 bottom-0 w-1 rounded-l-xl ${cat.is_active ? 'bg-primary' : 'bg-slate-300'}`} />
                <div className="flex items-center gap-3 pl-2">
                  {/* Icon */}
                  <div className={`w-10 h-10 rounded-lg ${cat.is_active ? 'bg-primary-50' : 'bg-slate-100'} flex items-center justify-center shrink-0 ring-1 ${cat.is_active ? 'ring-primary-200' : 'ring-slate-200'}`}>
                    <BanknotesIcon className={`w-5 h-5 ${cat.is_active ? 'text-primary' : 'text-slate-400'}`} />
                  </div>

                  {/* Info */}
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className={`text-sm font-semibold ${cat.is_active ? 'text-text-primary' : 'text-text-tertiary'}`}>
                        {cat.name}
                      </span>
                      <span className={`text-[11px] font-medium px-2 py-0.5 rounded-pill ring-1 ${FREQ_COLORS[cat.frequency] ?? 'bg-slate-50 text-slate-600 ring-slate-200'} whitespace-nowrap`}>
                        {FREQ_LABELS[cat.frequency] ?? cat.frequency}
                      </span>
                      {cat.is_active ? (
                        <span className="text-[11px] font-medium text-emerald-600 bg-emerald-50 px-2 py-0.5 rounded-pill ring-1 ring-emerald-200 whitespace-nowrap">
                          Aktif
                        </span>
                      ) : (
                        <span className="text-[11px] font-medium text-slate-400 bg-slate-100 px-2 py-0.5 rounded-pill ring-1 ring-slate-200 whitespace-nowrap">
                          Nonaktif
                        </span>
                      )}
                    </div>
                    <div className="flex items-center gap-3 mt-1">
                      <span className="text-sm font-bold text-primary tabular-nums">{formatRupiah(cat.amount)}</span>
                      {cat.description && (
                        <span className="text-xs text-text-tertiary truncate">{cat.description}</span>
                      )}
                    </div>
                  </div>

                  {/* Actions */}
                  <div className="flex items-center gap-1 shrink-0">
                    <button
                      onClick={() => startEdit(cat)}
                      className="inline-flex items-center gap-1 px-3 py-1.5 text-xs font-medium text-primary hover:bg-primary-50 rounded-btn border border-transparent hover:border-primary-200 transition-colors cursor-pointer"
                    >
                      <PencilSquareIcon className="w-3.5 h-3.5" />
                      Edit
                    </button>
                    <button
                      onClick={() => toggleActive(cat.id, cat.is_active)}
                      className={`inline-flex items-center gap-1 px-3 py-1.5 text-xs font-medium rounded-btn border transition-colors cursor-pointer ${
                        cat.is_active
                          ? 'text-text-tertiary hover:text-rose-600 hover:bg-rose-50 border-transparent hover:border-rose-200'
                          : 'text-text-tertiary hover:text-emerald-600 hover:bg-emerald-50 border-transparent hover:border-emerald-200'
                      }`}
                    >
                      {cat.is_active ? (
                        <>
                          <PowerIcon className="w-3.5 h-3.5" />
                          Nonaktifkan
                        </>
                      ) : (
                        <>
                          <CheckCircleIcon className="w-3.5 h-3.5" />
                          Aktifkan
                        </>
                      )}
                    </button>
                  </div>
                </div>
              </div>
            ))
          )}
        </div>
      </div>
    </div>
  );
}
