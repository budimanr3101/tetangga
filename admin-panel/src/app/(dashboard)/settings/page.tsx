'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import { swalSuccess, swalError, swalConfirm, swalToast } from '@/lib/swal';
import {
  Cog6ToothIcon,
  SwatchIcon,
  QrCodeIcon,
  UsersIcon,
  DocumentCheckIcon,
  ArrowPathIcon,
  CheckIcon,
  ClipboardDocumentIcon,
  LightBulbIcon,
  EyeIcon,
  CalendarDaysIcon,
  ShieldCheckIcon,
} from '@heroicons/react/24/outline';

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
  const [copied, setCopied] = useState(false);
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

  function copyInviteCode(code: string) {
    navigator.clipboard.writeText(code);
    setCopied(true);
    setTimeout(() => setCopied(false), 2000);
    swalToast('Kode disalin ke clipboard');
  }

  if (!tenantId && !loading) return <NoTenantSelected />;

  if (loading) {
    return (
      <div className="space-y-5 animate-fade-in">
        <div>
          <div className="h-3 w-24 bg-surface-variant rounded mb-2" />
          <div className="h-7 w-40 bg-surface-variant rounded" />
          <div className="h-3 w-56 bg-surface-variant rounded mt-2" />
        </div>
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-5">
          <div className="lg:col-span-2 space-y-4">
            <div className="h-48 bg-white rounded-xl border border-border animate-pulse-soft" />
            <div className="h-48 bg-white rounded-xl border border-border animate-pulse-soft" />
          </div>
          <div className="space-y-4">
            <div className="h-48 bg-white rounded-xl border border-border animate-pulse-soft" />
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
        <p className="eyebrow">Konfigurasi</p>
        <h1 className="text-2xl font-bold text-text-primary tracking-tight mt-1">Pengaturan</h1>
        <p className="text-sm text-text-secondary mt-0.5">Atur identitas dan preferensi komunitas</p>
      </div>

      {/* Two-column layout */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-5">
        {/* Left: Settings Form */}
        <div className="lg:col-span-2 space-y-5">

          {/* General */}
          <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
            <div className="px-6 py-4 border-b border-border-light bg-slate-50/60 flex items-center gap-3">
              <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
                <Cog6ToothIcon className="w-5 h-5 text-primary" />
              </div>
              <div>
                <h2 className="text-base font-bold text-text-primary tracking-tight">Umum</h2>
                <p className="text-xs text-text-tertiary mt-0.5">Nama, tipe, dan preferensi verifikasi</p>
              </div>
            </div>
            <div className="p-6 space-y-5">
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                  <label className="block text-sm font-semibold text-text-primary mb-2">Nama Komunitas</label>
                  <input
                    type="text"
                    value={form.name}
                    onChange={(e) => setForm({ ...form, name: e.target.value })}
                    className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-primary
                      shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                      focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                      focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                      transition-all duration-200"
                  />
                </div>
                <div>
                  <label className="block text-sm font-semibold text-text-primary mb-2">Tipe Komunitas</label>
                  <div className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-secondary capitalize">
                    {tenant?.community_type ?? '-'}
                  </div>
                  <p className="text-xs text-text-tertiary mt-1.5">Tipe tidak dapat diubah setelah pembuatan</p>
                </div>
              </div>

              <div className="flex items-center justify-between p-4 bg-slate-50/60 border border-border rounded-xl">
                <div className="flex items-center gap-3">
                  <div className="w-9 h-9 rounded-lg bg-white border border-border flex items-center justify-center shadow-sm">
                    <ShieldCheckIcon className="w-4 h-4 text-primary" />
                  </div>
                  <div>
                    <p className="text-sm font-semibold text-text-primary">Persetujuan Admin</p>
                    <p className="text-xs text-text-tertiary">Warga baru harus disetujui admin sebelum aktif</p>
                  </div>
                </div>
                <label className="relative inline-flex items-center cursor-pointer shrink-0">
                  <input
                    type="checkbox"
                    className="sr-only peer"
                    checked={form.requireApproval}
                    onChange={(e) => setForm({ ...form, requireApproval: e.target.checked })}
                  />
                  <div className="w-11 h-6 bg-slate-300 peer-focus:outline-none peer-focus:ring-2 peer-focus:ring-primary/20 rounded-full peer
                    border border-slate-400 shadow-inner
                    peer-checked:border-primary peer-checked:bg-primary peer-checked:shadow-[0_0_8px_rgba(13,148,136,0.3)]
                    peer-checked:after:translate-x-full peer-checked:after:border-white peer-checked:after:shadow-md
                    after:content-[''] after:absolute after:top-[2px] after:left-[2px]
                    after:bg-white after:border after:border-slate-300 after:rounded-full after:h-5 after:w-5
                    after:shadow-sm after:transition-all after:duration-200" />
                </label>
              </div>
            </div>
          </div>

          {/* Branding */}
          <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
            <div className="px-6 py-4 border-b border-border-light bg-slate-50/60 flex items-center gap-3">
              <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
                <SwatchIcon className="w-5 h-5 text-primary" />
              </div>
              <div>
                <h2 className="text-base font-bold text-text-primary tracking-tight">Branding</h2>
                <p className="text-xs text-text-tertiary mt-0.5">Warna dan identitas visual komunitas</p>
              </div>
            </div>
            <div className="p-6 space-y-5">
              <div className="flex flex-wrap items-end gap-6">
                <div>
                  <label className="block text-sm font-semibold text-text-primary mb-2">Warna Utama</label>
                  <div className="flex items-center gap-2.5">
                    <div className="relative w-12 h-12 rounded-xl border border-border overflow-hidden shadow-sm">
                      <input
                        type="color"
                        value={form.primaryColor}
                        onChange={(e) => setForm({ ...form, primaryColor: e.target.value })}
                        className="absolute -top-2 -left-2 w-20 h-20 cursor-pointer p-0 border-0"
                      />
                    </div>
                    <span className="text-sm text-text-secondary font-mono tabular-nums bg-slate-50 border border-border px-2.5 py-1 rounded-lg">
                      {form.primaryColor}
                    </span>
                  </div>
                </div>
                <div className="flex-1 min-w-[180px]">
                  <p className="text-sm font-semibold text-text-primary mb-2">Preview</p>
                  <div className="flex items-center gap-3">
                    <div className="w-14 h-8 rounded-lg border border-black/5 shadow-sm" style={{ backgroundColor: form.primaryColor }} />
                    <button
                      type="button"
                      className="px-4 py-1.5 rounded-lg text-sm font-semibold text-white flex items-center shadow-sm"
                      style={{ backgroundColor: form.primaryColor }}
                    >
                      Tombol
                    </button>
                  </div>
                </div>
              </div>
            </div>
          </div>

          {/* Invite Code */}
          <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
            <div className="px-6 py-4 border-b border-border-light bg-slate-50/60 flex items-center gap-3">
              <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
                <QrCodeIcon className="w-5 h-5 text-primary" />
              </div>
              <div>
                <h2 className="text-base font-bold text-text-primary tracking-tight">Kode Undangan</h2>
                <p className="text-xs text-text-tertiary mt-0.5">Bagikan ke warga baru untuk bergabung</p>
              </div>
            </div>
            <div className="p-6 space-y-4">
              <div className="flex items-center gap-3">
                <div className="flex-1 flex items-center justify-center py-4 bg-primary-50 rounded-xl border border-primary-200">
                  <code className="text-2xl font-mono font-bold tracking-[0.2em] text-primary">
                    {tenant?.invite_code ?? '-'}
                  </code>
                </div>
              </div>
              <div className="flex items-center gap-2.5">
                <button
                  onClick={() => copyInviteCode(tenant?.invite_code ?? '')}
                  className="inline-flex items-center gap-2 px-4 py-2.5 bg-white text-text-secondary border border-border rounded-xl text-sm font-semibold
                    hover:bg-slate-50 hover:border-border-strong transition-all duration-150 cursor-pointer active:scale-[0.98]"
                >
                  {copied ? <CheckIcon className="w-4 h-4 text-emerald-600" /> : <ClipboardDocumentIcon className="w-4 h-4" />}
                  {copied ? 'Tersalin' : 'Salin Kode'}
                </button>
                <button
                  onClick={regenerateInviteCode}
                  className="inline-flex items-center gap-2 px-4 py-2.5 bg-white text-error border border-border rounded-xl text-sm font-semibold
                    hover:bg-red-50 hover:border-red-200 transition-all duration-150 cursor-pointer active:scale-[0.98]"
                >
                  <ArrowPathIcon className="w-4 h-4" />
                  Regenerate
                </button>
              </div>
              <p className="text-xs text-text-tertiary leading-relaxed">
                Warga baru dapat bergabung ke komunitas dengan memasukkan kode ini saat registrasi.
              </p>
            </div>
          </div>

          {/* Save */}
          <div className="flex items-center gap-3 pt-1">
            <button
              onClick={handleSave}
              disabled={saving}
              className="inline-flex items-center gap-2 px-6 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
                shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
                hover:-translate-y-[1px] active:scale-[0.98] active:translate-y-0
                disabled:opacity-60 disabled:cursor-not-allowed disabled:hover:translate-y-0
                transition-all duration-200 cursor-pointer"
            >
              {saving ? (
                <>
                  <ArrowPathIcon className="w-4 h-4 animate-spin" />
                  Menyimpan...
                </>
              ) : (
                <>
                  <CheckIcon className="w-4 h-4" />
                  Simpan Pengaturan
                </>
              )}
            </button>
          </div>
        </div>

        {/* Right: Sidebar */}
        <div className="space-y-5">
          {/* Community Preview */}
          <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
            <div className="px-5 py-4 border-b border-border-light bg-slate-50/60">
              <h3 className="text-sm font-bold text-text-primary tracking-tight">Preview Komunitas</h3>
            </div>
            <div className="p-5 space-y-4">
              <div className="flex items-center gap-3">
                <div className="w-12 h-12 rounded-xl flex items-center justify-center text-xl font-bold text-white shadow-sm" style={{ backgroundColor: form.primaryColor }}>
                  {form.name.charAt(0).toUpperCase()}
                </div>
                <div className="min-w-0">
                  <p className="text-sm font-bold text-text-primary truncate">{form.name || 'Nama Komunitas'}</p>
                  <p className="text-xs text-text-tertiary capitalize">{tenant?.community_type ?? '-'}</p>
                </div>
              </div>
              <div className="h-px bg-border-light" />
              <div className="space-y-2.5">
                <p className="text-xs font-semibold text-text-tertiary uppercase tracking-wider">Warna</p>
                <div className="flex items-center gap-2">
                  <div className="w-8 h-8 rounded-lg shadow-sm border border-black/5" style={{ backgroundColor: form.primaryColor }} />
                  <span className="text-xs font-mono text-text-secondary">{form.primaryColor}</span>
                </div>
                <div className="flex gap-2">
                  <button
                    type="button"
                    className="px-3 py-1 rounded-md text-xs font-bold text-white"
                    style={{ backgroundColor: form.primaryColor }}
                  >
                    Primary
                  </button>
                  <span className="px-3 py-1 rounded-md text-xs font-bold bg-slate-100 text-text-secondary border border-border">
                    Gray
                  </span>
                </div>
              </div>
            </div>
          </div>

          {/* Stats Mini */}
          <div className="bg-white rounded-2xl border border-border shadow-card p-5 space-y-3">
            <p className="text-xs font-semibold text-text-tertiary uppercase tracking-wider">Komunitas</p>
            <div className="flex items-center gap-3">
              <div className="w-8 h-8 rounded-lg bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
                <UsersIcon className="w-4 h-4 text-primary" />
              </div>
              <div>
                <p className="text-sm font-bold text-text-primary">{tenant?.name ?? '-'}</p>
                <p className="text-[11px] text-text-tertiary">{tenant?.id.slice(0, 8)}...</p>
              </div>
            </div>
            <div className="flex items-center gap-3">
              <div className="w-8 h-8 rounded-lg bg-blue-50 flex items-center justify-center ring-1 ring-blue-200">
                <CalendarDaysIcon className="w-4 h-4 text-blue-600" />
              </div>
              <div>
                <p className="text-sm font-bold text-text-primary">{tenant?.community_type ? tenant.community_type.charAt(0).toUpperCase() + tenant.community_type.slice(1) : '-'}</p>
                <p className="text-[11px] text-text-tertiary">Tipe Komunitas</p>
              </div>
            </div>
            <div className="flex items-center gap-3">
              <div className={`w-8 h-8 rounded-lg flex items-center justify-center ring-1 ${form.requireApproval ? 'bg-emerald-50 ring-emerald-200' : 'bg-surface-sunken ring-border'}`}>
                <DocumentCheckIcon className={`w-4 h-4 ${form.requireApproval ? 'text-emerald-600' : 'text-text-tertiary'}`} />
              </div>
              <div>
                <p className="text-sm font-bold text-text-primary">{form.requireApproval ? 'Aktif' : 'Nonaktif'}</p>
                <p className="text-[11px] text-text-tertiary">Persetujuan Admin</p>
              </div>
            </div>
          </div>

          {/* Tips */}
          <div className="bg-amber-50 border border-amber-100 rounded-xl p-4 flex items-start gap-3">
            <div className="w-8 h-8 rounded-lg bg-white/80 flex items-center justify-center shrink-0">
              <LightBulbIcon className="w-4 h-4 text-amber-600" />
            </div>
            <div>
              <p className="text-sm font-bold text-amber-800">Tips Branding</p>
              <p className="text-xs text-amber-700 mt-0.5 leading-relaxed">
                Warna utama akan muncul di seluruh aplikasi. Pilih warna yang mencerminkan identitas komunitas Anda.
              </p>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
