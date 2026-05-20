'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';

type Step = 1 | 2 | 3;

export default function NewTenantPage() {
  const router = useRouter();
  const [step, setStep] = useState<Step>(1);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [result, setResult] = useState<{ name: string; inviteCode: string } | null>(null);

  const [form, setForm] = useState({
    name: '',
    communityType: 'cluster' as 'cluster' | 'apartment' | 'kampung',
    adminPhone: '',
    adminName: '',
  });

  async function handleCreate() {
    setLoading(true);
    setError('');

    const supabase = createClient();
    const inviteCode = Math.random().toString(36).substring(2, 8).toUpperCase();

    // Default terminology by type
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
        name: form.name,
        community_type: form.communityType,
        invite_code: inviteCode,
        branding: { primary_color: '#0D9488' },
        terminology: terminology[form.communityType],
        structural_hierarchy: hierarchy[form.communityType],
        active_module_ids: ['papan_warga', 'pengumuman', 'iuran'],
        settings: { require_admin_approval: true },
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
    ];
    await supabase.from('role_definitions').insert(defaultRoles);

    // Create admin user account if phone provided
    if (form.adminPhone.trim()) {
      try {
        const adminEmail = `${form.adminPhone.replace(/[^0-9]/g, '')}@tetangga.app`;
        const { data: authData } = await supabase.auth.signUp({
          email: adminEmail,
          password: 'tetangga123', // Default password, admin should change
          options: { data: { phone: form.adminPhone, tenant_id: tenant.id } },
        });

        if (authData.user) {
          // Create profile
          await supabase.from('profiles').insert({
            id: authData.user.id,
            tenant_id: tenant.id,
            display_name: form.adminName || 'Admin',
            phone: form.adminPhone.trim(),
            unit_label: 'Admin',
            unit_data: {},
            status: 'active',
          });

          // Assign super_admin role
          await supabase.from('user_roles').insert({
            user_id: authData.user.id,
            tenant_id: tenant.id,
            role_name: 'super_admin',
          });
        }
      } catch {
        // Non-critical: tenant is created, admin can register manually
      }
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
    await supabase.from('papan_warga_tags').insert(tags);

    setResult({ name: form.name, inviteCode });
    setLoading(false);
    setStep(3);
  }

  return (
    <div className="max-w-lg">
      <h1 className="text-2xl font-bold text-[#111827]">Buat Tenant Baru</h1>
      <p className="text-sm text-[#6B7280] mt-1">Wizard pembuatan komunitas baru</p>

      {/* Step indicator */}
      <div className="flex items-center gap-2 mt-6 mb-6">
        {[1, 2, 3].map(s => (
          <div key={s} className={`flex items-center gap-2 ${s <= step ? 'text-primary' : 'text-[#9CA3AF]'}`}>
            <div className={`w-7 h-7 rounded-full flex items-center justify-center text-xs font-bold ${s <= step ? 'bg-primary text-white' : 'bg-[#F3F4F6] text-[#9CA3AF]'}`}>{s}</div>
            {s < 3 && <div className={`w-8 h-0.5 ${s < step ? 'bg-primary' : 'bg-[#E5E7EB]'}`} />}
          </div>
        ))}
      </div>

      {/* Step 1: Community info */}
      {step === 1 && (
        <div className="bg-white rounded-card border border-[#E5E7EB] p-5 space-y-4">
          <h2 className="text-base font-semibold text-[#111827]">Informasi Komunitas</h2>
          <div>
            <label className="block text-sm font-medium text-[#374151] mb-1.5">Nama Komunitas</label>
            <input type="text" value={form.name} onChange={e => setForm({...form, name: e.target.value})} placeholder="Cluster Harmoni Indah" className="w-full px-3 py-2.5 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]" />
          </div>
          <div>
            <label className="block text-sm font-medium text-[#374151] mb-1.5">Tipe Komunitas</label>
            <div className="grid grid-cols-3 gap-2">
              {(['cluster', 'apartment', 'kampung'] as const).map(t => (
                <button key={t} type="button" onClick={() => setForm({...form, communityType: t})} className={`px-3 py-2.5 text-sm font-medium rounded-btn border transition-colors ${form.communityType === t ? 'bg-primary text-white border-primary' : 'border-[#E5E7EB] text-[#6B7280] hover:bg-[#F3F4F6]'}`}>
                  {t === 'cluster' ? 'Cluster' : t === 'apartment' ? 'Apartemen' : 'Kampung'}
                </button>
              ))}
            </div>
          </div>
          <button onClick={() => { if (form.name.trim()) setStep(2); }} className="px-6 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark">
            Lanjut
          </button>
        </div>
      )}

      {/* Step 2: Admin info */}
      {step === 2 && (
        <div className="bg-white rounded-card border border-[#E5E7EB] p-5 space-y-4">
          <h2 className="text-base font-semibold text-[#111827]">Admin Pertama</h2>
          <div>
            <label className="block text-sm font-medium text-[#374151] mb-1.5">Nama Admin</label>
            <input type="text" value={form.adminName} onChange={e => setForm({...form, adminName: e.target.value})} placeholder="Pak RT" className="w-full px-3 py-2.5 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]" />
          </div>
          <div>
            <label className="block text-sm font-medium text-[#374151] mb-1.5">No. Telepon Admin</label>
            <input type="tel" value={form.adminPhone} onChange={e => setForm({...form, adminPhone: e.target.value})} placeholder="+628xxxxxxxxxx" className="w-full px-3 py-2.5 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]" />
          </div>
          {error && <p className="text-sm text-error">{error}</p>}
          <div className="flex gap-3">
            <button onClick={() => setStep(1)} className="px-4 py-2.5 border border-[#E5E7EB] text-sm text-[#374151] rounded-btn hover:bg-[#F3F4F6]">Kembali</button>
            <button onClick={handleCreate} disabled={loading} className="px-6 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark disabled:opacity-50">
              {loading ? 'Membuat...' : 'Buat Tenant'}
            </button>
          </div>
        </div>
      )}

      {/* Step 3: Success */}
      {step === 3 && result && (
        <div className="bg-white rounded-card border border-[#E5E7EB] p-5 space-y-4 text-center">
          <div className="text-4xl">🎉</div>
          <h2 className="text-base font-semibold text-[#111827]">Tenant Berhasil Dibuat!</h2>
          <p className="text-sm text-[#6B7280]">{result.name}</p>
          <div className="bg-primary/10 rounded-btn p-4">
            <p className="text-xs text-[#6B7280] mb-1">Kode Undangan</p>
            <code className="text-2xl font-mono font-bold text-primary">{result.inviteCode}</code>
          </div>
          <p className="text-xs text-[#9CA3AF]">Bagikan kode ini ke admin pertama untuk bergabung</p>
          <button onClick={() => router.push('/platform/tenants')} className="px-6 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark">
            Kembali ke Daftar
          </button>
        </div>
      )}
    </div>
  );
}
