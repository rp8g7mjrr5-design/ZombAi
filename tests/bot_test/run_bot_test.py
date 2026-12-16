#!/usr/bin/env python3
"""AiMMO bot test.

Starts the dedicated server, connects N simulated players that log in, walk, chat,
disconnect, reconnect, and verify their position persisted. Then it stops the server
cleanly, boots storage again, and checks every bot's final position was saved.

Fails on: any bot failure, any server/bot crash, any ERROR line in a log, a desync
(position off the shared terrain), or data loss (saved position missing or wrong).

Long runs (>= 120 s) also check real gathering as a whole (tests/bot_test/gather_report.py)
and then run the respawn probe: one fresh bot, only the qa_gather_ledger behaviour, logs in
while a node the bots emptied is still empty, waits for it to come back and gathers it.
Alongside the probe, three more fresh bots gather one node together on purpose (the group
check, qa_gather_ledger's pair mode with --pair-size=3), so "several players on one node"
never depends on where the 8 bots happen to walk, and the node's charges must be shared
fairly (nobody turned away while one is left, nobody paid after the last, and a press after
the group's gathers matches what's left). Every saved character must hold exactly the pack the server last
sent its bot.

Long runs also run the tool-gate check (behaviour qa_tool_gate, tests/bot_test/tool_gate.gd)
next to the pair check: before the server starts, seed_veteran.gd saves a character carrying
the tool the tier-2 node nearest spawn needs (and old XP from the retired leveling system), a
few metres from it. A fresh bot walks to that node and must be refused ("tool", the "You need
an axe ..." line, nothing paid); the veteran then works it until it is empty (every charge
pays, so the refusal took none); both reconnect, the veteran keeps its tool and its old XP is
still in the save, untouched, and the fresh bot is still refused. Skip it with --no-tool-gate.

Long runs also run the craft-haul check (behaviour client_craft_window with --craft-haul,
tests/bot_test/craft_haul.gd): seed_crafter.gd saves a character at the workbench holding
exactly a campfire's and a torch's inputs; it presses Craft on the real client window and must
make both and end with the goods and none of the inputs (also
checked in the save). Skip it with --no-craft-haul.

Every run also prints the fun metrics (tests/bot_test/fun_report.py) and writes
fun_metrics.json into the work directory, which is kept for the CI artifact. With
--fun-check the run also fails when they break the limits or got worse than
tests/bot_test/fun_baseline.json allows.

The main server runs with `--dev-commands`, so behaviours may type slash commands, and with
`--gloam=0`: the Zombai rise on their own by default since 2026-11-25, and a walker knocking a
gathering bot back to Spawn Meadow would fail the gather, pair and persistence checks that
assume a quiet world. The walkers are still tested here: gameplay_gloam raises one bound to its
bot with /gloam and fights it, and client_zombai checks every bot's view of it. Afterwards
the chat-gate phase boots a second server with `--dev-commands=0`, the way the public server
runs, and two bots (behaviour qa_chat_gate) type /gather, /bag and /who: each line must get
the "Chat is for talking" hint, change nothing, never be broadcast, and plain talk must still
reach the other bot. Skip it with --no-chat-gate.

Long runs also run the player-cap phase (owner direction 8: a world for 2 to 8 friends): a
third server boots with `--max-players=8`, the cap the Railway image sets (Dockerfile
`ENV MAX_PLAYERS=8`), eight bots fill it and a ninth tries to join. The ninth must be turned
away with "The world is full (8 / 8). Try again soon." and keep trying; one of the eight then
leaves for good, and the ninth must get in after that, never before, while the seven others
play on undisturbed (nobody inside is kicked, nobody sees a ninth player). Skip it with
--no-player-cap.

Long runs also run the night phase (basics 2, zombie survival): a fourth server boots with
`--gloam=1` and a `--clock-offset` that puts it just inside round 3's wave (night rounds; a
little before midnight), the way the live world runs after dark, and four bots (behaviour qa_night_walkers) walk out of Spawn Meadow to their own posts,
call walkers in with loud swings and fight the ones that rise on their own. The first bot is
armed (seed_armed.gd saves it with a wooden club in hand, NIGHT_ARMED) and the rest fight
bare-handed. Every bot must see walkers rise near it; together they must be grabbed and put
walkers down (the server log says both), with no error line, a knock-down just sends a bot back
out. The armed bot must swing its club, and when the club and bare hands both put a walker down,
the club must have needed fewer blows a walker (qa "armed nights": the weapon you made really
matters). Between haymakers the night bots hold their ground (Combat 6): each meets a grab with
a parry, a block or a dodge in turn, and once they have raised a guard for a few grabs, at least
one must have landed on it. The phase starts late in round 3's wave and crosses into its lull
(the server log must say so): the second bot, whose club is cracked and breaks, also carries a
cracked wooden spear and the wood to mend it (NIGHT_REPAIR), and in the lull it walks back to
Spawn Meadow's bench and repairs the spear (gameplay "repair in the night phase"). The last bot
is the fallen one (basics 2, the walk back at night): seeded bare-handed with wood and stone, it
takes the grabs without fighting back until it is knocked down, and in the lull it walks back to
where it fell and opens its sack; the pack must grow. Skip it with --no-night.

Long runs also run the island phase (basics 3, a generated map): the official world is a 3 km
island (AIMMO_WORLD=1126:2:3000) and from the 3 December wipe new islands are generator v3, so
two more servers boot side by side, one on each (ISLANDS), with dev commands off like the public
server. Their bots (behaviour qa_island with gameplay_starting_beach, world_market_town checking
the island's town from the config the server sent, gameplay_ruin_walls checking nobody stands
inside a ruin's wall, and gameplay_solid_beach checking nobody stands inside a wreck, boat, pier
pile, whale bone or shack wall) wash up on a beach, pick
something off it, pull wood, make a wooden axe in their hands and log back in with it; every
login must be answered within ISLAND_LOGIN_MAX seconds (the slowest is printed), and the server
log must name the island it built. Skip it with --no-island.

Long runs end with the basics run (qa, "The basics run: one end-to-end bot"): one more server on
the next wipe's island (BASICS_WORLD, generator v4) with dev commands off, the Zombai out (--gloam=1) and the clock at
late morning, and one fresh bot (behaviour qa_basics_run, one login) plays a new player's first
hour with nothing but the keys a player presses: it picks a look, washes up, pulls wood off the
beach, makes a wooden pickaxe and a wooden club, takes the club in hand, walks to the nearest
ruin, puts down a Zombai there, searches a loot spot until one pays out, then makes camp (a
workbench and a lit campfire) and eats (the server starts new characters a little hungry,
--hunger-start, test only). Every step must be played, in order; their times go in the fun
report ("basics run" line). Then the first night (part 3): the basics server stops and a new one
starts on the same save just before nightfall, and the same bot (qa_basics_night) comes back by
its camp, makes and lights a campfire at its bench in the dusk, and lives through round 1's wave
by its fire, putting down every walker that comes to the ring, into the lull ("fire" and "night"
in the same line). Cooking meat is listed there as not yet played. Skip it with --no-basics.

Alongside the basics run, the walk back on the island (gameplay, basics 2 "the sack on the island
in the bot test"): one more server on the same island with the Zombai out by day, and one bot
(behaviour gameplay_island_sack, one login) saved before it starts on its own beach landing with
wood and stone and nothing in its hands (seed_armed.gd --world). It walks to the nearest Quiet
ruin, draws the first Zombai it meets off the ruin and lets it knock it down, must come to on dry
ground outside any ruin a short walk off, walks back (waiting out a Zombai over the sack), opens
its sack and its pack must grow. Skip it with --no-island-fall.

The restart (qa, hard rules 1 and 6): after the main server stops, the store is snapshotted
(store_snapshot.gd), a fresh server starts on the same store (Postgres in CI) and every main bot
logs back in once (behaviour qa_restart): standing where it came back, it must be where it was
saved, with its pack, and see every saved workbench and built piece; the bench bot walks to its
chest and opens it, and it must hold what its row holds; then they walk about. The restarted server must stand every saved structure back up,
and a second snapshot after it stops must match the first. Skip it with --no-restart.

The wipe in the middle (qa, hard rules 1 and 6): a server on a small island (WIPE_WORLD) with
monthly wipes on and its date moved so the wipe falls WIPE_IN seconds after it starts listening
(--wipe-in, test only). Two bots (behaviour qa_wipe) borrow a bow and arrows; one also sets a
workbench down and is still playing when the wipe sends it off; the other logs out at the
one-minute warning. Both log back in to the new island and must wash up at its landing with an
empty pack and the "wash up with nothing" line. The log must show the wipe and a new island
with a new seed that stands nothing of the old one up, and the store (wipe_snapshot.gd, Postgres
in CI) must still hold the old island's workbench row and each bot's old pack in the wipe
archive. It plays side by side with the basics run. Skip it with --no-wipe.

Every run also samples the server process while the bots play (tests/bot_test/perf_report.py):
CPU milliseconds per tick, ticks per second the bots saw, peak memory and its growth, and on
WebSocket runs the bytes per second to and from each player, measured on the wire with `ss`.
It prints them and writes perf_metrics.json; with --perf-check the run fails when they break
tests/bot_test/perf_budget.json.

Usage:
  python3 tests/bot_test/run_bot_test.py [--bots 8] [--duration 180] [--transport enet] [--fun-check] [--perf-check]

Uses $DATABASE_URL when set (CI uses a real Postgres); otherwise a temp JSON store.
Needs `godot` on PATH (or $GODOT).
"""
import argparse
import json
import os
import re
import socket
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fun_report  # noqa: E402
import gather_report  # noqa: E402
import perf_report  # noqa: E402
import restart_check  # noqa: E402
import wipe_check  # noqa: E402

# The respawn probe waits at most this long after the bots for its node to come back.
MAX_PROBE_WAIT = 150.0
# Probe run length past its node's due time: respawn slack, walk, gather, reconnect.
PROBE_PLAY = 36.0
# Seconds the pair, gate and haul bots take to launch before the probe starts (the pair a
# second apart, the gate bots half a second apart, the crafter at once), with slack.
PROBE_LAUNCH = gather_report.GROUP_SIZE * 1.0 + 1.0 + 3.0
# Pair bots' run length: pick, walk ~35 m, wait for each other, gather, reconnect.
PAIR_PLAY = 50.0
# Tool-gate bots' run length (cut short by qa_tool_gate once both checks are done): walk
# ~50 m, refuse, hold, reconnect / walk 10 m, wait for the refusal, empty a 4-charge node, reconnect.
TOOL_GATE_PLAY = 90.0
# Craft-haul bot's run length: two crafts at the bench in ~6 s, wander, reconnect, a refused press.
CRAFT_HAUL_PLAY = 40.0
# Chat-gate bots' run length: three commands per login, a reconnect, a couple of talk lines.
GATE_PLAY = 30.0
# The restart check: how long each main bot stands in the restarted server (one login).
RESTART_PLAY = 35.0
# Player-cap phase: the cap (keep equal to the Dockerfile's MAX_PLAYERS; a unit test checks),
# how long the bot that leaves plays, how long the others stay, and the waiter's time budget
# (it plays at least bot.gd's FULL_MIN_PLAY once let in).
CAP_PLAYERS = 8
CAP_LEAVER_PLAY = 22.0
CAP_INSIDE_PLAY = 55.0
CAP_WAITER_PLAY = 30.0
# Island phase (basics 3): the live island (generator v2, AIMMO_WORLD in the Railway service) and
# a v3 one (new islands from the 3 December wipe), how many bots wash up on each, how long each
# plays (two logins: wash up, a beach picking, wood, an axe in hand, back in with it), and the
# longest a login may wait for its answer (the owner once saw 8 bots time out on an island).
# A v4 one too (new islands from the 7 January wipe, with the small finds between places), in a
# second wave after the first two, so the runner never carries three island servers at once.
ISLANDS = [("1126:3:3000", 8), ("1126:2:3000", 4)]
ISLAND_WAVES = [ISLANDS, [("1126:4:3000", 4)]]
ISLAND_PLAY = 75.0
ISLAND_LOGIN_MAX = 8.0
# Night phase (basics 2): bots out past Spawn Meadow in the deep of the night on a server where
# the Zombai rise on their own. How many, how long they play (a reconnect falls in the middle),
# and the world clock it runs at (keep equal to game/shared/world_clock.gd and gloam.gd's night
# rounds; a unit test checks): late in round 3's wave, so the bots fight the wave and then
# cross into its lull, where the worn bot repairs its spare (NIGHT_REPAIR).
NIGHT_BOTS = 4
NIGHT_PLAY = 75.0
NIGHT_ARMED = "wooden_club"  # the first night bot's weapon (seed_armed.gd); the rest are bare-handed
# The second night bot carries the same weapon, cracked, this many landed blows from breaking
# (Combat 6, "wear in the night skirmish"): a club lands about 6 blows a night, so it breaks
# early and the bot fights on bare-handed.
NIGHT_WORN_LEFT = 2
# ... and a wooden spear this many uses from breaking (cracked: Wear.CRACKED_AT of 150 is 22),
# with the wood to mend it, which it repairs at Spawn Meadow's bench once the wave turns to a
# lull (gameplay "repair in the night phase"). It is never in hand, so it stays cracked.
NIGHT_REPAIR = "wooden_spear"
NIGHT_REPAIR_LEFT = 20
# The worn bot must have had this many seconds of lull (walk back about 55 m and ask) before a
# missing repair fails; a later lull is reported, not failed.
NIGHT_REPAIR_LULL = 20.0
# The walk back at night (basics 2, "the rest of armed nights"): the last night bot is the fallen
# one (qa_night_walkers --fall, one login): seeded bare-handed with this in its pack, it takes the
# grabs without fighting back until a walker knocks it down, and once the wave turns to a lull it
# walks back to where it fell and opens its sack. Once it has had this many seconds of lull since
# its last fall with its sack out (a walk of 55 to 100 m from Spawn Meadow, 9 to 18 s, a 2 s settle
# and a 1.8 s search), a sack it never fetched fails; a fall too late in the wave for that much
# lull (the phase plays about 35 s of it) is reported, not failed.
NIGHT_FALL_CARRY = "ash_wood:8,stone:6"
NIGHT_SACK_LULL = 30.0
WORLD_EPOCH_UNIX = 1795154400.0
DAY_SECONDS = 2400.0
START_FRACTION = 0.25
NIGHT_START = 0.78  # WorldClock.NIGHT_START
ROUND_WAVE = 150.0  # Gloam.ROUND_WAVE: a night comes in rounds, a wave then a lull
ROUND_LULL = 90.0  # Gloam.ROUND_LULL: nothing new rises in the open in a lull
NIGHT_ROUND = 3  # the round the phase plays: the deep of the night, just before midnight
NIGHT_INTO_WAVE = 105.0  # seconds into that round's wave when the server's clock starts (45 s of wave left)
NIGHT_AT_FRACTION = (NIGHT_START + ((NIGHT_ROUND - 1) * (ROUND_WAVE + ROUND_LULL) + NIGHT_INTO_WAVE) / DAY_SECONDS) % 1.0

# The basics run (qa, "The basics run: one end-to-end bot"): one fresh bot plays a new player's
# first hour on the island players get at the next wipe (generator v4) with the Zombai out and the ruins guarded, by day:
# a look, washed up, a wooden pickaxe, a club in hand, the nearest ruin, its guard put down, a
# loot spot searched, a camp made (a workbench and a lit campfire) and a first meal eaten. Every
# step's time goes in the fun report. How long it may play (the
# farthest landing is about 420 m from its nearest ruin, 70 to 100 s of walking and stepping round;
# the camp's gathering, about 90 s more; the bot logs out as soon as it is done), the hunger a
# fresh character starts at (a little hungry, so the meal is not refused as full), and the clock
# it runs at (late morning, so it stays light
# the whole run).
# Generator v4, the island players get at the 7 January wipe: a herd near every landing (#650), so
# the hunt and the cook play from wherever the bot washes up (qa_basics_run.HUNT_REACH).
BASICS_WORLD = "1126:4:3000"
BASICS_PLAY = 480.0
BASICS_HUNGER = 60
BASICS_AT_FRACTION = 0.40
# The basics run, part 3, the first night: once the day leg has eaten, the basics server stops and
# a new one starts on the same save with the clock this many seconds before nightfall (time to
# boot, log in, gather for a campfire and light it at the bench in the dusk), and the same bot
# (behaviour qa_basics_night, one login) comes back by its camp and lives through round 1 of the
# night by its fire: the wave (ROUND_WAVE), into the lull with every walker that came put down.
# How long it may play: the dusk, the wave, up to qa_basics_night.LULL_CLEAR of lull, and slack.
BASICS_DUSK_LEAD = 65.0
BASICS_NIGHT_AT_FRACTION = (NIGHT_START - BASICS_DUSK_LEAD / DAY_SECONDS) % 1.0
BASICS_NIGHT_PLAY = BASICS_DUSK_LEAD + ROUND_WAVE + 30.0 + 25.0
# The walk back on the island (gameplay, basics 2 "the sack on the island in the bot test"): a
# server on the basics run's island (BASICS_WORLD) with the Zombai out, at the basics run's late
# morning, side by side with it. One bot, saved on its own beach landing with this in its pack and
# nothing in hand, falls to the first Zombai it meets at its nearest Quiet ruin and walks back for
# its sack. How long it may play: the walk out (up to about 600 m, 100 to 140 s with stepping
# round), drawing it off and the grabs (about 30 s), the come-to and the walk back (up to 220 m to
# a landing, about 40 s), a wait for a Zombai over the sack, and the search. A guard held up behind
# its ruin's wall can take a few minutes to reach (CI's first run on #673: about 180 s at Burned
# Farmstead). Under the basics run's BASICS_PLAY, so it costs no wall time.
ISLAND_FALL_CARRY = NIGHT_FALL_CARRY
ISLAND_FALL_PLAY = 420.0
# The wipe in the middle (qa, hard rules 1 and 6): the smallest island (quick to roll twice: at
# start and at the wipe), the seconds after the server listens that its wipe falls (past one
# minute, so the bots are online for the one-minute warning), and how long each wipe bot plays in
# all: the wipe, the new island rolled (bot.gd waits up to WIPE_REJOIN_MAX for it), the login
# after it (the offline bot is back WIPE_OFFLINE_BACK after the warning) and some walking on it.
WIPE_WORLD = "1126:4:1500"
WIPE_IN = 95
WIPE_PLAY = 190.0

REPO = Path(__file__).resolve().parents[2]
GAME = REPO / "game"
GODOT = os.environ.get("GODOT", "godot")
ERROR_MARKERS = ("ERROR:", "SCRIPT ERROR", "Segmentation fault", "Aborted", "Parse Error", "FATAL")


def free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


# The server's own line when it saves a player who left (Server._on_peer_disconnected, and at a
# clean stop for anyone still in): "[server] NAME (peer N) left, saved at (x, y, z)".
SAVED_RE = re.compile(r"\[server\] (\S+) \(peer \d+\) left, saved at \(([-+\deE.]+), ([-+\deE.]+), ([-+\deE.]+)\)")
LOGIN_RE = re.compile(r"\[server\] (\S+) logged in as peer \d+")
# How far the server may have moved a bot between its last snapshot and the save: something
# that appears where it stands (another bot's bench, a node coming back) pushes it out of the
# way, a few tenths of a metre (CI 2026-12-14, main red: saved 0.18 m from the bot's last view).
# Past this the bot and the server disagree about where it was, which is a desync, not a race.
SAVE_DRIFT_MAX = 1.0


def server_saves(log_text: str) -> dict:
    """Each player's position as the server saved it when they last left: {name: [x, y, z]}. A
    player whose last login has no "left" line after it (still in when the server stopped, which
    saves without a line) is left out, so an earlier session's save is never taken for the last."""
    out = {}
    for line in log_text.splitlines():
        m = SAVED_RE.search(line)
        if m:
            out[m.group(1)] = [float(m.group(2)), float(m.group(3)), float(m.group(4))]
            continue
        m = LOGIN_RE.search(line)
        if m:
            out.pop(m.group(1), None)
    return out


def save_targets(expected: dict, saves: dict) -> tuple:
    """The positions the store must hold: the server's own save line where it logged one (what it
    really had when the bot left), else the bot's last view. Returns (expected, problems, notes):
    a save more than SAVE_DRIFT_MAX from the bot's last view is a problem (a desync); a smaller
    gap is a note."""
    out, problems, notes = {}, [], []
    for name, entry in expected.items():
        entry = dict(entry)
        seen = entry["pos"]
        saved = saves.get(name)
        if saved is not None:
            gap = sum((a - b) ** 2 for a, b in zip(seen, saved)) ** 0.5
            if gap > SAVE_DRIFT_MAX:
                problems.append(f"{name} last saw itself at {seen} but the server saved it at {saved} ({gap:.2f} m apart)")
            elif gap > 0.05:
                notes.append(f"{name} was moved {gap:.2f} m after its last snapshot (saved at {saved})")
            entry["pos"] = saved
        out[name] = entry
    return out, problems, notes


def scan_log(path: Path, label: str) -> list:
    problems = []
    for line in path.read_text(errors="replace").splitlines():
        if any(m in line for m in ERROR_MARKERS):
            problems.append(f"{label}: {line.strip()}")
    return problems


def _ledger(stats: dict) -> dict:
    return stats.get("behaviours", {}).get("qa_gather_ledger", {}) or {}


def bot_cmd(name: str, port: int, transport: str, duration: float, result: Path, *extra: str) -> list:
    return [GODOT, "--headless", "--path", str(GAME), "--", "--bot", f"--name={name}",
            f"--password=pw-{name}", f"--address=127.0.0.1:{port}", f"--transport={transport}",
            f"--duration={duration:.1f}", f"--result={result}", *extra]


def start_server(env: dict, log: Path, *extra: str):
    """Starts a dedicated server; returns the process, or None (log printed) if it didn't listen in 60 s."""
    server = subprocess.Popen([GODOT, "--headless", "--path", str(GAME), "--", "--server", *extra],
                              stdout=open(log, "w"), stderr=subprocess.STDOUT, env=env)
    deadline = time.time() + 60
    while "[server] listening" not in log.read_text(errors="replace"):
        if server.poll() is not None or time.time() > deadline:
            server.kill()
            print(log.read_text(errors="replace"))
            return None
        time.sleep(0.2)
    return server


def stop_server(server, log: Path, stop_file: Path, label: str) -> list:
    stop_file.write_text("stop")
    problems = []
    try:
        server.wait(timeout=30)
    except subprocess.TimeoutExpired:
        server.kill()
        problems.append(f"{label} did not shut down within 30s of the stop request")
    if server.returncode not in (0, None):
        problems.append(f"{label} exit code {server.returncode}")
    if "[server] stopped cleanly" not in log.read_text(errors="replace"):
        problems.append(f"{label} did not report a clean stop")
    return problems + scan_log(log, label)


class PerfSampler(threading.Thread):
    """Samples the server once a second (perf_report.sample) until stop() is called."""

    def __init__(self, pid: int, port: int, with_net: bool):
        super().__init__(daemon=True)
        self.pid, self.port, self.with_net = pid, port, with_net
        self.samples = []
        self._stop_event = threading.Event()

    def run(self):
        t0 = time.time()
        while not self._stop_event.is_set():
            self.samples.append([time.time() - t0, perf_report.sample(self.pid, self.port, self.with_net)])
            self._stop_event.wait(1.0)

    def stop(self) -> list:
        self._stop_event.set()
        self.join(timeout=10)
        return self.samples


def seed_crafter(env: dict, work: Path, name: str) -> list:
    """Saves the craft-haul bot (at the workbench, a campfire's and a torch's inputs) before the server starts."""
    log = work / "seed_crafter.log"
    r = subprocess.run([GODOT, "--headless", "--path", str(GAME), "-s", "tests/bot_test/seed_crafter.gd", "--",
                        f"--name={name}", f"--password=pw-{name}"],
                       stdout=open(log, "w"), stderr=subprocess.STDOUT, env=env, timeout=120)
    text = log.read_text(errors="replace")
    seeded = [l for l in text.splitlines() if l.startswith("seed: crafter")]
    if r.returncode != 0 or not seeded:
        return [f"craft haul: could not seed the crafter:\n{text}"]
    print("[bot-test] " + seeded[0])
    return scan_log(log, "seed_crafter")


def seed_veteran(env: dict, work: Path, name: str):
    """Saves the tool-gate veteran before the server starts. Returns (node id, problems)."""
    log = work / "seed_veteran.log"
    r = subprocess.run([GODOT, "--headless", "--path", str(GAME), "-s", "tests/bot_test/seed_veteran.gd", "--",
                        f"--name={name}", f"--password=pw-{name}"],
                       stdout=open(log, "w"), stderr=subprocess.STDOUT, env=env, timeout=120)
    text = log.read_text(errors="replace")
    m = re.search(r"^seed: node=(\d+)$", text, re.M)
    if r.returncode != 0 or m is None:
        return -1, [f"tool gate: could not seed the veteran:\n{text}"]
    print("[bot-test] " + next(l for l in text.splitlines() if l.startswith("seed: ")))
    return int(m.group(1)), scan_log(log, "seed_veteran")


def seed_armed(env: dict, work: Path, name: str, weapon: str, worn_left: int = 0,
               spare: str = "", spare_left: int = 0, carry: str = "", world: str = "") -> list:
    """Saves the night phase's armed bot (one `weapon`, held) before the night server starts,
    `worn_left` landed blows from breaking when above 0, and with a cracked `spare` (`spare_left`
    uses from breaking) and the parts to repair it when `spare` is given. With `world` (an island
    spec) the character is new on that island, on its own beach landing."""
    log = work / f"seed_armed_{name}.log"
    extra = [f"--spare={spare}", f"--spare-left={spare_left}"] if spare else []
    if carry:
        extra.append(f"--carry={carry}")
    if world:
        extra.append(f"--world={world}")
    r = subprocess.run([GODOT, "--headless", "--path", str(GAME), "-s", "tests/bot_test/seed_armed.gd", "--",
                        f"--name={name}", f"--password=pw-{name}", f"--weapon={weapon}", f"--worn-left={worn_left}",
                        *extra],
                       stdout=open(log, "w"), stderr=subprocess.STDOUT, env=env, timeout=120)
    text = log.read_text(errors="replace")
    seeded = [l for l in text.splitlines() if l.startswith("seed: armed")]
    if r.returncode != 0 or not seeded:
        return [f"could not seed the armed bot:\n{text}"]
    print("[bot-test] " + seeded[0])
    return scan_log(log, "seed_armed")


def blows_per_down(night_rows: dict) -> dict:
    """{weapon: {swings, blows, downs, solo_blows, solo_downs, per_down}} over every night bot's
    `weapons` stat.

    per_down is blows that struck a walker per walker put down (None with no downs). The bots
    crowd the same walkers, so a down often shares blows with a friend; the harder weapon still
    finishes far more of the walkers it strikes (a club's haymaker is 25 of a walker's 30, bare
    hands' 9), so over a night the gap is wide: about 1 blow a down for the club against 8 to 10
    bare-handed in local runs. solo_* (walkers nobody else struck) are reported, not checked:
    few downs are solo, and a bot that logged in mid-fight missed the earlier blows."""
    keys = ("swings", "blows", "downs", "solo_blows", "solo_downs")
    out = {}
    for n in night_rows.values():
        for weapon, w in (n.get("weapons") or {}).items():
            t = out.setdefault(weapon, dict.fromkeys(keys, 0))
            for k in keys:
                t[k] += int(w.get(k, 0))
    for t in out.values():
        t["per_down"] = round(t["blows"] / t["downs"], 2) if t["downs"] else None
    return out


BARE_SHARED_FLOOR = 3.0  # a bare-handed walker alone takes 8 to 10 blows; under this, fists only finished others' walkers


def armed_night_problems(night_rows: dict, armed: str) -> list:
    """The club must have been swung, and must need fewer blows a walker than bare hands when
    both put one down (a run where either didn't is reported, not failed: who meets a walker
    in 60 s is luck)."""
    tally = blows_per_down(night_rows)
    if tally.get(armed, {}).get("swings", 0) == 0:
        return [f"nobody swung the {armed} the armed bot carried"]
    a, f = tally[armed], tally.get("fists", {})
    if a.get("solo_downs", 0) >= 1 and f.get("solo_downs", 0) >= 1:
        # Walkers each side put down alone: the fair measure, nobody else softened them.
        club, bare = a["solo_blows"] / a["solo_downs"], f["solo_blows"] / f["solo_downs"]
        # A bare-handed "solo" down in under BARE_SHARED_FLOOR blows was no fair fight either: a
        # walker already worn (struck before the bot logged in or came in view, a fall on the
        # ground, an ambush): CI 2026-12-09 had bare hands 1.00 a solo down twice. Reported.
        if bare >= BARE_SHARED_FLOOR and club >= bare:
            return [f"the {armed} needed {club:.2f} blows a walker it fought alone, bare hands "
                    f"{bare:.2f}: the weapon didn't matter"]
        return []
    club, bare = a.get("per_down"), f.get("per_down")
    # Shared walkers only: bare hands that "needed" under BARE_SHARED_FLOOR blows a down were
    # finishing walkers others had softened (CI, 2026-12-09: fists 1.75 = club 1.75 over 4
    # shared downs), so that tally says nothing about the weapon: reported, not failed.
    if club is not None and bare is not None and bare >= BARE_SHARED_FLOOR and club >= bare:
        return [f"the {armed} needed {club} blows a walker, bare hands {bare}: the weapon didn't matter"]
    return []


def worn_night_problems(row: dict, weapon: str, worn_left: int) -> list:
    """The worn bot (qa_night_walkers --worn): told its weapon was cracked at login, and once it
    landed its last blows the weapon broke and it fought on bare-handed. A night where it landed
    fewer blows, or was knocked down first (the sack takes the club), is reported, not failed.
    Swinging the weapon after its break fails in the behaviour itself."""
    w = row.get("wear")
    if not w:
        return [f"the worn bot reported no wear (seeded {worn_left} blows from breaking)"]
    if not w.get("told_cracked"):
        return [f"the worn {weapon} was not cracked at login (left {w.get('left_at_login')})"]
    blows = int((row.get("weapons") or {}).get(weapon, {}).get("blows", 0))
    if int(w.get("broke", 0)) == 0 and blows >= worn_left and int(row.get("knockdowns", 0)) == 0:
        return [f"the worn {weapon} struck {blows} blows with {worn_left} left and never broke"]
    return []


def repair_night_problems(row: dict, item: str, lull_needed: float = NIGHT_REPAIR_LULL) -> list:
    """The worn bot's spare (qa_night_walkers --repair): told cracked at login, and once the bot
    played `lull_needed` seconds of lull it must have repaired it at the bench. Knocked down before
    the repair (the sack holds the spare), a lull that came too late, or a walk that never reached
    the bench (something in the world in the way), is reported, not failed.
    A refusal the bot can't explain, or a repair whose wear still shows the crack, fails in the
    behaviour itself."""
    rp = row.get("repair")
    if not rp:
        return [f"the worn bot reported no repair (seeded a cracked {item})"]
    if not rp.get("told_cracked"):
        return [f"the {item} to repair was not cracked at login (left {rp.get('left_at_login')})"]
    if float(rp.get("repaired_at", -1)) >= 0 or rp.get("lost"):
        return []
    lull = float(rp.get("lull_secs", 0))
    if float(rp.get("walk_secs", -1)) < 0:
        return []  # never got to the bench (the world in the way): the repair itself went untested
    if lull >= lull_needed:
        return [f"played {lull:.0f} s of lull and never repaired the {item} "
                f"(asked {rp.get('asked')}, refused {rp.get('refused')}, walk {rp.get('walk_secs')} s)"]
    return []


def sack_night_problems(row: dict, lull_needed: float = NIGHT_SACK_LULL) -> list:
    """The fallen bot's walk back (qa_night_walkers --fall, the "sack" stat): once it fell and had
    `lull_needed` seconds of lull with its sack still out, it must have taken its things back. Never
    knocked down, or a fall too late for that much lull, is reported, not failed (the behaviour
    itself fails a missing s2c_sack, a refused or unanswered search, and a pack that didn't grow)."""
    sk = row.get("sack")
    if not sk:
        return ["the fallen bot reported no sack story"]
    if int(sk.get("dropped", 0)) == 0 or int(sk.get("fetched", 0)) > 0 or sk.get("gave_up"):
        return []
    lull = float(sk.get("lull_secs", 0))
    if lull >= lull_needed:
        return [f"fell at {sk.get('fell_at')} s and had {lull:.0f} s of lull, but never took its sack back "
                f"(set off at {sk.get('set_off_at')} s, walk {sk.get('walk_secs')} s, opened {sk.get('opened')}, "
                f"refused {sk.get('refused')})"]
    return []


DEFENCE_OUTCOMES = ("parried", "blocked", "dodged", "through", "elsewhere")
GUARD_TRIES_TO_CHECK = 4  # grabs that came to a raised guard (parry and block tries) before one must have held


def night_defence(night_rows: dict) -> dict:
    """{defence: {tries, parried, blocked, dodged, through, elsewhere}} over every night bot's
    `defence` stat, plus "vs_sprinter": {outcome: n} (Combat 6, the night skirmish)."""
    out = {}
    sprinter = dict.fromkeys(DEFENCE_OUTCOMES, 0)
    for n in night_rows.values():
        for kind, d in (n.get("defence") or {}).items():
            t = out.setdefault(kind, dict.fromkeys(("tries",) + DEFENCE_OUTCOMES, 0))
            for k in t:
                t[k] += int(d.get(k, 0))
        for k, v in (n.get("vs_sprinter") or {}).items():
            if k in sprinter:
                sprinter[k] += int(v)
    out["vs_sprinter"] = sprinter
    return out


def defence_problems(night_rows: dict) -> list:
    """The night bots hold their ground (Combat 6): once GUARD_TRIES_TO_CHECK grabs have come
    to a raised guard (parried, blocked or through it), at least one must have landed on it as a
    block or a parry. A try whose grab went "elsewhere" (a friend's blow broke the windup, or it
    took the bot next to us) never tested the guard, so it doesn't count: main's first local runs
    saw 9 raised guards with 8 grabs elsewhere (2026-12-06). Parries and dodges alone are
    reported, not failed: a parry is a 0.25 s window read over a 5 Hz wire, and who meets a
    walker's windup in 60 s is luck."""
    d = night_defence(night_rows)
    guard = [d.get(k, {}) for k in ("parry", "block")]
    held = sum(g.get("parried", 0) + g.get("blocked", 0) for g in guard)
    came = held + sum(g.get("through", 0) for g in guard)
    if came >= GUARD_TRIES_TO_CHECK and held == 0:
        tries = sum(g.get("tries", 0) for g in guard)
        return [f"{came} grabs came to a raised guard ({tries} raised) and none landed on it"]
    return []


def gate_log_problems(text: str) -> list:
    """What the chat-gate server's log must (not) say: commands off, and no command ran."""
    problems = []
    if "[server] dev commands: off" not in text:
        problems.append("the chat-gate server did not start with dev commands off")
    for line in text.splitlines():
        # "[chat] <name> ran /x" is a command; talk is "[chat] <name>: text".
        if re.match(r"\[chat\] [^:\s]+ ran /", line):
            problems.append("a command ran with dev commands off: " + line.strip())
    return problems


def run_chat_gate(base_env: dict, transport: str, work: Path, run_tag: str) -> list:
    """The chat-gate phase: a server without dev commands, two bots typing commands into chat."""
    gate = work / "chat_gate"
    gate.mkdir()
    port = free_port()
    stop_file = gate / "stop"
    env = dict(base_env)
    env.update({"AIMMO_PORT": str(port), "AIMMO_STOP_FILE": str(stop_file), "AIMMO_DATA_DIR": str(gate / "data")})
    log = gate / "server.log"
    server = start_server(env, log, "--dev-commands=0", "--gloam=0")
    if server is None:
        return ["chat gate: server did not start"]
    procs = []
    for i in (1, 2):
        name = f"bot{run_tag}_gate{i}"
        result, blog = gate / f"{name}.json", gate / f"{name}.log"
        cmd = bot_cmd(name, port, transport, GATE_PLAY, result, "--expect-peers=1",
                      "--only-behaviour=qa_chat_gate", "--chat-gate")
        procs.append((name, subprocess.Popen(cmd, stdout=open(blog, "w"), stderr=subprocess.STDOUT, env=env), result, blog))
        time.sleep(0.3)
    problems = []
    for name, p, _, _ in procs:
        try:
            p.wait(timeout=GATE_PLAY + 90)
        except subprocess.TimeoutExpired:
            p.kill()
            problems.append(f"{name}: hung and was killed")
    problems += stop_server(server, log, stop_file, "chat-gate server")
    problems += gate_log_problems(log.read_text(errors="replace"))
    for name, _, result, blog in procs:
        problems += scan_log(blog, name)
        try:
            r = json.loads(result.read_text())
        except (OSError, ValueError):
            problems.append(f"{name}: no result file")
            continue
        problems += [f"{name}: {f}" for f in r["failures"]]
        g = r["stats"].get("behaviours", {}).get("qa_chat_gate", {})
        print(f"[bot-test] chat gate {name}: typed={g.get('sent')} hints={g.get('hints')} "
              f"leaked={g.get('leaked')} talk_heard={r['stats'].get('chats_from_others')}")
    return [f"chat gate: {p}" for p in problems]


def run_restart(base_env: dict, transport: str, work: Path, names: list) -> list:
    """The restart: the main bots log back in to a fresh server on the same store."""
    d = work / "restart"
    d.mkdir()
    env = dict(base_env)
    port = free_port()
    stop_file = d / "stop"
    env.update({"AIMMO_PORT": str(port), "AIMMO_STOP_FILE": str(stop_file)})  # same data dir / database

    def snapshot(tag: str):
        out, log = d / f"{tag}.json", d / f"snapshot_{tag}.log"
        r = subprocess.run([GODOT, "--headless", "--path", str(GAME), "-s", "tests/bot_test/store_snapshot.gd", "--",
                            f"--out={out}", f"--names={','.join(names)}"],
                           stdout=open(log, "w"), stderr=subprocess.STDOUT, env=env, timeout=120)
        text = log.read_text(errors="replace")
        if r.returncode != 0 or not out.exists():
            return None, [f"could not snapshot the store ({tag}):\n{text}"]
        print("[bot-test] restart " + tag + ": " + (text.strip().splitlines() or [""])[-1])
        return json.loads(out.read_text()), scan_log(log, f"snapshot {tag}")

    before, problems = snapshot("before")
    if before is None:
        return [f"restart: {p}" for p in problems]
    log = d / "server.log"
    server = start_server(env, log, "--dev-commands", "--gloam=0")
    if server is None:
        return ["restart: server did not start on the same store"]
    problems += restart_check.log_problems(log.read_text(errors="replace"), before)
    procs = []
    for name in names:
        result, blog = d / f"{name}.json", d / f"{name}.log"
        cmd = bot_cmd(name, port, transport, RESTART_PLAY, result, "--expect-peers=0", "--single-login",
                      "--only-behaviour=qa_restart", f"--restart-expect={d / 'before.json'}")
        procs.append((name, subprocess.Popen(cmd, stdout=open(blog, "w"), stderr=subprocess.STDOUT, env=env), result, blog))
        time.sleep(0.3)
    for name, p, _, _ in procs:
        try:
            p.wait(timeout=RESTART_PLAY + 90)
        except subprocess.TimeoutExpired:
            p.kill()
            problems.append(f"{name}: hung and was killed")
    problems += stop_server(server, log, stop_file, "restarted server")
    finals = {}
    for name, _, result, blog in procs:
        problems += scan_log(blog, name)
        try:
            r = json.loads(result.read_text())
        except (OSError, ValueError):
            problems.append(f"{name}: no result file")
            continue
        problems += restart_check.bot_problems(name, r)
        if "final_position" in r["stats"]:
            finals[name] = r["stats"]["final_position"]
        s = r["stats"].get("behaviours", {}).get("qa_restart", {}) or {}
        print(f"[bot-test] restart {name}: " + " ".join(f"{k}={v}" for k, v in sorted(s.items())))
    after, found = snapshot("after")
    problems += found
    if after is not None:
        problems += restart_check.snapshot_problems(before, after, finals)
    benches, pieces = restart_check.counts(before)
    print(f"[bot-test] restart: {len(before.get('characters', {}))} characters, {benches} workbench(es), "
          f"{pieces} built piece(s) saved before; {len(problems)} problem(s)")
    return [f"restart: {p}" for p in problems]


def run_wipe(base_env: dict, transport: str, work: Path, run_tag: str) -> list:
    """The wipe in the middle: a server's island is wiped while two bots play (wipe_check)."""
    d = work / "wipe"
    d.mkdir()
    port = free_port()
    stop_file = d / "stop"
    env = dict(base_env)  # the same Postgres as every phase in CI: the world rows are its own
    env.update({"AIMMO_PORT": str(port), "AIMMO_STOP_FILE": str(stop_file), "AIMMO_DATA_DIR": str(d / "data")})
    log = d / "server.log"
    t0 = time.time()
    server = start_server(env, log, f"--world={WIPE_WORLD}", "--wipe=monthly", f"--wipe-in={WIPE_IN}",
                          "--dev-commands", "--gloam=0")
    if server is None:
        return ["wipe: server did not start"]
    print(f"[bot-test] wipe: server listening after {time.time() - t0:.1f}s, the wipe falls in {WIPE_IN}s")
    bots = [(f"bot{run_tag}_wipeOn", True, ["--expect-wipe=online", "--wipe-bench"]),
            (f"bot{run_tag}_wipeOff", False, ["--expect-wipe=offline"])]
    procs = []
    for name, online, extra in bots:
        result, blog = d / f"{name}.json", d / f"{name}.log"
        cmd = bot_cmd(name, port, transport, WIPE_PLAY, result, "--expect-peers=0", "--only-behaviour=qa_wipe", *extra)
        procs.append((name, online, subprocess.Popen(cmd, stdout=open(blog, "w"), stderr=subprocess.STDOUT, env=env), result, blog))
        time.sleep(0.3)
    problems = []
    for name, _, p, _, _ in procs:
        try:
            p.wait(timeout=WIPE_PLAY + 120)
        except subprocess.TimeoutExpired:
            p.kill()
            problems.append(f"{name}: hung and was killed")
    problems += stop_server(server, log, stop_file, "wipe server")
    text = log.read_text(errors="replace")
    problems += wipe_check.log_problems(text)
    before, benches = {}, 0
    for name, online, _, result, blog in procs:
        problems += scan_log(blog, name)
        try:
            r = json.loads(result.read_text())
        except (OSError, ValueError):
            problems.append(f"{name}: no result file")
            continue
        problems += wipe_check.bot_problems(name, r, online)
        row = r.get("stats", {}).get("behaviours", {}).get("qa_wipe", {}) or {}
        before[name] = row.get("pack_before", {})
        benches += 1 if row.get("bench") else 0
        st = r.get("stats", {})
        print(f"[bot-test] wipe {name}: warned={st.get('warned_at')} sent_off={st.get('wipe_line_at')} "
              f"logins={st.get('login_waits')} retries={st.get('rejoin_retries', 0)} "
              + " ".join(f"{k}={v}" for k, v in sorted(row.items())))
    old, new = wipe_check.worlds(text)
    if old is None or new is None:
        problems.append(f"could not tell the old and new islands from the log (old {old}, new {new})")
    else:
        out, slog = d / "after.json", d / "snapshot.log"
        r = subprocess.run([GODOT, "--headless", "--path", str(GAME), "-s", "tests/bot_test/wipe_snapshot.gd", "--",
                            f"--out={out}", f"--names={','.join(before)}", f"--old={old}", f"--new={new}"],
                           stdout=open(slog, "w"), stderr=subprocess.STDOUT, env=env, timeout=120)
        stext = slog.read_text(errors="replace")
        if r.returncode != 0 or not out.exists():
            problems.append(f"could not snapshot the store after the wipe:\n{stext}")
        else:
            print("[bot-test] wipe: " + (stext.strip().splitlines() or [""])[-1])
            problems += scan_log(slog, "wipe snapshot")
            problems += wipe_check.snapshot_problems(json.loads(out.read_text()), before, benches)
    print(f"[bot-test] wipe: islands {old} -> {new}, {benches} workbench(es) on the old one; {len(problems)} problem(s)")
    return [f"wipe: {p}" for p in problems]


def cap_log_problems(text: str, cap: int, leaver: str, waiter: str, stayers: list) -> list:
    """What the player-cap server's log must show: the cap was on, a login was turned away with
    the full count, the extra player got in only after one left, and nobody else left early."""
    problems = []
    lines = text.splitlines()
    if f"[server] player cap: {cap}" not in text:
        problems.append(f"the player-cap server did not start with a cap of {cap}")
    away = [i for i, l in enumerate(lines) if f"turned a login away: the world is full ({cap} / {cap})" in l]
    if not away:
        problems.append(f"no login was turned away with the world full ({cap} / {cap})")

    def first(pattern: str) -> int:
        return next((i for i, l in enumerate(lines) if re.search(pattern, l)), -1)

    left = first(rf"\[server\] {re.escape(leaver)} \(peer \d+\) left")
    joined = first(rf"\[server\] {re.escape(waiter)} logged in as peer")
    if left < 0:
        problems.append(f"{leaver} never left, so nobody made room")
    if joined < 0:
        problems.append(f"{waiter} never got in after a place opened")
    if left >= 0 and joined >= 0 and joined < left:
        problems.append(f"{waiter} got in before {leaver} left: the cap let one too many in")
    if away and left >= 0 and away[0] > left:
        problems.append(f"{waiter} was only turned away after {leaver} left: it never met a full world")
    if joined >= 0:
        for name in stayers:
            gone = first(rf"\[server\] {re.escape(name)} \(peer \d+\) left")
            if 0 <= gone < joined:
                problems.append(f"{name} left before {waiter} got in: a player inside was dropped")
    return problems


def run_player_cap(base_env: dict, transport: str, work: Path, run_tag: str) -> list:
    """The player-cap phase: a server capped at CAP_PLAYERS, filled, then one more bot."""
    cap_dir = work / "player_cap"
    cap_dir.mkdir()
    port = free_port()
    stop_file = cap_dir / "stop"
    env = dict(base_env)
    env.update({"AIMMO_PORT": str(port), "AIMMO_STOP_FILE": str(stop_file), "AIMMO_DATA_DIR": str(cap_dir / "data")})
    env.pop("MAX_PLAYERS", None)
    log = cap_dir / "server.log"
    server = start_server(env, log, f"--max-players={CAP_PLAYERS}", "--dev-commands=0", "--gloam=0")
    if server is None:
        return ["player cap: server did not start"]
    common = ["--only-behaviour=qa_player_cap", f"--player-cap={CAP_PLAYERS}", f"--expect-peers={CAP_PLAYERS - 1}"]
    procs = []

    def launch(name: str, play: float, *extra: str):
        result, blog = cap_dir / f"{name}.json", cap_dir / f"{name}.log"
        cmd = bot_cmd(name, port, transport, play, result, *common, *extra)
        procs.append((name, play, subprocess.Popen(cmd, stdout=open(blog, "w"), stderr=subprocess.STDOUT, env=env), result, blog))

    names = [f"bot{run_tag}_cap{i + 1}" for i in range(CAP_PLAYERS)]
    leaver, stayers, waiter = names[0], names[1:], f"bot{run_tag}_capwait"
    for i, name in enumerate(names):
        launch(name, CAP_LEAVER_PLAY if i == 0 else CAP_INSIDE_PLAY, "--single-login")
        time.sleep(0.3)
    problems = []
    # The waiter only knocks once the world is really full.
    deadline = time.time() + 60
    while log.read_text(errors="replace").count(" logged in as peer ") < CAP_PLAYERS:
        if time.time() > deadline or server.poll() is not None:
            problems.append(f"the {CAP_PLAYERS} bots never all logged in")
            break
        time.sleep(0.2)
    full_at = time.time()
    launch(waiter, CAP_WAITER_PLAY, "--single-login", "--retry-when-full")
    for name, play, p, _, _ in procs:
        try:
            p.wait(timeout=max(1.0, play + 120 - (time.time() - full_at)))
        except subprocess.TimeoutExpired:
            p.kill()
            problems.append(f"{name}: hung and was killed")
    problems += stop_server(server, log, stop_file, "player-cap server")
    problems += cap_log_problems(log.read_text(errors="replace"), CAP_PLAYERS, leaver, waiter, stayers)
    for name, _, _, result, blog in procs:
        problems += scan_log(blog, name)
        try:
            r = json.loads(result.read_text())
        except (OSError, ValueError):
            problems.append(f"{name}: no result file")
            continue
        problems += [f"{name}: {f}" for f in r["failures"]]
        s = r["stats"]
        c = s.get("behaviours", {}).get("qa_player_cap", {})
        if name == waiter:
            if s.get("full_refusals", 0) < 1:
                problems.append(f"{waiter}: was never turned away by the full world")
            print(f"[bot-test] player cap {waiter}: refused={s.get('full_refusals')} text={s.get('full_text')!r} "
                  f"admitted_after={s.get('admitted_at')}s peers_seen={s.get('max_peers_seen')} "
                  f"most_players={c.get('max_players_seen')}")
        elif s.get("full_refusals", 0) or c.get("refusals", 0):
            problems.append(f"{name}: was turned away although it was one of the first {CAP_PLAYERS}")
    return [f"player cap: {p}" for p in problems]


def night_clock_offset(now_unix: float, at_fraction: float = NIGHT_AT_FRACTION) -> float:
    """The --clock-offset (world seconds, >= 0) that puts the server's clock at `at_fraction` of the day now."""
    frac = ((now_unix - WORLD_EPOCH_UNIX) / DAY_SECONDS + START_FRACTION) % 1.0
    return ((at_fraction - frac) % 1.0) * DAY_SECONDS


def night_log_problems(text: str) -> list:
    """What the night server's log must say: walkers on, night on the clock, and a real fight."""
    problems = []
    if "[server] gloam: on" not in text:
        problems.append("the night server did not start with walkers rising")
    if not re.search(r"^\[server\] world clock: .*\(night\)$", text, re.M):
        problems.append("the night server's clock is not at night")
    if not re.search(r"^\[gloam\] night round \d+: the dead are rising", text, re.M):
        problems.append("the night server never said a round's wave started")
    if not re.search(r"^\[gloam\] night round \d+ is over: a lull", text, re.M):
        problems.append("the night never crossed from a wave into a lull")
    # A sprinter's grab logs as "swiped" and a parried one as "'s grab on ... was parried": both
    # are a walker reaching someone, so a night where only sprinters got close still counts.
    if not re.search(r"^\[gloam\] walker \d+(?: grabbed | swiped |'s grab on )", text, re.M):
        problems.append("no walker grabbed anyone all night")
    if not re.search(r"^\[gloam\] \S+ put walker \d+ down", text, re.M):
        problems.append("nobody put a walker down all night")
    return problems


def island_log_problems(text: str, spec: str) -> list:
    """What an island server's log must say: it built the island `spec` (seed:gen:size) asked for."""
    seed, gen, size = (int(float(p)) for p in spec.split(":"))
    want = f"[server] world: kingdom seed {seed}, {size} m (gen {gen})"
    if want not in text:
        return [f"the server did not build island {spec} (no line starting {want!r})"]
    return []


def island_bot_problems(name: str, r: dict) -> list:
    """One island bot's verdict: its own failures, and every login answered in time."""
    problems = [f"{name}: {f}" for f in r.get("failures", [])]
    waits = r.get("stats", {}).get("login_waits", [])
    if not waits:
        problems.append(f"{name}: no login was timed")
    for w in waits:
        if w > ISLAND_LOGIN_MAX:
            problems.append(f"{name}: a login took {w:.1f}s, over {ISLAND_LOGIN_MAX:.0f}s")
    return problems


def run_island(base_env: dict, transport: str, work: Path, run_tag: str) -> list:
    """The island phase: ISLAND_WAVES one after another, each wave's islands side by side."""
    problems = []
    for wave in ISLAND_WAVES:
        problems += run_island_wave(wave, base_env, transport, work, run_tag)
    return problems


def run_island_wave(islands: list, base_env: dict, transport: str, work: Path, run_tag: str) -> list:
    """One server per island spec, side by side, bots washing up and making an axe."""
    runs = []
    for spec, count in islands:
        tag = "v" + spec.split(":")[1]
        d = work / f"island_{tag}"
        d.mkdir()
        port = free_port()
        env = dict(base_env)
        env.update({"AIMMO_PORT": str(port), "AIMMO_STOP_FILE": str(d / "stop"), "AIMMO_DATA_DIR": str(d / "data")})
        log = d / "server.log"
        t0 = time.time()
        server = start_server(env, log, f"--world={spec}", "--dev-commands=0", "--gloam=0")
        if server is None:
            return [f"island {spec}: server did not start"]
        print(f"[bot-test] island {spec}: server listening after {time.time() - t0:.1f}s")
        runs.append((spec, count, tag, d, port, env, server, log))
    # Bots only once every island server is up: a server still building its world starves the
    # others' CPU and times out bots already playing on the first.
    for spec, count, tag, d, port, env, server, log in runs:
        deadline = time.time() + 60.0
        while "resource nodes:" not in log.read_text(errors="replace") and time.time() < deadline:
            time.sleep(0.5)
    started = []
    for spec, count, tag, d, port, env, server, log in runs:
        procs = []
        for i in range(count):
            name = f"bot{run_tag}_i{tag[1:]}n{i + 1}"  # at most 16 characters
            result, blog = d / f"{name}.json", d / f"{name}.log"
            cmd = bot_cmd(name, port, transport, ISLAND_PLAY, result,
                          "--only-behaviour=gameplay_starting_beach,qa_island,world_market_town,gameplay_ruin_walls,gameplay_solid_beach,gameplay_solid_palms", "--island")
            procs.append((name, subprocess.Popen(cmd, stdout=open(blog, "w"), stderr=subprocess.STDOUT, env=env), result, blog))
            time.sleep(0.3)
        started.append((spec, server, log, d / "stop", procs))
    problems = []
    for spec, server, log, stop_file, procs in started:
        found = []
        for name, p, _, _ in procs:
            try:
                p.wait(timeout=ISLAND_PLAY + 90)
            except subprocess.TimeoutExpired:
                p.kill()
                found.append(f"{name}: hung and was killed")
        found += stop_server(server, log, stop_file, "island server")
        found += island_log_problems(log.read_text(errors="replace"), spec)
        slowest = 0.0
        for name, _, result, blog in procs:
            found += scan_log(blog, name)
            try:
                r = json.loads(result.read_text())
            except (OSError, ValueError):
                found.append(f"{name}: no result file")
                continue
            found += island_bot_problems(name, r)
            slowest = max([slowest] + r["stats"].get("login_waits", []))
            q = r["stats"].get("behaviours", {}).get("qa_island", {})
            print(f"[bot-test] island {spec} {name}: first_reward={q.get('first_reward_s')}s axe={q.get('axe_made_s')}s "
                  f"kept={q.get('axe_kept')} gathers={q.get('gathers')} refusals={q.get('refusals')} "
                  f"logins={r['stats'].get('login_waits')}")
        print(f"[bot-test] island {spec}: {len(procs)} bots, slowest login {slowest:.2f}s")
        problems += [f"island {spec}: {f}" for f in found]
    return problems


def run_night(base_env: dict, transport: str, work: Path, run_tag: str, night_out: dict | None = None) -> list:
    """The night phase: a server at midnight with natural rising, NIGHT_BOTS bots fighting walkers."""
    night = work / "night"
    night.mkdir()
    port = free_port()
    stop_file = night / "stop"
    env = dict(base_env)
    env.update({"AIMMO_PORT": str(port), "AIMMO_STOP_FILE": str(stop_file), "AIMMO_DATA_DIR": str(night / "data")})
    log = night / "server.log"
    armed_name = f"bot{run_tag}_night1"
    worn_name = f"bot{run_tag}_night2"
    fallen_name = f"bot{run_tag}_night{NIGHT_BOTS}"
    seeded = seed_armed(env, night, armed_name, NIGHT_ARMED) + seed_armed(
        env, night, worn_name, NIGHT_ARMED, NIGHT_WORN_LEFT, NIGHT_REPAIR, NIGHT_REPAIR_LEFT) + seed_armed(
        env, night, fallen_name, "fists", carry=NIGHT_FALL_CARRY)
    if seeded:
        return [f"night: {p}" for p in seeded]
    offset = night_clock_offset(time.time())
    server = start_server(env, log, "--dev-commands=0", "--gloam=1", f"--clock-offset={offset:.0f}")
    if server is None:
        return ["night: server did not start"]
    procs = []
    for i in range(NIGHT_BOTS):
        name = f"bot{run_tag}_night{i + 1}"
        result, blog = night / f"{name}.json", night / f"{name}.log"
        armed = [f"--armed={NIGHT_ARMED}"] if name == armed_name else []
        if name == worn_name:
            armed = [f"--armed={NIGHT_ARMED}", f"--worn={NIGHT_WORN_LEFT}", f"--repair={NIGHT_REPAIR}"]
        if name == fallen_name:
            armed = ["--fall", "--single-login"]
        cmd = bot_cmd(name, port, transport, NIGHT_PLAY, result, "--only-behaviour=qa_night_walkers", "--night-walkers",
                      *armed)
        procs.append((name, subprocess.Popen(cmd, stdout=open(blog, "w"), stderr=subprocess.STDOUT, env=env), result, blog))
        time.sleep(0.3)
    problems = []
    for name, p, _, _ in procs:
        try:
            p.wait(timeout=NIGHT_PLAY + 90)
        except subprocess.TimeoutExpired:
            p.kill()
            problems.append(f"{name}: hung and was killed")
    problems += stop_server(server, log, stop_file, "night server")
    problems += night_log_problems(log.read_text(errors="replace"))
    night_rows = {}
    for name, _, result, blog in procs:
        problems += scan_log(blog, name)
        try:
            r = json.loads(result.read_text())
        except (OSError, ValueError):
            problems.append(f"{name}: no result file")
            continue
        problems += [f"{name}: {f}" for f in r["failures"]]
        n = r["stats"].get("behaviours", {}).get("qa_night_walkers", {})
        night_rows[name] = n
        print(f"[bot-test] night {name}: seen={n.get('seen')} hunted={n.get('hunted')} heavies={n.get('heavies')} "
              f"hits={n.get('hits')} downs={n.get('downs')} grabs={n.get('grabs')} sprinters={n.get('sprinters')} "
              f"knockdowns={n.get('knockdowns')} refusals={n.get('refusals')} weapons={n.get('weapons')} "
              f"defence={n.get('defence')} guard_refused={n.get('block_refusals')} dodge_refused={n.get('dodge_refusals')}")
    if len(night_rows) == len(procs):
        tally = blows_per_down(night_rows)
        print("[bot-test] night blows a walker: " + ", ".join(
            f"{w} {t['per_down'] if t['per_down'] is not None else '-'} ({t['blows']} blows, {t['downs']} down; "
            f"alone {t['solo_blows']} blows, {t['solo_downs']} down)"
            for w, t in sorted(tally.items())))
        problems += armed_night_problems(night_rows, NIGHT_ARMED)
        w = night_rows.get(worn_name, {})
        ww = w.get("wear") or {}
        print(f"[bot-test] night wear: {worn_name} carried a {NIGHT_ARMED} {NIGHT_WORN_LEFT} blows from breaking; "
              f"cracked at login {ww.get('told_cracked')}, broke {ww.get('broke')} after "
              f"{ww.get('blows_before_break')} blows, swings after {ww.get('swings_after_break')}, "
              f"knockdowns {w.get('knockdowns')}")
        problems += worn_night_problems(w, NIGHT_ARMED, NIGHT_WORN_LEFT)
        rp = w.get("repair") or {}
        print(f"[bot-test] night repair: {worn_name} carried a {NIGHT_REPAIR} {NIGHT_REPAIR_LEFT} uses from breaking; "
              f"cracked at login {rp.get('told_cracked')}, lull from {rp.get('lull_at')} s ({rp.get('lull_secs')} s played), walk to the bench "
              f"{rp.get('walk_secs')} s, asked {rp.get('asked')}, refused {rp.get('refused')}, repaired at "
              f"{rp.get('repaired_at')} s (left after {rp.get('left_after')}), lost to the sack {rp.get('lost')}")
        problems += repair_night_problems(w, NIGHT_REPAIR)
        for name, row in sorted(night_rows.items()):
            sk = row.get("sack")
            if sk:
                print(f"[bot-test] night sack: {name}{' (the fallen bot)' if name == fallen_name else ''} dropped "
                      f"{sk.get('dropped')} (last at {sk.get('fell_at')} s), {sk.get('lull_secs')} s of lull with it out, "
                      f"set off at {sk.get('set_off_at')} s, walk {sk.get('walk_secs')} s, opened {sk.get('opened')}, "
                      f"refused {sk.get('refused')}, took back {sk.get('fetched')} at {sk.get('fetched_at')} s "
                      f"(pack grew {sk.get('grew')})")
        problems += sack_night_problems(night_rows.get(fallen_name, {}))
        d = night_defence(night_rows)
        print("[bot-test] night defence: " + ", ".join(
            f"{k} {t['tries']} tried (" + ", ".join(f"{o} {t[o]}" for o in DEFENCE_OUTCOMES) + ")"
            for k, t in sorted(d.items()) if k != "vs_sprinter")
            + "; against sprinters: " + ", ".join(f"{o} {d['vs_sprinter'][o]}" for o in DEFENCE_OUTCOMES))
        problems += defence_problems(night_rows)
        if night_out is not None:  # the fight's numbers for the fun report (qa follow-up from #328)
            night_out.update(fun_report.night_summary(len(night_rows), tally, d))
    return [f"night: {p}" for p in problems]


def basics_problems(row: dict) -> list:
    """The basics bot's verdict beyond its own failures: every step played, in order of time."""
    steps = row.get("steps") or {}
    problems = []
    if not steps:
        return ["the basics bot reported no steps"]
    # The fight may come on the way (a walker out in the open) as well as at the ruin, but
    # never before the club is in hand; every other step comes in its order.
    times = [steps[k] for k in fun_report.BASICS_STEPS if k in steps and k != "fight"]
    if times != sorted(times):
        problems.append(f"the steps came out of order: {steps}")
    if "fight" in steps and "weapon" in steps and steps["fight"] < steps["weapon"]:
        problems.append(f"put a Zombai down before the club was in hand: {steps}")
    # A step the bot skipped for a reason it reports (the hunt from a landing with no herd in
    # reach) is not missing; the reason goes in the fun report.
    skipped = row.get("skipped") or {}
    missing = [k for k in fun_report.BASICS_STEPS if k not in steps and k not in skipped]
    if missing:
        problems.append(f"never got to {', '.join(missing)} ({row.get('why') or 'ran out of time'})")
    return problems


def run_basics(base_env: dict, transport: str, work: Path, run_tag: str, basics_out: dict | None = None) -> list:
    """The basics run: one fresh bot, the next wipe's island (v4), the Zombai out, played end to end."""
    d = work / "basics"
    d.mkdir()
    port = free_port()
    stop_file = d / "stop"
    env = dict(base_env)
    env.update({"AIMMO_PORT": str(port), "AIMMO_STOP_FILE": str(stop_file), "AIMMO_DATA_DIR": str(d / "data")})
    log = d / "server.log"
    offset = night_clock_offset(time.time(), BASICS_AT_FRACTION)
    server = start_server(env, log, f"--world={BASICS_WORLD}", "--dev-commands=0", "--gloam=1",
                          f"--clock-offset={offset:.0f}", f"--hunger-start={BASICS_HUNGER}")
    if server is None:
        return ["basics: server did not start"]
    deadline = time.time() + 60.0
    while "resource nodes:" not in log.read_text(errors="replace") and time.time() < deadline:
        time.sleep(0.5)
    name = f"bot{run_tag}_basics"
    result, blog = d / f"{name}.json", d / f"{name}.log"
    cmd = bot_cmd(name, port, transport, BASICS_PLAY, result, "--only-behaviour=qa_basics_run", "--basics",
                  "--single-login")
    p = subprocess.Popen(cmd, stdout=open(blog, "w"), stderr=subprocess.STDOUT, env=env)
    problems = []
    try:
        p.wait(timeout=BASICS_PLAY + 90)
    except subprocess.TimeoutExpired:
        p.kill()
        problems.append(f"{name}: hung and was killed")
    problems += stop_server(server, log, stop_file, "basics server")
    problems += island_log_problems(log.read_text(errors="replace"), BASICS_WORLD)
    problems += scan_log(blog, name)
    try:
        r = json.loads(result.read_text())
    except (OSError, ValueError):
        return [f"basics: {p}" for p in problems + [f"{name}: no result file"]]
    problems += [f"{name}: {f}" for f in r.get("failures", [])]
    row = r.get("stats", {}).get("behaviours", {}).get("qa_basics_run", {})
    print(f"[bot-test] basics run {name}: ruin={row.get('ruin')} steps={row.get('steps')} "
          f"gathers={row.get('gathers')} detours={row.get('detours')} swings={row.get('swings')} "
          f"struck={row.get('struck')} downs={row.get('downs')} found={row.get('found')!r} "
          f"placed={row.get('placed')} place_refusals={row.get('place_refusals')} ate={row.get('ate')!r} "
          f"hunger={row.get('hunger')} shots={row.get('shots')} arrow_hits={row.get('arrow_hits')} "
          f"blocked_lines={row.get('blocked_lines')} grazers_seen={row.get('grazers_seen')} "
          f"herds_tried={row.get('herds_tried')} skipped={row.get('skipped')} hunted={row.get('hunted')!r} cooked={row.get('cooked')!r} "
          f"refusals={row.get('refusals')} why={row.get('why')!r}")
    if not r.get("failures") and "eat" in (row.get("steps") or {}):
        problems += run_basics_night(env, transport, d, name, row)
    if not r.get("failures"):
        problems += basics_problems(row)
    if basics_out is not None:
        basics_out.update(fun_report.basics_summary(row))
    return [f"basics: {p}" for p in problems]


def island_fall_problems(row: dict) -> list:
    """The island fall bot's verdict beyond its own failures (gameplay_island_sack's "sack" stat):
    it was knocked down and took its sack back. The behaviour itself fails a missing s2c_sack, a
    come-to in a ruin, in the water or too far off, a refused or unanswered search, and a pack that
    didn't grow."""
    sk = row.get("sack")
    if not sk:
        return ["the island fall bot reported no sack story"]
    if int(sk.get("fell", 0)) == 0:
        return [f"never knocked down (ruin {sk.get('ruin')!r}, met {sk.get('met')!r}, lured {sk.get('lured_m')} m, "
                f"ended at the {sk.get('step')!r} step)"]
    if int(sk.get("fetched", 0)) == 0:
        return [f"fell {sk.get('fell')} times (first at {sk.get('fell_at')} s) but never took its sack back "
                f"(came to {sk.get('came_to_m')} m off, walk {sk.get('walk_secs')} s, waited {sk.get('waited_secs')} s "
                f"for a Zombai over it, opened {sk.get('opened')}, ended at the {sk.get('step')!r} step)"]
    return []


def start_island_fall(base_env: dict, transport: str, work: Path, run_tag: str) -> dict:
    """Starts the island fall phase (its server and bot) and returns what finish_island_fall needs;
    {"problems": [...]} alone if it could not start."""
    d = work / "island_fall"
    d.mkdir()
    port = free_port()
    stop_file = d / "stop"
    env = dict(base_env)
    env.update({"AIMMO_PORT": str(port), "AIMMO_STOP_FILE": str(stop_file), "AIMMO_DATA_DIR": str(d / "data")})
    name = f"bot{run_tag}_fall"
    problems = seed_armed(env, d, name, "fists", carry=ISLAND_FALL_CARRY, world=BASICS_WORLD)
    if problems:
        return {"problems": [f"island fall: {p}" for p in problems]}
    log = d / "server.log"
    offset = night_clock_offset(time.time(), BASICS_AT_FRACTION)
    server = start_server(env, log, f"--world={BASICS_WORLD}", "--dev-commands=0", "--gloam=1",
                          f"--clock-offset={offset:.0f}")
    if server is None:
        return {"problems": ["island fall: server did not start"]}
    deadline = time.time() + 60.0
    while "resource nodes:" not in log.read_text(errors="replace") and time.time() < deadline:
        time.sleep(0.5)
    result, blog = d / f"{name}.json", d / f"{name}.log"
    cmd = bot_cmd(name, port, transport, ISLAND_FALL_PLAY, result, "--only-behaviour=gameplay_island_sack",
                  "--island-fall", "--single-login")
    bot = subprocess.Popen(cmd, stdout=open(blog, "w"), stderr=subprocess.STDOUT, env=env)
    return {"problems": [], "server": server, "bot": bot, "log": log, "blog": blog, "result": result,
            "stop_file": stop_file, "name": name}


def finish_island_fall(h: dict) -> list:
    """Waits for the island fall bot, stops its server and gives the phase's verdict."""
    problems = list(h.get("problems", []))
    if "bot" not in h:
        return problems
    name = h["name"]
    found = []
    try:
        h["bot"].wait(timeout=ISLAND_FALL_PLAY + 90)
    except subprocess.TimeoutExpired:
        h["bot"].kill()
        found.append(f"{name}: hung and was killed")
    found += stop_server(h["server"], h["log"], h["stop_file"], "island fall server")
    found += island_log_problems(h["log"].read_text(errors="replace"), BASICS_WORLD)
    found += scan_log(h["blog"], name)
    try:
        r = json.loads(h["result"].read_text())
    except (OSError, ValueError):
        return problems + [f"island fall: {p}" for p in found + [f"{name}: no result file"]]
    found += [f"{name}: {f}" for f in r.get("failures", [])]
    row = r.get("stats", {}).get("behaviours", {}).get("gameplay_island_sack", {})
    falls = re.findall(r"^\[combat\] .* was knocked down at .*$", h["log"].read_text(errors="replace"), re.M)
    print(f"[bot-test] island fall {name}: sack={json.dumps(row.get('sack'))} detours={row.get('detours')} calls={row.get('calls')} stalls={row.get('stalls')}")
    for line in falls[:3]:
        print(f"[bot-test]   {line}")
    if not r.get("failures"):
        found += island_fall_problems(row)
    return problems + [f"island fall: {p}" for p in found]


def basics_night_log_problems(text: str) -> list:
    """What the first night's server log must say: walkers on, and round 1's wave come and gone."""
    problems = []
    if "[server] gloam: on" not in text:
        problems.append("the night server did not start with walkers rising")
    if not re.search(r"^\[gloam\] night round 1: the dead are rising", text, re.M):
        problems.append("round 1's wave never started")
    if not re.search(r"^\[gloam\] night round 1 is over: a lull", text, re.M):
        problems.append("round 1's wave never turned to a lull")
    return problems


def merge_night(row: dict, night_row: dict) -> None:
    """Puts the night leg's steps into the day row as seconds played since washing up: the day's
    last step plus seconds into the night leg (the jump to dusk isn't play). Its stats go under
    "first_night"."""
    steps = row.setdefault("steps", {})
    day_end = max([float(v) for v in steps.values() if isinstance(v, (int, float))] or [0.0])
    for k, v in (night_row.get("steps") or {}).items():
        steps[k] = round(day_end + float(v), 1)
    if night_row.get("why") and not row.get("why"):
        row["why"] = night_row["why"]
    row["first_night"] = {k: night_row.get(k) for k in ("downs", "came", "seen", "calls", "new_camp", "at_fire_left", "swings", "struck",
                                                    "fire_before_wave", "gathers", "place_refusals")}


def run_basics_night(base_env: dict, transport: str, d: Path, name: str, row: dict) -> list:
    """The basics run, part 3: the day's bot back on the same save at dusk, through round 1 by its fire."""
    port = free_port()
    stop_file = d / "stop_night"
    env = dict(base_env)
    env.update({"AIMMO_PORT": str(port), "AIMMO_STOP_FILE": str(stop_file), "AIMMO_DATA_DIR": str(d / "data")})
    log = d / "server_night.log"
    offset = night_clock_offset(time.time(), BASICS_NIGHT_AT_FRACTION)
    server = start_server(env, log, f"--world={BASICS_WORLD}", "--dev-commands=0", "--gloam=1",
                          f"--clock-offset={offset:.0f}")
    if server is None:
        return ["the first night's server did not start"]
    deadline = time.time() + 60.0
    while "resource nodes:" not in log.read_text(errors="replace") and time.time() < deadline:
        time.sleep(0.5)
    result, blog = d / f"{name}_night.json", d / f"{name}_night.log"
    cmd = bot_cmd(name, port, transport, BASICS_NIGHT_PLAY, result, "--only-behaviour=qa_basics_night",
                  "--basics-night", "--single-login")
    p = subprocess.Popen(cmd, stdout=open(blog, "w"), stderr=subprocess.STDOUT, env=env)
    problems = []
    try:
        p.wait(timeout=BASICS_NIGHT_PLAY + 90)
    except subprocess.TimeoutExpired:
        p.kill()
        problems.append(f"{name} (night): hung and was killed")
    problems += stop_server(server, log, stop_file, "first night's server")
    problems += island_log_problems(log.read_text(errors="replace"), BASICS_WORLD)
    problems += scan_log(blog, f"{name} (night)")
    try:
        r = json.loads(result.read_text())
    except (OSError, ValueError):
        return problems + [f"{name} (night): no result file"]
    problems += [f"{name} (night): {f}" for f in r.get("failures", [])]
    night_row = r.get("stats", {}).get("behaviours", {}).get("qa_basics_night", {})
    print(f"[bot-test] basics run {name}, the first night: steps={night_row.get('steps')} "
          f"gathers={night_row.get('gathers')} place_refusals={night_row.get('place_refusals')} "
          f"fire_before_wave={night_row.get('fire_before_wave')} came={night_row.get('came')} "
          f"new_camp={night_row.get('new_camp')} seen={night_row.get('seen')} nearest_seen={night_row.get('nearest_seen')} calls={night_row.get('calls')} "
          f"downs={night_row.get('downs')} swings={night_row.get('swings')} struck={night_row.get('struck')} "
          f"at_fire_left={night_row.get('at_fire_left')} why={night_row.get('why')!r}")
    if "night" in (night_row.get("steps") or {}):
        problems += basics_night_log_problems(log.read_text(errors="replace"))
    merge_night(row, night_row)
    return problems


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bots", type=int, default=8)
    ap.add_argument("--duration", type=float, default=180.0, help="seconds each bot plays")
    ap.add_argument("--transport", default=os.environ.get("AIMMO_TRANSPORT", "enet"), choices=["enet", "websocket"])
    ap.add_argument("--keep", action="store_true", help="keep the work directory")
    ap.add_argument("--fun-check", action="store_true",
                    help="fail on fun-metric limits and regressions against the baseline")
    ap.add_argument("--fun-baseline", default=str(fun_report.BASELINE), help="baseline JSON for --fun-check")
    ap.add_argument("--perf-check", action="store_true",
                    help="fail when server CPU, tick rate, memory or bandwidth break perf_budget.json")
    ap.add_argument("--perf-budget", default=str(perf_report.BUDGET), help="budget JSON for --perf-check")
    ap.add_argument("--no-tool-gate", action="store_true", help="skip the tier-2 tool-gate check")
    ap.add_argument("--no-craft-haul", action="store_true", help="skip the craft-haul check (crafting at the bench)")
    ap.add_argument("--no-chat-gate", action="store_true", help="skip the chat-gate phase (dev commands off)")
    ap.add_argument("--no-player-cap", action="store_true", help="skip the player-cap phase (a full world of 8)")
    ap.add_argument("--no-night", action="store_true", help="skip the night phase (walkers rising on their own)")
    ap.add_argument("--no-island", action="store_true", help="skip the island phase (the generated islands)")
    ap.add_argument("--no-basics", action="store_true", help="skip the basics run (one bot's first hour, end to end)")
    ap.add_argument("--no-restart", action="store_true",
                    help="skip the restart (the main bots log back in to a fresh server on the same store)")
    ap.add_argument("--no-wipe", action="store_true",
                    help="skip the wipe in the middle (a server's island is wiped while two bots play)")
    ap.add_argument("--no-island-fall", action="store_true",
                    help="skip the island fall (a bot knocked down at a ruin walks back for its sack)")
    a = ap.parse_args()

    work = Path(tempfile.mkdtemp(prefix="aimmo-bot-test-"))
    port = free_port()
    stop_file = work / "stop"
    env = dict(os.environ)
    env.update({"AIMMO_PORT": str(port), "AIMMO_TRANSPORT": a.transport,
                "AIMMO_STOP_FILE": str(stop_file), "AIMMO_DATA_DIR": str(work / "data")})
    storage = "postgres" if env.get("DATABASE_URL") else "json"
    print(f"[bot-test] {a.bots} bots x {a.duration:.0f}s over {a.transport}, storage={storage}, port={port}, work={work}")

    server_log = work / "server.log"
    t0 = time.time()
    run_tag = str(int(t0))[-5:]
    gate_node = -1
    problems = []
    tool_gate = a.duration >= gather_report.LONG_RUN and not a.no_tool_gate
    if tool_gate:
        # Seeded while nothing else has storage open (the JSON store keeps the file in memory).
        gate_node, seed_problems = seed_veteran(env, work, f"bot{run_tag}_vet")
        problems += seed_problems
    craft_haul = a.duration >= gather_report.LONG_RUN and not a.no_craft_haul
    if craft_haul:
        problems += seed_crafter(env, work, f"bot{run_tag}_crafter")
    # Behaviours type slash commands (dev tools); the public server runs without the flag.
    server = start_server(env, server_log, "--dev-commands", "--gloam=0")
    if server is None:
        print("[bot-test] FAIL: server did not start")
        return 1

    # The server's own resources while the main bots play (not the probe/pair/gate phases after).
    sampler = PerfSampler(server.pid, port, a.transport == "websocket")
    sampler.start()
    bots = []
    for i in range(a.bots):
        name = f"bot{run_tag}_{i + 1}"
        result = work / f"{name}.json"
        log = work / f"{name}.log"
        cmd = [GODOT, "--headless", "--path", str(GAME), "--", "--bot", f"--name={name}",
               f"--password=pw-{name}", f"--address=127.0.0.1:{port}", f"--transport={a.transport}",
               f"--duration={a.duration}", f"--result={result}", f"--expect-peers={a.bots - 1}"]
        p = subprocess.Popen(cmd, stdout=open(log, "w"), stderr=subprocess.STDOUT, env=env)
        bots.append((name, p, result, log))
        time.sleep(0.3)

    hard_deadline = time.time() + a.duration + 120
    for name, p, _, _ in bots:
        try:
            p.wait(timeout=max(1, hard_deadline - time.time()))
        except subprocess.TimeoutExpired:
            p.kill()
            problems.append(f"{name}: hung and was killed")
        if server.poll() is not None:
            problems.append(f"server exited early with code {server.returncode}")
            break

    perf_samples = sampler.stop()

    # Real gathering across the run, then the respawn probe while the server is still up.
    rows = {}
    for name, _, result, _ in bots:
        try:
            rows[name] = json.loads(result.read_text())["stats"]
        except (OSError, ValueError, KeyError):
            pass
    if rows:
        print("[bot-test] gathering: " + gather_report.summary(rows))
    problems += [f"gathering: {g}" for g in gather_report.check(rows, a.duration, a.bots)]
    pair_bots = []
    if a.duration >= gather_report.LONG_RUN and server.poll() is None and rows:
        # Picked as of when the probe will actually start: the pair, gate and haul bots below are
        # launched first (a second apart, about 5 s in all), and a pick made as of now could be
        # only a few seconds from respawning by then, back before the probe has logged in.
        pick = gather_report.pick_probe(rows, time.time() + PROBE_LAUNCH)
        # The pair goes first and never touches the probe's node; it plays while the probe waits.
        avoid = [f"--pair-avoid={pick[0]}"] if pick else []
        lead = f"bot{run_tag}_pairA"
        size = f"--pair-size={gather_report.GROUP_SIZE}"
        group = [(lead, ["--gather-pair=lead", size, *avoid])]
        group += [(f"bot{run_tag}_pair{c}", ["--gather-pair=follow", size, f"--pair-leader={lead}"])
                  for c in "BCDEFG"[:gather_report.GROUP_SIZE - 1]]
        for name, extra in group:
            result = work / f"{name}.json"
            log = work / f"{name}.log"
            cmd = bot_cmd(name, port, a.transport, PAIR_PLAY, result, "--expect-peers=0",
                          "--only-behaviour=qa_gather_ledger", *extra)
            pair_bots.append((name, subprocess.Popen(cmd, stdout=open(log, "w"), stderr=subprocess.STDOUT, env=env), result, log))
            time.sleep(1.0)
        gate_bots = []
        if gate_node >= 0:
            fresh = f"bot{run_tag}_gate"
            for name, extra in ((fresh, ["--tool-gate=fresh"]),
                                (f"bot{run_tag}_vet", ["--tool-gate=veteran", f"--gate-partner={fresh}"])):
                result = work / f"{name}.json"
                log = work / f"{name}.log"
                cmd = bot_cmd(name, port, a.transport, TOOL_GATE_PLAY, result, "--expect-peers=0",
                              "--only-behaviour=qa_tool_gate", f"--gate-node={gate_node}", *extra)
                gate_bots.append((name, subprocess.Popen(cmd, stdout=open(log, "w"), stderr=subprocess.STDOUT, env=env), result, log))
                time.sleep(0.5)
        haul_bots = []
        if craft_haul:
            name = f"bot{run_tag}_crafter"
            result = work / f"{name}.json"
            log = work / f"{name}.log"
            cmd = bot_cmd(name, port, a.transport, CRAFT_HAUL_PLAY, result, "--expect-peers=0",
                          "--only-behaviour=client_craft_window", "--craft-haul")
            haul_bots.append((name, subprocess.Popen(cmd, stdout=open(log, "w"), stderr=subprocess.STDOUT, env=env), result, log))
        if pick is None:
            if any(_ledger(s).get("depleted") for s in rows.values()):
                problems.append("gathering: every emptied node came back during the run, none left for the respawn probe")
        else:
            node, due = pick
            wait = due - gather_report.PROBE_LEAD - time.time()
            if wait > MAX_PROBE_WAIT:
                problems.append(f"gathering: the next node back (#{node}) is {wait:.0f}s away, over the probe's {MAX_PROBE_WAIT:.0f}s limit")
            else:
                print(f"[bot-test] respawn probe: node {node} due back in {due - time.time():.0f}s, probe starts in {max(0, wait):.0f}s")
                time.sleep(max(0.0, wait))
                name = f"bot{run_tag}_probe"
                result = work / f"{name}.json"
                log = work / f"{name}.log"
                dur = due - time.time() + PROBE_PLAY
                cmd = bot_cmd(name, port, a.transport, dur, result, "--expect-peers=0",
                              "--only-behaviour=qa_gather_ledger", f"--gather-probe={node}", f"--probe-due={due:.3f}")
                p = subprocess.Popen(cmd, stdout=open(log, "w"), stderr=subprocess.STDOUT, env=env)
                try:
                    p.wait(timeout=dur + 90)
                except subprocess.TimeoutExpired:
                    p.kill()
                    problems.append(f"{name}: hung and was killed")
                bots.append((name, p, result, log))
        pair_rows = {}
        for name, p, result, log in pair_bots:
            try:
                p.wait(timeout=PAIR_PLAY + 90)
            except subprocess.TimeoutExpired:
                p.kill()
                problems.append(f"{name}: hung and was killed")
            bots.append((name, p, result, log))
            try:
                pair_rows[name] = json.loads(result.read_text())["stats"]
            except (OSError, ValueError, KeyError):
                pass
        problems += [f"gathering: {g}" for g in gather_report.check_pair(pair_rows)]
        for name, p, result, log in gate_bots:
            try:
                p.wait(timeout=TOOL_GATE_PLAY + 90)
            except subprocess.TimeoutExpired:
                p.kill()
                problems.append(f"{name}: hung and was killed")
            bots.append((name, p, result, log))
            try:
                g = json.loads(result.read_text())["stats"]["behaviours"]["qa_tool_gate"].get("gate")
                print(f"[bot-test] tool gate (node {gate_node}): {name} {g}")
            except (OSError, ValueError, KeyError):
                pass
        for name, p, result, log in haul_bots:
            try:
                p.wait(timeout=CRAFT_HAUL_PLAY + 90)
            except subprocess.TimeoutExpired:
                p.kill()
                problems.append(f"{name}: hung and was killed")
            bots.append((name, p, result, log))
            try:
                h = json.loads(result.read_text())["stats"]["behaviours"]["client_craft_window"]
                print(f"[bot-test] craft haul: {name} made={h.get('made')} pack={h.get('haul_pack')}")
            except (OSError, ValueError, KeyError):
                pass
        print("[bot-test] pair: " + ", ".join(f"{n} {_ledger(s).get('pair')}" for n, s in sorted(pair_rows.items())))

    problems += stop_server(server, server_log, stop_file, "server")
    if "[server] dev commands: on (--dev-commands)" not in server_log.read_text(errors="replace"):
        problems.append("server did not start with --dev-commands")

    expected = {}
    fun_rows = {}
    for name, p, result, log in bots:
        problems += scan_log(log, name)
        if p.returncode not in (0, None) and not result.exists():
            problems.append(f"{name}: exited with code {p.returncode} and no result")
        if not result.exists():
            problems.append(f"{name}: no result file")
            continue
        r = json.loads(result.read_text())
        for f in r["failures"]:
            problems.append(f"{name}: {f}")
        s = r["stats"]
        print(f"[bot-test] {name}: ok={r['ok']} logins={s['logins']} snapshots={s['snapshots']} "
              f"walked={s['distance_walked']:.1f}m chats_in={s['chats_from_others']} peers_seen={s['max_peers_seen']} "
              f"restored={s['position_restored']}")
        for bname, bstats in sorted(s.get("behaviours", {}).items()):
            if bstats:
                print(f"[bot-test]   {bname}: " + " ".join(f"{k}={v}" for k, v in sorted(bstats.items())))
        if "qa_fun_metrics" in s.get("behaviours", {}):
            fun_rows[name] = s["behaviours"]["qa_fun_metrics"]
        if "final_position" in s:
            ledger = _ledger(s)
            expected[name] = {"pos": s["final_position"]}
            if "final_pack" in ledger:
                expected[name].update({"pack": ledger["final_pack"], "running_node": ledger.get("running_node", -1),
                                       "running_amount": ledger.get("running_amount", 0)})
            haul = s.get("behaviours", {}).get("client_craft_window", {}) or {}
            if "haul_pack" in haul and "pack" not in expected[name]:
                expected[name]["pack"] = haul["haul_pack"]  # the crafted goods must be saved too
            gate = s.get("behaviours", {}).get("qa_tool_gate", {}) or {}
            if "old_xp_kept" in gate:
                expected[name]["old_xp_kept"] = gate["old_xp_kept"]

    # Data-loss check: boot storage in a fresh process and compare saved positions.
    if expected:
        expected, drift_problems, drift_notes = save_targets(expected, server_saves(server_log.read_text(errors="replace")))
        problems += drift_problems
        for n in drift_notes:
            print(f"[bot-test] save: {n}")
        exp_file = work / "expected.json"
        exp_file.write_text(json.dumps(expected))
        vlog = work / "verify.log"
        v = subprocess.run([GODOT, "--headless", "--path", str(GAME), "-s", "tests/bot_test/verify_store.gd",
                            "--", f"--expected={exp_file}"], stdout=open(vlog, "w"), stderr=subprocess.STDOUT, env=env, timeout=120)
        print(vlog.read_text(errors="replace").strip().splitlines()[-1] if vlog.read_text().strip() else "")
        if v.returncode != 0:
            problems.append("persistence check failed:\n" + vlog.read_text(errors="replace"))
        problems += scan_log(vlog, "verify")

    if a.duration >= gather_report.LONG_RUN and not a.no_restart:
        problems += run_restart(env, a.transport, work, [f"bot{run_tag}_{i + 1}" for i in range(a.bots)])
    if not a.no_chat_gate:
        problems += run_chat_gate(env, a.transport, work, run_tag)
    if a.duration >= gather_report.LONG_RUN and not a.no_player_cap:
        problems += run_player_cap(env, a.transport, work, run_tag)
    night = {}  # filled by the night phase: its fight goes in the fun report
    if a.duration >= gather_report.LONG_RUN and not a.no_night:
        problems += run_night(env, a.transport, work, run_tag, night)
    if a.duration >= gather_report.LONG_RUN and not a.no_island:
        problems += run_island(env, a.transport, work, run_tag)
    basics = {}  # filled by the basics run: its step times go in the fun report
    # The island fall plays side by side with the basics run's day; its own thread stops its server
    # as soon as its bot is done, so the basics night has the runner to itself.
    fall_found = []
    fall = None
    if a.duration >= gather_report.LONG_RUN and not a.no_island_fall:
        h = start_island_fall(env, a.transport, work, run_tag)
        fall = threading.Thread(target=lambda: fall_found.extend(finish_island_fall(h)), daemon=True)
        fall.start()
    # The wipe in the middle plays side by side with the basics run's day too (a small island).
    wipe_found = []
    wipe = None
    if a.duration >= gather_report.LONG_RUN and not a.no_wipe:
        wipe = threading.Thread(target=lambda: wipe_found.extend(run_wipe(env, a.transport, work, run_tag)), daemon=True)
        wipe.start()
    if a.duration >= gather_report.LONG_RUN and not a.no_basics:
        problems += run_basics(env, a.transport, work, run_tag, basics)
    if wipe is not None:
        wipe.join(timeout=WIPE_PLAY + 400)
        if wipe.is_alive():
            wipe_found.append("wipe: never finished")
        problems += wipe_found
    if fall is not None:
        fall.join(timeout=ISLAND_FALL_PLAY + 180)
        if fall.is_alive():
            fall_found.append("island fall: never finished")
        problems += fall_found

    if fun_rows:
        summary = fun_report.summarise(fun_rows)
        if night:
            summary["night"] = night
        if basics:
            summary["basics"] = basics
        print(fun_report.table(fun_rows, summary))
        # One machine-readable line for tools/fun_trend.py (the director reads CI job logs, not artifacts).
        print("[bot-test] fun summary: " + json.dumps(summary, separators=(",", ":")))
        baseline = fun_report.load_baseline(Path(a.fun_baseline))
        verdict = fun_report.check(summary, baseline)
        (work / "fun_metrics.json").write_text(json.dumps(
            {"bots": a.bots, "duration_s": a.duration, "transport": a.transport, "summary": summary,
             "per_bot": fun_rows, "baseline": baseline, "problems": verdict}, indent=2))
        for v in verdict:
            print(f"[bot-test] fun: {v}" + ("" if a.fun_check else " (not checked: no --fun-check)"))
        if a.fun_check:
            problems += [f"fun metrics: {v}" for v in verdict]
    elif a.fun_check:
        problems.append("fun metrics: no bot reported qa_fun_metrics")

    tick_rates = []
    for name, _, result, _ in bots[:a.bots]:
        try:
            r = json.loads(result.read_text())["stats"]["behaviours"]["qa_snapshot_flow"]["tick_rate"]
            tick_rates.append(r if r > 0 else None)
        except (OSError, ValueError, KeyError, TypeError):
            pass
    perf = perf_report.summarise(perf_samples, perf_report.server_tick_rate(), tick_rates)
    print(perf_report.table(perf))
    print("[bot-test] perf summary: " + json.dumps(perf, separators=(",", ":")))
    budget = perf_report.load_budget(Path(a.perf_budget))
    perf_problems, perf_notes = perf_report.check(perf, budget, a.transport == "websocket")
    if a.duration < budget.get("min_duration_s", 120):
        perf_notes += [f"(short run, not checked) {p}" for p in perf_problems]
        perf_problems = []
    (work / "perf_metrics.json").write_text(json.dumps(
        {"bots": a.bots, "duration_s": a.duration, "transport": a.transport, "summary": perf,
         "budget": budget, "problems": perf_problems, "notes": perf_notes, "samples": perf_samples}, indent=1))
    for n in perf_notes:
        print(f"[bot-test] perf note: {n}")
    for v in perf_problems:
        print(f"[bot-test] perf: {v}" + ("" if a.perf_check else " (not checked: no --perf-check)"))
    if a.perf_check:
        problems += [f"server performance: {v}" for v in perf_problems]

    took = time.time() - t0
    if took < a.duration:
        problems.append(f"test ran only {took:.0f}s")
    if problems:
        print(f"[bot-test] FAILED after {took:.0f}s with {len(problems)} problem(s):")
        for pr in problems:
            print("  - " + pr)
        print(f"[bot-test] logs kept in {work}")
        return 1
    print(f"[bot-test] PASSED in {took:.0f}s")
    if not a.keep:
        for f in work.rglob("*"):
            if f.is_file() and f.name not in ("fun_metrics.json", "perf_metrics.json"):
                f.unlink()
    return 0


if __name__ == "__main__":
    sys.exit(main())
