'use client';

import { useEffect, useMemo, useState } from 'react';
import Link from 'next/link';
import { createClient } from '@/lib/supabase/client';
import { useTenantId } from '@/lib/use-tenant';
import { NoTenantSelected } from '@/components/no-tenant-selected';
import PDFReport from '@/components/iuran/pdf-report';
import {
  CalendarIcon,
  ArrowLeftIcon,
} from '@heroicons/react/24/outline';
import {
  BarChart, Bar, XAxis, YAxis, Tooltip, ResponsiveContainer,
  CartesianGrid, AreaChart, Area,
} from 'recharts';

const MONTHS = [
  'Januari','Februari','Maret','April','Mei','Juni',
  'Juli','Agustus','September','Oktober','November','Desember',
];

export default function IuranReportPage() {
  const tenantId = useTenantId();
  const [loading, setLoading] = useState(true);
  const [month, setMonth] = useState(() => new Date().getMonth() + 1);
  const [year, setYear] = useState(() => new Date().getFullYear());

  const [income, setIncome] = useState(0);
  const [expense, setExpense] = useState(0);
  const [totalResidents, setTotalResidents] = useState(0);
  const [paidCount, setPaidCount] = useState(0);
  const [kasCumulative, setKasCumulative] = useState(0);

  const [incomeByCat, setIncomeByCat] = useState<{ name: string; value: number; count: number }[]>([]);
  const [expenseByCat, setExpenseByCat] = useState<{ name: string; value: number }[]>([]);
  const [expenditureDetails, setExpenditureDetails] = useState<{ name: string; amount: number; desc: string; date: string }[]>([]);
  const [trend, setTrend] = useState<{ label: string; income: number; expense: number }[]>([]);

  const pad = (n: number) => n.toString().padStart(2, '0');
  const monthStart = useMemo(() => `${year}-${pad(month)}-01`, [year, month]);
  const monthEnd = useMemo(() => {
    const d = new Date(year, month, 0);
    return `${year}-${pad(month)}-${d.getDate()}`;
  }, [year, month]);

  useEffect(() => {
    if (tenantId) load();
  }, [tenantId, month, year]);

  async function load() {
    if (!tenantId) return;
    setLoading(true);
    const supabase = createClient();

    const [{ data: cats }, { data: expCats }] = await Promise.all([
      supabase
        .from('iuran_categories')
        .select('id, name')
        .eq('tenant_id', tenantId),
      supabase
        .from('iuran_expenditure_categories')
        .select('id, name')
        .eq('tenant_id', tenantId),
    ]);
    const catMap = new Map<string, string>();
    for (const c of (cats ?? [])) catMap.set(c.id, c.name);
    const expCatMap = new Map<string, string>();
    for (const c of (expCats ?? [])) expCatMap.set(c.id, c.name);

    // Monthly income & expense queries
    const [{ data: payData }, { data: expData }, { data: expDetails }] = await Promise.all([
      supabase
        .from('iuran_payments')
        .select('category_id, amount, resident_id')
        .eq('tenant_id', tenantId)
        .gte('period_start', monthStart)
        .lte('period_start', monthEnd),
      supabase
        .from('iuran_expenditures')
        .select('category_id, amount')
        .eq('tenant_id', tenantId)
        .gte('expenditure_date', monthStart)
        .lte('expenditure_date', monthEnd),
      supabase
        .from('iuran_expenditures')
        .select('category_id, amount, description, expenditure_date')
        .eq('tenant_id', tenantId)
        .gte('expenditure_date', monthStart)
        .lte('expenditure_date', monthEnd)
        .order('expenditure_date', { ascending: false }),
    ]);

    const inc = (payData ?? []).reduce((s: number, r: { amount?: number }) => s + (r.amount ?? 0), 0);
    const exp = (expData ?? []).reduce((s: number, r: { amount?: number }) => s + (r.amount ?? 0), 0);
    setIncome(inc);
    setExpense(exp);

    // Count unique paid residents
    const paidIds = new Set<string>();
    for (const p of (payData ?? [])) {
      if (p.resident_id) paidIds.add(p.resident_id);
    }
    setPaidCount(paidIds.size);

    // Total residents
    const { count: resCount } = await supabase
      .from('profiles')
      .select('*', { count: 'exact', head: true })
      .eq('tenant_id', tenantId);
    setTotalResidents(resCount ?? 0);

    // KAS cumulative (all time)
    const [{ data: allPayments }, { data: allExpenditures }] = await Promise.all([
      supabase.from('iuran_payments').select('amount').eq('tenant_id', tenantId),
      supabase.from('iuran_expenditures').select('amount').eq('tenant_id', tenantId),
    ]);
    const totalPay = (allPayments ?? []).reduce((s: number, r: { amount?: number }) => s + (r.amount ?? 0), 0);
    const totalExp = (allExpenditures ?? []).reduce((s: number, r: { amount?: number }) => s + (r.amount ?? 0), 0);
    setKasCumulative(totalPay - totalExp);

    // Income by category with count
    const incMap = new Map<string, { value: number; count: number }>();
    for (const p of (payData ?? [])) {
      const name = catMap.get(p.category_id) ?? 'Lainnya';
      const cur = incMap.get(name) ?? { value: 0, count: 0 };
      incMap.set(name, { value: cur.value + (p.amount ?? 0), count: cur.count + 1 });
    }
    setIncomeByCat(Array.from(incMap.entries()).map(([name, { value, count }]) => ({ name, value, count })));

    // Expense by category
    // Expense by category (use expenditure categories map)
    const expMap = new Map<string, number>();
    for (const e of (expData ?? [])) {
      const name = expCatMap.get(e.category_id) ?? 'Lainnya';
      expMap.set(name, (expMap.get(name) ?? 0) + (e.amount ?? 0));
    }
    setExpenseByCat(Array.from(expMap.entries()).map(([name, value]) => ({ name, value })));

    // Expenditure details (use expenditure categories map)
    const details = (expDetails ?? []).map((e: any) => ({
      name: expCatMap.get(e.category_id) ?? 'Lainnya',
      amount: e.amount ?? 0,
      desc: e.description ?? '',
      date: e.expenditure_date ?? '',
    }));
    setExpenditureDetails(details);

    // Trend: last 6 months
    const trendData: { label: string; income: number; expense: number }[] = [];
    for (let i = 5; i >= 0; i--) {
      const d = new Date(year, month - 1 - i, 1);
      const y = d.getFullYear();
      const m = d.getMonth() + 1;
      const ms = `${y}-${pad(m)}-01`;
      const me = `${y}-${pad(m)}-${new Date(y, m, 0).getDate()}`;
      const [{ data: pMonth }, { data: eMonth }] = await Promise.all([
        supabase.from('iuran_payments').select('amount').eq('tenant_id', tenantId).gte('period_start', ms).lte('period_start', me),
        supabase.from('iuran_expenditures').select('amount').eq('tenant_id', tenantId).gte('expenditure_date', ms).lte('expenditure_date', me),
      ]);
      trendData.push({
        label: `${MONTHS[m - 1].substring(0, 3)} ${y}`,
        income: (pMonth ?? []).reduce((s: number, r: { amount?: number }) => s + (r.amount ?? 0), 0),
        expense: (eMonth ?? []).reduce((s: number, r: { amount?: number }) => s + (r.amount ?? 0), 0),
      });
    }
    setTrend(trendData);

    setLoading(false);
  }

  if (!tenantId && !loading) {
    return <NoTenantSelected />;
  }

  const TooltipMoney = ({ active, payload, label }: any) => {
    if (!active || !payload?.length) return null;
    return (
      <div className="bg-white border border-border rounded-lg shadow-lg px-3 py-2 text-xs">
        <p className="font-semibold text-text-primary mb-1">{label}</p>
        {payload.map((p: any, i: number) => (
          <p key={i} className="text-slate-600">
            <span className="inline-block w-2 h-2 rounded-full mr-1.5" style={{ background: p.color || p.fill }} />
            {p.name}: Rp {(p.value ?? 0).toLocaleString('id-ID')}
          </p>
        ))}
      </div>
    );
  };

  return (
    <div className="space-y-6 animate-fade-in">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div className="flex items-center gap-3">
          <Link
            href="/iuran"
            className="p-2 rounded-btn border border-border bg-white hover:bg-surface-sunken hover:border-border-strong transition-colors cursor-pointer"
          >
            <ArrowLeftIcon className="w-4 h-4 text-text-secondary" />
          </Link>
          <div>
            <h1 className="text-2xl font-bold text-text-primary tracking-tight">Laporan Keuangan</h1>
            <p className="text-sm text-text-secondary mt-0.5">Grafik & rekap pemasukan dan pengeluaran</p>
          </div>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          <div className="relative">
            <CalendarIcon className="absolute left-2.5 top-1/2 -translate-y-1/2 w-4 h-4 text-text-tertiary pointer-events-none" />
            <select
              value={month}
              onChange={e => setMonth(Number(e.target.value))}
              className="pl-8 pr-3 py-2 border border-border rounded-btn text-sm bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 cursor-pointer appearance-none min-w-[140px]"
            >
              {MONTHS.map((m, i) => (
                <option key={i + 1} value={i + 1}>{m}</option>
              ))}
            </select>
          </div>
          <select
            value={year}
            onChange={e => setYear(Number(e.target.value))}
            className="px-3 py-2 border border-border rounded-btn text-sm bg-white focus:outline-none focus:ring-2 focus:ring-primary/20 cursor-pointer"
          >
            {Array.from({ length: 5 }).map((_, i) => {
              const y = new Date().getFullYear() + i - 2;
              return <option key={y} value={y}>{y}</option>;
            })}
          </select>
          <PDFReport
            month={month}
            year={year}
            income={income}
            expense={expense}
            kasCumulative={kasCumulative}
            totalResidents={totalResidents}
            paidCount={paidCount}
            incomeByCat={incomeByCat}
            expenseByCat={expenseByCat}
            expenditureDetails={expenditureDetails}
            trend={trend}
          />
        </div>
      </div>

      {/* Mini summary cards */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
        {loading ? (
          Array.from({ length: 3 }).map((_, i) => (
            <div key={i} className="bg-white rounded-xl border border-border p-4 animate-pulse-soft">
              <div className="h-8 w-20 bg-surface-variant rounded" />
            </div>
          ))
        ) : (
          <>
            <div className="bg-white rounded-xl border border-border shadow-card p-4">
              <p className="text-xs text-text-tertiary">Pemasukan {MONTHS[month - 1]} {year}</p>
              <p className="text-xl font-bold text-emerald-600 mt-1">Rp {income.toLocaleString('id-ID')}</p>
            </div>
            <div className="bg-white rounded-xl border border-border shadow-card p-4">
              <p className="text-xs text-text-tertiary">Pengeluaran {MONTHS[month - 1]} {year}</p>
              <p className="text-xl font-bold text-rose-600 mt-1">Rp {expense.toLocaleString('id-ID')}</p>
            </div>
            <div className="bg-white rounded-xl border border-border shadow-card p-4">
              <p className="text-xs text-text-tertiary">Saldo Bulan Ini</p>
              <p className={`text-xl font-bold mt-1 ${income - expense >= 0 ? 'text-primary' : 'text-rose-600'}`}>
                Rp {(income - expense).toLocaleString('id-ID')}
              </p>
            </div>
          </>
        )}
      </div>

      {/* Charts row 1: Income & Expense by Category */}
      {!loading && (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
          <div className="bg-white rounded-xl border border-border shadow-card p-5">
            <h3 className="text-sm font-semibold text-text-primary mb-0.5">Pemasukan per Kategori</h3>
            <p className="text-xs text-text-tertiary mb-5">{MONTHS[month - 1]} {year}</p>
            {incomeByCat.length === 0 ? (
              <p className="text-xs text-text-tertiary text-center py-10">Belum ada pemasukan</p>
            ) : (
              <div className="h-60">
                <ResponsiveContainer width="100%" height="100%">
                  <BarChart data={incomeByCat} margin={{ top: 5, right: 10, left: -10, bottom: 0 }}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#F1F5F9" vertical={false} />
                    <XAxis dataKey="name" tick={{ fontSize: 11, fill: '#94A3B8' }} tickLine={false} axisLine={false} />
                    <YAxis tick={{ fontSize: 11, fill: '#94A3B8' }} tickLine={false} axisLine={false} tickFormatter={(v) => `${(v / 1000).toFixed(0)}K`} />
                    <Tooltip content={TooltipMoney} />
                    <Bar dataKey="value" name="Pemasukan" fill="#10b981" radius={[6, 6, 0, 0]} />
                  </BarChart>
                </ResponsiveContainer>
              </div>
            )}
          </div>

          <div className="bg-white rounded-xl border border-border shadow-card p-5">
            <h3 className="text-sm font-semibold text-text-primary mb-0.5">Pengeluaran per Kategori</h3>
            <p className="text-xs text-text-tertiary mb-5">{MONTHS[month - 1]} {year}</p>
            {expenseByCat.length === 0 ? (
              <p className="text-xs text-text-tertiary text-center py-10">Belum ada pengeluaran</p>
            ) : (
              <div className="h-60">
                <ResponsiveContainer width="100%" height="100%">
                  <BarChart data={expenseByCat} margin={{ top: 5, right: 10, left: -10, bottom: 0 }}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#F1F5F9" vertical={false} />
                    <XAxis dataKey="name" tick={{ fontSize: 11, fill: '#94A3B8' }} tickLine={false} axisLine={false} />
                    <YAxis tick={{ fontSize: 11, fill: '#94A3B8' }} tickLine={false} axisLine={false} tickFormatter={(v) => `${(v / 1000).toFixed(0)}K`} />
                    <Tooltip content={TooltipMoney} />
                    <Bar dataKey="value" name="Pengeluaran" fill="#f43f5e" radius={[6, 6, 0, 0]} />
                  </BarChart>
                </ResponsiveContainer>
              </div>
            )}
          </div>
        </div>
      )}

      {/* Chart row 2: Trend 6 months */}
      {!loading && (
        <div className="bg-white rounded-xl border border-border shadow-card p-5">
          <div className="flex items-center justify-between mb-5">
            <div>
              <h3 className="text-sm font-semibold text-text-primary">Tren Pemasukan vs Pengeluaran</h3>
              <p className="text-xs text-text-tertiary mt-0.5">6 bulan terakhir</p>
            </div>
            <div className="flex items-center gap-4 text-xs">
              <div className="flex items-center gap-1.5">
                <div className="w-2.5 h-2.5 rounded-full bg-emerald-500" />
                <span className="text-text-secondary">Pemasukan</span>
              </div>
              <div className="flex items-center gap-1.5">
                <div className="w-2.5 h-2.5 rounded-full bg-rose-500" />
                <span className="text-text-secondary">Pengeluaran</span>
              </div>
            </div>
          </div>
          {trend.every(t => t.income === 0 && t.expense === 0) ? (
            <p className="text-xs text-text-tertiary text-center py-10">Belum ada data untuk ditampilkan</p>
          ) : (
            <div className="h-72">
              <ResponsiveContainer width="100%" height="100%">
                <AreaChart data={trend} margin={{ top: 5, right: 10, left: -10, bottom: 0 }}>
                  <defs>
                    <linearGradient id="gradientIncome" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="0%" stopColor="#10b981" stopOpacity={0.15} />
                      <stop offset="100%" stopColor="#10b981" stopOpacity={0} />
                    </linearGradient>
                    <linearGradient id="gradientExpense" x1="0" y1="0" x2="0" y2="1">
                      <stop offset="0%" stopColor="#f43f5e" stopOpacity={0.12} />
                      <stop offset="100%" stopColor="#f43f5e" stopOpacity={0} />
                    </linearGradient>
                  </defs>
                  <CartesianGrid strokeDasharray="3 3" stroke="#F1F5F9" vertical={false} />
                  <XAxis dataKey="label" tick={{ fontSize: 11, fill: '#94A3B8' }} tickLine={false} axisLine={false} />
                  <YAxis tick={{ fontSize: 11, fill: '#94A3B8' }} tickLine={false} axisLine={false} tickFormatter={(v) => `${(v / 1000).toFixed(0)}K`} />
                  <Tooltip content={TooltipMoney} />
                  <Area type="monotone" dataKey="income" name="Pemasukan" stroke="#10b981" fill="url(#gradientIncome)" strokeWidth={2} dot={false} activeDot={{ r: 4, strokeWidth: 2, fill: '#fff' }} />
                  <Area type="monotone" dataKey="expense" name="Pengeluaran" stroke="#f43f5e" fill="url(#gradientExpense)" strokeWidth={2} dot={false} activeDot={{ r: 4, strokeWidth: 2, fill: '#fff' }} />
                </AreaChart>
              </ResponsiveContainer>
            </div>
          )}
        </div>
      )}
    </div>
  );
}
