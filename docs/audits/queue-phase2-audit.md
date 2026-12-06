# Phase 2 audit: public queue display and announcements

Date: 2026-12-04
Scope: `/display/queue` redesign, public live refresh, and browser voice announcements from the product brief.

## Existing behavior

- `src/app/display/queue/page.tsx` renders a public route with no device identity or pairing gate.
- `src/modules/queue/views/queue-display.view.tsx` renders a dark three-column board. It shows Mzuri/Mbarara, an update timestamp, active tickets, up to six next tickets, and up to eight waiting tickets. It has no clock/date, sound status, called-ticket hero, voice controls, or responsive queue-specific layouts; its `md:grid-cols-3` layout can stack at smaller viewports.
- `src/modules/visits/models/visit.repository.ts` reads only ticket code, service-line state, stylist display name, service name, and queue ordering for the board. It does not select customer name or phone. Called tickets currently share `nextUp` with ready tickets; there is no dedicated called collection. Being-served cards use the stylist display name.
- `getQueueDisplayBoardAction` delegates directly to the repository. The display fetches board and business-day status in parallel.
- `useSalonLiveRefresh` only consumes the in-browser `salon:data-changed` event. `/display/queue` is outside `AppShellClient`, the only consumer of the authenticated `salon:changes` channel, so cross-device queue changes do not currently refresh this route. The public `salon:kiosk-day-status` channel only signals business-day changes.
- The database has a `device` table with `queue_screen` kind and tokens, and manager device pairing actions. The public queue route does not validate or resolve a paired device. There is no queue-display preference/settings model or announcement implementation (`speechSynthesis`, Web Audio, or audio assets) in the current source.
- `supabase/migrations/20261109000002_public_kiosk_business_day_signal.sql` already demonstrates a safe public Realtime pattern: publish a data-free invalidation event from a database trigger, separate from authenticated table-change broadcasts.

## Gaps against Phase 2 brief

1. Replace the three-column visual hierarchy with a called-ticket hero that supports multiple simultaneous calls, a being-served panel, three-item up-next, compact waiting list, salon identity/clock/sound indicator, and instruction footer.
2. Keep customer PII off the board; the current board query already avoids customer fields and this must remain true.
3. Add a public, payload-free queue invalidation signal so independent paired/public display tabs can refresh on queue writes without receiving visit rows or staff-only invalidations.
4. Add local browser speech/chime behavior and visible sound-unavailable/gesture states. Speech must be off by default, sequential, and resilient to unsupported or suspended browser audio.
5. Do not claim “paired screen only” based on current behavior: the route has no pairing check and no settings record. The Phase 3 device/settings integration must supply that trust boundary before automatic speech can be enabled for paired screens. Phase 2 should keep audio off by default and must not treat browser-local preference as proof of pairing.
6. Verify rendering at 1080p, 4K, and 1366x768; measure cross-device call-to-board latency against the 500 ms target.

## Safety and performance notes

- The public event must contain only an invalidation marker/event name; never publish customer, ticket, stylist, service, or payment data.
- Preserve server-side board reads and current minimal field selection. Keep display speech disabled until the paired-device boundary is verifiable.
- Phase 1 has a local optimized-build performance baseline in `artifacts/performance/phase1-queue-local-production.json`; Phase 2 must record a fresh `perf:check` result after implementation.
- No production database or Vercel project was accessed for this audit.
