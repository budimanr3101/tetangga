'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { useTenantId } from '@/lib/use-tenant';
import { addResident, bulkAddResidents } from './actions';
import {
  ArrowLeftIcon,
  UserPlusIcon,
  ArrowUpTrayIcon,
  DocumentArrowDownIcon,
  UserIcon,
  PhoneIcon,
  HomeIcon,
  ShieldCheckIcon,
} from '@heroicons/react/24/outline';
import Link from 'next/link';
import { swalSuccess, swalError, swalToast, Swal } from '@/lib/swal';

type Tab = 'manual' | 'bulk';

export default function AddResidentPage() {
  const [tab, setTab] = useState<Tab>('manual');

  return (
    <div className="animate-fade-in mx-auto w-full max-w-2xl">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Link
          href="/residents"
          className="p-2 rounded-btn border border-border bg-white hover:bg-surface-variant hover:border-border-strong transition-colors cursor-pointer"
          aria-label="Kembali"
        >
          <ArrowLeftIcon className="w-5 h-5 text-text-secondary" />
        </Link>
        <div>
          <p className="eyebrow">Komunitas</p>
          <h1 className="text-2xl font-semibold text-text-primary tracking-tight">Tambah Warga</h1>
        </div>
      </div>

      {/* Tabs */}
      <div className="mt-5 inline-flex p-1 bg-surface-variant rounded-btn">
        <button
          onClick={() => setTab('manual')}
          className={`flex items-center gap-2 px-4 py-2 text-sm font-medium rounded-[6px] transition-all duration-150 cursor-pointer ${
            tab === 'manual'
              ? 'bg-white text-primary shadow-sm'
              : 'text-text-secondary hover:text-text-primary'
          }`}
        >
          <UserPlusIcon className="w-4 h-4" />
          Manual
        </button>
        <button
          onClick={() => setTab('bulk')}
          className={`flex items-center gap-2 px-4 py-2 text-sm font-medium rounded-[6px] transition-all duration-150 cursor-pointer ${
            tab === 'bulk'
              ? 'bg-white text-primary shadow-sm'
              : 'text-text-secondary hover:text-text-primary'
          }`}
        >
          <ArrowUpTrayIcon className="w-4 h-4" />
          Bulk Import (CSV)
        </button>
      </div>

      <div className="mt-5">
        {tab === 'manual' ? <ManualForm /> : <BulkImport />}
      </div>
    </div>
  );
}

function ManualForm() {
  const tenantId = useTenantId();
  const router = useRouter();
  const [loading, setLoading] = useState(false);

  const [form, setForm] = useState({
    display_name: '',
    phone: '',
    unit_label: '',
    role_name: 'resident',
  });

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!tenantId) return;

    setLoading(true);

    try {
      await addResident({
        tenant_id: tenantId,
        ...form,
      });
      setForm({ display_name: '', phone: '', unit_label: '', role_name: 'resident' });
      await swalSuccess('Warga berhasil ditambahkan', `${form.display_name} sudah terdaftar di komunitas.`);
      router.push('/residents');
    } catch (err) {
      await swalError('Gagal menambahkan warga', err instanceof Error ? err.message : 'Terjadi kesalahan. Coba lagi.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="bg-white rounded-card border border-border shadow-card overflow-hidden">
      {/* Card header with icon badge */}
      <div className="flex items-center gap-3 px-6 py-5 border-b border-border-light bg-surface-sunken">
        <div className="flex h-10 w-10 items-center justify-center rounded-btn bg-primary-50 text-primary-600 ring-1 ring-inset ring-primary-100">
          <UserPlusIcon className="w-5 h-5" />
        </div>
        <div>
          <h2 className="text-sm font-semibold text-text-primary">Data Warga Baru</h2>
          <p className="text-xs text-text-tertiary mt-0.5">Lengkapi informasi di bawah untuk mendaftarkan warga</p>
        </div>
      </div>

      <form onSubmit={handleSubmit} className="p-6 space-y-5">
        {/* Nama */}
        <div>
          <label htmlFor="display_name" className="block text-sm font-medium text-text-primary mb-1.5">
            Nama Lengkap <span className="text-error">*</span>
          </label>
          <div className="relative">
            <UserIcon className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-text-tertiary" />
            <input
              id="display_name"
              type="text"
              required
              value={form.display_name}
              onChange={(e) => setForm(f => ({ ...f, display_name: e.target.value }))}
              placeholder="Contoh: Budi Santoso"
              className="w-full pl-9 pr-3 py-2.5 border border-border rounded-btn text-sm text-text-primary
                focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
                placeholder:text-text-tertiary transition-colors"
            />
          </div>
        </div>

        {/* No HP */}
        <div>
          <label htmlFor="phone" className="block text-sm font-medium text-text-primary mb-1.5">
            No HP <span className="text-error">*</span>
          </label>
          <div className="relative">
            <PhoneIcon className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-text-tertiary" />
            <input
              id="phone"
              type="tel"
              required
              value={form.phone}
              onChange={(e) => setForm(f => ({ ...f, phone: e.target.value }))}
              placeholder="08123456789"
              className="w-full pl-9 pr-3 py-2.5 border border-border rounded-btn text-sm text-text-primary tabular-nums
                focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
                placeholder:text-text-tertiary transition-colors"
            />
          </div>
          <p className="text-xs text-text-tertiary mt-1.5">
            Warga akan login menggunakan No HP ini. Format: 08xx atau +628xx
          </p>
        </div>

        {/* No Rumah */}
        <div>
          <label htmlFor="unit_label" className="block text-sm font-medium text-text-primary mb-1.5">
            No Rumah / Unit <span className="text-error">*</span>
          </label>
          <div className="relative">
            <HomeIcon className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-text-tertiary" />
            <input
              id="unit_label"
              type="text"
              required
              value={form.unit_label}
              onChange={(e) => setForm(f => ({ ...f, unit_label: e.target.value }))}
              placeholder="Contoh: Blok A No. 12"
              className="w-full pl-9 pr-3 py-2.5 border border-border rounded-btn text-sm text-text-primary
                focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
                placeholder:text-text-tertiary transition-colors"
            />
          </div>
          <p className="text-xs text-text-tertiary mt-1.5">
            Bisa sama untuk anggota keluarga di rumah yang sama
          </p>
        </div>

        {/* Role */}
        <div>
          <label htmlFor="role_name" className="block text-sm font-medium text-text-primary mb-1.5">
            Role
          </label>
          <div className="relative">
            <ShieldCheckIcon className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-text-tertiary" />
            <select
              id="role_name"
              value={form.role_name}
              onChange={(e) => setForm(f => ({ ...f, role_name: e.target.value }))}
              className="w-full pl-9 pr-9 py-2.5 border border-border rounded-btn text-sm text-text-primary appearance-none
                focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
                transition-colors cursor-pointer"
            >
              <option value="resident">Warga</option>
              <option value="admin">Pengurus</option>
              <option value="security">Security</option>
            </select>
            <svg className="pointer-events-none absolute right-3 top-1/2 -translate-y-1/2 w-4 h-4 text-text-tertiary" fill="none" viewBox="0 0 24 24" strokeWidth={2} stroke="currentColor">
              <path strokeLinecap="round" strokeLinejoin="round" d="M19.5 8.25l-7.5 7.5-7.5-7.5" />
            </svg>
          </div>
        </div>

        {/* Submit */}
        <div className="flex gap-3 pt-2 border-t border-border-light mt-1">
          <button
            type="submit"
            disabled={loading || !tenantId}
            className="inline-flex items-center justify-center gap-2 px-5 py-2.5 bg-primary text-white text-sm font-medium rounded-btn
              hover:bg-primary-dark active:scale-[0.98] disabled:opacity-50 disabled:cursor-not-allowed transition-all duration-150 cursor-pointer mt-5"
          >
            {loading ? (
              <>
                <svg className="w-4 h-4 animate-spin" fill="none" viewBox="0 0 24 24">
                  <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" />
                  <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4z" />
                </svg>
                Menyimpan...
              </>
            ) : (
              <>
                <UserPlusIcon className="w-4 h-4" />
                Simpan
              </>
            )}
          </button>
          <Link
            href="/residents"
            className="inline-flex items-center px-5 py-2.5 border border-border text-sm font-medium text-text-secondary rounded-btn
              hover:bg-surface-variant transition-colors cursor-pointer mt-5"
          >
            Batal
          </Link>
        </div>
      </form>
    </div>
  );
}

function BulkImport() {
  const tenantId = useTenantId();
  const router = useRouter();
  const [loading, setLoading] = useState(false);
  const [preview, setPreview] = useState<{ display_name: string; phone: string; unit_label: string; role_name: string }[]>([]);
  const [fileName, setFileName] = useState('');

  function downloadTemplate() {
    const csv = 'nama,no_rumah,no_hp,role\nBudi Santoso,Blok A No. 12,08123456789,warga\nSiti Rahayu,Blok A No. 12,08198765432,warga\nPak Joko,Blok B No. 5,08111222333,pengurus\n';
    const blob = new Blob([csv], { type: 'text/csv' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'template_warga.csv';
    a.click();
    URL.revokeObjectURL(url);
    swalToast('Template diunduh');
  }

  function handleFileUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;

    setFileName(file.name);

    const reader = new FileReader();
    reader.onload = (event) => {
      const text = event.target?.result as string;
      const lines = text.split('\n').filter(line => line.trim());

      if (lines.length < 2) {
        swalError('File tidak valid', 'File kosong atau hanya berisi header.');
        setFileName('');
        return;
      }

      // Parse CSV (skip header)
      const rows = lines.slice(1).map(line => {
        const cols = line.split(',').map(c => c.trim().replace(/^"|"$/g, ''));
        const roleMap: Record<string, string> = {
          'warga': 'resident',
          'pengurus': 'admin',
          'security': 'security',
          'admin': 'admin',
          'resident': 'resident',
        };
        return {
          display_name: cols[0] || '',
          unit_label: cols[1] || '',
          phone: cols[2] || '',
          role_name: roleMap[cols[3]?.toLowerCase()] || 'resident',
        };
      });

      setPreview(rows);
    };
    reader.readAsText(file);
  }

  async function handleImport() {
    if (!tenantId || preview.length === 0) return;

    setLoading(true);

    try {
      const res = await bulkAddResidents(tenantId, preview);

      if (res.errors.length === 0) {
        await swalSuccess(`${res.success} warga berhasil ditambahkan`, 'Semua data diimport tanpa kendala.');
        router.push('/residents');
      } else {
        const errorList = res.errors
          .map((er) => `Baris ${er.row} (${er.phone}): ${er.error}`)
          .join('<br>');
        // Single dialog with a detailed, scrollable breakdown of failed rows.
        await Swal.fire({
          icon: res.success > 0 ? 'warning' : 'error',
          iconColor: res.success > 0 ? '#F59E0B' : '#EF4444',
          title: `${res.success} berhasil, ${res.errors.length} gagal`,
          html: `<div style="text-align:left" class="text-xs text-text-secondary max-h-48 overflow-y-auto">${errorList}</div>`,
          confirmButtonText: 'Mengerti',
          buttonsStyling: false,
          customClass: {
            popup: 'rounded-card !shadow-card-elevated',
            title: '!text-lg !font-semibold',
            confirmButton:
              'inline-flex items-center justify-center px-5 py-2.5 rounded-btn text-sm font-medium text-white bg-primary hover:bg-primary-dark transition-colors cursor-pointer',
          },
        });
        if (res.success > 0) router.push('/residents');
      }
    } catch (err) {
      await swalError('Gagal import data', err instanceof Error ? err.message : 'Terjadi kesalahan. Coba lagi.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="space-y-5">
      {/* Template download */}
      <div className="bg-primary-50 border border-primary-100 rounded-card p-4">
        <div className="flex items-start gap-3">
          <DocumentArrowDownIcon className="w-5 h-5 text-primary-600 mt-0.5 flex-shrink-0" />
          <div>
            <p className="text-sm font-medium text-primary-800">Download Template CSV</p>
            <p className="text-xs text-primary-700/80 mt-1">
              Format: nama, no_rumah, no_hp, role (warga/pengurus/security)
            </p>
            <button
              onClick={downloadTemplate}
              className="mt-2 text-xs font-semibold text-primary-700 underline hover:text-primary-800 cursor-pointer"
            >
              Download template_warga.csv
            </button>
          </div>
        </div>
      </div>

      {/* Upload area */}
      <div className="bg-white rounded-card border border-border shadow-card p-6">
        <label
          htmlFor="csv-upload"
          className="flex flex-col items-center justify-center w-full h-36 border-2 border-dashed border-border rounded-card
            hover:border-primary/50 hover:bg-surface-sunken transition-colors cursor-pointer"
        >
          <div className="flex h-12 w-12 items-center justify-center rounded-full bg-primary-50 text-primary-600 mb-3">
            <ArrowUpTrayIcon className="w-6 h-6" />
          </div>
          <p className="text-sm font-medium text-text-secondary">
            {fileName || 'Klik untuk upload file CSV'}
          </p>
          <p className="text-xs text-text-tertiary mt-1">Format: .csv</p>
          <input
            id="csv-upload"
            type="file"
            accept=".csv"
            onChange={handleFileUpload}
            className="hidden"
          />
        </label>
      </div>

      {/* Preview */}
      {preview.length > 0 && (
        <div className="bg-white rounded-card border border-border shadow-card overflow-hidden">
          <div className="px-5 py-3 border-b border-border bg-surface-sunken">
            <p className="text-sm font-medium text-text-primary">
              Preview: {preview.length} warga akan ditambahkan
            </p>
          </div>
          <div className="overflow-x-auto max-h-64 overflow-y-auto">
            <table className="w-full text-sm">
              <thead className="sticky top-0 bg-surface-sunken">
                <tr className="border-b border-border">
                  <th className="table-head-cell !px-4 !py-2">#</th>
                  <th className="table-head-cell !px-4 !py-2">Nama</th>
                  <th className="table-head-cell !px-4 !py-2">No Rumah</th>
                  <th className="table-head-cell !px-4 !py-2">No HP</th>
                  <th className="table-head-cell !px-4 !py-2">Role</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-divider">
                {preview.map((row, i) => (
                  <tr key={i} className="hover:bg-surface-sunken transition-colors">
                    <td className="px-4 py-2 text-text-tertiary tabular-nums">{i + 1}</td>
                    <td className="px-4 py-2 text-text-primary font-medium">{row.display_name}</td>
                    <td className="px-4 py-2 text-text-secondary">{row.unit_label}</td>
                    <td className="px-4 py-2 text-text-secondary tabular-nums">{row.phone}</td>
                    <td className="px-4 py-2 text-text-secondary">{row.role_name}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <div className="px-5 py-3 border-t border-border flex gap-3">
            <button
              onClick={handleImport}
              disabled={loading || !tenantId}
              className="inline-flex items-center gap-2 px-5 py-2.5 bg-primary text-white text-sm font-medium rounded-btn
                hover:bg-primary-dark active:scale-[0.98] disabled:opacity-50 transition-all duration-150 cursor-pointer"
            >
              {loading ? 'Mengimport...' : `Import ${preview.length} Warga`}
            </button>
            <button
              onClick={() => { setPreview([]); setFileName(''); }}
              className="px-5 py-2.5 border border-border text-sm font-medium text-text-secondary rounded-btn
                hover:bg-surface-variant transition-colors cursor-pointer"
            >
              Batal
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
