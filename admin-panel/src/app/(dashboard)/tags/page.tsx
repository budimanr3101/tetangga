'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { PlusIcon } from '@heroicons/react/24/outline';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import { swalError, swalToast } from '@/lib/swal';

interface Tag {
  id: string;
  name: string;
  display_name: string;
  sort_order: number;
  is_active: boolean;
}

export default function TagsPage() {
  const [tags, setTags] = useState<Tag[]>([]);
  const [loading, setLoading] = useState(true);
  const [newTagName, setNewTagName] = useState('');
  const [newTagDisplay, setNewTagDisplay] = useState('');
  const [showForm, setShowForm] = useState(false);
  const tenantId = useTenantId();

  useEffect(() => { if (tenantId) loadTags(); }, [tenantId]);

  async function loadTags() {
    if (!tenantId) return;
    const supabase = createClient();
    const { data } = await supabase
      .from('papan_warga_tags')
      .select('*')
      .eq('tenant_id', tenantId)
      .order('sort_order', { ascending: true });

    setTags((data as Tag[]) ?? []);
    setLoading(false);
  }

  async function addTag() {
    if (!newTagName.trim() || !newTagDisplay.trim()) return;

    const supabase = createClient();
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return;

    const { data: profile } = await supabase
      .from('profiles')
      .select('tenant_id')
      .eq('id', user.id)
      .single();

    if (!profile) return;

    const maxOrder = tags.length > 0 ? Math.max(...tags.map(t => t.sort_order)) : 0;

    const { error } = await supabase
      .from('papan_warga_tags')
      .insert({
        tenant_id: profile.tenant_id,
        name: newTagName.trim().toLowerCase().replace(/\s+/g, '-'),
        display_name: newTagDisplay.trim(),
        sort_order: maxOrder + 1,
        is_active: true,
      });

    if (error) {
      await swalError('Gagal menambahkan tag', error.message);
      return;
    }

    setNewTagName('');
    setNewTagDisplay('');
    setShowForm(false);
    swalToast('Tag ditambahkan');
    loadTags();
  }

  async function toggleTag(id: string, currentActive: boolean) {
    const supabase = createClient();
    await supabase
      .from('papan_warga_tags')
      .update({ is_active: !currentActive })
      .eq('id', id);
    loadTags();
  }

  async function moveTag(id: string, direction: 'up' | 'down') {
    const idx = tags.findIndex(t => t.id === id);
    if (idx < 0) return;
    if (direction === 'up' && idx === 0) return;
    if (direction === 'down' && idx === tags.length - 1) return;

    const swapIdx = direction === 'up' ? idx - 1 : idx + 1;
    const supabase = createClient();

    await Promise.all([
      supabase.from('papan_warga_tags').update({ sort_order: tags[swapIdx].sort_order }).eq('id', tags[idx].id),
      supabase.from('papan_warga_tags').update({ sort_order: tags[idx].sort_order }).eq('id', tags[swapIdx].id),
    ]);

    loadTags();
  }

  if (!tenantId && !loading) {
    return <NoTenantSelected />;
  }

  if (loading) {
    return (
      <div>
        <h1 className="text-2xl font-bold text-[#111827]">Kelola Tag</h1>
        <p className="text-sm text-[#6B7280] mt-1">Memuat...</p>
      </div>
    );
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-[#111827]">Kelola Tag</h1>
          <p className="text-sm text-[#6B7280] mt-1">Konfigurasi tag untuk Papan Warga</p>
        </div>
        <button
          onClick={() => setShowForm(!showForm)}
          className="inline-flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark"
        >
          <PlusIcon className="w-4 h-4" />
          Tambah Tag
        </button>
      </div>

      {/* Add tag form */}
      {showForm && (
        <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm p-4 space-y-3">
          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Slug (nama internal)</label>
              <input
                type="text"
                value={newTagName}
                onChange={(e) => setNewTagName(e.target.value)}
                placeholder="contoh: jual-beli"
                className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-[#374151] mb-1">Nama tampilan</label>
              <input
                type="text"
                value={newTagDisplay}
                onChange={(e) => setNewTagDisplay(e.target.value)}
                placeholder="contoh: Jual Beli"
                className="w-full px-3 py-2 border border-[#E5E7EB] rounded-btn text-sm focus:outline-none focus:ring-2 focus:ring-primary placeholder:text-[#9CA3AF]"
              />
            </div>
          </div>
          <div className="flex gap-2">
            <button onClick={addTag} className="px-4 py-2 bg-primary text-white text-sm rounded-btn hover:bg-primary-dark">
              Simpan
            </button>
            <button onClick={() => setShowForm(false)} className="px-4 py-2 border border-[#E5E7EB] text-sm text-[#374151] rounded-btn hover:bg-[#F3F4F6]">
              Batal
            </button>
          </div>
        </div>
      )}

      {/* Tag list */}
      <div className="bg-white rounded-card border border-[#E5E7EB] shadow-sm divide-y divide-[#F3F4F6]">
        {tags.length === 0 ? (
          <div className="p-8 text-center">
            <p className="text-sm text-[#6B7280]">Belum ada tag</p>
          </div>
        ) : (
          tags.map((tag, idx) => (
            <div key={tag.id} className="px-4 py-3 flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="flex flex-col gap-0.5">
                  <button
                    onClick={() => moveTag(tag.id, 'up')}
                    disabled={idx === 0}
                    className="text-xs text-[#9CA3AF] hover:text-[#111827] disabled:opacity-30"
                  >▲</button>
                  <button
                    onClick={() => moveTag(tag.id, 'down')}
                    disabled={idx === tags.length - 1}
                    className="text-xs text-[#9CA3AF] hover:text-[#111827] disabled:opacity-30"
                  >▼</button>
                </div>
                <div>
                  <span className={`text-sm font-medium ${tag.is_active ? 'text-[#111827]' : 'text-[#9CA3AF] line-through'}`}>
                    {tag.display_name}
                  </span>
                  <span className="text-xs text-[#9CA3AF] ml-2">({tag.name})</span>
                </div>
              </div>
              <button
                onClick={() => toggleTag(tag.id, tag.is_active)}
                className={`relative inline-flex h-5 w-9 items-center rounded-full transition-colors ${
                  tag.is_active ? 'bg-primary' : 'bg-[#E5E7EB]'
                }`}
              >
                <span className={`inline-block h-3.5 w-3.5 transform rounded-full bg-white transition-transform ${
                  tag.is_active ? 'translate-x-4' : 'translate-x-0.5'
                }`} />
              </button>
            </div>
          ))
        )}
      </div>
    </div>
  );
}
