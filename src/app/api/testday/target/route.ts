import { NextResponse } from 'next/server';

export const dynamic = 'force-dynamic';

const LOCAL_HOSTS = new Set(['localhost', '127.0.0.1', '::1']);
const STAGING_PROJECT_REF = 'afruqwkujvweojbuqjeq';

export async function GET() {
  const appEnv = process.env.APP_ENV?.trim().toLowerCase();
  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;

  if (!['local', 'staging'].includes(appEnv ?? '') || !supabaseUrl) {
    return NextResponse.json({ error: 'not_found' }, { status: 404, headers: { 'Cache-Control': 'no-store' } });
  }

  let projectRef: string;
  try {
    const url = new URL(supabaseUrl);
    if (url.protocol !== 'https:' && !(url.protocol === 'http:' && LOCAL_HOSTS.has(url.hostname))) {
      throw new Error('invalid database url');
    }
    if (LOCAL_HOSTS.has(url.hostname)) {
      projectRef = 'local';
    } else {
      const match = url.hostname.match(/^([a-z0-9]{20})\.supabase\.co$/i);
      if (!match) throw new Error('invalid database project');
      projectRef = match[1].toLowerCase();
    }
  } catch {
    return NextResponse.json({ error: 'invalid_target' }, { status: 503, headers: { 'Cache-Control': 'no-store' } });
  }

  if ((appEnv === 'local' && projectRef !== 'local') || (appEnv === 'staging' && projectRef !== STAGING_PROJECT_REF)) {
    return NextResponse.json({ error: 'target_mismatch' }, { status: 503, headers: { 'Cache-Control': 'no-store' } });
  }

  return NextResponse.json({ appEnv, projectRef }, { headers: { 'Cache-Control': 'no-store' } });
}
