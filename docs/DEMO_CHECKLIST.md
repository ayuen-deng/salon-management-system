# Live Demo Pre-Flight & Execution Checklist

## 1. 24 Hours Before Demo

- [ ] Verify the explicitly selected local Docker or dedicated staging target; never point demo checks at production.
- [ ] Run `npm run check:architecture` (Ensure 0 architectural violations).
- [ ] Run `npm test` and confirm the current test suite passes.
- [ ] Run `npm run build` only with the verified local or staging environment selected; never allow build-time reads to target production.
- [ ] Do not use the retired `latency:check` helper; it previously loaded ambient database configuration.
- Use a one-time test credential from an approved local-only secret source; never store or print credentials in documentation.
- [ ] Review `docs/WHAT_NOT_TO_CLAIM.md` so no false promises on automated integrations are made.

## 2. 30 Minutes Before Demo

- [ ] Place laptop on salon counter with dual screens or tablet ready.
- [ ] Use the dedicated staging deployment and synthetic records entered through the app UI. Legacy direct-database demo/reset scripts are disabled.
- [ ] Have phone ready with Safari/Chrome logged into `/owner`.
- [ ] Have tablet ready at `/reception#tablet`.
- [ ] Have TV/Monitor ready at `/tv`.
- [ ] Preload printed sample paper forms from `/print` on the desk to demonstrate the outage safety net.
- [ ] Have MoMo statement sample (`demo/momo-statement.csv`) and catalogue CSV (`demo/catalogue-template.csv`) accessible on laptop.

## 3. During the Demo (Presenting to Owner)

- [ ] Hand owner phone to Owner; let him view his monitor first.
- [ ] Walk through Customer A check-in on counter; point to instant update on his phone and counter tablet.
- [ ] Show multi-service handoff from Staff A (Wash) to Staff B (Braiding).
- [ ] Demonstrate walkout exception and why tracking reasons prevents customer churn.
- [ ] Demonstrate manager discount approval over Receptionist's limit.
- [ ] Demonstrate Day Close with physical cash entry and show the "Undo Day Close" safeguard.
- [ ] Highlight the honest Integration Status Panel.

## 4. Immediately After Demo

- [ ] Do not bulk-delete staging data after the demo. Remove only synthetic records through supported application workflows, with manager approval.
- [ ] Rotate temporary demo credentials through the authenticated account-management workflow.
- [ ] Note down Owner's answers to the questions in `docs/OWNER_DECISIONS.md`.
