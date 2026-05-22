// Type definitions for Tetangga Admin Panel
// This file exports shared types used across the admin panel.

export interface Tenant {
  id: string;
  name: string;
  community_type: 'cluster' | 'apartment' | 'kampung';
  invite_code: string;
  branding: Record<string, string>;
  terminology: Record<string, string>;
  active_module_ids: string[];
  settings: Record<string, unknown>;
  created_at: string;
}

export interface Profile {
  id: string;
  tenant_id: string;
  display_name: string;
  phone: string;
  username: string | null;
  unit_label: string;
  unit_data: Record<string, string>;
  avatar_url: string | null;
  status: 'pending' | 'active' | 'suspended';
  has_claimed: boolean;
  created_at: string;
}

export interface PreRegisteredResident {
  id: string;
  tenant_id: string;
  display_name: string;
  phone: string;
  unit_label: string;
  unit_data: Record<string, string>;
  role_name: string;
  has_claimed: boolean;
  claimed_by: string | null;
  created_by: string;
  created_at: string;
  updated_at: string;
}

export interface UserRole {
  id: string;
  user_id: string;
  tenant_id: string;
  role_name: string;
  created_at: string;
}
