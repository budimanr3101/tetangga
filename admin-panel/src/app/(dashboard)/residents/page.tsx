'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import type { Profile } from '@/types';

type StatusFilter = 'all' | 'active' | 'pending' | 'suspended';

interface ResidentRow extends Profile {
  roles: string[];
}

export default function ResidentsPage() {
  const [residents, setResidents] = useState<ResidentRow[]>([]);
  const [filter, setFilter] = useState<StatusFilter>('all');
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');

  useEffect(() => {
    loadResidents();
  }, []);

  async function loadResidents() {
    const supabase = createClient();

    const { data: profiles } = await supabase
      .from('profiles')
      .select('*')
      .order('created_at', { ascending: false });

    const { data: roles } = await supabase
      .from('user_roles')
      .select('user_id, role_name');

    const roleMap = new Map<string, string[]>();
    roles?.forEach((r) => {
      const existing = roleMap.get(r.user_id) ?? [];
      existing.push(r.role_name);
      roleMap.set(r.user_id, existing);
    });

    const rows: ResidentRow[] = (profiles ?? []).map((p: Profile) => ({
      ...p,
      roles: roleMap.get(p.id) ?? ['resident'],
    }));

    setResidents(rows);
    setLoading(false);
  }

  const filtered = residents.filter(r => {
    if (filter !== 'all' && r.status !== filter) return false;
    if (search) {
      const q = search.toLowerCase();
      return (
        r.display_name.toLowerCase().includes(q) ||
        r.unit_label.toLowerCase().includes(q) ||
        r.phone.includes(q)
      );
    }
    return true;
  });

  const counts = {
    all: residents.length,
    active: residents.filter(r => r.status === 'active').length,
    pending: residents.filter(r => r.status === 'pending').length,
    suspended: residents.filter(r => r.status === 'suspended').length,
  };

  const tabs: { key: StatusFilter; label: string }[] = [
    { key: 'all', label: `Semua (${counts.all})` },
    { key: 'active', label: `Aktif (${counts.active})` },
    { key: 'pending', label: `Pending (${counts.pending})` },
    { key: 'suspended', label: `Suspended (${counts.suspended})` },
  ];

  function statusBadge(status: string) {
    const styles: Record<string, string> = {
      active: 'bg-green-50 text-success',
      pending: 'bg-amber-50 text-warning',
      suspended: 'bg-red-50 text-error',
    };
    const labels: Record<string, string> = {
      active: 'Aktif',
      pending: 'Pending',
      suspended: 'Suspended',
    };
    return (
      <span className={`inline-flex px-2 py-0.5 text-xs font-medium rounded-pill ${styles[status] ?? ''}`}>
        {labels[status] ?? status}
      </span>
    );
  }

  if (loading) {
    return (
      <div>
        <h1 className="text-2xl font-bold text-[#111827]">Kelola Warga</h1>
        <p className="text-sm text-[#6B7280] mt-1">Memuat data...</p>
      </div>
    );
  }

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-2xl font-bold text-[#111827]">Kelola Warga</h1>
        <p className="text-sm text-[#6B7280] mt-1">
          Daftar warga terdaftar di komunitas
        </p>
      </div>

      {/* Search */}
      <input
        type="text"
        placeholder="Cari nama, unit, atau telepon..."
        value={search}
        onChange={(e) => setSearch(e.target.value)}
        className="w-full max-w-sm px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm
          focus:outline-none focus:ring-2 focus:ring-primary focus:border-primary
          placeholder:text-[#9CA3AF]"
      />

      {/* Filter tabs */}
      <div className="flex gap-1 border-b border-[#E5E7EB]">
        {tabs.map(tab => (
          <button
            key={tab.key}
            onClick={() => setFilter(tab.key)}
            className={`px-4 py-2 text-sm font-medium border-b-2 transition-colors ${
              filter === tab.key
                ? 'border-primary text-primary'
                : 'border-transparent text-[#6B7280] hover:text-[#111827]'
            }`}
          >
            {tab.label}
          </button>
        ))}
      </div>

      {/* Table */}
      <div className="bg-white rounded-card border border-[#E5E7EB] overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-[#E5E7EB] bg-[#F9FAFB]">
                <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Nama</th>
                <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Unit</th>
                <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Status</th>
                <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Role</th>
                <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Bergabung</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#F3F4F6]">
              {filtered.length === 0 ? (
                <tr>
                  <td colSpan={5} className="px-4 py-8 text-center text-[#6B7280]">
                    Tidak ada data
                  </td>
                </tr>
              ) : (
                filtered.map(r => (
                  <tr key={r.id} className="hover:bg-[#F9FAFB]">
                    <td className="px-4 py-3">
                      <div>
                        <p className="font-medium text-[#111827]">{r.display_name}</p>
                        <p className="text-xs text-[#9CA3AF]">{r.phone}</p>
                      </div>
                    </td>
                    <td className="px-4 py-3 text-[#374151]">{r.unit_label}</td>
                    <td className="px-4 py-3">{statusBadge(r.status)}</td>
                    <td className="px-4 py-3">
                      <div className="flex flex-wrap gap-1">
                        {r.roles.map(role => (
                          <span key={role} className="text-xs bg-[#F3F4F6] text-[#374151] px-2 py-0.5 rounded-pill">
                            {role}
                          </span>
                        ))}
                      </div>
                    </td>
                    <td className="px-4 py-3 text-[#6B7280] whitespace-nowrap">
                      {new Date(r.created_at).toLocaleDateString('id-ID')}
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
