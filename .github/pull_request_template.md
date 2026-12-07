## Summary

<!-- What changed and why? -->

## Definition of Done

- [ ] Correct against the spec; regression test added.
- [ ] Pending feedback appears within 100 ms; no client-side waterfall; independent reads run concurrently.
- [ ] Hot-path database work uses the intended RPC; queries are scoped, paginated, and indexed from evidence.
- [ ] Optimistic UI is limited to reversible, non-financial actions.
- [ ] Protected data is not shared-cached; realtime invalidates only affected data.
- [ ] RLS, database permissions, server-side Zod validation, and secret boundaries are preserved.
- [ ] No PII or credentials are logged; no secret appears in the client build.
- [ ] Relevant architecture, loading, audit, security, unit, database, and browser checks pass.
- [ ] `npm run perf:check` run for touched journeys; p50/p95 and budgets recorded below.
- [ ] `docs/CHANGES_AFTER_PDF.md`, `docs/PDF_TRACEABILITY.md`, and `docs/VERIFICATION.md` updated where applicable.
- [ ] Every changed file, migration, workflow, config item, and test is listed below.
- [ ] Reviewed by the project owner before merge.

## Performance evidence

| Journey/profile | Budget | Before p50/p95 | After p50/p95 |
| --- | --- | --- | --- |
|  |  |  |  |

## Files, migrations, workflows, and configuration changed

<!-- List all changed paths and the reason for each. -->

## Risks and follow-up

<!-- Include any blocked checks and required staging/production follow-up. -->
