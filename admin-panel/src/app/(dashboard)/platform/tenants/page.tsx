'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import Link from 'next/link';
import { PlusIcon } from '@heroicons/react/24/outline';

interface TenantRow {
  id: string;
  name: string;
  community_type: string;
  invite_code: string;
  created_at: string;
  resident_count?: number;
}

const TYPE_LABELS: Record<string, string> = {
  cluster: 'Cluster',
  apartment: 'Apartemen',
  kampung: 'Kampung',
};

export default function PlatformTenantsPage() {
  const [tenants, setTenants] = useState<TenantRow[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => { load(); }, []);

  async function load() {
    const supabase = createClient();

    const { data } = await supabase
      .from('tenants')
      .select('id, name, community_type, invite_code, created_at')
      .order('created_at', { ascending: false });

    // Get all resident counts in one query
    const { data: counts } = await supabase
      .from('profiles')
      .select('tenant_id')
      .eq('status', 'active');

    // Count per tenant
    const countMap = new Map<string, number>();
    (counts ?? []).forEach((p: { tenant_id: string }) => {
      countMap.set(p.tenant_id, (countMap.get(p.tenant_id) ?? 0) + 1);
    });

    const tenantList: TenantRow[] = (data ?? []).map((t: TenantRow) => ({
      ...t,
      resident_count: countMap.get(t.id) ?? 0,
    }));

    setTenants(tenantList);
    setLoading(false);
  }

  if (loading) {
    return <div><h1 className="text-2xl font-bold text-[#111827]">Platform — Tenants</h1><p className="text-sm text-[#6B7280] mt-1">Memuat...</p></div>;
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-[#111827]">Platform — Tenants</h1>
          <p className="text-sm text-[#6B7280] mt-1">Kelola semua komunitas di platform</p>
        </div>
        <Link href="/platform/tenants/new" className="inline-flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark">
          <PlusIcon className="w-4 h-4" /> Buat Tenant
        </Link>
      </div>

      <div className="bg-white rounded-card border border-[#E5E7EB] overflow-hidden">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-[#E5E7EB] bg-[#F9FAFB]">
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Nama</th>
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Tipe</th>
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Warga</th>
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Kode</th>
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Dibuat</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-[#F3F4F6]">
            {tenants.length === 0 ? (
              <tr><td colSpan={5} className="px-4 py-8 text-center text-[#6B7280]">Belum ada tenant</td></tr>
            ) : (
              tenants.map(t => (
                <tr key={t.id} className="hover:bg-[#F9FAFB]">
                  <td className="px-4 py-3 font-medium text-[#111827]">{t.name}</td>
                  <td className="px-4 py-3 text-[#6B7280]">{TYPE_LABELS[t.community_type] ?? t.community_type}</td>
                  <td className="px-4 py-3 text-[#374151]">{t.resident_count}</td>
                  <td className="px-4 py-3"><code className="text-xs bg-[#F3F4F6] px-2 py-0.5 rounded">{t.invite_code}</code></td>
                  <td className="px-4 py-3 text-[#6B7280]">{new Date(t.created_at).toLocaleDateString('id-ID')}</td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
