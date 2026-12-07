export type AppRole = 'owner' | 'manager' | 'hr' | 'receptionist' | 'staff';

export const ROLE_HOMES: Record<AppRole, string> = {
  owner: '/owner',
  manager: '/manager',
  hr: '/hr',
  receptionist: '/reception',
  staff: '/staff',
};

export function getRoleHome(role: AppRole): string {
  return ROLE_HOMES[role] || '/login';
}

export function safeRoleRedirect(role: string, candidate?: string | null): string | null {
  const home = role === 'receptionist' ? '/reception' : `/${role}`;
  if (!['owner', 'manager', 'hr', 'receptionist', 'staff'].includes(role)) return null;
  if (!candidate) return home;
  if (!candidate.startsWith('/') || candidate.startsWith('//') || candidate.includes('\\') || /[\u0000-\u001f]/.test(candidate)) return home;

  let decoded = candidate;
  try {
    for (let i = 0; i < 3; i += 1) {
      const next = decodeURIComponent(decoded);
      if (next === decoded) break;
      decoded = next;
    }
  } catch {
    return home;
  }
  if (!decoded.startsWith('/') || decoded.startsWith('//') || decoded.includes('\\')) return home;

  try {
    const url = new URL(decoded, 'https://mzuri.invalid');
    const root = role === 'receptionist' ? '/reception' : `/${role}`;
    return url.origin === 'https://mzuri.invalid' && (url.pathname === root || url.pathname.startsWith(`${root}/`))
      ? `${url.pathname}${url.search}${url.hash}`
      : home;
  } catch {
    return home;
  }
}

export function isStaffRole(role: AppRole): boolean {
  return role === 'staff' || role === 'receptionist';
}

export function usernameToSyntheticEmail(username: string): string {
  const clean = username.trim().toLowerCase().replace(/[^a-z0-9._-]/g, '');
  
  // Specific demo aliases
  if (clean === 'owner') return 'owner@mzuri.salon';
  if (clean === 'manager') return 'manager@mzuri.salon';
  if (clean === 'hr') return 'hr@mzuri.salon';
  if (clean === 'reception' || clean === 'mary') return 'mary@staff.mzuri.salon';
  if (clean === 'staff' || clean === 'grace') return 'grace@staff.mzuri.salon';
  if (clean === 'sarah') return 'sarah@staff.mzuri.salon';
  if (clean === 'peter') return 'peter@staff.mzuri.salon';
  if (clean === 'rose') return 'rose@staff.mzuri.salon';

  return `${clean}@staff.mzuri.salon`;
}
