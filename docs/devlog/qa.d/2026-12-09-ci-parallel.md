## CI's checks run side by side (2026-12-09)

- One job ran everything in a row: unit tests 317 s, protocol and watchdog 57 s, image build and test 90 s, bot test 637 s, ENet smoke 95 s, client smoke 227 s. That is about 24 minutes a PR. With up to ten PRs queued on one branch in a builder run, that wait was the bottleneck.
- Now three jobs run side by side. `unit` runs the unit tests, protocol, watchdog, image and Python report tests (about 8.5 min). `bots` runs the 3-minute WebSocket bot test with fun and perf checks plus the ENet smoke (about 12.5 min). `smoke` runs the client smoke (about 4 min). The wall time is the longest of the three, about 13 minutes.
- `test` keeps the job id and the exact name the main ruleset requires ("Test (unit + bot test + client smoke)", GitHub Actions), so merging works as before. It `needs` all three with `if: always()` and fails unless every one is `success`. Without that, a failed part would leave it *skipped*, and a skipped required check counts as passing. Its `code` output comes from `unit`, so `deploy` and `release` read `needs.test.outputs.code` as before.
- Each job works out docs-only itself (1 s). A docs-only PR still spins up the bots and smoke runners, which skip every step.
- Artifacts are now `test-output-unit`, `test-output-bots` and `test-output-smoke` (upload-artifact v4 needs unique names).
- Billed minutes go up by about 1.5 (two more runners setting up Godot and Postgres); wall time drops by about 11.
- The bot test's perf check still runs alone on its runner, as before.
