'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { useTenantId } from '@/lib/use-tenant';
import { addResident, bulkAddResidents } from './actions';
import { ArrowLeftIcon, UserPlusIcon, ArrowUpTrayIcon, DocumentArrowDownIcon } from '@heroicons/react/24/outline';
import Link from 'next/link';

type Tab = 'manual' | 'bulk';

export default function AddResidentPage() {
  const [tab, setTab] = useState<Tab>('manual');

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Link
          href="/residents"
          className="p-2 rounded-btn hover:bg-surface-variant transition-colors cursor-pointer"
          aria-label="Kembali"
        >
          <ArrowLeftIcon className="w-5 h-5 text-text-secondary" />
        </Link>
        <div>
          <h1 className="text-xl font-semibold text-text-primary">Tambah Warga</h1>
          <p className="text-sm text-text-secondary mt-0.5">
            Daftarkan warga baru ke komunitas
          </p>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 border-b border-border">
        <button
          onClick={() => setTab('manual')}
          className={`flex items-center gap-2 px-4 py-2.5 text-sm font-medium border-b-2 transition-colors cursor-pointer ${
            tab === 'manual'
              ? 'border-primary text-primary'
              : 'border-transparent text-text-secondary hover:text-text-primary'
          }`}
        >
          <UserPlusIcon className="w-4 h-4" />
          Manual
        </button>
        <button
          onClick={() => setTab('bulk')}
          className={`flex items-center gap-2 px-4 py-2.5 text-sm font-medium border-b-2 transition-colors cursor-pointer ${
            tab === 'bulk'
              ? 'border-primary text-primary'
              : 'border-transparent text-text-secondary hover:text-text-primary'
          }`}
        >
          <ArrowUpTrayIcon className="w-4 h-4" />
          Bulk Import (CSV)
        </button>
      </div>

      {tab === 'manual' ? <ManualForm /> : <BulkImport />}
    </div>
  );
}

function ManualForm() {
  const tenantId = useTenantId();
  const router = useRouter();
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  const [success, setSuccess] = useState(false);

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
    setError('');
    setSuccess(false);

    try {
      await addResident({
        tenant_id: tenantId,
        ...form,
      });
      setSuccess(true);
      setForm({ display_name: '', phone: '', unit_label: '', role_name: 'resident' });
      // Auto redirect after 1.5s
      setTimeout(() => router.push('/residents'), 1500);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal menambahkan warga');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="bg-white rounded-card border border-border shadow-card p-6">
      <form onSubmit={handleSubmit} className="space-y-4 max-w-lg">
        {/* Nama */}
        <div>
          <label htmlFor="display_name" className="block text-sm font-medium text-text-primary mb-1.5">
            Nama Lengkap <span className="text-error">*</span>
          </label>
          <input
            id="display_name"
            type="text"
            required
            value={form.display_name}
            onChange={(e) => setForm(f => ({ ...f, display_name: e.target.value }))}
            placeholder="Contoh: Budi Santoso"
            className="w-full px-3 py-2.5 border border-border rounded-btn text-sm text-text-primary
              focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
              placeholder:text-text-tertiary transition-colors"
          />
        </div>

        {/* No HP */}
        <div>
          <label htmlFor="phone" className="block text-sm font-medium text-text-primary mb-1.5">
            No HP <span className="text-error">*</span>
          </label>
          <input
            id="phone"
            type="tel"
            required
            value={form.phone}
            onChange={(e) => setForm(f => ({ ...f, phone: e.target.value }))}
            placeholder="08123456789"
            className="w-full px-3 py-2.5 border border-border rounded-btn text-sm text-text-primary
              focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
              placeholder:text-text-tertiary transition-colors"
          />
          <p className="text-xs text-text-tertiary mt-1">
            Warga akan login menggunakan No HP ini. Format: 08xx atau +628xx
          </p>
        </div>

        {/* No Rumah */}
        <div>
          <label htmlFor="unit_label" className="block text-sm font-medium text-text-primary mb-1.5">
            No Rumah / Unit <span className="text-error">*</span>
          </label>
          <input
            id="unit_label"
            type="text"
            required
            value={form.unit_label}
            onChange={(e) => setForm(f => ({ ...f, unit_label: e.target.value }))}
            placeholder="Contoh: Blok A No. 12"
            className="w-full px-3 py-2.5 border border-border rounded-btn text-sm text-text-primary
              focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
              placeholder:text-text-tertiary transition-colors"
          />
          <p className="text-xs text-text-tertiary mt-1">
            Bisa sama untuk anggota keluarga di rumah yang sama
          </p>
        </div>

        {/* Role */}
        <div>
          <label htmlFor="role_name" className="block text-sm font-medium text-text-primary mb-1.5">
            Role
          </label>
          <select
            id="role_name"
            value={form.role_name}
            onChange={(e) => setForm(f => ({ ...f, role_name: e.target.value }))}
            className="w-full px-3 py-2.5 border border-border rounded-btn text-sm text-text-primary
              focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary
              transition-colors cursor-pointer"
          >
            <option value="resident">Warga</option>
            <option value="admin">Pengurus</option>
            <option value="security">Security</option>
          </select>
        </div>

        {/* Error */}
        {error && (
          <div className="p-3 bg-red-50 border border-red-200 rounded-btn">
            <p className="text-sm text-red-700">{error}</p>
          </div>
        )}

        {/* Success */}
        {success && (
          <div className="p-3 bg-emerald-50 border border-emerald-200 rounded-btn">
            <p className="text-sm text-emerald-700">Warga berhasil ditambahkan! Mengarahkan kembali...</p>
          </div>
        )}

        {/* Submit */}
        <div className="flex gap-3 pt-2">
          <button
            type="submit"
            disabled={loading || !tenantId}
            className="px-5 py-2.5 bg-primary text-white text-sm font-medium rounded-btn
              hover:bg-primary-dark disabled:opacity-50 transition-colors cursor-pointer"
          >
            {loading ? 'Menyimpan...' : 'Simpan'}
          </button>
          <Link
            href="/residents"
            className="px-5 py-2.5 border border-border text-sm font-medium text-text-secondary rounded-btn
              hover:bg-surface-variant transition-colors cursor-pointer"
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
  const [error, setError] = useState('');
  const [result, setResult] = useState<{ success: number; errors: { row: number; phone: string; error: string }[] } | null>(null);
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
  }

  function handleFileUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;

    setFileName(file.name);
    setError('');
    setResult(null);

    const reader = new FileReader();
    reader.onload = (event) => {
      const text = event.target?.result as string;
      const lines = text.split('\n').filter(line => line.trim());

      if (lines.length < 2) {
        setError('File kosong atau hanya berisi header');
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
    setError('');

    try {
      const res = await bulkAddResidents(tenantId, preview);
      setResult(res);
      if (res.errors.length === 0) {
        setTimeout(() => router.push('/residents'), 2000);
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal import data');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="space-y-5">
      {/* Template download */}
      <div className="bg-blue-50 border border-blue-200 rounded-card p-4">
        <div className="flex items-start gap-3">
          <DocumentArrowDownIcon className="w-5 h-5 text-blue-600 mt-0.5 flex-shrink-0" />
          <div>
            <p className="text-sm font-medium text-blue-900">Download Template CSV</p>
            <p className="text-xs text-blue-700 mt-1">
              Format: nama, no_rumah, no_hp, role (warga/pengurus/security)
            </p>
            <button
              onClick={downloadTemplate}
              className="mt-2 text-xs font-medium text-blue-700 underline hover:text-blue-900 cursor-pointer"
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
          className="flex flex-col items-center justify-center w-full h-32 border-2 border-dashed border-border rounded-btn
            hover:border-primary/50 hover:bg-surface-sunken transition-colors cursor-pointer"
        >
          <ArrowUpTrayIcon className="w-8 h-8 text-text-tertiary mb-2" />
          <p className="text-sm text-text-secondary">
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
                  <th className="text-left px-4 py-2 text-xs font-medium text-text-secondary">#</th>
                  <th className="text-left px-4 py-2 text-xs font-medium text-text-secondary">Nama</th>
                  <th className="text-left px-4 py-2 text-xs font-medium text-text-secondary">No Rumah</th>
                  <th className="text-left px-4 py-2 text-xs font-medium text-text-secondary">No HP</th>
                  <th className="text-left px-4 py-2 text-xs font-medium text-text-secondary">Role</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-divider">
                {preview.map((row, i) => (
                  <tr key={i}>
                    <td className="px-4 py-2 text-text-tertiary">{i + 1}</td>
                    <td className="px-4 py-2 text-text-primary">{row.display_name}</td>
                    <td className="px-4 py-2 text-text-secondary">{row.unit_label}</td>
                    <td className="px-4 py-2 text-text-secondary">{row.phone}</td>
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
              className="px-5 py-2.5 bg-primary text-white text-sm font-medium rounded-btn
                hover:bg-primary-dark disabled:opacity-50 transition-colors cursor-pointer"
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

      {/* Error */}
      {error && (
        <div className="p-3 bg-red-50 border border-red-200 rounded-btn">
          <p className="text-sm text-red-700">{error}</p>
        </div>
      )}

      {/* Result */}
      {result && (
        <div className="space-y-3">
          {result.success > 0 && (
            <div className="p-3 bg-emerald-50 border border-emerald-200 rounded-btn">
              <p className="text-sm text-emerald-700">
                ✓ {result.success} warga berhasil ditambahkan
              </p>
            </div>
          )}
          {result.errors.length > 0 && (
            <div className="p-3 bg-amber-50 border border-amber-200 rounded-btn">
              <p className="text-sm font-medium text-amber-800 mb-2">
                {result.errors.length} baris gagal:
              </p>
              <ul className="text-xs text-amber-700 space-y-1">
                {result.errors.map((err, i) => (
                  <li key={i}>Baris {err.row}: {err.phone} — {err.error}</li>
                ))}
              </ul>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
