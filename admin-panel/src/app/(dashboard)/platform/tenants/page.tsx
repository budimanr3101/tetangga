'use client';

import { useEffect, useState, Fragment } from 'react';
import { createClient } from '@/lib/supabase/client';
import Link from 'next/link';
import { PlusIcon, PencilSquareIcon, NoSymbolIcon, EyeIcon, EyeSlashIcon, TrashIcon, ExclamationTriangleIcon } from '@heroicons/react/24/outline';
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
      settings: t.settings ?? {},
      resident_count: countMap.get(t.id) ?? 0,
    }));

    setTenants(tenantList);
    setLoading(false);
  }

  // Filter tenants based on toggle
  const visibleTenants = showDeactivated
    ? tenants
    : tenants.filter(t => !isDeactivated(t));

  // Edit handlers
  function openEditModal(tenant: TenantRow) {
    setEditTenant(tenant);
    setEditForm({
      name: tenant.name,
      community_type: tenant.community_type,
      invite_code: tenant.invite_code,
    });
    setEditError('');
    setEditModalOpen(true);
  }

  async function handleEditSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!editTenant) return;

    if (!editForm.name.trim()) {
      setEditError('Nama tenant wajib diisi');
      return;
    }
    if (!editForm.invite_code.trim()) {
      setEditError('Kode undangan wajib diisi');
      return;
    }

    setEditLoading(true);
    setEditError('');

    const supabase = createClient();
    const { error } = await supabase
      .from('tenants')
      .update({
        name: editForm.name.trim(),
        community_type: editForm.community_type,
        invite_code: editForm.invite_code.trim(),
      })
      .eq('id', editTenant.id);

    if (error) {
      setEditError(error.message);
      setEditLoading(false);
      return;
    }

    // Update local state
    setTenants(prev =>
      prev.map(t =>
        t.id === editTenant.id
          ? { ...t, name: editForm.name.trim(), community_type: editForm.community_type, invite_code: editForm.invite_code.trim() }
          : t
      )
    );

    setEditLoading(false);
    setEditModalOpen(false);
  }

  // Deactivate handlers
  function openDeactivateDialog(tenant: TenantRow) {
    setDeactivateTarget(tenant);
    setDeactivateDialogOpen(true);
  }

  async function handleDeactivate() {
    if (!deactivateTarget) return;

    setDeactivateLoading(true);

    const supabase = createClient();
    const updatedSettings = {
      ...deactivateTarget.settings,
      deactivated_at: new Date().toISOString(),
    };

    const { error } = await supabase
      .from('tenants')
      .update({ settings: updatedSettings })
      .eq('id', deactivateTarget.id);

    if (error) {
      setDeactivateLoading(false);
      return;
    }

    // Update local state
    setTenants(prev =>
      prev.map(t =>
        t.id === deactivateTarget.id
          ? { ...t, settings: updatedSettings }
          : t
      )
    );

    setDeactivateLoading(false);
    setDeactivateDialogOpen(false);
    setDeactivateTarget(null);
  }

  // Hard delete handlers
  function openDeleteModal(tenant: TenantRow) {
    setDeleteTarget(tenant);
    setDeleteConfirmText('');
    setDeleteError('');
    setDeleteModalOpen(true);
  }

  async function handleHardDelete() {
    if (!deleteTarget) return;
    if (deleteConfirmText !== deleteTarget.name) {
      setDeleteError('Nama yang diketik tidak sesuai.');
      return;
    }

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

    // Remove from local state
    setTenants(prev => prev.filter(t => t.id !== deleteTarget.id));
    setDeleteLoading(false);
    setDeleteModalOpen(false);
    setDeleteTarget(null);
    setDeleteConfirmText('');
  }

  if (loading) {
    return <div><h1 className="text-2xl font-bold text-[#111827]">Platform — Tenants</h1><p className="text-sm text-[#6B7280] mt-1">Memuat...</p></div>;
  }

  const deactivatedCount = tenants.filter(t => isDeactivated(t)).length;

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-[#111827]">Platform — Tenants</h1>
          <p className="text-sm text-[#6B7280] mt-1">Kelola semua komunitas di platform</p>
        </div>
        <Link href="/platform/tenants/new" className="inline-flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark cursor-pointer">
          <PlusIcon className="w-4 h-4" /> Buat Tenant
        </Link>
      </div>

      {/* Toggle show deactivated */}
      {deactivatedCount > 0 && (
        <div className="flex items-center gap-2">
          <button
            onClick={() => setShowDeactivated(!showDeactivated)}
            className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-[#6B7280] border border-[#E5E7EB] rounded-btn hover:bg-[#F3F4F6] cursor-pointer transition-colors duration-200"
          >
            {showDeactivated ? <EyeSlashIcon className="w-3.5 h-3.5" /> : <EyeIcon className="w-3.5 h-3.5" />}
            {showDeactivated ? 'Sembunyikan' : 'Tampilkan'} tenant nonaktif ({deactivatedCount})
          </button>
        </div>
      )}

      <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm overflow-hidden">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-[#E5E7EB] bg-[#F9FAFB]">
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Nama</th>
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Tipe</th>
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Warga</th>
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Kode</th>
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Dibuat</th>
              <th className="text-left px-4 py-3 font-medium text-[#6B7280]">Aksi</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-[#F3F4F6]">
            {visibleTenants.length === 0 ? (
              <tr><td colSpan={6} className="px-4 py-8 text-center text-[#6B7280]">Belum ada tenant</td></tr>
            ) : (
              visibleTenants.map(t => {
                const deactivated = isDeactivated(t);
                return (
                  <tr key={t.id} className={`hover:bg-[#F9FAFB] ${deactivated ? 'opacity-50' : ''}`}>
                    <td className="px-4 py-3 font-medium text-[#111827]">
                      <span className="flex items-center gap-2">
                        {t.name}
                        {deactivated && (
                          <span className="inline-flex items-center px-1.5 py-0.5 text-[10px] font-medium bg-red-50 text-error rounded">
                            Nonaktif
                          </span>
                        )}
                      </span>
                    </td>
                    <td className="px-4 py-3 text-[#6B7280]">{TYPE_LABELS[t.community_type] ?? t.community_type}</td>
                    <td className="px-4 py-3 text-[#374151]">{t.resident_count}</td>
                    <td className="px-4 py-3"><code className="text-xs bg-[#F3F4F6] px-2 py-0.5 rounded">{t.invite_code}</code></td>
                    <td className="px-4 py-3 text-[#6B7280]">{new Date(t.created_at).toLocaleDateString('id-ID')}</td>
                    <td className="px-4 py-3">
                      <div className="flex items-center gap-1">
                        <button
                          onClick={() => openEditModal(t)}
                          className="inline-flex items-center gap-1 px-2.5 py-1.5 text-xs font-medium text-primary hover:bg-primary/5 rounded-btn cursor-pointer transition-colors duration-200"
                          title="Edit tenant"
                        >
                          <PencilSquareIcon className="w-3.5 h-3.5" />
                          Edit
                        </button>
                        {!deactivated && (
                          <button
                            onClick={() => openDeactivateDialog(t)}
                            className="inline-flex items-center gap-1 px-2.5 py-1.5 text-xs font-medium text-error hover:bg-red-50 rounded-btn cursor-pointer transition-colors duration-200"
                            title="Nonaktifkan tenant"
                          >
                            <NoSymbolIcon className="w-3.5 h-3.5" />
                            Nonaktifkan
                          </button>
                        )}
                        {deactivated && (
                          <button
                            onClick={() => openDeleteModal(t)}
                            className="inline-flex items-center gap-1 px-2.5 py-1.5 text-xs font-medium text-error hover:bg-red-50 rounded-btn cursor-pointer transition-colors duration-200"
                            title="Hapus permanen (hanya tenant nonaktif)"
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

      {/* Edit Modal */}
      <Transition appear show={editModalOpen} as={Fragment}>
        <Dialog as="div" className="relative z-50" onClose={() => setEditModalOpen(false)}>
          <Transition.Child
            as={Fragment}
            enter="ease-out duration-200"
            enterFrom="opacity-0"
            enterTo="opacity-100"
            leave="ease-in duration-150"
            leaveFrom="opacity-100"
            leaveTo="opacity-0"
          >
            <div className="fixed inset-0 bg-black/30" />
          </Transition.Child>

          <div className="fixed inset-0 overflow-y-auto">
            <div className="flex min-h-full items-center justify-center p-4">
              <Transition.Child
                as={Fragment}
                enter="ease-out duration-200"
                enterFrom="opacity-0 scale-95"
                enterTo="opacity-100 scale-100"
                leave="ease-in duration-150"
                leaveFrom="opacity-100 scale-100"
                leaveTo="opacity-0 scale-95"
              >
                <Dialog.Panel className="w-full max-w-md bg-white rounded-card p-6 shadow-card-elevated">
                  <Dialog.Title className="text-base font-semibold text-[#111827]">
                    Edit Tenant
                  </Dialog.Title>

                  <form onSubmit={handleEditSubmit} className="mt-4 space-y-4">
                    {/* Name */}
                    <div>
                      <label htmlFor="edit-name" className="block text-sm font-medium text-[#374151] mb-1">
                        Nama Tenant
                      </label>
                      <input
                        id="edit-name"
                        type="text"
                        value={editForm.name}
                        onChange={e => setEditForm(f => ({ ...f, name: e.target.value }))}
                        className="w-full px-3 py-2 text-sm border border-[#E5E7EB] rounded-btn focus:outline-none focus:ring-2 focus:ring-primary/30 focus:border-primary text-[#111827]"
                        placeholder="Nama komunitas"
                      />
                    </div>

                    {/* Community Type */}
                    <div>
                      <label htmlFor="edit-type" className="block text-sm font-medium text-[#374151] mb-1">
                        Tipe Komunitas
                      </label>
                      <select
                        id="edit-type"
                        value={editForm.community_type}
                        onChange={e => setEditForm(f => ({ ...f, community_type: e.target.value }))}
                        className="w-full px-3 py-2 text-sm border border-[#E5E7EB] rounded-btn focus:outline-none focus:ring-2 focus:ring-primary/30 focus:border-primary text-[#111827] cursor-pointer"
                      >
                        {COMMUNITY_TYPES.map(ct => (
                          <option key={ct.value} value={ct.value}>{ct.label}</option>
                        ))}
                      </select>
                    </div>

                    {/* Invite Code */}
                    <div>
                      <label htmlFor="edit-code" className="block text-sm font-medium text-[#374151] mb-1">
                        Kode Undangan
                      </label>
                      <input
                        id="edit-code"
                        type="text"
                        value={editForm.invite_code}
                        onChange={e => setEditForm(f => ({ ...f, invite_code: e.target.value }))}
                        className="w-full px-3 py-2 text-sm border border-[#E5E7EB] rounded-btn focus:outline-none focus:ring-2 focus:ring-primary/30 focus:border-primary text-[#111827] font-mono"
                        placeholder="KODE123"
                      />
                    </div>

                    {/* Error */}
                    {editError && (
                      <p className="text-xs text-error">{editError}</p>
                    )}

                    {/* Actions */}
                    <div className="flex gap-3 justify-end pt-2">
                      <button
                        type="button"
                        onClick={() => setEditModalOpen(false)}
                        disabled={editLoading}
                        className="px-4 py-2 text-sm font-medium text-[#374151] border border-[#E5E7EB] rounded-btn hover:bg-[#F3F4F6] cursor-pointer transition-colors duration-200"
                      >
                        Batal
                      </button>
                      <button
                        type="submit"
                        disabled={editLoading}
                        className="px-4 py-2 text-sm font-medium text-white bg-primary rounded-btn hover:bg-primary-dark disabled:opacity-50 cursor-pointer transition-colors duration-200"
                      >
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

      {/* Deactivate Confirmation Dialog */}
      <ConfirmDialog
        open={deactivateDialogOpen}
        onClose={() => {
          setDeactivateDialogOpen(false);
          setDeactivateTarget(null);
        }}
        onConfirm={handleDeactivate}
        title="Nonaktifkan Tenant"
        message={`Apakah Anda yakin ingin menonaktifkan tenant "${deactivateTarget?.name}"? Tenant yang dinonaktifkan tidak akan tampil di daftar utama.`}
        confirmLabel="Nonaktifkan"
        variant="destructive"
        loading={deactivateLoading}
      />

      {/* Hard Delete Modal — strict confirmation */}
      <Transition appear show={deleteModalOpen} as={Fragment}>
        <Dialog as="div" className="relative z-50" onClose={() => !deleteLoading && setDeleteModalOpen(false)}>
          <Transition.Child as={Fragment} enter="ease-out duration-200" enterFrom="opacity-0" enterTo="opacity-100" leave="ease-in duration-150" leaveFrom="opacity-100" leaveTo="opacity-0">
            <div className="fixed inset-0 bg-black/40" />
          </Transition.Child>

          <div className="fixed inset-0 overflow-y-auto">
            <div className="flex min-h-full items-center justify-center p-4">
              <Transition.Child as={Fragment} enter="ease-out duration-200" enterFrom="opacity-0 scale-95" enterTo="opacity-100 scale-100" leave="ease-in duration-150" leaveFrom="opacity-100 scale-100" leaveTo="opacity-0 scale-95">
                <Dialog.Panel className="w-full max-w-md bg-white rounded-card p-6 shadow-card-elevated">
                  <div className="flex items-start gap-3">
                    <div className="w-10 h-10 rounded-full bg-red-50 flex items-center justify-center flex-shrink-0">
                      <ExclamationTriangleIcon className="w-5 h-5 text-error" />
                    </div>
                    <div className="flex-1">
                      <Dialog.Title className="text-base font-semibold text-[#111827]">
                        Hapus Permanen Tenant
                      </Dialog.Title>
                      <p className="text-sm text-[#6B7280] mt-1">
                        Tindakan ini akan menghapus <strong className="text-error">PERMANEN</strong> tenant <strong>{deleteTarget?.name}</strong> beserta <strong>SEMUA data terkait</strong> (warga, postingan, iuran, pengumuman, dll). Tindakan ini <strong className="text-error">TIDAK BISA dibatalkan</strong>.
                      </p>
                    </div>
                  </div>

                  <div className="mt-5">
                    <label htmlFor="delete-confirm" className="block text-xs font-medium text-[#374151] mb-1.5">
                      Ketik nama tenant untuk konfirmasi: <code className="text-error font-mono">{deleteTarget?.name}</code>
                    </label>
                    <input
                      id="delete-confirm"
                      type="text"
                      value={deleteConfirmText}
                      onChange={e => setDeleteConfirmText(e.target.value)}
                      disabled={deleteLoading}
                      autoComplete="off"
                      placeholder={deleteTarget?.name}
                      className="w-full px-3 py-2 text-sm border border-[#E5E7EB] rounded-btn focus:outline-none focus:ring-2 focus:ring-error/30 focus:border-error text-[#111827] font-mono"
                    />
                    {deleteError && (
                      <p className="text-xs text-error mt-2">{deleteError}</p>
                    )}
                  </div>

                  <div className="mt-5 flex gap-3 justify-end">
                    <button
                      type="button"
                      onClick={() => { setDeleteModalOpen(false); setDeleteTarget(null); setDeleteConfirmText(''); setDeleteError(''); }}
                      disabled={deleteLoading}
                      className="px-4 py-2 text-sm font-medium text-[#374151] border border-[#E5E7EB] rounded-btn hover:bg-[#F3F4F6] cursor-pointer disabled:opacity-50 transition-colors duration-200"
                    >
                      Batal
                    </button>
                    <button
                      type="button"
                      onClick={handleHardDelete}
                      disabled={deleteLoading || deleteConfirmText !== deleteTarget?.name}
                      className="inline-flex items-center gap-1.5 px-4 py-2 text-sm font-medium text-white bg-error rounded-btn hover:bg-red-700 disabled:opacity-50 disabled:cursor-not-allowed cursor-pointer transition-colors duration-200"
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
