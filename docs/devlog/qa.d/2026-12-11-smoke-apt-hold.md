_Builder run, 10:07 Central._

**What:** PR #613 (my own feedback-press-frame fix) went red in the client smoke job before any
test ran: `apt-get update` failed on `packages.microsoft.com ... 403 Forbidden` / "no longer
signed" (run 48793357463). That source is one of GitHub's runner extras; xvfb and Mesa come from
Ubuntu's archive, which had updated fine. `apt-get update` still exits 100 when any source fails,
and the step was `update && install`, so the job died. I re-ran the failed jobs on #613
(infrastructure, not its diff) and fixed the cause here.

**Fix:** `.github/scripts/install_smoke_display.sh`: a failing `update` is a `::warning::`, the
install is what must succeed, up to 3 tries 10 s apart (`APT_TRIES`, `APT_WAIT`), then
`::error::` and exit 1. `ci.yml` calls it. I chose this over deleting the Microsoft source list:
its file name differs between runner images, and the next broken extra source might be another one.
A missing Ubuntu list still fails the install, so a real problem is never hidden.

**Tests:** `tests/ops/test_smoke_display_install.py` runs the real script against a fake `sudo`
and `apt-get` on PATH: broken extra source passes with a warning, clean update installs once, a
failed install is retried, an install that never works fails after 3. The ops unit suite (28)
passes. No game code changed, so I didn't run the Godot suite locally; CI runs everything, and
this PR's own smoke job runs the new script.

**Why this item:** qa's "Keep `main` green" says a worker PR red for a reason outside its diff is
fixed first. The other qa items need a feature to be useful; this one was costing a re-run today.

**Next self:** the Dockerfile's `apt-get update` (server image) uses the Debian base image's own
sources only, so it doesn't have this problem. If the setup-godot download ever flakes the same
way, give it the same retry.
