'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { createClient } from '@/lib/supabase/client';

export default function NewAnnouncementPage() {
  const router = useRouter();
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [priority, setPriority] = useState<'normal' | 'important' | 'urgent'>('normal');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!title.trim() || !body.trim()) {
      setError('Judul dan isi wajib diisi');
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

    // Get tenant_id from profile
    const { data: profile } = await supabase
      .from('profiles')
      .select('tenant_id')
      .eq('id', user.id)
      .single();

    if (!profile) {
      setError('Profil tidak ditemukan');
      setLoading(false);
      return;
    }

    // Count total recipients (active residents in tenant)
    const { count } = await supabase
      .from('profiles')
      .select('*', { count: 'exact', head: true })
      .eq('tenant_id', profile.tenant_id)
      .eq('status', 'active');

    const { error: insertError } = await supabase
      .from('pengumuman_announcements')
      .insert({
        tenant_id: profile.tenant_id,
        author_id: user.id,
        title: title.trim(),
        body: body.trim(),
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
    <div className="max-w-2xl">
      <h1 className="text-2xl font-bold text-[#111827]">Buat Pengumuman</h1>
      <p className="text-sm text-[#6B7280] mt-1">Tulis pengumuman resmi untuk warga</p>

      <form onSubmit={handleSubmit} className="mt-6 space-y-4">
        <div>
          <label className="block text-sm font-medium text-[#374151] mb-1.5">Judul</label>
          <input
            type="text"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            placeholder="Judul pengumuman"
            className="w-full px-3 py-2.5 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]"
          />
        </div>

        <div>
          <label className="block text-sm font-medium text-[#374151] mb-1.5">Isi</label>
          <textarea
            value={body}
            onChange={(e) => setBody(e.target.value)}
            placeholder="Tulis isi pengumuman..."
            rows={8}
            className="w-full px-3 py-2.5 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF] resize-y"
          />
        </div>

        <div>
          <label className="block text-sm font-medium text-[#374151] mb-1.5">Prioritas</label>
          <div className="flex gap-3">
            {(['normal', 'important', 'urgent'] as const).map((p) => (
              <button
                key={p}
                type="button"
                onClick={() => setPriority(p)}
                className={`px-4 py-2 text-sm font-medium rounded-btn border transition-colors ${
                  priority === p
                    ? p === 'urgent' ? 'bg-error text-white border-error'
                    : p === 'important' ? 'bg-warning text-white border-warning'
                    : 'bg-primary text-white border-primary'
                    : 'border-[#E5E7EB] text-[#6B7280] hover:bg-[#F3F4F6]'
                }`}
              >
                {p === 'normal' ? 'Normal' : p === 'important' ? 'Penting' : 'Darurat'}
              </button>
            ))}
          </div>
        </div>

        {error && <p className="text-sm text-error">{error}</p>}

        <div className="flex gap-3 pt-2">
          <button
            type="submit"
            disabled={loading}
            className="px-6 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark disabled:opacity-50"
          >
            {loading ? 'Menyimpan...' : 'Publikasikan'}
          </button>
          <button
            type="button"
            onClick={() => router.back()}
            className="px-6 py-2.5 border border-[#E5E7EB] text-sm font-medium text-[#374151] rounded-btn hover:bg-[#F3F4F6]"
          >
            Batal
          </button>
        </div>
      </form>
    </div>
  );
}
