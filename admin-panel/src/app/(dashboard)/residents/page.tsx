'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import Image from 'next/image';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import type { Profile, PreRegisteredResident } from '@/types';
import {
  MagnifyingGlassIcon,
  UserPlusIcon,
  PhoneIcon,
  KeyIcon,
  TrashIcon,
  ChatBubbleLeftIcon,
  ShieldCheckIcon,
  UsersIcon,
  CheckCircleIcon,
  ClockIcon,
  NoSymbolIcon,
  ExclamationTriangleIcon,
  XMarkIcon,
} from '@heroicons/react/24/outline';
import { approveResident, rejectResident, suspendResident, reactivateResident, assignRole, removeRole } from './actions';
import { deletePreRegistered, updatePreRegisteredPhone, resetResidentPassword } from './add/actions';
import { ConfirmDialog } from '@/components/confirm-dialog';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import { swalError, swalToast } from '@/lib/swal';

type StatusFilter = 'all' | 'active' | 'pending' | 'suspended' | 'unclaimed';

interface ResidentRow extends Profile {
  roles: string[];
}

interface RoleDefinition {
  role_name: string;
  display_name: string;
}

interface StatItem {
  key: StatusFilter;
  label: string;
  count: number;
  icon: React.ElementType;
  color: string;
  bg: string;
  ring: string;
}

export default function ResidentsPage() {
  const [residents, setResidents] = useState<ResidentRow[]>([]);
  const [preRegistered, setPreRegistered] = useState<PreRegisteredResident[]>([]);
  const [filter, setFilter] = useState<StatusFilter>('all');
  const [loading, setLoading] = useState(true);
  const [search, setSearch] = useState('');
  const tenantId = useTenantId();

  // Dialog states
  const [confirmDialog, setConfirmDialog] = useState<{
    open: boolean; title: string; message: string; variant: 'primary' | 'destructive';
    onConfirm: () => void;
  }>({ open: false, title: '', message: '', variant: 'primary', onConfirm: () => {} });
  const [dialogLoading, setDialogLoading] = useState(false);

  // Edit phone dialog
  const [editPhoneDialog, setEditPhoneDialog] = useState<{
    open: boolean; id: string; currentPhone: string; newPhone: string; type: 'pre_registered' | 'active';
  }>({ open: false, id: '', currentPhone: '', newPhone: '', type: 'pre_registered' });

  // Available role definitions for this tenant
  const [roleDefs, setRoleDefs] = useState<RoleDefinition[]>([]);

  // Manage-role dialog
  const [roleDialog, setRoleDialog] = useState<{
    open: boolean; userId: string; name: string; phone: string; currentRoles: string[];
  }>({ open: false, userId: '', name: '', phone: '', currentRoles: [] });
  const [roleSaving, setRoleSaving] = useState(false);

  useEffect(() => {
    if (tenantId) loadData();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [tenantId]);

  async function loadData() {
    if (!tenantId) return;
    const supabase = createClient();

    // Load active profiles
    const { data: profiles } = await supabase
      .from('profiles')
      .select('*')
      .eq('tenant_id', tenantId)
      .order('created_at', { ascending: false });

    const { data: roles } = await supabase
      .from('user_roles')
      .select('user_id, role_name')
      .eq('tenant_id', tenantId);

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

    // Load pre-registered residents
    const { data: preRegs } = await supabase
      .from('pre_registered_residents')
      .select('*')
      .eq('tenant_id', tenantId)
      .eq('has_claimed', false)
      .order('created_at', { ascending: false });

    setPreRegistered(preRegs ?? []);

    // Load available role definitions for this tenant
    const { data: defs } = await supabase
      .from('role_definitions')
      .select('role_name, display_name')
      .eq('tenant_id', tenantId)
      .order('role_name');
    setRoleDefs((defs as RoleDefinition[]) ?? []);

    setLoading(false);
  }

  const loadResidents = loadData;

  const filtered = filter === 'unclaimed'
    ? []
    : residents.filter((r) => {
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

  const showPreRegInAll = filter === 'all';

  const filteredPreReg = preRegistered.filter((r) => {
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
    all: residents.length + preRegistered.length,
    active: residents.filter((r) => r.status === 'active').length,
    pending: residents.filter((r) => r.status === 'pending').length,
    suspended: residents.filter((r) => r.status === 'suspended').length,
    unclaimed: preRegistered.length,
  };

  const stats: StatItem[] = [
    { key: 'all', label: 'Semua', count: counts.all, icon: UsersIcon, color: 'text-primary', bg: 'bg-primary-50', ring: 'ring-primary-200' },
    { key: 'active', label: 'Aktif', count: counts.active, icon: CheckCircleIcon, color: 'text-emerald-600', bg: 'bg-emerald-50', ring: 'ring-emerald-200' },
    { key: 'pending', label: 'Pending', count: counts.pending, icon: ClockIcon, color: 'text-amber-600', bg: 'bg-amber-50', ring: 'ring-amber-200' },
    { key: 'unclaimed', label: 'Belum Klaim', count: counts.unclaimed, icon: NoSymbolIcon, color: 'text-blue-600', bg: 'bg-blue-50', ring: 'ring-blue-200' },
    { key: 'suspended', label: 'Suspended', count: counts.suspended, icon: NoSymbolIcon, color: 'text-rose-600', bg: 'bg-rose-50', ring: 'ring-rose-200' },
  ];

  const tabs: { key: StatusFilter; label: string }[] = [
    { key: 'all', label: `Semua (${counts.all})` },
    { key: 'active', label: `Aktif (${counts.active})` },
    { key: 'pending', label: `Pending (${counts.pending})` },
    { key: 'unclaimed', label: `Belum Klaim (${counts.unclaimed})` },
    { key: 'suspended', label: `Suspended (${counts.suspended})` },
  ];

  function statusBadge(status: string) {
    const map: Record<string, { bg: string; dot: string; label: string }> = {
      active: { bg: 'bg-emerald-500/10', dot: 'bg-emerald-500', label: 'Aktif' },
      pending: { bg: 'bg-amber-500/10', dot: 'bg-amber-500', label: 'Pending' },
      suspended: { bg: 'bg-rose-500/10', dot: 'bg-rose-500', label: 'Suspended' },
    };
    const m = map[status] ?? { bg: 'bg-slate-100', dot: 'bg-slate-400', label: status };
    return (
      <span className={`inline-flex items-center gap-1.5 text-xs font-semibold px-2.5 py-1 rounded-lg ${m.bg}`}>
        <span className={`w-1.5 h-1.5 rounded-full ${m.dot}`} />
        {m.label}
      </span>
    );
  }

  if (!tenantId && !loading) {
    return <NoTenantSelected />;
  }

  if (loading) {
    return (
      <div className="space-y-5 animate-fade-in">
        <div className="flex items-end justify-between">
          <div>
            <h1 className="text-2xl font-bold text-text-primary tracking-tight">Kelola Warga</h1>
            <p className="text-sm text-text-secondary mt-0.5">Memuat data...</p>
          </div>
        </div>
        <div className="grid grid-cols-2 sm:grid-cols-5 gap-3">
          {Array.from({ length: 5 }).map((_, i) => (
            <div key={i} className="bg-white rounded-xl border border-border p-4 animate-pulse-soft">
              <div className="h-8 w-16 bg-surface-variant rounded" />
              <div className="h-3 w-20 bg-surface-variant rounded mt-2" />
            </div>
          ))}
        </div>
        <div className="h-96 bg-white rounded-xl border border-border animate-pulse-soft" />
      </div>
    );
  }

  function handleDeletePreReg(id: string, name: string) {
    setConfirmDialog({
      open: true, title: 'Hapus Warga', variant: 'destructive',
      message: `Hapus "${name}" dari daftar pra-registrasi? Warga ini belum mengklaim akunnya.`,
      onConfirm: async () => {
        setDialogLoading(true);
        try { await deletePreRegistered(id); await loadData(); }
        finally { setDialogLoading(false); setConfirmDialog((d) => ({ ...d, open: false })); }
      },
    });
  }

  function handleResetPassword(userId: string, name: string) {
    setConfirmDialog({
      open: true, title: 'Reset Password', variant: 'destructive',
      message: `Reset password untuk "${name}"? Warga harus set password ulang saat login berikutnya.`,
      onConfirm: async () => {
        setDialogLoading(true);
        try { await resetResidentPassword(userId); await loadData(); }
        finally { setDialogLoading(false); setConfirmDialog((d) => ({ ...d, open: false })); }
      },
    });
  }

  async function handleSavePhone() {
    if (!tenantId) return;
    setDialogLoading(true);
    try {
      if (editPhoneDialog.type === 'pre_registered') {
        await updatePreRegisteredPhone(editPhoneDialog.id, editPhoneDialog.newPhone, tenantId);
      }
      await loadData();
      setEditPhoneDialog((d) => ({ ...d, open: false }));
      swalToast('No HP diperbarui');
    } catch (err) {
      await swalError('Gagal update No HP', err instanceof Error ? err.message : 'Terjadi kesalahan.');
    } finally {
      setDialogLoading(false);
    }
  }

  async function toggleUserRole(userId: string, roleName: string, currentlyHas: boolean) {
    setRoleSaving(true);
    try {
      if (currentlyHas) { await removeRole(userId, roleName); }
      else { await assignRole(userId, roleName); }
      await loadData();
      setRoleDialog((d) => {
        const next = currentlyHas ? d.currentRoles.filter((r) => r !== roleName) : [...d.currentRoles, roleName];
        return { ...d, currentRoles: next };
      });
    } catch (err) {
      await swalError('Gagal mengubah role', err instanceof Error ? err.message : 'Terjadi kesalahan.');
    } finally {
      setRoleSaving(false);
    }
  }

  function sendWhatsAppReminder(phone: string, displayName: string) {
    const waPhone = phone.startsWith('0') ? '62' + phone.slice(1) : phone;
    const message = encodeURIComponent(
      `Halo ${displayName}, akun Tetangga App Anda sudah didaftarkan oleh admin RT. Silakan download aplikasi Tetangga dan login menggunakan No HP ${phone} untuk mengaktifkan akun Anda. Terima kasih!`
    );
    window.open(`https://wa.me/${waPhone}?text=${message}`, '_blank');
  }

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div className="flex items-end justify-between gap-4">
        <div>
          <p className="eyebrow">Komunitas</p>
          <h1 className="text-2xl font-bold text-text-primary tracking-tight mt-0.5">Kelola Warga</h1>
          <p className="text-sm text-text-secondary mt-0.5">Daftar warga terdaftar di komunitas</p>
        </div>
        <Link
          href="/residents/add"
          className="inline-flex items-center gap-2 px-5 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
            shadow-sm hover:bg-primary-dark active:scale-[0.98] transition-all duration-150 cursor-pointer flex-shrink-0"
        >
          <UserPlusIcon className="w-4 h-4" />
          Tambah Warga
        </Link>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 sm:grid-cols-5 gap-3">
        {stats.map((stat) => {
          const Icon = stat.icon;
          const isActive = filter === stat.key;
          return (
            <button
              key={stat.key}
              onClick={() => setFilter(stat.key)}
              className={`text-left rounded-xl border p-3.5 transition-all duration-200 cursor-pointer active:scale-[0.98] ${
                isActive
                  ? 'bg-white border-primary shadow-sm ring-1 ring-primary/10'
                  : 'bg-white border-border hover:border-border-strong hover:shadow-card-hover'
              }`}
            >
              <div className="flex items-center justify-between">
                <span className={`text-lg font-bold ${isActive ? stat.color : 'text-text-primary'}`}>
                  {stat.count}
                </span>
                <div className={`w-8 h-8 rounded-lg ${stat.bg} flex items-center justify-center ring-1 ${stat.ring}`}>
                  <Icon className={`w-4 h-4 ${stat.color}`} />
                </div>
              </div>
              <p className={`text-[11px] mt-1.5 font-medium ${isActive ? 'text-text-primary' : 'text-text-tertiary'}`}>
                {stat.label}
              </p>
            </button>
          );
        })}
      </div>

      {/* Search + Tabs */}
      <div className="bg-white rounded-xl border border-border shadow-card p-4 space-y-3.5">
        {/* Search */}
        <div className="relative max-w-md">
          <MagnifyingGlassIcon className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-text-tertiary" />
          <input
            type="text"
            placeholder="Cari nama, unit, atau telepon..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-10 pr-4 py-2.5 rounded-xl border border-slate-200/90 bg-slate-50/60 text-sm text-text-primary
              placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
              focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
              focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
              transition-all duration-200"
          />
        </div>

        {/* Pill Tabs */}
        <div className="flex flex-wrap gap-2">
          {tabs.map((tab) => {
            const isActive = filter === tab.key;
            return (
              <button
                key={tab.key}
                onClick={() => setFilter(tab.key)}
                className={`px-4 py-2 rounded-lg text-xs font-semibold border transition-all duration-150 cursor-pointer whitespace-nowrap active:scale-[0.98] ${
                  isActive
                    ? filter === 'active'    ? 'bg-emerald-500 text-white border-emerald-500 shadow-sm'
                    : filter === 'pending'   ? 'bg-amber-500 text-white border-amber-500 shadow-sm'
                    : filter === 'suspended' ? 'bg-rose-500 text-white border-rose-500 shadow-sm'
                    : filter === 'unclaimed' ? 'bg-blue-500 text-white border-blue-500 shadow-sm'
                    : 'bg-primary text-white border-primary shadow-sm'
                    : 'bg-white text-text-secondary border-border hover:border-primary hover:text-primary'
                }`}
              >
                {tab.label}
              </button>
            );
          })}
        </div>
      </div>

      {/* Unclaimed Table */}
      {filter === 'unclaimed' ? (
        <div className="bg-white rounded-xl border border-border shadow-card overflow-hidden">
          <div className="px-5 py-3 border-b border-border bg-surface-sunken flex items-center gap-2">
            <span className="w-2 h-2 rounded-full bg-blue-500" />
            <p className="text-xs font-medium text-text-secondary">
              Warga yang sudah didaftarkan admin tapi belum download app & set password
            </p>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-slate-50/60">
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Nama</th>
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Unit</th>
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">No HP</th>
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Role</th>
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Didaftarkan</th>
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border-light">
                {filteredPreReg.length === 0 ? (
                  <tr>
                    <td colSpan={6} className="px-5 py-10 text-center text-text-tertiary text-sm">
                      Tidak ada warga yang belum klaim
                    </td>
                  </tr>
                ) : (
                  filteredPreReg.map((r) => (
                    <tr key={r.id} className="hover:bg-slate-50/50 transition-colors duration-100">
                      <td className="px-5 py-3.5">
                        <p className="text-sm font-semibold text-text-primary">{r.display_name}</p>
                        <p className="text-xs text-text-tertiary mt-0.5">{r.phone}</p>
                      </td>
                      <td className="px-5 py-3.5 text-text-secondary">{r.unit_label}</td>
                      <td className="px-5 py-3.5 text-text-secondary tabular-nums">{r.phone}</td>
                      <td className="px-5 py-3.5">
                        <span className="inline-flex items-center gap-1 text-xs font-medium bg-surface-variant text-text-secondary px-2 py-1 rounded-md border border-border">
                          {r.role_name}
                        </span>
                      </td>
                      <td className="px-5 py-3.5 text-text-secondary whitespace-nowrap tabular-nums text-xs">
                        {new Date(r.created_at).toLocaleDateString('id-ID')}
                      </td>
                      <td className="px-5 py-3.5">
                        <div className="flex items-center gap-1.5">
                          <button
                            onClick={() => sendWhatsAppReminder(r.phone, r.display_name)}
                            title="Kirim WA Reminder"
                            className="inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg text-xs font-semibold bg-emerald-50 text-emerald-700 border border-emerald-200
                              hover:bg-emerald-100 transition-colors duration-150 cursor-pointer active:scale-[0.98]"
                          >
                            <ChatBubbleLeftIcon className="w-3.5 h-3.5" />
                            WA
                          </button>
                          <button
                            onClick={() => setEditPhoneDialog({ open: true, id: r.id, currentPhone: r.phone, newPhone: r.phone, type: 'pre_registered' })}
                            title="Ubah No HP"
                            className="p-2 text-text-tertiary hover:text-primary hover:bg-primary-50 rounded-lg transition-colors duration-150 cursor-pointer active:scale-[0.98]"
                          >
                            <PhoneIcon className="w-4 h-4" />
                          </button>
                          <button
                            onClick={() => handleDeletePreReg(r.id, r.display_name)}
                            title="Hapus"
                            className="p-2 text-text-tertiary hover:text-error hover:bg-red-50 rounded-lg transition-colors duration-150 cursor-pointer active:scale-[0.98]"
                          >
                            <TrashIcon className="w-4 h-4" />
                          </button>
                        </div>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>
      ) : (
        /* Active Residents Table */
        <div className="bg-white rounded-xl border border-border shadow-card overflow-hidden">
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-slate-50/60">
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Nama</th>
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Unit</th>
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Status</th>
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Role</th>
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Bergabung</th>
                  <th className="px-5 py-3 text-left text-xs font-semibold text-text-tertiary uppercase tracking-wider">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border-light">
                {filtered.length === 0 && !(showPreRegInAll && filteredPreReg.length > 0) ? (
                  <tr>
                    <td colSpan={6} className="px-5 py-10 text-center text-text-tertiary text-sm">
                      Tidak ada data
                    </td>
                  </tr>
                ) : (
                  <>
                    {filtered.map((r) => (
                      <tr key={r.id} className="hover:bg-slate-50/50 transition-colors duration-100">
                        <td className="px-5 py-3.5">
                          <div className="flex items-center gap-2.5">
                            <div className="w-8 h-8 rounded-full bg-primary/10 flex items-center justify-center shrink-0 text-xs font-bold text-primary">
                              {r.display_name.charAt(0).toUpperCase()}
                            </div>
                            <div>
                              <p className="text-sm font-semibold text-text-primary">{r.display_name}</p>
                              <p className="text-xs text-text-tertiary mt-0.5">{r.phone}</p>
                            </div>
                          </div>
                        </td>
                        <td className="px-5 py-3.5 text-text-secondary">{r.unit_label}</td>
                        <td className="px-5 py-3.5">{statusBadge(r.status)}</td>
                        <td className="px-5 py-3.5">
                          <div className="flex flex-wrap gap-1">
                            {r.roles.map((role) => (
                              <span key={role} className="text-[11px] font-medium bg-surface-variant text-text-secondary px-2 py-0.5 rounded-md border border-border">
                                {role}
                              </span>
                            ))}
                          </div>
                        </td>
                        <td className="px-5 py-3.5 text-text-secondary whitespace-nowrap tabular-nums text-xs">
                          {new Date(r.created_at).toLocaleDateString('id-ID')}
                        </td>
                        <td className="px-5 py-3.5">
                          <div className="flex items-center gap-1.5">
                            {r.status === 'pending' && (
                              <>
                                <button
                                  onClick={() => { approveResident(r.id).then(loadResidents); }}
                                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold bg-emerald-500 text-white
                                    hover:bg-emerald-600 shadow-sm transition-all duration-150 cursor-pointer active:scale-[0.98]"
                                >
                                  <CheckCircleIcon className="w-3.5 h-3.5" />
                                  Setujui
                                </button>
                                <button
                                  onClick={() => { rejectResident(r.id).then(loadResidents); }}
                                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold bg-white text-error border border-border
                                    hover:border-red-200 hover:bg-red-50 transition-all duration-150 cursor-pointer active:scale-[0.98]"
                                >
                                  <XMarkIcon className="w-3.5 h-3.5" />
                                  Tolak
                                </button>
                              </>
                            )}
                            {r.status === 'active' && (
                              <>
                                <button
                                  onClick={() => setRoleDialog({ open: true, userId: r.id, name: r.display_name, phone: r.phone, currentRoles: r.roles })}
                                  title="Ubah Role"
                                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold bg-white text-text-secondary border border-border
                                    hover:border-primary hover:text-primary transition-all duration-150 cursor-pointer active:scale-[0.98]"
                                >
                                  <ShieldCheckIcon className="w-3.5 h-3.5" />
                                  Role
                                </button>
                                <button
                                  onClick={() => handleResetPassword(r.id, r.display_name)}
                                  title="Reset Password"
                                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold bg-white text-amber-600 border border-border
                                    hover:border-amber-300 hover:bg-amber-50 transition-all duration-150 cursor-pointer active:scale-[0.98]"
                                >
                                  <KeyIcon className="w-3.5 h-3.5" />
                                  Reset
                                </button>
                                <button
                                  onClick={() => { suspendResident(r.id).then(loadResidents); }}
                                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold bg-white text-amber-600 border border-amber-200
                                    hover:bg-amber-50 transition-all duration-150 cursor-pointer active:scale-[0.98]"
                                >
                                  <NoSymbolIcon className="w-3.5 h-3.5" />
                                  Suspend
                                </button>
                              </>
                            )}
                            {r.status === 'suspended' && (
                              <button
                                onClick={() => { reactivateResident(r.id).then(loadResidents); }}
                                className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold bg-emerald-500 text-white
                                  hover:bg-emerald-600 shadow-sm transition-all duration-150 cursor-pointer active:scale-[0.98]"
                              >
                                <CheckCircleIcon className="w-3.5 h-3.5" />
                                Aktifkan
                              </button>
                            )}
                          </div>
                        </td>
                      </tr>
                    ))}
                    {showPreRegInAll && filteredPreReg.map((r) => (
                      <tr key={`pre-${r.id}`} className="hover:bg-slate-50/50 transition-colors duration-100">
                        <td className="px-5 py-3.5">
                          <div className="flex items-center gap-2.5">
                            <div className="w-8 h-8 rounded-full bg-blue-50 border border-blue-100 flex items-center justify-center shrink-0">
                              <span className="text-xs font-bold text-blue-600">{r.display_name.charAt(0).toUpperCase()}</span>
                            </div>
                            <div>
                              <p className="text-sm font-semibold text-text-primary">{r.display_name}</p>
                              <p className="text-xs text-text-tertiary mt-0.5">{r.phone}</p>
                            </div>
                          </div>
                        </td>
                        <td className="px-5 py-3.5 text-text-secondary">{r.unit_label}</td>
                        <td className="px-5 py-3.5">
                          <span className="inline-flex items-center gap-1.5 text-xs font-semibold px-2.5 py-1 rounded-lg bg-blue-500/10 text-blue-600">
                            <span className="w-1.5 h-1.5 rounded-full bg-blue-500" />
                            Belum Klaim
                          </span>
                        </td>
                        <td className="px-5 py-3.5">
                          <span className="text-[11px] font-medium bg-surface-variant text-text-secondary px-2 py-0.5 rounded-md border border-border">
                            {r.role_name}
                          </span>
                        </td>
                        <td className="px-5 py-3.5 text-text-secondary whitespace-nowrap tabular-nums text-xs">
                          {new Date(r.created_at).toLocaleDateString('id-ID')}
                        </td>
                        <td className="px-5 py-3.5">
                          <div className="flex items-center gap-1.5">
                            <button
                              onClick={() => sendWhatsAppReminder(r.phone, r.display_name)}
                              className="inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg text-xs font-semibold bg-emerald-50 text-emerald-700 border border-emerald-200
                                hover:bg-emerald-100 transition-colors duration-150 cursor-pointer active:scale-[0.98]"
                            >
                              <ChatBubbleLeftIcon className="w-3.5 h-3.5" />
                              WA
                            </button>
                            <button
                              onClick={() => setEditPhoneDialog({ open: true, id: r.id, currentPhone: r.phone, newPhone: r.phone, type: 'pre_registered' })}
                              className="p-2 text-text-tertiary hover:text-primary hover:bg-primary-50 rounded-lg transition-colors duration-150 cursor-pointer active:scale-[0.98]"
                            >
                              <PhoneIcon className="w-4 h-4" />
                            </button>
                            <button
                              onClick={() => handleDeletePreReg(r.id, r.display_name)}
                              className="p-2 text-text-tertiary hover:text-error hover:bg-red-50 rounded-lg transition-colors duration-150 cursor-pointer active:scale-[0.98]"
                            >
                              <TrashIcon className="w-4 h-4" />
                            </button>
                          </div>
                        </td>
                      </tr>
                    ))}
                  </>
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Confirm Dialog */}
      <ConfirmDialog
        open={confirmDialog.open}
        onClose={() => setConfirmDialog((d) => ({ ...d, open: false }))}
        onConfirm={confirmDialog.onConfirm}
        title={confirmDialog.title}
        message={confirmDialog.message}
        variant={confirmDialog.variant}
        loading={dialogLoading}
      />

      {/* Edit Phone Dialog */}
      {editPhoneDialog.open && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 animate-backdrop-fade">
          <div className="fixed inset-0 bg-black/60 backdrop-blur-sm" onClick={() => setEditPhoneDialog((d) => ({ ...d, open: false }))} />
          <div className="relative bg-white rounded-2xl p-6 shadow-[0_24px_80px_rgba(0,0,0,0.18)] w-full max-w-sm mx-4 animate-modal-scale">
            <div className="flex items-center justify-between mb-1">
              <h3 className="text-lg font-bold text-text-primary tracking-tight">Ubah No HP</h3>
              <button
                onClick={() => setEditPhoneDialog((d) => ({ ...d, open: false }))}
                className="p-1.5 text-text-tertiary hover:text-text-primary hover:bg-slate-100 rounded-lg transition-colors cursor-pointer active:scale-95"
              >
                <XMarkIcon className="w-5 h-5" />
              </button>
            </div>
            <p className="text-sm text-text-secondary">No HP saat ini: <span className="font-medium text-text-primary">{editPhoneDialog.currentPhone}</span></p>
            <input
              type="tel"
              value={editPhoneDialog.newPhone}
              onChange={(e) => setEditPhoneDialog((d) => ({ ...d, newPhone: e.target.value }))}
              placeholder="No HP baru"
              className="w-full mt-3 px-4 py-2.5 border border-slate-200/90 bg-slate-50/60 rounded-xl text-sm text-text-primary
                focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                transition-all duration-200"
            />
            <div className="mt-4 flex gap-3 justify-end">
              <button
                onClick={() => setEditPhoneDialog((d) => ({ ...d, open: false }))}
                className="px-5 py-2.5 text-sm font-semibold text-text-secondary border border-border rounded-xl
                  hover:bg-slate-50 transition-all duration-150 cursor-pointer active:scale-[0.98]"
              >
                Batal
              </button>
              <button
                onClick={handleSavePhone}
                disabled={dialogLoading || editPhoneDialog.newPhone === editPhoneDialog.currentPhone}
                className="px-5 py-2.5 text-sm font-semibold text-white bg-primary rounded-xl
                  hover:bg-primary-dark disabled:opacity-50 cursor-pointer transition-all duration-150 active:scale-[0.98]"
              >
                {dialogLoading ? 'Menyimpan...' : 'Simpan'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Manage Role Dialog */}
      {roleDialog.open && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 animate-backdrop-fade">
          <div className="fixed inset-0 bg-black/60 backdrop-blur-sm" onClick={() => setRoleDialog((d) => ({ ...d, open: false }))} />
          <div className="relative bg-white rounded-2xl p-6 shadow-[0_24px_80px_rgba(0,0,0,0.18)] w-full max-w-md mx-4 animate-modal-scale max-h-[85vh] flex flex-col">
            <div className="flex items-center justify-between mb-1">
              <h3 className="text-lg font-bold text-text-primary tracking-tight">Ubah Role</h3>
              <button
                onClick={() => setRoleDialog((d) => ({ ...d, open: false }))}
                className="p-1.5 text-text-tertiary hover:text-text-primary hover:bg-slate-100 rounded-lg transition-colors cursor-pointer active:scale-95"
              >
                <XMarkIcon className="w-5 h-5" />
              </button>
            </div>
            <p className="text-sm text-text-secondary mb-4">{roleDialog.name}</p>

            <div className="flex-1 overflow-y-auto space-y-1.5 mb-4">
              {roleDefs.length === 0 ? (
                <p className="text-sm text-text-tertiary">Belum ada definisi role di tenant ini.</p>
              ) : (
                roleDefs.map((def) => {
                  const has = roleDialog.currentRoles.includes(def.role_name);
                  return (
                    <button
                      key={def.role_name}
                      onClick={() => toggleUserRole(roleDialog.userId, def.role_name, has)}
                      disabled={roleSaving}
                      className={`w-full flex items-center justify-between px-4 py-3 rounded-xl border text-left transition-all duration-150 cursor-pointer disabled:opacity-50 active:scale-[0.98] ${
                        has ? 'border-primary bg-primary-50' : 'border-border hover:bg-slate-50'
                      }`}
                    >
                      <div>
                        <p className="text-sm font-semibold text-text-primary">{def.display_name}</p>
                        <p className="text-xs text-text-tertiary">{def.role_name}</p>
                      </div>
                      {has ? (
                        <span className="inline-flex items-center gap-1 text-xs font-semibold text-primary">
                          <ShieldCheckIcon className="w-4 h-4" />
                          Aktif
                        </span>
                      ) : (
                        <span className="text-xs text-text-tertiary">Tambah</span>
                      )}
                    </button>
                  );
                })
              )}
            </div>

            {/* Admin panel info */}
            {(roleDialog.currentRoles.includes('admin') || roleDialog.currentRoles.includes('super_admin')) && (
              <div className="mb-4 p-4 bg-blue-50 border border-blue-100 rounded-xl">
                <p className="text-xs font-bold text-blue-800 mb-1">Akses Admin Panel</p>
                <p className="text-xs text-blue-700 leading-relaxed">
                  Warga ini bisa login ke admin panel (web) menggunakan:
                </p>
                <div className="mt-2 space-y-1.5 text-xs">
                  <div className="flex items-center gap-2">
                    <span className="text-blue-600 w-14 flex-shrink-0">Email</span>
                    <code className="bg-white px-1.5 py-0.5 rounded border border-blue-100 text-blue-900 select-all">
                      {roleDialog.phone}@tetangga.app
                    </code>
                  </div>
                  <div className="flex items-center gap-2">
                    <span className="text-blue-600 w-14 flex-shrink-0">Password</span>
                    <span className="text-blue-700">password aplikasi mobile</span>
                  </div>
                </div>
                <p className="text-[11px] text-blue-600 mt-2">
                  Klik &quot;Reset Password&quot; untuk set ulang jika warga lupa.
                </p>
              </div>
            )}

            <div className="flex justify-end">
              <button
                onClick={() => setRoleDialog((d) => ({ ...d, open: false }))}
                className="px-5 py-2.5 text-sm font-semibold text-text-secondary border border-border rounded-xl
                  hover:bg-slate-50 transition-all duration-150 cursor-pointer active:scale-[0.98]"
              >
                Selesai
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
