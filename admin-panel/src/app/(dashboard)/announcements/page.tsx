'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import Link from 'next/link';
import { PlusIcon, MapPinIcon } from '@heroicons/react/24/outline';
import { NoTenantSelected } from '@/components/no-tenant-selected';

interface Announcement {
  id: string;
  title: string;
  body: string;
  priority: 'normal' | 'important' | 'urgent';
  is_pinned: boolean;
  read_count: number;
  total_recipients: number;
  attachments: { url: string; filename: string; type: string }[];
  created_at: string;
  profiles: { display_name: string } | null;
}

export default function AnnouncementsPage() {
  const [announcements, setAnnouncements] = useState<Announcement[]>([]);
  const [loading, setLoading] = useState(true);
  const [selectedAnnouncement, setSelectedAnnouncement] = useState<Announcement | null>(null);
  const tenantId = useTenantId();

  useEffect(() => { if (tenantId) loadAnnouncements(); }, [tenantId]);

  async function loadAnnouncements() {
    if (!tenantId) return;
    const supabase = createClient();
    const { data } = await supabase
      .from('pengumuman_announcements')
      .select('*, profiles!author_id(display_name)')
      .eq('tenant_id', tenantId)
      .order('is_pinned', { ascending: false })
      .order('created_at', { ascending: false });

    setAnnouncements((data as unknown as Announcement[]) ?? []);
    setLoading(false);
  }

  async function togglePin(id: string, currentPinned: boolean) {
    const supabase = createClient();
    await supabase
      .from('pengumuman_announcements')
      .update({ is_pinned: !currentPinned })
      .eq('id', id);
    loadAnnouncements();
  }

  async function deleteAnnouncement(id: string) {
    if (!confirm('Hapus pengumuman ini?')) return;
    const supabase = createClient();
    await supabase.from('pengumuman_announcements').delete().eq('id', id);
    loadAnnouncements();
  }

  function priorityBadge(priority: string) {
    const styles: Record<string, string> = {
      normal: 'bg-primary-50 text-primary-700 border border-primary-200',
      important: 'bg-amber-50 text-amber-700 border border-amber-200',
      urgent: 'bg-red-50 text-red-700 border border-red-200',
    };
    return (
      <span className={`px-2 py-0.5 text-xs font-medium rounded-pill ${styles[priority]}`}>
        {priority}
      </span>
    );
  }

  if (!tenantId && !loading) {
    return <NoTenantSelected />;
  }

  if (loading) {
    return (
      <div className="space-y-4 animate-fade-in">
        <div>
          <h1 className="text-xl font-semibold text-text-primary">Pengumuman</h1>
          <p className="text-sm text-text-secondary mt-0.5">Memuat...</p>
        </div>
        <div className="space-y-3">
          {[1, 2, 3].map(i => (
            <div key={i} className="bg-white rounded-card border border-border p-5 animate-pulse-soft">
              <div className="h-4 bg-surface-variant rounded w-48 mb-2" />
              <div className="h-3 bg-surface-variant rounded w-full" />
            </div>
          ))}
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-5 animate-fade-in">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-xl font-semibold text-text-primary">Pengumuman</h1>
          <p className="text-sm text-text-secondary mt-0.5">Kelola pengumuman resmi komunitas</p>
        </div>
        <Link
          href="/announcements/new"
          className="inline-flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn
            hover:bg-primary-dark active:scale-[0.98] transition-all duration-150 cursor-pointer shadow-sm"
        >
          <PlusIcon className="w-4 h-4" />
          Buat Pengumuman
        </Link>
      </div>

      <div className="grid grid-cols-1 gap-3">
        {announcements.length === 0 ? (
          <div className="col-span-full bg-white rounded-card border border-border p-10 text-center shadow-card">
            <div className="w-12 h-12 rounded-full bg-surface-variant mx-auto mb-3 flex items-center justify-center">
              <svg className="w-6 h-6 text-text-tertiary" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" d="M10.34 15.84c-.688-.06-1.386-.09-2.09-.09H7.5a4.5 4.5 0 110-9h.75c.704 0 1.402-.03 2.09-.09m0 9.18c.253.962.584 1.892.985 2.783.247.55.06 1.21-.463 1.511l-.657.38c-.551.318-1.26.117-1.527-.461a20.845 20.845 0 01-1.44-4.282m3.102.069a18.03 18.03 0 01-.59-4.59c0-1.586.205-3.124.59-4.59m0 9.18a23.848 23.848 0 018.835 2.535M10.34 6.66a23.847 23.847 0 008.835-2.535m0 0A23.74 23.74 0 0018.795 3m.38 1.125a23.91 23.91 0 011.014 5.395m-1.014 8.855c-.118.38-.245.754-.38 1.125m.38-1.125a23.91 23.91 0 001.014-5.395m0-3.46c.495.413.811 1.035.811 1.73 0 .695-.316 1.317-.811 1.73m0-3.46a24.347 24.347 0 010 3.46" />
              </svg>
            </div>
            <p className="text-sm text-text-secondary">Belum ada pengumuman</p>
            <p className="text-xs text-text-tertiary mt-1">Buat pengumuman pertama untuk komunitas</p>
          </div>
        ) : (
          announcements.map((a) => {
            const imageUrl = a.attachments?.find(att => att.type === 'image')?.url;

            return (
              <div
                key={a.id}
                onClick={() => setSelectedAnnouncement(a)}
                className="group flex items-stretch bg-white rounded-xl border border-slate-200 shadow-sm hover:shadow-md hover:border-slate-300 transition-all duration-150 cursor-pointer overflow-hidden"
              >
                {/* Left: thumbnail (fixed width) */}
                {imageUrl ? (
                  <div className="w-28 flex-shrink-0 bg-slate-100">
                    <img src={imageUrl} alt="" className="w-full h-full object-cover" />
                  </div>
                ) : (
                  <div className={`w-1.5 flex-shrink-0 ${
                    a.priority === 'urgent' ? 'bg-red-500' :
                    a.priority === 'important' ? 'bg-amber-400' :
                    'bg-teal-500'
                  }`} />
                )}
                {/* Right: content */}
                <div className="flex-1 p-4 flex flex-col justify-between min-w-0">
                  <div>
                    <div className="flex items-center gap-1.5 mb-1">
                      {a.is_pinned && (
                        <span className="text-[9px] font-bold text-teal-700 bg-teal-50 border border-teal-100 px-1 py-px rounded">PIN</span>
                      )}
                      <span className={`text-[9px] font-bold px-1 py-px rounded border ${
                        a.priority === 'urgent' ? 'text-red-600 bg-red-50 border-red-100' :
                        a.priority === 'important' ? 'text-amber-600 bg-amber-50 border-amber-100' :
                        'text-slate-400 bg-slate-50 border-slate-100'
                      }`}>
                        {a.priority === 'urgent' ? 'DARURAT' : a.priority === 'important' ? 'PENTING' : 'INFO'}
                      </span>
                    </div>
                    <h3 className="text-sm font-semibold text-slate-900 truncate">{a.title}</h3>
                    <p className="text-xs text-slate-500 mt-0.5 line-clamp-1">{a.body}</p>
                  </div>
                  <div className="flex items-center justify-between mt-2">
                    <span className="text-[11px] text-slate-400">{a.profiles?.display_name ?? 'Admin'} · {new Date(a.created_at).toLocaleDateString('id-ID')}</span>
                    <div className="flex items-center gap-1">
                      <span className="text-[10px] text-slate-400">Dibaca {a.read_count}/{a.total_recipients}</span>
                      <div className="flex items-center gap-0.5 opacity-0 group-hover:opacity-100 transition-opacity ml-2" onClick={(e) => e.stopPropagation()}>
                        <button onClick={() => togglePin(a.id, a.is_pinned)} className="p-1 text-slate-300 hover:text-teal-600 rounded hover:bg-teal-50">
                          <MapPinIcon className="w-3.5 h-3.5" />
                        </button>
                        <button onClick={() => deleteAnnouncement(a.id)} className="p-1 text-slate-300 hover:text-red-600 rounded hover:bg-red-50">
                          <svg className="w-3.5 h-3.5" fill="none" viewBox="0 0 24 24" strokeWidth={2} stroke="currentColor"><path strokeLinecap="round" strokeLinejoin="round" d="M14.74 9l-.346 9m-4.788 0L9.26 9m9.968-3.21c.342.052.682.107 1.022.166m-1.022-.165L18.16 19.673a2.25 2.25 0 01-2.244 2.077H8.084a2.25 2.25 0 01-2.244-2.077L4.772 5.79m14.456 0a48.108 48.108 0 00-3.478-.397m-12 .562c.34-.059.68-.114 1.022-.165m0 0a48.11 48.11 0 013.478-.397m7.5 0v-.916c0-1.18-.91-2.164-2.09-2.201a51.964 51.964 0 00-3.32 0c-1.18.037-2.09 1.022-2.09 2.201v.916m7.5 0a48.667 48.667 0 00-7.5 0" /></svg>
                        </button>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            );
          })
        )}
      </div>

      {/* Detail Modal */}
      {selectedAnnouncement && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/50 backdrop-blur-sm" onClick={() => setSelectedAnnouncement(null)}>
          <div className="bg-white rounded-xl max-w-md w-full max-h-[85vh] overflow-y-auto shadow-2xl" onClick={(e) => e.stopPropagation()}>
            {/* Header */}
            <div className="sticky top-0 bg-white border-b border-slate-100 px-5 py-3 flex items-center justify-between rounded-t-xl">
              <span className={`text-[10px] font-bold px-2 py-0.5 rounded border ${
                selectedAnnouncement.priority === 'urgent' ? 'text-red-700 bg-red-50 border-red-100' :
                selectedAnnouncement.priority === 'important' ? 'text-amber-700 bg-amber-50 border-amber-100' :
                'text-slate-500 bg-slate-50 border-slate-100'
              }`}>
                {selectedAnnouncement.priority === 'urgent' ? 'DARURAT' : selectedAnnouncement.priority === 'important' ? 'PENTING' : 'INFO'}
              </span>
              <button onClick={() => setSelectedAnnouncement(null)} className="p-1 text-slate-400 hover:text-slate-600 rounded-md hover:bg-slate-100">
                <svg className="w-4 h-4" fill="none" viewBox="0 0 24 24" strokeWidth={2} stroke="currentColor"><path strokeLinecap="round" strokeLinejoin="round" d="M6 18L18 6M6 6l12 12" /></svg>
              </button>
            </div>
            {/* Body */}
            <div className="px-5 py-4">
              <h2 className="text-base font-bold text-slate-900">{selectedAnnouncement.title}</h2>
              <p className="text-xs text-slate-400 mt-1">
                {selectedAnnouncement.profiles?.display_name ?? 'Admin'} · {new Date(selectedAnnouncement.created_at).toLocaleDateString('id-ID')}
              </p>
              {/* Image (constrained) */}
              {selectedAnnouncement.attachments?.filter(a => a.type === 'image').map((att, i) => (
                <div key={i} className="mt-4 rounded-lg overflow-hidden border border-slate-100">
                  <img src={att.url} alt="" className="w-full max-h-60 object-contain bg-slate-50" />
                </div>
              ))}
              <p className="text-sm text-slate-700 mt-4 whitespace-pre-wrap leading-relaxed">{selectedAnnouncement.body}</p>
            </div>
            {/* Footer */}
            <div className="px-5 py-3 border-t border-slate-100 text-xs text-slate-400">
              Dibaca {selectedAnnouncement.read_count}/{selectedAnnouncement.total_recipients} warga
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
