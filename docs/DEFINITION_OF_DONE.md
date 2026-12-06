# Definition of Done for every change

Apply this checklist to every fix and feature in the Mzuri Unisex Salon system.

1. **Correct:** Implement against `docs/CHANGES_AFTER_PDF.md` and the traceability map. Add a regression test for the defect or feature.
2. **Feels instant:** Show visible pending feedback within 100 ms. Render the page shell and loading placeholders immediately. Keep prior list data during refreshes. Resolve identity once per request through request-scoped `cache()`. Avoid client-side waterfalls; run independent requests in parallel. Use one RPC for hot-path transactions. Select only needed columns, paginate, and aggregate in PostgreSQL. Add indexes only from `EXPLAIN` or advisor evidence. Patch only affected realtime cache entries and coalesce event bursts. Keep route bundles within the measured budget; size and lazy-load images.
3. **Safe optimistic UI:** Optimistically update only reversible, non-financial actions. Never show a payment, ticket, claim, refund, approval, or business-day open/close as complete before the server confirms it.
4. **Cache rules:** Never share-cache per-user or role-protected data. Shared caching is allowed only for catalogue, categories, branding, and public assets with tagged invalidation. The service worker must never cache authenticated data.
5. **Secure:** Enable RLS on every application table. Enforce permissions and limits in the database. Validate server inputs with Zod. Keep secrets out of source and client bundles. Do not log PII or credentials.
6. **Measured:** Run `npm run perf:check` for each touched journey. Record p50 and p95 beside the applicable budgets. A change that regresses a budget is not done; investigate and fix the cause instead of weakening the budget.
7. **Documented:** Update `docs/CHANGES_AFTER_PDF.md`, `docs/PDF_TRACEABILITY.md`, and `docs/VERIFICATION.md` as applicable. List every changed file, migration, workflow, configuration item, and test.
8. **Reviewed:** Stop for the user's review at the requested phase boundary. Do not commit or push until the user explicitly confirms the reviewed result.
