import { createServerClient, type CookieOptions } from '@supabase/ssr';
import { NextResponse, type NextRequest } from 'next/server';

// Routes that don't require authentication (public access)
const PUBLIC_ROUTES = ['/login', '/forgot-password', '/reset-password', '/auth/callback'];

// Routes that require platform_admin role (cross-tenant operations)
const PLATFORM_ROUTES = ['/platform'];

// Routes accessible by tenant admin OR platform admin
// eslint-disable-next-line @typescript-eslint/no-unused-vars
const ADMIN_ROUTES = [
  '/',
  '/residents',
  '/announcements',
  '/iuran',
  '/modules',
  '/tags',
  '/settings',
];

export async function middleware(request: NextRequest) {
  let response = NextResponse.next({
    request: { headers: request.headers },
  });

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        get(name: string) {
          return request.cookies.get(name)?.value;
        },
        set(name: string, value: string, options: CookieOptions) {
          request.cookies.set({ name, value, ...options });
          response = NextResponse.next({
            request: { headers: request.headers },
          });
          response.cookies.set({ name, value, ...options });
        },
        remove(name: string, options: CookieOptions) {
          request.cookies.set({ name, value: '', ...options });
          response = NextResponse.next({
            request: { headers: request.headers },
          });
          response.cookies.set({ name, value: '', ...options });
        },
      },
    }
  );

  const pathname = request.nextUrl.pathname;
  const isPublicRoute = PUBLIC_ROUTES.some(route => pathname.startsWith(route));

  // --- Fast auth check ---
  const { data: { user } } = await supabase.auth.getUser();

  if (!user && !isPublicRoute) {
    return NextResponse.redirect(new URL('/login', request.url));
  }

  if (user && isPublicRoute) {
    return NextResponse.redirect(new URL('/', request.url));
  }

  // --- RBAC check (skip if cached in cookie to avoid DB round-trip) ---
  if (user && !isPublicRoute) {
    const userId = user.id;

    // Check for cached roles cookie (30s TTL)
    const cachedRoles = request.cookies.get('__rbc')?.value;
    const cachedPlatform = request.cookies.get('__rbp')?.value;
    let isTenantAdmin = false;
    let isPlatformAdmin = false;
    let roleNames: string[] = [];

    if (cachedRoles && cachedPlatform) {
      try {
        const parsed = JSON.parse(decodeURIComponent(cachedRoles));
        if (parsed.ts && Date.now() - parsed.ts < 30000) {
          roleNames = parsed.roles ?? [];
          isPlatformAdmin = cachedPlatform === '1';
          isTenantAdmin = roleNames.includes('admin') || roleNames.includes('super_admin');
        }
      } catch { /* fallthrough to DB */ }
    }

    if (!isTenantAdmin) {
      // Cache miss or expired — fetch from DB
      const { data: roles } = await supabase
        .from('user_roles')
        .select('role_name')
        .eq('user_id', userId);

      roleNames = roles?.map(r => r.role_name as string) ?? [];
      isTenantAdmin = roleNames.includes('admin') || roleNames.includes('super_admin');

      // Cache for 30 seconds
      response.cookies.set({
        name: '__rbc',
        value: encodeURIComponent(JSON.stringify({ roles: roleNames, ts: Date.now() })),
        maxAge: 30,
        httpOnly: true,
        sameSite: 'lax',
      });
    }

    if (!isPlatformAdmin) {
      isPlatformAdmin = await checkPlatformAdmin(supabase, userId);

      // Cache platform admin flag for 30 seconds
      response.cookies.set({
        name: '__rbp',
        value: isPlatformAdmin ? '1' : '0',
        maxAge: 30,
        httpOnly: true,
        sameSite: 'lax',
      });
    }

    // Not admin at all -> reject
    if (!isTenantAdmin && !isPlatformAdmin) {
      await supabase.auth.signOut();
      return NextResponse.redirect(new URL('/login?error=unauthorized', request.url));
    }

    // Platform routes -> require platform admin
    const isAccessingPlatformRoute = PLATFORM_ROUTES.some(route =>
      pathname.startsWith(route)
    );

    if (isAccessingPlatformRoute && !isPlatformAdmin) {
      return NextResponse.redirect(new URL('/?error=no_platform_access', request.url));
    }

    // Pass role info via headers for downstream use
    response.headers.set('x-user-role', isPlatformAdmin ? 'platform_admin' : 'tenant_admin');
    response.headers.set('x-is-platform-admin', isPlatformAdmin ? 'true' : 'false');
  }

  return response;
}

async function checkPlatformAdmin(
  supabase: ReturnType<typeof createServerClient>,
  userId: string
): Promise<boolean> {
  const { data } = await supabase
    .from('platform_admins')
    .select('id')
    .eq('user_id', userId)
    .maybeSingle();

  return data !== null;
}

export const config = {
  matcher: [
    '/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)',
  ],
};
