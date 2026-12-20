# Likeminded

## Control Owner

| Surface | Owner |
| --- | --- |
| Global instruction control | `/Users/gurusharan/.codex/AGENTS.md` |
| ChatGPT voice conversations only | [`voice.md`](voice.md) — not project, team, service, or contributor policy |

This README describes repo state and runnable surfaces only.

Likeminded is an AI-native iOS/macOS app for AI-guided self-discovery, meaningful community placement, and deep compatibility matching.

This repository is moving from prototype to a TestFlight MVP for the placement loop: Sign in with Apple → voice profile → persisted profile and circle placement → profile review → placement action → tester feedback.

## Session entry

```sh
npm run goal:next
```

Run `first_command` from that output. Routing owner: `AGENTS.md`. Commands: `docs/workflows/validation.md`.

## Structure

- `apps/ios-macos` - SwiftUI iOS/macOS apps with Sign in with Apple gate and MVP tabs: Meet, Circles, Communities, Profile (+ Soulmate when enabled).
  - includes an `XcodeGen` iOS project spec, Sign in with Apple entitlement, and simulator run loop
- `services/api` - Node API with authenticated MVP placement routes, Realtime broker routes, local JSON storage for development, and Postgres support for deployment.
- `services/ai-orchestrator` - placeholder boundary for realtime session brokering, tool routing, and profile synthesis with an explicit service manifest.
- `packages/shared-schemas` - shared JSON schemas used across app, backend, and AI services.
- `infra` - local infrastructure notes and future environment contracts.
- `docs` - architecture, validation, and repo context.

## Run Locally

Current runnable surfaces:

```sh
npm run dev:api
./script/build_and_run.sh
```

Then check:

```sh
curl http://127.0.0.1:8794/health
curl http://127.0.0.1:8794/v1/system/architecture
```

The default native run path generates the Xcode project, builds the `Likeminded` iOS app, boots an available `iPhone 17` simulator, installs the app, and launches bundle id `com.gurusharan.likeminded`.

Run validation (narrow route first):

```sh
npm run goal:next
npm run check
npm run smoke:mvp
npm run verify:release-config
npm run verify:goal
npm run verify:ledger-progress
# macOS native proof when on that track:
#   npm run testing:ledger-run -- --platform macos --screen <id> --card-only
#   npm run dev:macos:validation -- <mac-screen>, then use bundled @Computer
npm run verify:simulator-local
```

`npm run test:api` checks installed dependencies before launching the API tests. If one is missing, install the locked dependencies with `npm ci` and rerun the same command.

For the local Developer Observability Inbox, run `npm run test:api:observed`.
On a new machine, enroll its log once with
`developer-observability register-log likeminded "$HOME/.local/share/developer-observability/sources/likeminded/api-tests.jsonl"`.
Rerun from the same checkout with the same command after fixing a missing dependency so the collector can verify recovery. The command does not change CI or the default local test log.

Full contract: `docs/workflows/validation.md`.

## Current Assumptions

- Backend framework is intentionally minimal: the API uses Node's built-in HTTP server for the TestFlight MVP.
- Production deployment target is Render + Neon Postgres through `DATABASE_URL`; local smoke tests use isolated JSON storage.
- Realtime, discovery, placement actions, and feedback require an app session token.
- The SwiftUI app is launch-verified on the iOS simulator through `XcodeGen`, but the long-term native project strategy is still open.
- Shared profile and Reflect -> Place -> Connect data start as JSON Schema so clients, backend, and AI orchestration can converge on one contract before code generation is introduced.
