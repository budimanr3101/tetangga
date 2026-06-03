'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { swalSuccess, swalError, swalConfirm, swalToast } from '@/lib/swal';
import {
  ArrowPathIcon,
  UsersIcon,
  PhoneIcon,
  ArrowsRightLeftIcon,
  ArrowRightIcon,
  PlusIcon,
  XMarkIcon,
  ClockIcon,
  ExclamationTriangleIcon,
} from '@heroicons/react/24/outline';

interface TransferEntry {
  id: string;
  old_phone_masked: string;
  new_phone_masked: string;
  created_at: string;
  profiles_resident: { display_name: string } | null;
  profiles_admin: { display_name: string } | null;
}

function maskPhone(phone: string): string {
  if (phone.length < 6) return '***';
  return phone.slice(0, 4) + '***' + phone.slice(-4);
}

export default function TransferLogPage() {
  const [entries, setEntries] = useState<TransferEntry[]>([]);
  const [loading, setLoading] = useState(true);

  const [showTransfer, setShowTransfer] = useState(false);
  const [residents, setResidents] = useState<{ id: string; display_name: string; phone: string }[]>([]);
  const [selectedResident, setSelectedResident] = useState('');
  const [newPhone, setNewPhone] = useState('');
  const [transferring, setTransferring] = useState(false);

  useEffect(() => { load(); }, []);

  async function load() {
    const supabase = createClient();

    // Load transfers
    const { data } = await supabase
      .from('account_transfer_log')
      .select('id, old_phone_masked, new_phone_masked, created_at, resident_id, performed_by')
      .order('created_at', { ascending: false });

    const userIds = new Set<string>();
    (data ?? []).forEach(entry => {
      if (entry.resident_id) userIds.add(entry.resident_id);
      if (entry.performed_by) userIds.add(entry.performed_by);
    });

    const profileMap = new Map<string, string>();
    if (userIds.size > 0) {
      const { data: profiles } = await supabase.from('profiles').select('id, display_name').in('id', Array.from(userIds));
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

    const resident = residents.find(r => r.id === selectedResident);
    const oldPhone = resident?.phone ?? '';

    const { error } = await supabase.from('profiles').update({ phone: newPhone.trim() }).eq('id', selectedResident);

    if (error) {
      setTransferring(false);
      await swalError('Transfer gagal', error.message);
      return;
    }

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

    // Optimistic update
    setEntries(prev => [{
      id: crypto.randomUUID(),
      old_phone_masked: maskPhone(oldPhone),
      new_phone_masked: maskPhone(newPhone.trim()),
      created_at: new Date().toISOString(),
      profiles_resident: { display_name: resident?.display_name ?? '-' },
      profiles_admin: { display_name: profileMap.get(user.id) ?? 'Anda' },
    }, ...prev]);
  }

  // Build profileMap for optimistic UI label
  const profileMap = new Map<string, string>();
  residents.forEach(r => profileMap.set(r.id, r.display_name));

  if (loading) {
    return (
      <div className="space-y-5 animate-fade-in">
        <div>
          <div className="h-3 w-24 bg-surface-variant rounded mb-2" />
          <div className="h-7 w-48 bg-surface-variant rounded" />
          <div className="h-3 w-64 bg-surface-variant rounded mt-2" />
        </div>
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-5">
          <div className="lg:col-span-2 space-y-4">
            <div className="h-56 bg-white rounded-xl border border-border animate-pulse-soft" />
            <div className="h-32 bg-white rounded-xl border border-border animate-pulse-soft" />
            <div className="h-32 bg-white rounded-xl border border-border animate-pulse-soft" />
          </div>
          <div className="space-y-4">
            <div className="h-56 bg-white rounded-xl border border-border animate-pulse-soft" />
            <div className="h-32 bg-white rounded-xl border border-border animate-pulse-soft" />
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div>
        <p className="eyebrow">Platform</p>
        <h1 className="text-2xl font-bold text-text-primary tracking-tight mt-1">Transfer Akun</h1>
        <p className="text-sm text-text-secondary mt-0.5">Transfer nomor HP warga dan pantau riwayat perubahan</p>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
            <ArrowsRightLeftIcon className="w-5 h-5 text-primary" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{entries.length}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Total Transfer</p>
          </div>
        </div>
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-blue-50 flex items-center justify-center ring-1 ring-blue-200">
            <UsersIcon className="w-5 h-5 text-blue-600" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{residents.length}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Warga Aktif</p>
          </div>
        </div>
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-warning/10 flex items-center justify-center ring-1 ring-warning/20">
            <PhoneIcon className="w-5 h-5 text-warning" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{entries.length > 0 ? new Date(entries[0].created_at).toLocaleDateString('id-ID', { day: 'numeric', month: 'short' }) : '-'}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Terakhir Transfer</p>
          </div>
        </div>
      </div>

      {/* Two-column: form + log */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-5">
        {/* Left: Log history */}
        <div className="lg:col-span-2 space-y-4">
          <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
            <div className="px-6 py-4 border-b border-border-light bg-slate-50/60 flex items-center gap-3">
              <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
                <ClockIcon className="w-5 h-5 text-primary" />
              </div>
              <div>
                <h2 className="text-base font-bold text-text-primary tracking-tight">Riwayat Transfer</h2>
                <p className="text-xs text-text-tertiary mt-0.5">Semua perubahan nomor HP tercatat</p>
              </div>
            </div>

            <div className="divide-y divide-border-light">
              {entries.length === 0 ? (
                <div className="p-10 text-center">
                  <div className="w-14 h-14 rounded-full bg-surface-variant mx-auto mb-4 flex items-center justify-center">
                    <ArrowsRightLeftIcon className="w-7 h-7 text-text-tertiary" />
                  </div>
                  <p className="text-sm font-medium text-text-secondary">Belum ada riwayat transfer</p>
                  <p className="text-xs text-text-tertiary mt-1">Transfer pertama Anda akan muncul di sini</p>
                </div>
              ) : (
                entries.map((e, idx) => (
                  <div
                    key={e.id}
                    className="px-6 py-4 flex items-center gap-4 hover:bg-slate-50/50 transition-colors duration-150"
                  >
                    {/* Index */}
                    <div className="w-7 h-7 rounded-lg bg-slate-100 flex items-center justify-center shrink-0">
                      <span className="text-[11px] font-bold text-text-tertiary">{entries.length - idx}</span>
                    </div>

                    {/* Resident */}
                    <div className="flex-1 min-w-0">
                      <p className="text-sm font-bold text-text-primary truncate">{e.profiles_resident?.display_name ?? '-'}</p>
                      <div className="flex items-center gap-2 mt-1">
                        <span className="text-xs font-mono font-medium text-text-secondary bg-surface-variant px-1.5 py-0.5 rounded border border-border">{e.old_phone_masked}</span>
                        <ArrowRightIcon className="w-3.5 h-3.5 text-primary" />
                        <span className="text-xs font-mono font-semibold text-primary bg-primary-50 border border-primary-200 px-1.5 py-0.5 rounded">{e.new_phone_masked}</span>
                      </div>
                    </div>

                    {/* Admin & Date */}
                    <div className="text-right shrink-0 hidden sm:block">
                      <p className="text-xs text-text-secondary font-medium">{e.profiles_admin?.display_name ?? '-'}</p>
                      <p className="text-[11px] text-text-tertiary mt-0.5">{new Date(e.created_at).toLocaleDateString('id-ID')}</p>
                    </div>
                  </div>
                ))
              )}
            </div>
          </div>
        </div>

        {/* Right: Transfer form */}
        <div className="space-y-5">
          <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
            <div className="px-6 py-4 border-b border-border-light bg-slate-50/60 flex items-center gap-3">
              <div className="w-10 h-10 rounded-xl bg-amber-50 flex items-center justify-center ring-1 ring-amber-200">
                <PhoneIcon className="w-5 h-5 text-amber-600" />
              </div>
              <div>
                <h2 className="text-base font-bold text-text-primary tracking-tight">Transfer Nomor</h2>
                <p className="text-xs text-text-tertiary mt-0.5">Pindahkan akun ke nomor baru</p>
              </div>
            </div>
            <div className="p-6 space-y-5">
              {/* Warning */}
              <div className="bg-amber-50 border border-amber-100 rounded-xl p-4 flex items-start gap-3">
                <div className="w-8 h-8 rounded-lg bg-white/80 flex items-center justify-center shrink-0">
                  <ExclamationTriangleIcon className="w-4 h-4 text-amber-600" />
                </div>
                <div>
                  <p className="text-sm font-bold text-amber-800">Perhatian</p>
                  <p className="text-xs text-amber-700 mt-0.5 leading-relaxed">
                    Sesi lama akan di-invalidasi. Warga harus login ulang dengan nomor baru.
                  </p>
                </div>
              </div>

              {/* Resident select */}
              <div>
                <label className="block text-sm font-semibold text-text-primary mb-2">Warga</label>
                <select
                  value={selectedResident}
                  onChange={e => setSelectedResident(e.target.value)}
                  className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-primary
                    shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)] cursor-pointer
                    focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                    focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                    transition-all duration-200"
                >
                  <option value="">Pilih warga</option>
                  {residents.map(r => (
                    <option key={r.id} value={r.id}>{r.display_name} ({r.phone})</option>
                  ))}
                </select>
              </div>

              {/* New phone */}
              <div>
                <label className="block text-sm font-semibold text-text-primary mb-2">Nomor HP Baru</label>
                <input
                  type="tel"
                  value={newPhone}
                  onChange={e => setNewPhone(e.target.value)}
                  placeholder="+628xxxxxxxxxx"
                  className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-primary
                    placeholder:text-text-tertiary/70
                    shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                    focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                    focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                    transition-all duration-200"
                />
              </div>

              {/* Submit */}
              <button
                onClick={handleTransfer}
                disabled={transferring || !selectedResident || !newPhone.trim()}
                className="w-full inline-flex items-center justify-center gap-2 px-5 py-2.5 bg-error text-white text-sm font-semibold rounded-xl
                  shadow-[0_4px_14px_rgba(239,68,68,0.35)] hover:shadow-[0_6px_20px_rgba(239,68,68,0.45)]
                  hover:-translate-y-[1px] active:scale-[0.98] active:translate-y-0
                  disabled:opacity-50 disabled:cursor-not-allowed disabled:hover:translate-y-0
                  transition-all duration-200 cursor-pointer"
              >
                {transferring ? (
                  <>
                    <ArrowPathIcon className="w-4 h-4 animate-spin" />
                    Memproses...
                  </>
                ) : (
                  <>
                    <ArrowsRightLeftIcon className="w-4 h-4" />
                    Transfer Nomor
                  </>
                )}
              </button>
            </div>
          </div>

          {/* Tips */}
          <div className="bg-white rounded-2xl border border-border shadow-card p-5 space-y-3">
            <p className="text-xs font-semibold text-text-tertiary uppercase tracking-wider">Tips</p>
            <div className="space-y-2.5">
              <div className="flex items-start gap-2.5">
                <div className="w-1.5 h-1.5 rounded-full bg-primary mt-1.5 shrink-0" />
                <p className="text-xs text-text-secondary leading-relaxed">Pastikan nomor baru valid dan aktif sebelum transfer.</p>
              </div>
              <div className="flex items-start gap-2.5">
                <div className="w-1.5 h-1.5 rounded-full bg-primary mt-1.5 shrink-0" />
                <p className="text-xs text-text-secondary leading-relaxed">Warga akan menerima notifikasi setelah nomor diperbarui.</p>
              </div>
              <div className="flex items-start gap-2.5">
                <div className="w-1.5 h-1.5 rounded-full bg-primary mt-1.5 shrink-0" />
                <p className="text-xs text-text-secondary leading-relaxed">Riwayat transfer tidak dapat dihapus.</p>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
