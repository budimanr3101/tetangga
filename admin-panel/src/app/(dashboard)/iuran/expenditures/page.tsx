'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { PlusIcon } from '@heroicons/react/24/outline';

interface ExpCategory { id: string; name: string; }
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

export default function ExpendituresPage() {
  const [expenditures, setExpenditures] = useState<Expenditure[]>([]);
  const [categories, setCategories] = useState<ExpCategory[]>([]);
  const [loading, setLoading] = useState(true);
  const [showForm, setShowForm] = useState(false);
  const [form, setForm] = useState({ description: '', amount: '', category_id: '', date: '' });
  const [submitting, setSubmitting] = useState(false);
  const [balance, setBalance] = useState({ collected: 0, spent: 0, remaining: 0 });

  useEffect(() => { load(); }, []);

  async function load() {
    const supabase = createClient();

    const { data: exps } = await supabase
      .from('iuran_expenditures')
      .select('*, iuran_expenditure_categories(name)')
      .order('expenditure_date', { ascending: false });

    const { data: cats } = await supabase
      .from('iuran_expenditure_categories')
      .select('id, name')
      .eq('is_active', true);

    // Calculate balance
    const { data: payments } = await supabase
      .from('iuran_payments')
      .select('amount');

    const totalCollected = (payments ?? []).reduce((sum, p) => sum + (p.amount ?? 0), 0);
    const totalSpent = (exps ?? []).reduce((sum, e) => sum + (e.amount ?? 0), 0);

    setExpenditures((exps as unknown as Expenditure[]) ?? []);
    setCategories((cats as ExpCategory[]) ?? []);
    setBalance({ collected: totalCollected, spent: totalSpent, remaining: totalCollected - totalSpent });
    setLoading(false);
  }

  async function handleSave() {
    if (!form.description.trim() || !form.amount || !form.category_id || !form.date) return;
    setSubmitting(true);

    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) { setSubmitting(false); return; }

    const { data: profile } = await supabase.from('profiles').select('tenant_id').eq('id', user.id).single();
    if (!profile) { setSubmitting(false); return; }

    await supabase.from('iuran_expenditures').insert({
      tenant_id: profile.tenant_id,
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
    return <div><h1 className="text-2xl font-bold text-[#111827]">Pengeluaran</h1><p className="text-sm text-[#6B7280] mt-1">Memuat...</p></div>;
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-[#111827]">Pengeluaran</h1>
          <p className="text-sm text-[#6B7280] mt-1">Catat dan lihat pengeluaran kas komunitas</p>
        </div>
        <button onClick={() => setShowForm(!showForm)} className="inline-flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark">
          <PlusIcon className="w-4 h-4" /> Catat Pengeluaran
        </button>
      </div>

      {/* Balance summary */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
        <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-4">
          <p className="text-xs text-[#6B7280]">Total Terkumpul</p>
          <p className="text-lg font-bold text-success">{formatRupiah(balance.collected)}</p>
        </div>
        <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-4">
          <p className="text-xs text-[#6B7280]">Total Pengeluaran</p>
          <p className="text-lg font-bold text-error">{formatRupiah(balance.spent)}</p>
        </div>
        <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-4">
          <p className="text-xs text-[#6B7280]">Sisa Kas</p>
          <p className={`text-lg font-bold ${balance.remaining >= 0 ? 'text-primary' : 'text-error'}`}>{formatRupiah(balance.remaining)}</p>
        </div>
      </div>

      {/* Add form */}
      {showForm && (
        <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-4 space-y-3">
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Deskripsi</label>
              <input type="text" value={form.description} onChange={e => setForm({...form, description: e.target.value})} placeholder="Bayar listrik taman" className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]" />
            </div>
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Jumlah (Rp)</label>
              <input type="number" value={form.amount} onChange={e => setForm({...form, amount: e.target.value})} placeholder="500000" className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]" />
            </div>
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Kategori</label>
              <select value={form.category_id} onChange={e => setForm({...form, category_id: e.target.value})} className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary">
                <option value="">Pilih kategori</option>
                {categories.map(c => <option key={c.id} value={c.id}>{c.name}</option>)}
              </select>
            </div>
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Tanggal</label>
              <input type="date" value={form.date} onChange={e => setForm({...form, date: e.target.value})} className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary" />
            </div>
          </div>
          <div className="flex gap-2">
            <button onClick={handleSave} disabled={submitting} className="px-4 py-2 bg-primary text-white text-sm rounded-btn hover:bg-primary-dark disabled:opacity-50">{submitting ? 'Menyimpan...' : 'Simpan'}</button>
            <button onClick={() => setShowForm(false)} className="px-4 py-2 border border-[#E5E7EB] text-sm text-[#374151] rounded-btn hover:bg-[#F3F4F6]">Batal</button>
          </div>
        </div>
      )}

      {/* Expenditure list */}
      <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm divide-y divide-[#F3F4F6]">
        {expenditures.length === 0 ? (
          <div className="p-8 text-center"><p className="text-sm text-[#6B7280]">Belum ada pengeluaran</p></div>
        ) : (
          expenditures.map(exp => (
            <div key={exp.id} className="px-4 py-3 flex items-center justify-between">
              <div>
                <p className="text-sm font-medium text-[#111827]">{exp.description}</p>
                <div className="flex items-center gap-2 mt-0.5">
                  <span className="text-xs bg-[#F3F4F6] text-[#6B7280] px-2 py-0.5 rounded-pill">
                    {exp.iuran_expenditure_categories?.name ?? '-'}
                  </span>
                  <span className="text-xs text-[#9CA3AF]">
                    {new Date(exp.expenditure_date).toLocaleDateString('id-ID')}
                  </span>
                </div>
              </div>
              <p className="text-sm font-semibold text-error">{formatRupiah(exp.amount)}</p>
            </div>
          ))
        )}
      </div>
    </div>
  );
}
