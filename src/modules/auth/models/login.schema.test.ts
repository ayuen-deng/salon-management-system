import { describe, expect, it } from 'vitest';
import { signInSchema } from './login.schema';
import { safeRoleRedirect } from '@/shared/models/roles';

describe('single sign-in model', () => {
  it('normalizes usernames and validates the six digit PIN on the server-compatible schema', () => {
    expect(signInSchema.parse({ username: ' Daisy ', pin: '012345' })).toEqual({ username: 'daisy', pin: '012345' });
    expect(signInSchema.safeParse({ username: 'dai sy', pin: '012345' }).success).toBe(false);
    expect(signInSchema.safeParse({ username: 'daisy', pin: '12345x' }).success).toBe(false);
  });

  it('accepts only paths inside the authenticated role workspace', () => {
    expect(safeRoleRedirect('staff', '/staff/history?range=week')).toBe('/staff/history?range=week');
    expect(safeRoleRedirect('manager', '/owner')).toBe('/manager');
    expect(safeRoleRedirect('manager', 'https://evil.test')).toBe('/manager');
    expect(safeRoleRedirect('manager', '//evil.test')).toBe('/manager');
    expect(safeRoleRedirect('manager', '/%2f%2fevil.test')).toBe('/manager');
    expect(safeRoleRedirect('manager', '/manager\\@evil.test')).toBe('/manager');
    expect(safeRoleRedirect('unknown', '/manager')).toBeNull();
  });
});
