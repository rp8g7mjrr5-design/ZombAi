#!/usr/bin/env bash
# Installs the virtual display the client smoke test draws into (xvfb, Mesa's software GL).
#
# GitHub's runners carry extra package sources (Microsoft's among them). When one of those
# answers 403 or goes unsigned, `apt-get update` exits non-zero even though Ubuntu's own
# archive, the only one these packages come from, updated fine. That alone turned PR #613's
# client smoke red on 2026-12-11 (run 48793357463) with no test run at all. So a failed
# update is only a warning here; the install is what must succeed, and it gets a few tries
# in case Ubuntu's mirror itself hiccups.
#
# Env (for tests): APT_TRIES (default 3), APT_WAIT seconds between tries (default 10).
set -u
tries=${APT_TRIES:-3}
wait_s=${APT_WAIT:-10}
packages=(xvfb libgl1-mesa-dri)

for ((i = 1; i <= tries; i++)); do
  if ! sudo apt-get update -qq; then
    echo "::warning::apt-get update reported a failing package source (try $i of $tries); installing from the lists that did update"
  fi
  if sudo apt-get install -y -qq "${packages[@]}" >/dev/null; then
    echo "installed ${packages[*]}"
    exit 0
  fi
  echo "apt-get install failed (try $i of $tries)"
  if ((i < tries)); then sleep "$wait_s"; fi
done
echo "::error::could not install ${packages[*]} after $tries tries"
exit 1
