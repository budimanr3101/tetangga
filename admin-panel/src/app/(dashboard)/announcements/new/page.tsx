'use client';

import { useState, useRef } from 'react';
import { useRouter } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { PhotoIcon, XMarkIcon, ArrowUpTrayIcon } from '@heroicons/react/24/outline';

interface Attachment {
  url: string;
  filename: string;
  type: string;
}

// Use the same bucket as the mobile app (`post-images`) with an `announcements/` prefix
// so attachments uploaded from either client are interchangeable.
const STORAGE_BUCKET = 'post-images';
const STORAGE_PATH_PREFIX = 'announcements';

export default function NewAnnouncementPage() {
  const router = useRouter();
  const tenantId = useTenantId();
  const fileInputRef = useRef<HTMLInputElement>(null);

  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [priority, setPriority] = useState<'normal' | 'important' | 'urgent'>('normal');
  const [attachments, setAttachments] = useState<Attachment[]>([]);
  const [uploading, setUploading] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  async function handleFileSelect(e: React.ChangeEvent<HTMLInputElement>) {
    const files = Array.from(e.target.files ?? []);
    if (files.length === 0) return;
    if (!tenantId) {
      setError('Tenant belum dipilih');
      return;
    }

    setUploading(true);
    setError('');

    const supabase = createClient();
    const newAttachments: Attachment[] = [];

    for (const file of files) {
      // Validate: max 5MB, image only
      if (file.size > 5 * 1024 * 1024) {
        setError(`${file.name}: ukuran maksimal 5MB`);
        continue;
      }
      if (!file.type.startsWith('image/')) {
        setError(`${file.name}: hanya file gambar yang didukung`);
        continue;
      }

      const ext = file.name.split('.').pop() ?? 'jpg';
      const filename = `${STORAGE_PATH_PREFIX}/${tenantId}/${Date.now()}-${Math.random().toString(36).slice(2, 8)}.${ext}`;

      const { error: uploadError } = await supabase.storage
        .from(STORAGE_BUCKET)
        .upload(filename, file, {
          cacheControl: '3600',
          upsert: false,
          contentType: file.type,
        });

      if (uploadError) {
        setError(`Gagal upload ${file.name}: ${uploadError.message}`);
        continue;
      }

      const { data: { publicUrl } } = supabase.storage
        .from(STORAGE_BUCKET)
        .getPublicUrl(filename);

      newAttachments.push({
        url: publicUrl,
        filename: file.name,
        // Match the mobile app convention: store the generic kind ('image') so list views
        // can filter attachments uniformly with `att.type === 'image'`.
        type: 'image',
      });
    }

    setAttachments(prev => [...prev, ...newAttachments]);
    setUploading(false);
    if (fileInputRef.current) fileInputRef.current.value = '';
  }

  function removeAttachment(index: number) {
    setAttachments(prev => prev.filter((_, i) => i !== index));
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!title.trim() || !body.trim()) {
      setError('Judul dan isi wajib diisi');
      return;
    }
    if (!tenantId) {
      setError('Tenant belum dipilih');
      return;
    }

    setLoading(true);
    setError('');

    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();

    if (!user) {
      setError('Sesi tidak valid');
      setLoading(false);
      return;
    }

    // Count total recipients (active residents in tenant)
    const { count } = await supabase
      .from('profiles')
      .select('*', { count: 'exact', head: true })
      .eq('tenant_id', tenantId)
      .eq('status', 'active');

    const { error: insertError } = await supabase
      .from('pengumuman_announcements')
      .insert({
        tenant_id: tenantId,
        author_id: user.id,
        title: title.trim(),
        body: body.trim(),
        attachments,
        priority,
        total_recipients: count ?? 0,
      });

    if (insertError) {
      setError(`Gagal membuat pengumuman: ${insertError.message}`);
      setLoading(false);
      return;
    }

    router.push('/announcements');
    router.refresh();
  }

  return (
    <div>
      <h1 className="text-2xl font-bold text-text-primary">Buat Pengumuman</h1>
      <p className="text-sm text-text-secondary mt-1">Tulis pengumuman resmi untuk warga</p>

      <form onSubmit={handleSubmit} className="mt-6 space-y-5 max-w-3xl">
        <div>
          <label className="block text-sm font-medium text-[#374151] mb-1.5">Judul</label>
          <input
            type="text"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            placeholder="Judul pengumuman"
            className="w-full px-3 py-2.5 border border-border rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary placeholder:text-text-tertiary"
          />
        </div>

        <div>
          <label className="block text-sm font-medium text-[#374151] mb-1.5">Isi</label>
          <textarea
            value={body}
            onChange={(e) => setBody(e.target.value)}
            placeholder="Tulis isi pengumuman..."
            rows={8}
            className="w-full px-3 py-2.5 border border-border rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary placeholder:text-text-tertiary resize-y"
          />
        </div>

        {/* Image Upload Section */}
        <div>
          <label className="block text-sm font-medium text-[#374151] mb-1.5">
            Foto (opsional)
          </label>

          {/* Attachment thumbnails */}
          {attachments.length > 0 && (
            <div className="grid grid-cols-3 sm:grid-cols-4 gap-2 mb-3">
              {attachments.map((att, i) => (
                <div key={i} className="relative aspect-square rounded-card overflow-hidden border border-border group">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={att.url} alt={att.filename} className="w-full h-full object-cover" />
                  <button
                    type="button"
                    onClick={() => removeAttachment(i)}
                    className="absolute top-1 right-1 w-6 h-6 rounded-full bg-black/60 text-white flex items-center justify-center opacity-0 group-hover:opacity-100 transition-opacity cursor-pointer"
                    aria-label="Hapus foto"
                  >
                    <XMarkIcon className="w-3.5 h-3.5" />
                  </button>
                </div>
              ))}
            </div>
          )}

          {/* Upload button */}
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
            className="inline-flex items-center gap-2 px-4 py-2 border border-dashed border-border rounded-btn text-sm text-text-secondary hover:bg-surface-variant hover:border-primary hover:text-primary transition-colors duration-150 cursor-pointer disabled:opacity-50"
          >
            {uploading ? (
              <>
                <svg className="w-4 h-4 animate-spin" fill="none" viewBox="0 0 24 24">
                  <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" />
                  <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z" />
                </svg>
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
            Maksimal 5MB per foto. Format: JPG, PNG, WEBP.
          </p>
        </div>

        <div>
          <label className="block text-sm font-medium text-[#374151] mb-1.5">Prioritas</label>
          <div className="flex gap-3">
            {(['normal', 'important', 'urgent'] as const).map((p) => (
              <button
                key={p}
                type="button"
                onClick={() => setPriority(p)}
                className={`px-4 py-2 text-sm font-medium rounded-btn border transition-colors cursor-pointer ${
                  priority === p
                    ? p === 'urgent' ? 'bg-error text-white border-error'
                    : p === 'important' ? 'bg-warning text-white border-warning'
                    : 'bg-primary text-white border-primary'
                    : 'border-border text-text-secondary hover:bg-surface-variant'
                }`}
              >
                {p === 'normal' ? 'Normal' : p === 'important' ? 'Penting' : 'Darurat'}
              </button>
            ))}
          </div>
        </div>

        {error && (
          <div className="p-3 bg-red-50 border border-red-100 rounded-btn">
            <p className="text-sm text-error">{error}</p>
          </div>
        )}

        <div className="flex gap-3 pt-2">
          <button
            type="submit"
            disabled={loading || uploading}
            className="px-6 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark disabled:opacity-50 cursor-pointer transition-colors duration-150"
          >
            {loading ? 'Menyimpan...' : 'Publikasikan'}
          </button>
          <button
            type="button"
            onClick={() => router.back()}
            disabled={loading || uploading}
            className="px-6 py-2.5 border border-border text-sm font-medium text-[#374151] rounded-btn hover:bg-surface-variant cursor-pointer disabled:opacity-50"
          >
            Batal
          </button>
        </div>
      </form>
    </div>
  );
}
