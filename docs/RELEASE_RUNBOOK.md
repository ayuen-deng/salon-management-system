# Staging release runbook

**Status:** Draft. No staging migration has been applied and no deployment has been merged by this runbook.

## Scope and targets

- Repository: `ayuen-deng/salon-management-system`.
- Release branch: `staging-release-1`; intended pull request: #1 into `staging`.
- Vercel project: `mzuri-salon-staging`; the intended production branch for that separate staging project is `staging`.
- Supabase project: `mzuri-staging`, reference `afruqwkujvweojbuqjeq`. The CLI reported Supabase environment `production`; this is the environment label inside the separate staging project, not the salon production project.
- Never use the production Supabase project, production Vercel project, or production credentials for this release.

## Current inventory (2026-12-07)

- The linked CLI migration list showed repository and remote history matching through `20261109000002`.
- Eight repository migrations are unapplied on `mzuri-staging`: `20261204000001_queue_fifo_call_step` through `20261204000007_consume_queue_display_pairing_code`, plus `20261207000001_revoke_kiosk_order_trigger_execute`.
- The read-only public-schema diff completed against `mzuri-staging`. Its generated changes correspond to the pending queue migrations; the privilege review found no direct `EXECUTE` grant to `PUBLIC`, `anon`, or `authenticated` for the kiosk-order trigger helper after the new forward-only hardening migration. Review the full SQL diff before authorizing application.
- The backup was taken and verified on 2026-12-07: `schema.sql` (288,694 bytes), `data.sql` (67,284 bytes), and `roles.sql` (358 bytes), under the timestamped `Documents\Mzuri-Staging-Backup-*` directory. The data dump warned that circular foreign keys on `customer` may require disabled triggers during restore. Auth users and Storage objects are not included.
- `npx --yes supabase@3.5.0 db push --dry-run --remote` completed against the staging target and listed exactly those eight migrations. No SQL has been applied remotely.
- The local branch contains commit `22d8931`; verify the remote branch and PR #1 head/checks before release. Uncommitted CSV, artifact, screenshot, and temporary script files must remain excluded.

## Phase 1 — branch and Vercel preview

1. Verify `staging-release-1` contains `021a255`, `9266c37`, and `22d8931`, and that GitHub PR #1 targets `staging` with no unexpected commits or conflicts.
2. Wait for GitHub Quality checks and the Vercel preview build to finish green on the same head commit. Do not merge at this step.
3. In the isolated `mzuri-salon-staging` Vercel project, check its Production Branch is `staging`. Check Preview and Production scopes use only staging Supabase values. Use `APP_ENV=staging`; never use `APP_ENV=local` there. Set `NEXT_PUBLIC_DEMO_MODE=false`.
4. Do not set `TESTDAY_BASE_URL`, `TESTDAY_SUPABASE_URL`, or `TESTDAY_ALLOWED_SUPABASE_REF` in Vercel. Those belong only to the local test runner.

## Phase 2 — backup, dry run, and apply

### Target recheck

Confirm in the Supabase dashboard that the selected project is `mzuri-staging`, reference `afruqwkujvweojbuqjeq`. From the repository directory, confirm the CLI target with:

```powershell
npx supabase migration list --remote
```

Stop if the target name or reference differs. The repository's generic local `project_id` is not the remote target.

### Backup

The verified CLI v3.5.0 `db dump --help` flags include `--remote`, `--data-only`, `--role-only`, and `--file`. Save output outside the repository. Never put a database password in a command, file, or chat. If prompted, enter it only into the terminal.

```powershell
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupDir = Join-Path $env:USERPROFILE "Documents\Mzuri-Staging-Backup-$stamp"
New-Item -ItemType Directory -Path $backupDir
npx supabase db dump --remote --file (Join-Path $backupDir 'schema.sql')
npx supabase db dump --remote --data-only --file (Join-Path $backupDir 'data.sql')
npx supabase db dump --remote --role-only --file (Join-Path $backupDir 'roles.sql')
Get-ChildItem $backupDir | Select-Object Name, Length
```

Confirm all three files exist and have non-zero lengths, then reply `BACKUP COMPLETE`. Database dumps do not include Supabase Auth users or Storage object files; this release backup covers the database schema, data, and roles only.

### Dry run and review gate

Only after `BACKUP COMPLETE`, run:

```powershell
npx supabase db push --dry-run --remote
```

Review the exact migration list, SQL summary, expected locks/duration, and rollback plan together. Do not run `db push` without the user's exact phrase `APPLY TO STAGING`. That phrase authorizes only the reviewed migration set for `mzuri-staging`.

### Apply and verify

After that exact gate, apply only the reviewed set, then confirm migration history, security checks, RLS, grants, required functions, cron jobs, and Supabase advisors. Stop on any unexpected result; do not improvise or modify data.

## Phase 3 — merge gate (not authorized yet)

Recheck PR #1 and all checks. Stop for the exact phrase `MERGE TO STAGING`. Merge only into `staging`; preserve the branch and use a merge commit. Watch the separate staging Vercel project until the deployment is Ready.

## Phase 4 — read-only staging verification (not authorized yet)

Verify `/api/health`, `/api/ready`, `/api/version`, `/api/testday/target`, login, queue display, and kiosk pairing pages without creating users, orders, or business data. `APP_ENV=staging` and the staging Supabase URL are both required for the attestation route; it must remain unavailable in production. Check headers and browser console, then share the stable staging domain with colleagues only after deployment protection is understood.

## Gate log

| Date/time (Africa/Kampala) | Phrase | Scope authorized | Command/result |
|---|---|---|---|
| 2026-12-07 | Backup verified from file sizes | Confirm backup files only | Schema/data/roles files non-empty; customer circular-FK restore warning noted |
| 2026-12-07 | `APPLY TO STAGING` | Apply only the reviewed eight migrations to `mzuri-staging` (`afruqwkujvweojbuqjeq`) | `db push` succeeded; subsequent migration list shows all eight timestamps match local |
| 2026-12-07 | Hosted staging pgTAP test attempt | Run the two rollback-wrapped queue pgTAP files against staging | Explicitly authorized; stopped before assertions because CLI login role lacks `USAGE` on schema `extensions` |
| 2026-12-07 | `MERGE TO STAGING` requested | Merge PR #1 into `staging` | Not merged: pull_request Quality checks passed, concurrent push Quality checks failed at build, and Vercel status is failure; investigate and rerun all checks first |
