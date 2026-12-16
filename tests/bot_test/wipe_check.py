"""The wipe phase's verdicts (run_bot_test.run_wipe; CLAUDE.md hard rules 1 and 6).

A server runs a small island with monthly wipes on and its date moved (--wipe-in) so the wipe
falls while two bots play: one is online when it comes (sent off with the wipe line, straight
back in), the other logs out at the one-minute warning and comes back after it. After the server
stops, wipe_snapshot.gd reads the store. These functions judge the server's log and that
snapshot: the wipe happened, everyone online was saved and sent off, the old island's rows and
every old pack stayed in the store, and the new island loaded none of them.
"""
import re

WIPES_ON_RE = re.compile(r"^\[server\] wipes: monthly, world (\d+) \(seed (\d+)\)", re.M)
TEST_CLOCK_RE = re.compile(r"^\[server\] test only: the date is moved so world (\d+) wipes in (\d+) s", re.M)
ENDS_RE = re.compile(r"^\[server\] wipe: world (\d+) ends, saving and sending everyone off", re.M)
NEW_RE = re.compile(r"^\[server\] wipe: new world (\d+), kingdom seed (\d+), (\d+) m \(gen (\d+)\)", re.M)
# Server.load_structures' lines, at start-up and again on the wipe's new world.
BENCHES_RE = re.compile(r"^\[structures\] world (\d+) \((\d+):(\d+):(\d+)\): (\d+) workbench(?:es)? standing", re.M)
PIECES_RE = re.compile(r"^\[structures\] world (\d+): (\d+) built pieces? standing", re.M)
WARN_RE = re.compile(r"The island wipes in one minute")


def worlds(log_text: str) -> tuple:
    """(old, new) as wipe_snapshot.gd's --old / --new want them ("<id>:<seed>:<gen>:<size>"),
    from the first and last "[structures] world" lines; None for one the log doesn't name."""
    found = BENCHES_RE.findall(log_text)
    if not found:
        return None, None
    first, last = found[0], found[-1]
    old = ":".join(first[:4])
    new = ":".join(last[:4]) if len(found) >= 2 and last[0] != first[0] else None
    return old, new


def log_problems(log_text: str) -> list:
    """The wipe server must have run wipes on its island, wiped it while the bots played and
    rolled a new island with a new seed that stood nothing of the old one back up."""
    problems = []
    on = WIPES_ON_RE.search(log_text)
    if on is None:
        return ["the wipe server never turned monthly wipes on"]
    if TEST_CLOCK_RE.search(log_text) is None:
        problems.append("the wipe server never moved its date (--wipe-in)")
    ends = ENDS_RE.search(log_text)
    new = NEW_RE.search(log_text)
    if ends is None:
        return problems + ["the island was never wiped"]
    if ends.group(1) != on.group(1):
        problems.append(f"the wipe ended world {ends.group(1)}, the server ran world {on.group(1)}")
    if new is None:
        return problems + ["the wipe never rolled a new island"]
    if new.group(1) == on.group(1):
        problems.append(f"the new island has the old world's id {new.group(1)}")
    if new.group(2) == on.group(2):
        problems.append(f"the new island has the old seed {new.group(2)}")
    old_w, new_w = worlds(log_text)
    if new_w is None:
        problems.append("the new island never said what it stood back up")
    else:
        benches = [b for b in BENCHES_RE.findall(log_text) if b[0] == new.group(1)]
        pieces = [p for p in PIECES_RE.findall(log_text) if p[0] == new.group(1)]
        if benches and int(benches[-1][4]) != 0:
            problems.append(f"the new island stood {benches[-1][4]} workbench(es) of the old one back up")
        if pieces and int(pieces[-1][1]) != 0:
            problems.append(f"the new island stood {pieces[-1][1]} built piece(s) of the old one back up")
    return problems


def bot_problems(name: str, r: dict, online: bool) -> list:
    """A wipe bot's own failures, and that it met the wipe the way it was sent to."""
    problems = [f"{name}: {f}" for f in r.get("failures", [])]
    s = r.get("stats", {})
    if s.get("logins", 0) < 2:
        problems.append(f"{name}: {s.get('logins', 0)} login(s), wanted one before the wipe and one after")
    if online and "wipe_line_at" not in s:
        problems.append(f"{name}: online at the wipe but never got the wipe line before it was sent off")
    if not online and "warned_at" not in s:
        problems.append(f"{name}: never got the one-minute warning")
    return problems


def snapshot_problems(snap: dict, before: dict, benches: int) -> list:
    """The store after the wipe phase. `before` is each bot's pack before the wipe
    ({name: {item: n}}), `benches` how many workbenches the bots set down on the old island."""
    problems = []
    old_id, new_id = int(snap["old"]["id"]), int(snap["new"]["id"])
    cur = int(snap.get("current_world", {}).get("id", 0))
    if cur != new_id:
        problems.append(f"the store runs world {cur}, not the new island {new_id}")
    if snap.get("new_rows"):
        problems.append(f"the new island holds rows already: {snap['new_rows']}")
    kept = sum(1 for k in snap.get("old_rows", []) if k == "workbench")
    if kept < benches:
        problems.append(f"the old island's rows hold {kept} workbench(es), the bots set down {benches}: a wipe deleted them")
    for name, pack in sorted(before.items()):
        ch = snap.get("characters", {}).get(name)
        if ch is None:
            problems.append(f"{name}: not in the store after the wipe")
            continue
        if int(ch["world_id"]) != new_id:
            problems.append(f"{name}: saved on world {ch['world_id']}, not the new island {new_id}")
        if ch["pack"]:
            problems.append(f"{name}: still carries {ch['pack']} on the new island")
        old = [a for a in ch.get("archive", []) if int(a["world_id"]) == old_id]
        if not old:
            problems.append(f"{name}: nothing in the wipe archive for world {old_id}: its pack {pack} is gone")
        elif old[-1]["pack"] != pack:
            problems.append(f"{name}: the archive kept {old[-1]['pack']} of world {old_id}, it carried {pack}")
    return problems
