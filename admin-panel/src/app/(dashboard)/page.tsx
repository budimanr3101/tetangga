'use client';

import { useEffect, useState } from 'react';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { ActivityChart } from '@/components/activity-chart';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import {
  UsersIcon,
  ChatBubbleLeftRightIcon,
  MegaphoneIcon,
  BanknotesIcon,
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
  const tenantId = useTenantId();

  const [tenantChecked, setTenantChecked] = useState(false);

  useEffect(() => {
    // Give useTenantId a moment to resolve before showing no-tenant state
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
      const { data: profiles } = await supabase
        .from('profiles')
        .select('status')
        .eq('tenant_id', tenantId);

      const total = profiles?.length ?? 0;
      const pending = profiles?.filter(p => p.status === 'pending').length ?? 0;
      const suspended = profiles?.filter(p => p.status === 'suspended').length ?? 0;

      const startOfMonth = new Date();
      startOfMonth.setDate(1);
      startOfMonth.setHours(0, 0, 0, 0);

      const { count: postsCount } = await supabase
        .from('papan_warga_posts')
        .select('*', { count: 'exact', head: true })
        .eq('tenant_id', tenantId)
        .gte('created_at', startOfMonth.toISOString());

      const { data: announcements } = await supabase
        .from('pengumuman_announcements')
        .select('read_count, total_recipients')
        .eq('tenant_id', tenantId)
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
        .eq('tenant_id', tenantId)
        .eq('is_active', true);

      const activeResidents = total - pending - suspended;
      const expectedPayments = (totalPaymentsExpected ?? 0) * activeResidents;

      const currentMonth = new Date();
      const monthStart = `${currentMonth.getFullYear()}-${String(currentMonth.getMonth() + 1).padStart(2, '0')}-01`;

      const { count: paidCount } = await supabase
        .from('iuran_payments')
        .select('*', { count: 'exact', head: true })
        .eq('tenant_id', tenantId)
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
        .select('id, created_at, tenant_id, profiles!author_id(display_name)')
        .eq('tenant_id', tenantId)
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
        .eq('tenant_id', tenantId)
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
      try {
        // Try RPC with tenant_id parameter first
        const { data: dailyRaw, error: rpcError } = await supabase.rpc('get_daily_activity', { 
          days_back: 14,
          p_tenant_id: tenantId 
        });
        
        if (rpcError || !dailyRaw) {
          // Fallback: manual query filtered by tenant
          const fourteenDaysAgo = new Date();
          fourteenDaysAgo.setDate(fourteenDaysAgo.getDate() - 14);
          
          const { data: posts14 } = await supabase
            .from('papan_warga_posts')
            .select('created_at')
            .eq('tenant_id', tenantId)
            .gte('created_at', fourteenDaysAgo.toISOString());

          const { data: comments14 } = await supabase
            .from('papan_warga_comments')
            .select('created_at')
            .eq('tenant_id', tenantId)
            .gte('created_at', fourteenDaysAgo.toISOString());

          const { data: announcements14 } = await supabase
            .from('pengumuman_announcements')
            .select('created_at')
            .eq('tenant_id', tenantId)
            .gte('created_at', fourteenDaysAgo.toISOString());

          // Group by date
          const dateMap = new Map<string, { posts: number; comments: number; announcements: number }>();
          for (let i = 0; i < 14; i++) {
            const d = new Date();
            d.setDate(d.getDate() - (13 - i));
            const key = d.toISOString().split('T')[0];
            dateMap.set(key, { posts: 0, comments: 0, announcements: 0 });
          }

          posts14?.forEach(p => {
            const key = p.created_at.split('T')[0];
            const entry = dateMap.get(key);
            if (entry) entry.posts++;
          });
          comments14?.forEach(c => {
            const key = c.created_at.split('T')[0];
            const entry = dateMap.get(key);
            if (entry) entry.comments++;
          });
          announcements14?.forEach(a => {
            const key = a.created_at.split('T')[0];
            const entry = dateMap.get(key);
            if (entry) entry.announcements++;
          });

          const dailyData: DailyActivity[] = Array.from(dateMap.entries()).map(([date, counts]) => ({
            date: new Date(date).toLocaleDateString('id-ID', { day: 'numeric', month: 'short' }),
            ...counts,
          }));
          setDailyActivity(dailyData);
        } else {
          const dailyData: DailyActivity[] = (dailyRaw ?? []).map((row: { activity_date: string; posts: number; comments: number; announcements: number }) => ({
            date: new Date(row.activity_date).toLocaleDateString('id-ID', { day: 'numeric', month: 'short' }),
            posts: row.posts ?? 0,
            comments: row.comments ?? 0,
            announcements: row.announcements ?? 0,
          }));
          setDailyActivity(dailyData);
        }
      } catch {
        setDailyActivity([]);
      }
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
      sub: stats.pendingResidents > 0
        ? `${stats.pendingResidents} menunggu verifikasi`
        : 'semua terverifikasi',
      icon: UsersIcon,
      attention: stats.pendingResidents > 0,
    },
    {
      label: 'Post Bulan Ini',
      value: stats.postsThisMonth,
      sub: 'aktivitas diskusi warga',
      icon: ChatBubbleLeftRightIcon,
      attention: false,
    },
    {
      label: 'Pengumuman Dibaca',
      value: `${stats.announcementReadRate}%`,
      sub: 'rata-rata 5 terakhir',
      icon: MegaphoneIcon,
      attention: stats.announcementReadRate < 70,
    },
    {
      label: 'Tingkat Iuran',
      value: `${stats.duesCollectionRate}%`,
      sub: 'terkumpul bulan ini',
      icon: BanknotesIcon,
      attention: stats.duesCollectionRate < 60,
    },
  ];

  // Show no-tenant prompt if tenant check completed and no tenant is active
  if (tenantChecked && !tenantId) {
    return <NoTenantSelected />;
  }

  if (loading) {
    return (
      <div className="space-y-6 animate-fade-in">
        <div>
          <p className="eyebrow">Ringkasan</p>
          <h1 className="text-2xl font-semibold text-text-primary tracking-tight mt-1">Dashboard</h1>
          <p className="text-sm text-text-secondary mt-0.5">Memuat data komunitas...</p>
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          {[1, 2, 3, 4].map(i => (
            <div key={i} className="bg-white rounded-card border border-border p-5 animate-pulse-soft">
              <div className="flex items-start justify-between">
                <div className="space-y-2.5">
                  <div className="h-3 bg-surface-variant rounded w-20" />
                  <div className="h-8 bg-surface-variant rounded w-14" />
                </div>
                <div className="w-10 h-10 bg-surface-variant rounded-btn" />
              </div>
              <div className="h-3 bg-surface-variant rounded w-24 mt-3" />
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
        <p className="eyebrow">Ringkasan</p>
        <h1 className="text-2xl font-semibold text-text-primary tracking-tight mt-1">Dashboard</h1>
        <p className="text-sm text-text-secondary mt-0.5">
          Aktivitas komunitas dalam sekilas pandang
        </p>
      </div>

      {/* Stats cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        {statCards.map((stat, index) => {
          const Icon = stat.icon;
          return (
            <div
              key={stat.label}
              className="group relative bg-white rounded-card border border-border p-5 shadow-card hover:shadow-card-hover hover:border-border-strong transition-all duration-200"
              style={{ animationDelay: `${index * 50}ms` }}
            >
              <div className="flex items-start justify-between">
                <div className="min-w-0">
                  <p className="text-[13px] font-medium text-text-secondary">
                    {stat.label}
                  </p>
                  <p className="text-3xl font-semibold text-text-primary tracking-tight tabular-nums mt-2">
                    {stat.value}
                  </p>
                </div>
                <div className="flex h-10 w-10 flex-shrink-0 items-center justify-center rounded-btn bg-primary-50 text-primary-600 ring-1 ring-inset ring-primary-100">
                  <Icon className="w-5 h-5" />
                </div>
              </div>
              <div className="flex items-center gap-1.5 mt-3">
                {stat.attention && (
                  <span className="h-1.5 w-1.5 rounded-full bg-warning flex-shrink-0" aria-hidden="true" />
                )}
                <p className={`text-xs ${stat.attention ? 'text-amber-700' : 'text-text-tertiary'}`}>
                  {stat.sub}
                </p>
              </div>
            </div>
          );
        })}
      </div>

      {/* Activity chart */}
      <ActivityChart data={dailyActivity} />

      {/* Recent activity */}
      <div className="bg-white rounded-card border border-border shadow-card">
        <div className="px-5 py-4 border-b border-border flex items-center justify-between">
          <h2 className="text-sm font-semibold text-text-primary">Aktivitas Terbaru</h2>
          {activities.length > 0 && (
            <span className="text-xs text-text-tertiary tabular-nums">{activities.length} terbaru</span>
          )}
        </div>
        <div className="divide-y divide-divider">
          {activities.length === 0 ? (
            <div className="px-5 py-12 text-center">
              <p className="text-sm text-text-secondary">Belum ada aktivitas</p>
              <p className="text-xs text-text-tertiary mt-1">Aktivitas warga akan muncul di sini</p>
            </div>
          ) : (
            activities.map((activity) => (
              <div
                key={activity.id}
                className="px-5 py-3.5 flex items-center justify-between hover:bg-surface-sunken transition-colors duration-150"
              >
                <div className="flex items-center gap-3 min-w-0">
                  <div className={`w-1.5 h-1.5 rounded-full flex-shrink-0 ${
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
