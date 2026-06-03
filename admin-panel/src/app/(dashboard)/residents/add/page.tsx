'use client';

import { useState, useRef } from 'react';
import { useRouter } from 'next/navigation';
import { useTenantId } from '@/lib/use-tenant';
import { addResident, bulkAddResidents } from './actions';
import Link from 'next/link';
import { swalSuccess, swalError, swalToast, Swal } from '@/lib/swal';
import {
  ArrowLeftIcon,
  UserPlusIcon,
  ArrowUpTrayIcon,
  DocumentArrowDownIcon,
  UserIcon,
  PhoneIcon,
  HomeIcon,
  ShieldCheckIcon,
  ArrowPathIcon,
  CheckIcon,
  TableCellsIcon,
  PlusIcon,
  XMarkIcon,
  ExclamationTriangleIcon,
} from '@heroicons/react/24/outline';

type Tab = 'manual' | 'bulk';
type RoleKey = 'resident' | 'admin' | 'security';

const roleOptions: { key: RoleKey; label: string; desc: string; badge: string }[] = [
  { key: 'resident', label: 'Warga', desc: 'Akses aplikasi mobile normal', badge: 'primary' },
  { key: 'admin', label: 'Pengurus', desc: 'Akses admin panel + mobile', badge: 'blue' },
  { key: 'security', label: 'Security', desc: 'Akses security features', badge: 'amber' },
];

function SkeletonInput() {
  return (
    <div className="animate-pulse-soft space-y-1.5">
      <div className="h-4 w-28 bg-surface-variant rounded" />
      <div className="h-10 w-full bg-surface-variant rounded-xl" />
    </div>
  );
}

export default function AddResidentPage() {
  const router = useRouter();
  const [tab, setTab] = useState<Tab>('manual');

  return (
    <div className="animate-fade-in max-w-2xl mx-auto pb-12">
      {/* Header */}
      <div className="flex items-center gap-3 mb-6">
        <button
          type="button"
          onClick={() => router.back()}
          className="p-2 text-text-tertiary hover:text-text-primary rounded-xl hover:bg-slate-100 active:scale-95 transition-all duration-150 cursor-pointer"
        >
          <ArrowLeftIcon className="w-5 h-5" />
        </button>
        <div>
          <h1 className="text-2xl font-bold text-text-primary tracking-tight">Tambah Warga</h1>
          <p className="text-sm text-text-secondary mt-0.5">Daftarkan warga baru dengan input manual atau import CSV</p>
        </div>
      </div>

      {/* Premium Tab Switcher */}
      <div className="flex items-center gap-1 p-1 bg-slate-50 rounded-xl border border-border mb-5">
        <button
          onClick={() => setTab('manual')}
          className={`flex-1 flex items-center justify-center gap-2 px-4 py-2.5 rounded-lg text-sm font-semibold transition-all duration-150 cursor-pointer active:scale-[0.98] ${
            tab === 'manual'
              ? 'bg-white text-text-primary shadow-sm border border-border'
              : 'text-text-tertiary hover:text-text-primary hover:bg-white/60'
          }`}
        >
          <UserPlusIcon className="w-4 h-4" />
          Manual
        </button>
        <button
          onClick={() => setTab('bulk')}
          className={`flex-1 flex items-center justify-center gap-2 px-4 py-2.5 rounded-lg text-sm font-semibold transition-all duration-150 cursor-pointer active:scale-[0.98] ${
            tab === 'bulk'
              ? 'bg-white text-text-primary shadow-sm border border-border'
              : 'text-text-tertiary hover:text-text-primary hover:bg-white/60'
          }`}
        >
          <ArrowUpTrayIcon className="w-4 h-4" />
          Bulk Import (CSV)
        </button>
      </div>

      {/* Tab indicator line */}
      <div className="relative h-0.5 bg-surface-variant rounded-full overflow-hidden mb-5">
        <div
          className="absolute top-0 h-full bg-primary rounded-full transition-all duration-300 ease-out"
          style={{ width: '50%', left: tab === 'manual' ? '0%' : '50%' }}
        />
      </div>

      {tab === 'manual' ? <ManualForm /> : <BulkImport />}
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
    role_name: 'resident' as RoleKey,
  });

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!tenantId) return;
    setLoading(true);
    try {
      await addResident({ tenant_id: tenantId, ...form });
      setForm({ display_name: '', phone: '', unit_label: '', role_name: 'resident' });
      await swalSuccess('Warga berhasil ditambahkan', `${form.display_name} sudah terdaftar di komunitas.`);
      router.push('/residents');
    } catch (err) {
      await swalError('Gagal menambahkan warga', err instanceof Error ? err.message : 'Terjadi kesalahan.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
      {/* Header */}
      <div className="flex items-center gap-3.5 px-6 py-5 border-b border-border-light bg-slate-50/60">
        <div className="w-11 h-11 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
          <UserPlusIcon className="w-5 h-5 text-primary" />
        </div>
        <div>
          <h2 className="text-base font-bold text-text-primary tracking-tight">Data Warga Baru</h2>
          <p className="text-xs text-text-tertiary mt-0.5">Lengkapi informasi untuk mendaftarkan warga</p>
        </div>
      </div>

      <form onSubmit={handleSubmit} className="p-6 space-y-5">
        {/* Nama */}
        <div>
          <label htmlFor="display_name" className="block text-sm font-semibold text-text-primary mb-2">
            Nama Lengkap <span className="text-error">*</span>
          </label>
          <div className="relative group">
            <UserIcon className="absolute left-3.5 top-1/2 -translate-y-1/2 w-[18px] h-[18px] text-text-tertiary group-focus-within:text-primary transition-colors duration-200" />
            <input
              id="display_name"
              type="text"
              required
              value={form.display_name}
              onChange={(e) => setForm((f) => ({ ...f, display_name: e.target.value }))}
              placeholder="Contoh: Budi Santoso"
              className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 pl-10 pr-4 text-sm text-text-primary
                placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                transition-all duration-200"
            />
          </div>
        </div>

        {/* No HP */}
        <div>
          <label htmlFor="phone" className="block text-sm font-semibold text-text-primary mb-2">
            No HP <span className="text-error">*</span>
          </label>
          <div className="relative group">
            <PhoneIcon className="absolute left-3.5 top-1/2 -translate-y-1/2 w-[18px] h-[18px] text-text-tertiary group-focus-within:text-primary transition-colors duration-200" />
            <input
              id="phone"
              type="tel"
              required
              value={form.phone}
              onChange={(e) => setForm((f) => ({ ...f, phone: e.target.value }))}
              placeholder="08123456789"
              className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 pl-10 pr-4 text-sm text-text-primary tabular-nums
                placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                transition-all duration-200"
            />
          </div>
          <p className="text-xs text-text-tertiary mt-1.5">
            Warga akan login menggunakan No HP ini. Format: 08xx atau +628xx
          </p>
        </div>

        {/* No Rumah */}
        <div>
          <label htmlFor="unit_label" className="block text-sm font-semibold text-text-primary mb-2">
            No Rumah / Unit <span className="text-error">*</span>
          </label>
          <div className="relative group">
            <HomeIcon className="absolute left-3.5 top-1/2 -translate-y-1/2 w-[18px] h-[18px] text-text-tertiary group-focus-within:text-primary transition-colors duration-200" />
            <input
              id="unit_label"
              type="text"
              required
              value={form.unit_label}
              onChange={(e) => setForm((f) => ({ ...f, unit_label: e.target.value }))}
              placeholder="Contoh: Blok A No. 12"
              className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 pl-10 pr-4 text-sm text-text-primary
                placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                transition-all duration-200"
            />
          </div>
          <p className="text-xs text-text-tertiary mt-1.5">Bisa sama untuk anggota keluarga di rumah yang sama</p>
        </div>

        {/* Role Selector — Cards */}
        <div>
          <label className="block text-sm font-semibold text-text-primary mb-2">Role</label>
          <div className="grid grid-cols-3 gap-2.5">
            {roleOptions.map((role) => {
              const isSelected = form.role_name === role.key;
              const colorMap: Record<string, { ring: string; bg: string; text: string; iconBg: string }> = {
                primary: { ring: 'ring-primary', bg: 'bg-primary-50', text: 'text-primary', iconBg: 'bg-primary-50' },
                blue: { ring: 'ring-blue-400', bg: 'bg-blue-50', text: 'text-blue-600', iconBg: 'bg-blue-50' },
                amber: { ring: 'ring-amber-400', bg: 'bg-amber-50', text: 'text-amber-600', iconBg: 'bg-amber-50' },
              };
              const c = colorMap[role.badge];
              return (
                <button
                  key={role.key}
                  type="button"
                  onClick={() => setForm((f) => ({ ...f, role_name: role.key }))}
                  className={`relative flex flex-col items-center gap-2 p-3.5 rounded-xl border text-center transition-all duration-150 cursor-pointer active:scale-[0.98] ${
                    isSelected
                      ? `${c.bg} ${c.ring} border-transparent ring-1 shadow-sm`
                      : 'bg-white border-border hover:border-border-strong hover:bg-slate-50'
                  }`}
                >
                  <div className={`w-8 h-8 rounded-lg ${isSelected ? c.iconBg : 'bg-slate-100'} flex items-center justify-center transition-colors`}>
                    <ShieldCheckIcon className={`w-4 h-4 ${isSelected ? c.text : 'text-text-tertiary'}`} />
                  </div>
                  <div>
                    <p className={`text-xs font-semibold ${isSelected ? 'text-text-primary' : 'text-text-secondary'}`}>{role.label}</p>
                    <p className="text-[10px] text-text-tertiary mt-0.5 leading-tight">{role.desc}</p>
                  </div>
                  {isSelected && (
                    <div className={`absolute top-2 right-2 w-4 h-4 rounded-full ${c.bg} ${c.ring} ring-1 flex items-center justify-center`}>
                      <CheckIcon className={`w-2.5 h-2.5 ${c.text}`} />
                    </div>
                  )}
                </button>
              );
            })}
          </div>
        </div>

        {/* Submit */}
        <div className="flex items-center gap-3 pt-3 border-t border-border-light">
          <button
            type="submit"
            disabled={loading || !tenantId}
            className="inline-flex items-center justify-center gap-2 flex-1 px-5 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
              shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
              hover:-translate-y-[1px] active:scale-[0.98] active:translate-y-0
              disabled:opacity-60 disabled:cursor-not-allowed disabled:hover:translate-y-0
              transition-all duration-200 cursor-pointer"
          >
            {loading ? (
              <>
                <ArrowPathIcon className="w-4 h-4 animate-spin" />
                Menyimpan...
              </>
            ) : (
              <>
                <PlusIcon className="w-4 h-4" />
                Simpan Warga
              </>
            )}
          </button>
          <button
            type="button"
            onClick={() => router.back()}
            className="px-6 py-2.5 border border-border text-sm font-semibold text-text-secondary rounded-xl
              hover:bg-slate-50 hover:border-border-strong transition-all duration-150 cursor-pointer active:scale-[0.98]"
          >
            Batal
          </button>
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
  const fileInputRef = useRef<HTMLInputElement>(null);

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

  /**
   * Robust CSV parser that:
   * - Auto-detects separator (comma or semicolon)
   * - Handles BOM, CRLF, whitespace, and quotes
   * - Maps columns by header name case-insensitively
   */
  function parseCSV(text: string): { headers: string[]; rows: string[][] } {
    // Strip BOM
    let raw = text;
    if (raw.charCodeAt(0) === 0xFEFF) raw = raw.slice(1);
    // Normalise line endings
    raw = raw.replace(/\r\n/g, '\n').replace(/\r/g, '\n');
    const allLines = raw.split('\n');
    const lines = allLines.map(l => l.trim()).filter(l => l.length > 0);
    if (lines.length === 0) return { headers: [], rows: [] };

    // Detect separator: prefer semicolon if present in first line, else comma
    const first = lines[0];
    const semis = (first.match(/;/g) || []).length;
    const commas = (first.match(/,/g) || []).length;
    const sep = semis > commas ? ';' : ',';

    function splitRow(line: string): string[] {
      const cols: string[] = [];
      let current = '';
      let inQuotes = false;
      let quoteChar = '';
      for (let i = 0; i < line.length; i++) {
        const ch = line[i];
        if (!inQuotes && (ch === '"' || ch === "'")) {
          inQuotes = true;
          quoteChar = ch;
        } else if (inQuotes && ch === quoteChar) {
          inQuotes = false;
          quoteChar = '';
        } else if (!inQuotes && ch === sep) {
          cols.push(current.trim());
          current = '';
        } else {
          current += ch;
        }
      }
      cols.push(current.trim());
      return cols;
    }

    const headers = splitRow(lines[0]);
    const rows = lines.slice(1).map(line => splitRow(line)).filter(cols => cols.some(c => c.length > 0));
    return { headers, rows };
  }

  function handleFileUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    setFileName(file.name);
    const reader = new FileReader();
    reader.onload = (event) => {
      const text = event.target?.result as string;
      const { headers, rows } = parseCSV(text);

      if (headers.length === 0) {
        swalError('File tidak valid', 'File kosong.');
        setFileName('');
        return;
      }
      if (rows.length === 0) {
        swalError('File tidak valid', 'File hanya berisi header tanpa data.');
        setFileName('');
        return;
      }

      // Build case-insensitive header index map
      const headerIdx: Record<string, number> = {};
      headers.forEach((h, i) => {
        headerIdx[h.toLowerCase().replace(/\s+/g, '_')] = i;
      });

      // Known aliases: nama, display_name, name, no_rumah, unit_label, address,
      // no_hp, phone, phone_number, telepon, role, status, jabatan
      function getCol(row: string[], ...aliases: string[]): string {
        for (const alias of aliases) {
          const idx = headerIdx[alias];
          if (idx !== undefined && idx < row.length) {
            let v = row[idx];
            // Strip surrounding quotes if any remain
            v = v.replace(/^["']|["']$/g, '');
            return v;
          }
        }
        return '';
      }

      const roleMap: Record<string, string> = {
        warga: 'resident',
        pengurus: 'admin',
        security: 'security',
        admin: 'admin',
        resident: 'resident',
        penjaga: 'security',
      };

      const parsed = rows.map((cols) => {
        const roleRaw = getCol(cols, 'role', 'status', 'jabatan').toLowerCase();
        return {
          display_name: getCol(cols, 'nama', 'display_name', 'name'),
          unit_label: getCol(cols, 'no_rumah', 'unit_label', 'address', 'alamat'),
          phone: getCol(cols, 'no_hp', 'phone', 'phone_number', 'telepon', 'nomor_hp', 'no_telp'),
          role_name: roleMap[roleRaw] ?? 'resident',
        };
      }).filter((r) => r.display_name);

      if (parsed.length === 0) {
        swalError('Data tidak ditemukan', 'Tidak ada baris yang berhasil diproses. Periksa header kolom CSV Anda.');
        setFileName('');
        return;
      }

      setPreview(parsed);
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
        const errorList = res.errors.map((er) => `Baris ${er.row} (${er.phone}): ${er.error}`).join('<br>');
        await Swal.fire({
          icon: res.success > 0 ? 'warning' : 'error',
          iconColor: res.success > 0 ? '#F59E0B' : '#EF4444',
          title: `${res.success} berhasil, ${res.errors.length} gagal`,
          html: `<div style="text-align:left" class="text-xs text-text-secondary max-h-48 overflow-y-auto">${errorList}</div>`,
          confirmButtonText: 'Mengerti',
          buttonsStyling: false,
          customClass: {
            popup: 'rounded-2xl !shadow-[0_20px_60px_rgba(0,0,0,0.12)]',
            title: '!text-lg !font-bold',
            confirmButton:
              'inline-flex items-center justify-center px-5 py-2.5 rounded-xl text-sm font-medium text-white bg-primary hover:bg-primary-dark transition-colors cursor-pointer',
          },
        });
        if (res.success > 0) router.push('/residents');
      }
    } catch (err) {
      await swalError('Gagal import data', err instanceof Error ? err.message : 'Terjadi kesalahan.');
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="space-y-5">
      {/* Template Card */}
      <div className="bg-blue-50 border border-blue-100 rounded-xl p-4 flex items-start gap-3">
        <div className="w-9 h-9 rounded-lg bg-white/80 flex items-center justify-center shrink-0">
          <DocumentArrowDownIcon className="w-5 h-5 text-blue-600" />
        </div>
        <div className="flex-1 min-w-0">
          <p className="text-sm font-bold text-blue-800">Download Template CSV</p>
          <p className="text-xs text-blue-700 mt-0.5 leading-relaxed">
            Format: nama, no_rumah, no_hp, role (warga / pengurus / security). Juga support pemisah <b>;</b> dan variasi header.
          </p>
          <button
            onClick={downloadTemplate}
            className="mt-2.5 inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold bg-white text-blue-700 border border-blue-200
              hover:border-blue-300 hover:bg-blue-50 transition-all duration-150 cursor-pointer active:scale-[0.98]"
          >
            <DocumentArrowDownIcon className="w-3.5 h-3.5" />
            template_warga.csv
          </button>
        </div>
      </div>

      {/* Upload Area */}
      <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
        <div className="px-6 py-5 border-b border-border-light bg-slate-50/60 flex items-center gap-3">
          <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
            <ArrowUpTrayIcon className="w-5 h-5 text-primary" />
          </div>
          <div>
            <h2 className="text-base font-bold text-text-primary tracking-tight">Upload CSV</h2>
            <p className="text-xs text-text-tertiary mt-0.5">Pilih file CSV dan preview sebelum import</p>
          </div>
        </div>

        <div className="p-6">
          <input
            ref={fileInputRef}
            type="file"
            accept=".csv"
            onChange={handleFileUpload}
            className="hidden"
          />
          <button
            type="button"
            onClick={() => fileInputRef.current?.click()}
            className="w-full flex flex-col items-center justify-center gap-2.5 py-8 border-2 border-dashed border-primary/40 bg-white rounded-xl
              hover:bg-primary-50 hover:border-primary transition-all duration-200 cursor-pointer active:scale-[0.98]"
          >
            <div className="w-12 h-12 rounded-full bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
              <ArrowUpTrayIcon className="w-5 h-5 text-primary" />
            </div>
            <div className="text-center">
              <p className="text-sm font-semibold text-text-primary">{fileName || 'Klik untuk upload file CSV'}</p>
              <p className="text-xs text-text-tertiary mt-0.5">Format .csv dengan koma (,) atau titik koma (;). Header wajib ada.</p>
            </div>
          </button>
        </div>
      </div>

      {/* Preview */}
      {preview.length > 0 && (
        <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden animate-slide-up">
          <div className="px-6 py-3.5 border-b border-border-light bg-slate-50/60 flex items-center justify-between">
            <p className="text-sm font-bold text-text-primary">
              Preview: {preview.length} warga
            </p>
            <span className="text-[11px] font-semibold text-text-tertiary bg-slate-100 px-2 py-0.5 rounded-md">
              {preview.length} rows
            </span>
          </div>
          <div className="overflow-x-auto max-h-72 overflow-y-auto">
            <table className="w-full text-sm">
              <thead className="sticky top-0 bg-slate-50/90 backdrop-blur-sm">
                <tr className="border-b border-border">
                  <th className="px-4 py-2.5 text-left text-[10px] font-bold text-text-tertiary uppercase tracking-wider">#</th>
                  <th className="px-4 py-2.5 text-left text-[10px] font-bold text-text-tertiary uppercase tracking-wider">Nama</th>
                  <th className="px-4 py-2.5 text-left text-[10px] font-bold text-text-tertiary uppercase tracking-wider">No Rumah</th>
                  <th className="px-4 py-2.5 text-left text-[10px] font-bold text-text-tertiary uppercase tracking-wider">No HP</th>
                  <th className="px-4 py-2.5 text-left text-[10px] font-bold text-text-tertiary uppercase tracking-wider">Role</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-border-light">
                {preview.map((row, i) => (
                  <tr key={i} className="hover:bg-slate-50/50 transition-colors">
                    <td className="px-4 py-2 text-text-tertiary text-xs tabular-nums">{i + 1}</td>
                    <td className="px-4 py-2 text-text-primary text-xs font-medium">{row.display_name}</td>
                    <td className="px-4 py-2 text-text-secondary text-xs">{row.unit_label}</td>
                    <td className="px-4 py-2 text-text-secondary text-xs tabular-nums">{row.phone}</td>
                    <td className="px-4 py-2">
                      <span className="inline-flex items-center text-[10px] font-medium bg-surface-variant text-text-secondary px-1.5 py-0.5 rounded-md border border-border">
                        {row.role_name}
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <div className="px-6 py-4 border-t border-border-light bg-slate-50/60 flex items-center gap-3">
            <button
              onClick={handleImport}
              disabled={loading || !tenantId}
              className="inline-flex items-center gap-2 px-5 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
                shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
                hover:-translate-y-[1px] active:scale-[0.98] disabled:opacity-60 disabled:hover:translate-y-0
                transition-all duration-200 cursor-pointer"
            >
              {loading ? (
                <>
                  <ArrowPathIcon className="w-4 h-4 animate-spin" />
                  Mengimport...
                </>
              ) : (
                <>
                  <TableCellsIcon className="w-4 h-4" />
                  Import {preview.length} Warga
                </>
              )}
            </button>
            <button
              onClick={() => { setPreview([]); setFileName(''); if (fileInputRef.current) fileInputRef.current.value = ''; }}
              className="px-5 py-2.5 border border-border text-sm font-semibold text-text-secondary rounded-xl
                hover:bg-slate-50 hover:border-border-strong transition-all duration-150 cursor-pointer active:scale-[0.98]"
            >
              Batal
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
