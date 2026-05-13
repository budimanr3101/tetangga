'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { ActivityChart } from '@/components/activity-chart';
import {
  UsersIcon,
  ChatBubbleLeftRightIcon,
  MegaphoneIcon,
  BanknotesIcon,
  ArrowTrendingUpIcon,
  ArrowTrendingDownIcon,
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
    totalResidents: 0,
    pendingResidents: 0,
    suspendedResidents: 0,
    postsThisMonth: 0,
    announcementReadRate: 0,
    duesCollectionRate: 0,
  });
  const [activities, setActivities] = useState<RecentActivity[]>([]);
  const [dailyActivity, setDailyActivity] = useState<DailyActivity[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    loadDashboardData();
    const interval = setInterval(loadDashboardData, 30000);
    return () => clearInterval(interval);
  }, []);

  async function loadDashboardData() {
    const supabase = createClient();

    try {
      const { data: profiles } = await supabase
        .from('profiles')
        .select('status');

      const total = profiles?.length ?? 0;
      const pending = profiles?.filter(p => p.status === 'pending').length ?? 0;
      const suspended = profiles?.filter(p => p.status === 'suspended').length ?? 0;

      const startOfMonth = new Date();
      startOfMonth.setDate(1);
      startOfMonth.setHours(0, 0, 0, 0);

      const { count: postsCount } = await supabase
        .from('papan_warga_posts')
        .select('*', { count: 'exact', head: true })
        .gte('created_at', startOfMonth.toISOString());

      const { data: announcements } = await supabase
        .from('pengumuman_announcements')
        .select('read_count, total_recipients')
        .order('created_at', { ascending: false })
        .limit(5);

      let readRate = 0;
      if (announcements && announcements.length > 0) {
        const totalRead = announcements.reduce((sum, a) => sum + (a.read_count ?? 0), 0);
        const totalRecipients = announcements.reduce((sum, a) => sum + (a.total_recipients ?? 1), 0);
        readRate = totalRecipients > 0 ? Math.round((totalRead / totalRecipients) * 100) : 0;
      }

      const { count: totalPaymentsExpected } = await supabase
        .from('iuran_categories')
        .select('*', { count: 'exact', head: true })
        .eq('is_active', true);

      const activeResidents = total - pending - suspended;
      const expectedPayments = (totalPaymentsExpected ?? 0) * activeResidents;

      const currentMonth = new Date();
      const monthStart = `${currentMonth.getFullYear()}-${String(currentMonth.getMonth() + 1).padStart(2, '0')}-01`;

      const { count: paidCount } = await supabase
        .from('iuran_payments')
        .select('*', { count: 'exact', head: true })
        .gte('period_start', monthStart);

      const collectionRate = expectedPayments > 0
        ? Math.round(((paidCount ?? 0) / expectedPayments) * 100)
        : 0;

      setStats({
        totalResidents: total,
        pendingResidents: pending,
        suspendedResidents: suspended,
        postsThisMonth: postsCount ?? 0,
        announcementReadRate: readRate,
        duesCollectionRate: collectionRate,
      });

      const recentActivities: RecentActivity[] = [];

      const { data: recentPosts } = await supabase
        .from('papan_warga_posts')
        .select('id, created_at, profiles!author_id(display_name)')
        .order('created_at', { ascending: false })
        .limit(3);

      recentPosts?.forEach(post => {
        const profile = post.profiles as unknown as { display_name: string } | null;
        recentActivities.push({
          id: `post-${post.id}`,
          type: 'post',
          description: `${profile?.display_name ?? 'Seseorang'} membuat postingan baru`,
          timestamp: post.created_at,
        });
      });

      const { data: recentRegistrations } = await supabase
        .from('profiles')
        .select('id, display_name, created_at')
        .order('created_at', { ascending: false })
        .limit(3);

      recentRegistrations?.forEach(reg => {
        recentActivities.push({
          id: `reg-${reg.id}`,
          type: 'registration',
          description: `${reg.display_name} mendaftar`,
          timestamp: reg.created_at,
        });
      });

      recentActivities.sort((a, b) =>
        new Date(b.timestamp).getTime() - new Date(a.timestamp).getTime()
      );

      setActivities(recentActivities.slice(0, 8));

      // Load daily activity for chart (last 14 days)
      const dailyData: DailyActivity[] = [];
      const today = new Date();
      for (let i = 13; i >= 0; i--) {
        const date = new Date(today);
        date.setDate(date.getDate() - i);
        const dayStart = new Date(date.getFullYear(), date.getMonth(), date.getDate()).toISOString();
        const dayEnd = new Date(date.getFullYear(), date.getMonth(), date.getDate() + 1).toISOString();

        const { count: postCount } = await supabase
          .from('papan_warga_posts')
          .select('*', { count: 'exact', head: true })
          .gte('created_at', dayStart)
          .lt('created_at', dayEnd);

        const { count: commentCount } = await supabase
          .from('papan_warga_comments')
          .select('*', { count: 'exact', head: true })
          .gte('created_at', dayStart)
          .lt('created_at', dayEnd);

        const { count: announcementCount } = await supabase
          .from('pengumuman_announcements')
          .select('*', { count: 'exact', head: true })
          .gte('created_at', dayStart)
          .lt('created_at', dayEnd);

        dailyData.push({
          date: date.toLocaleDateString('id-ID', { day: 'numeric', month: 'short' }),
          posts: postCount ?? 0,
          comments: commentCount ?? 0,
          announcements: announcementCount ?? 0,
        });
      }

      setDailyActivity(dailyData);
    } catch (err) {
      console.error('Failed to load dashboard data:', err);
    } finally {
      setLoading(false);
    }
  }

  function formatRelativeTime(timestamp: string): string {
    const diff = Date.now() - new Date(timestamp).getTime();
    const minutes = Math.floor(diff / 60000);
    if (minutes < 1) return 'baru saja';
    if (minutes < 60) return `${minutes} menit lalu`;
    const hours = Math.floor(minutes / 60);
    if (hours < 24) return `${hours} jam lalu`;
    const days = Math.floor(hours / 24);
    if (days < 7) return `${days} hari lalu`;
    return new Date(timestamp).toLocaleDateString('id-ID');
  }

  const statCards = [
    {
      label: 'Total Warga',
      value: stats.totalResidents,
      sub: `${stats.pendingResidents} menunggu verifikasi`,
      icon: UsersIcon,
      trend: stats.pendingResidents > 0 ? 'up' : 'neutral',
      accent: 'bg-primary-50 text-primary-700',
      iconBg: 'bg-primary-100',
    },
    {
      label: 'Post Bulan Ini',
      value: stats.postsThisMonth,
      sub: 'aktivitas diskusi',
      icon: ChatBubbleLeftRightIcon,
      trend: 'neutral',
      accent: 'bg-indigo-50 text-indigo-700',
      iconBg: 'bg-indigo-100',
    },
    {
      label: 'Pengumuman Dibaca',
      value: `${stats.announcementReadRate}%`,
      sub: 'rata-rata 5 terakhir',
      icon: MegaphoneIcon,
      trend: stats.announcementReadRate >= 70 ? 'up' : 'down',
      accent: 'bg-amber-50 text-amber-700',
      iconBg: 'bg-amber-100',
    },
    {
      label: 'Tingkat Iuran',
      value: `${stats.duesCollectionRate}%`,
      sub: 'bulan ini',
      icon: BanknotesIcon,
      trend: stats.duesCollectionRate >= 60 ? 'up' : 'down',
      accent: 'bg-emerald-50 text-emerald-700',
      iconBg: 'bg-emerald-100',
    },
  ];

  if (loading) {
    return (
      <div className="space-y-6 animate-fade-in">
        <div>
          <h1 className="text-xl font-semibold text-text-primary">Dashboard</h1>
          <p className="text-sm text-text-secondary mt-1">Memuat data...</p>
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          {[1, 2, 3, 4].map(i => (
            <div key={i} className="bg-white rounded-card border border-border p-5 animate-pulse-soft">
              <div className="flex items-center gap-3 mb-3">
                <div className="w-10 h-10 bg-surface-variant rounded-btn" />
                <div className="h-3 bg-surface-variant rounded w-20" />
              </div>
              <div className="h-7 bg-surface-variant rounded w-16" />
            </div>
          ))}
        </div>
        <div className="bg-white rounded-card border border-border p-5 animate-pulse-soft">
          <div className="h-4 bg-surface-variant rounded w-32 mb-4" />
          <div className="h-56 bg-surface-variant rounded" />
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-6 animate-fade-in">
      {/* Page header */}
      <div>
        <h1 className="text-xl font-semibold text-text-primary">Dashboard</h1>
        <p className="text-sm text-text-secondary mt-0.5">
          Ringkasan aktivitas komunitas
        </p>
      </div>

      {/* Stats cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        {statCards.map((stat, index) => {
          const Icon = stat.icon;
          return (
            <div
              key={stat.label}
              className="bg-white rounded-card border border-border p-5 shadow-card hover:shadow-card-hover transition-shadow duration-200 cursor-pointer"
              style={{ animationDelay: `${index * 50}ms` }}
            >
              <div className="flex items-center justify-between mb-3">
                <div className={`p-2.5 rounded-btn ${stat.iconBg}`}>
                  <Icon className={`w-[18px] h-[18px] ${stat.accent.split(' ')[1]}`} />
                </div>
                {stat.trend === 'up' && (
                  <ArrowTrendingUpIcon className="w-4 h-4 text-emerald-500" />
                )}
                {stat.trend === 'down' && (
                  <ArrowTrendingDownIcon className="w-4 h-4 text-amber-500" />
                )}
              </div>
              <p className="text-2xl font-bold text-text-primary tracking-tight">
                {stat.value}
              </p>
              <p className="text-sm font-medium text-text-secondary mt-0.5">
                {stat.label}
              </p>
              {stat.sub && (
                <p className="text-xs text-text-tertiary mt-1">{stat.sub}</p>
              )}
            </div>
          );
        })}
      </div>

      {/* Activity chart */}
      <ActivityChart data={dailyActivity} />

      {/* Recent activity */}
      <div className="bg-white rounded-card border border-border shadow-card">
        <div className="px-5 py-4 border-b border-border">
          <h2 className="text-sm font-semibold text-text-primary">Aktivitas Terbaru</h2>
        </div>
        <div className="divide-y divide-divider">
          {activities.length === 0 ? (
            <div className="px-5 py-10 text-center">
              <p className="text-sm text-text-tertiary">Belum ada aktivitas</p>
            </div>
          ) : (
            activities.map((activity) => (
              <div
                key={activity.id}
                className="px-5 py-3.5 flex items-center justify-between hover:bg-surface-sunken transition-colors duration-150"
              >
                <div className="flex items-center gap-3 min-w-0">
                  <div className={`w-2 h-2 rounded-full flex-shrink-0 ${
                    activity.type === 'post' ? 'bg-primary' :
                    activity.type === 'registration' ? 'bg-info' :
                    'bg-success'
                  }`} />
                  <p className="text-sm text-text-primary truncate">{activity.description}</p>
                </div>
                <p className="text-xs text-text-tertiary whitespace-nowrap ml-4 tabular-nums">
                  {formatRelativeTime(activity.timestamp)}
                </p>
              </div>
            ))
          )}
        </div>
      </div>
    </div>
  );
}
