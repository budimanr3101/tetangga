'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';
import { MagnifyingGlassIcon, CheckCircleIcon } from '@heroicons/react/24/outline';
import { ConfirmDialog } from '@/components/confirm-dialog';

interface TenantItem {
  id: string;
  name: string;
  community_type: string;
  invite_code: string;
}

const TYPE_LABELS: Record<string, string> = {
  cluster: 'Cluster',
  apartment: 'Apartemen',
  kampung: 'Kampung',
};

export default function SwitchTenantPage() {
  const router = useRouter();
  const [tenants, setTenants] = useState<TenantItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [switching, setSwitching] = useState<string | null>(null);
  const [currentTenantId, setCurrentTenantId] = useState<string | null>(null);
  const [search, setSearch] = useState('');

  useEffect(() => { load(); }, []);

  async function load() {
    const supabase = createClient();

    // Get current active tenant from localStorage
    const { getActiveTenantId } = await import('@/lib/tenant-context');
    const storedTenantId = getActiveTenantId();

    if (storedTenantId) {
      setCurrentTenantId(storedTenantId);
    } else {
      // Fallback: get from profile
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;

      const { data: profile } = await supabase
        .from('profiles')
        .select('tenant_id')
        .eq('id', user.id)
        .single();

      setCurrentTenantId(profile?.tenant_id ?? null);
    }

    // Load all tenants — filter out deactivated ones
    const { data } = await supabase
      .from('tenants')
      .select('id, name, community_type, invite_code, settings')
      .order('name');

    // Filter out deactivated tenants (settings.deactivated_at is set)
    const activeTenants = (data ?? []).filter(
      (t: any) => !t.settings?.deactivated_at
    );

    setTenants(activeTenants as TenantItem[]);
    setLoading(false);
  }

  async function handleSwitch(tenantId: string) {
    if (tenantId === currentTenantId) return;

    const tenant = tenants.find(t => t.id === tenantId);
    setConfirmTarget(tenant ?? null);
    setConfirmOpen(true);
  }

  async function confirmSwitch() {
    if (!confirmTarget) return;

    setSwitching(confirmTarget.id);
    setConfirmOpen(false);

    // Store in localStorage only — don't touch the database
    const { setActiveTenantId } = await import('@/lib/tenant-context');
    setActiveTenantId(confirmTarget.id);

    // Reload page to reflect new tenant data
    window.location.href = '/';
  }

  // Confirm dialog state
  const [confirmOpen, setConfirmOpen] = useState(false);
  const [confirmTarget, setConfirmTarget] = useState<TenantItem | null>(null);

  const filtered = search
    ? tenants.filter(t =>
        t.name.toLowerCase().includes(search.toLowerCase()) ||
        t.invite_code.toLowerCase().includes(search.toLowerCase())
      )
    : tenants;

  if (loading) {
    return (
      <div>
        <h1 className="text-xl font-semibold text-slate-900">Switch Tenant</h1>
        <p className="text-sm text-slate-500 mt-1">Memuat...</p>
      </div>
    );
  }

  return (
    <div>
      <div className="mb-6">
        <h1 className="text-xl font-semibold text-slate-900">Switch Tenant</h1>
        <p className="text-sm text-slate-500 mt-1">
          Pilih komunitas yang ingin dikelola. Semua data akan berubah sesuai tenant yang dipilih.
        </p>
      </div>

      {/* Search */}
      <div className="relative mb-4">
        <MagnifyingGlassIcon className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400" />
        <input
          type="text"
          placeholder="Cari nama komunitas atau kode..."
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          className="w-full pl-9 pr-3 py-2.5 border border-slate-200 rounded-lg text-sm text-slate-900
            focus:outline-none focus:ring-2 focus:ring-teal-500/20 focus:border-teal-500
            placeholder:text-slate-400"
        />
      </div>

      {/* Tenant list */}
      <div className="space-y-2">
        {filtered.length === 0 ? (
          <div className="text-center py-8 text-sm text-slate-400">
            {search ? 'Tidak ditemukan' : 'Belum ada tenant'}
          </div>
        ) : (
          filtered.map(t => {
            const isCurrent = t.id === currentTenantId;
            const isSwitching = switching === t.id;

            return (
              <button
                key={t.id}
                onClick={() => handleSwitch(t.id)}
                disabled={isCurrent || switching !== null}
                className={`w-full flex items-center gap-4 p-4 rounded-xl border text-left transition-all ${
                  isCurrent
                    ? 'border-teal-200 bg-teal-50/50'
                    : 'border-slate-200 bg-white hover:border-teal-300 hover:shadow-sm'
                } ${switching !== null && !isSwitching ? 'opacity-50' : ''}`}
              >
                {/* Avatar */}
                <div className={`w-10 h-10 rounded-lg flex items-center justify-center flex-shrink-0 ${
                  isCurrent ? 'bg-teal-500 text-white' : 'bg-slate-100 text-slate-600'
                }`}>
                  <span className="text-sm font-bold">{t.name.charAt(0).toUpperCase()}</span>
                </div>
                {/* Info */}
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="text-sm font-semibold text-slate-900 truncate">{t.name}</span>
                    {isCurrent && (
                      <span className="text-[10px] font-bold text-teal-700 bg-teal-100 px-1.5 py-0.5 rounded">AKTIF</span>
                    )}
                  </div>
                  <div className="flex items-center gap-2 mt-0.5">
                    <span className="text-xs text-slate-400">{TYPE_LABELS[t.community_type] ?? t.community_type}</span>
                    <span className="text-xs text-slate-300">·</span>
                    <code className="text-[10px] text-slate-400 bg-slate-50 px-1 rounded">{t.invite_code}</code>
                  </div>
                </div>
                {/* Status */}
                <div className="flex-shrink-0">
                  {isCurrent && (
                    <CheckCircleIcon className="w-5 h-5 text-teal-500" />
                  )}
                  {isSwitching && (
                    <svg className="w-5 h-5 text-teal-500 animate-spin" fill="none" viewBox="0 0 24 24">
                      <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" />
                      <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z" />
                    </svg>
                  )}
                </div>
              </button>
            );
          })
        )}
      </div>

      {/* Confirm Switch Dialog */}
      <ConfirmDialog
        open={confirmOpen}
        onClose={() => { setConfirmOpen(false); setConfirmTarget(null); }}
        onConfirm={confirmSwitch}
        title="Pindah Komunitas"
        message={`Pindah ke "${confirmTarget?.name ?? ''}"? Semua data yang ditampilkan akan berubah sesuai komunitas yang dipilih.`}
        confirmLabel="Pindah"
        variant="primary"
        loading={switching !== null}
      />
    </div>
  );
}
