'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';
import { PlusIcon, XMarkIcon } from '@heroicons/react/24/outline';

type Step = 1 | 2 | 3 | 4;

interface AdminEntry {
  name: string;
  email: string;
  phone: string;
}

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

  const [admins, setAdmins] = useState<AdminEntry[]>([
    { name: '', email: '', phone: '' },
  ]);

  const allModules = [
    { id: 'papan_warga', name: 'Papan Warga', desc: 'Forum diskusi komunitas' },
    { id: 'pengumuman', name: 'Pengumuman', desc: 'Pengumuman resmi dari admin' },
    { id: 'iuran', name: 'Iuran', desc: 'Manajemen keuangan & pembayaran' },
    { id: 'marketplace', name: 'Marketplace', desc: 'Jual beli antar warga' },
    { id: 'laporan_darurat', name: 'Laporan Darurat', desc: 'Pelaporan kejadian darurat' },
  ];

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

    // Create tenant
    const { data: tenant, error: tenantErr } = await supabase
      .from('tenants')
      .insert({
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
      })
      .select('id')
      .single();

    if (tenantErr || !tenant) {
      setError(`Gagal membuat tenant: ${tenantErr?.message ?? 'Unknown error'}`);
      setLoading(false);
      return;
    }

    // Seed default roles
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

    // Seed default tags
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

    // Create admin accounts
    let adminsCreated = 0;
    const errors: string[] = [];
    for (const admin of admins) {
      if (!admin.email.trim() || !admin.name.trim()) continue;

      try {
        // Use create-user Edge Function which sets email_confirm: true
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

        if (fnError) {
          console.error('create-user error:', fnError);
          errors.push(`${admin.email}: ${fnError.message}`);
        } else if (fnData?.success) {
          adminsCreated++;
        } else {
          console.error('create-user response:', fnData);
          errors.push(`${admin.email}: ${fnData?.error ?? 'Unknown error'}`);
        }
      } catch (e) {
        console.error('create-user exception:', e);
        errors.push(`${admin.email}: ${e instanceof Error ? e.message : 'Unknown'}`);
      }
    }

    if (errors.length > 0) {
      console.warn('Admin creation errors:', errors);
    }

    setResult({ name: form.name, inviteCode, adminsCreated });
    setLoading(false);
    setStep(4);
  }

  const stepLabels = ['Profil', 'Admin', 'Konfigurasi', 'Selesai'];

  return (
    <div>
      <div className="mb-8">
        <h1 className="text-xl font-bold text-slate-900">Buat Tenant Baru</h1>
        <p className="text-sm text-slate-500 mt-1">Onboard komunitas baru ke platform</p>
      </div>

      {/* Step indicator */}
      <div className="flex items-center mb-8">
        {stepLabels.map((label, i) => (
          <div key={i} className="flex items-center flex-1">
            <div className="flex flex-col items-center flex-1">
              <div className={`w-8 h-8 rounded-full flex items-center justify-center text-xs font-bold ${
                i + 1 <= step ? 'bg-teal-500 text-white' : 'bg-slate-100 text-slate-400'
              }`}>
                {i + 1 <= step - 1 ? '✓' : i + 1}
              </div>
              <span className={`text-[10px] mt-1 ${i + 1 <= step ? 'text-teal-600 font-medium' : 'text-slate-400'}`}>{label}</span>
            </div>
            {i < stepLabels.length - 1 && (
              <div className={`h-0.5 flex-1 mx-1 ${i + 1 < step ? 'bg-teal-500' : 'bg-slate-100'}`} />
            )}
          </div>
        ))}
      </div>

      {/* Step 1: Profile */}
      {step === 1 && (
        <div className="bg-white rounded-xl border border-slate-200 shadow-sm p-6 space-y-5">
          <h2 className="text-base font-semibold text-slate-900">Profil Komunitas</h2>

          <div>
            <label className="block text-sm font-medium text-slate-700 mb-1.5">Nama Komunitas *</label>
            <input type="text" value={form.name} onChange={e => setForm({...form, name: e.target.value})} placeholder="Cluster Harmoni Indah" className="w-full px-3 py-2.5 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500 placeholder:text-slate-400" />
          </div>

          <div>
            <label className="block text-sm font-medium text-slate-700 mb-1.5">Tipe Komunitas *</label>
            <div className="grid grid-cols-3 gap-3">
              {(['cluster', 'apartment', 'kampung'] as const).map(t => (
                <button key={t} type="button" onClick={() => setForm({...form, communityType: t})} className={`px-4 py-3 text-sm font-medium rounded-lg border transition-all ${form.communityType === t ? 'bg-teal-50 text-teal-700 border-teal-300' : 'border-slate-200 text-slate-600 hover:bg-slate-50'}`}>
                  {t === 'cluster' ? '🏘️ Cluster' : t === 'apartment' ? '🏢 Apartemen' : '🏡 Kampung'}
                </button>
              ))}
            </div>
          </div>

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-slate-700 mb-1.5">Alamat</label>
              <input type="text" value={form.address} onChange={e => setForm({...form, address: e.target.value})} placeholder="Jl. Raya Harmoni No. 1" className="w-full px-3 py-2.5 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500 placeholder:text-slate-400" />
            </div>
            <div>
              <label className="block text-sm font-medium text-slate-700 mb-1.5">Kota</label>
              <input type="text" value={form.city} onChange={e => setForm({...form, city: e.target.value})} placeholder="Jakarta Selatan" className="w-full px-3 py-2.5 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500 placeholder:text-slate-400" />
            </div>
          </div>

          <div className="pt-2">
            <button onClick={() => setStep(2)} disabled={!canProceedStep1()} className="px-6 py-2.5 bg-teal-500 text-white text-sm font-medium rounded-lg hover:bg-teal-600 disabled:opacity-40 disabled:cursor-not-allowed transition-colors">
              Lanjut →
            </button>
          </div>
        </div>
      )}

      {/* Step 2: Admins */}
      {step === 2 && (
        <div className="bg-white rounded-xl border border-slate-200 shadow-sm p-6 space-y-5">
          <div className="flex items-center justify-between">
            <div>
              <h2 className="text-base font-semibold text-slate-900">Admin Komunitas</h2>
              <p className="text-xs text-slate-500 mt-0.5">Tambahkan satu atau lebih admin. Password default: tetangga123</p>
            </div>
            <button onClick={addAdmin} className="flex items-center gap-1 px-3 py-1.5 text-xs font-medium text-teal-700 bg-teal-50 rounded-lg hover:bg-teal-100 border border-teal-200">
              <PlusIcon className="w-3.5 h-3.5" /> Tambah
            </button>
          </div>

          <div className="space-y-4">
            {admins.map((admin, i) => (
              <div key={i} className="relative p-4 border border-slate-100 rounded-lg bg-slate-50/50">
                {admins.length > 1 && (
                  <button onClick={() => removeAdmin(i)} className="absolute top-3 right-3 p-1 text-slate-400 hover:text-red-500 rounded hover:bg-red-50">
                    <XMarkIcon className="w-4 h-4" />
                  </button>
                )}
                <div className="text-[10px] font-bold text-slate-400 uppercase tracking-wider mb-3">Admin {i + 1}</div>
                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                  <div>
                    <label className="block text-xs font-medium text-slate-600 mb-1">Nama *</label>
                    <input type="text" value={admin.name} onChange={e => updateAdmin(i, 'name', e.target.value)} placeholder="Pak RT" className="w-full px-3 py-2 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500 placeholder:text-slate-400" />
                  </div>
                  <div>
                    <label className="block text-xs font-medium text-slate-600 mb-1">Email *</label>
                    <input type="email" value={admin.email} onChange={e => updateAdmin(i, 'email', e.target.value)} placeholder="admin@email.com" className="w-full px-3 py-2 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500 placeholder:text-slate-400" />
                  </div>
                  <div>
                    <label className="block text-xs font-medium text-slate-600 mb-1">Telepon</label>
                    <input type="tel" value={admin.phone} onChange={e => updateAdmin(i, 'phone', e.target.value)} placeholder="08123456789" className="w-full px-3 py-2 border border-slate-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500 placeholder:text-slate-400" />
                  </div>
                </div>
              </div>
            ))}
          </div>

          <div className="flex gap-3 pt-2">
            <button onClick={() => setStep(1)} className="px-5 py-2.5 border border-slate-200 text-sm text-slate-600 rounded-lg hover:bg-slate-50">← Kembali</button>
            <button onClick={() => setStep(3)} disabled={!canProceedStep2()} className="px-6 py-2.5 bg-teal-500 text-white text-sm font-medium rounded-lg hover:bg-teal-600 disabled:opacity-40 disabled:cursor-not-allowed transition-colors">
              Lanjut →
            </button>
          </div>
        </div>
      )}

      {/* Step 3: Configuration */}
      {step === 3 && (
        <div className="bg-white rounded-xl border border-slate-200 shadow-sm p-6 space-y-5">
          <h2 className="text-base font-semibold text-slate-900">Konfigurasi</h2>

          <div>
            <label className="block text-sm font-medium text-slate-700 mb-2">Modul Aktif</label>
            <div className="space-y-2">
              {allModules.map(mod => (
                <label key={mod.id} className={`flex items-center gap-3 p-3 rounded-lg border cursor-pointer transition-colors ${form.activeModules.includes(mod.id) ? 'border-teal-200 bg-teal-50/50' : 'border-slate-100 hover:bg-slate-50'}`}>
                  <input
                    type="checkbox"
                    checked={form.activeModules.includes(mod.id)}
                    onChange={() => toggleModule(mod.id)}
                    className="w-4 h-4 text-teal-500 rounded border-slate-300 focus:ring-teal-500"
                  />
                  <div>
                    <span className="text-sm font-medium text-slate-900">{mod.name}</span>
                    <p className="text-xs text-slate-500">{mod.desc}</p>
                  </div>
                </label>
              ))}
            </div>
          </div>

          <div className="flex items-center gap-3 p-3 rounded-lg border border-slate-100">
            <input
              type="checkbox"
              checked={form.requireApproval}
              onChange={e => setForm({...form, requireApproval: e.target.checked})}
              className="w-4 h-4 text-teal-500 rounded border-slate-300 focus:ring-teal-500"
            />
            <div>
              <span className="text-sm font-medium text-slate-900">Wajib persetujuan admin</span>
              <p className="text-xs text-slate-500">Warga baru harus di-approve sebelum bisa akses</p>
            </div>
          </div>

          {error && <p className="text-sm text-red-600">{error}</p>}

          <div className="flex gap-3 pt-2">
            <button onClick={() => setStep(2)} className="px-5 py-2.5 border border-slate-200 text-sm text-slate-600 rounded-lg hover:bg-slate-50">← Kembali</button>
            <button onClick={handleCreate} disabled={loading} className="px-6 py-2.5 bg-teal-500 text-white text-sm font-medium rounded-lg hover:bg-teal-600 disabled:opacity-50 transition-colors">
              {loading ? 'Membuat...' : 'Buat Tenant'}
            </button>
          </div>
        </div>
      )}

      {/* Step 4: Success */}
      {step === 4 && result && (
        <div className="bg-white rounded-xl border border-slate-200 shadow-sm p-8 text-center space-y-5">
          <div className="w-16 h-16 bg-teal-50 rounded-full flex items-center justify-center mx-auto">
            <svg className="w-8 h-8 text-teal-500" fill="none" viewBox="0 0 24 24" strokeWidth={2} stroke="currentColor"><path strokeLinecap="round" strokeLinejoin="round" d="M9 12.75L11.25 15 15 9.75M21 12a9 9 0 11-18 0 9 9 0 0118 0z" /></svg>
          </div>
          <div>
            <h2 className="text-lg font-bold text-slate-900">Tenant Berhasil Dibuat!</h2>
            <p className="text-sm text-slate-500 mt-1">{result.name}</p>
          </div>

          <div className="bg-slate-50 rounded-lg p-4 space-y-3">
            <div>
              <p className="text-xs text-slate-500">Kode Undangan</p>
              <code className="text-2xl font-mono font-bold text-teal-600">{result.inviteCode}</code>
            </div>
            <div>
              <p className="text-xs text-slate-500">Admin Terdaftar</p>
              <p className="text-sm font-medium text-slate-900">{result.adminsCreated} akun dibuat (password: tetangga123)</p>
            </div>
          </div>

          <p className="text-xs text-slate-400">Bagikan kode undangan ke warga untuk bergabung. Admin bisa login dengan email yang didaftarkan.</p>

          <button onClick={() => router.push('/platform/tenants')} className="px-6 py-2.5 bg-teal-500 text-white text-sm font-medium rounded-lg hover:bg-teal-600">
            Kembali ke Daftar Tenant
          </button>
        </div>
      )}
    </div>
  );
}
