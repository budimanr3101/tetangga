'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import { swalSuccess, swalError, swalConfirm, swalToast } from '@/lib/swal';

interface TenantSettings {
  id: string;
  name: string;
  community_type: string;
  invite_code: string;
  branding: { primary_color?: string; logo_url?: string };
  terminology: Record<string, string>;
  settings: { require_admin_approval?: boolean };
}

export default function SettingsPage() {
  const [tenant, setTenant] = useState<TenantSettings | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [form, setForm] = useState({
    name: '',
    primaryColor: '#0D9488',
    requireApproval: true,
  });
  const tenantId = useTenantId();

  useEffect(() => { if (tenantId) load(); }, [tenantId]);

  async function load() {
    if (!tenantId) return;
    const supabase = createClient();

    const { data } = await supabase.from('tenants').select('*').eq('id', tenantId).single();
    if (data) {
      const t = data as unknown as TenantSettings;
      setTenant(t);
      setForm({
        name: t.name,
        primaryColor: t.branding?.primary_color ?? '#0D9488',
        requireApproval: t.settings?.require_admin_approval ?? true,
      });
    }
    setLoading(false);
  }

  async function handleSave() {
    if (!tenant) return;
    setSaving(true);

    const supabase = createClient();
    const { data: updated, error } = await supabase
      .from('tenants')
      .update({
        name: form.name,
        branding: { ...tenant.branding, primary_color: form.primaryColor },
        settings: { ...tenant.settings, require_admin_approval: form.requireApproval },
        updated_at: new Date().toISOString(),
      })
      .eq('id', tenant.id)
      .select('name')
      .single();

    setSaving(false);

    if (error) {
      await swalError('Gagal menyimpan', error.message);
    } else if (!updated) {
      await swalError('Gagal menyimpan', 'Tidak ada data yang berubah. Kemungkinan akses ditolak oleh RLS.');
    } else {
      setTenant({ ...tenant, name: form.name, branding: { ...tenant.branding, primary_color: form.primaryColor }, settings: { ...tenant.settings, require_admin_approval: form.requireApproval } });
      await swalSuccess('Pengaturan disimpan', 'Perubahan komunitas berhasil diterapkan.');
    }
  }

  async function regenerateInviteCode() {
    if (!tenant) return;
    const ok = await swalConfirm({
      title: 'Regenerate kode undangan?',
      text: 'Kode lama tidak akan berfungsi lagi setelah diganti.',
      confirmText: 'Regenerate',
      destructive: true,
    });
    if (!ok) return;

    const supabase = createClient();
    const newCode = Math.random().toString(36).substring(2, 8).toUpperCase();

    const { error } = await supabase
      .from('tenants')
      .update({ invite_code: newCode })
      .eq('id', tenant.id);

    if (error) {
      await swalError('Gagal regenerate', error.message);
      return;
    }

    setTenant({ ...tenant, invite_code: newCode });
    swalToast('Kode undangan diperbarui');
  }

  if (!tenantId && !loading) {
    return <NoTenantSelected />;
  }

  if (loading) {
    return (
      <div>
        <p className="eyebrow">Konfigurasi</p>
        <h1 className="text-2xl font-semibold text-text-primary tracking-tight mt-1">Pengaturan</h1>
        <p className="text-sm text-text-secondary mt-0.5">Memuat...</p>
      </div>
    );
  }

  return (
    <div className="space-y-6 animate-fade-in max-w-2xl">
      <div>
        <p className="eyebrow">Konfigurasi</p>
        <h1 className="text-2xl font-semibold text-text-primary tracking-tight mt-1">Pengaturan</h1>
        <p className="text-sm text-text-secondary mt-0.5">Atur identitas dan preferensi komunitas</p>
      </div>

      {/* General settings */}
      <div className="card-surface p-5 space-y-4">
        <h2 className="text-base font-semibold text-text-primary">Umum</h2>
        <div>
          <label className="block text-sm font-medium text-text-primary mb-1.5">Nama Komunitas</label>
          <input type="text" value={form.name} onChange={e => setForm({...form, name: e.target.value})} className="w-full px-3.5 py-2.5 border border-border rounded-btn text-sm text-text-primary focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary transition-colors duration-150" />
        </div>
        <div>
          <label className="block text-sm font-medium text-text-primary mb-1.5">Tipe Komunitas</label>
          <p className="text-sm text-text-secondary bg-surface-sunken border border-border-light px-3.5 py-2.5 rounded-btn capitalize">{tenant?.community_type ?? '-'}</p>
        </div>
        <label className="flex items-center gap-3 cursor-pointer select-none">
          <input
            type="checkbox"
            checked={form.requireApproval}
            onChange={e => setForm({...form, requireApproval: e.target.checked})}
            className="w-4 h-4 text-primary rounded border-border focus:ring-primary/40 cursor-pointer"
          />
          <span className="text-sm text-text-secondary">Wajib persetujuan admin untuk warga baru</span>
        </label>
      </div>

      {/* Branding */}
      <div className="card-surface p-5 space-y-4">
        <h2 className="text-base font-semibold text-text-primary">Branding</h2>
        <div className="flex flex-wrap items-end gap-6">
          <div>
            <label className="block text-sm font-medium text-text-primary mb-1.5">Warna Utama</label>
            <div className="flex items-center gap-2">
              <input
                type="color"
                value={form.primaryColor}
                onChange={e => setForm({...form, primaryColor: e.target.value})}
                className="w-10 h-10 rounded-btn border border-border cursor-pointer"
              />
              <span className="text-sm text-text-secondary font-mono tabular-nums">{form.primaryColor}</span>
            </div>
          </div>
          <div className="flex-1 min-w-[160px]">
            <p className="text-sm font-medium text-text-primary mb-1.5">Preview</p>
            <div className="flex gap-2">
              <div className="h-9 w-16 rounded-btn border border-black/5" style={{ backgroundColor: form.primaryColor }} />
              <div className="h-9 px-4 rounded-btn text-white text-sm font-medium flex items-center" style={{ backgroundColor: form.primaryColor }}>Tombol</div>
            </div>
          </div>
        </div>
      </div>

      {/* Invite code */}
      <div className="card-surface p-5 space-y-3">
        <h2 className="text-base font-semibold text-text-primary">Kode Undangan</h2>
        <div className="flex items-center gap-3">
          <code className="text-lg font-mono font-bold tracking-wider text-primary-700 bg-primary-50 border border-primary-100 px-4 py-2 rounded-btn">
            {tenant?.invite_code ?? '-'}
          </code>
          <button onClick={regenerateInviteCode} className="text-sm font-medium text-primary hover:text-primary-dark hover:underline cursor-pointer">
            Regenerate
          </button>
        </div>
        <p className="text-xs text-text-tertiary">Bagikan kode ini ke warga baru untuk bergabung ke komunitas</p>
      </div>

      <button onClick={handleSave} disabled={saving} className="px-6 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark active:scale-[0.98] transition-all duration-150 disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer">
        {saving ? 'Menyimpan...' : 'Simpan Pengaturan'}
      </button>
    </div>
  );
}
