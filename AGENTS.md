# Mzuri Unisex Salon project guidance

This repository is the Mzuri Unisex Salon management system. Preserve the MVC feature-module boundaries enforced by `npm run check:architecture`: views call controllers, controllers call models, and repositories own data access. Do not add payroll, bank details, tips, loyalty, inventory, expenses, notes, timers, offline outbox, SMS, WhatsApp, native apps, customer accounts, online booking, or real payment integrations without an explicit product change request.

## Release and data safety

- Use local Docker or the dedicated staging project for tests. Never seed, clean, or test with production data.
- Schema changes belong in reviewed, forward-only, backward-compatible migrations. Use `CREATE INDEX CONCURRENTLY` for production index builds and do not execute those migrations inside a transaction.
- Never expose service-role/secret keys, database passwords, PINs, tokens, customer phone numbers, or other personal data in source, browser code, logs, or chat.
- Do not commit or push without the user's explicit review and confirmation.
- Do not weaken RLS, append-only audit protections, idempotency, or authorization checks to make a check pass.

## Definition of Done for every change

Follow [docs/DEFINITION_OF_DONE.md](docs/DEFINITION_OF_DONE.md) for every bug fix and feature. A change is not complete until correctness, security, performance, tests, documentation, and review requirements in that document are addressed. During release work, follow [docs/RELEASE_RUNBOOK.md](docs/RELEASE_RUNBOOK.md) and stop at each stated review gate.
