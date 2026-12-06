import { afterEach, describe, expect, it, vi } from 'vitest';
import { GET } from './route';

afterEach(() => vi.unstubAllEnvs());

describe('test-day target attestation', () => {
  it('is unavailable unless a non-production app environment is explicit', async () => {
    vi.stubEnv('APP_ENV', 'production');
    vi.stubEnv('NEXT_PUBLIC_SUPABASE_URL', 'https://afruqwkujvweojbuqjeq.supabase.co');

    const response = await GET();

    expect(response.status).toBe(404);
    expect(response.headers.get('cache-control')).toBe('no-store');
  });

  it('attests only the approved staging project without returning credentials', async () => {
    vi.stubEnv('APP_ENV', 'staging');
    vi.stubEnv('NEXT_PUBLIC_SUPABASE_URL', 'https://afruqwkujvweojbuqjeq.supabase.co');

    const response = await GET();

    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ appEnv: 'staging', projectRef: 'afruqwkujvweojbuqjeq' });
    expect(response.headers.get('cache-control')).toBe('no-store');
  });

  it('rejects staging environment variables that point at another project', async () => {
    vi.stubEnv('APP_ENV', 'staging');
    vi.stubEnv('NEXT_PUBLIC_SUPABASE_URL', 'https://akwxbwhbaeckwmiwsxcf.supabase.co');

    const response = await GET();

    expect(response.status).toBe(503);
    expect(await response.json()).toEqual({ error: 'target_mismatch' });
  });

  it('allows local attestation only for a loopback Supabase URL', async () => {
    vi.stubEnv('APP_ENV', 'local');
    vi.stubEnv('NEXT_PUBLIC_SUPABASE_URL', 'http://127.0.0.1:54321');

    const response = await GET();

    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ appEnv: 'local', projectRef: 'local' });
  });
});
