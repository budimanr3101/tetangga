'use server';

import { createServerSupabaseClient } from '@/lib/supabase/server';
import { revalidatePath } from 'next/cache';

interface AddResidentInput {
  tenant_id: string;
  display_name: string;
  phone: string;
  unit_label: string;
  role_name: string;
}

interface BulkAddResult {
  success: number;
  errors: { row: number; phone: string; error: string }[];
}

/**
 * Normalize phone number to consistent format (08xx)
 */
function normalizePhone(phone: string): string {
  let cleaned = phone.replace(/[\s\-\(\)]/g, '');
  if (cleaned.startsWith('+62')) {
    cleaned = '0' + cleaned.slice(3);
  } else if (cleaned.startsWith('62')) {
    cleaned = '0' + cleaned.slice(2);
  }
  return cleaned;
}

/**
 * Validate phone number format
 */
function isValidPhone(phone: string): boolean {
  const normalized = normalizePhone(phone);
  return /^08\d{8,12}$/.test(normalized);
}

/**
 * Add a single pre-registered resident
 */
export async function addResident(input: AddResidentInput) {
  const supabase = createServerSupabaseClient();

  const { data: { user } } = await supabase.auth.getUser();
  if (!user) throw new Error('Unauthorized');

  const phone = normalizePhone(input.phone);

  if (!isValidPhone(phone)) {
    throw new Error('Format No HP tidak valid. Gunakan format 08xx (10-14 digit)');
  }

  // Check if phone already exists in this tenant (in profiles or pre_registered)
  const { data: existingProfile } = await supabase
    .from('profiles')
    .select('id')
    .eq('tenant_id', input.tenant_id)
    .eq('phone', phone)
    .maybeSingle();

  if (existingProfile) {
    throw new Error('No HP sudah terdaftar sebagai warga aktif');
  }

  const { data: existingPreReg } = await supabase
    .from('pre_registered_residents')
    .select('id')
    .eq('tenant_id', input.tenant_id)
    .eq('phone', phone)
    .eq('has_claimed', false)
    .maybeSingle();

  if (existingPreReg) {
    throw new Error('No HP sudah terdaftar (belum diklaim)');
  }

  // Insert pre-registered resident
  const { error } = await supabase
    .from('pre_registered_residents')
    .insert({
      tenant_id: input.tenant_id,
      display_name: input.display_name.trim(),
      phone,
      unit_label: input.unit_label.trim(),
      role_name: input.role_name,
      has_claimed: false,
      created_by: user.id,
    });

  if (error) throw new Error(error.message);
  revalidatePath('/residents');
}

/**
 * Bulk add pre-registered residents from CSV data
 */
export async function bulkAddResidents(
  tenantId: string,
  rows: { display_name: string; phone: string; unit_label: string; role_name: string }[]
): Promise<BulkAddResult> {
  const supabase = createServerSupabaseClient();

  const { data: { user } } = await supabase.auth.getUser();
  if (!user) throw new Error('Unauthorized');

  const result: BulkAddResult = { success: 0, errors: [] };

  // Get existing phones in this tenant
  const { data: existingProfiles } = await supabase
    .from('profiles')
    .select('phone')
    .eq('tenant_id', tenantId);

  const { data: existingPreRegs } = await supabase
    .from('pre_registered_residents')
    .select('phone')
    .eq('tenant_id', tenantId)
    .eq('has_claimed', false);

  const existingPhones = new Set([
    ...(existingProfiles ?? []).map(p => p.phone),
    ...(existingPreRegs ?? []).map(p => p.phone),
  ]);

  const validRows: typeof rows = [];
  const seenPhones = new Set<string>();

  for (let i = 0; i < rows.length; i++) {
    const row = rows[i];
    const phone = normalizePhone(row.phone);

    if (!row.display_name.trim()) {
      result.errors.push({ row: i + 1, phone: row.phone, error: 'Nama kosong' });
      continue;
    }

    if (!isValidPhone(phone)) {
      result.errors.push({ row: i + 1, phone: row.phone, error: 'Format No HP tidak valid' });
      continue;
    }

    if (!row.unit_label.trim()) {
      result.errors.push({ row: i + 1, phone: row.phone, error: 'No Rumah kosong' });
      continue;
    }

    if (existingPhones.has(phone)) {
      result.errors.push({ row: i + 1, phone: row.phone, error: 'No HP sudah terdaftar' });
      continue;
    }

    if (seenPhones.has(phone)) {
      result.errors.push({ row: i + 1, phone: row.phone, error: 'No HP duplikat dalam file' });
      continue;
    }

    seenPhones.add(phone);
    validRows.push({ ...row, phone });
  }

  // Batch insert valid rows
  if (validRows.length > 0) {
    const insertData = validRows.map(row => ({
      tenant_id: tenantId,
      display_name: row.display_name.trim(),
      phone: row.phone,
      unit_label: row.unit_label.trim(),
      role_name: row.role_name || 'resident',
      has_claimed: false,
      created_by: user.id,
    }));

    const { error } = await supabase
      .from('pre_registered_residents')
      .insert(insertData);

    if (error) {
      throw new Error(`Bulk insert failed: ${error.message}`);
    }

    result.success = validRows.length;
  }

  revalidatePath('/residents');
  return result;
}

/**
 * Delete a pre-registered resident (before they claim)
 */
export async function deletePreRegistered(id: string) {
  const supabase = createServerSupabaseClient();

  const { error } = await supabase
    .from('pre_registered_residents')
    .delete()
    .eq('id', id)
    .eq('has_claimed', false);

  if (error) throw new Error(error.message);
  revalidatePath('/residents');
}

/**
 * Update phone number for a pre-registered resident
 */
export async function updatePreRegisteredPhone(id: string, newPhone: string, tenantId: string) {
  const supabase = createServerSupabaseClient();

  const phone = normalizePhone(newPhone);
  if (!isValidPhone(phone)) {
    throw new Error('Format No HP tidak valid');
  }

  // Check uniqueness
  const { data: existing } = await supabase
    .from('pre_registered_residents')
    .select('id')
    .eq('tenant_id', tenantId)
    .eq('phone', phone)
    .eq('has_claimed', false)
    .neq('id', id)
    .maybeSingle();

  if (existing) {
    throw new Error('No HP sudah digunakan warga lain');
  }

  const { error } = await supabase
    .from('pre_registered_residents')
    .update({ phone, updated_at: new Date().toISOString() })
    .eq('id', id);

  if (error) throw new Error(error.message);
  revalidatePath('/residents');
}

/**
 * Reset password for an active resident (delete auth user, they re-claim)
 * This is done via edge function since we need service_role
 */
export async function resetResidentPassword(userId: string) {
  const supabase = createServerSupabaseClient();

  // We'll use the revoke-sessions edge function to sign them out
  // Then update has_claimed = false so they have to set password again
  const { data: { session } } = await supabase.auth.getSession();
  if (!session) throw new Error('Unauthorized');

  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL!;

  const response = await fetch(`${supabaseUrl}/functions/v1/revoke-sessions`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${session.access_token}`,
    },
    body: JSON.stringify({ user_id: userId }),
  });

  if (!response.ok) {
    const err = await response.json();
    throw new Error(err.error || 'Failed to reset password');
  }

  // Mark profile as needing re-claim
  const { error } = await supabase
    .from('profiles')
    .update({ has_claimed: false, updated_at: new Date().toISOString() })
    .eq('id', userId);

  if (error) throw new Error(error.message);
  revalidatePath('/residents');
}
