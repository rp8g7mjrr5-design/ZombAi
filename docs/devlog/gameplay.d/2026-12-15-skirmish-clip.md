## Basics 2, Combat 6, the rest: the night skirmish on a real client

Builder 3 of four parallel builders the owner started on 2026-12-15 (Chicago evening). Claim `claim/builder-skirmish-clip` (not `builder`, so the others could run). The item was the gameplay backlog's Combat 6 clip: the first three basics items were the island shaders (world), the return landing's decode (client, builder 2), and the beach ring's last reads is gated on the shader warm-up landing first.

**What shipped.** `tools/skirmish_clip.py` boots the bot test's night server (natural rising, `--gloam=1`, the clock at round 3, when sprinters run with the walkers; `--into-wave`, default 0, picks how far into the wave), seeds and starts the night phase's four bots exactly as `run_bot_test.run_night` does (club, worn, bare-handed, fallen), and runs the real desktop client under xvfb with `tests/client_smoke/skirmish_clip.gd`. That client logs in as `Cameraman`, stays in Spawn Meadow (inside `Gloam.SAFE_RADIUS`; s2c_gloam reaches 120 m, the posts are 55 m), and films one bot (`--follow`, default the club bot):
- side-on to the line between the bot and the nearest walker within 9 m, far enough back to hold both, eased, keeping to the side it's on; behind the bot's right shoulder with no walker near;
- HUD, chat and name tags hidden (owner direction 10: no words in a fight);
- every frame a JPEG named by its millisecond, played back at its real pace (ffmpeg concat with per-frame durations), so the clip is choppy (about 5 fps in software GL) but never sped up;
- every block, parry, crush, dodge, swing, strike and walker state the client hears about the bot goes to `moments.txt`, and `highlights.mp4` cuts 2.2 s before to 1.6 s after each parry, block and dodge.
The bot re-logs in mid-run (a new peer id), so the camera finds it by name again.

**The clip** (Ashgrove, round 3, 150 s, followed the club bot): 3 parries, 2 blocks, 3 dodges (one against a sprinter's rush, two against walkers' grabs), and every walker that reached it put down with the club. Files: `/mnt/project-files/animation/night-skirmish/` (`skirmish.mp4`, `highlights.mp4` 29 s, `moments.txt`, `skirmish-moments.jpg`). This is the "after" for the next fight change: run the tool on that change's branch for its "before and after".

**What didn't work at first.** The bots started only after the client printed a line it never printed, so the bot came into view after filming had given up; the client now logs "logged in" first and waits up to 180 s. The first camera (behind the shoulder) hid the walker the bot was facing; side-on fixed it. A pine can still stand between the camera and the fight (2 of 8 highlights): follow-up.

**Tests.** `tests/client_smoke/test_skirmish_clip.py` (CI's client_smoke unittest step): the moments parse, the frame list holds each frame until the next, the highlights merge overlapping moments and stop at the clip's end. No game code changed, so no bot behaviour was added and no bot test was run locally; CI runs the suites.

**Next self.** A sprinter's dodge on purpose (follow the bot a sprinter is hunting), and the camera's tree problem.
