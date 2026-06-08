'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import { swalConfirm, swalError, swalToast } from '@/lib/swal';
import {
  TagIcon,
  PlusIcon,
  XMarkIcon,
  ArrowUpIcon,
  ArrowDownIcon,
  CheckIcon,
  HashtagIcon,
  DocumentTextIcon,
  FolderIcon,
} from '@heroicons/react/24/outline';

interface Tag {
  id: string;
  name: string;
  display_name: string;
  sort_order: number;
  is_active: boolean;
}

function tagColor(seed: string) {
  const colors = [
    { bg: 'bg-blue-50', text: 'text-blue-600', ring: 'ring-blue-200' },
    { bg: 'bg-emerald-50', text: 'text-emerald-600', ring: 'ring-emerald-200' },
    { bg: 'bg-amber-50', text: 'text-amber-600', ring: 'ring-amber-200' },
    { bg: 'bg-rose-50', text: 'text-rose-600', ring: 'ring-rose-200' },
    { bg: 'bg-indigo-50', text: 'text-indigo-600', ring: 'ring-indigo-200' },
    { bg: 'bg-primary-50', text: 'text-primary', ring: 'ring-primary-200' },
    { bg: 'bg-cyan-50', text: 'text-cyan-600', ring: 'ring-cyan-200' },
  ];
  let h = 0;
  for (const c of seed) h = (h * 31 + c.charCodeAt(0)) % colors.length;
  return colors[h];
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

  // Auto-slug from display name
  function handleDisplayChange(val: string) {
    setNewTagDisplay(val);
    if (!newTagName.trim()) {
      setNewTagName(val.toLowerCase().replace(/\s+/g, '-').replace(/[^a-z0-9\-]/g, ''));
    }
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
    const action = currentActive ? 'menonaktifkan' : 'mengaktifkan';
    const ok = await swalConfirm({
      title: `${currentActive ? 'Nonaktifkan' : 'Aktifkan'} Tag`,
      text: `Yakin ingin ${action} tag ini?`,
      confirmText: 'Ya, Ubah Status',
    });
    if (!ok) return;

    const supabase = createClient();
    const { error } = await supabase
      .from('papan_warga_tags')
      .update({ is_active: !currentActive })
      .eq('id', id);

    if (error) {
      await swalError('Gagal mengubah status', error.message);
      return;
    }

    await swalToast(currentActive ? 'Tag dinonaktifkan' : 'Tag diaktifkan');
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

  if (!tenantId && !loading) return <NoTenantSelected />;

  if (loading) {
    return (
      <div className="space-y-5 animate-fade-in">
        <div>
          <div className="h-3 w-20 bg-surface-variant rounded mb-2" />
          <div className="h-7 w-40 bg-surface-variant rounded" />
          <div className="h-3 w-56 bg-surface-variant rounded mt-2" />
        </div>
        <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
          {[1, 2].map(i => (
            <div key={i} className="bg-white rounded-xl border border-border p-5 animate-pulse-soft">
              <div className="h-8 w-16 bg-surface-variant rounded mb-2" />
              <div className="h-3 w-24 bg-surface-variant rounded" />
            </div>
          ))}
        </div>
        <div className="h-80 bg-white rounded-xl border border-border animate-pulse-soft" />
      </div>
    );
  }

  const activeCount = tags.filter(t => t.is_active).length;
  const inactiveCount = tags.length - activeCount;

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div className="flex items-end justify-between gap-4">
        <div>
          <p className="eyebrow">Papan Warga</p>
          <h1 className="text-2xl font-bold text-text-primary tracking-tight mt-1">Kelola Tag</h1>
          <p className="text-sm text-text-secondary mt-0.5">Tag untuk mengelompokkan postingan di Papan Warga</p>
        </div>
        <button
          onClick={() => setShowForm(!showForm)}
          className="inline-flex items-center gap-2 px-5 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
            shadow-sm hover:bg-primary-dark active:scale-[0.98] transition-all duration-150 cursor-pointer flex-shrink-0"
        >
          {showForm ? <XMarkIcon className="w-4 h-4" /> : <PlusIcon className="w-4 h-4" />}
          {showForm ? 'Tutup Form' : 'Tambah Tag'}
        </button>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        <div className="bg-white rounded-xl border border-border shadow-card p-4 flex items-center gap-3 overflow-hidden">
          <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
            <TagIcon className="w-5 h-5 text-primary" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{tags.length}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Total Tag</p>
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
          <div className="w-10 h-10 rounded-xl bg-surface-sunken flex items-center justify-center ring-1 ring-border">
            <FolderIcon className="w-5 h-5 text-text-tertiary" />
          </div>
          <div>
            <p className="text-lg font-bold text-text-primary">{inactiveCount}</p>
            <p className="text-[11px] text-text-tertiary font-medium">Nonaktif</p>
          </div>
        </div>
      </div>

      {/* Add Tag Form */}
      {showForm && (
        <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden animate-slide-up">
          <div className="px-6 py-4 border-b border-border-light bg-slate-50/60 flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-primary-50 flex items-center justify-center ring-1 ring-primary-200">
              <TagIcon className="w-5 h-5 text-primary" />
            </div>
            <div>
              <h2 className="text-base font-bold text-text-primary tracking-tight">Tambah Tag Baru</h2>
              <p className="text-xs text-text-tertiary mt-0.5">Slug otomatis terbuat dari nama tampilan</p>
            </div>
          </div>
          <div className="p-6 space-y-4">
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
              {/* Display name */}
              <div>
                <label htmlFor="tag_display" className="block text-sm font-semibold text-text-primary mb-2">
                  Nama Tampilan <span className="text-error">*</span>
                </label>
                <div className="relative group">
                  <DocumentTextIcon className="absolute left-3.5 top-1/2 -translate-y-1/2 w-[18px] h-[18px] text-text-tertiary group-focus-within:text-primary transition-colors duration-200" />
                  <input
                    id="tag_display"
                    type="text"
                    value={newTagDisplay}
                    onChange={(e) => handleDisplayChange(e.target.value)}
                    placeholder="Contoh: Jual Beli"
                    className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 pl-10 pr-4 text-sm text-text-primary
                      placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                      focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                      focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                      transition-all duration-200"
                  />
                </div>
              </div>
              {/* Slug */}
              <div>
                <label htmlFor="tag_slug" className="block text-sm font-semibold text-text-primary mb-2">
                  Slug
                </label>
                <div className="relative group">
                  <HashtagIcon className="absolute left-3.5 top-1/2 -translate-y-1/2 w-[18px] h-[18px] text-text-tertiary group-focus-within:text-primary transition-colors duration-200" />
                  <input
                    id="tag_slug"
                    type="text"
                    value={newTagName}
                    onChange={(e) => setNewTagName(e.target.value)}
                    placeholder="jual-beli"
                    className="w-full rounded-xl border border-slate-200/90 bg-slate-50/60 py-2.5 pl-10 pr-4 text-sm text-text-primary
                      placeholder:text-text-tertiary/70 shadow-[inset_0_1px_2px_rgba(0,0,0,0.04)]
                      focus:bg-white focus:border-primary focus:outline-none focus:ring-2 focus:ring-primary/20
                      focus:shadow-[0_0_0_4px_rgba(13,148,136,0.08),inset_0_1px_2px_rgba(0,0,0,0.04)]
                      transition-all duration-200"
                  />
                </div>
                <p className="text-xs text-text-tertiary mt-1.5">
                  Slug otomatis dari nama tampilan. Bisa diubah manual.
                </p>
              </div>
            </div>

            <div className="flex items-center gap-3 pt-2 border-t border-border-light">
              <button
                onClick={addTag}
                disabled={!newTagName.trim() || !newTagDisplay.trim()}
                className="inline-flex items-center gap-2 px-5 py-2.5 bg-primary text-white text-sm font-semibold rounded-xl
                  shadow-[0_4px_14px_rgba(13,148,136,0.35)] hover:shadow-[0_6px_20px_rgba(13,148,136,0.45)]
                  hover:-translate-y-[1px] active:scale-[0.98] active:translate-y-0
                  disabled:opacity-60 disabled:cursor-not-allowed disabled:hover:translate-y-0
                  transition-all duration-200 cursor-pointer"
              >
                <PlusIcon className="w-4 h-4" />
                Simpan
              </button>
              <button
                onClick={() => { setShowForm(false); setNewTagName(''); setNewTagDisplay(''); }}
                className="px-5 py-2.5 border border-border text-sm font-semibold text-text-secondary rounded-xl
                  hover:bg-slate-50 hover:border-border-strong transition-all duration-150 cursor-pointer active:scale-[0.98]"
              >
                Batal
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Tag List */}
      <div className="bg-white rounded-2xl border border-border shadow-card overflow-hidden">
        <div className="px-5 py-3.5 border-b border-border-light bg-slate-50/60 flex items-center justify-between">
          <h2 className="text-sm font-bold text-text-primary tracking-tight">Daftar Tag</h2>
          <span className="text-[11px] font-semibold text-text-tertiary bg-slate-100 px-2 py-0.5 rounded-md">
            {tags.length} tag
          </span>
        </div>
        {tags.length === 0 ? (
          <div className="px-5 py-12 text-center">
            <div className="w-14 h-14 rounded-full bg-surface-variant mx-auto mb-4 flex items-center justify-center">
              <TagIcon className="w-7 h-7 text-text-tertiary" />
            </div>
            <p className="text-sm font-medium text-text-secondary">Belum ada tag</p>
            <p className="text-xs text-text-tertiary mt-1">Tambahkan tag untuk mengelompokkan postingan</p>
          </div>
        ) : (
          <div className="divide-y divide-border-light/80">
            {tags.map((tag, idx) => {
              const color = tagColor(tag.id);
              const isFirst = idx === 0;
              const isLast = idx === tags.length - 1;
              return (
                <div
                  key={tag.id}
                  className="flex items-center gap-3 px-5 py-3.5 hover:bg-slate-50/50 transition-colors duration-100"
                >
                  {/* Drag handle + arrows */}
                  <div className="flex flex-col gap-0.5 shrink-0">
                    <button
                      onClick={() => moveTag(tag.id, 'up')}
                      disabled={isFirst}
                      className="p-1 rounded-md text-text-tertiary hover:text-text-primary hover:bg-slate-100 disabled:opacity-20
                        transition-colors duration-150 cursor-pointer active:scale-95"
                      title="Naikkan"
                    >
                      <ArrowUpIcon className="w-3.5 h-3.5" />
                    </button>
                    <button
                      onClick={() => moveTag(tag.id, 'down')}
                      disabled={isLast}
                      className="p-1 rounded-md text-text-tertiary hover:text-text-primary hover:bg-slate-100 disabled:opacity-20
                        transition-colors duration-150 cursor-pointer active:scale-95"
                      title="Turunkan"
                    >
                      <ArrowDownIcon className="w-3.5 h-3.5" />
                    </button>
                  </div>

                  {/* Avatar */}
                  <div className={`w-9 h-9 rounded-lg ${color.bg} flex items-center justify-center shrink-0 ring-1 ${color.ring}`}>
                    <span className={`text-xs font-bold ${color.text}`}>{tag.display_name.charAt(0).toUpperCase()}</span>
                  </div>

                  {/* Info */}
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2">
                      <span className={`text-sm font-bold ${tag.is_active ? 'text-text-primary' : 'text-text-tertiary line-through'}`}>
                        {tag.display_name}
                      </span>
                      <span className={`text-[10px] font-medium bg-surface-variant text-text-tertiary px-1.5 py-0.5 rounded-md border border-border`}>
                        #{tag.name}
                      </span>
                      {!tag.is_active && (
                        <span className="text-[10px] font-bold bg-slate-100 text-text-tertiary px-1.5 py-0.5 rounded-md border border-border">
                          Nonaktif
                        </span>
                      )}
                    </div>
                    <p className="text-[11px] text-text-tertiary mt-0.5">
                      Urutan: {tag.sort_order + 1}
                    </p>
                  </div>

                  {/* Toggle */}
                  <label className="relative inline-flex items-center cursor-pointer shrink-0">
                    <input
                      type="checkbox"
                      className="sr-only peer"
                      checked={tag.is_active}
                      onChange={() => toggleTag(tag.id, tag.is_active)}
                    />
                    <div className="w-11 h-6 bg-slate-300 peer-focus:outline-none peer-focus:ring-2 peer-focus:ring-primary/20 rounded-full peer
                      border border-slate-400 shadow-inner
                      peer-checked:border-primary peer-checked:bg-primary peer-checked:shadow-[0_0_8px_rgba(13,148,136,0.3)]
                      peer-checked:after:translate-x-full peer-checked:after:border-white peer-checked:after:shadow-md
                      after:content-[''] after:absolute after:top-[2px] after:left-[2px]
                      after:bg-white after:border after:border-slate-300 after:rounded-full after:h-5 after:w-5
                      after:shadow-sm after:transition-all after:duration-200" />
                  </label>
                </div>
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
}
