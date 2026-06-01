'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import type { Profile, PreRegisteredResident } from '@/types';
import { MagnifyingGlassIcon, UserPlusIcon, PhoneIcon, KeyIcon, TrashIcon, ChatBubbleLeftIcon, ShieldCheckIcon } from '@heroicons/react/24/outline';
import Link from 'next/link';
import { approveResident, rejectResident, suspendResident, reactivateResident, assignRole, removeRole } from './actions';
import { deletePreRegistered, updatePreRegisteredPhone, resetResidentPassword } from './add/actions';
import { ConfirmDialog } from '@/components/confirm-dialog';
import { NoTenantSelected } from '@/components/no-tenant-selected';

type StatusFilter = 'all' | 'active' | 'pending' | 'suspended' | 'unclaimed';

interface ResidentRow extends Profile {
  roles: string[];
}

interface RoleDefinition {
  role_name: string;
  display_name: string;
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
    open: boolean;
    title: string;
    message: string;
    variant: 'primary' | 'destructive';
    onConfirm: () => void;
  }>({ open: false, title: '', message: '', variant: 'primary', onConfirm: () => {} });
  const [dialogLoading, setDialogLoading] = useState(false);

  // Edit phone dialog
  const [editPhoneDialog, setEditPhoneDialog] = useState<{
    open: boolean;
    id: string;
    currentPhone: string;
    newPhone: string;
    type: 'pre_registered' | 'active';
  }>({ open: false, id: '', currentPhone: '', newPhone: '', type: 'pre_registered' });

  // Available role definitions for this tenant
  const [roleDefs, setRoleDefs] = useState<RoleDefinition[]>([]);

  // Manage-role dialog
  const [roleDialog, setRoleDialog] = useState<{
    open: boolean;
    userId: string;
    name: string;
    phone: string;
    currentRoles: string[];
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

    // Load available role definitions for this tenant (for the role manager)
    const { data: defs } = await supabase
      .from('role_definitions')
      .select('role_name, display_name')
      .eq('tenant_id', tenantId)
      .order('role_name');
    setRoleDefs((defs as RoleDefinition[]) ?? []);

    setLoading(false);
  }

  // Keep old loadResidents for backward compat with action callbacks
  const loadResidents = loadData;

  const filtered = filter === 'unclaimed'
    ? [] // handled separately
    : residents.filter(r => {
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

  // For "all" tab, also include pre-registered as virtual rows
  const showPreRegInAll = filter === 'all';

  const filteredPreReg = preRegistered.filter(r => {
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
    active: residents.filter(r => r.status === 'active').length,
    pending: residents.filter(r => r.status === 'pending').length,
    suspended: residents.filter(r => r.status === 'suspended').length,
    unclaimed: preRegistered.length,
  };

  const tabs: { key: StatusFilter; label: string }[] = [
    { key: 'all', label: `Semua (${counts.all})` },
    { key: 'active', label: `Aktif (${counts.active})` },
    { key: 'pending', label: `Pending (${counts.pending})` },
    { key: 'unclaimed', label: `Belum Klaim (${counts.unclaimed})` },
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

  if (!tenantId && !loading) {
    return <NoTenantSelected />;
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

  function handleDeletePreReg(id: string, name: string) {
    setConfirmDialog({
      open: true,
      title: 'Hapus Warga',
      message: `Hapus "${name}" dari daftar pra-registrasi? Warga ini belum mengklaim akunnya.`,
      variant: 'destructive',
      onConfirm: async () => {
        setDialogLoading(true);
        try {
          await deletePreRegistered(id);
          await loadData();
        } finally {
          setDialogLoading(false);
          setConfirmDialog(d => ({ ...d, open: false }));
        }
      },
    });
  }

  function handleResetPassword(userId: string, name: string) {
    setConfirmDialog({
      open: true,
      title: 'Reset Password',
      message: `Reset password untuk "${name}"? Warga harus set password ulang saat login berikutnya.`,
      variant: 'destructive',
      onConfirm: async () => {
        setDialogLoading(true);
        try {
          await resetResidentPassword(userId);
          await loadData();
        } finally {
          setDialogLoading(false);
          setConfirmDialog(d => ({ ...d, open: false }));
        }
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
      setEditPhoneDialog(d => ({ ...d, open: false }));
    } catch (err) {
      alert(err instanceof Error ? err.message : 'Gagal update No HP');
    } finally {
      setDialogLoading(false);
    }
  }

  /// Toggle a single role for the user in the role dialog. Assign if not
  /// present, remove if present. Reloads data after each change so the badge
  /// and dialog stay in sync.
  async function toggleUserRole(userId: string, roleName: string, currentlyHas: boolean) {
    setRoleSaving(true);
    try {
      if (currentlyHas) {
        await removeRole(userId, roleName);
      } else {
        await assignRole(userId, roleName);
      }
      await loadData();
      // Refresh the dialog's currentRoles from the freshly loaded data.
      setRoleDialog(d => {
        const next = currentlyHas
          ? d.currentRoles.filter(r => r !== roleName)
          : [...d.currentRoles, roleName];
        return { ...d, currentRoles: next };
      });
    } catch (err) {
      alert(err instanceof Error ? err.message : 'Gagal mengubah role');
    } finally {
      setRoleSaving(false);
    }
  }

  function sendWhatsAppReminder(phone: string, displayName: string) {
    // Convert 08xx to 628xx for wa.me link
    const waPhone = phone.startsWith('0') ? '62' + phone.slice(1) : phone;
    const message = encodeURIComponent(
      `Halo ${displayName}, akun Tetangga App Anda sudah didaftarkan oleh admin RT. ` +
      `Silakan download aplikasi Tetangga dan login menggunakan No HP ${phone} untuk mengaktifkan akun Anda. Terima kasih!`
    );
    window.open(`https://wa.me/${waPhone}?text=${message}`, '_blank');
  }

  return (
    <div className="space-y-5 animate-fade-in">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-xl font-semibold text-text-primary">Kelola Warga</h1>
          <p className="text-sm text-text-secondary mt-0.5">
            Daftar warga terdaftar di komunitas
          </p>
        </div>
        <Link
          href="/residents/add"
          className="flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn
            hover:bg-primary-dark transition-colors cursor-pointer"
        >
          <UserPlusIcon className="w-4 h-4" />
          Tambah Warga
        </Link>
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
      <div className="flex gap-1 border-b border-border overflow-x-auto">
        {tabs.map(tab => (
          <button
            key={tab.key}
            onClick={() => setFilter(tab.key)}
            className={`px-4 py-2.5 text-sm font-medium border-b-2 transition-colors duration-150 cursor-pointer whitespace-nowrap ${
              filter === tab.key
                ? 'border-primary text-primary'
                : 'border-transparent text-text-secondary hover:text-text-primary'
            }`}
          >
            {tab.label}
          </button>
        ))}
      </div>

      {/* Unclaimed tab - Pre-registered residents */}
      {filter === 'unclaimed' ? (
        <div className="bg-white rounded-card border border-border shadow-card overflow-hidden">
          <div className="px-5 py-3 border-b border-border bg-surface-sunken">
            <p className="text-xs text-text-tertiary">
              Warga yang sudah didaftarkan admin tapi belum download app & set password
            </p>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-surface-sunken">
                  <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Nama</th>
                  <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Unit</th>
                  <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">No HP</th>
                  <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Role</th>
                  <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Didaftarkan</th>
                  <th className="text-left px-5 py-3 font-medium text-text-secondary text-xs uppercase tracking-wider">Aksi</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-divider">
                {filteredPreReg.length === 0 ? (
                  <tr>
                    <td colSpan={6} className="px-5 py-10 text-center text-text-tertiary">
                      Tidak ada warga yang belum klaim
                    </td>
                  </tr>
                ) : (
                  filteredPreReg.map(r => (
                    <tr key={r.id} className="hover:bg-surface-sunken transition-colors duration-100">
                      <td className="px-5 py-3.5">
                        <p className="font-medium text-text-primary">{r.display_name}</p>
                      </td>
                      <td className="px-5 py-3.5 text-text-secondary">{r.unit_label}</td>
                      <td className="px-5 py-3.5 text-text-secondary tabular-nums">{r.phone}</td>
                      <td className="px-5 py-3.5">
                        <span className="text-xs bg-surface-variant text-text-secondary px-2 py-0.5 rounded-pill font-medium">
                          {r.role_name}
                        </span>
                      </td>
                      <td className="px-5 py-3.5 text-text-secondary whitespace-nowrap tabular-nums">
                        {new Date(r.created_at).toLocaleDateString('id-ID')}
                      </td>
                      <td className="px-5 py-3.5">
                        <div className="flex gap-1">
                          <button
                            onClick={() => sendWhatsAppReminder(r.phone, r.display_name)}
                            title="Kirim WA Reminder"
                            className="p-1.5 text-text-tertiary hover:text-green-600 hover:bg-green-50 rounded transition-colors cursor-pointer"
                          >
                            <ChatBubbleLeftIcon className="w-4 h-4" />
                          </button>
                          <button
                            onClick={() => setEditPhoneDialog({
                              open: true,
                              id: r.id,
                              currentPhone: r.phone,
                              newPhone: r.phone,
                              type: 'pre_registered',
                            })}
                            title="Ubah No HP"
                            className="p-1.5 text-text-tertiary hover:text-primary hover:bg-primary/5 rounded transition-colors cursor-pointer"
                          >
                            <PhoneIcon className="w-4 h-4" />
                          </button>
                          <button
                            onClick={() => handleDeletePreReg(r.id, r.display_name)}
                            title="Hapus"
                            className="p-1.5 text-text-tertiary hover:text-error hover:bg-error/5 rounded transition-colors cursor-pointer"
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
        /* Active residents table */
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
                {filtered.length === 0 && !(showPreRegInAll && filteredPreReg.length > 0) ? (
                  <tr>
                    <td colSpan={6} className="px-5 py-10 text-center text-text-tertiary">
                      Tidak ada data
                    </td>
                  </tr>
                ) : (
                  <>
                    {filtered.map(r => (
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
                                <button onClick={() => { approveResident(r.id).then(loadResidents); }} className="text-xs px-2 py-1 bg-emerald-50 text-emerald-700 rounded hover:bg-emerald-100 cursor-pointer">Approve</button>
                                <button onClick={() => { rejectResident(r.id).then(loadResidents); }} className="text-xs px-2 py-1 bg-red-50 text-red-700 rounded hover:bg-red-100 cursor-pointer">Reject</button>
                              </>
                            )}
                            {r.status === 'active' && (
                              <>
                                <button
                                  onClick={() => setRoleDialog({ open: true, userId: r.id, name: r.display_name, phone: r.phone, currentRoles: r.roles })}
                                  title="Ubah Role"
                                  className="p-1.5 text-text-tertiary hover:text-primary hover:bg-primary/5 rounded transition-colors cursor-pointer"
                                >
                                  <ShieldCheckIcon className="w-4 h-4" />
                                </button>
                                <button
                                  onClick={() => handleResetPassword(r.id, r.display_name)}
                                  title="Reset Password"
                                  className="p-1.5 text-text-tertiary hover:text-amber-600 hover:bg-amber-50 rounded transition-colors cursor-pointer"
                                >
                                  <KeyIcon className="w-4 h-4" />
                                </button>
                                <button onClick={() => { suspendResident(r.id).then(loadResidents); }} className="text-xs px-2 py-1 bg-amber-50 text-amber-700 rounded hover:bg-amber-100 cursor-pointer">Suspend</button>
                              </>
                            )}
                            {r.status === 'suspended' && (
                              <button onClick={() => { reactivateResident(r.id).then(loadResidents); }} className="text-xs px-2 py-1 bg-emerald-50 text-emerald-700 rounded hover:bg-emerald-100 cursor-pointer">Aktifkan</button>
                            )}
                          </div>
                        </td>
                      </tr>
                    ))}
                    {showPreRegInAll && filteredPreReg.map(r => (
                      <tr key={`pre-${r.id}`} className="hover:bg-surface-sunken transition-colors duration-100">
                        <td className="px-5 py-3.5">
                          <div>
                            <p className="font-medium text-text-primary">{r.display_name}</p>
                            <p className="text-xs text-text-tertiary mt-0.5">{r.phone}</p>
                          </div>
                        </td>
                        <td className="px-5 py-3.5 text-text-secondary">{r.unit_label}</td>
                        <td className="px-5 py-3.5">
                          <span className="inline-flex px-2 py-0.5 text-xs font-medium rounded-pill bg-blue-50 text-blue-700 border border-blue-200">
                            Belum Klaim
                          </span>
                        </td>
                        <td className="px-5 py-3.5">
                          <span className="text-xs bg-surface-variant text-text-secondary px-2 py-0.5 rounded-pill font-medium">
                            {r.role_name}
                          </span>
                        </td>
                        <td className="px-5 py-3.5 text-text-secondary whitespace-nowrap tabular-nums">
                          {new Date(r.created_at).toLocaleDateString('id-ID')}
                        </td>
                        <td className="px-5 py-3.5">
                          <div className="flex gap-1">
                            <button
                              onClick={() => sendWhatsAppReminder(r.phone, r.display_name)}
                              title="Kirim WA Reminder"
                              className="p-1.5 text-text-tertiary hover:text-green-600 hover:bg-green-50 rounded transition-colors cursor-pointer"
                            >
                              <ChatBubbleLeftIcon className="w-4 h-4" />
                            </button>
                            <button
                              onClick={() => setEditPhoneDialog({
                                open: true,
                                id: r.id,
                                currentPhone: r.phone,
                                newPhone: r.phone,
                                type: 'pre_registered',
                              })}
                              title="Ubah No HP"
                              className="p-1.5 text-text-tertiary hover:text-primary hover:bg-primary/5 rounded transition-colors cursor-pointer"
                            >
                              <PhoneIcon className="w-4 h-4" />
                            </button>
                            <button
                              onClick={() => handleDeletePreReg(r.id, r.display_name)}
                              title="Hapus"
                              className="p-1.5 text-text-tertiary hover:text-error hover:bg-error/5 rounded transition-colors cursor-pointer"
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
        onClose={() => setConfirmDialog(d => ({ ...d, open: false }))}
        onConfirm={confirmDialog.onConfirm}
        title={confirmDialog.title}
        message={confirmDialog.message}
        variant={confirmDialog.variant}
        loading={dialogLoading}
      />

      {/* Edit Phone Dialog */}
      {editPhoneDialog.open && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/30" onClick={() => setEditPhoneDialog(d => ({ ...d, open: false }))} />
          <div className="relative bg-white rounded-card p-6 shadow-card-elevated w-full max-w-sm mx-4">
            <h3 className="text-base font-semibold text-text-primary">Ubah No HP</h3>
            <p className="text-sm text-text-secondary mt-1">No HP saat ini: {editPhoneDialog.currentPhone}</p>
            <input
              type="tel"
              value={editPhoneDialog.newPhone}
              onChange={(e) => setEditPhoneDialog(d => ({ ...d, newPhone: e.target.value }))}
              placeholder="No HP baru"
              className="w-full mt-3 px-3 py-2.5 border border-border rounded-btn text-sm
                focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary"
            />
            <div className="mt-4 flex gap-3 justify-end">
              <button
                onClick={() => setEditPhoneDialog(d => ({ ...d, open: false }))}
                className="px-4 py-2 text-sm font-medium text-text-secondary border border-border rounded-btn hover:bg-surface-variant cursor-pointer"
              >
                Batal
              </button>
              <button
                onClick={handleSavePhone}
                disabled={dialogLoading || editPhoneDialog.newPhone === editPhoneDialog.currentPhone}
                className="px-4 py-2 text-sm font-medium text-white bg-primary rounded-btn hover:bg-primary-dark disabled:opacity-50 cursor-pointer"
              >
                {dialogLoading ? 'Menyimpan...' : 'Simpan'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Manage Role Dialog */}
      {roleDialog.open && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/30" onClick={() => setRoleDialog(d => ({ ...d, open: false }))} />
          <div className="relative bg-white rounded-card p-6 shadow-card-elevated w-full max-w-sm mx-4">
            <h3 className="text-base font-semibold text-text-primary">Ubah Role</h3>
            <p className="text-sm text-text-secondary mt-1">{roleDialog.name}</p>

            <div className="mt-4 space-y-1.5 max-h-72 overflow-y-auto">
              {roleDefs.length === 0 ? (
                <p className="text-sm text-text-tertiary">Belum ada definisi role di tenant ini.</p>
              ) : (
                roleDefs.map(def => {
                  const has = roleDialog.currentRoles.includes(def.role_name);
                  return (
                    <button
                      key={def.role_name}
                      onClick={() => toggleUserRole(roleDialog.userId, def.role_name, has)}
                      disabled={roleSaving}
                      className={`w-full flex items-center justify-between px-3 py-2.5 rounded-btn border text-left transition-colors cursor-pointer disabled:opacity-50 ${
                        has ? 'border-primary bg-primary/5' : 'border-border hover:bg-surface-variant'
                      }`}
                    >
                      <div>
                        <p className="text-sm font-medium text-text-primary">{def.display_name}</p>
                        <p className="text-xs text-text-tertiary">{def.role_name}</p>
                      </div>
                      {has ? (
                        <span className="inline-flex items-center gap-1 text-xs font-medium text-primary">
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

            <p className="text-xs text-text-tertiary mt-3">
              Klik role untuk menambah atau menghapus. Perubahan langsung tersimpan.
            </p>

            {/* Admin panel login info — shown when user has admin/super_admin */}
            {(roleDialog.currentRoles.includes('admin') || roleDialog.currentRoles.includes('super_admin')) && (
              <div className="mt-4 p-3 bg-blue-50 border border-blue-100 rounded-btn">
                <p className="text-xs font-semibold text-blue-800 mb-1">Akses Admin Panel</p>
                <p className="text-xs text-blue-700 leading-relaxed">
                  Warga ini sekarang bisa login ke admin panel (web) menggunakan:
                </p>
                <div className="mt-2 space-y-1 text-xs">
                  <div className="flex items-center gap-2">
                    <span className="text-blue-600 w-16 flex-shrink-0">Email</span>
                    <code className="bg-white px-1.5 py-0.5 rounded border border-blue-100 text-blue-900 select-all">
                      {roleDialog.phone}@tetangga.app
                    </code>
                  </div>
                  <div className="flex items-center gap-2">
                    <span className="text-blue-600 w-16 flex-shrink-0">Password</span>
                    <span className="text-blue-700">password yang dipakai di aplikasi mobile</span>
                  </div>
                </div>
                <p className="text-[11px] text-blue-600 mt-2">
                  Kalau warga belum tahu/lupa password, klik &quot;Reset Password&quot; di kolom Aksi untuk set ulang.
                </p>
              </div>
            )}

            <div className="mt-4 flex justify-end">
              <button
                onClick={() => setRoleDialog(d => ({ ...d, open: false }))}
                className="px-4 py-2 text-sm font-medium text-text-secondary border border-border rounded-btn hover:bg-surface-variant cursor-pointer"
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
