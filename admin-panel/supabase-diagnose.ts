#!/usr/bin/env tsx
/**
 * Diagnostic: cek isi tabel iuran_payments di Supabase.
 * Cara pakai:
 *   export SUPABASE_URL=https://yttyoqmgxsjnhkdiyixb.supabase.co
 *   export SERVICE_ROLE_KEY=<dari Supabase Dashboard → Project Settings → API → service_role key>
 *   npx tsx supabase-diagnose.ts
 */
import { createClient } from '@supabase/supabase-js';

const url = process.env.SUPABASE_URL || 'https://yttyoqmgxsjnhkdiyixb.supabase.co';
const key = process.env.SERVICE_ROLE_KEY;

if (!key) {
  console.error('❌ SERVICE_ROLE_KEY perlu di-set. Ambil dari Supabase Dashboard → Project Settings → API');
  process.exit(1);
}

const supabase = createClient(url, key, { auth: { autoRefreshToken: false, persistSession: false } });

async function main() {
  console.log('🔍 Men-debug tabel iuran_payments...\n');

  // 1. Semua payments yang ada
  const { data: allPayments, error: allErr } = await supabase
    .from('iuran_payments')
    .select('id, tenant_id, category_id, period_start, resident_id, amount, payment_date')
    .order('payment_date', { ascending: false })
    .limit(50);

  if (allErr) {
    console.error('Error query all:', allErr);
    return;
  }

  console.log(`📊 Total rows ditemukan: ${allPayments?.length ?? 0}\n`);

  if (!allPayments?.length) {
    console.log('✅ Tabel iuran_payments KOSONG — belum ada pembayaran sama sekali.');
    return;
  }

  // 2. Grouping per tenant + periode
  const grouped = new Map<string, number>();
  for (const p of allPayments) {
    const key = `${p.tenant_id} | ${p.period_start} | ${p.category_id}`;
    grouped.set(key, (grouped.get(key) ?? 0) + 1);
  }

  console.log('📋 Breakdown per (tenant + periode + kategori):');
  for (const [key, count] of grouped) {
    console.log(`   ${key} → ${count} pembayaran`);
  }

  // 3. Billing periods
  console.log('\n📋 Billing periods:');
  const { data: periods, error: pErr } = await supabase
    .from('iuran_billing_periods')
    .select('tenant_id, category_id, period_start, total_amount')
    .order('period_start', { ascending: false })
    .limit(30);

  if (pErr) {
    console.error('Error query periods:', pErr);
  } else {
    for (const bp of (periods ?? [])) {
      console.log(`   ${bp.tenant_id} | ${bp.period_start} | cat=${bp.category_id} | amount=${bp.total_amount}`);
    }
  }

  // 4. Hitung payment count per periode via edge-function logic
  console.log('\n📋 Payment counts per (tenant + periode + kategori):');
  for (const bp of (periods ?? [])) {
    const { data, error } = await supabase
      .from('iuran_payments')
      .select('resident_id')
      .eq('tenant_id', bp.tenant_id)
      .eq('category_id', bp.category_id)
      .eq('period_start', bp.period_start);

    console.log(`   ${bp.tenant_id} | ${bp.period_start} | cat=${bp.category_id} → ${data?.length ?? 0} payments${error ? ' (error!)' : ''}`);
  }

  console.log('\n💡 Kalau ada data di atas tapi tabel di web masih kosong, penyebabnya RLS mismatch atau data test lama.');
}

main();
