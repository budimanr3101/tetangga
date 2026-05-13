import { createServerClient, type CookieOptions } from '@supabase/ssr';
import { NextResponse, type NextRequest } from 'next/server';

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
  const isLoginPage = pathname === '/login';

  // Verify user with auth server (secure)
  const { data: { user } } = await supabase.auth.getUser();

  // --- Auth check ---
  if (!user && !isLoginPage) {
    return NextResponse.redirect(new URL('/login', request.url));
  }

  if (user && isLoginPage) {
    return NextResponse.redirect(new URL('/', request.url));
  }

  // --- RBAC check (only for authenticated users on protected routes) ---
  if (user && !isLoginPage) {
    const userId = user.id;

    // Get user roles
    const { data: roles } = await supabase
      .from('user_roles')
      .select('role_name')
      .eq('user_id', userId);

    const roleNames = roles?.map(r => r.role_name) ?? [];
    const isTenantAdmin = roleNames.includes('admin') || roleNames.includes('super_admin');
    const isSuperAdmin = roleNames.includes('super_admin');
    const isPlatformAdmin = isSuperAdmin || await checkPlatformAdmin(supabase, userId);

    // Not admin at all -> reject
    if (!isTenantAdmin && !isPlatformAdmin) {
      // Sign out and redirect to login with error
      await supabase.auth.signOut();
      return NextResponse.redirect(new URL('/login?error=unauthorized', request.url));
    }

    // Platform routes -> require platform admin
    const isAccessingPlatformRoute = PLATFORM_ROUTES.some(route =>
      pathname.startsWith(route)
    );

    if (isAccessingPlatformRoute && !isPlatformAdmin) {
      // Tenant admin trying to access platform routes -> redirect to dashboard
      return NextResponse.redirect(new URL('/?error=no_platform_access', request.url));
    }

    // Pass role info via headers for downstream use
    response.headers.set('x-user-role', isTenantAdmin ? 'tenant_admin' : 'resident');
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
