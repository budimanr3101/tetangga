'use client';

import { useEffect, useState, Fragment } from 'react';
import { createClient } from '@/lib/supabase/client';
import Link from 'next/link';
import {
  PlusIcon,
  PencilSquareIcon,
  NoSymbolIcon,
  EyeIcon,
  EyeSlashIcon,
  TrashIcon,
  ExclamationTriangleIcon,
  BuildingOfficeIcon,
  UsersIcon,
  QrCodeIcon,
  CheckIcon,
  ArrowPathIcon,
} from '@heroicons/react/24/outline';
import { Dialog, Transition } from '@headlessui/react';
import { ConfirmDialog } from '@/components/confirm-dialog';

interface TenantRow {
  id: string;
  name: string;
  community_type: string;
  invite_code: string;
  created_at: string;
  settings: Record<string, unknown>;
  resident_count?: number;
}

const TYPE_LABELS: Record<string, string> = {
  cluster: 'Cluster',
  apartment: 'Apartemen',
  kampung: 'Kampung',
};

const COMMUNITY_TYPES = [
  { value: 'cluster', label: 'Cluster' },
  { value: 'apartment', label: 'Apartemen' },
  { value: 'kampung', label: 'Kampung' },
];

function isDeactivated(tenant: TenantRow): boolean {
  return !!tenant.settings?.deactivated_at;
}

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

export default function PlatformTenantsPage() {
  const [tenants, setTenants] = useState<TenantRow[]>([]);
  const [loading, setLoading] = useState(true);
  const [showDeactivated, setShowDeactivated] = useState(false);

  // Edit modal state
  const [editModalOpen, setEditModalOpen] = useState(false);
  const [editTenant, setEditTenant] = useState<TenantRow | null>(null);
  const [editForm, setEditForm] = useState({ name: '', community_type: '', invite_code: '' });
  const [editLoading, setEditLoading] = useState(false);
  const [editError, setEditError] = useState('');

  // Deactivate confirm state
  const [deactivateDialogOpen, setDeactivateDialogOpen] = useState(false);
  const [deactivateTarget, setDeactivateTarget] = useState<TenantRow | null>(null);
  const [deactivateLoading, setDeactivateLoading] = useState(false);

  // Hard delete state
  const [deleteModalOpen, setDeleteModalOpen] = useState(false);
  const [deleteTarget, setDeleteTarget] = useState<TenantRow | null>(null);
  const [deleteConfirmText, setDeleteConfirmText] = useState('');
  const [deleteLoading, setDeleteLoading] = useState(false);
  const [deleteError, setDeleteError] = useState('');

  useEffect(() => { load(); }, []);

  async function load() {
    const supabase = createClient();

    const { data } = await supabase
      .from('tenants')
      .select('id, name, community_type, invite_code, created_at, settings')
      .order('created_at', { ascending: false });

    const { data: counts } = await supabase.from('profiles').select('tenant_id').eq('status', 'active');

    const countMap = new Map<string, number>();
    (counts ?? []).forEach((p: { tenant_id: string }) => {
      countMap.set(p.tenant_id, (countMap.get(p.tenant_id) ?? 0) + 1);
    });

    const tenantList: TenantRow[] = (data ?? []).map((t: TenantRow) => ({
      ...t,
      settings: t.settings ?? {},
      resident_count: countMap.get(t.id) ?? 0,
    }));

    setTenants(tenantList);
    setLoading(false);
  }

  const visibleTenants = showDeactivated ? tenants : tenants.filter(t => !isDeactivated(t));

  const activeCount = tenants.filter(t => !isDeactivated(t)).length;
  const deactivatedCount = tenants.filter(t => isDeactivated(t)).length;
  const totalResidents = tenants.reduce((sum, t) => sum + (t.resident_count ?? 0), 0);

  function openEditModal(tenant: TenantRow) {
    setEditTenant(tenant);
    setEditForm({ name: tenant.name, community_type: tenant.community_type, invite_code: tenant.invite_code });
    setEditError('');
    setEditModalOpen(true);
  }

  async function handleEditSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!editTenant) return;

    if (!editForm.name.trim()) { setEditError('Nama tenant wajib diisi'); return; }
    if (!editForm.invite_code.trim()) { setEditError('Kode undangan wajib diisi'); return; }

    setEditLoading(true);
    setEditError('');

    const supabase = createClient();
    const { error } = await supabase.from('tenants').update({
      name: editForm.name.trim(),
      community_type: editForm.community_type,
      invite_code: editForm.invite_code.trim(),
    }).eq('id', editTenant.id);

    if (error) {
      setEditError(error.message);
      setEditLoading(false);
      return;
    }

    setTenants(prev => prev.map(t => t.id === editTenant.id
      ? { ...t, name: editForm.name.trim(), community_type: editForm.community_type, invite_code: editForm.invite_code.trim() }
      : t
    ));
    setEditLoading(false);
    setEditModalOpen(false);
  }

  function openDeactivateDialog(tenant: TenantRow) {
    setDeactivateTarget(tenant);
    setDeactivateDialogOpen(true);
  }

  async function handleDeactivate() {
    if (!deactivateTarget) return;
    setDeactivateLoading(true);

    const supabase = createClient();
    const updatedSettings = { ...deactivateTarget.settings, deactivated_at: new Date().toISOString() };
    const { error } = await supabase.from('tenants').update({ settings: updatedSettings }).eq('id', deactivateTarget.id);

    if (error) { setDeactivateLoading(false); return; }

    setTenants(prev => prev.map(t => t.id === deactivateTarget.id ? { ...t, settings: updatedSettings } : t));
    setDeactivateLoading(false);
    setDeactivateDialogOpen(false);
    setDeactivateTarget(null);
  }

  function openDeleteModal(tenant: TenantRow) {
    setDeleteTarget(tenant);
    setDeleteConfirmText('');
    setDeleteError('');
    setDeleteModalOpen(true);
  }

  async function handleHardDelete() {
    if (!deleteTarget) return;
    if (deleteConfirmText !== deleteTarget.name) { setDeleteError('Nama yang diketik tidak sesuai.'); return; }

    setDeleteLoading(true);
    setDeleteError('');

    const supabase = createClient();
    const { data, error } = await supabase.functions.invoke('delete-tenant', {
      body: { tenant_id: deleteTarget.id },
    });

    if (error || !data?.success) {
      setDeleteError(data?.error ?? error?.message ?? 'Gagal menghapus tenant');
      setDeleteLoading(false);
      return;
    }

    setTenants(prev => prev.filter(t => t.id !== deleteTarget.id));
    setDeleteLoading(false);
    setDeleteModalOpen(false);
    setDeleteTarget(null);
    setDeleteConfirmText('');
  }

  if (loading) {
    return (
      <div className="space-y-5 animate-fade-in">
        <div>
          <div className="h-3 w-28 bg-surface-variant rounded mb-2" />
          <div className="h-7 w-52 bg-surface-variant rounded" />
          <div className="h-3 w-64 bg-surface-variant rounded mt-2" />
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-4 gap-3">
          {[1, 2, 3, 4].map(i => (
            <div key={i} className="h-20 bg-white rounded-xl border border-border animate-pulse-soft" />
          ))}
        </div>
        <div className="h-96 bg-white rounded-xl border border-border animate-pulse-soft" />
      </div>
    );
  }

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div className="flex items-start justify-between gap-4">
        <div>
          <p className="eyebrow">Platform</p>
          <h1 className="text-2xl font-bold text-text-primary tracking-tight mt-1">Daftar Komunitas</h1>
          <p className="text-sm text-text-secondary mt-0.5">Kelola semua komunitas di platform</p>
        </div>
        <Link
          href="/platform/tenants/new"
          className="inline-flex items-center gap-2 px-5 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
            shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
            hover:-translate-y-[1px] active:scale-[0.98] active:translate-y-0
            transition-all duration-200 cursor-pointer shrink-0"
        >
          <PlusIcon className="w-4 h-4" />
          Buat Komunitas
        </Link>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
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
          <div className="w-10 h-10 rounded-xl bg-emerald-50 flex items-center justify-center ring-1 ring-emerald-200">
            <CheckIcon className="w-5 h-5 text-emerald-600" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{activeCount}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Aktif</p>
          </div>
        </div>
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-red-50 flex items-center justify-center ring-1 ring-red-200">
            <NoSymbolIcon className="w-5 h-5 text-error" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{deactivatedCount}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Nonaktif</p>
          </div>
        </div>
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-blue-50 flex items-center justify-center ring-1 ring-blue-200">
            <UsersIcon className="w-5 h-5 text-blue-600" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{totalResidents}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Total Warga</p>
          </div>
        </div>
      </div>

      {/* Toggle deactivated */}
      {deactivatedCount > 0 && (
        <div className="flex items-center gap-2">
          <button
            onClick={() => setShowDeactivated(!showDeactivated)}
            className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold text-text-secondary border border-border rounded-lg
              hover:bg-surface-sunken hover:border-border-strong transition-all duration-150 cursor-pointer active:scale-[0.98]"
          >
            {showDeactivated ? <EyeSlashIcon className="w-3.5 h-3.5" /> : <EyeIcon className="w-3.5 h-3.5" />}
            {showDeactivated ? 'Sembunyikan' : 'Tampilkan'} nonaktif ({deactivatedCount})
          </button>
        </div>
      )}

      {/* Table */}
      <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-border bg-slate-50/60">
                <th className="table-head-cell pl-6 pr-4 py-3 text-left w-10">#</th>
                <th className="table-head-cell px-4 py-3 text-left">Nama</th>
                <th className="table-head-cell px-4 py-3 text-left">Tipe</th>
                <th className="table-head-cell px-4 py-3 text-left">Warga</th>
                <th className="table-head-cell px-4 py-3 text-left">Kode</th>
                <th className="table-head-cell px-4 py-3 text-left">Dibuat</th>
                <th className="table-head-cell pl-4 pr-6 py-3 text-right">Tindakan</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-border-light">
              {visibleTenants.length === 0 ? (
                <tr>
                  <td colSpan={7} className="px-6 py-10 text-center">
                    <div className="w-14 h-14 rounded-full bg-surface-variant mx-auto mb-4 flex items-center justify-center">
                      <BuildingOfficeIcon className="w-7 h-7 text-text-tertiary" />
                    </div>
                    <p className="text-sm font-medium text-text-secondary">Belum ada komunitas</p>
                    <p className="text-xs text-text-tertiary mt-1">Komunitas pertama Anda akan muncul di sini</p>
                  </td>
                </tr>
              ) : (
                visibleTenants.map((t, idx) => {
                  const deactivated = isDeactivated(t);
                  const av = avatarColor(t.id);
                  const initial = t.name.charAt(0).toUpperCase();

                  return (
                    <tr key={t.id} className={`hover:bg-slate-50/60 transition-colors duration-150 ${deactivated ? 'opacity-50' : ''}`}>
                      <td className="pl-6 pr-4 py-3 text-xs font-medium text-text-tertiary tabular-nums">{idx + 1}</td>
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-3 min-w-[200px]">
                          <div className={`w-10 h-10 rounded-xl ${av.bg} flex items-center justify-center shrink-0 ring-1 ${av.ring}`}>
                            <span className={`text-sm font-bold ${av.text}`}>{initial}</span>
                          </div>
                          <div>
                            <p className="text-sm font-bold text-text-primary">{t.name}</p>
                            {deactivated && (
                              <span className="inline-flex items-center text-[10px] font-bold text-error bg-red-50 border border-red-200 px-1.5 py-0.5 rounded-md mt-0.5">
                                Nonaktif
                              </span>
                            )}
                          </div>
                        </div>
                      </td>
                      <td className="px-4 py-3">
                        <span className="text-xs font-medium text-text-secondary bg-surface-variant px-2 py-0.5 rounded-md border border-border capitalize">
                          {TYPE_LABELS[t.community_type] ?? t.community_type}
                        </span>
                      </td>
                      <td className="px-4 py-3">
                        <span className="text-sm font-semibold text-text-primary tabular-nums">{t.resident_count ?? 0}</span>
                      </td>
                      <td className="px-4 py-3">
                        <code className="text-xs font-mono font-medium bg-surface-variant border border-border px-2 py-0.5 rounded-md text-text-secondary">
                          {t.invite_code}
                        </code>
                      </td>
                      <td className="px-4 py-3 text-sm text-text-secondary">
                        {new Date(t.created_at).toLocaleDateString('id-ID')}
                      </td>
                      <td className="pl-4 pr-6 py-3">
                        <div className="flex items-center justify-end gap-1">
                          <button
                            onClick={() => openEditModal(t)}
                            className="inline-flex items-center gap-1 px-2.5 py-1.5 text-xs font-semibold text-primary
                              hover:bg-primary-50 rounded-lg cursor-pointer transition-colors duration-150 active:scale-[0.98]"
                            title="Edit komunitas"
                          >
                            <PencilSquareIcon className="w-3.5 h-3.5" />
                            Edit
                          </button>
                          {!deactivated && (
                            <button
                              onClick={() => openDeactivateDialog(t)}
                              className="inline-flex items-center gap-1 px-2.5 py-1.5 text-xs font-semibold text-error
                                hover:bg-red-50 rounded-lg cursor-pointer transition-colors duration-150 active:scale-[0.98]"
                              title="Nonaktifkan komunitas"
                            >
                              <NoSymbolIcon className="w-3.5 h-3.5" />
                              Nonaktifkan
                            </button>
                          )}
                          {deactivated && (
                            <button
                              onClick={() => openDeleteModal(t)}
                              className="inline-flex items-center gap-1 px-2.5 py-1.5 text-xs font-semibold text-error
                                hover:bg-red-50 rounded-lg cursor-pointer transition-colors duration-150 active:scale-[0.98]"
                              title="Hapus permanen"
                            >
                              <TrashIcon className="w-3.5 h-3.5" />
                              Hapus
                            </button>
                          )}
                        </div>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Edit Modal */}
      <Transition appear show={editModalOpen} as={Fragment}>
        <Dialog as="div" className="relative z-50" onClose={() => setEditModalOpen(false)}>
          <Transition.Child as={Fragment} enter="ease-out duration-200" enterFrom="opacity-0" enterTo="opacity-100" leave="ease-in duration-150" leaveFrom="opacity-100" leaveTo="opacity-0">
            <div className="fixed inset-0 bg-black/40 backdrop-blur-sm" />
          </Transition.Child>
          <div className="fixed inset-0 overflow-y-auto">
            <div className="flex min-h-full items-center justify-center p-4">
              <Transition.Child as={Fragment} enter="ease-out duration-200" enterFrom="opacity-0 scale-95" enterTo="opacity-100 scale-100" leave="ease-in duration-150" leaveFrom="opacity-100 scale-100" leaveTo="opacity-0 scale-95">
                <Dialog.Panel className="w-full max-w-md bg-white rounded-2xl p-6 shadow-2xl border border-border animate-modal-scale">
                  <div className="flex items-center gap-3 mb-5">
                    <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
                      <PencilSquareIcon className="w-5 h-5 text-primary" />
                    </div>
                    <div>
                      <Dialog.Title className="text-base font-bold text-text-primary tracking-tight">Edit Komunitas</Dialog.Title>
                      <p className="text-xs text-text-tertiary">Ubah detail komunitas</p>
                    </div>
                  </div>

                  <form onSubmit={handleEditSubmit} className="space-y-4">
                    <div>
                      <label htmlFor="edit-name" className="block text-sm font-semibold text-text-primary mb-2">Nama Komunitas</label>
                      <input
                        id="edit-name" type="text" value={editForm.name}
                        onChange={e => setEditForm(f => ({ ...f, name: e.target.value }))}
                        className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-primary
                          shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                          focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                          focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                          transition-all duration-200"
                        placeholder="Nama komunitas"
                      />
                    </div>
                    <div>
                      <label htmlFor="edit-type" className="block text-sm font-semibold text-text-primary mb-2">Tipe Komunitas</label>
                      <select
                        id="edit-type" value={editForm.community_type}
                        onChange={e => setEditForm(f => ({ ...f, community_type: e.target.value }))}
                        className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-primary cursor-pointer
                          shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                          focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                          focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                          transition-all duration-200"
                      >
                        {COMMUNITY_TYPES.map(ct => <option key={ct.value} value={ct.value}>{ct.label}</option>)}
                      </select>
                    </div>
                    <div>
                      <label htmlFor="edit-code" className="block text-sm font-semibold text-text-primary mb-2">Kode Undangan</label>
                      <input
                        id="edit-code" type="text" value={editForm.invite_code}
                        onChange={e => setEditForm(f => ({ ...f, invite_code: e.target.value }))}
                        className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-primary font-mono
                          shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                          focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                          focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                          transition-all duration-200"
                        placeholder="KODE123"
                      />
                    </div>
                    {editError && <p className="text-xs text-error">{editError}</p>}
                    <div className="flex gap-3 justify-end pt-2">
                      <button type="button" onClick={() => setEditModalOpen(false)} disabled={editLoading}
                        className="px-4 py-2 text-sm font-semibold text-text-secondary border border-border rounded-xl
                          hover:bg-surface-sunken cursor-pointer active:scale-[0.98] transition-all duration-150"
                      >
                        Batal
                      </button>
                      <button type="submit" disabled={editLoading}
                        className="inline-flex items-center gap-2 px-5 py-2 text-sm font-semibold text-white bg-primary rounded-xl
                          shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
                          hover:-translate-y-[1px] active:scale-[0.98] active:translate-y-0
                          disabled:opacity-50 disabled:cursor-not-allowed transition-all duration-200 cursor-pointer"
                      >
                        {editLoading ? <ArrowPathIcon className="w-4 h-4 animate-spin" /> : <CheckIcon className="w-4 h-4" />}
                        {editLoading ? 'Menyimpan...' : 'Simpan'}
                      </button>
                    </div>
                  </form>
                </Dialog.Panel>
              </Transition.Child>
            </div>
          </div>
        </Dialog>
      </Transition>

      {/* Deactivate ConfirmDialog */}
      <ConfirmDialog
        open={deactivateDialogOpen}
        onClose={() => { setDeactivateDialogOpen(false); setDeactivateTarget(null); }}
        onConfirm={handleDeactivate}
        title="Nonaktifkan Komunitas"
        message={`Apakah Anda yakin ingin menonaktifkan "${deactivateTarget?.name}"? Komunitas ini tidak akan tampil di daftar utama.`}
        confirmLabel="Nonaktifkan"
        variant="destructive"
        loading={deactivateLoading}
      />

      {/* Delete Modal */}
      <Transition appear show={deleteModalOpen} as={Fragment}>
        <Dialog as="div" className="relative z-50" onClose={() => !deleteLoading && setDeleteModalOpen(false)}>
          <Transition.Child as={Fragment} enter="ease-out duration-200" enterFrom="opacity-0" enterTo="opacity-100" leave="ease-in duration-150" leaveFrom="opacity-100" leaveTo="opacity-0">
            <div className="fixed inset-0 bg-black/50 backdrop-blur-sm" />
          </Transition.Child>
          <div className="fixed inset-0 overflow-y-auto">
            <div className="flex min-h-full items-center justify-center p-4">
              <Transition.Child as={Fragment} enter="ease-out duration-200" enterFrom="opacity-0 scale-95" enterTo="opacity-100 scale-100" leave="ease-in duration-150" leaveFrom="opacity-100 scale-100" leaveTo="opacity-0 scale-95">
                <Dialog.Panel className="w-full max-w-md bg-white rounded-2xl p-6 shadow-2xl border border-red-200 animate-modal-scale">
                  <div className="flex items-start gap-4">
                    <div className="w-12 h-12 rounded-full bg-red-50 flex items-center justify-center shrink-0 ring-1 ring-red-200">
                      <ExclamationTriangleIcon className="w-6 h-6 text-error" />
                    </div>
                    <div>
                      <Dialog.Title className="text-base font-bold text-text-primary tracking-tight">Hapus Permanen</Dialog.Title>
                      <p className="text-sm text-text-secondary mt-1 leading-relaxed">
                        Tindakan ini akan menghapus <strong className="text-error">PERMANEN</strong> komunitas <strong className="text-text-primary">{deleteTarget?.name}</strong> beserta <strong>SEMUA data terkait</strong>. Tidak bisa dibatalkan.
                      </p>
                    </div>
                  </div>

                  <div className="mt-6 p-4 bg-red-50 rounded-xl border border-red-100">
                    <label htmlFor="delete-confirm" className="block text-xs font-semibold text-text-primary mb-1.5">
                      Ketik nama untuk konfirmasi: <code className="text-error font-mono ml-1">{deleteTarget?.name}</code>
                    </label>
                    <input
                      id="delete-confirm" type="text" value={deleteConfirmText}
                      onChange={e => setDeleteConfirmText(e.target.value)} disabled={deleteLoading} autoComplete="off"
                      placeholder={deleteTarget?.name}
                      className="w-full rounded-xl border border-red-200 bg-white py-2 px-3 text-sm text-text-primary font-mono
                        focus:outline-none focus:ring-2 focus:ring-error/30 focus:border-error
                        transition-all duration-200"
                    />
                    {deleteError && <p className="text-xs text-error mt-2">{deleteError}</p>}
                  </div>

                  <div className="mt-5 flex gap-3 justify-end">
                    <button type="button" onClick={() => { setDeleteModalOpen(false); setDeleteTarget(null); setDeleteConfirmText(''); setDeleteError(''); }}
                      disabled={deleteLoading}
                      className="px-4 py-2 text-sm font-semibold text-text-secondary border border-border rounded-xl
                        hover:bg-surface-sunken cursor-pointer active:scale-[0.98] transition-all duration-150"
                    >
                      Batal
                    </button>
                    <button type="button" onClick={handleHardDelete}
                      disabled={deleteLoading || deleteConfirmText !== deleteTarget?.name}
                      className="inline-flex items-center gap-1.5 px-5 py-2 text-sm font-semibold text-white bg-error rounded-xl
                        shadow-[0_4px_14px_rgba(239,68,68,0.35)] hover:shadow-[0_6px_20px_rgba(239,68,68,0.45)]
                        hover:-translate-y-[1px] active:scale-[0.98]
                        disabled:opacity-50 disabled:cursor-not-allowed transition-all duration-200 cursor-pointer"
                    >
                      <TrashIcon className="w-4 h-4" />
                      {deleteLoading ? 'Menghapus...' : 'Hapus Permanen'}
                    </button>
                  </div>
                </Dialog.Panel>
              </Transition.Child>
            </div>
          </div>
        </Dialog>
      </Transition>
    </div>
  );
}
