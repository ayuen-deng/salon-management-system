# Production readiness boundary

Updated: 12 November 2026 (Africa/Kampala)

This note separates changes verified on the local Docker database and the dedicated `mzuri-staging` Supabase project from changes that can affect the salon's production project.

## Database indexes and schema

An index exists in production only after its migration has been applied to the production Supabase project. Applying the migration to local Docker or `mzuri-staging` does not copy it to production. The performance work added or changed SQL in these migrations:

- `20261108000001_attendance_query_indexes.sql`
- `20261108000002_hr_attendance_bounds_once.sql`
- `20261108000004_hr_performance_indexes.sql`
- `20261108000005_hr_measured_service_index.sql`
- `20261109000001_hr_report_custom_plan.sql`
- `20261109000002_public_kiosk_business_day_signal.sql`

The SQL files are migration *source*, not proof of production state. I applied and verified migrations on local Docker and `mzuri-staging`; I did not apply them to production. Production's current migration ledger has not been read in this work, and earlier manual SQL runs by the project owner cannot be inferred from local files. Therefore, production index/schema status is **unverified**, not assumed empty or current.

Before any production rollout, compare the production migration ledger with this repository and review pending SQL. In particular, several performance indexes use `CREATE INDEX CONCURRENTLY`; they must run outside a transaction. Verify the resulting index definitions and validity in the production database after the change. Do not use a blanket migration push until the pending migration list and every SQL change have been reviewed.

## Application refresh and cache behavior

The Realtime subscriptions, scoped invalidation, 80 ms event coalescing, and deferred tab data loading are application code. They do not alter Supabase schema and are not active for customers until a new app build is deployed. Production must receive the same application commit whose behavior was measured.

The `cache()` use in the middleware identity context is React request memoization; it is not a persistent shared cache and does not move protected salon data between users. The implementation audit found no shared persistent cache configured for protected workspace data. Realtime invalidation and browser navigation caches still need a production-like preview check, which has not been performed.

## Verified and open gates

Verified locally or on the dedicated staging project: migration replay, 58 rollback-only pgTAP assertions, role-isolation checks, optimized build, lint/type/architecture checks, 46 unit tests, and local kiosk performance gate. The authenticated five-role staging measurements and their remaining p95 misses are documented in `PERFORMANCE.md`.

Still open before claiming deployment readiness:

- Production migration ledger, query plans, advisor output, and read-only latency observations.
- Vercel preview connected to staging and authenticated journey measurements there.
- Fixes and repeat measurements for protected-route content/revisit p95 misses.
- A remote GitHub Actions run; this checkout only confirmed the workflow commands locally.
- A development versus optimized-build memory and hot-reload comparison.
- Production telemetry and an explicit production migration/deployment plan.

No production database migration, index, test record, payment, or kiosk order was applied by this work.
