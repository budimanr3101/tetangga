'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { ActivityChart } from '@/components/activity-chart';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import {
  UsersIcon,
  ChatBubbleLeftRightIcon,
  MegaphoneIcon,
  BanknotesIcon,
  ArrowRightIcon,
  PlusIcon,
  ClipboardDocumentListIcon,
  UserPlusIcon,
  CalendarDaysIcon,
} from '@heroicons/react/24/outline';

interface DailyActivity {
  date: string;
  posts: number;
  comments: number;
  announcements: number;
}

interface DashboardStats {
  totalResidents: number;
  pendingResidents: number;
  suspendedResidents: number;
  postsThisMonth: number;
  announcementReadRate: number;
  duesCollectionRate: number;
}

interface RecentActivity {
  id: string;
  type: 'post' | 'registration' | 'payment';
  description: string;
  timestamp: string;
}

export default function DashboardPage() {
  const [stats, setStats] = useState<DashboardStats>({
    totalResidents: 0, pendingResidents: 0, suspendedResidents: 0,
    postsThisMonth: 0, announcementReadRate: 0, duesCollectionRate: 0,
  });
  const [activities, setActivities] = useState<RecentActivity[]>([]);
  const [dailyActivity, setDailyActivity] = useState<DailyActivity[]>([]);
  const [tenantName, setTenantName] = useState('');
  const [loading, setLoading] = useState(true);
  const tenantId = useTenantId();
  const [tenantChecked, setTenantChecked] = useState(false);

  useEffect(() => {
    const timer = setTimeout(() => setTenantChecked(true), 500);
    return () => clearTimeout(timer);
  }, []);

  useEffect(() => {
    if (!tenantId) return;
    setTenantChecked(true);
    loadDashboardData();
    const interval = setInterval(loadDashboardData, 30000);
    return () => clearInterval(interval);
  }, [tenantId]);

  async function loadDashboardData() {
    if (!tenantId) return;
    const supabase = createClient();
    try {
      // Tenant name
      const { data: tenant } = await supabase.from('tenants').select('name').eq('id', tenantId).single();
      if (tenant) setTenantName(tenant.name);

      // Profiles
      const { data: profiles } = await supabase.from('profiles').select('status').eq('tenant_id', tenantId);
      const total = profiles?.length ?? 0;
      const pending = profiles?.filter(p => p.status === 'pending').length ?? 0;
      const suspended = profiles?.filter(p => p.status === 'suspended').length ?? 0;

      const startOfMonth = new Date();
      startOfMonth.setDate(1);
      startOfMonth.setHours(0, 0, 0, 0);

      const { count: postsCount } = await supabase
        .from('papan_warga_posts').select('*', { count: 'exact', head: true })
        .eq('tenant_id', tenantId).gte('created_at', startOfMonth.toISOString());

      const { data: announcements } = await supabase
        .from('pengumuman_announcements').select('read_count, total_recipients')
        .eq('tenant_id', tenantId).order('created_at', { ascending: false }).limit(5);

      let readRate = 0;
      if (announcements && announcements.length > 0) {
        const totalRead = announcements.reduce((s, a) => s + (a.read_count ?? 0), 0);
        const totalRecipients = announcements.reduce((s, a) => s + (a.total_recipients ?? 1), 0);
        readRate = totalRecipients > 0 ? Math.round((totalRead / totalRecipients) * 100) : 0;
      }

      const { count: totalPaymentsExpected } = await supabase
        .from('iuran_categories').select('*', { count: 'exact', head: true })
        .eq('tenant_id', tenantId).eq('is_active', true);

      const activeResidents = total - pending - suspended;
      const expectedPayments = (totalPaymentsExpected ?? 0) * activeResidents;

      const currentMonth = new Date();
      const monthStart = `${currentMonth.getFullYear()}-${String(currentMonth.getMonth() + 1).padStart(2, '0')}-01`;

      const { count: paidCount } = await supabase
        .from('iuran_payments').select('*', { count: 'exact', head: true })
        .eq('tenant_id', tenantId).gte('period_start', monthStart);

      const collectionRate = expectedPayments > 0 ? Math.round(((paidCount ?? 0) / expectedPayments) * 100) : 0;

      setStats({ totalResidents: total, pendingResidents: pending, suspendedResidents: suspended, postsThisMonth: postsCount ?? 0, announcementReadRate: readRate, duesCollectionRate: collectionRate });

      // Recent activities
      const recentActivities: RecentActivity[] = [];
      const { data: recentPosts } = await supabase
        .from('papan_warga_posts')
        .select('id, created_at, tenant_id, profiles!author_id(display_name)')
        .eq('tenant_id', tenantId).order('created_at', { ascending: false }).limit(3);
      recentPosts?.forEach(post => {
        const profile = post.profiles as unknown as { display_name: string } | null;
        recentActivities.push({ id: `post-${post.id}`, type: 'post', description: `${profile?.display_name ?? 'Seseorang'} membuat postingan`, timestamp: post.created_at });
      });
      const { data: recentRegistrations } = await supabase
        .from('profiles').select('id, display_name, created_at')
        .eq('tenant_id', tenantId).order('created_at', { ascending: false }).limit(3);
      recentRegistrations?.forEach(reg => {
        recentActivities.push({ id: `reg-${reg.id}`, type: 'registration', description: `${reg.display_name} mendaftar`, timestamp: reg.created_at });
      });
      recentActivities.sort((a, b) => new Date(b.timestamp).getTime() - new Date(a.timestamp).getTime());
      setActivities(recentActivities.slice(0, 8));

      // Daily activity
      try {
        const { data: dailyRaw } = await supabase.rpc('get_daily_activity', { days_back: 14, p_tenant_id: tenantId });
        if (dailyRaw) {
          setDailyActivity((dailyRaw as { activity_date: string; posts: number; comments: number; announcements: number }[]).map(row => ({
            date: new Date(row.activity_date).toLocaleDateString('id-ID', { day: 'numeric', month: 'short' }),
            posts: row.posts ?? 0, comments: row.comments ?? 0, announcements: row.announcements ?? 0,
          })));
        } else throw new Error('no rpc');
      } catch {
        const fourteenDaysAgo = new Date();
        fourteenDaysAgo.setDate(fourteenDaysAgo.getDate() - 14);
        const [posts14, comments14, announcements14] = await Promise.all([
          supabase.from('papan_warga_posts').select('created_at').eq('tenant_id', tenantId).gte('created_at', fourteenDaysAgo.toISOString()),
          supabase.from('papan_warga_comments').select('created_at').eq('tenant_id', tenantId).gte('created_at', fourteenDaysAgo.toISOString()),
          supabase.from('pengumuman_announcements').select('created_at').eq('tenant_id', tenantId).gte('created_at', fourteenDaysAgo.toISOString()),
        ]);
        const dm = new Map<string, { posts: number; comments: number; announcements: number }>();
        for (let i = 0; i < 14; i++) { const d = new Date(); d.setDate(d.getDate() - (13 - i)); dm.set(d.toISOString().split('T')[0], { posts: 0, comments: 0, announcements: 0 }); }
        posts14.data?.forEach(p => { const k = p.created_at.split('T')[0]; const e = dm.get(k); if (e) e.posts++; });
        comments14.data?.forEach(c => { const k = c.created_at.split('T')[0]; const e = dm.get(k); if (e) e.comments++; });
        announcements14.data?.forEach(a => { const k = a.created_at.split('T')[0]; const e = dm.get(k); if (e) e.announcements++; });
        setDailyActivity(Array.from(dm.entries()).map(([date, v]) => ({ date: new Date(date).toLocaleDateString('id-ID', { day: 'numeric', month: 'short' }), ...v })));
      }
    } catch (err) { console.error('Failed to load dashboard data:', err); } finally { setLoading(false); }
  }

  function formatRelativeTime(ts: string): string {
    const diff = Date.now() - new Date(ts).getTime();
    const minutes = Math.floor(diff / 60000);
    if (minutes < 1) return 'baru saja';
    if (minutes < 60) return `${minutes} menit lalu`;
    const hours = Math.floor(minutes / 60);
    if (hours < 24) return `${hours} jam lalu`;
    const days = Math.floor(hours / 24);
    if (days < 7) return `${days} hari lalu`;
    return new Date(ts).toLocaleDateString('id-ID');
  }

  const statCards = [
    { label: 'Total Warga', value: stats.totalResidents, sub: stats.pendingResidents > 0 ? `${stats.pendingResidents} menunggu verifikasi` : 'semua terverifikasi', icon: UsersIcon, strip: 'bg-primary', bg: 'bg-primary-50', ring: 'ring-primary-200', iconColor: 'text-primary', attention: stats.pendingResidents > 0 },
    { label: 'Post Bulan Ini', value: stats.postsThisMonth, sub: 'aktivitas diskusi warga', icon: ChatBubbleLeftRightIcon, strip: 'bg-blue-500', bg: 'bg-blue-50', ring: 'ring-blue-200', iconColor: 'text-blue-600', attention: false },
    { label: 'Pengumuman Dibaca', value: `${stats.announcementReadRate}%`, sub: 'rata-rata 5 terakhir', icon: MegaphoneIcon, strip: 'bg-amber-500', bg: 'bg-amber-50', ring: 'ring-amber-200', iconColor: 'text-amber-600', attention: stats.announcementReadRate < 70 },
    { label: 'Tingkat Iuran', value: `${stats.duesCollectionRate}%`, sub: 'terkumpul bulan ini', icon: BanknotesIcon, strip: 'bg-emerald-500', bg: 'bg-emerald-50', ring: 'ring-emerald-200', iconColor: 'text-emerald-600', attention: stats.duesCollectionRate < 60 },
  ];

  const quickLinks = [
    { label: 'Buat Pengumuman', href: '/announcements/new', icon: MegaphoneIcon, color: 'bg-amber-50 text-amber-600 ring-amber-200', hover: 'hover:border-amber-300 hover:bg-amber-50/80' },
    { label: 'Iuran', href: '/iuran', icon: BanknotesIcon, color: 'bg-emerald-50 text-emerald-600 ring-emerald-200', hover: 'hover:border-emerald-300 hover:bg-emerald-50/80' },
    { label: 'Tambah Warga', href: '/residents/add', icon: UserPlusIcon, color: 'bg-primary-50 text-primary ring-primary-200', hover: 'hover:border-primary hover:bg-primary-50/80' },
  ];

  const activityIcon = (type: string) => {
    if (type === 'post') return <ChatBubbleLeftRightIcon className="w-4 h-4 text-primary" />;
    if (type === 'registration') return <UsersIcon className="w-4 h-4 text-blue-500" />;
    return <BanknotesIcon className="w-4 h-4 text-emerald-600" />;
  };

  if (tenantChecked && !tenantId) return <NoTenantSelected />;

  if (loading) {
    return (
      <div className="space-y-6 animate-fade-in">
        <div className="flex items-end justify-between">
          <div>
            <div className="h-3 w-24 bg-surface-variant rounded mb-2" />
            <div className="h-7 w-48 bg-surface-variant rounded" />
            <div className="h-3 w-56 bg-surface-variant rounded mt-2" />
          </div>
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
          {[1, 2, 3, 4].map(i => (
            <div key={i} className="bg-white rounded-xl border border-border p-5 animate-pulse-soft overflow-hidden">
              <div className="h-1 w-full bg-surface-variant rounded mb-4" />
              <div className="flex items-start justify-between">
                <div className="space-y-2">
                  <div className="h-3 bg-surface-variant rounded w-20" />
                  <div className="h-9 bg-surface-variant rounded w-16" />
                </div>
                <div className="w-10 h-10 bg-surface-variant rounded-lg" />
              </div>
              <div className="h-3 bg-surface-variant rounded w-28 mt-3" />
            </div>
          ))}
        </div>
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
          <div className="lg:col-span-2 h-80 bg-white rounded-xl border border-border animate-pulse-soft" />
          <div className="h-80 bg-white rounded-xl border border-border animate-pulse-soft" />
        </div>
      </div>
    );
  }

  const greeting = () => {
    const hour = new Date().getHours();
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 19) return 'Selamat sore';
    return 'Selamat malam';
  };

  return (
    <div className="space-y-5 animate-fade-in">
      {/* Header */}
      <div className="flex items-start justify-between gap-4">
        <div>
          <p className="eyebrow">Ringkasan</p>
          <h1 className="text-2xl font-bold text-text-primary tracking-tight mt-1">
            Dashboard
          </h1>
          <div className="flex items-center gap-2 mt-1.5">
            <p className="text-sm text-text-secondary">
              {greeting()}, ini ringkasan komunitas hari ini
            </p>
            {tenantName && (
              <span className="inline-flex items-center gap-1 text-xs font-medium text-primary bg-primary-50 border border-primary-100 px-2 py-0.5 rounded-md">
                <CalendarDaysIcon className="w-3 h-3" />
                {tenantName}
              </span>
            )}
          </div>
        </div>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        {statCards.map((stat) => {
          const Icon = stat.icon;
          return (
            <div
              key={stat.label}
              className="group relative bg-white rounded-xl border border-border shadow-card p-5 overflow-hidden
                hover:shadow-card-hover hover:border-border-strong transition-all duration-200"
            >
              {/* Accent strip */}
              <div className={`absolute top-0 left-0 w-full h-1 ${stat.strip}`} />
              <div className="flex items-start justify-between">
                <div className="min-w-0">
                  <p className="text-xs font-semibold text-text-tertiary uppercase tracking-wider">
                    {stat.label}
                  </p>
                  <p className="text-3xl font-bold text-text-primary tracking-tight tabular-nums mt-2">
                    {stat.value}
                  </p>
                </div>
                <div className={`w-10 h-10 rounded-xl ${stat.bg} flex items-center justify-center shrink-0 ring-1 ${stat.ring} group-hover:scale-105 transition-transform duration-300`}>
                  <Icon className={`w-5 h-5 ${stat.iconColor}`} />
                </div>
              </div>
              <div className="flex items-center gap-1.5 mt-3">
                {stat.attention && (
                  <span className="h-1.5 w-1.5 rounded-full bg-amber-500 flex-shrink-0 animate-pulse-soft" />
                )}
                <p className={`text-xs ${stat.attention ? 'text-amber-600 font-medium' : 'text-text-tertiary'}`}>
                  {stat.sub}
                </p>
              </div>
            </div>
          );
        })}
      </div>

      {/* Quick Links */}
      <div className="grid grid-cols-3 gap-3">
        {quickLinks.map((link) => {
          const Icon = link.icon;
          return (
            <Link
              key={link.href}
              href={link.href}
              className={`group flex items-center gap-3 px-4 py-3.5 bg-white rounded-xl border border-border shadow-card
                ${link.hover} hover:shadow-card-hover hover:-translate-y-0.5
                transition-all duration-200 cursor-pointer active:scale-[0.98]`}
            >
              <div className={`w-9 h-9 rounded-lg ${link.color} flex items-center justify-center shrink-0 group-hover:scale-105 transition-transform duration-300`}>
                <Icon className="w-4 h-4" />
              </div>
              <span className="text-sm font-semibold text-text-primary group-hover:text-primary transition-colors duration-150">
                {link.label}
              </span>
              <ArrowRightIcon className="w-4 h-4 text-text-tertiary ml-auto group-hover:text-primary group-hover:translate-x-0.5 transition-all duration-150" />
            </Link>
          );
        })}
      </div>

      {/* Two-column: Chart + Activity */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        {/* Chart - takes 2/3 */}
        <div className="lg:col-span-2">
          <ActivityChart data={dailyActivity} />
        </div>

        {/* Recent Activity - takes 1/3 */}
        <div className="bg-white rounded-xl border border-border shadow-card overflow-hidden flex flex-col">
          <div className="px-5 py-4 border-b border-border-light flex items-center justify-between shrink-0">
            <h2 className="text-sm font-bold text-text-primary tracking-tight">Aktivitas Terbaru</h2>
            {activities.length > 0 && (
              <span className="text-[11px] font-semibold text-text-tertiary bg-slate-100 px-2 py-0.5 rounded-md">
                {activities.length} terbaru
              </span>
            )}
          </div>
          <div className="flex-1 overflow-y-auto max-h-[340px]">
            {activities.length === 0 ? (
              <div className="px-5 py-10 text-center">
                <div className="w-12 h-12 rounded-full bg-surface-variant mx-auto mb-3 flex items-center justify-center">
                  <ClipboardDocumentListIcon className="w-6 h-6 text-text-tertiary" />
                </div>
                <p className="text-sm text-text-secondary">Belum ada aktivitas</p>
                <p className="text-xs text-text-tertiary mt-1">Aktivitas warga akan muncul di sini</p>
              </div>
            ) : (
              <div className="divide-y divide-border-light/80">
                {activities.map((activity) => (
                  <div
                    key={activity.id}
                    className="px-5 py-3 flex items-center gap-3 hover:bg-slate-50/60 transition-colors duration-100"
                  >
                    <div className="w-8 h-8 rounded-lg bg-slate-50 border border-border flex items-center justify-center shrink-0">
                      {activityIcon(activity.type)}
                    </div>
                    <div className="min-w-0 flex-1">
                      <p className="text-sm text-text-primary truncate leading-snug">{activity.description}</p>
                    </div>
                    <p className="text-[11px] text-text-tertiary whitespace-nowrap tabular-nums">
                      {formatRelativeTime(activity.timestamp)}
                    </p>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
