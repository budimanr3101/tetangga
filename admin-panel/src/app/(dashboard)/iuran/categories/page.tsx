'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { PlusIcon, ArrowLeftIcon } from '@heroicons/react/24/outline';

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
    setForm({ name: cat.name, description: cat.description ?? '', amount: String(cat.amount), frequency: cat.frequency });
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

  if (loading) {
    return <div><h1 className="text-2xl font-bold text-[#111827]">Kategori Iuran</h1><p className="text-sm text-[#6B7280] mt-1">Memuat...</p></div>;
  }

  return (
    <div className="space-y-4">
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
            <h1 className="text-2xl font-bold text-[#111827]">Kategori Iuran</h1>
            <p className="text-sm text-[#6B7280] mt-1">Kelola jenis iuran komunitas</p>
          </div>
        </div>
        <button onClick={() => { resetForm(); setShowForm(true); }} className="inline-flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark">
          <PlusIcon className="w-4 h-4" /> Tambah Kategori
        </button>
      </div>

      {showForm && (
        <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-4 space-y-3">
          <h3 className="text-sm font-semibold text-[#111827]">{editId ? 'Edit Kategori' : 'Tambah Kategori'}</h3>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Nama</label>
              <input type="text" value={form.name} onChange={e => setForm({...form, name: e.target.value})} placeholder="Iuran Keamanan" className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]" />
            </div>
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Jumlah (Rp)</label>
              <input type="number" value={form.amount} onChange={e => setForm({...form, amount: e.target.value})} placeholder="150000" className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]" />
            </div>
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Frekuensi</label>
              <select value={form.frequency} onChange={e => setForm({...form, frequency: e.target.value})} className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary">
                <option value="monthly">Bulanan</option>
                <option value="quarterly">Triwulan</option>
                <option value="annual">Tahunan</option>
                <option value="one-time">Sekali</option>
              </select>
            </div>
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Deskripsi</label>
              <input type="text" value={form.description} onChange={e => setForm({...form, description: e.target.value})} placeholder="Opsional" className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]" />
            </div>
          </div>
          <div className="flex gap-2">
            <button onClick={handleSave} className="px-4 py-2 bg-primary text-white text-sm rounded-btn hover:bg-primary-dark">Simpan</button>
            <button onClick={resetForm} className="px-4 py-2 border border-[#E5E7EB] text-sm text-[#374151] rounded-btn hover:bg-[#F3F4F6]">Batal</button>
          </div>
        </div>
      )}

      <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm divide-y divide-[#F3F4F6]">
        {categories.length === 0 ? (
          <div className="p-8 text-center"><p className="text-sm text-[#6B7280]">Belum ada kategori</p></div>
        ) : (
          categories.map(cat => (
            <div key={cat.id} className="px-4 py-3 flex items-center justify-between">
              <div>
                <div className="flex items-center gap-2">
                  <span className={`text-sm font-medium ${cat.is_active ? 'text-[#111827]' : 'text-[#9CA3AF]'}`}>{cat.name}</span>
                  <span className="text-xs bg-[#F3F4F6] text-[#6B7280] px-2 py-0.5 rounded-pill">{FREQ_LABELS[cat.frequency] ?? cat.frequency}</span>
                  {!cat.is_active && <span className="text-xs text-error">Nonaktif</span>}
                </div>
                <p className="text-sm text-primary font-semibold mt-0.5">{formatRupiah(cat.amount)}</p>
                {cat.description && <p className="text-xs text-[#9CA3AF] mt-0.5">{cat.description}</p>}
              </div>
              <div className="flex items-center gap-2">
                <button onClick={() => startEdit(cat)} className="text-xs text-primary hover:underline">Edit</button>
                <button onClick={() => toggleActive(cat.id, cat.is_active)} className={`text-xs ${cat.is_active ? 'text-error' : 'text-success'} hover:underline`}>
                  {cat.is_active ? 'Nonaktifkan' : 'Aktifkan'}
                </button>
              </div>
            </div>
          ))
        )}
      </div>
    </div>
  );
}
