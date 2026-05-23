'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';

interface Category { id: string; name: string; amount: number; }
interface Resident { id: string; display_name: string; unit_label: string; }

export default function PaymentsPage() {
  const [categories, setCategories] = useState<Category[]>([]);
  const [residents, setResidents] = useState<Resident[]>([]);
  const [selectedCategory, setSelectedCategory] = useState('');
  const [selectedResidents, setSelectedResidents] = useState<string[]>([]);
  const [periodStart, setPeriodStart] = useState('');
  const [periodEnd, setPeriodEnd] = useState('');
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [message, setMessage] = useState('');
  const tenantId = useTenantId();

  useEffect(() => { if (tenantId) loadData(); }, [tenantId]);

  async function loadData() {
    if (!tenantId) return;
    const supabase = createClient();
    const { data: cats } = await supabase.from('iuran_categories').select('id, name, amount').eq('tenant_id', tenantId).eq('is_active', true);
    const { data: res } = await supabase.from('profiles').select('id, display_name, unit_label').eq('tenant_id', tenantId).eq('status', 'active').order('unit_label');
    setCategories((cats as Category[]) ?? []);
    setResidents((res as Resident[]) ?? []);
    setLoading(false);
  }

  function toggleResident(id: string) {
    setSelectedResidents(prev =>
      prev.includes(id) ? prev.filter(r => r !== id) : [...prev, id]
    );
  }

  function selectAll() {
    if (selectedResidents.length === residents.length) {
      setSelectedResidents([]);
    } else {
      setSelectedResidents(residents.map(r => r.id));
    }
  }

  async function handleSubmit() {
    if (!selectedCategory || selectedResidents.length === 0 || !periodStart || !periodEnd || !tenantId) {
      setMessage('Lengkapi semua field');
      return;
    }

    setSubmitting(true);
    setMessage('');

    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) { setSubmitting(false); return; }

    const category = categories.find(c => c.id === selectedCategory);
    const amount = category?.amount ?? 0;

    const payments = selectedResidents.map(residentId => ({
      tenant_id: tenantId,
      resident_id: residentId,
      category_id: selectedCategory,
      amount,
      period_start: periodStart,
      period_end: periodEnd,
      payment_date: new Date().toISOString().split('T')[0],
      recorded_by: user.id,
    }));

    const { data, error } = await supabase.functions.invoke('record-iuran-payments', {
      body: { payments },
    });

    if (error) {
      const message = error.message || data?.error || '';
      if (message.includes('duplicate') || message.includes('unique')) {
        setMessage('Beberapa pembayaran sudah tercatat untuk periode ini');
      } else {
        setMessage(`Gagal: ${message || 'Terjadi kesalahan'}`);
      }
    } else if (data?.error) {
      if (data.error.includes('duplicate') || data.error.includes('unique')) {
        setMessage('Beberapa pembayaran sudah tercatat untuk periode ini');
      } else {
        setMessage(`Gagal: ${data.error}`);
      }
    } else {
      setMessage(`Berhasil mencatat ${payments.length} pembayaran`);
      setSelectedResidents([]);
    }

    setSubmitting(false);
  }

  if (loading) {
    return <div><h1 className="text-2xl font-bold text-[#111827]">Catat Pembayaran</h1><p className="text-sm text-[#6B7280] mt-1">Memuat...</p></div>;
  }

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-2xl font-bold text-[#111827]">Catat Pembayaran</h1>
        <p className="text-sm text-[#6B7280] mt-1">Catat pembayaran iuran warga (individual atau bulk)</p>
      </div>

      <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-4 space-y-4">
        {/* Category & Period */}
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
          <div>
            <label className="block text-xs font-medium text-[#374151] mb-1">Kategori Iuran</label>
            <select value={selectedCategory} onChange={e => setSelectedCategory(e.target.value)} className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary">
              <option value="">Pilih kategori</option>
              {categories.map(c => (
                <option key={c.id} value={c.id}>{c.name} — Rp {c.amount.toLocaleString('id-ID')}</option>
              ))}
            </select>
          </div>
          <div>
            <label className="block text-xs font-medium text-[#374151] mb-1">Periode Mulai</label>
            <input type="date" value={periodStart} onChange={e => setPeriodStart(e.target.value)} className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary" />
          </div>
          <div>
            <label className="block text-xs font-medium text-[#374151] mb-1">Periode Akhir</label>
            <input type="date" value={periodEnd} onChange={e => setPeriodEnd(e.target.value)} className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary" />
          </div>
        </div>

        {/* Resident selection */}
        <div>
          <div className="flex items-center justify-between mb-2">
            <label className="text-xs font-medium text-[#374151]">Pilih Warga ({selectedResidents.length}/{residents.length})</label>
            <button onClick={selectAll} className="text-xs text-primary hover:underline">
              {selectedResidents.length === residents.length ? 'Batal Semua' : 'Pilih Semua'}
            </button>
          </div>
          <div className="max-h-64 overflow-y-auto border border-[#E5E7EB] rounded-btn divide-y divide-[#F3F4F6]">
            {residents.map(r => (
              <label key={r.id} className="flex items-center gap-3 px-3 py-2 hover:bg-[#F9FAFB] cursor-pointer">
                <input
                  type="checkbox"
                  checked={selectedResidents.includes(r.id)}
                  onChange={() => toggleResident(r.id)}
                  className="w-4 h-4 text-primary rounded border-[#E5E7EB] focus:ring-primary"
                />
                <div>
                  <span className="text-sm text-[#111827]">{r.display_name}</span>
                  <span className="text-xs text-[#9CA3AF] ml-2">{r.unit_label}</span>
                </div>
              </label>
            ))}
          </div>
        </div>

        {message && (
          <p className={`text-sm ${message.startsWith('Berhasil') ? 'text-success' : 'text-error'}`}>{message}</p>
        )}

        <button
          onClick={handleSubmit}
          disabled={submitting}
          className="px-6 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark disabled:opacity-50"
        >
          {submitting ? 'Menyimpan...' : `Catat Pembayaran (${selectedResidents.length} warga)`}
        </button>
      </div>
    </div>
  );
}
