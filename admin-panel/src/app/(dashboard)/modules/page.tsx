'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import {
  PuzzlePieceIcon,
  CheckIcon,
  XMarkIcon,
  ArrowPathIcon,
  ExclamationTriangleIcon,
  ShieldCheckIcon,
  ShieldExclamationIcon,
  EyeIcon,
} from '@heroicons/react/24/outline';

interface ModuleInfo {
  module_id: string;
  display_name: string;
  description: string | null;
  version: string;
  dependencies: string[];
  isActive: boolean;
  isDefault: boolean;
}

const DEFAULT_MODULE_IDS = new Set([
  'papan_warga',
  'pengumuman',
  'iuran',
  'marketplace',
]);

function avatarColor(id: string) {
  const colors = [
    { bg: 'bg-primary-50', text: 'text-primary', ring: 'ring-primary-200' },
    { bg: 'bg-blue-50', text: 'text-blue-600', ring: 'ring-blue-200' },
    { bg: 'bg-emerald-50', text: 'text-emerald-600', ring: 'ring-emerald-200' },
    { bg: 'bg-amber-50', text: 'text-amber-600', ring: 'ring-amber-200' },
    { bg: 'bg-rose-50', text: 'text-rose-600', ring: 'ring-rose-200' },
    { bg: 'bg-indigo-50', text: 'text-indigo-600', ring: 'ring-indigo-200' },
  ];
  let h = 0;
  for (const c of id) h = (h * 31 + c.charCodeAt(0)) % colors.length;
  return colors[h];
}

export default function ModulesPage() {
  const [modules, setModules] = useState<ModuleInfo[]>([]);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const activeTenantId = useTenantId();
  const [tenantId, setTenantId] = useState<string | null>(null);
  const [originalActiveIds, setOriginalActiveIds] = useState<string[]>([]);
  const [activeModuleIds, setActiveModuleIds] = useState<string[]>([]);
  const [message, setMessage] = useState('');
  const [isPlatformAdmin, setIsPlatformAdmin] = useState(false);

  const totalActive = activeModuleIds.length;
  const totalModules = modules.length;

  const hasChanges = JSON.stringify([...activeModuleIds].sort()) !== JSON.stringify([...originalActiveIds].sort());

  useEffect(() => { if (activeTenantId) loadModules(); }, [activeTenantId]);

  async function loadModules() {
    if (!activeTenantId) return;
    const supabase = createClient();
    setTenantId(activeTenantId);

    // Check platform admin
    const { data: { user } } = await supabase.auth.getUser();
    if (user) {
      const { data: roles } = await supabase
        .from('user_roles')
        .select('role_name')
        .eq('user_id', user.id);
      const isSuper = roles?.some((r: { role_name: string }) => r.role_name === 'super_admin') ?? false;
      if (isSuper) {
        setIsPlatformAdmin(true);
      } else {
        const { data: pa } = await supabase
          .from('platform_admins')
          .select('*')
          .eq('user_id', user.id);
        setIsPlatformAdmin(!!pa && pa.length > 0);
      }
    }

    const { data: tenant } = await supabase.from('tenants').select('active_module_ids').eq('id', activeTenantId).single();
    const rawIds: string[] = tenant?.active_module_ids ?? [];
    setActiveModuleIds(rawIds);
    setOriginalActiveIds(rawIds);

    const { data: catalog } = await supabase.from('module_catalog').select('*').order('display_name');
    setModules((catalog ?? []).map((m: { module_id: string; display_name: string; description: string | null; version: string; dependencies: string[] | null }) => ({
      module_id: m.module_id,
      display_name: m.display_name,
      description: m.description,
      version: m.version,
      dependencies: m.dependencies ?? [],
      isActive: rawIds.includes(m.module_id),
      isDefault: DEFAULT_MODULE_IDS.has(m.module_id),
    })));
    setLoading(false);
  }

  function toggleModule(moduleId: string, currentlyActive: boolean) {
    if (!isPlatformAdmin) return;
    if (currentlyActive) {
      setActiveModuleIds(prev => prev.filter(id => id !== moduleId));
    } else {
      const mod = modules.find((m: { module_id: string }) => m.module_id === moduleId);
      if (mod && mod.dependencies.length > 0) {
        const missing = mod.dependencies.filter(dep => !activeModuleIds.includes(dep));
        if (missing.length > 0) {
          setMessage(`Modul ini membutuhkan: ${missing.join(', ')}. Aktifkan terlebih dahulu.`);
          return;
        }
      }
      setActiveModuleIds(prev => [...prev, moduleId]);
    }
    setMessage('');
  }

  function resetChanges() {
    if (!isPlatformAdmin) return;
    setActiveModuleIds(originalActiveIds);
    setMessage('');
  }

  async function saveChanges() {
    if (!isPlatformAdmin || !tenantId) return;
    setSaving(true); setMessage('');
    const supabase = createClient();
    const { error } = await supabase.from('tenants').update({ active_module_ids: activeModuleIds }).eq('id', tenantId);
    if (error) setMessage(`Gagal menyimpan: ${error.message}`);
    else { setOriginalActiveIds(activeModuleIds); setMessage('Perubahan modul berhasil disimpan'); }
    setSaving(false);
  }

  if (!activeTenantId && !loading) return <NoTenantSelected />;

  if (loading) {
    return (
      <div className="space-y-5 animate-fade-in">
        <div>
          <div className="h-3 w-20 bg-surface-variant rounded mb-2" />
          <div className="h-7 w-48 bg-surface-variant rounded" />
          <div className="h-3 w-64 bg-surface-variant rounded mt-2" />
        </div>
        <div className="grid grid-cols-3 gap-3">
          {[1, 2, 3].map(i => (
            <div key={i} className="bg-white rounded-xl border border-border p-5 animate-pulse-soft overflow-hidden">
              <div className="h-1 w-full bg-surface-variant rounded mb-4" />
              <div className="flex items-start justify-between">
                <div className="space-y-2">
                  <div className="h-4 bg-surface-variant rounded w-32" />
                  <div className="h-3 bg-surface-variant rounded w-48" />
                </div>
                <div className="w-10 h-10 bg-surface-variant rounded-lg" />
              </div>
            </div>
          ))}
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div>
        <p className="eyebrow">Konfigurasi</p>
        <h1 className="text-2xl font-bold text-text-primary tracking-tight mt-1">Kelola Modul</h1>
        <p className="text-sm text-text-secondary mt-0.5">Aktifkan atau nonaktifkan fitur untuk komunitas Anda</p>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 sm:grid-cols-3 gap-3">
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
            <PuzzlePieceIcon className="w-5 h-5 text-primary" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{totalModules}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Total Modul</p>
          </div>
        </div>
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-emerald-50 flex items-center justify-center ring-1 ring-emerald-200">
            <ShieldCheckIcon className="w-5 h-5 text-emerald-600" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{totalActive}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Aktif</p>
          </div>
        </div>
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-surface-sunken flex items-center justify-center ring-1 ring-border">
            <ShieldExclamationIcon className="w-5 h-5 text-text-tertiary" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{totalModules - totalActive}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Nonaktif</p>
          </div>
        </div>
      </div>

      {/* Read-only banner untuk tenant admin */}
      {!isPlatformAdmin && (
        <div className="flex items-start gap-2.5 p-3 rounded-xl border text-sm bg-sky-50 border-sky-100 text-sky-700">
          <EyeIcon className="w-4 h-4 mt-0.5 flex-shrink-0" />
          <p className="leading-relaxed">
            Anda hanya dapat <strong>melihat</strong> konfigurasi modul. Pengaturan aktif/nonaktif hanya dapat diubah oleh <strong>Platform Admin</strong>.
          </p>
        </div>
      )}
      {message && (
        <div className={`flex items-start gap-2.5 p-3 rounded-xl border text-sm transition-all duration-200 ${
          message.startsWith('Gagal')
            ? 'bg-red-50 border-red-100 text-red-700'
            : message.includes('berhasil')
            ? 'bg-emerald-50 border-emerald-100 text-emerald-700'
            : 'bg-amber-50 border-amber-100 text-amber-700'
        }`}>
          <ExclamationTriangleIcon className="w-4 h-4 mt-0.5 flex-shrink-0" />
          <p className="leading-relaxed">{message}</p>
        </div>
      )}

      {/* Default Modules */}
      <div className="space-y-2">
        <div className="flex items-center gap-2">
          <div className="h-3.5 w-0.5 rounded-full bg-primary" />
          <h2 className="text-xs font-bold text-text-secondary tracking-wide uppercase">Modul Default</h2>
        </div>
        <div className="space-y-3">
          {modules.filter(m => m.isDefault).map((mod) => {
            const isActive = activeModuleIds.includes(mod.module_id);
            const wasChanged = isActive !== originalActiveIds.includes(mod.module_id);
            const av = avatarColor(mod.module_id);
            const initial = mod.display_name.charAt(0).toUpperCase();
            return (
              <div
                key={mod.module_id}
                className={`relative bg-white rounded-xl border p-5 flex items-center gap-4 transition-all duration-200 ${
                  wasChanged
                    ? 'border-primary shadow-[0_0_0_3px_rgba(13,148,136,0.08)]'
                    : 'border-border shadow-card hover:shadow-card-hover hover:border-border-strong'
                }`}
              >
                {/* Left accent strip */}
                <div className={`absolute left-0 top-4 bottom-4 w-1 rounded-full transition-colors duration-200 ${isActive ? 'bg-primary' : 'bg-slate-200'}`} />

                {/* Avatar */}
                <div className={`w-11 h-11 rounded-xl ${av.bg} flex items-center justify-center shrink-0 ring-1 ${av.ring}`}>
                  <span className={`text-sm font-bold ${av.text}`}>{initial}</span>
                </div>

                {/* Info */}
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2 flex-wrap">
                    <h3 className="text-sm font-bold text-text-primary tracking-tight">{mod.display_name}</h3>
                    <span className="text-[10px] font-semibold text-text-tertiary bg-surface-variant px-1.5 py-0.5 rounded-md border border-border">
                      v{mod.version}
                    </span>
                    {wasChanged && (
                      <span className={`inline-flex items-center gap-1 text-[10px] font-bold px-2 py-0.5 rounded-md ${
                        isActive ? 'bg-primary-50 text-primary border border-primary-200' : 'bg-amber-50 text-amber-600 border border-amber-200'
                      }`}>
                        {isActive ? <CheckIcon className="w-2.5 h-2.5" /> : <XMarkIcon className="w-2.5 h-2.5" />}
                        {isActive ? 'Akan diaktifkan' : 'Akan dinonaktifkan'}
                      </span>
                    )}
                    {isActive && !wasChanged && (
                      <span className="inline-flex items-center gap-1 text-[10px] font-bold px-2 py-0.5 rounded-md bg-emerald-50 text-emerald-600 border border-emerald-200">
                        <ShieldCheckIcon className="w-2.5 h-2.5" />
                        Aktif
                      </span>
                    )}
                  </div>
                  {mod.description && (
                    <p className="text-xs text-text-secondary mt-1 leading-relaxed">{mod.description}</p>
                  )}
                </div>

                {/* Toggle for platform admin / padlock for tenant admin */}
                <div className="shrink-0 ml-2">
                  {isPlatformAdmin ? (
                    <label className="relative inline-flex items-center cursor-pointer">
                      <input
                        type="checkbox"
                        className="sr-only peer"
                        checked={isActive}
                        onChange={() => toggleModule(mod.module_id, isActive)}
                      />
                      <div className="w-12 h-7 bg-slate-300 peer-focus:outline-none peer-focus:ring-2 peer-focus:ring-primary/20 rounded-full peer
                        border border-slate-400 shadow-inner
                        peer-checked:border-primary peer-checked:bg-primary peer-checked:shadow-[0_0_8px_rgba(13,148,136,0.3)]
                        peer-checked:after:translate-x-full peer-checked:after:border-white peer-checked:after:shadow-md
                        after:content-[''] after:absolute after:top-[2px] after:left-[2px]
                        after:bg-white after:border after:border-slate-300 after:rounded-full after:h-6 after:w-6
                        after:shadow-sm after:transition-all after:duration-200" />
                    </label>
                  ) : (
                    <div className="w-12 h-7 bg-primary rounded-full border border-primary flex items-center justify-center shadow-[0_0_8px_rgba(13,148,136,0.3)]">
                      <ShieldCheckIcon className="w-4 h-4 text-white" />
                    </div>
                  )}
                </div>
              </div>
            );
          })}
        </div>
      </div>

      {/* Optional Modules */}
      <div className="space-y-2 mt-8">
        <div className="flex items-center gap-2">
          <div className="h-3.5 w-0.5 rounded-full bg-amber-500" />
          <h2 className="text-xs font-bold text-text-secondary tracking-wide uppercase">Modul Opsional</h2>
          {!isPlatformAdmin && (
            <span className="text-[10px] font-semibold text-text-tertiary bg-surface-sunken px-1.5 py-0.5 rounded border border-border">Lihat saja</span>
          )}
        </div>
        <div className="space-y-3">
          {modules.filter(m => !m.isDefault).length === 0 ? (
            <div className="bg-white rounded-xl border border-border shadow-card p-10 text-center">
              <div className="w-14 h-14 rounded-full bg-surface-variant mx-auto mb-4 flex items-center justify-center">
                <PuzzlePieceIcon className="w-7 h-7 text-text-tertiary" />
              </div>
              <p className="text-sm font-medium text-text-secondary">Belum ada modul opsional</p>
              <p className="text-xs text-text-tertiary mt-1">Hubungi platform admin untuk menambahkan modul</p>
            </div>
          ) : (
            modules.filter(m => !m.isDefault).map((mod) => {
              const isActive = activeModuleIds.includes(mod.module_id);
              const wasChanged = isActive !== originalActiveIds.includes(mod.module_id);
              const av = avatarColor(mod.module_id);
              const initial = mod.display_name.charAt(0).toUpperCase();

              return (
                <div
                  key={mod.module_id}
                  className={`relative bg-white rounded-xl border p-5 flex items-center gap-4 transition-all duration-200 ${
                    wasChanged
                      ? 'border-primary shadow-[0_0_0_3px_rgba(13,148,136,0.08)]'
                      : 'border-border shadow-card hover:shadow-card-hover hover:border-border-strong'
                  }`}
                >
                  {/* Left accent strip when active */}
                  <div className={`absolute left-0 top-4 bottom-4 w-1 rounded-full transition-colors duration-200 ${isActive ? 'bg-primary' : 'bg-slate-200'}`} />

                  {/* Avatar */}
                  <div className={`w-11 h-11 rounded-xl ${av.bg} flex items-center justify-center shrink-0 ring-1 ${av.ring}`}>
                    <span className={`text-sm font-bold ${av.text}`}>{initial}</span>
                  </div>

                  {/* Info */}
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2 flex-wrap">
                      <h3 className="text-sm font-bold text-text-primary tracking-tight">{mod.display_name}</h3>
                      <span className="text-[10px] font-semibold text-text-tertiary bg-surface-variant px-1.5 py-0.5 rounded-md border border-border">
                        v{mod.version}
                      </span>
                      {wasChanged && (
                        <span className={`inline-flex items-center gap-1 text-[10px] font-bold px-2 py-0.5 rounded-md ${
                          isActive ? 'bg-primary-50 text-primary border border-primary-200' : 'bg-amber-50 text-amber-600 border border-amber-200'
                        }`}>
                          {isActive ? <CheckIcon className="w-2.5 h-2.5" /> : <XMarkIcon className="w-2.5 h-2.5" />}
                          {isActive ? 'Akan diaktifkan' : 'Akan dinonaktifkan'}
                        </span>
                      )}
                      {isActive && !wasChanged && (
                        <span className="inline-flex items-center gap-1 text-[10px] font-bold px-2 py-0.5 rounded-md bg-emerald-50 text-emerald-600 border border-emerald-200">
                          <ShieldCheckIcon className="w-2.5 h-2.5" />
                          Aktif
                        </span>
                      )}
                    </div>
                    {mod.description && (
                      <p className="text-xs text-text-secondary mt-1 leading-relaxed">{mod.description}</p>
                    )}
                    {mod.dependencies.length > 0 && (
                      <div className="flex items-center gap-1.5 mt-1.5 flex-wrap">
                        <span className="text-[10px] text-text-tertiary font-medium">Dependensi:</span>
                        {mod.dependencies.map(dep => (
                          <span
                            key={dep}
                            className={`text-[10px] font-semibold px-1.5 py-0.5 rounded-md border ${
                              activeModuleIds.includes(dep)
                                ? 'bg-emerald-50 text-emerald-600 border-emerald-200'
                                : 'bg-red-50 text-red-600 border-red-200'
                            }`}
                          >
                            {dep}
                          </span>
                        ))}
                      </div>
                    )}
                  </div>

                  {/* Toggle or read-only badge */}
                  <div className="shrink-0 ml-2">
                    {isPlatformAdmin ? (
                      <label className="relative inline-flex items-center cursor-pointer">
                        <input
                          type="checkbox"
                          className="sr-only peer"
                          checked={isActive}
                          onChange={() => toggleModule(mod.module_id, isActive)}
                        />
                        <div className="w-12 h-7 bg-slate-300 peer-focus:outline-none peer-focus:ring-2 peer-focus:ring-primary/20 rounded-full peer
                          border border-slate-400 shadow-inner
                          peer-checked:border-primary peer-checked:bg-primary peer-checked:shadow-[0_0_8px_rgba(13,148,136,0.3)]
                          peer-checked:after:translate-x-full peer-checked:after:border-white peer-checked:after:shadow-md
                          after:content-[''] after:absolute after:top-[2px] after:left-[2px]
                          after:bg-white after:border after:border-slate-300 after:rounded-full after:h-6 after:w-6
                          after:shadow-sm after:transition-all after:duration-200" />
                      </label>
                    ) : (
                      <div className={`inline-flex items-center gap-1 text-[10px] font-bold px-2.5 py-1 rounded-lg border ${
                        isActive
                          ? 'bg-emerald-50 text-emerald-600 border-emerald-200'
                          : 'bg-slate-50 text-slate-400 border-slate-200'
                      }`}>
                        {isActive ? (
                          <><ShieldCheckIcon className="w-3 h-3" />Aktif</>
                        ) : (
                          <><ShieldExclamationIcon className="w-3 h-3" />Nonaktif</>
                        )}
                      </div>
                    )}
                  </div>
                </div>
              );
            })
          )}
        </div>
      </div>

      {/* Save Bar */}
      {isPlatformAdmin && hasChanges && (
        <div className="sticky bottom-5 z-30">
          <div className="bg-white/90 backdrop-blur-xl border border-primary/30 rounded-2xl shadow-[0_8px_40px_rgba(13,148,136,0.15)] p-4 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3">
            <div className="flex items-center gap-2.5">
              <div className="w-8 h-8 rounded-full bg-primary/10 flex items-center justify-center">
                <ArrowPathIcon className="w-4 h-4 text-primary" />
              </div>
              <p className="text-sm font-semibold text-text-primary">
                Ada perubahan yang belum disimpan
              </p>
            </div>
            <div className="flex items-center gap-2 w-full sm:w-auto">
              <button
                onClick={resetChanges}
                className="px-5 py-2.5 text-sm font-semibold text-text-secondary border border-border rounded-xl
                  hover:bg-slate-50 hover:border-border-strong transition-all duration-150 cursor-pointer active:scale-[0.98]"
              >
                Batalkan
              </button>
              <button
                onClick={saveChanges}
                disabled={saving}
                className="flex-1 sm:flex-none inline-flex items-center justify-center gap-2 px-5 py-2.5 text-sm font-semibold text-white bg-primary rounded-xl
                  shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
                  hover:-translate-y-[1px] active:scale-[0.98] active:translate-y-0
                  disabled:opacity-60 disabled:hover:translate-y-0 transition-all duration-200 cursor-pointer"
              >
                {saving ? (
                  <>
                    <ArrowPathIcon className="w-4 h-4 animate-spin" />
                    Menyimpan...
                  </>
                ) : (
                  <>
                    <CheckIcon className="w-4 h-4" />
                    Simpan Perubahan
                  </>
                )}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
