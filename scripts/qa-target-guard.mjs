const LOCAL_HOSTS = new Set(['localhost', '127.0.0.1', '::1']);
export const APPROVED_STAGING_PROJECT_REF = 'afruqwkujvweojbuqjeq';

function parseUrl(value, name) {
  try {
    const url = new URL(value);
    if (url.username || url.password || url.search || url.hash) throw new Error();
    if (url.protocol !== 'https:' && !(url.protocol === 'http:' && LOCAL_HOSTS.has(url.hostname))) throw new Error();
    return url;
  } catch {
    throw new Error(`${name} must be a valid HTTPS URL (HTTP is allowed only for localhost).`);
  }
}

function projectRef(url) {
  if (LOCAL_HOSTS.has(url.hostname)) return 'local';
  const match = url.hostname.match(/^([a-z0-9]{20})\.supabase\.co$/i);
  if (!match) throw new Error('The database URL is not a Supabase project URL.');
  return match[1].toLowerCase();
}

export function getQaTargetConfig(env) {
  const appEnv = env.APP_ENV?.trim().toLowerCase();
  if (!['local', 'staging'].includes(appEnv)) {
    throw new Error('APP_ENV must be explicitly set to local or staging. Production is never allowed.');
  }

  const appUrl = parseUrl(env.TESTDAY_BASE_URL?.trim() || '', 'TESTDAY_BASE_URL');
  const databaseUrl = parseUrl(env.TESTDAY_SUPABASE_URL?.trim() || '', 'TESTDAY_SUPABASE_URL');
  const actualRef = projectRef(databaseUrl);
  const allowedRef = env.TESTDAY_ALLOWED_SUPABASE_REF?.trim().toLowerCase();

  if (appEnv === 'local') {
    if (!LOCAL_HOSTS.has(appUrl.hostname) || actualRef !== 'local' || allowedRef !== 'local') {
      throw new Error('Local runs require a localhost app and local Supabase database, with TESTDAY_ALLOWED_SUPABASE_REF=local.');
    }
  } else if (
    actualRef !== APPROVED_STAGING_PROJECT_REF ||
    allowedRef !== APPROVED_STAGING_PROJECT_REF
  ) {
    throw new Error('Staging runs require the explicitly approved staging Supabase project ref.');
  }

  return { appEnv, baseUrl: appUrl.toString().replace(/\/$/, ''), projectRef: actualRef };
}

export async function verifyQaTarget(config, fetchImpl = fetch) {
  let response;
  try {
    response = await fetchImpl(`${config.baseUrl}/api/testday/target`, {
      cache: 'no-store',
      signal: AbortSignal.timeout(5000),
    });
  } catch {
    throw new Error('The app target could not be verified. No browser tests were started.');
  }

  if (!response.ok) {
    throw new Error('The app does not expose a non-production test target attestation. No browser tests were started.');
  }

  let target;
  try {
    target = await response.json();
  } catch {
    throw new Error('The app target attestation was invalid. No browser tests were started.');
  }

  if (target.appEnv !== config.appEnv || target.projectRef !== config.projectRef) {
    throw new Error('The app and requested database targets do not match. No browser tests were started.');
  }
  return target;
}
