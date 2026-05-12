'use server';

import { createServerSupabaseClient } from '@/lib/supabase/server';
import { revalidatePath } from 'next/cache';

export async function approveResident(residentId: string) {
  const supabase = createServerSupabaseClient();

  const { error } = await supabase
    .from('profiles')
    .update({ status: 'active', updated_at: new Date().toISOString() })
    .eq('id', residentId);

  if (error) throw new Error(error.message);
  revalidatePath('/residents');
}

export async function rejectResident(residentId: string) {
  const supabase = createServerSupabaseClient();

  const { error } = await supabase
    .from('profiles')
    .update({ status: 'suspended', updated_at: new Date().toISOString() })
    .eq('id', residentId);

  if (error) throw new Error(error.message);
  revalidatePath('/residents');
}

export async function suspendResident(residentId: string) {
  const supabase = createServerSupabaseClient();

  const { error } = await supabase
    .from('profiles')
    .update({ status: 'suspended', updated_at: new Date().toISOString() })
    .eq('id', residentId);

  if (error) throw new Error(error.message);
  revalidatePath('/residents');
}

export async function reactivateResident(residentId: string) {
  const supabase = createServerSupabaseClient();

  const { error } = await supabase
    .from('profiles')
    .update({ status: 'active', updated_at: new Date().toISOString() })
    .eq('id', residentId);

  if (error) throw new Error(error.message);
  revalidatePath('/residents');
}

export async function assignRole(userId: string, roleName: string) {
  const supabase = createServerSupabaseClient();

  // Get tenant_id from user profile
  const { data: profile } = await supabase
    .from('profiles')
    .select('tenant_id')
    .eq('id', userId)
    .single();

  if (!profile) throw new Error('Profile not found');

  const { error } = await supabase
    .from('user_roles')
    .upsert({
      user_id: userId,
      tenant_id: profile.tenant_id,
      role_name: roleName,
    }, { onConflict: 'user_id,tenant_id,role_name' });

  if (error) throw new Error(error.message);
  revalidatePath('/residents');
}

export async function removeRole(userId: string, roleName: string) {
  const supabase = createServerSupabaseClient();

  // Prevent removing last super_admin
  if (roleName === 'super_admin') {
    const { data: profile } = await supabase
      .from('profiles')
      .select('tenant_id')
      .eq('id', userId)
      .single();

    if (profile) {
      const { count } = await supabase
        .from('user_roles')
        .select('*', { count: 'exact', head: true })
        .eq('tenant_id', profile.tenant_id)
        .eq('role_name', 'super_admin');

      if ((count ?? 0) <= 1) {
        throw new Error('Tidak bisa menghapus super_admin terakhir');
      }
    }
  }

  const { error } = await supabase
    .from('user_roles')
    .delete()
    .eq('user_id', userId)
    .eq('role_name', roleName);

  if (error) throw new Error(error.message);
  revalidatePath('/residents');
}
