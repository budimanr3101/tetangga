'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';

interface ModuleInfo {
  module_id: string;
  display_name: string;
  description: string | null;
  version: string;
  dependencies: string[];
  isActive: boolean;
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

  // Track if there are unsaved changes
  const hasChanges = JSON.stringify([...activeModuleIds].sort()) !== JSON.stringify([...originalActiveIds].sort());

  useEffect(() => { if (activeTenantId) loadModules(); }, [activeTenantId]);

  async function loadModules() {
    if (!activeTenantId) return;
    const supabase = createClient();

    setTenantId(activeTenantId);

    const { data: tenant } = await supabase
      .from('tenants')
      .select('active_module_ids')
      .eq('id', activeTenantId)
      .single();

    const activeIds: string[] = tenant?.active_module_ids ?? [];
    setActiveModuleIds(activeIds);
    setOriginalActiveIds(activeIds);

    const { data: catalog } = await supabase
      .from('module_catalog')
      .select('*')
      .order('display_name');

    const moduleList: ModuleInfo[] = (catalog ?? []).map((m) => ({
      ...m,
      dependencies: m.dependencies ?? [],
      isActive: activeIds.includes(m.module_id),
    }));

    setModules(moduleList);
    setLoading(false);
  }

  function toggleModule(moduleId: string, currentlyActive: boolean) {
    if (currentlyActive) {
      setActiveModuleIds(prev => prev.filter(id => id !== moduleId));
    } else {
      // Check dependencies
      const mod = modules.find(m => m.module_id === moduleId);
      if (mod && mod.dependencies.length > 0) {
        const missingDeps = mod.dependencies.filter(dep => !activeModuleIds.includes(dep));
        if (missingDeps.length > 0) {
          setMessage(`Modul ini membutuhkan: ${missingDeps.join(', ')}. Aktifkan modul tersebut terlebih dahulu.`);
          return;
        }
      }
      setActiveModuleIds(prev => [...prev, moduleId]);
    }
    setMessage('');
  }

  function resetChanges() {
    setActiveModuleIds(originalActiveIds);
    setMessage('');
  }

  async function saveChanges() {
    if (!tenantId) return;
    setSaving(true);
    setMessage('');

    const supabase = createClient();
    const { error } = await supabase
      .from('tenants')
      .update({ active_module_ids: activeModuleIds })
      .eq('id', tenantId);

    if (error) {
      setMessage(`Gagal menyimpan: ${error.message}`);
    } else {
      setOriginalActiveIds(activeModuleIds);
      setMessage('Perubahan modul berhasil disimpan');
    }
    setSaving(false);
  }

  if (!activeTenantId && !loading) {
    return <NoTenantSelected />;
  }

  if (loading) {
    return (
      <div>
        <h1 className="text-2xl font-bold text-[#111827]">Kelola Modul</h1>
        <p className="text-sm text-[#6B7280] mt-1">Memuat...</p>
      </div>
    );
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-[#111827]">Kelola Modul</h1>
          <p className="text-sm text-[#6B7280] mt-1">Aktifkan atau nonaktifkan fitur untuk komunitas</p>
        </div>
      </div>

      <div className="space-y-3">
        {modules.length === 0 ? (
          <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-8 text-center">
            <p className="text-sm text-[#6B7280]">Belum ada modul terdaftar</p>
          </div>
        ) : (
          modules.map((mod) => {
            const isActive = activeModuleIds.includes(mod.module_id);
            const wasChanged = isActive !== originalActiveIds.includes(mod.module_id);
            return (
              <div
                key={mod.module_id}
                className={`bg-white rounded-card border p-4 flex items-center justify-between transition-colors shadow-sm ${
                  wasChanged ? 'border-primary bg-primary/5' : 'border-[#E5E7EB]'
                }`}
              >
                <div className="flex-1">
                  <div className="flex items-center gap-2">
                    <h3 className="text-sm font-semibold text-[#111827]">{mod.display_name}</h3>
                    <span className="text-xs text-[#9CA3AF]">v{mod.version}</span>
                    {wasChanged && (
                      <span className="text-xs bg-primary/10 text-primary px-1.5 py-0.5 rounded font-medium">
                        {isActive ? 'Akan diaktifkan' : 'Akan dinonaktifkan'}
                      </span>
                    )}
                  </div>
                  {mod.description && (
                    <p className="text-sm text-[#6B7280] mt-0.5">{mod.description}</p>
                  )}
                  {mod.dependencies.length > 0 && (
                    <p className="text-xs text-[#9CA3AF] mt-1">
                      Dependensi: {mod.dependencies.join(', ')}
                    </p>
                  )}
                </div>
                <button
                  onClick={() => toggleModule(mod.module_id, isActive)}
                  className={`relative inline-flex h-6 w-11 items-center rounded-full transition-colors ${
                    isActive ? 'bg-primary' : 'bg-[#E5E7EB]'
                  }`}
                >
                  <span
                    className={`inline-block h-4 w-4 transform rounded-full bg-white transition-transform ${
                      isActive ? 'translate-x-6' : 'translate-x-1'
                    }`}
                  />
                </button>
              </div>
            );
          })
        )}
      </div>

      {/* Message */}
      {message && (
        <p className={`text-sm ${message.startsWith('Gagal') ? 'text-error' : message.includes('berhasil') ? 'text-success' : 'text-amber-600'}`}>
          {message}
        </p>
      )}

      {/* Save bar — only show when there are changes */}
      {hasChanges && (
        <div className="sticky bottom-4 bg-white rounded-card border border-primary shadow-card-elevated p-4 flex items-center justify-between">
          <p className="text-sm text-[#374151]">
            Ada perubahan yang belum disimpan
          </p>
          <div className="flex gap-2">
            <button
              onClick={resetChanges}
              className="px-4 py-2 text-sm font-medium text-[#374151] border border-[#E5E7EB] rounded-btn hover:bg-[#F3F4F6]"
            >
              Batalkan
            </button>
            <button
              onClick={saveChanges}
              disabled={saving}
              className="px-4 py-2 text-sm font-medium text-white bg-primary rounded-btn hover:bg-primary-dark disabled:opacity-50"
            >
              {saving ? 'Menyimpan...' : 'Simpan Perubahan'}
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
