# Verification & Compliance Log

## Queue FIFO and Call-step amendment (Phase 1, 2026-12-04)
- Local Docker Supabase only. Migrations `20261204000001_queue_fifo_call_step.sql`, `20261204000002_queue_fifo_completion.sql`, and `20261204000003_queue_fifo_access_and_confirm.sql` add persisted FIFO positions, audience ticket prefixes, call/recall/no-show state, reasoned queue recovery, payment-time wait ranges, and server-only queue RPC access.
- Regression coverage: `supabase/tests/queue_fifo_call_flow.sql` checks schema, RPC privilege boundaries, transaction triggers, audit categories, settings, and the Call-before-Start guard.
- Test, performance, architecture, and build results will be appended after the requested local validation runs. No production or hosted staging database was modified by this phase.

## Kiosk order handoff (Phase 1)
- `20261106000009_kiosk_expired_visit_status.sql` adds the `expired` visit state for unpaid kiosk orders.
- `20261106000010_kiosk_orders.sql` adds draft order fields, isolated device sessions/idempotency records, the service-only pairing and order RPCs, a per-day `K` counter, and a one-minute expiry job. The kiosk stores no queue ticket and creates no customer before payment.
- Manager → Visits → Abandoned includes expired/cancelled kiosk orders as read-only references under the K code.
- Kiosk view/model/controller files are listed in the phase handoff report. Reception order claiming and payment/queue conversion are Phase 2 and are not verified here.

This document maps all implemented files, migrations, database policies, stored procedures (RPCs), and unit tests against the specifications of the Mbarara Salon Management System Prototype.

---

## 1. Project Scaffolding & Architecture Compliance (CHANGE 1 & 1A)
- **Architecture Enforcement Script**: [`scripts/check-architecture.mjs`](file:///c:/Users/PC/Desktop/salon-system/scripts/check-architecture.mjs)
  - Enforces unidirectional dependency flow: `views -> controllers -> models`.
  - Enforces cross-module boundary isolation (all imports through module public index).
  - Enforces that Supabase client instances are imported solely within Repositories inside `models/`.
- **Strict TypeScript & PostCSS**:
  - [`tsconfig.json`](file:///c:/Users/PC/Desktop/salon-system/tsconfig.json) (strict mode, target ES2022, `@/*` path mapping).
  - [`tailwind.config.js`](file:///c:/Users/PC/Desktop/salon-system/tailwind.config.js) & [`src/app/globals.css`](file:///c:/Users/PC/Desktop/salon-system/src/app/globals.css) (neutral palette, Inter, design tokens).
  - [`next.config.js`](file:///c:/Users/PC/Desktop/salon-system/next.config.js) (configured build tracing).

---

## 2. Phase 1 Implementation Compliance: Single Sign-In and User Menu
- **Unified Sign-in Page (`/login`)**:
  - File: [`src/app/(auth)/login/page.tsx`](file:///c:/Users/PC/Desktop/salon-system/src/app/(auth)/login/page.tsx) and [`src/modules/auth/views/login-form.view.tsx`](file:///c:/Users/PC/Desktop/salon-system/src/modules/auth/views/login-form.view.tsx).
  - Username + six-digit PIN for every role, mapped server-side to the existing synthetic Supabase email. The server reads the authenticated profile and selects the workspace.
  - No role parameter, role selection, email field, or credential autofill. Open redirects and cross-role deep links fall back to the role's own home.
- **Root Redirection (`/`)**:
  - File: [`src/app/page.tsx`](file:///c:/Users/PC/Desktop/salon-system/src/app/page.tsx)
  - Removed 8-card landing page; redirects directly to `/login`.
- **Zolmilon-Inspired AppShell**:
  - File: [`src/shared/views/layout/app-shell.tsx`](file:///c:/Users/PC/Desktop/salon-system/src/shared/views/layout/app-shell.tsx).
  - Left sidebar with role-specific navigation from [`src/shared/models/navigation.ts`](file:///c:/Users/PC/Desktop/salon-system/src/shared/models/navigation.ts).
  - Top bar with location name, date, live indicator, and user menu.
  - Reusable colored [`StatCard`](file:///c:/Users/PC/Desktop/salon-system/src/shared/views/ui/stat-card.tsx).
- **User menu**:
  - Displays the authenticated user's name and role, Change PIN, Sign out, and paired-device links. There is no role switcher; a different person signs out and enters their own credentials.
- **Device Views**:
  - [`/desk`](file:///c:/Users/PC/Desktop/salon-system/src/app/desk/page.tsx) and [`/display/queue`](file:///c:/Users/PC/Desktop/salon-system/src/app/display/queue/page.tsx) isolated outside authenticated workspace shells.

---

## 3. Database Migrations & Schemas
- **Initial Schema**: [`supabase/migrations/20261004000001_initial_schema.sql`](file:///c:/Users/PC/Desktop/salon-system/supabase/migrations/20261004000001_initial_schema.sql)
- **Row-Level Security Policies**: [`supabase/migrations/20261004000002_rls_policies.sql`](file:///c:/Users/PC/Desktop/salon-system/supabase/migrations/20261004000002_rls_policies.sql)
- **Business Rule RPCs**: [`supabase/migrations/20261004000003_rpc_functions.sql`](file:///c:/Users/PC/Desktop/salon-system/supabase/migrations/20261004000003_rpc_functions.sql)
- **Seed Data**: [`supabase/migrations/20261004000004_seed_data.sql`](file:///c:/Users/PC/Desktop/salon-system/supabase/migrations/20261004000004_seed_data.sql)
- **Auth Seed Script**: Retired; `scripts/seed-demo-auth.mjs` and `npm run seed:auth` fail closed. No demo PINs are documented or seeded.
- **Single sign-in**:
  - Does not depend on `NEXT_PUBLIC_DEMO_SIMPLE_LOGIN` or a role tab.
  - Demo banner is server-gated by `APP_ENV=local`; demo helpers are absent from staging/production.
  - Username and PIN authentication, profile lookup, role-safe redirect, forced-PIN ordering, and attendance routing are implemented locally. Repeated-failure lockout and uniform timing checks remain in Phase 2.
- **Phase 1 Deployment & Responsive Shell**:
  - [`vercel.json`](file:///c:/Users/PC/Desktop/salon-system/vercel.json): Vercel configuration with daily `/api/health` cron for Supabase keep-alive.
  - [`src/app/api/health/route.ts`](file:///c:/Users/PC/Desktop/salon-system/src/app/api/health/route.ts): Dynamic health ping reporting database status and roundtrip latency.
  - [`src/shared/views/layout/app-shell.tsx`](file:///c:/Users/PC/Desktop/salon-system/src/shared/views/layout/app-shell.tsx): Mobile drawer at 390px phone viewport, dynamic salon branding, and calm demo banner.
  - [`docs/DEPLOYMENT.md`](file:///c:/Users/PC/Desktop/salon-system/docs/DEPLOYMENT.md): Step-by-step Vercel deployment and PWA installation guide.
- **Phase 2 Seeded Scenarios & Owner Account Rotation**:
  - Legacy direct-database demo/reset and owner-account rotation scripts are disabled. Use synthetic data through authenticated app workflows.
  - [`demo/momo-statement.csv`](file:///c:/Users/PC/Desktop/salon-system/demo/momo-statement.csv): Realistic Mobile Money statement CSV with amount mismatch and UGX 5,000 extra tip entry for morning reconciliation.
  - [`scripts/owner-account.mjs`](file:///c:/Users/PC/Desktop/salon-system/scripts/owner-account.mjs): Dedicated owner account management (`npm run owner:rotate`, `npm run owner:disable`, `npm run owner:enable`).

- **Phase 3 Catalogue Import & Honest Integrations**:
  - The legacy service-role CLI catalogue importer is disabled. Use the authenticated Manager catalogue import page below.
  - [`demo/catalogue-template.csv`](file:///c:/Users/PC/Desktop/salon-system/demo/catalogue-template.csv): Standard template with 10 Mbarara salon services, min/max prices, and expected durations.
  - [`src/app/manager/catalogue/import/page.tsx`](file:///c:/Users/PC/Desktop/salon-system/src/app/manager/catalogue/import/page.tsx): Web UI with drag-and-drop CSV upload, table preview, and one-click import into Supabase.
- **Phase 5 Owner Revisions (Phase 1 Deliverables)**:
  - Integration Status Panels removed from Owner Dashboard, Owner Settings, and Manager Portal. Honest positioning maintained without cosmetic panels.
  - SMS completely removed from data model (`customer.sms_consent` and `consent_at` dropped), desk tablet check-in, customer views, and registration actions. Replacement privacy notice added: *"We keep your phone number for your visit history."*
  - "For your review" feed enhanced with modal / mobile bottom sheet showing actor, role, full ISO date and time, amount, reason, and before/after diffs from `audit_log`. Dual tabs: "To review" and "Seen" with real-time count badge. Acknowledged with owner-only "Mark as seen".
  - HR account control card in Owner Settings with atomic "Replace HR" / "Appoint HR" and safeguard "Revoke access" modals, enforced with partial unique index for exactly 1 active HR.
  - Architectural documentation created: [`docs/CHANGES_AFTER_PDF.md`](file:///c:/Users/PC/Desktop/salon-system/docs/CHANGES_AFTER_PDF.md) and [`docs/INTEGRATIONS.md`](file:///c:/Users/PC/Desktop/salon-system/docs/INTEGRATIONS.md).

---

## 4. Test Verification
- Architecture Check: **Passed** (`npm run check:architecture` - 0 violations).
- Next.js Production Build: **Passed** (`npm run build` - all 44 routes compiled).
- Unit Tests: **11 passing tests across 5 test suites** (`npm run test`):
  - `src/shared/models/phone.test.ts` (3 tests)
  - `src/shared/models/money.test.ts` (2 tests)
  - `src/shared/models/roles.test.ts` (3 tests)
  - `src/modules/dashboard-owner/models/owner-dashboard.test.ts` (1 remote live Supabase truth test)
  - `src/modules/customers/models/customer-sms-audit.test.ts` (2 tests verifying zero customer-facing SMS text or consent fields)
- Dynamic Health Check: **Passed** (`/api/health` returns HTTP 200 with database connected).

---

## 5. HR Workspace (Phase 1) Compliance
- **Overview (`/hr`)**:
  - Live people stat cards: active staff by role, present today, on leave today, late arrivals, not in yet.
  - Needs attention: Manager emergency revocations pending review, leave requests, attendance corrections.
  - Recent activity: Real-time changes from `audit_log` filtered strictly to categories `people` and `access`.
  - Zero financial figures, zero customer data, zero revenue metrics.
- **Staff Directory (`/hr/staff`)**:
  - Filterable by role and active/inactive status, search by name/username/phone.
  - Profile edit modal and role change modal with mandatory reason code (warns if removing manager role).
  - Account provisioning: Generates 6-digit PIN displayed once; strictly blocks creating owner or hr accounts.
  - Immediate deactivation: Invalidates active sessions instantly.
  - Checklists: Interactive onboarding and offboarding governance per person.
  - CSV Export: People data only (Name, Display Name, Role, Username, Phone, Status, Start Date, Skills).
- **Access & Security (`/hr/access`)**:
  - PIN reset with one-time 6-digit PIN display and instant session invalidation.
  - Manager revocation review: Decision queue for HR to Confirm or Reverse emergency revocations with audit reasons.
  - Hardware devices: Lists paired tablets and queue screens with one-click Revoke button for lost/stolen hardware.
- **Automated Verification**:
  - `npm run check:architecture`: Clean (0 violations).
  - `npm run build`: All 55 pages compiled and static/dynamic generated cleanly.
  - `npm test`: 11/11 unit tests passing.
## 6. HR Workspace (Phase 2) Compliance
- **Attendance (`/hr/attendance`)**:
  - Filterable logs across all roles (staff, receptionist, manager, HR) with search and role filters.
  - Punctuality overview tab: calculates late count, total late minutes, average arrival, and absence count per person.
  - Reasoned supervisor corrections: modal allows adjusting clock-in/out or setting absence types (`approved_leave`, `unapproved_absence`, `off_duty`). Strictly prohibits medical details (enforces "Do not enter medical details"). Cannot correct HR's own record (manager only). Corrected entries are logged to `audit_log` with category `people` and tag `[HR Review]` to surface in Owner's "For your review".
  - CSV Export: People and timing data only (Name, Role, Date, Clock In, Clock Out, Total Hours, Late, Late Minutes, Absence Type, Corrected By, Reason).
- **Leave Management (`/hr/leave`)**:
  - Tabbed interface: Upcoming & Current, Past & Completed, Requests.
  - Record leave modal: records planned absence on behalf of employees with start date, end date, leave type (`approved_leave`, `unapproved_absence`, `off_duty`), and reason.
  - Decision workflow: Approve or Reject pending requests with mandatory reason codes.
  - Staffing impact: Approved leave automatically excludes the person from expected roster counts on manager/owner dashboards and lateness metrics.
- **Weekly Rota Grid (`/hr/rota`)**:
  - Weekly grid matrix mapping all employees across all 7 weekdays.
  - Shift cell editor: configure start/end times or mark as scheduled day off ("Off Duty") with effective-from date.
  - Copy Last Week: one-click rollover applying current shifts with a new effective-from date.
  - Live preview badge of expected personnel today.
- **Staff Operational Performance (`/hr/performance`)**:
  - Read-only service metrics for service staff (completed services, measured minutes, average duration) strictly using `measured` chair times from tablet station timers (paper/override forms excluded).
  - Attendance metrics for all personnel (days present, total hours worked, unapproved absences).
  - Absolute zero prices, zero UGX, zero revenue, and zero customer data.
- **People & Access Audit Ledger (`/hr/audit`)**:
  - Read-only ledger restricted strictly to `people` and `access` categories.
  - Category, actor, and text search filters.
  - View Diff modal: inspects before and after JSON state payloads for security auditing.
- **Automated Verification**:
  - `npm run check:architecture`: Clean (0 violations).
  - `npm run build`: All 56 pages compiled and static/dynamic generated cleanly.
  - `npm test`: 11/11 unit tests passing.
  - Playwright visual tests: Captured desktop and 1024px tablet screenshots for Attendance, Leave, Rota, Performance, and Audit.
  - Privacy scan: 0 forbidden terms (`UGX`, `revenue`, `payment`, `receipt`, `total_final`) across all HR Phase 2 views.

## 7. Receipt Reprint Phase 1 Review (2026-11-04)
- **Implementation**: Centralized all digital receipt printing on the shared 80mm receipt document and hidden print frame. Reception Visits, checkout, customer history, manager visits, and post-payment confirmation now use the same receipt path. Duplicate prints are marked and audited through a database RPC; viewing a receipt no longer mutates payment rows.
- **Receipt contents**: Uses the saved receipt snapshot, first name only, payment methods and references, original time and reprint time, and configured salon contact/footer settings. Invented contact details and internal text have been removed. Owner Settings now exposes receipt configuration.
- **Data migration status**: The configured remote Supabase project now exposes the `receipt` table (read-only REST check succeeded); the migration was not applied by this session. The logged-in Visits page and duplicate receipt preview now render against the remote data. No receipt PDF artifact was generated.
- **Automated checks**: `npm run check:architecture`, `npm run check:loading`, `npx tsc --noEmit`, `npm run test` (28 tests), and `npm run build` (65 routes) passed. `npx playwright test` ran four existing broad UI checks and all four timed out on brittle selectors/element lookup; the captured DOM snapshots show the expected page content. `pgTAP` was not run because the migration is unapplied and the Supabase CLI/PostgreSQL client is unavailable in this environment.
- **Review server**: Development app is available at `http://localhost:3000`; `/api/health` returned HTTP 200 with the database connected. After a production build rewrote `.next`, the old dev process served a stale chunk and left the page in a loading state; restarting the dev server fixed it. Visits and the duplicate receipt preview were confirmed rendering in Edge.
- **Scope**: Phase 2 request-manager cancellation/refund and visit/payment integrity changes have not started. No commit or push was made pending review.

## HR and Attendance Improvements (Phase 1, 2026-11-05)
- `npm run check:architecture`: passed.
- `npm run check:loading`: passed (62 routes).
- `npx tsc --noEmit`: passed.
- `npm run test`: 27/27 passed, including the attendance snapshot test and live owner repository test.
- `npm run build`: passed; 65 routes generated.
- `npm run check:tokens`: passed after removing the stray all-caps utility from the Reception status label.
- `npx playwright test`: 2 passed, 2 failed. Queue screen background assertion received transparent instead of expected near-black; multi-role auth encountered an internal server error/404 for a demo account.
- `check:data` is not defined in `package.json`. pgTAP could not be run from this workspace because `supabase` CLI and `psql` are unavailable; the SQL test now enables pgTAP in the `extensions` schema before calling its test functions.
- Migration `20261105000002_hr_presence_audit.sql` remains unapplied remotely, so the app's shared presence view and HR audit filter require that migration before live database verification.
- Desktop and 390px screenshots were not retained: the available browser session was signed out, and HR routes correctly reject unauthenticated access. I did not enter or create credentials for visual review.
- The production app is available at `http://localhost:3000` for review. No commit or push was made; Phase 2 and later are untouched.

## HR Skills and Exports Phase 2 (2026-11-05)
- `npm run check:architecture`: passed.
- `npm run check:loading`: passed (62 routes).
- `npm run check:tokens`: passed (338 files, no forbidden tokens).
- `npx tsc --noEmit`: passed.
- `npm test`: 27/27 passed. Includes the existing live remote owner-summary integration test.
- `npm run build`: passed; 65 routes generated. It passed again after the initial TypeScript issue was fixed.
- `npx playwright test`: 0/4 passed in the current run. Login wordmark locator did not match the page, queue and kiosk checks timed out, and the multi-role auth test timed out. The server health endpoint still returns healthy and `/login` returns HTTP 200; these are existing broad UI checks, not Phase 2 HR-page interaction checks.
- Installed the pinned Supabase CLI as a dev dependency (`supabase@3.0.0`), initialized `supabase/config.toml`, and added `npm run check:data` (`supabase test db`). Telemetry was disabled for CLI runs.
- `npm run check:data`: attempted, but pgTAP could not connect to local Postgres at `127.0.0.1:54322`. The CLI reports Docker must be running; Docker is not installed in this environment. `supabase/tests/hr_skills_exports.sql` is ready for a local test stack.
- Desktop and 390px HR Staff screenshots were not captured; the current Playwright suite lacks HR route coverage, and no browser-authenticated screenshot was obtained in this run.
- `20261106000001_hr_skills_exports.sql` remains local and unapplied. Phase 1 migration `20261105000002_hr_presence_audit.sql` also remains unapplied, so live skill RPC/export audit behavior is pending database review and application.
- npm reported 15 dependency audit advisories after CLI installation (9 moderate, 3 high, 3 critical); no automatic dependency upgrades were applied.

## HR Attendance and Leave Policy Phase 3 (2026-11-05)
- `npx tsc --noEmit`: passed.
- `npm run check:architecture`: passed.
- `npm run check:loading`: passed for all 62 routes.
- `npm run check:tokens`: passed (338 files scanned).
- `npm run build`: passed; 65 routes generated.
- `npm test`: could not start. Vitest/esbuild failed to spawn its child process with Windows `EPERM`, including on a standalone retry.
- `npm run check:data`: attempted; Supabase CLI failed before database startup because it could not write its telemetry temp file under `C:\Users\PC\.supabase` (outside this workspace's write access). In Phase 2, Docker and local Postgres were also unavailable. New pgTAP coverage is in `supabase/tests/hr_attendance_leave_policy.sql`.
- `npx playwright test`: not run for this phase. The available browser is unauthenticated at `/login`; HR routes require an authenticated HR user. Desktop and 390px screenshots were not retained.
- Migration `20261106000002_hr_attendance_leave_policy.sql` remains local and unapplied. Live metrics, policy writes, and leave-balance accuracy require applying the reviewed migrations in order to a local or approved database and running pgTAP.
- The review app is intended to remain available at `http://localhost:3000`; restart is needed after the production build refreshed `.next`. No commit or push was made.

## Staff Leave Requests and In-App Notifications Phase 4 (2026-11-05)
- `npx tsc --noEmit`: passed.
- `npm run check:architecture`: passed.
- `npm run check:loading`: passed for all 63 routes.
- `npm run check:tokens`: passed (348 files scanned).
- `npm run build`: passed; 66 routes generated.
- Unit and browser tests were not run for this phase. Database pgTAP cannot run here because the Supabase CLI cannot write its telemetry file outside workspace permissions; local Docker/Postgres is also unavailable.
- Migration `20261106000003_staff_leave_notifications.sql` remains local and unapplied. Staff leave writes, database validation, HR/staff notifications, RLS, and realtime behavior have not been live-verified. Apply migrations 1–3 in order to an approved database only after review.
- Rejected-request notices direct staff to contact HR. No free-text leave decision reason or medical detail is collected or stored.
- Review server restarted at `http://localhost:3000`; `/api/health` returned HTTP 200 with database connected. The deployment remains in demo mode. No commit or push was made.
- Follow-up schema fix: the Phase 3 policy RPCs and HR audit writes expect `audit_log.organization_id` and `audit_log.location_id`, which were missing from the initial table. Migration `20261106000004_audit_log_scope_columns.sql` adds both columns and fills them on future inserts; it preserves existing append-only audit rows. It was applied successfully in Supabase SQL Editor after removing the audit-row backfill that the append-only trigger correctly rejected.
- After this follow-up, the HR Leave page was refreshed and the missing-column alert cleared. The app remains in demo mode. Migration status for versions 1–3 was not rechecked; pgTAP and live staff-notification behavior remain unverified.
- `npm run build` passed (66 routes), `npx tsc --noEmit` passed, and `/api/health` returned HTTP 200 with database connected. No commit or push was made.

## Shared Staff Performance Phase 5 (2026-11-05)
- `npx tsc --noEmit`: passed.
- `npm run check:architecture`: passed.
- `npm run check:loading`: passed (63 routes).
- `npm run check:tokens`: passed (351 files scanned).
- `npm run build`: passed; 66 routes generated, including `/hr/performance` and `/owner/staff`.
- `npm test`: could not start because Vitest/esbuild received Windows `spawn EPERM` while starting its service.
- `npm run check:data`: the first attempt was blocked because Supabase CLI tried to write telemetry under `C:\Users\PC\.supabase`; with telemetry disabled, the command reached the local Postgres check and failed to connect at `127.0.0.1:54322` (local Supabase/Docker is not running). New coverage is in `supabase/tests/hr_staff_performance.sql`.
- No Phase 5 browser interaction test was run; the available Playwright suite has no HR Performance test and the current browser session is not authenticated for this route.
- Migration `20261106000005_hr_staff_performance.sql` remains local. The SQL editor was not used to apply it because remote migration history 1–3 and the prerequisite attendance/leave migrations have not been verified. This keeps the production database unchanged pending review.
- `/api/health` returned HTTP 200 with `database: connected`; `/hr/performance` returned HTTP 200. The app remains in demo mode. No commit or push was made.

## Kiosk Reception Handoff Phase 2 (2026-11-07)
- `npx tsc --noEmit`: passed.
- `npx tsc --noEmit`, `npm run check:architecture`, `npm run check:loading`, and `npm run build`: passed; the build generated all 68 routes.
- `npm test`: passed (9 files, 30 tests).
- Playwright read-only checks: passed (login, queue display, unpaired kiosk screen, and no-ticket-before-pairing; 4 passed, 1 paired-order test skipped because no test pairing code was configured). The old design-system selectors were updated to match the production queue container and the required kiosk pairing gate.
- `npm run check:data`: blocked because local Supabase/Postgres is not running (`127.0.0.1:54322` connection refused; Docker is unavailable). The live project does not have pgTAP installed, so the pgTAP file was not run there. Read-only production assertions confirmed claim fields and all six RPCs exist, `service_role` can execute payment confirmation, and `anon`/`authenticated` cannot.
- Migration `20261107000001_kiosk_reception_handoff.sql` was applied to production with the Supabase CLI. It adds claim/transaction RPCs, serializes payment retries by order, returns original/current line prices for review, and expires unpaid kiosk drafts at day close.
- Full two-browser payment, receipt-print, queue/staff propagation, claim-race, expiry, and audit flows were not exercised. Running them against production would create permanent payment/audit/customer data; a disposable test project or explicit test dataset is needed. No payment or customer test rows were written.
- The local dev server is running at `http://localhost:3000` with `demoMode: false`; `/api/health` returned HTTP 200 and `database: connected`. Phase-specific handoff screenshots could not be captured because no paired test device or authenticated receptionist review session was available. No commit or push was made.

## pgTAP enablement and kiosk submission check (2026-11-07)
- Added `supabase/migrations/20261107000002_enable_pgtap.sql` to enable `pgtap` in the `extensions` schema; applied it to the configured remote Supabase project successfully.
- `supabase/tests/kiosk_reception_handoff.sql` passed when executed directly against the remote database with `supabase db query --remote ... --file ...` (8 planned assertions, transaction rolled back).
- `supabase test db --remote ...` could not start because its container runner requires Docker or Podman, neither of which is installed. The SQL test itself did run successfully through the database query command.
- Manager device setup and pairing succeeded for the temporary `QA Kiosk Test 2026-11-07` reception tablet. The kiosk displayed the catalog and accepted the synthetic order details, but its submission was correctly blocked with “We are not taking orders yet.” The Manager → Day page shows 2026-11-07 is not open and 2026-11-06 remains open overnight. No kiosk draft, payment, or customer record was created. The temporary QA tablet remains authorized and paired for a retry after the business day is reconciled and opened.
- Retry after the manager closed the stale day and opened 2026-11-07: the kiosk accepted one `Standard` hair cut order and returned order code `K01` for UGX 10,000. It is still unpaid; no payment was submitted and the kiosk confirms the queue position starts after payment. The synthetic name was `Kiosk QA`. The keypad automation mis-entered the test phone number, so this order should be treated as a disposable QA draft and removed/allowed to expire before any desk payment. The paired QA tablet remains authorized for review.



## Phase 1 Kiosk Reliability and Day Status (2026-11-07)

- `npm run check:architecture`: passed.
- `npm run check:loading`: passed (all 67 routes); added loading boundaries for Reception and Manager Kiosk orders.
- `npm run check:audit`: passed (69 actions checked). `node scripts/check-audit.mjs --self-test`: both deliberate missing-action and conflicting-category cases were rejected as expected.
- Browser-dialog scan (`alert(`, `confirm(`, `prompt(`): no native calls remain in `src`; `npm run lint`: passed.
- `npx tsc --noEmit`: passed. `npm run build`: passed; 70 routes generated, including the two kiosk-order pages.
- `npm test`: passed (9 files, 30 tests).
- Playwright: 4 read-only kiosk/design checks passed on the final local production build. An earlier full-suite attempt failed because the previous port-3000 Node process was unresponsive; staff leave mutation and paired-device ordering tests were not rerun to avoid persistent production records. The paired kiosk test had no configured pairing code.
- `npm run check:data`: cannot run locally because Supabase/Postgres is not running at `127.0.0.1:54322` (Docker unavailable). The updated `supabase/tests/kiosk_reception_handoff.sql` was executed directly against production in a transaction ending in `ROLLBACK`; the final planned assertion returned `ok 10`.
- Applied targeted migrations `20261107000003_kiosk_audit_registry.sql` and `20261107000004_kiosk_business_day_status.sql` to production. Read-only verification confirms six kiosk actions and both RPCs. The remote migration ledger is blank for the already-installed project migrations; `db query --file` applies SQL but does not populate that ledger.
- The current production business day (`2026-11-07`) is open. The synthetic K01 order is now `expired` (past the 20-minute expiry) and was left untouched. No live claim/payment was attempted. A closed/open transition was not forced against the operating production day.
- Review screenshots: [tablet pairing gate](../artifacts/phase1-review/desk-pairing-gate.png) and [queue display](../artifacts/phase1-review/queue-display.png). They show current read-only screens; they do not replace the requested authenticated K01 claim or closed-day transition screenshots, which need a fresh test order and safe test-day/device session.
- `npm run check:tokens` reports five existing class violations in `manager-staff.view.tsx` and `credential-slip.view.tsx`; these were not changed because they are unrelated to Phase 1.
- No commit or push was made. The local server was running at `http://localhost:3000` during Phase 1.

## Attendance Workspace Gate (2026-11-07)

- `npm run lint`: passed.
- `npx tsc --noEmit`: passed.
- `npm run check:architecture`: passed.
- `npm run check:loading`: passed for all 68 page routes.
- `npm test`: passed (9 files, 30 tests).
- `npm run build` with `NEXT_DIST_DIR=.next-phase2-review`: passed; 73 App Router routes generated.
- Migration `20261107000005_attendance_workspace_gate.sql` was applied to the linked production project. The pgTAP test ran against production in a transaction ending in `ROLLBACK`; final planned assertion was `ok 5` and no test attendance/user records were retained.
- `/api/health` on the Phase 2 review server returned healthy with the database connected. The updated review build is available on port 3001; the existing listener on port 3000 was left untouched.
- Read-only manager Playwright login did not reach either the workspace or gate route before the timeout, so desktop/mobile screenshots were not produced. No attendance was changed. The browser test is available at `e2e/attendance-gate-live.spec.ts` and requires credentials that can sign in successfully.
- No commit or push was made. The phase is awaiting authenticated UI review and role coverage; do not treat the gate as fully verified for all four roles yet.

## Queue FIFO and service call lifecycle (Phase 1, 2026-12-04)

- Local Docker only: `npx supabase migration up` applied migrations `20261204000001_queue_fifo_call_step.sql`, `20261204000002_queue_fifo_completion.sql`, and `20261204000003_queue_fifo_access_and_confirm.sql`. No staging or production migration was run.
- `npm run check:data`: passed on the local Supabase endpoint (`127.0.0.1:15422`), 10 SQL test files and 71 pgTAP assertions, including `supabase/tests/queue_fifo_call_flow.sql`.
- `npm run check:architecture`: passed. `npx tsc --noEmit`: passed after moving view-only type imports out of Next.js server-action modules. `npm test`: 45 passed, 1 remote-only integration test skipped.
- Local route smoke check: `/desk`, `/display/queue`, and `/login` each returned HTTP 200. The Next.js dev server used local Supabase environment values and was stopped after measurement.
- `npm run perf:check`: passed on the optimized local production build, 20 samples per journey/profile. First-visual p50/p95 in ms: Uganda 4G—kiosk 760/2192, queue display 796/1108, sign-in 604/908; slow-3G—kiosk 2280/2488, queue display 2424/2512, sign-in 2160/2336. Content p95 in ms: 4G—kiosk 265, queue 299, sign-in 2750; slow-3G—kiosk 240, queue 260, sign-in 8845. JavaScript transfer was 202–256 KB. The sign-in content delay under slow-3G remains a follow-up performance concern despite the configured budgets passing. Full optimized results: `artifacts/performance/phase1-queue-local-production.json`.
- A separate `next dev` diagnostic run failed its kiosk content p95 budget and transferred 0.92–1.10 MB of JavaScript; it is not the release baseline. Details are retained in `artifacts/performance/phase1-queue-local.json`.
- Safety note: an earlier, pre-fix invocation of `npm test` reached an existing remote-read integration test while `.env.local` pointed at production. It issued one read-only dashboard summary query and made no writes; no records or query results were printed. The test is now skipped unless `SALON_REMOTE_READ_TESTS=1`, and Vitest no longer auto-loads `.env.local`.
- Phase 1 is ready for review. Do not deploy these migrations until the review gate is complete. No commit or push was made.

## Attendance status navigation follow-up (2026-11-07)

- Moved `AttendanceProvider` to the persistent root layout so its resolved status survives client-side navigation between workspace pages. It rechecks after login/PIN routes and on a fresh app load; successful gate clock-in refreshes the shared state before returning to the workspace.
- `npm run lint`, `npx tsc --noEmit`, `npm test` (30/30), architecture/loading checks, and the optimized build passed after this fix.
- The updated production build is running at `http://localhost:3001`; `/api/health` reports healthy with the database connected. No database or attendance records were changed for this fix.

## Public queue display redesign (Phase 2, 2026-12-04)

- Local Docker only: migrations `20261204000004`–`20261204000007` applied. All 11 local pgTAP files passed (76 assertions) by direct `psql` inside the local Supabase DB container after `npm run check:data` failed with a Supabase CLI connection-terminated error. No hosted database was migrated or used for those writes.
- `npm run check:architecture`, `npx tsc --noEmit --pretty false`, and `npx vitest run` passed; Vitest: 47 passed, 1 skipped.
- Browser viewport run on the controller-split local build, before the later shared system-font change, passed at 1366×768, 1920×1080 and 3840×2160: no page overflow, hydration errors, or visible phone-number text. It exercised the local closed state at the first two sizes and the active board at 4K. Screenshots are in `artifacts/phase2-review/`; the final font change still needs browser review.
- After the final queue refresh/clock changes, 20-run local desktop `perf:check` passed: first visual p50/p95 132/852 ms, content 43/80 ms, JS transfer 212,161 bytes. Raw output: `artifacts/performance/phase2-queue-local-production.json`.
- The matching 20-run Uganda 4G check passed the configured content budget: first visual p50/p95 2,240/4,040 ms, content 288/625 ms, JS transfer 212,161 bytes. Phase 1 queue first visual was 796/1,108 ms under the same profile. The 4G first-visual tail remains materially slower and is an open performance issue; do not call the Phase 2 performance gate complete.
- On local Docker Realtime, 20 data-free signal deliveries measured p50/p95 5/9 ms. A 10-event browser follow-up test received all 10 invalidations; event-to-first-refresh-request p50/p95 was 68/919 ms, with 500 ms target missed at p95. This records request-start latency, not the time until the refreshed board pixels are painted.
- The webfont removal was built and TypeScript/architecture/unit checks passed. During the follow-up, Docker’s `dockerDesktopLinuxEngine` pipe became unavailable. A subsequent benchmark server therefore loaded `.env.local` instead of confirmed local Docker settings and was stopped immediately; that run was invalidated and its artifact removed. The only route visits during it made read-only public queue queries; no app mutations or migrations occurred. **Do not use those results as staging/production verification.**
- Follow-up remains: reduce the 4G first-visual tail and browser refresh-request p95 to the 500 ms target, then measure event-to-visible-board completion with an active called ticket. The viewport run used the local closed-day state. Manager settings UI is Phase 3. No commit or push was made.
- Follow-up after the Windows upgrade used local Docker credentials guarded to localhost, rebuilt the production app, and started it at `http://localhost:3100`. The current 20-run Chrome 4G check (`artifacts/performance/phase2-queue-final-check.json`) measured first visual p50/p75/p95 2,208/2,472/2,852 ms, LCP 2,308/2,668/2,880 ms, content 301/447 ms, and JavaScript transfer 206,354 bytes. The queue LCP p75 gate (2,500 ms) failed by 168 ms; content p95 (2,000 ms) passed. Chrome recorded p95 maximum long task 830 ms. No Supabase request or Server Action was observed in the measured window.
- Added server-side role layouts so the attendance provider is included under `/owner`, `/manager`, `/hr`, `/reception`, `/staff`, and `/attendance-gate`, not the global layout. Architecture, TypeScript, Vitest (47 passed, 1 skipped), and production build passed. The Next route report remains `/display/queue` 180 KB first-load JS and 103 KB shared JS. The 4G LCP miss and the 500 ms realtime browser-refresh target remain open; no commit or push was made.
- On 2026-12-05, fixed the queue board's ambiguous stylist relationship by naming the assigned-staff foreign key. Added SSR queue data through the existing controllers, split server markup from client realtime/pairing/clock controls, and added an SSR snapshot regression test. Full Vitest passed (48 passed, 1 skipped), architecture/type/lint checks passed, and the optimized build succeeded (queue first-load JS 183 KB).
- Final `npm run perf:check` against local Docker on Chrome with the Uganda 4G profile, 4× CPU slowdown, and 20 cold loads **failed**: queue-ready content p50/p75/p95 5,135/7,969/10,528 ms; LCP p50/p75/p95 9,224/10,408/12,536 ms. The 2,000 ms content p95 and 2,500 ms LCP p75 budgets remain open. Long-task p95 was 8,765 ms total and 4,472 ms max, indicating main-thread work under this profile. Raw artifact: `artifacts/performance/phase2-queue-ssr-split-final.json`.
- Local-only health check returned HTTP 200 for `/api/health` and `/display/queue`; the server-rendered board had `data-board-ready="true"`. Local app left running at `http://localhost:3100`. No staging/production DB was contacted, and no commit or push was made.

## QA runner safety repair (2026-12-06)

- Removed the legacy A-to-Z report generator because it embedded staff identities/PINs and marked unexecuted business scenarios as passing.
- `qa:run` is now a read-only public kiosk/queue smoke check. It requires explicit `APP_ENV`, `TESTDAY_BASE_URL`, `TESTDAY_SUPABASE_URL`, and `TESTDAY_ALLOWED_SUPABASE_REF` values; it refuses production and requires the app's uncached `/api/testday/target` attestation to match before opening a browser.
- The staging project ref is allowlisted in code. Local runs require both the app and local Supabase to use loopback hosts. No `.env.local` file is loaded by the QA runner.
- Regression coverage: `npm run check:qa-safety`.
- The Vercel staging URL and database environment were not exercised during this repair. Do not treat this smoke check as a full test-day or ACID run.
- The older login, screenshot, demo-auth seed, and owner-account CLI helpers are disabled; they embedded account fixtures or lacked a verified target. The account-management package aliases now fail closed instead of performing direct auth-admin writes.
- All legacy scripts that read `.env.local` or use the service-role key have been retired, including direct database seed/reset, debug mutation, catalogue import, and PII-reporting helpers. `npm run check:qa-safety` asserts each retired entry point stops before credentials or a database client can be loaded. The only retained direct database seed is `perf:seed`, which requires an explicit localhost scratch-database URL and confirmations.
- Removed prefilled customer phone data from the reception form and staff names/phone numbers from an unused HR sample view; the sample view now directs users to the authenticated Staff Directory. Regression coverage is in `scripts/legacy-database-safety.test.mjs`.
- Replaced static owner/manager/receptionist names and mobile-number samples in page fallbacks, printable forms, bootstrap/demo fixtures, and traceability documents with role labels or synthetic identifiers. The seed migration source change affects fresh initialization only; it was not applied to staging or production, and it does not update existing records.
- The user reports the dedicated staging Supabase project is resumed and healthy (2026-12-06). This is user-provided dashboard evidence, not app connection or migration verification. No hosted writes were made.
- Historical credentials may remain in Git commit history. Any previously used fixture credentials should be treated as exposed and rotated through the app; this work did not modify hosted accounts or rewrite repository history.

## Queue migration privilege hardening (2026-12-07)

- Read-only `npx --yes supabase@3.5.0 db diff --from remote --to migrations --schema public` completed against `mzuri-staging` (`afruqwkujvweojbuqjeq`). The generated diff reflected the seven queue migrations plus the new privilege-hardening migration. The generated grant list assigns changed functions to `postgres` and `service_role`; API-role execution of the kiosk-order trigger helper is revoked by the new migration.
- `npx --yes supabase@3.5.0 db push --dry-run --remote` listed migrations `20261204000001` through `20261204000007` and `20261207000001`.
- Staging database backup files were verified non-empty: `schema.sql` 288,694 bytes, `data.sql` 67,284 bytes, and `roles.sql` 358 bytes. `pg_dump` warned that circular foreign keys on `customer` may require disabling triggers during restore. Auth users and Storage object files are not included.
- The local migration `20261207000001_revoke_kiosk_order_trigger_execute.sql` was applied to local Docker. `npx --yes supabase@3.5.0 test db supabase/tests/queue_fifo_call_flow.sql` passed all 14 assertions, including the new API-role privilege assertion.
- On the user's `APPLY TO STAGING` instruction, `npx --yes supabase@3.5.0 db push --remote=afruqwkujvweojbuqjeq --yes` completed successfully and applied the reviewed eight migrations to the dedicated `mzuri-staging` project (`afruqwkujvweojbuqjeq`). No salon production database was targeted.
- A subsequent read-only `supabase migration list --remote=afruqwkujvweojbuqjeq` confirmed all eight migration timestamps (`20261204000001`–`20261204000007`, `20261207000001`) match local; no migration-history drift was reported.
- Remote pgTAP was attempted after explicit user authorization with `--yes`, but both files stopped before executing assertions: `cli_login_postgres` lacks `USAGE` on schema `extensions` (`permission denied for schema extensions`). No subtests ran. Do not add a staging grant or otherwise change privileges just to satisfy the test runner; determine a safe privileged test path first.
- PR #1 targets `staging` and has 3 commits. For head `22d89318a84a050439e32fadf532e928b9158494`, the `pull_request` Quality checks run passed all steps including `npm run build` and the kiosk performance check. A concurrent `push` Quality checks run failed at `npm run build`; GitHub's public check annotation only reports exit code 1, and downloading job logs requires repository admin access. The Vercel commit status is also `failure`. The PR was not merged because the release checks are not all green.

## Supabase server cookie callback type fix (2026-12-07)

- Imported `SetAllCookies` from the locked `@supabase/ssr` 0.5.2 package and added a type-only parameter annotation in `src/shared/lib/supabase-server.ts`. Locked `@supabase/supabase-js` is 2.117.2; CI uses Node 22. No behavior or package versions changed.
- `npx tsc --noEmit`: passed. `npm run lint`, architecture, loading, audit, and token checks: passed. `npm test`: 57 passed, 1 skipped (existing skip).
- `npm run build`: passed (73 routes) with Supabase URL/keys overridden to localhost placeholders and an isolated output directory. The first sandbox attempt could not create the build output directory; rerun succeeded with the required filesystem permission. Next.js added an include entry to `tsconfig.json`; that generated edit was removed.
- The user's Vercel build-log screenshots confirm the `cookiesToSet` implicit-`any` error at `src/shared/lib/supabase-server.ts:16`, which this local annotation addresses.
- The type-fix commit needs fresh GitHub/Vercel checks after it is pushed. Do not merge until the new PR checks and Vercel deployment are green. Hosted pgTAP remains blocked because the CLI login role cannot access schema `extensions`; no privilege change was made.
- No production database changes, commits, pushes, or merges were made.

## Kiosk payment prefix fix (2026-12-09)

- Root cause confirmed from the deployed Check-in flow and migration source: when an active kiosk order is paid, the server calls `confirm_reception_kiosk_order`; that RPC requested ticket prefix `A`. Migration `20261204000001_queue_fifo_call_step.sql` changed the allocator to reject `A` and accept `M`, `W`, `K`, or `P`, with `K` reserved for kiosk tickets. This explains why normal visits could work while kiosk payment confirmation failed.
- Added forward-only migration `20261209000001_kiosk_ticket_prefix.sql` to use `K` for kiosk-confirmed tickets and retain service-role-only RPC access. Added an assertion to `supabase/tests/kiosk_reception_handoff.sql`.
- On 2026-12-10, the user ran a remote dry run from the repository; the target was `mzuri-staging` (`afruqwkujvweojbuqjeq`) and only `20261209000001_kiosk_ticket_prefix.sql` was listed. The user then applied the migration and `npx supabase migration list --remote=afruqwkujvweojbuqjeq` showed local and remote versions matching through `20261209000001`.
- No production project was targeted. No payment, customer, account, or other business data was created or changed. The database regression test and full checks were not run, and the live payment/receipt flow was not exercised. No commit, push, or application deployment was made.
