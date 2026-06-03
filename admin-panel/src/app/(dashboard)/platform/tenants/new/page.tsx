'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';
import {
  PlusIcon,
  XMarkIcon,
  BuildingOfficeIcon,
  HomeModernIcon,
  HomeIcon,
  UsersIcon,
  ClipboardDocumentListIcon,
  MegaphoneIcon,
  BanknotesIcon,
  ShoppingBagIcon,
  BellAlertIcon,
  ShieldCheckIcon,
  CheckIcon,
  ArrowLeftIcon,
  ArrowRightIcon,
  ArrowPathIcon,
  QrCodeIcon,
  UserGroupIcon,
} from '@heroicons/react/24/outline';

type Step = 1 | 2 | 3 | 4;

interface AdminEntry {
  name: string;
  email: string;
  phone: string;
}

const STEP_META: { label: string; icon: React.ComponentType<{ className?: string }> }[] = [
  { label: 'Profil', icon: BuildingOfficeIcon },
  { label: 'Admin', icon: UsersIcon },
  { label: 'Konfigurasi', icon: ClipboardDocumentListIcon },
  { label: 'Selesai', icon: CheckIcon },
];

const COMMUNITY_TYPES = [
  { value: 'cluster' as const, label: 'Cluster', desc: 'Perumahan blok & nomor', icon: HomeModernIcon, color: 'blue' },
  { value: 'apartment' as const, label: 'Apartemen', desc: 'Tower, lantai & unit', icon: BuildingOfficeIcon, color: 'indigo' },
  { value: 'kampung' as const, label: 'Kampung', desc: 'RT & nomor rumah', icon: HomeIcon, color: 'emerald' },
];

const ALL_MODULES = [
  { id: 'papan_warga', name: 'Papan Warga', desc: 'Forum diskusi komunitas', icon: MegaphoneIcon, color: 'blue' },
  { id: 'pengumuman', name: 'Pengumuman', desc: 'Pengumuman resmi dari admin', icon: ClipboardDocumentListIcon, color: 'amber' },
  { id: 'iuran', name: 'Iuran', desc: 'Manajemen keuangan & pembayaran', icon: BanknotesIcon, color: 'emerald' },
  { id: 'marketplace', name: 'Marketplace', desc: 'Jual beli antar warga', icon: ShoppingBagIcon, color: 'indigo' },
  { id: 'laporan_darurat', name: 'Laporan Darurat', desc: 'Pelaporan kejadian darurat', icon: BellAlertIcon, color: 'rose' },
];

const COLOR_MAP: Record<string, { bg: string; border: string; text: string; ring: string; icon: string }> = {
  blue: { bg: 'bg-blue-50', border: 'border-blue-200', text: 'text-blue-600', ring: 'ring-blue-200', icon: 'text-blue-600' },
  indigo: { bg: 'bg-indigo-50', border: 'border-indigo-200', text: 'text-indigo-600', ring: 'ring-indigo-200', icon: 'text-indigo-600' },
  emerald: { bg: 'bg-emerald-50', border: 'border-emerald-200', text: 'text-emerald-600', ring: 'ring-emerald-200', icon: 'text-emerald-600' },
  amber: { bg: 'bg-amber-50', border: 'border-amber-200', text: 'text-amber-600', ring: 'ring-amber-200', icon: 'text-amber-600' },
  rose: { bg: 'bg-rose-50', border: 'border-rose-200', text: 'text-rose-600', ring: 'ring-rose-200', icon: 'text-rose-600' },
};

export default function NewTenantPage() {
  const router = useRouter();
  const [step, setStep] = useState<Step>(1);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [result, setResult] = useState<{ name: string; inviteCode: string; adminsCreated: number } | null>(null);

  const [form, setForm] = useState({
    name: '',
    communityType: 'cluster' as 'cluster' | 'apartment' | 'kampung',
    address: '',
    city: '',
    requireApproval: true,
    activeModules: ['papan_warga', 'pengumuman', 'iuran'] as string[],
  });

  const [admins, setAdmins] = useState<AdminEntry[]>([{ name: '', email: '', phone: '' }]);

  function addAdmin() {
    setAdmins([...admins, { name: '', email: '', phone: '' }]);
  }

  function removeAdmin(index: number) {
    if (admins.length <= 1) return;
    setAdmins(admins.filter((_, i) => i !== index));
  }

  function updateAdmin(index: number, field: keyof AdminEntry, value: string) {
    const updated = [...admins];
    updated[index] = { ...updated[index], [field]: value };
    setAdmins(updated);
  }

  function toggleModule(moduleId: string) {
    setForm(prev => ({
      ...prev,
      activeModules: prev.activeModules.includes(moduleId)
        ? prev.activeModules.filter(id => id !== moduleId)
        : [...prev.activeModules, moduleId],
    }));
  }

  function canProceedStep1() {
    return form.name.trim().length > 0;
  }

  function canProceedStep2() {
    return admins.some(a => a.name.trim() && a.email.trim());
  }

  async function handleCreate() {
    setLoading(true);
    setError('');

    const supabase = createClient();
    const inviteCode = Math.random().toString(36).substring(2, 8).toUpperCase();

    const terminology: Record<string, Record<string, string>> = {
      cluster: { unit: 'Blok/No', zone: 'Cluster' },
      apartment: { unit: 'Tower/Lantai/Unit', zone: 'Tower' },
      kampung: { unit: 'RT/No', zone: 'RW' },
    };

    const hierarchy: Record<string, string[]> = {
      cluster: ['blok', 'nomor'],
      apartment: ['tower', 'lantai', 'unit'],
      kampung: ['rt', 'nomor'],
    };

    const { data: tenant, error: tenantErr } = await supabase.from('tenants').insert({
      name: form.name.trim(),
      community_type: form.communityType,
      invite_code: inviteCode,
      branding: { primary_color: '#0D9488' },
      terminology: terminology[form.communityType],
      structural_hierarchy: hierarchy[form.communityType],
      active_module_ids: form.activeModules,
      settings: {
        require_admin_approval: form.requireApproval,
        address: form.address.trim(),
        city: form.city.trim(),
      },
    }).select('id').single();

    if (tenantErr || !tenant) {
      setError(`Gagal membuat tenant: ${tenantErr?.message ?? 'Unknown error'}`);
      setLoading(false);
      return;
    }

    const defaultRoles = [
      { tenant_id: tenant.id, role_name: 'super_admin', display_name: 'Super Admin', permissions: ['*'], is_system: true },
      { tenant_id: tenant.id, role_name: 'admin', display_name: 'Admin', permissions: ['manage_residents', 'manage_content', 'manage_payments'], is_system: true },
      { tenant_id: tenant.id, role_name: 'resident', display_name: 'Warga', permissions: ['create_post', 'create_comment'], is_system: true },
      { tenant_id: tenant.id, role_name: 'security', display_name: 'Security', permissions: ['manage_reports'], is_system: true },
    ];
    const { error: rolesErr } = await supabase.from('role_definitions').insert(defaultRoles);
    if (rolesErr) {
      setError(`Tenant dibuat, tapi gagal seed role: ${rolesErr.message}`);
      setLoading(false);
      return;
    }

    const tagDefaults: Record<string, string[]> = {
      cluster: ['info', 'jual-beli', 'kehilangan', 'diskusi', 'keamanan'],
      apartment: ['info', 'jual-beli', 'kehilangan', 'diskusi', 'fasilitas', 'parkir'],
      kampung: ['info', 'jual-beli', 'kehilangan', 'diskusi', 'gotong-royong'],
    };

    const tags = (tagDefaults[form.communityType] ?? []).map((name, i) => ({
      tenant_id: tenant.id,
      name,
      display_name: name.charAt(0).toUpperCase() + name.slice(1).replace('-', ' '),
      sort_order: i,
      is_active: true,
    }));
    const { error: tagsErr } = await supabase.from('papan_warga_tags').insert(tags);
    if (tagsErr) {
      setError(`Tenant & role dibuat, tapi gagal seed tag: ${tagsErr.message}`);
      setLoading(false);
      return;
    }

    let adminsCreated = 0;
    const errors: string[] = [];
    for (const admin of admins) {
      if (!admin.email.trim() || !admin.name.trim()) continue;
      try {
        const { data: fnData, error: fnError } = await supabase.functions.invoke('create-user', {
          body: {
            email: admin.email.trim(),
            password: 'tetangga123',
            tenant_id: tenant.id,
            display_name: admin.name.trim(),
            phone: admin.phone.trim() || '-',
            unit_label: 'Admin',
            role: 'admin',
          },
        });
        if (fnError) { errors.push(`${admin.email}: ${fnError.message}`); }
        else if (fnData?.success) { adminsCreated++; }
        else { errors.push(`${admin.email}: ${fnData?.error ?? 'Unknown error'}`); }
      } catch (e) {
        errors.push(`${admin.email}: ${e instanceof Error ? e.message : 'Unknown'}`);
      }
    }
    if (errors.length > 0) console.warn('Admin creation errors:', errors);

    setResult({ name: form.name, inviteCode, adminsCreated });
    setLoading(false);
    setStep(4);
  }

  function StepIndicator() {
    return (
      <div className="flex items-center mb-8">
        {STEP_META.map((meta, i) => {
          const stepNum = (i + 1) as Step;
          const isCompleted = stepNum < step;
          const isCurrent = stepNum === step;
          const Icon = meta.icon;

          return (
            <div key={i} className="flex items-center flex-1">
              <div className="flex flex-col items-center flex-1">
                <div className={`w-10 h-10 rounded-xl flex items-center justify-center transition-all duration-300 ${
                  isCompleted
                    ? 'bg-primary text-white shadow-[0_0_12px_rgba(13,148,136,0.3)]'
                    : isCurrent
                      ? 'bg-primary text-white shadow-[0_0_12px_rgba(13,148,136,0.3)] ring-2 ring-primary/20'
                      : 'bg-surface-sunken text-text-tertiary ring-1 ring-border'
                }`}>
                  {isCompleted ? <CheckIcon className="w-5 h-5" /> : <Icon className="w-5 h-5" />}
                </div>
                <span className={`text-[11px] mt-1.5 font-semibold transition-colors ${
                  stepNum <= step ? 'text-primary' : 'text-text-tertiary'
                }`}>{meta.label}</span>
              </div>
              {i < STEP_META.length - 1 && (
                <div className={`h-0.5 flex-1 mx-2 rounded-full transition-colors duration-300 ${i + 1 < step ? 'bg-primary' : 'bg-surface-sunken'}`} />
              )}
            </div>
          );
        })}
      </div>
    );
  }

  return (
    <div className="space-y-6 animate-fade-in">
      {/* Header */}
      <div>
        <p className="eyebrow">Platform</p>
        <h1 className="text-2xl font-bold text-text-primary tracking-tight mt-1">Buat Komunitas Baru</h1>
        <p className="text-sm text-text-secondary mt-0.5">Onboard komunitas baru ke platform dalam 3 langkah</p>
      </div>

      <StepIndicator />

      {/* Step 1: Profile */}
      {step === 1 && (
        <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
          <div className="px-6 py-4 border-b border-border-light bg-slate-50/60">
            <h2 className="text-base font-bold text-text-primary tracking-tight">Profil Komunitas</h2>
            <p className="text-xs text-text-tertiary mt-0.5">Informasi dasar komunitas Anda</p>
          </div>
          <div className="p-6 space-y-5">
            <div>
              <label className="block text-sm font-semibold text-text-primary mb-2">Nama Komunitas <span className="text-error">*</span></label>
              <input
                type="text" value={form.name}
                onChange={e => setForm({ ...form, name: e.target.value })}
                placeholder="Cluster Harmoni Indah"
                className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-primary
                  placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                  focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                  focus:shadow-[0_2px_0_rgba(13,148,136,1),0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                  transition-all duration-200"
              />
            </div>

            <div>
              <label className="block text-sm font-semibold text-text-primary mb-2">Tipe Komunitas <span className="text-error">*</span></label>
              <div className="grid grid-cols-3 gap-3">
                {COMMUNITY_TYPES.map(t => {
                  const active = form.communityType === t.value;
                  const cm = COLOR_MAP[t.color];
                  const Icon = t.icon;
                  return (
                    <button
                      key={t.value}
                      type="button"
                      onClick={() => setForm({ ...form, communityType: t.value })}
                      className={`relative flex flex-col items-center gap-2 p-4 rounded-xl border text-center transition-all duration-200 cursor-pointer
                        ${active
                          ? `bg-primary-50 border-primary shadow-[0_0_0_3px_rgba(13,148,136,0.08)]`
                          : 'bg-white border-border hover:border-border-strong hover:bg-slate-50 shadow-card'
                        }`}
                    >
                      <div className={`w-10 h-10 rounded-xl ${active ? 'bg-primary' : cm.bg} flex items-center justify-center ring-1 ${active ? 'ring-primary' : cm.ring} transition-colors duration-200`}>
                        <Icon className={`w-5 h-5 ${active ? 'text-white' : cm.icon}`} />
                      </div>
                      <div>
                        <p className={`text-sm font-bold ${active ? 'text-primary' : 'text-text-primary'}`}>{t.label}</p>
                        <p className="text-[11px] text-text-tertiary mt-0.5">{t.desc}</p>
                      </div>
                      {active && (
                        <div className="absolute top-2 right-2 w-5 h-5 rounded-full bg-primary text-white flex items-center justify-center">
                          <CheckIcon className="w-3 h-3" />
                        </div>
                      )}
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="grid grid-cols-2 gap-4">
              <div>
                <label className="block text-sm font-semibold text-text-primary mb-2">Alamat</label>
                <input
                  type="text" value={form.address}
                  onChange={e => setForm({ ...form, address: e.target.value })}
                  placeholder="Jl. Raya Harmoni No. 1"
                  className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-primary
                    placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                    focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                    focus:shadow-[0_2px_0_rgba(13,148,136,1),0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                    transition-all duration-200"
                />
              </div>
              <div>
                <label className="block text-sm font-semibold text-text-primary mb-2">Kota</label>
                <input
                  type="text" value={form.city}
                  onChange={e => setForm({ ...form, city: e.target.value })}
                  placeholder="Jakarta Selatan"
                  className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-primary
                    placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                    focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                    focus:shadow-[0_2px_0_rgba(13,148,136,1),0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                    transition-all duration-200"
                />
              </div>
            </div>

            <div className="pt-1 flex justify-end">
              <button
                onClick={() => setStep(2)}
                disabled={!canProceedStep1()}
                className="inline-flex items-center gap-2 px-6 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
                  shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
                  hover:-translate-y-[1px] active:scale-[0.98]
                  disabled:opacity-40 disabled:cursor-not-allowed disabled:hover:translate-y-0
                  transition-all duration-200 cursor-pointer"
              >
                Lanjut
                <ArrowRightIcon className="w-4 h-4" />
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Step 2: Admins */}
      {step === 2 && (
        <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
          <div className="px-6 py-4 border-b border-border-light bg-slate-50/60 flex items-center justify-between">
            <div>
              <h2 className="text-base font-bold text-text-primary tracking-tight">Admin Komunitas</h2>
              <p className="text-xs text-text-tertiary mt-0.5">Password default: tetangga123</p>
            </div>
            <button
              onClick={addAdmin}
              className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold text-primary bg-primary-50 border border-primary-200 rounded-lg
                hover:bg-primary-100 transition-colors duration-150 cursor-pointer active:scale-[0.98]"
            >
              <PlusIcon className="w-3.5 h-3.5" />
              Tambah
            </button>
          </div>
          <div className="p-6 space-y-4">
            {admins.map((admin, i) => (
              <div key={i} className="relative p-4 border border-border rounded-xl bg-slate-50/50">
                {admins.length > 1 && (
                  <button
                    onClick={() => removeAdmin(i)}
                    className="absolute top-3 right-3 p-1 text-text-tertiary hover:text-error rounded-lg hover:bg-red-50 transition-colors duration-150 cursor-pointer"
                  >
                    <XMarkIcon className="w-4 h-4" />
                  </button>
                )}
                <div className="text-[11px] font-bold text-text-tertiary uppercase tracking-wider mb-3">Admin {i + 1}</div>
                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                  <div>
                    <label className="block text-xs font-semibold text-text-primary mb-1.5">Nama <span className="text-error">*</span></label>
                    <input
                      type="text" value={admin.name}
                      onChange={e => updateAdmin(i, 'name', e.target.value)}
                      placeholder="Pak RT"
                      className="w-full rounded-lg border border-slate-200/90 bg-white py-2 px-3 text-sm text-text-primary
                        placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                        focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                        transition-all duration-200"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-text-primary mb-1.5">Email <span className="text-error">*</span></label>
                    <input
                      type="email" value={admin.email}
                      onChange={e => updateAdmin(i, 'email', e.target.value)}
                      placeholder="admin@email.com"
                      className="w-full rounded-lg border border-slate-200/90 bg-white py-2 px-3 text-sm text-text-primary
                        placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                        focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                        transition-all duration-200"
                    />
                  </div>
                  <div>
                    <label className="block text-xs font-semibold text-text-primary mb-1.5">Telepon</label>
                    <input
                      type="tel" value={admin.phone}
                      onChange={e => updateAdmin(i, 'phone', e.target.value)}
                      placeholder="08123456789"
                      className="w-full rounded-lg border border-slate-200/90 bg-white py-2 px-3 text-sm text-text-primary
                        placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                        focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                        transition-all duration-200"
                    />
                  </div>
                </div>
              </div>
            ))}

            <div className="flex items-center justify-between pt-2">
              <button
                onClick={() => setStep(1)}
                className="inline-flex items-center gap-2 px-5 py-2 text-sm font-semibold text-text-secondary border border-border rounded-xl
                  hover:bg-surface-sunken cursor-pointer active:scale-[0.98] transition-all duration-150"
              >
                <ArrowLeftIcon className="w-4 h-4" />
                Kembali
              </button>
              <button
                onClick={() => setStep(3)}
                disabled={!canProceedStep2()}
                className="inline-flex items-center gap-2 px-6 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
                  shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
                  hover:-translate-y-[1px] active:scale-[0.98]
                  disabled:opacity-40 disabled:cursor-not-allowed disabled:hover:translate-y-0
                  transition-all duration-200 cursor-pointer"
              >
                Lanjut
                <ArrowRightIcon className="w-4 h-4" />
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Step 3: Configuration */}
      {step === 3 && (
        <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
          <div className="px-6 py-4 border-b border-border-light bg-slate-50/60">
            <h2 className="text-base font-bold text-text-primary tracking-tight">Konfigurasi</h2>
            <p className="text-xs text-text-tertiary mt-0.5">Pilih modul dan preferensi verifikasi</p>
          </div>
          <div className="p-6 space-y-5">
            <div>
              <label className="block text-sm font-semibold text-text-primary mb-3">Modul Aktif</label>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                {ALL_MODULES.map(mod => {
                  const active = form.activeModules.includes(mod.id);
                  const cm = COLOR_MAP[mod.color];
                  const Icon = mod.icon;
                  return (
                    <button
                      key={mod.id}
                      type="button"
                      onClick={() => toggleModule(mod.id)}
                      className={`flex items-start gap-3 p-4 rounded-xl border text-left transition-all duration-200 cursor-pointer
                        ${active
                          ? 'bg-primary-50/50 border-primary shadow-[0_0_0_3px_rgba(13,148,136,0.08)]'
                          : 'bg-white border-border hover:border-border-strong hover:bg-slate-50 shadow-card'
                        }`}
                    >
                      <div className="w-5 h-5 rounded border flex items-center justify-center shrink-0 mt-0.5 transition-colors duration-200
                        ${active ? 'bg-primary border-primary' : 'bg-white border-border'}">
                        {active && <CheckIcon className="w-3 h-3 text-white" />}
                      </div>
                      <div className={`w-10 h-10 rounded-xl flex items-center justify-center shrink-0 ring-1 ${active ? 'bg-primary ring-primary' : cm.bg + ' ' + cm.ring}`}>
                        <Icon className={`w-5 h-5 ${active ? 'text-white' : cm.icon}`} />
                      </div>
                      <div>
                        <p className={`text-sm font-bold ${active ? 'text-primary' : 'text-text-primary'}`}>{mod.name}</p>
                        <p className="text-xs text-text-tertiary mt-0.5">{mod.desc}</p>
                      </div>
                    </button>
                  );
                })}
              </div>
            </div>

            <div className="flex items-center justify-between p-4 bg-slate-50/60 border border-border rounded-xl">
              <div className="flex items-center gap-3">
                <div className="w-9 h-9 rounded-lg bg-white border border-border flex items-center justify-center shadow-sm">
                  <ShieldCheckIcon className="w-4 h-4 text-primary" />
                </div>
                <div>
                  <p className="text-sm font-bold text-text-primary">Persetujuan Admin</p>
                  <p className="text-xs text-text-tertiary">Warga baru harus disetujui admin sebelum aktif</p>
                </div>
              </div>
              <label className="relative inline-flex items-center cursor-pointer shrink-0">
                <input
                  type="checkbox"
                  className="sr-only peer"
                  checked={form.requireApproval}
                  onChange={e => setForm({ ...form, requireApproval: e.target.checked })}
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

            {error && <p className="text-sm text-error bg-red-50 border border-red-100 rounded-xl px-4 py-3">{error}</p>}

            <div className="flex items-center justify-between pt-1">
              <button
                onClick={() => setStep(2)}
                className="inline-flex items-center gap-2 px-5 py-2 text-sm font-semibold text-text-secondary border border-border rounded-xl
                  hover:bg-surface-sunken cursor-pointer active:scale-[0.98] transition-all duration-150"
              >
                <ArrowLeftIcon className="w-4 h-4" />
                Kembali
              </button>
              <button
                onClick={handleCreate}
                disabled={loading}
                className="inline-flex items-center gap-2 px-6 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
                  shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
                  hover:-translate-y-[1px] active:scale-[0.98]
                  disabled:opacity-50 disabled:cursor-not-allowed disabled:hover:translate-y-0
                  transition-all duration-200 cursor-pointer"
              >
                {loading ? <ArrowPathIcon className="w-4 h-4 animate-spin" /> : <PlusIcon className="w-4 h-4" />}
                {loading ? 'Membuat...' : 'Buat Komunitas'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Step 4: Success */}
      {step === 4 && result && (
        <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
          <div className="p-8 text-center space-y-5">
            <div className="w-16 h-16 rounded-full bg-primary-50 flex items-center justify-center mx-auto ring-1 ring-primary-200">
              <CheckIcon className="w-8 h-8 text-primary" />
            </div>
            <div>
              <h2 className="text-lg font-bold text-text-primary">Komunitas Berhasil Dibuat!</h2>
              <p className="text-sm text-text-secondary mt-1">{result.name}</p>
            </div>

            <div className="bg-slate-50/60 border border-border rounded-xl p-5 space-y-4 max-w-sm mx-auto">
              <div className="flex items-center justify-center gap-3">
                <QrCodeIcon className="w-5 h-5 text-primary" />
                <div className="text-left">
                  <p className="text-[11px] text-text-tertiary font-semibold uppercase tracking-wider">Kode Undangan</p>
                  <code className="text-2xl font-mono font-bold text-primary tracking-[0.2em]">{result.inviteCode}</code>
                </div>
              </div>
              <div className="h-px bg-border-light" />
              <div className="flex items-center justify-center gap-3">
                <UserGroupIcon className="w-5 h-5 text-blue-600" />
                <div className="text-left">
                  <p className="text-[11px] text-text-tertiary font-semibold uppercase tracking-wider">Admin Terdaftar</p>
                  <p className="text-sm font-bold text-text-primary">{result.adminsCreated} akun dibuat</p>
                  <p className="text-[11px] text-text-tertiary mt-0.5">Password default: tetangga123</p>
                </div>
              </div>
            </div>

            <p className="text-xs text-text-tertiary max-w-sm mx-auto leading-relaxed">
              Bagikan kode undangan ke warga untuk bergabung. Admin dapat login dengan email yang didaftarkan.
            </p>

            <button
              onClick={() => router.push('/platform/tenants')}
              className="inline-flex items-center gap-2 px-6 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
                shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
                hover:-translate-y-[1px] active:scale-[0.98]
                transition-all duration-200 cursor-pointer"
            >
              <ArrowLeftIcon className="w-4 h-4" />
              Kembali ke Daftar
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
