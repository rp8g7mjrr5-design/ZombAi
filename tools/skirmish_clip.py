#!/usr/bin/env python3
"""Films the night skirmish on a real client (Combat 6, for the owner; not a test).

Boots the bot test's night server (natural rising, the clock just inside round 3's wave, when
sprinters run with the walkers), the night bots of run_bot_test.py's night phase (the club bot,
the worn bot, a bare-handed one and the fallen one, each meeting grabs with its parry, block and
dodge rotation), and the real desktop client under a virtual display, which stands in Spawn
Meadow and films one bot from a chase camera (tests/client_smoke/skirmish_clip.gd). The frames
are played back at their real pace into an mp4, and the moments the client heard (parries,
blocks, dodges, swings, grabs) are listed in moments.txt beside it.

Run it on two commits to get a before and after of a fight change:

  python3 tools/skirmish_clip.py --out /abs/dir [--follow 1] [--secs 80] [--bots 4]

Needs Godot (GODOT, default "godot"), xvfb-run, Mesa (software OpenGL) and ffmpeg. Software
OpenGL draws a few frames a second, so the clip is choppy but the pace is real.
"""
import argparse
import os
import re
import subprocess
import sys
import time
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO / "tests" / "bot_test"))
import run_bot_test as rbt  # noqa: E402

SIZE = "1280x720"


def moments(log_text: str) -> list:
    """The client's "[skirmish] t=<s> <what>" lines, as (seconds, what), in order."""
    out = []
    for m in re.finditer(r"^\[skirmish\] t=([\d.]+) (.*)$", log_text, re.M):
        out.append((float(m.group(1)), m.group(2)))
    return out


def concat_list(names: list, end_ms: int) -> str:
    """An ffmpeg concat list that shows each frame (named by its millisecond) until the next one."""
    ms = sorted(int(Path(n).stem) for n in names)
    lines = []
    for i, t in enumerate(ms):
        nxt = ms[i + 1] if i + 1 < len(ms) else max(end_ms, t + 100)
        lines.append(f"file '{t:07d}.jpg'")
        lines.append(f"duration {max(nxt - t, 1) / 1000.0:.3f}")
    if ms:
        lines.append(f"file '{ms[-1]:07d}.jpg'")  # the concat demuxer drops the last duration otherwise
    return "\n".join(lines) + "\n"


# The moments a highlights reel cuts round, and how much before and after each it keeps (s).
HIGHLIGHT = re.compile(r"PARRY|BLOCK|CRUSH|DODGE")
LEAD, TAIL = 2.2, 1.6


def highlight_windows(found: list, end: float) -> list:
    """[(start, stop)] round every parry, block and dodge, merged where they overlap."""
    wins = []
    for t, what in found:
        if not HIGHLIGHT.search(what):
            continue
        a, b = max(0.0, t - LEAD), min(end, t + TAIL)
        if wins and a <= wins[-1][1]:
            wins[-1] = (wins[-1][0], max(wins[-1][1], b))
        else:
            wins.append((a, b))
    return wins


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True, help="absolute folder for the clip, frames and logs")
    ap.add_argument("--follow", type=int, default=1, help="which night bot the camera follows (1 = the club bot)")
    ap.add_argument("--bots", type=int, default=rbt.NIGHT_BOTS)
    ap.add_argument("--secs", type=float, default=80.0, help="seconds to film")
    ap.add_argument("--into-wave", type=float, default=0.0,
                    help="seconds into round 3's wave the clock starts (the client and bots take about 20 s to arrive)")
    ap.add_argument("--transport", default="enet", choices=["enet", "websocket"])
    a = ap.parse_args()

    out = Path(a.out).resolve()
    (out / "frames").mkdir(parents=True, exist_ok=True)
    port = rbt.free_port()
    stop_file = out / "stop"
    stop_file.unlink(missing_ok=True)
    env = dict(os.environ)
    env.update({"AIMMO_PORT": str(port), "AIMMO_TRANSPORT": a.transport, "AIMMO_STOP_FILE": str(stop_file),
                "AIMMO_DATA_DIR": str(out / "data")})
    tag = str(int(time.time()))[-5:]
    names = [f"bot{tag}_night{i + 1}" for i in range(a.bots)]
    armed, worn, fallen = names[0], names[1] if a.bots > 1 else "", names[-1] if a.bots > 2 else ""
    problems = rbt.seed_armed(env, out, armed, rbt.NIGHT_ARMED)
    if worn:
        problems += rbt.seed_armed(env, out, worn, rbt.NIGHT_ARMED, rbt.NIGHT_WORN_LEFT, rbt.NIGHT_REPAIR,
                                   rbt.NIGHT_REPAIR_LEFT)
    if fallen:
        problems += rbt.seed_armed(env, out, fallen, "fists", carry=rbt.NIGHT_FALL_CARRY)
    if problems:
        print("\n".join(problems))
        return 1
    at = (rbt.NIGHT_START + ((rbt.NIGHT_ROUND - 1) * (rbt.ROUND_WAVE + rbt.ROUND_LULL) + a.into_wave)
          / rbt.DAY_SECONDS) % 1.0
    offset = rbt.night_clock_offset(time.time(), at)
    log = out / "server.log"
    server = rbt.start_server(env, log, "--dev-commands=0", "--gloam=1", f"--clock-offset={offset:.0f}")
    if server is None:
        return 1
    follow = names[min(max(a.follow, 1), a.bots) - 1]
    # The client logs in first, so it is standing in the meadow before the bots walk out.
    client_log = out / "client.log"
    client = subprocess.Popen(
        ["timeout", str(int(a.secs + 240)), "xvfb-run", "-a", "-s", f"-screen 0 {SIZE}x24", rbt.GODOT,
         "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--path", str(rbt.GAME),
         "-s", "tests/client_smoke/skirmish_clip.gd", "--", f"--frames={out / 'frames'}", f"--follow={follow}",
         f"--secs={a.secs}", "--name=Cameraman", "--password=pw-camera", f"--address=127.0.0.1:{port}",
         "--autoconnect"], stdout=open(client_log, "w"), stderr=subprocess.STDOUT, env=env)
    deadline = time.time() + 120
    while "[skirmish] t=0.00 logged in" not in client_log.read_text(errors="replace"):
        if client.poll() is not None or time.time() > deadline:
            break
        time.sleep(1.0)
    time.sleep(3.0)
    bots = []
    for name in names:
        extra = []
        if name == armed:
            extra = [f"--armed={rbt.NIGHT_ARMED}"]
        elif name == worn:
            extra = [f"--armed={rbt.NIGHT_ARMED}", f"--worn={rbt.NIGHT_WORN_LEFT}", f"--repair={rbt.NIGHT_REPAIR}"]
        elif name == fallen:
            extra = ["--fall", "--single-login"]
        cmd = rbt.bot_cmd(name, port, a.transport, a.secs + 60, out / f"{name}.json",
                          "--only-behaviour=qa_night_walkers", "--night-walkers", *extra)
        bots.append(subprocess.Popen(cmd, stdout=open(out / f"{name}.log", "w"), stderr=subprocess.STDOUT, env=env))
        time.sleep(0.3)
    client.wait()
    for b in bots:
        b.kill()
    rbt.stop_server(server, log, stop_file, "night server")

    found = moments(client_log.read_text(errors="replace"))
    (out / "moments.txt").write_text("".join(f"{t:7.2f}  {w}\n" for t, w in found))
    jpgs = sorted(p.name for p in (out / "frames").glob("*.jpg"))
    if not jpgs:
        print(f"no frames: see {client_log}")
        return 1
    (out / "frames" / "list.txt").write_text(concat_list(jpgs, int(a.secs * 1000)))
    clip = out / "skirmish.mp4"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i",
                    str(out / "frames" / "list.txt"), "-vf", "fps=30,format=yuv420p", "-c:v", "libx264",
                    "-crf", "30", "-movflags", "+faststart", str(clip)], check=True)
    print(f"[skirmish] {len(jpgs)} frames over {a.secs:.0f} s -> {clip}")
    # Filming starts when the bot is first in view, so the moments after that line are on the clip's clock.
    start = next((i for i, (_, w) in enumerate(found) if w.startswith("following ")), 0)
    wins = highlight_windows(found[start:], a.secs)
    if wins:
        sel = "+".join(f"between(t,{x:.2f},{y:.2f})" for x, y in wins)
        reel = out / "highlights.mp4"
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(clip), "-vf",
                        f"select='{sel}',setpts=N/30/TB", "-an", "-c:v", "libx264", "-crf", "30",
                        "-movflags", "+faststart", str(reel)], check=True)
        print(f"[skirmish] highlights: {len(wins)} moments -> {reel}")
    print(f"[skirmish] moments: {out / 'moments.txt'} ({len(found)} lines)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
