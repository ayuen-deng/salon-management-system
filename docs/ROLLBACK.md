# Staging rollback plan

This runbook applies only to the isolated `mzuri-salon-staging` Vercel project and `mzuri-staging` Supabase project. Never restore, migrate, or test against real production as part of this release.

## Before release

- Take and verify schema, data, and role dumps outside the repository.
- Record the current Ready staging Vercel deployment and commit.
- Record the linked Supabase project name/reference and migration history.
- Review the exact `db push --dry-run` output and compatibility of the prior app with the reviewed migrations.

## If the Vercel deployment fails before staging migrations

Do not merge. Keep the current staging deployment serving traffic. Fix the build on the release branch, show the diff, and wait for review before any new commit. If the reviewed staging migrations have already been applied, follow the migration-failure procedure below; do not assume this pre-migration case applies.

## If the application fails after migration

1. Stop further rollout and business-data testing. Preserve logs without copying secrets or customer data into chat.
2. If the previous app build is compatible with the applied migrations, use Vercel's rollback action in the `mzuri-salon-staging` project to restore the prior Ready deployment. Verify the stable staging domain and health endpoints.
3. Do not automatically reverse SQL. Migrations are forward-only; some operations (enum additions, function/permission changes, and one-use pairing behavior) are not safely reversed by ad hoc SQL.
4. Prefer a reviewed forward-fix migration when possible. Review, dry-run, and stop for the applicable `APPLY TO STAGING` gate before applying it.
5. Restore from the pre-release database backup only if a forward fix is unsuitable and the owner explicitly authorizes the staging restore. A restore can discard all staging writes made after the backup; capture and review those changes first.
6. Auth users and Storage object files are not included in the CLI database dumps. A database restore does not recreate those resources.

## Rollback decision table

| Failure point | Response |
|---|---|
| Preview build before merge | Keep current staging site; repair and re-run checks |
| Migration dry run shows unexpected SQL | Stop; do not apply; revise and review |
| Migration applied, app unhealthy, old app compatible | Roll back Vercel deployment; investigate in staging |
| Migration applied, old app incompatible | Stop; do not assume Vercel rollback is sufficient; prepare a reviewed forward fix or explicitly approved staging restore |
| Data loss or suspected production target | Stop all commands and report target, command, and evidence; do not attempt a repair without a new explicit plan |
