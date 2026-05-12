'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';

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
  const [tenantId, setTenantId] = useState<string | null>(null);
  const [activeModuleIds, setActiveModuleIds] = useState<string[]>([]);

  useEffect(() => { loadModules(); }, []);

  async function loadModules() {
    const supabase = createClient();

    // Get current user's tenant
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return;

    const { data: profile } = await supabase
      .from('profiles')
      .select('tenant_id')
      .eq('id', user.id)
      .single();

    if (!profile) return;
    setTenantId(profile.tenant_id);

    // Get tenant's active modules
    const { data: tenant } = await supabase
      .from('tenants')
      .select('active_module_ids')
      .eq('id', profile.tenant_id)
      .single();

    const activeIds: string[] = tenant?.active_module_ids ?? [];
    setActiveModuleIds(activeIds);

    // Get module catalog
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

  async function toggleModule(moduleId: string, currentlyActive: boolean) {
    if (!tenantId) return;

    const supabase = createClient();
    let newActiveIds: string[];

    if (currentlyActive) {
      // Deactivate
      newActiveIds = activeModuleIds.filter(id => id !== moduleId);
    } else {
      // Check dependencies
      const mod = modules.find(m => m.module_id === moduleId);
      if (mod && mod.dependencies.length > 0) {
        const missingDeps = mod.dependencies.filter(dep => !activeModuleIds.includes(dep));
        if (missingDeps.length > 0) {
          alert(`Modul ini membutuhkan: ${missingDeps.join(', ')}. Aktifkan modul tersebut terlebih dahulu.`);
          return;
        }
      }
      newActiveIds = [...activeModuleIds, moduleId];
    }

    const { error } = await supabase
      .from('tenants')
      .update({ active_module_ids: newActiveIds })
      .eq('id', tenantId);

    if (error) {
      alert(`Gagal: ${error.message}`);
      return;
    }

    setActiveModuleIds(newActiveIds);
    setModules(prev => prev.map(m =>
      m.module_id === moduleId ? { ...m, isActive: !currentlyActive } : m
    ));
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
      <div>
        <h1 className="text-2xl font-bold text-[#111827]">Kelola Modul</h1>
        <p className="text-sm text-[#6B7280] mt-1">Aktifkan atau nonaktifkan fitur untuk komunitas</p>
      </div>

      <div className="space-y-3">
        {modules.length === 0 ? (
          <div className="bg-white rounded-card border border-[#E5E7EB] p-8 text-center">
            <p className="text-sm text-[#6B7280]">Belum ada modul terdaftar</p>
          </div>
        ) : (
          modules.map((mod) => (
            <div key={mod.module_id} className="bg-white rounded-card border border-[#E5E7EB] p-4 flex items-center justify-between">
              <div className="flex-1">
                <div className="flex items-center gap-2">
                  <h3 className="text-sm font-semibold text-[#111827]">{mod.display_name}</h3>
                  <span className="text-xs text-[#9CA3AF]">v{mod.version}</span>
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
                onClick={() => toggleModule(mod.module_id, mod.isActive)}
                className={`relative inline-flex h-6 w-11 items-center rounded-full transition-colors ${
                  mod.isActive ? 'bg-primary' : 'bg-[#E5E7EB]'
                }`}
              >
                <span
                  className={`inline-block h-4 w-4 transform rounded-full bg-white transition-transform ${
                    mod.isActive ? 'translate-x-6' : 'translate-x-1'
                  }`}
                />
              </button>
            </div>
          ))
        )}
      </div>
    </div>
  );
}
