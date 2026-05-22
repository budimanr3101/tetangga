'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';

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
  const [message, setMessage] = useState('');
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
    setMessage('');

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

    if (error) {
      setMessage(`Gagal menyimpan: ${error.message}`);
    } else if (!updated) {
      setMessage('Gagal: tidak ada data yang berubah. Kemungkinan akses ditolak oleh RLS.');
    } else {
      setTenant({ ...tenant, name: form.name, branding: { ...tenant.branding, primary_color: form.primaryColor }, settings: { ...tenant.settings, require_admin_approval: form.requireApproval } });
      setMessage('Pengaturan berhasil disimpan');
    }
    setSaving(false);
  }

  async function regenerateInviteCode() {
    if (!tenant) return;
    if (!confirm('Regenerate kode undangan? Kode lama tidak akan berfungsi lagi.')) return;

    const supabase = createClient();
    const newCode = Math.random().toString(36).substring(2, 8).toUpperCase();

    const { error } = await supabase
      .from('tenants')
      .update({ invite_code: newCode })
      .eq('id', tenant.id);

    if (!error) {
      setTenant({ ...tenant, invite_code: newCode });
      setMessage('Kode undangan berhasil di-regenerate');
    }
  }

  if (!tenantId && !loading) {
    return <NoTenantSelected />;
  }

  if (loading) {
    return <div><h1 className="text-2xl font-bold text-[#111827]">Pengaturan</h1><p className="text-sm text-[#6B7280] mt-1">Memuat...</p></div>;
  }

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-xl font-bold text-slate-900">Pengaturan</h1>
        <p className="text-sm text-slate-500 mt-1">Konfigurasi komunitas</p>
      </div>

      {/* General settings */}
      <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-5 space-y-4">
        <h2 className="text-base font-semibold text-[#111827]">Umum</h2>
        <div>
          <label className="block text-sm font-medium text-[#374151] mb-1.5">Nama Komunitas</label>
          <input type="text" value={form.name} onChange={e => setForm({...form, name: e.target.value})} className="w-full px-3 py-2.5 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary" />
        </div>
        <div>
          <label className="block text-sm font-medium text-[#374151] mb-1.5">Tipe Komunitas</label>
          <p className="text-sm text-[#6B7280] bg-[#F3F4F6] px-3 py-2 rounded-btn">{tenant?.community_type ?? '-'}</p>
        </div>
        <div className="flex items-center gap-3">
          <input
            type="checkbox"
            checked={form.requireApproval}
            onChange={e => setForm({...form, requireApproval: e.target.checked})}
            className="w-4 h-4 text-primary rounded border-[#E5E7EB] focus:ring-primary"
          />
          <label className="text-sm text-[#374151]">Wajib persetujuan admin untuk warga baru</label>
        </div>
      </div>

      {/* Branding */}
      <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-5 space-y-4">
        <h2 className="text-base font-semibold text-[#111827]">Branding</h2>
        <div className="flex items-center gap-4">
          <div>
            <label className="block text-sm font-medium text-[#374151] mb-1.5">Warna Utama</label>
            <div className="flex items-center gap-2">
              <input
                type="color"
                value={form.primaryColor}
                onChange={e => setForm({...form, primaryColor: e.target.value})}
                className="w-10 h-10 rounded-btn border border-[#E5E7EB] cursor-pointer"
              />
              <span className="text-sm text-[#6B7280]">{form.primaryColor}</span>
            </div>
          </div>
          <div className="flex-1">
            <p className="text-sm font-medium text-[#374151] mb-1.5">Preview</p>
            <div className="flex gap-2">
              <div className="h-8 w-20 rounded-btn" style={{ backgroundColor: form.primaryColor }} />
              <div className="h-8 px-4 rounded-btn text-white text-sm flex items-center" style={{ backgroundColor: form.primaryColor }}>Button</div>
            </div>
          </div>
        </div>
      </div>

      {/* Invite code */}
      <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-5 space-y-4">
        <h2 className="text-base font-semibold text-[#111827]">Kode Undangan</h2>
        <div className="flex items-center gap-3">
          <code className="text-lg font-mono font-bold text-primary bg-primary/10 px-4 py-2 rounded-btn">
            {tenant?.invite_code ?? '-'}
          </code>
          <button onClick={regenerateInviteCode} className="text-sm text-primary hover:underline">
            Regenerate
          </button>
        </div>
        <p className="text-xs text-[#9CA3AF]">Bagikan kode ini ke warga baru untuk bergabung ke komunitas</p>
      </div>

      {message && (
        <p className={`text-sm ${message.startsWith('Gagal') ? 'text-error' : 'text-success'}`}>{message}</p>
      )}

      <button onClick={handleSave} disabled={saving} className="px-6 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark disabled:opacity-50">
        {saving ? 'Menyimpan...' : 'Simpan Pengaturan'}
      </button>
    </div>
  );
}
