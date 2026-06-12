'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import Link from 'next/link';
import Image from 'next/image';
import {
  PlusIcon,
  MapPinIcon,
  TrashIcon,
  XMarkIcon,
  MegaphoneIcon,
  ExclamationTriangleIcon,
  InformationCircleIcon,
  BellAlertIcon,
  DocumentTextIcon,
  ClockIcon,
  EyeIcon,
  PaperClipIcon,
  CheckIcon,
  PencilIcon,
} from '@heroicons/react/24/outline';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import { swalConfirm, swalToast } from '@/lib/swal';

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

const priorityMeta = {
  urgent: {
    label: 'Darurat',
    bg: 'bg-red-500',
    pill: 'bg-red-500/90 text-white border-red-400',
    text: 'text-red-600',
    dot: 'bg-red-500',
    icon: ExclamationTriangleIcon,
  },
  important: {
    label: 'Penting',
    bg: 'bg-amber-500',
    pill: 'bg-amber-500/90 text-white border-amber-400',
    text: 'text-amber-600',
    dot: 'bg-amber-500',
    icon: BellAlertIcon,
  },
  normal: {
    label: 'Info',
    bg: 'bg-primary',
    pill: 'bg-primary/90 text-white border-primary-300',
    text: 'text-primary-600',
    dot: 'bg-primary',
    icon: InformationCircleIcon,
  },
};

export default function AnnouncementsPage() {
  const [announcements, setAnnouncements] = useState<Announcement[]>([]);
  const [loading, setLoading] = useState(true);
  const [selectedAnnouncement, setSelectedAnnouncement] = useState<Announcement | null>(null);
  const [zoomedImage, setZoomedImage] = useState<string | null>(null);
  const tenantId = useTenantId();

  useEffect(() => {
    if (tenantId) loadAnnouncements();
  }, [tenantId]);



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
    const nextPinned = !currentPinned;
    const supabase = createClient();
    await supabase
      .from('pengumuman_announcements')
      .update({ is_pinned: nextPinned })
      .eq('id', id);

    // Optimistically update local state — instant UI feedback
    setAnnouncements((prev) =>
      prev.map((a) => (a.id === id ? { ...a, is_pinned: nextPinned } : a))
    );
    setSelectedAnnouncement((prev) =>
      prev && prev.id === id ? { ...prev, is_pinned: nextPinned } : prev
    );

    swalToast(nextPinned ? 'Pengumuman disematkan' : 'Pin dilepas');
  }

  async function deleteAnnouncement(id: string) {
    const ok = await swalConfirm({
      title: 'Hapus pengumuman?',
      text: 'Pengumuman yang dihapus tidak bisa dikembalikan.',
      confirmText: 'Hapus',
      destructive: true,
    });
    if (!ok) return;
    const supabase = createClient();
    await supabase.from('pengumuman_announcements').delete().eq('id', id);

    // Optimistically remove from local state
    setAnnouncements((prev) => prev.filter((a) => a.id !== id));
    setSelectedAnnouncement((prev) => (prev?.id === id ? null : prev));

    swalToast('Pengumuman dihapus');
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
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
          {[1, 2, 3].map((i) => (
            <div key={i} className="bg-white rounded-xl border border-border overflow-hidden animate-pulse-soft">
              <div className="aspect-[3/2] bg-surface-variant" />
              <div className="p-4 space-y-2">
                <div className="h-4 bg-surface-variant rounded w-3/4" />
                <div className="h-3 bg-surface-variant rounded w-full" />
                <div className="h-3 bg-surface-variant rounded w-2/3" />
              </div>
            </div>
          ))}
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div className="flex items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-semibold text-text-primary tracking-tight">Pengumuman</h1>
          <p className="text-sm text-text-secondary mt-0.5">Kelola pengumuman resmi komunitas</p>
        </div>
        <Link
          href="/announcements/new"
          className="inline-flex items-center gap-2 px-4 py-2.5 bg-primary text-white text-sm font-medium rounded-btn
            hover:bg-primary-dark active:scale-[0.98] transition-all duration-150 cursor-pointer shadow-sm flex-shrink-0"
        >
          <PlusIcon className="w-4 h-4" />
          Buat Pengumuman
        </Link>
      </div>

      {/* List — Grid Card Shop Style */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
        {announcements.length === 0 ? (
          <div className="col-span-full bg-white rounded-card border border-border p-10 text-center shadow-card">
            <div className="w-14 h-14 rounded-full bg-surface-variant mx-auto mb-4 flex items-center justify-center">
              <MegaphoneIcon className="w-7 h-7 text-text-tertiary" />
            </div>
            <p className="text-sm font-medium text-text-secondary">Belum ada pengumuman</p>
            <p className="text-xs text-text-tertiary mt-1.5 max-w-xs mx-auto">
              Buat pengumuman pertama untuk menyampaikan informasi penting kepada warga
            </p>
          </div>
        ) : (
          announcements.map((a) => {
            const meta = priorityMeta[a.priority];
            const PriorityIcon = meta.icon;
            const imageUrl = a.attachments?.find((att) => att.type === 'image')?.url;
            const fileAttachments = a.attachments?.filter((att) => att.type !== 'image') ?? [];

            return (
              <div
                key={a.id}
                className="group bg-white rounded-xl border border-border shadow-card
                  hover:shadow-card-hover hover:border-border-strong hover:-translate-y-0.5
                  transition-all duration-200 overflow-hidden flex flex-col"
              >
                {/* Image Area */}
                <div
                  className="relative aspect-[3/2] overflow-hidden bg-surface-sunken cursor-pointer"
                  onClick={() => setSelectedAnnouncement(a)}
                >
                  {imageUrl ? (
                    <Image
                      src={imageUrl}
                      alt={a.title}
                      fill
                      className="object-cover group-hover:scale-105 transition-transform duration-300"
                      sizes="(max-width: 640px) 100vw, (max-width: 1024px) 50vw, 33vw"
                    />
                  ) : (
                    <div className="absolute inset-0 flex items-center justify-center bg-primary-50">
                      <MegaphoneIcon className="w-12 h-12 text-primary/20" />
                    </div>
                  )}

                  {/* Floating badges */}
                  <div className="absolute top-2.5 left-2.5 flex items-center gap-1.5">
                    {a.is_pinned && (
                      <span className="inline-flex items-center gap-1 text-[10px] font-bold text-primary bg-white/90 backdrop-blur-sm border border-primary-100 px-1.5 py-0.5 rounded-md shadow-sm">
                        <MapPinIcon className="w-2.5 h-2.5" />
                        PINNED
                      </span>
                    )}
                  </div>
                  <div className="absolute top-2.5 right-2.5">
                    <span className={`inline-flex items-center gap-1 text-[10px] font-bold px-1.5 py-0.5 rounded-md shadow-sm ${meta.pill} backdrop-blur-md`}>
                      <PriorityIcon className="w-2.5 h-2.5" />
                      {meta.label}
                    </span>
                  </div>
                  {fileAttachments.length > 0 && (
                    <div className="absolute bottom-2.5 right-2.5">
                      <span className="inline-flex items-center gap-1 text-[10px] font-medium text-text-secondary bg-white/90 backdrop-blur-sm border border-border px-1.5 py-0.5 rounded-md shadow-sm">
                        <PaperClipIcon className="w-2.5 h-2.5" />
                        {fileAttachments.length}
                      </span>
                    </div>
                  )}
                </div>

                {/* Content Area */}
                <div
                  className="p-4 flex flex-col flex-1 cursor-pointer"
                  onClick={() => setSelectedAnnouncement(a)}
                >
                  <h3 className="text-[15px] font-bold text-text-primary line-clamp-2 group-hover:text-primary transition-colors duration-200 leading-snug tracking-tight">
                    {a.title}
                  </h3>
                  <p className="text-xs text-text-secondary mt-1.5 line-clamp-2 leading-relaxed flex-1">
                    {a.body}
                  </p>

                  {/* Footer inside card */}
                  <div className="mt-3 pt-3 border-t border-border">
                    <div className="flex items-center gap-2">
                      {/* Pin button */}
                      <button
                        onClick={(e) => {
                          e.stopPropagation();
                          togglePin(a.id, a.is_pinned);
                        }}
                        className={`inline-flex items-center justify-center gap-1.5 flex-1 px-3 py-1.5 rounded-lg text-[11px] font-semibold transition-all duration-150 cursor-pointer active:scale-[0.98] ${
                          a.is_pinned
                            ? 'bg-white text-error border border-red-200 hover:border-red-300 hover:bg-red-50'
                            : 'bg-primary text-white border border-primary hover:bg-primary-dark shadow-sm'
                        }`}
                      >
                        <MapPinIcon className="w-3 h-3" />
                        {a.is_pinned ? 'UNPIN' : 'PIN'}
                      </button>
                      {/* Delete button */}
                      <button
                        onClick={(e) => {
                          e.stopPropagation();
                          deleteAnnouncement(a.id);
                        }}
                        className="inline-flex items-center justify-center gap-1.5 px-3 py-1.5 rounded-lg text-[11px] font-semibold bg-white text-error border border-border
                          hover:border-red-200 hover:bg-red-50 transition-all duration-150 cursor-pointer active:scale-[0.98]"
                      >
                        <TrashIcon className="w-3 h-3" />
                        Hapus
                      </button>
                    </div>
                    <div className="flex items-center gap-2.5 mt-2">
                      <span className="text-[10px] text-text-tertiary flex items-center gap-1">
                        <ClockIcon className="w-3 h-3" />
                        {new Date(a.created_at).toLocaleDateString('id-ID', {
                          day: 'numeric',
                          month: 'short',
                        })}
                      </span>
                      <span className="text-[10px] text-text-tertiary flex items-center gap-1">
                        <EyeIcon className="w-3 h-3" />
                        {a.read_count}/{a.total_recipients}
                      </span>
                    </div>
                  </div>
                </div>
              </div>
            );
          })
        )}
      </div>

      {/* Detail Modal — Hero Image Card Style */}
      {selectedAnnouncement && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-3 sm:p-6 bg-black/60 backdrop-blur-sm animate-backdrop-fade"
          onClick={() => setSelectedAnnouncement(null)}
        >
          <div
            className="relative bg-white rounded-2xl max-w-[680px] w-full max-h-[92vh] overflow-hidden shadow-[0_24px_80px_rgba(0,0,0,0.18)] animate-modal-scale flex flex-col"
            onClick={(e) => e.stopPropagation()}
          >
            {/* Hero Image Section */}
            <div className="relative shrink-0">
              {selectedAnnouncement.attachments?.filter((att) => att.type === 'image').length > 0 ? (
                <button
                  type="button"
                  onClick={() => setZoomedImage(selectedAnnouncement.attachments.filter((att) => att.type === 'image')[0].url)}
                  className="relative w-full aspect-[16/10] overflow-hidden cursor-pointer group"
                >
                  <Image
                    src={selectedAnnouncement.attachments.filter((att) => att.type === 'image')[0].url}
                    alt={selectedAnnouncement.title}
                    fill
                    className="object-cover transition-transform duration-300 group-hover:scale-105"
                    sizes="(max-width: 560px) 100vw, 520px"
                  />
                  <div className="absolute inset-0 flex items-center justify-center bg-black/0 group-hover:bg-black/20 transition-colors duration-200">
                    <span className="opacity-0 group-hover:opacity-100 transition-opacity duration-200 inline-flex items-center gap-1.5 px-3 py-1.5 bg-white/90 backdrop-blur-md rounded-full text-xs font-medium text-text-primary shadow-sm">
                      <EyeIcon className="w-3.5 h-3.5" />
                      Klik untuk perbesar
                    </span>
                  </div>
                  <div className="absolute inset-x-0 bottom-0 h-24 bg-slate-900/70 backdrop-blur-[2px]" />
                </button>
              ) : (
                <div className="w-full aspect-[16/10] bg-primary-50 flex items-center justify-center relative">
                  <div className="absolute inset-0 opacity-[0.03] bg-[radial-gradient(circle_at_30%_30%,_#0D9488_0%,_transparent_60%)]" />
                  <MegaphoneIcon className="w-14 h-14 text-primary/20" />
                  <div className="absolute inset-x-0 bottom-0 h-20 bg-slate-900/70 backdrop-blur-[2px]" />
                </div>
              )}

              {/* Floating badges on image */}
              <div className="absolute top-3 left-3 flex items-center gap-2">
                {selectedAnnouncement.is_pinned && (
                  <span className="inline-flex items-center gap-1 text-[10px] font-bold text-primary bg-white/90 backdrop-blur-md border border-primary-200 px-2 py-1 rounded-lg shadow-sm">
                    <MapPinIcon className="w-3 h-3" />
                    PINNED
                  </span>
                )}
              </div>

              <div className="absolute top-3 right-14 flex items-center gap-2">
                {((): React.ReactNode => {
                  const m = priorityMeta[selectedAnnouncement.priority];
                  const Icon = m.icon;
                  return (
                    <span
                      className={`inline-flex items-center gap-1 text-[10px] font-bold px-2 py-1 rounded-lg shadow-sm ${m.pill} backdrop-blur-md`}
                    >
                      <Icon className="w-3 h-3" />
                      {m.label}
                    </span>
                  );
                })()}
              </div>

              {/* Close button */}
              <button
                onClick={() => setSelectedAnnouncement(null)}
                className="absolute top-3 right-3 p-2 bg-white/90 backdrop-blur-md text-text-tertiary hover:text-text-primary rounded-xl border border-white/50 shadow-sm
                  hover:bg-white active:scale-95 transition-all duration-150 cursor-pointer"
                aria-label="Tutup"
              >
                <XMarkIcon className="w-4 h-4" />
              </button>

              {/* Title overlaid on image bottom */}
              <div className="absolute inset-x-0 bottom-0 p-4 pt-8">
                <h2 className="text-lg sm:text-xl font-bold text-white leading-snug drop-shadow-[0_1px_4px_rgba(0,0,0,0.5)]">
                  {selectedAnnouncement.title}
                </h2>
              </div>
            </div>

            {/* Scrollable Body */}
            <div className="overflow-y-auto flex-1">
              <div className="px-5 py-5">
                {/* Author & Meta */}
                <div className="flex items-center gap-3 mb-5">
                  <div className="w-10 h-10 rounded-full bg-primary/10 flex items-center justify-center shrink-0 ring-2 ring-white shadow-sm">
                    <DocumentTextIcon className="w-5 h-5 text-primary" />
                  </div>
                  <div className="min-w-0">
                    <p className="text-sm font-semibold text-text-primary truncate">
                      {selectedAnnouncement.profiles?.display_name ?? 'Admin'}
                    </p>
                    <p className="text-xs text-text-tertiary flex items-center gap-1">
                      <ClockIcon className="w-3 h-3" />
                      {new Date(selectedAnnouncement.created_at).toLocaleDateString('id-ID', {
                        weekday: 'long',
                        day: 'numeric',
                        month: 'long',
                        year: 'numeric',
                        hour: '2-digit',
                        minute: '2-digit',
                      })}
                    </p>
                  </div>
                </div>

                {/* Body */}
                <div className="mb-5">
                  <p className="text-[15px] text-text-secondary leading-[1.7] whitespace-pre-wrap break-words overflow-wrap-anywhere">
                    {selectedAnnouncement.body}
                  </p>
                </div>

                {/* Additional Images */}
                {selectedAnnouncement.attachments?.filter((att) => att.type === 'image').length > 1 && (
                  <div className="mb-5">
                    <p className="text-xs font-semibold text-text-tertiary uppercase tracking-wider mb-2.5">
                      Gambar Lainnya
                    </p>
                    <div className="grid grid-cols-3 gap-2">
                      {selectedAnnouncement.attachments
                        .filter((att) => att.type === 'image')
                        .slice(1)
                        .map((att, i) => (
                          <button
                            key={i}
                            type="button"
                            onClick={() => setZoomedImage(att.url)}
                            className="relative aspect-video rounded-xl overflow-hidden bg-surface-sunken border border-border cursor-pointer group"
                          >
                            <Image
                              src={att.url}
                              alt={`Lampiran ${i + 2}`}
                              fill
                              className="object-cover transition-transform duration-300 group-hover:scale-110"
                              sizes="160px"
                            />
                            <div className="absolute inset-0 flex items-center justify-center bg-black/0 group-hover:bg-black/20 transition-colors duration-200">
                              <EyeIcon className="w-5 h-5 text-white opacity-0 group-hover:opacity-100 transition-opacity duration-200 drop-shadow-lg" />
                            </div>
                          </button>
                        ))}
                    </div>
                  </div>
                )}

                {/* File Attachments */}
                {selectedAnnouncement.attachments?.filter((att) => att.type !== 'image').length > 0 && (
                  <div className="mb-1">
                    <p className="text-xs font-semibold text-text-tertiary uppercase tracking-wider mb-2.5">
                      Lampiran
                    </p>
                    <div className="flex flex-wrap gap-2">
                      {selectedAnnouncement.attachments
                        .filter((att) => att.type !== 'image')
                        .map((att, i) => (
                          <a
                            key={i}
                            href={att.url}
                            target="_blank"
                            rel="noopener noreferrer"
                            className="inline-flex items-center gap-2 px-3 py-2 bg-surface-sunken border border-border rounded-xl text-xs font-medium text-text-secondary
                              hover:border-primary/30 hover:bg-primary-50 hover:text-primary transition-all duration-150 cursor-pointer active:scale-[0.98]"
                          >
                            <PaperClipIcon className="w-3.5 h-3.5" />
                            <span className="truncate max-w-[180px]">{att.filename}</span>
                          </a>
                        ))}
                    </div>
                  </div>
                )}
              </div>
            </div>

            {/* Footer */}
            <div className="shrink-0 border-t border-slate-100/80 bg-white/90 backdrop-blur-sm px-5 py-4">
              {/* Read Progress */}
              <div className="mb-4">
                <div className="flex items-center justify-between mb-1.5">
                  <span className="text-[11px] font-semibold text-text-secondary flex items-center gap-1">
                    <EyeIcon className="w-3 h-3" />
                    Dibaca
                  </span>
                  <span className="text-[11px]">
                    <span className="font-bold text-text-primary">
                      {selectedAnnouncement.read_count}
                    </span>
                    <span className="text-text-tertiary">
                      {' '}/ {selectedAnnouncement.total_recipients} warga
                    </span>
                  </span>
                </div>
                <div className="h-1.5 w-full bg-surface-variant rounded-full overflow-hidden">
                  <div
                    className="h-full bg-primary rounded-full transition-all duration-700 ease-out"
                    style={{
                      width: `${Math.max(
                        2,
                        (selectedAnnouncement.read_count / Math.max(1, selectedAnnouncement.total_recipients)) * 100
                      )}%`,
                    }}
                  />
                </div>
              </div>

              {/* Actions */}
              <div className="flex items-center gap-3">
                <Link
                  href={`/announcements/${selectedAnnouncement.id}/edit`}
                  className="inline-flex items-center justify-center gap-2 flex-1 px-4 py-2.5 rounded-xl text-sm font-semibold bg-white text-text-primary border border-border
                    hover:border-primary hover:bg-primary-50 hover:text-primary transition-all duration-150 cursor-pointer active:scale-[0.98]"
                >
                  <PencilIcon className="w-4 h-4" />
                  Edit
                </Link>
                <button
                  onClick={() => togglePin(selectedAnnouncement.id, selectedAnnouncement.is_pinned)}
                  className={`inline-flex items-center justify-center gap-2 flex-1 px-4 py-2.5 rounded-xl text-sm font-semibold transition-all duration-150 cursor-pointer active:scale-[0.98] ${
                    selectedAnnouncement.is_pinned
                      ? 'bg-white text-error border border-red-200 hover:border-red-300 hover:bg-red-50'
                      : 'bg-primary text-white border border-primary hover:bg-primary-dark shadow-sm'
                  }`}
                >
                  <MapPinIcon className="w-4 h-4" />
                  {selectedAnnouncement.is_pinned ? 'UNPIN' : 'PIN'}
                </button>
                <button
                  onClick={() => {
                    deleteAnnouncement(selectedAnnouncement.id);
                  }}
                  className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl text-sm font-semibold bg-white text-error border border-border
                    hover:border-red-200 hover:bg-red-50 transition-all duration-150 cursor-pointer active:scale-[0.98]"
                >
                  <TrashIcon className="w-4 h-4" />
                  Hapus
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Image Lightbox */}
      {zoomedImage && (
        <div
          className="fixed inset-0 z-[60] flex items-center justify-center bg-black/85 backdrop-blur-md animate-backdrop-fade p-4"
          onClick={() => setZoomedImage(null)}
        >
          <button
            onClick={() => setZoomedImage(null)}
            className="absolute top-4 right-4 p-2.5 bg-white/10 backdrop-blur-md text-white hover:bg-white/20 rounded-xl border border-white/10
              active:scale-95 transition-all duration-150 cursor-pointer z-10"
            aria-label="Tutup"
          >
            <XMarkIcon className="w-5 h-5" />
          </button>
          <div className="relative w-full max-w-4xl max-h-[85vh] aspect-video rounded-2xl overflow-hidden shadow-2xl animate-modal-scale"
            onClick={(e) => e.stopPropagation()}
          >
            <Image
              src={zoomedImage}
              alt="Perbesar"
              fill
              className="object-contain"
              sizes="(max-width: 1024px) 100vw, 1024px"
              priority
            />
          </div>
        </div>
      )}
    </div>
  );
}
