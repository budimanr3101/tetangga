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
      normal: 'bg-primary/10 text-primary',
      important: 'bg-amber-50 text-warning',
      urgent: 'bg-red-50 text-error',
    };
    return (
      <span className={`px-2 py-0.5 text-xs font-medium rounded-pill ${styles[priority]}`}>
        {priority}
      </span>
    );
  }

  if (loading) {
    return (
      <div>
        <h1 className="text-2xl font-bold text-[#111827]">Pengumuman</h1>
        <p className="text-sm text-[#6B7280] mt-1">Memuat...</p>
      </div>
    );
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-[#111827]">Pengumuman</h1>
          <p className="text-sm text-[#6B7280] mt-1">Kelola pengumuman resmi komunitas</p>
        </div>
        <Link
          href="/announcements/new"
          className="inline-flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn hover:bg-primary-dark transition-colors"
        >
          <PlusIcon className="w-4 h-4" />
          Buat Pengumuman
        </Link>
      </div>

      <div className="space-y-3">
        {announcements.length === 0 ? (
          <div className="bg-white rounded-card border border-[#E5E7EB] p-8 text-center">
            <p className="text-sm text-[#6B7280]">Belum ada pengumuman</p>
          </div>
        ) : (
          announcements.map((a) => (
            <div
              key={a.id}
              className={`bg-white rounded-card border-l-4 border border-[#E5E7EB] p-4 ${
                a.priority === 'urgent' ? 'border-l-error' :
                a.priority === 'important' ? 'border-l-warning' :
                'border-l-primary'
              }`}
            >
              <div className="flex items-start justify-between gap-4">
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2 mb-1">
                    {a.is_pinned && (
                      <span className="text-xs text-primary font-medium">📌 Pinned</span>
                    )}
                    {priorityBadge(a.priority)}
                  </div>
                  <h3 className="text-base font-semibold text-[#111827] truncate">{a.title}</h3>
                  <p className="text-sm text-[#6B7280] mt-1 line-clamp-2">{a.body}</p>
                  <div className="flex items-center gap-4 mt-2 text-xs text-[#9CA3AF]">
                    <span>{a.profiles?.display_name ?? 'Admin'}</span>
                    <span>{new Date(a.created_at).toLocaleDateString('id-ID')}</span>
                    <span>Dibaca: {a.read_count}/{a.total_recipients} ({a.total_recipients > 0 ? Math.round((a.read_count / a.total_recipients) * 100) : 0}%)</span>
                  </div>
                </div>
                <div className="flex items-center gap-1 flex-shrink-0">
                  <button
                    onClick={() => togglePin(a.id, a.is_pinned)}
                    title={a.is_pinned ? 'Unpin' : 'Pin'}
                    className="p-2 text-[#6B7280] hover:text-primary hover:bg-[#F3F4F6] rounded-btn"
                  >
                    <MapPinIcon className="w-4 h-4" />
                  </button>
                  <button
                    onClick={() => deleteAnnouncement(a.id)}
                    className="p-2 text-[#6B7280] hover:text-error hover:bg-red-50 rounded-btn text-xs"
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
