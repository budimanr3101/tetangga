'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { getActiveTenantId, setActiveTenantId } from '@/lib/tenant-context';
import { syncTenantClaims } from '@/lib/tenant-claims';
import {
  MagnifyingGlassIcon,
  CheckCircleIcon,
  ArrowPathIcon,
  BuildingOfficeIcon,
  ArrowRightIcon,
} from '@heroicons/react/24/outline';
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

const TYPE_META: Record<string, { icon: string; color: string; bg: string; ring: string }> = {
  cluster: { icon: '🏘️', color: 'text-blue-600', bg: 'bg-blue-50', ring: 'ring-blue-200' },
  apartment: { icon: '🏢', color: 'text-indigo-600', bg: 'bg-indigo-50', ring: 'ring-indigo-200' },
  kampung: { icon: '🏡', color: 'text-emerald-600', bg: 'bg-emerald-50', ring: 'ring-emerald-200' },
};

function avatarColor(seed: string) {
  const colors = [
    { bg: 'bg-primary-50', text: 'text-primary', ring: 'ring-primary-200' },
    { bg: 'bg-blue-50', text: 'text-blue-600', ring: 'ring-blue-200' },
    { bg: 'bg-emerald-50', text: 'text-emerald-600', ring: 'ring-emerald-200' },
    { bg: 'bg-amber-50', text: 'text-amber-600', ring: 'ring-amber-200' },
    { bg: 'bg-rose-50', text: 'text-rose-600', ring: 'ring-rose-200' },
    { bg: 'bg-indigo-50', text: 'text-indigo-600', ring: 'ring-indigo-200' },
  ];
  let h = 0;
  for (const c of seed) h = (h * 31 + c.charCodeAt(0)) % colors.length;
  return colors[h];
}

export default function SwitchTenantPage() {
  const [tenants, setTenants] = useState<TenantItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [switching, setSwitching] = useState<string | null>(null);
  const [currentTenantId, setCurrentTenantId] = useState<string | null>(null);
  const [search, setSearch] = useState('');

  // Confirm dialog state
  const [confirmOpen, setConfirmOpen] = useState(false);
  const [confirmTarget, setConfirmTarget] = useState<TenantItem | null>(null);

  useEffect(() => { load(); }, []);

  async function load() {
    const supabase = createClient();
    const storedTenantId = getActiveTenantId();

    if (storedTenantId) {
      setCurrentTenantId(storedTenantId);
    } else {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) return;
      const { data: profile } = await supabase.from('profiles').select('tenant_id').eq('id', user.id).single();
      setCurrentTenantId(profile?.tenant_id ?? null);
    }

    const { data } = await supabase.from('tenants').select('id, name, community_type, invite_code, settings').order('name');
    const activeTenants = (data ?? []).filter((t: any) => !t.settings?.deactivated_at);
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
    setActiveTenantId(confirmTarget.id);

    // Update and refresh JWT claims so RLS get_tenant_id() returns the switched tenant.
    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (user) {
      try {
        await syncTenantClaims(supabase, confirmTarget.id, user);
      } catch (error) {
        console.error('Failed to switch tenant claims:', error);
        setSwitching(null);
        return;
      }
    }

    window.location.href = '/';
  }

  const filtered = search
    ? tenants.filter(t => t.name.toLowerCase().includes(search.toLowerCase()) || t.invite_code.toLowerCase().includes(search.toLowerCase()))
    : tenants;

  if (loading) {
    return (
      <div className="space-y-5 animate-fade-in">
        <div>
          <div className="h-3 w-28 bg-surface-variant rounded mb-2" />
          <div className="h-7 w-48 bg-surface-variant rounded" />
          <div className="h-3 w-64 bg-surface-variant rounded mt-2" />
        </div>
        <div className="max-w-md">
          <div className="h-10 bg-surface-variant rounded-xl" />
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          {[1, 2, 3, 4].map(i => (
            <div key={i} className="h-20 bg-white rounded-xl border border-border animate-pulse-soft" />
          ))}
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div>
        <p className="eyebrow">Platform</p>
        <h1 className="text-2xl font-bold text-text-primary tracking-tight mt-1">Pilih Komunitas</h1>
        <p className="text-sm text-text-secondary mt-0.5">Pilih komunitas yang ingin dikelola. Semua data akan berubah sesuai tenant yang dipilih.</p>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-3 gap-3">
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
            <BuildingOfficeIcon className="w-5 h-5 text-primary" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{tenants.length}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Total Komunitas</p>
          </div>
        </div>
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-blue-50 flex items-center justify-center ring-1 ring-blue-200">
            <CheckCircleIcon className="w-5 h-5 text-blue-600" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{tenants.filter(t => t.community_type === 'cluster').length}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Cluster</p>
          </div>
        </div>
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-emerald-50 flex items-center justify-center ring-1 ring-emerald-200">
            <BuildingOfficeIcon className="w-5 h-5 text-emerald-600" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{tenants.filter(t => ['apartment', 'kampung'].includes(t.community_type)).length}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Lainnya</p>
          </div>
        </div>
      </div>

      {/* Search */}
      <div className="relative max-w-md">
        <MagnifyingGlassIcon className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-text-tertiary" />
        <input
          type="text"
          placeholder="Cari nama komunitas atau kode..."
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 pl-10 pr-4 py-2.5 text-sm text-text-primary
            placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
            focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
            focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
            transition-all duration-200"
        />
      </div>

      {/* Tenant Grid */}
      <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
        {filtered.length === 0 ? (
          <div className="col-span-full bg-white rounded-xl border border-border shadow-card p-10 text-center">
            <div className="w-14 h-14 rounded-full bg-surface-variant mx-auto mb-4 flex items-center justify-center">
              <BuildingOfficeIcon className="w-7 h-7 text-text-tertiary" />
            </div>
            <p className="text-sm font-medium text-text-secondary">{search ? 'Komunitas tidak ditemukan' : 'Belum ada komunitas'}</p>
            <p className="text-xs text-text-tertiary mt-1">{search ? 'Coba kata kunci lain' : 'Hubungi platform admin'}</p>
          </div>
        ) : (
          filtered.map(t => {
            const isCurrent = t.id === currentTenantId;
            const isSwitching = switching === t.id;
            const av = avatarColor(t.id);
            const typeMeta = TYPE_META[t.community_type] ?? TYPE_META.cluster;
            const initial = t.name.charAt(0).toUpperCase();

            return (
              <button
                key={t.id}
                onClick={() => handleSwitch(t.id)}
                disabled={isCurrent || switching !== null}
                className={`group text-left rounded-xl border p-4 flex items-center gap-4 transition-all duration-200 cursor-pointer
                  ${isCurrent
                    ? 'bg-primary-50/50 border-primary shadow-[0_0_0_3px_rgba(13,148,136,0.08)]'
                    : 'bg-white border-border shadow-card hover:shadow-card-hover hover:border-border-strong hover:-translate-y-0.5'
                  } ${switching !== null && !isSwitching ? 'opacity-50 pointer-events-none' : ''}`}
              >
                {/* Avatar */}
                <div className={`w-11 h-11 rounded-xl ${isCurrent ? 'bg-primary' : av.bg} flex items-center justify-center shrink-0 ring-1 ${isCurrent ? 'ring-primary' : av.ring} ${isCurrent ? '' : 'group-hover:scale-105'} transition-transform duration-300`}>
                  {isCurrent ? (
                    <CheckCircleIcon className="w-5 h-5 text-white" />
                  ) : (
                    <span className={`text-sm font-bold ${isCurrent ? 'text-white' : av.text}`}>{initial}</span>
                  )}
                </div>

                {/* Info */}
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="text-sm font-bold text-text-primary truncate">{t.name}</span>
                    {isCurrent && (
                      <span className="inline-flex items-center gap-1 text-[10px] font-bold text-primary bg-primary-50 border border-primary-200 px-1.5 py-0.5 rounded-md">
                        <CheckCircleIcon className="w-2.5 h-2.5" />
                        AKTIF
                      </span>
                    )}
                  </div>
                  <div className="flex items-center gap-2 mt-1.5">
                    <span className="text-[11px] font-medium text-text-tertiary bg-surface-variant px-1.5 py-0.5 rounded-md border border-border">
                      {TYPE_LABELS[t.community_type] ?? t.community_type}
                    </span>
                    <span className="text-[11px] font-medium text-text-tertiary bg-slate-50 border border-border px-1.5 py-0.5 rounded-md font-mono">
                      {t.invite_code}
                    </span>
                  </div>
                </div>

                {/* Right */}
                <div className="shrink-0">
                  {isSwitching ? (
                    <ArrowPathIcon className="w-5 h-5 text-primary animate-spin" />
                  ) : (
                    <ArrowRightIcon className={`w-5 h-5 transition-all duration-200 ${isCurrent ? 'text-primary' : 'text-text-tertiary group-hover:text-primary group-hover:translate-x-0.5'}`} />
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
