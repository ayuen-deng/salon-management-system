# Authentication security notes

## Current sign-in flow
- `/login` collects a username and six-digit PIN. The server action validates both and ignores any additional `role` field; it never accepts a role argument.
- The server maps the normalized username to the existing synthetic Supabase email, authenticates the PIN, then reads the active `app_user` profile. The profile's role and attendance state determine the redirect.
- Known-account and invalid-credential messages are generic. The account profile check rejects inactive accounts and signs out the session. Middleware rechecks account status on protected requests.
- PINs are not included in audit payloads. A successful self-service PIN change records `PIN_CHANGED`; failed PIN values are not logged.
- Demo banners are enabled only when server `APP_ENV=local` and `NEXT_PUBLIC_DEMO_MODE=true`. No quick-fill buttons are present.

## Remaining Phase 2 security work
- Database-backed limits per hashed username, address, and device; progressive delay and temporary lock; audited manager/HR unlock workflow.
- Statistically comparable failed-login timing for unknown usernames and wrong PINs.
- Stronger PIN rejection rules, parallel-request limiter tests, security summary view, and measured session-revocation latency.
- Review whether the existing Supabase auth and account policy supports per-role stronger credentials without role disclosure.

Do not expose Supabase service-role keys, PINs, access/refresh tokens, or raw failed usernames in browser code, logs, or audit rows. Do not weaken RLS or append-only audit protections to make a check pass.
