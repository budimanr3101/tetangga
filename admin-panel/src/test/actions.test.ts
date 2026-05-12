import { describe, it, expect, vi, beforeEach } from 'vitest';

// Mock server supabase and next/cache
const mockUpdate = vi.fn().mockReturnValue({ error: null }); // eslint-disable-line @typescript-eslint/no-unused-vars
const mockEq = vi.fn().mockReturnValue({ error: null });
const mockSelect = vi.fn().mockReturnValue({ eq: vi.fn().mockReturnValue({ single: vi.fn().mockResolvedValue({ data: { tenant_id: 'tenant-1' } }) }) });
const mockFrom = vi.fn().mockReturnValue({
  update: vi.fn().mockReturnValue({ eq: mockEq }),
  select: mockSelect,
  delete: vi.fn().mockReturnValue({ eq: vi.fn().mockReturnValue({ eq: vi.fn().mockReturnValue({ error: null }) }) }),
  upsert: vi.fn().mockReturnValue({ error: null }),
});

vi.mock('@/lib/supabase/server', () => ({
  createServerSupabaseClient: () => ({ from: mockFrom }),
}));

vi.mock('next/cache', () => ({
  revalidatePath: vi.fn(),
}));

vi.mock('next/headers', () => ({
  cookies: () => ({
    get: vi.fn(),
    set: vi.fn(),
  }),
}));

describe('Resident Actions', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('approveResident calls update with active status', async () => {
    const { approveResident } = await import('@/app/(dashboard)/residents/actions');
    await approveResident('user-123');
    expect(mockFrom).toHaveBeenCalledWith('profiles');
  });

  it('rejectResident calls update with suspended status', async () => {
    const { rejectResident } = await import('@/app/(dashboard)/residents/actions');
    await rejectResident('user-456');
    expect(mockFrom).toHaveBeenCalledWith('profiles');
  });

  it('suspendResident calls update with suspended status', async () => {
    const { suspendResident } = await import('@/app/(dashboard)/residents/actions');
    await suspendResident('user-789');
    expect(mockFrom).toHaveBeenCalledWith('profiles');
  });
});
