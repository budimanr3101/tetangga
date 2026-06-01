'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { swalSuccess, swalError, swalConfirm } from '@/lib/swal';

interface TransferEntry {
  id: string;
  old_phone_masked: string;
  new_phone_masked: string;
  created_at: string;
  profiles_resident: { display_name: string } | null;
  profiles_admin: { display_name: string } | null;
}

export default function TransferLogPage() {
  const [entries, setEntries] = useState<TransferEntry[]>([]);
  const [loading, setLoading] = useState(true);

  // Transfer form state
  const [showTransfer, setShowTransfer] = useState(false);
  const [residents, setResidents] = useState<{ id: string; display_name: string; phone: string }[]>([]);
  const [selectedResident, setSelectedResident] = useState('');
  const [newPhone, setNewPhone] = useState('');
  const [transferring, setTransferring] = useState(false);

  useEffect(() => { load(); }, []);

  async function load() {
    const supabase = createClient();

    // Load transfers with joined profile data in one query
    const { data } = await supabase
      .from('account_transfer_log')
      .select('id, old_phone_masked, new_phone_masked, created_at, resident_id, performed_by')
      .order('created_at', { ascending: false });

    // Get all unique user IDs
    const userIds = new Set<string>();
    (data ?? []).forEach(entry => {
      if (entry.resident_id) userIds.add(entry.resident_id);
      if (entry.performed_by) userIds.add(entry.performed_by);
    });

    // Single query for all profiles
    const profileMap = new Map<string, string>();
    if (userIds.size > 0) {
      const { data: profiles } = await supabase
        .from('profiles')
        .select('id, display_name')
        .in('id', Array.from(userIds));
      (profiles ?? []).forEach((p: { id: string; display_name: string }) => {
        profileMap.set(p.id, p.display_name);
      });
    }

    const enriched: TransferEntry[] = (data ?? []).map(entry => ({
      ...entry,
      profiles_resident: { display_name: profileMap.get(entry.resident_id) ?? '-' },
      profiles_admin: { display_name: profileMap.get(entry.performed_by) ?? '-' },
    }));

    setEntries(enriched);

    // Load residents for transfer form
    const { data: res } = await supabase.from('profiles').select('id, display_name, phone').eq('status', 'active').order('display_name');
    setResidents((res ?? []) as { id: string; display_name: string; phone: string }[]);

    setLoading(false);
  }

  function maskPhone(phone: string): string {
    if (phone.length < 6) return '***';
    return phone.slice(0, 4) + '***' + phone.slice(-4);
  }

  async function handleTransfer() {
    if (!selectedResident || !newPhone.trim()) return;
    const ok = await swalConfirm({
      title: 'Transfer akun ini?',
      text: 'Sesi lama akan di-invalidasi dan warga harus login ulang dengan nomor baru.',
      confirmText: 'Transfer',
      destructive: true,
    });
    if (!ok) return;

    setTransferring(true);

    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) { setTransferring(false); return; }

    const { data: profile } = await supabase.from('profiles').select('tenant_id').eq('id', user.id).single();
    if (!profile) { setTransferring(false); return; }

    // Get old phone
    const resident = residents.find(r => r.id === selectedResident);
    const oldPhone = resident?.phone ?? '';

    // Update profile phone
    const { error } = await supabase
      .from('profiles')
      .update({ phone: newPhone.trim() })
      .eq('id', selectedResident);

    if (error) {
      setTransferring(false);
      await swalError('Transfer gagal', error.message);
      return;
    }

    // Log transfer
    await supabase.from('account_transfer_log').insert({
      tenant_id: profile.tenant_id,
      resident_id: selectedResident,
      old_phone_masked: maskPhone(oldPhone),
      new_phone_masked: maskPhone(newPhone.trim()),
      performed_by: user.id,
    });

    setShowTransfer(false);
    setSelectedResident('');
    setNewPhone('');
    setTransferring(false);
    await swalSuccess('Transfer berhasil', 'Nomor HP warga sudah diperbarui.');
    load();
  }

  if (loading) {
    return <div><h1 className="text-2xl font-bold text-[#111827]">Transfer Akun</h1><p className="text-sm text-[#6B7280] mt-1">Memuat...</p></div>;
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-[#111827]">Transfer Akun</h1>
          <p className="text-sm text-[#6B7280] mt-1">Transfer nomor HP warga dan lihat riwayat</p>
        </div>
        <button onClick={() => setShowTransfer(!showTransfer)} className="px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark">
          Transfer Akun
        </button>
      </div>

      {/* Transfer form */}
      {showTransfer && (
        <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-4 space-y-3">
          <h3 className="text-sm font-semibold text-[#111827]">Transfer Nomor HP</h3>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Warga</label>
              <select value={selectedResident} onChange={e => setSelectedResident(e.target.value)} className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary">
                <option value="">Pilih warga</option>
                {residents.map(r => <option key={r.id} value={r.id}>{r.display_name} ({r.phone})</option>)}
              </select>
            </div>
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Nomor HP Baru</label>
              <input type="tel" value={newPhone} onChange={e => setNewPhone(e.target.value)} placeholder="+628xxxxxxxxxx" className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]" />
            </div>
          </div>
          <div className="flex gap-2">
            <button onClick={handleTransfer} disabled={transferring} className="px-4 py-2 bg-warning text-white text-sm rounded-btn hover:bg-secondary-dark disabled:opacity-50">{transferring ? 'Memproses...' : 'Konfirmasi Transfer'}</button>
            <button onClick={() => setShowTransfer(false)} className="px-4 py-2 border border-[#E5E7EB] text-sm text-[#374151] rounded-btn hover:bg-[#F3F4F6]">Batal</button>
          </div>
        </div>
      )}

      {/* Transfer log */}
      <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm">
        <div className="px-4 py-3 border-b border-[#E5E7EB]">
          <h2 className="text-base font-semibold text-[#111827]">Riwayat Transfer</h2>
        </div>
        <div className="divide-y divide-[#F3F4F6]">
          {entries.length === 0 ? (
            <div className="p-8 text-center"><p className="text-sm text-[#6B7280]">Belum ada riwayat transfer</p></div>
          ) : (
            entries.map(e => (
              <div key={e.id} className="px-4 py-3">
                <div className="flex items-center justify-between">
                  <div>
                    <p className="text-sm font-medium text-[#111827]">{e.profiles_resident?.display_name ?? '-'}</p>
                    <p className="text-xs text-[#6B7280] mt-0.5">
                      {e.old_phone_masked} → {e.new_phone_masked}
                    </p>
                  </div>
                  <div className="text-right">
                    <p className="text-xs text-[#9CA3AF]">{new Date(e.created_at).toLocaleDateString('id-ID')}</p>
                    <p className="text-xs text-[#9CA3AF]">oleh {e.profiles_admin?.display_name ?? '-'}</p>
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
