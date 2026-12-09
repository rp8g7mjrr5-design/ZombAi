### 2026-12-09: the respawn probe's node is picked as of the probe's start

PR 371's bot test failed: "probe: never saw node 4 empty at login". The log says "node 4 due
back in 4s, probe starts in 0s". `pick_probe` keeps PROBE_LEAD (8 s) between now and the node's
respawn, but it was called before the pair bots (a second apart), the gate bots and the crafter
were launched, about 5 s; by the time the probe started the node was 4 s from coming back, and it
came back while the probe logged in. The runner now picks as of `now + PROBE_LAUNCH`
(GROUP_SIZE + 1 + 3 s of slack). New pytest case in `test_gather_report.py`.
