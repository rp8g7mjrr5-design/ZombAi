Done (keep main green): tonight's PRs (#636 to #639) each needed CI re-runs and main failed the persistence check (claude/project-thread-foy2m6)
Nine random failures in the bot test traced and fixed: the save check reads the server's own save line, and seven behaviours plus the fun baseline stop failing on races and crowding.

Follow-ups:
- [ ] `client_zombai` once saw 15 raised grabs where the server raised 16, on four bots at once for one walker (main, 2026-12-13 03:49). Not reproduced and not fixed here; if it comes back, check whether a grab shorter than one 5 Hz wire send is counted on the server but never shown. *Fun: none directly; keeps the walkers' tells honest.*
- [ ] The client smoke's craft feedback once took 2082 ms in one frame (#633's PR run, software renderer). Not fixed; if it comes back on main, look for a chunk build landing in the craft frame. *Fun: the 100 ms feedback rule.*
- [ ] `gameplay_detour`'s cause is a best reading (a campfire near the bench), not proven: a 640-case sweep of Gloam's detour round the meadow bench (both sides, 40 ids, four weave phases, day and night) never stuck. If `fire_held` stays 0 and it still fails, get the server log from the CI artifact.
