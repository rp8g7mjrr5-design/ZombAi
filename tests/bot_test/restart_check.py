"""The restart check's verdicts (run_bot_test.run_restart; CLAUDE.md hard rules 1 and 6).

The bot test stops its main server, snapshots the store (store_snapshot.gd), starts a fresh
server on the same store, lets every main bot log back in and stand still (behaviour
qa_restart), stops it and snapshots again. These functions judge the restarted server's log
and the two snapshots: everything saved before must come back, and come back unchanged.
"""
import re

# Server.load_structures' two lines at start-up.
BENCHES_RE = re.compile(r"^\[structures\] world (\d+) \(([^)]*)\): (\d+) workbench(?:es)? standing", re.M)
PIECES_RE = re.compile(r"^\[structures\] world (\d+): (\d+) built pieces? standing", re.M)
POS_EPS = 0.05  # metres a character no restart bot played may move between the two snapshots
# Metres between where a restart bot last saw itself and where the server saved it as it left
# (run_bot_test.SAVE_DRIFT_MAX: something set down where it stands pushes it aside).
SAVE_DRIFT_MAX = 1.0
FLOAT_EPS = 1e-4  # a structure's place and turn read back from the same row


def counts(snapshot: dict) -> tuple:
    """(workbenches, built pieces) the snapshot's structures hold."""
    rows = snapshot.get("structures", [])
    kind = snapshot.get("bench_kind", "workbench")
    benches = sum(1 for r in rows if r["kind"] == kind)
    return benches, len(rows) - benches


def log_problems(log_text: str, before: dict) -> list:
    """The restarted server must stand every saved workbench and built piece back up at start."""
    want_benches, want_pieces = counts(before)
    problems = []
    b = BENCHES_RE.search(log_text)
    if b is None:
        problems.append("the restarted server never said how many workbenches it stood back up")
    elif int(b.group(3)) != want_benches:
        problems.append(f"the restarted server stood {b.group(3)} workbench(es) back up, the store holds {want_benches}")
    elif b.group(2) != before.get("world", b.group(2)):
        problems.append(f"the restarted server loaded world {b.group(2)}, the snapshot read {before.get('world')}")
    p = PIECES_RE.search(log_text)
    if p is None:
        problems.append("the restarted server never said how many built pieces it stood back up")
    elif int(p.group(2)) != want_pieces:
        problems.append(f"the restarted server stood {p.group(2)} built piece(s) back up, the store holds {want_pieces}")
    return problems


def _close(a, b, eps: float) -> bool:
    return all(abs(float(x) - float(y)) <= eps for x, y in zip(a, b))


def _dist(a, b) -> float:
    return sum((float(x) - float(y)) ** 2 for x, y in zip(a, b)) ** 0.5


def snapshot_problems(before: dict, after: dict, finals: dict | None = None) -> list:
    """Every structure row and every character in `before` is in `after`, unchanged. A restart
    bot walked about after its checks: `finals` holds where it last saw itself ({name: [x, y, z]}),
    and its saved place is judged against that instead."""
    finals = finals or {}
    problems = []
    rows_after = {r["id"]: r for r in after.get("structures", [])}
    for r in before.get("structures", []):
        a = rows_after.get(r["id"])
        what = f"{r['owner']}'s {r['kind']} (row {r['id']})"
        if a is None:
            problems.append(f"{what} is gone from the store after the restart")
            continue
        for key in ("owner", "kind", "tier", "hp", "contents"):
            if a[key] != r[key]:
                problems.append(f"{what}: {key} was {r[key]!r}, after the restart {a[key]!r}")
        if not _close(a["pos"], r["pos"], FLOAT_EPS) or abs(float(a["turn"]) - float(r["turn"])) > FLOAT_EPS:
            problems.append(f"{what} moved in the store: {r['pos']} turn {r['turn']} -> {a['pos']} turn {a['turn']}")
    chars_after = after.get("characters", {})
    for name, c in before.get("characters", {}).items():
        a = chars_after.get(name)
        if a is None:
            problems.append(f"{name}'s character is gone from the store after the restart")
            continue
        if name in finals:
            if _dist(a["pos"], finals[name]) > SAVE_DRIFT_MAX:
                problems.append(f"{name} last saw itself at {finals[name]} in the restarted server, "
                                f"but it was saved at {a['pos']}")
        elif _dist(a["pos"], c["pos"]) > POS_EPS:
            problems.append(f"{name} was saved at {c['pos']}, after the restart at {a['pos']}")
        if {k: int(v) for k, v in a["pack"].items()} != {k: int(v) for k, v in c["pack"].items()}:
            problems.append(f"{name}'s pack was {c['pack']}, after the restart {a['pack']}")
    return problems


def bot_problems(name: str, result: dict) -> list:
    """A restart bot's own verdict (qa_restart): its failures, and it must have come back."""
    problems = [f"{name}: {f}" for f in result.get("failures", [])]
    s = result.get("stats", {}).get("behaviours", {}).get("qa_restart", {}) or {}
    if not s.get("pos_ok"):
        problems.append(f"{name}: never confirmed it came back where it was saved")
    if not s.get("pack_ok"):
        problems.append(f"{name}: never confirmed it came back with its pack")
    return problems
