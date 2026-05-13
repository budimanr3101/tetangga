'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import Link from 'next/link';
import { PlusIcon, MapPinIcon } from '@heroicons/react/24/outline';

interface Announcement {
  id: string;
  title: string;
  body: string;
  priority: 'normal' | 'important' | 'urgent';
  is_pinned: boolean;
  read_count: number;
  total_recipients: number;
  created_at: string;
  profiles: { display_name: string } | null;
}

export default function AnnouncementsPage() {
  const [announcements, setAnnouncements] = useState<Announcement[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => { loadAnnouncements(); }, []);

  async function loadAnnouncements() {
    const supabase = createClient();
    const { data } = await supabase
      .from('pengumuman_announcements')
      .select('*, profiles!author_id(display_name)')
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

      <div className="space-y-3">
        {announcements.length === 0 ? (
          <div className="bg-white rounded-card border border-border p-10 text-center shadow-card">
            <div className="w-12 h-12 rounded-full bg-surface-variant mx-auto mb-3 flex items-center justify-center">
              <svg className="w-6 h-6 text-text-tertiary" fill="none" viewBox="0 0 24 24" strokeWidth={1.5} stroke="currentColor">
                <path strokeLinecap="round" strokeLinejoin="round" d="M10.34 15.84c-.688-.06-1.386-.09-2.09-.09H7.5a4.5 4.5 0 110-9h.75c.704 0 1.402-.03 2.09-.09m0 9.18c.253.962.584 1.892.985 2.783.247.55.06 1.21-.463 1.511l-.657.38c-.551.318-1.26.117-1.527-.461a20.845 20.845 0 01-1.44-4.282m3.102.069a18.03 18.03 0 01-.59-4.59c0-1.586.205-3.124.59-4.59m0 9.18a23.848 23.848 0 018.835 2.535M10.34 6.66a23.847 23.847 0 008.835-2.535m0 0A23.74 23.74 0 0018.795 3m.38 1.125a23.91 23.91 0 011.014 5.395m-1.014 8.855c-.118.38-.245.754-.38 1.125m.38-1.125a23.91 23.91 0 001.014-5.395m0-3.46c.495.413.811 1.035.811 1.73 0 .695-.316 1.317-.811 1.73m0-3.46a24.347 24.347 0 010 3.46" />
              </svg>
            </div>
            <p className="text-sm text-text-secondary">Belum ada pengumuman</p>
            <p className="text-xs text-text-tertiary mt-1">Buat pengumuman pertama untuk komunitas</p>
          </div>
        ) : (
          announcements.map((a) => (
            <div
              key={a.id}
              className={`bg-white rounded-card border border-border p-5 shadow-card hover:shadow-card-hover transition-shadow duration-200 relative overflow-hidden ${
                a.priority === 'urgent' ? 'border-l-[3px] border-l-error' :
                a.priority === 'important' ? 'border-l-[3px] border-l-warning' :
                'border-l-[3px] border-l-primary'
              }`}
            >
              <div className="flex items-start justify-between gap-4">
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2 mb-1.5">
                    {a.is_pinned && (
                      <span className="inline-flex items-center gap-1 text-xs text-primary-700 font-medium bg-primary-50 px-1.5 py-0.5 rounded">
                        <MapPinIcon className="w-3 h-3" />
                        Pinned
                      </span>
                    )}
                    {priorityBadge(a.priority)}
                  </div>
                  <h3 className="text-sm font-semibold text-text-primary truncate">{a.title}</h3>
                  <p className="text-sm text-text-secondary mt-1 line-clamp-2">{a.body}</p>
                  <div className="flex items-center gap-3 mt-3 text-xs text-text-tertiary">
                    <span className="font-medium">{a.profiles?.display_name ?? 'Admin'}</span>
                    <span className="w-1 h-1 rounded-full bg-text-tertiary" />
                    <span className="tabular-nums">{new Date(a.created_at).toLocaleDateString('id-ID')}</span>
                    <span className="w-1 h-1 rounded-full bg-text-tertiary" />
                    <span className="tabular-nums">
                      Dibaca {a.read_count}/{a.total_recipients}
                      {a.total_recipients > 0 && (
                        <span className="ml-1 text-text-secondary font-medium">
                          ({Math.round((a.read_count / a.total_recipients) * 100)}%)
                        </span>
                      )}
                    </span>
                  </div>
                </div>
                <div className="flex items-center gap-0.5 flex-shrink-0">
                  <button
                    onClick={() => togglePin(a.id, a.is_pinned)}
                    title={a.is_pinned ? 'Unpin' : 'Pin'}
                    className="p-2 text-text-tertiary hover:text-primary hover:bg-primary-50 rounded-btn transition-colors duration-150 cursor-pointer"
                  >
                    <MapPinIcon className="w-4 h-4" />
                  </button>
                  <button
                    onClick={() => deleteAnnouncement(a.id)}
                    className="p-2 text-text-tertiary hover:text-error hover:bg-red-50 rounded-btn transition-colors duration-150 cursor-pointer text-xs font-medium"
                  >
                    Hapus
                  </button>
                </div>
              </div>
            </div>
          ))
        )}
      </div>
    </div>
  );
}
