'use client';

import { useEffect, useState, useRef, useCallback } from 'react';
import { useRouter, useParams } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import {
  PhotoIcon,
  XMarkIcon,
  ArrowPathIcon,
  ArrowRightIcon,
  ArrowLeftIcon,
  CheckIcon,
  ExclamationTriangleIcon,
  InformationCircleIcon,
  BellAlertIcon,
} from '@heroicons/react/24/outline';
import {
  Bold, Italic, Underline, Strikethrough, Link, List, ListOrdered,
  Quote, Undo2, Redo2, Eraser, Heading1, Heading2, Pilcrow,
  AlignLeft, AlignCenter, AlignRight,
} from 'lucide-react';

interface Attachment {
  url: string;
  filename: string;
  type: string;
}

const STORAGE_BUCKET = 'post-images';
const STORAGE_PATH_PREFIX = 'announcements';

function exec(cmd: string, val?: string) {
  if (typeof document !== 'undefined') {
    document.execCommand(cmd, false, val);
  }
}

const TOOLBAR_GROUPS = [
  [
    { cmd: 'undo', icon: Undo2, title: 'Undo' },
    { cmd: 'redo', icon: Redo2, title: 'Redo' },
    { cmd: 'removeFormat', icon: Eraser, title: 'Hapus format' },
  ],
  [
    { cmd: 'formatBlock', val: 'H1', icon: Heading1, title: 'Heading 1' },
    { cmd: 'formatBlock', val: 'H2', icon: Heading2, title: 'Heading 2' },
    { cmd: 'formatBlock', val: 'P', icon: Pilcrow, title: 'Paragraf' },
  ],
  [
    { cmd: 'bold', icon: Bold, title: 'Bold' },
    { cmd: 'italic', icon: Italic, title: 'Italic' },
    { cmd: 'underline', icon: Underline, title: 'Underline' },
    { cmd: 'strikeThrough', icon: Strikethrough, title: 'Strikethrough' },
  ],
  [
    { cmd: 'insertUnorderedList', icon: List, title: 'Bullet list' },
    { cmd: 'insertOrderedList', icon: ListOrdered, title: 'Numbered list' },
    { cmd: 'formatBlock', val: 'BLOCKQUOTE', icon: Quote, title: 'Quote' },
  ],
  [
    { cmd: 'justifyLeft', icon: AlignLeft, title: 'Rata kiri' },
    { cmd: 'justifyCenter', icon: AlignCenter, title: 'Rata tengah' },
    { cmd: 'justifyRight', icon: AlignRight, title: 'Rata kanan' },
  ],
];

function LinkButton({ editorRef }: { editorRef: React.RefObject<HTMLDivElement | null> }) {
  const handleLink = () => {
    const url = window.prompt('Masukkan URL:', 'https://');
    if (url && url !== 'https://') exec('createLink', url);
  };
  return (
    <button
      type="button"
      onClick={handleLink}
      className="p-1.5 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-surface-variant active:scale-95 transition-all duration-150 cursor-pointer"
      title="Tambah link"
    >
      <Link className="w-4 h-4" />
    </button>
  );
}

export default function EditAnnouncementPage() {
  const router = useRouter();
  const params = useParams();
  const announcementId = params?.id as string;
  const tenantId = useTenantId();
  const fileInputRef = useRef<HTMLInputElement>(null);
  const editorRef = useRef<HTMLDivElement>(null);

  const [title, setTitle] = useState('');
  const [bodyHtml, setBodyHtml] = useState('');
  const [priority, setPriority] = useState<'normal' | 'important' | 'urgent'>('normal');
  const [attachments, setAttachments] = useState<Attachment[]>([]);
  const [uploading, setUploading] = useState(false);
  const [loading, setLoading] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState('');
  const [activeTools, setActiveTools] = useState<Set<string>>(new Set());

  const priorityMeta = {
    normal: { label: 'Normal', icon: InformationCircleIcon, pill: 'bg-primary/90 text-white border-primary-300', color: 'text-primary' },
    important: { label: 'Penting', icon: BellAlertIcon, pill: 'bg-amber-500/90 text-white border-amber-400', color: 'text-amber-500' },
    urgent: { label: 'Darurat', icon: ExclamationTriangleIcon, pill: 'bg-red-500/90 text-white border-red-400', color: 'text-red-500' },
  };

  useEffect(() => {
    if (!tenantId || !announcementId) return;
    loadAnnouncement();
  }, [tenantId, announcementId]);

  async function loadAnnouncement() {
    setLoading(true);
    setError('');
    const supabase = createClient();
    const { data, error: fetchError } = await supabase
      .from('pengumuman_announcements')
      .select('title, body, priority, attachments')
      .eq('id', announcementId)
      .eq('tenant_id', tenantId)
      .single();

    if (fetchError || !data) {
      setError('Pengumuman tidak ditemukan atau akses ditolak.');
      setLoading(false);
      return;
    }

    setTitle(data.title ?? '');
    setBodyHtml(data.body ?? '');
    setPriority(data.priority ?? 'normal');
    setAttachments((data.attachments as Attachment[]) ?? []);
    setLoading(false);

    // Populate WYSIWYG editor after mount
    requestAnimationFrame(() => {
      if (editorRef.current) {
        editorRef.current.innerHTML = data.body ?? '';
      }
    });
  }

  const checkActive = useCallback(() => {
    if (!editorRef.current) return;
    const s = new Set<string>();
    ['bold', 'italic', 'underline', 'strikeThrough', 'insertUnorderedList', 'insertOrderedList', 'justifyLeft', 'justifyCenter', 'justifyRight'].forEach((cmd) => {
      try {
        if (document.queryCommandState?.(cmd)) s.add(cmd);
      } catch {}
    });
    setActiveTools(s);
  }, []);

  async function handleFileSelect(e: React.ChangeEvent<HTMLInputElement>) {
    const files = Array.from(e.target.files ?? []);
    if (files.length === 0) return;
    if (!tenantId) { setError('Tenant belum dipilih'); return; }

    setUploading(true); setError('');
    const supabase = createClient();
    const newAttachments: Attachment[] = [];

    for (const file of files) {
      if (file.size > 5 * 1024 * 1024) { setError(`${file.name}: maksimal 5MB`); continue; }
      if (!file.type.startsWith('image/')) { setError(`${file.name}: hanya gambar`); continue; }

      const ext = file.name.split('.').pop() ?? 'jpg';
      const filename = `${STORAGE_PATH_PREFIX}/${tenantId}/${Date.now()}-${Math.random().toString(36).slice(2, 8)}.${ext}`;

      const { error: uploadError } = await supabase.storage.from(STORAGE_BUCKET).upload(filename, file, {
        cacheControl: '3600', upsert: false, contentType: file.type,
      });
      if (uploadError) { setError(`Gagal upload ${file.name}`); continue; }

      const { data: { publicUrl } } = supabase.storage.from(STORAGE_BUCKET).getPublicUrl(filename);
      newAttachments.push({ url: publicUrl, filename: file.name, type: 'image' });
    }

    setAttachments((prev) => [...prev, ...newAttachments]);
    setUploading(false);
    if (fileInputRef.current) fileInputRef.current.value = '';
  }

  function removeAttachment(index: number) {
    setAttachments((prev) => prev.filter((_, i) => i !== index));
  }

  function insertImageIntoEditor(url: string) {
    exec('insertImage', url);
    if (editorRef.current) {
      setBodyHtml(editorRef.current.innerHTML);
    }
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    const bodyText = bodyHtml.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim();
    if (!title.trim() || !bodyText) { setError('Judul dan isi wajib diisi'); return; }
    if (!tenantId) { setError('Tenant belum dipilih'); return; }

    setSaving(true); setError('');
    const supabase = createClient();

    const { error: updateError } = await supabase
      .from('pengumuman_announcements')
      .update({
        title: title.trim(),
        body: bodyHtml.trim(),
        priority,
        attachments,
        updated_at: new Date().toISOString(),
      })
      .eq('id', announcementId)
      .eq('tenant_id', tenantId);

    if (updateError) {
      setError(`Gagal menyimpan: ${updateError.message}`);
      setSaving(false);
      return;
    }

    router.push('/announcements');
    router.refresh();
  }

  if (loading) {
    return (
      <div className="max-w-3xl mx-auto pb-12 animate-fade-in">
        <div className="flex items-center gap-3 mb-6">
          <button
            type="button"
            onClick={() => router.back()}
            className="p-2 text-text-tertiary hover:text-text-primary rounded-xl hover:bg-slate-100 active:scale-95 transition-all duration-150 cursor-pointer"
          >
            <ArrowLeftIcon className="w-5 h-5" />
          </button>
          <div>
            <h1 className="text-2xl font-bold text-text-primary tracking-tight">Edit Pengumuman</h1>
            <p className="text-sm text-text-secondary mt-0.5">Memuat data...</p>
          </div>
        </div>
        <div className="space-y-4 animate-pulse">
          <div className="h-10 bg-surface-variant rounded-xl" />
          <div className="h-48 bg-surface-variant rounded-xl" />
          <div className="h-10 bg-surface-variant rounded-xl w-1/2" />
        </div>
      </div>
    );
  }

  return (
    <div className="max-w-3xl mx-auto pb-12 animate-fade-in">
      <div className="flex items-center gap-3 mb-6">
        <button
          type="button"
          onClick={() => router.back()}
          className="p-2 text-text-tertiary hover:text-text-primary rounded-xl hover:bg-slate-100 active:scale-95 transition-all duration-150 cursor-pointer"
        >
          <ArrowLeftIcon className="w-5 h-5" />
        </button>
        <div>
          <h1 className="text-2xl font-bold text-text-primary tracking-tight">Edit Pengumuman</h1>
          <p className="text-sm text-text-secondary mt-0.5">Perbarui pengumuman resmi untuk warga</p>
        </div>
      </div>

      {error && error.includes('tidak ditemukan') ? (
        <div className="flex items-start gap-2.5 p-4 bg-red-50 border border-red-100 rounded-xl">
          <ExclamationTriangleIcon className="w-5 h-5 text-error mt-0.5 flex-shrink-0" />
          <p className="text-sm text-error">{error}</p>
        </div>
      ) : (
        <form onSubmit={handleSubmit} className="space-y-5">
          {/* Title */}
          <div>
            <label className="block text-sm font-semibold text-text-primary mb-2">Judul</label>
            <input
              type="text"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              placeholder="Contoh: Rapat Koordinasi Warga Bulan Juni"
              className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 px-4 text-sm text-text-primary
                placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                transition-all duration-200"
            />
          </div>

          {/* WYSIWYG Editor */}
          <div>
            <label className="block text-sm font-semibold text-text-primary mb-2">Isi Pengumuman</label>
            <div className="rounded-xl border border-slate-200/90 bg-white shadow-card overflow-hidden focus-within:border-primary focus-within:ring-2 focus-within:ring-primary/20 focus-within:shadow-[0_0_0_4px_rgba(13,148,136,0.08)] transition-all duration-200">
              <div className="flex flex-wrap items-center gap-0.5 px-3 py-2 border-b border-slate-100 bg-slate-50/60">
                {TOOLBAR_GROUPS.map((group, gi) => (
                  <div key={gi} className="flex items-center">
                    {group.map((tool) => {
                      const Icon = tool.icon;
                      const isActive = activeTools.has(tool.cmd);
                      return (
                        <button
                          key={tool.cmd + (tool.val ?? '')}
                          type="button"
                          onClick={() => {
                            editorRef.current?.focus();
                            exec(tool.cmd, tool.val);
                            checkActive();
                          }}
                          className={`p-1.5 rounded-lg transition-all duration-150 cursor-pointer ${
                            isActive
                              ? 'bg-primary/10 text-primary'
                              : 'text-text-tertiary hover:text-text-primary hover:bg-surface-variant'
                          } active:scale-95`}
                          title={tool.title}
                        >
                          <Icon className="w-4 h-4" />
                        </button>
                      );
                    })}
                    {gi < TOOLBAR_GROUPS.length - 1 && (
                      <div className="w-px h-5 bg-border mx-1" />
                    )}
                  </div>
                ))}
                <LinkButton editorRef={editorRef} />
              </div>

              <div
                ref={editorRef}
                contentEditable
                onInput={() => {
                  if (editorRef.current) setBodyHtml(editorRef.current.innerHTML);
                  checkActive();
                }}
                onKeyUp={checkActive}
                onMouseUp={checkActive}
                onClick={checkActive}
                className="min-h-[220px] px-4 py-3 text-[15px] text-text-secondary leading-[1.7] outline-none break-words overflow-wrap-anywhere empty:before:content-[attr(data-placeholder)] empty:before:text-text-tertiary/50"
                data-placeholder="Tulis isi pengumuman di sini... (Bold, list, heading, dll.)"
                suppressContentEditableWarning
              />
            </div>
          </div>

          {/* Priority */}
          <div>
            <label className="block text-sm font-semibold text-text-primary mb-2">Prioritas</label>
            <div className="flex flex-wrap gap-2.5">
              {(['normal', 'important', 'urgent'] as const).map((p) => {
                const meta = priorityMeta[p];
                const Icon = meta.icon;
                const isSelected = priority === p;
                return (
                  <button
                    key={p}
                    type="button"
                    onClick={() => setPriority(p)}
                    className={`inline-flex items-center gap-2 px-4 py-2.5 rounded-xl text-sm font-semibold border transition-all duration-150 cursor-pointer active:scale-[0.98] ${
                      isSelected
                        ? meta.pill + ' shadow-sm'
                        : 'bg-white text-text-secondary border-border hover:border-primary hover:text-primary'
                    }`}
                  >
                    <Icon className={`w-4 h-4 ${isSelected ? '' : meta.color}`} />
                    {meta.label}
                    {isSelected && <CheckIcon className="w-3.5 h-3.5" />}
                  </button>
                );
              })}
            </div>
          </div>

          {/* Image Upload */}
          <div>
            <label className="block text-sm font-semibold text-text-primary mb-2">Lampiran Foto</label>

            {attachments.length > 0 && (
              <div className="grid grid-cols-4 sm:grid-cols-5 gap-2.5 mb-3">
                {attachments.map((att, i) => (
                  <div key={i} className="relative aspect-square rounded-xl overflow-hidden border border-border group bg-surface-sunken">
                    <img src={att.url} alt={att.filename} className="w-full h-full object-cover group-hover:scale-105 transition-transform duration-300" />
                    <button
                      type="button"
                      onClick={() => removeAttachment(i)}
                      className="absolute top-1.5 right-1.5 w-6 h-6 rounded-full bg-black/60 text-white flex items-center justify-center opacity-0 group-hover:opacity-100 transition-opacity cursor-pointer hover:bg-black/80 active:scale-95"
                      aria-label="Hapus foto"
                    >
                      <XMarkIcon className="w-3.5 h-3.5" />
                    </button>
                    <button
                      type="button"
                      onClick={() => insertImageIntoEditor(att.url)}
                      className="absolute bottom-1.5 left-1.5 px-2 py-1 rounded-md bg-black/60 text-white text-[10px] font-medium opacity-0 group-hover:opacity-100 transition-opacity cursor-pointer hover:bg-black/80 active:scale-95"
                    >
                      Sisip
                    </button>
                  </div>
                ))}
              </div>
            )}

            <input
              ref={fileInputRef}
              type="file"
              accept="image/*"
              multiple
              onChange={handleFileSelect}
              disabled={uploading}
              className="hidden"
            />
            <button
              type="button"
              onClick={() => fileInputRef.current?.click()}
              disabled={uploading}
              className="inline-flex items-center gap-2 px-4 py-2.5 border-2 border-dashed border-primary/40 bg-white rounded-xl text-sm font-semibold text-text-primary
                shadow-sm hover:bg-primary-50 hover:border-primary hover:text-primary
                transition-all duration-150 cursor-pointer disabled:opacity-50 active:scale-[0.98]"
            >
              {uploading ? (
                <>
                  <ArrowPathIcon className="w-4 h-4 animate-spin" />
                  Mengupload...
                </>
              ) : (
                <>
                  <PhotoIcon className="w-4 h-4" />
                  Tambah Foto
                </>
              )}
            </button>
            <p className="text-xs text-text-tertiary mt-1.5">
              Maksimal 5MB per foto. Klik &quot;Sisip&quot; untuk menambahkan ke dalam isi.
            </p>
          </div>

          {error && (
            <div className="flex items-start gap-2.5 p-3 bg-red-50 border border-red-100 rounded-xl">
              <ExclamationTriangleIcon className="w-4 h-4 text-error mt-0.5 flex-shrink-0" />
              <p className="text-sm text-error">{error}</p>
            </div>
          )}

          {/* Actions */}
          <div className="flex items-center gap-3 pt-2">
            <button
              type="submit"
              disabled={saving || uploading}
              className="inline-flex items-center gap-2 px-6 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
                shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
                hover:-translate-y-[1px] active:scale-[0.98] active:translate-y-0
                disabled:opacity-60 disabled:cursor-not-allowed
                transition-all duration-200 cursor-pointer"
            >
              {saving ? (
                <>
                  <ArrowPathIcon className="w-4 h-4 animate-spin" />
                  Menyimpan...
                </>
              ) : (
                <>
                  Simpan Perubahan
                  <ArrowRightIcon className="w-4 h-4" />
                </>
              )}
            </button>
            <button
              type="button"
              onClick={() => router.back()}
              disabled={saving || uploading}
              className="px-6 py-2.5 border border-border text-sm font-semibold text-text-secondary rounded-xl
                hover:bg-slate-50 hover:border-border-strong
                transition-all duration-150 cursor-pointer disabled:opacity-50 active:scale-[0.98]"
            >
              Batal
            </button>
          </div>
        </form>
      )}
    </div>
  );
}
