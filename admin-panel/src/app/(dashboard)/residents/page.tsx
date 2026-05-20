'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import type { Profile } from '@/types';
import { MagnifyingGlassIcon } from '@heroicons/react/24/outline';
import { approveResident, rejectResident, suspendResident, reactivateResident } from './actions';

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
      active: 'bg-emerald-50 text-emerald-700 border border-emerald-200',
      pending: 'bg-amber-50 text-amber-700 border border-amber-200',
      suspended: 'bg-red-50 text-red-700 border border-red-200',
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
      <div className="space-y-4 animate-fade-in">
        <div>
          <h1 className="text-xl font-semibold text-text-primary">Kelola Warga</h1>
          <p className="text-sm text-text-secondary mt-0.5">Memuat data...</p>
        </div>
        <div className="bg-white rounded-card border border-border p-8 animate-pulse-soft">
          <div className="h-4 bg-surface-variant rounded w-48 mb-4" />
          <div className="space-y-3">
            {[1, 2, 3].map(i => (
              <div key={i} className="h-12 bg-surface-variant rounded" />
            ))}
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-5 animate-fade-in">
      <div>
        <h1 className="text-xl font-semibold text-text-primary">Kelola Warga</h1>
        <p className="text-sm text-text-secondary mt-0.5">
          Daftar warga terdaftar di komunitas
        </p>
      </div>

      {/* Search */}
      <div className="relative max-w-sm">
        <MagnifyingGlassIcon className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-text-tertiary" />
        <input
          type="text"
          placeholder="Cari nama, unit, atau telepon..."
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          className="w-full pl-9 pr-3 py-2.5 border border-border rounded-btn text-sm text-text-primary
            focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
            placeholder:text-text-tertiary transition-colors duration-150"
        />
      </div>

      {/* Filter tabs */}
      <div className="flex gap-1 border-b border-border">
        {tabs.map(tab => (
          <button
            key={tab.key}
            onClick={() => setFilter(tab.key)}
            className={`px-4 py-2.5 text-sm font-medium border-b-2 transition-colors duration-150 cursor-pointer ${
              filter === tab.key
                ? 'border-primary text-primary'
                : 'border-transparent text-text-secondary hover:text-text-primary'
            }`}
          >
            {tab.label}
          </button>
        ))}
      </div>

      {/* Table */}
      <div className="bg-white rounded-card border border-border shadow-card overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-border bg-surface-sunken">
                <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Nama</th>
                <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Unit</th>
                <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Status</th>
                <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Role</th>
                <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Bergabung</th>
                <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Aksi</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-divider">
              {filtered.length === 0 ? (
                <tr>
                  <td colSpan={6} className="px-5 py-10 text-center text-text-tertiary">
                    Tidak ada data
                  </td>
                </tr>
              ) : (
                filtered.map(r => (
                  <tr key={r.id} className="hover:bg-surface-sunken transition-colors duration-100">
                    <td className="px-5 py-3.5">
                      <div>
                        <p className="font-medium text-text-primary">{r.display_name}</p>
                        <p className="text-xs text-text-tertiary mt-0.5">{r.phone}</p>
                      </div>
                    </td>
                    <td className="px-5 py-3.5 text-text-secondary">{r.unit_label}</td>
                    <td className="px-5 py-3.5">{statusBadge(r.status)}</td>
                    <td className="px-5 py-3.5">
                      <div className="flex flex-wrap gap-1">
                        {r.roles.map(role => (
                          <span key={role} className="text-xs bg-surface-variant text-text-secondary px-2 py-0.5 rounded-pill font-medium">
                            {role}
                          </span>
                        ))}
                      </div>
                    </td>
                    <td className="px-5 py-3.5 text-text-secondary whitespace-nowrap tabular-nums">
                      {new Date(r.created_at).toLocaleDateString('id-ID')}
                    </td>
                    <td className="px-5 py-3.5">
                      <div className="flex gap-1">
                        {r.status === 'pending' && (
                          <>
                            <button onClick={() => { approveResident(r.id).then(loadResidents); }} className="text-xs px-2 py-1 bg-emerald-50 text-emerald-700 rounded hover:bg-emerald-100">Approve</button>
                            <button onClick={() => { rejectResident(r.id).then(loadResidents); }} className="text-xs px-2 py-1 bg-red-50 text-red-700 rounded hover:bg-red-100">Reject</button>
                          </>
                        )}
                        {r.status === 'active' && (
                          <button onClick={() => { suspendResident(r.id).then(loadResidents); }} className="text-xs px-2 py-1 bg-amber-50 text-amber-700 rounded hover:bg-amber-100">Suspend</button>
                        )}
                        {r.status === 'suspended' && (
                          <button onClick={() => { reactivateResident(r.id).then(loadResidents); }} className="text-xs px-2 py-1 bg-emerald-50 text-emerald-700 rounded hover:bg-emerald-100">Aktifkan</button>
                        )}
                      </div>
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
