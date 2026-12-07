# Environment map

Keep local, preview, staging, and real production configuration separate. Never put production Supabase credentials in the staging Vercel project.

| Environment | App deployment | `APP_ENV` | Supabase target | Demo mode |
|---|---|---|---|---|
| Local development | Developer machine | `local` | Local Supabase only for demo/test helpers | `NEXT_PUBLIC_DEMO_MODE=true` may show the local demo banner |
| Vercel Preview | `mzuri-salon-staging` preview deployment | `staging` | `mzuri-staging` only | `NEXT_PUBLIC_DEMO_MODE=false` |
| Staging | `mzuri-salon-staging`, `staging` branch; Vercel may label this project's deployment `Production` | `staging` | `mzuri-staging` only | `NEXT_PUBLIC_DEMO_MODE=false` |
| Real production | Separate production Vercel/Supabase projects | `production` | Production Supabase only | `NEXT_PUBLIC_DEMO_MODE=false` |

The Supabase CLI reported `mzuri-staging` with Supabase environment label `production`. That label describes the selected branch/environment within the staging project; the project name/reference is what identifies the isolated staging project.

## Staging project variables

Set these in the `mzuri-salon-staging` Vercel project only, using values from `mzuri-staging`:

- `APP_ENV=staging`
- `NEXT_PUBLIC_SUPABASE_URL`
- `NEXT_PUBLIC_SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_ROLE_KEY` (server-side only)
- `NEXT_PUBLIC_APP_URL`
- `NEXT_PUBLIC_TIMEZONE`
- `NEXT_PUBLIC_DEFAULT_CURRENCY`
- `NEXT_PUBLIC_DEMO_MODE=false`
- `NEXT_PUBLIC_SALON_NAME`
- `NEXT_PUBLIC_BRANCH_NAME`

The staging Vercel project's Production scope is used for its `staging` production branch. Its Preview scope is used for preview deployments; both scopes must point only to staging. Verify actual values and scopes in Vercel before deployment. Do not copy values into chat or source control.

## Demo flags and sign-in

- `NEXT_PUBLIC_DEMO_MODE` controls the demo banner only when the server also has `APP_ENV=local`. Setting it to `true` while `APP_ENV=staging` does not enable the demo banner or turn on demo sign-in.
- `DEMO_SIMPLE_LOGIN` and `NEXT_PUBLIC_DEMO_SIMPLE_LOGIN` are not read by the current application code. A mention of the old `NEXT_PUBLIC_DEMO_SIMPLE_LOGIN` flag in older verification notes is stale; it does not control staging sign-in.
- `APP_ENV=staging` does not alter account credentials or bypass authentication. Sign-in always accepts username and PIN; the server maps the username to the existing synthetic auth email, verifies the PIN with Supabase Auth, and obtains the role from the active `app_user` profile. Existing test accounts should keep their credentials if their Auth users and profile rows are intact. The value affects demo gating and the test-day target attestation, not account identity.

## Test-day runner variables

These are for the local read-only test runner only; do not add them to Vercel:

- `TESTDAY_BASE_URL`
- `TESTDAY_SUPABASE_URL`
- `TESTDAY_ALLOWED_SUPABASE_REF`

The runner requires an explicit non-production target and checks the uncached `/api/testday/target` attestation before opening a browser. Keep this route disabled when `APP_ENV` is not `staging` or `local`.
