"""Fun metrics report for the bot test (owner direction 1: fun comes first).

Each bot's qa_fun_metrics behaviour (tests/bot_test/fun_metrics.gd) reports:
first_reward_s, longest_dead_s, longest_wait_s (dead time while acting), rewards_per_min,
loops_completed, gather_s (seconds spent in timed gathers), and for combat (protocol v7)
swings, swings_refused (with swings_refused_why), swings_hit, kills, swing_probes. (The level-up metrics went with the leveling
system on 2026-11-26: there are no levels, owner direction.) This module rolls them up
across bots, prints a table, and checks them against tests/bot_test/fun_baseline.json:

- limits: hard ceilings/floors on the worst bot (e.g. every fresh player gets a first reward
  within 90 s). Generous today; tighten them as gameplay and client add feedback.
- baseline: the medians from a good run. A metric that gets worse than its baseline by more
  than `regression` (20%) *and* by more than its `slack` fails. The slack keeps run-to-run
  noise on small numbers (bot names, and so their routes, change every run) from flaking CI.

Update the baseline when a change makes the game measurably more fun, so the gain is locked in.
Tested by tests/bot_test/test_fun_report.py.
"""
import json
import statistics
from pathlib import Path

BASELINE = Path(__file__).resolve().parent / "fun_baseline.json"

# metric -> (summary key compared, True if higher is better)
COMPARED = {
    "first_reward_s": ("first_reward_s_median", False),
    "longest_dead_s": ("longest_dead_s_median", False),
    "longest_wait_s": ("longest_wait_s_median", False),
    "rewards_per_min": ("rewards_per_min_median", True),
}

# Combat counts every bot reports (fun_metrics.gd); summarise() totals them.
COMBAT = ("swings", "swings_refused", "swings_hit", "kills", "swing_probes")


def refused_why(rows: dict) -> dict:
    """Every bot's swings_refused_why ({reason: n}) added up, most common first."""
    out = {}
    for r in rows.values():
        for why, n in (r.get("swings_refused_why") or {}).items():
            out[why] = out.get(why, 0) + int(n)
    return dict(sorted(out.items(), key=lambda kv: (-kv[1], kv[0])))


def summarise(rows: dict) -> dict:
    """Roll up per-bot metric dicts ({bot: {...}}) into medians and worst cases."""
    firsts = [r["first_reward_s"] for r in rows.values() if r.get("first_reward_s", -1) >= 0]
    deads = [r["longest_dead_s"] for r in rows.values()]
    waits = [r.get("longest_wait_s", 0.0) for r in rows.values()]
    rpm = [r["rewards_per_min"] for r in rows.values()]
    no_reward = len(rows) - len(firsts)
    gathered = [r.get("gather_s", 0.0) for r in rows.values()]
    return {
        "bots": len(rows),
        "bots_without_reward": no_reward,
        "first_reward_s_median": round(statistics.median(firsts), 2) if firsts else None,
        # A bot that never got anything is the worst first reward of all.
        "first_reward_s_worst": None if no_reward or not firsts else round(max(firsts), 2),
        "longest_dead_s_median": round(statistics.median(deads), 2) if deads else None,
        "longest_dead_s_worst": round(max(deads), 2) if deads else None,
        "longest_wait_s_median": round(statistics.median(waits), 2) if waits else None,
        "longest_wait_s_worst": round(max(waits), 2) if waits else None,
        "rewards_per_min_median": round(statistics.median(rpm), 2) if rpm else None,
        "loops_completed": sum(int(r.get("loops_completed", 0)) for r in rows.values()),
        "gather_s_median": round(statistics.median(gathered), 2) if gathered else None,
        # Combat (protocol v7), totals over every bot; reported, not gated (one hunter a run).
        **{k: sum(int(r.get(k, 0)) for r in rows.values()) for k in COMBAT},
        "bots_swung": sum(1 for r in rows.values() if int(r.get("swings", 0)) > 0),
        "swings_refused_why": refused_why(rows),
    }


def night_summary(bots: int, tally: dict, defence: dict) -> dict:
    """The night phase's fight in one dict for the fun report (qa follow-up from #328: the day
    bots' combat line is mostly swings at air). `tally` is run_bot_test.blows_per_down's
    {weapon: {swings, blows, downs, ...}}, `defence` its night_defence ({kind: {tries, outcome:
    n}}, plus "vs_sprinter"). Reported, not gated: the night phase checks its own rules."""
    out = {"bots": bots, "swings": 0, "struck": 0, "downs": 0, "guards": 0,
           "parried": 0, "blocked": 0, "dodged": 0, "through": 0, "elsewhere": 0}
    for t in tally.values():
        out["swings"] += int(t.get("swings", 0))
        out["struck"] += int(t.get("blows", 0))
        out["downs"] += int(t.get("downs", 0))
    for kind, t in defence.items():
        if kind == "vs_sprinter":
            continue
        out["guards"] += int(t.get("tries", 0))
        for k in ("parried", "blocked", "dodged", "through", "elsewhere"):
            out[k] += int(t.get(k, 0))
    out["blows_per_down"] = round(out["struck"] / out["downs"], 2) if out["downs"] else None
    # Held: the grab met by a parry, block or dodge (elsewhere: it landed on someone else).
    met = out["parried"] + out["blocked"] + out["dodged"]
    out["held_share"] = round(met / (met + out["through"]), 2) if met + out["through"] else None
    return out


# The basics run's steps in the order a new player plays them (qa_basics_run.gd STEPS, then the
# first night's qa_basics_night.gd NIGHT_STEPS), and the ones the game can't play end to end yet
# (qa_basics_run.gd PENDING), reported as such.
BASICS_STEPS = ["look", "ashore", "pickaxe", "weapon", "ruin", "fight", "loot", "camp", "eat", "bow", "hunt", "cook",
                "fire", "night"]
BASICS_PENDING = []


def basics_summary(row: dict) -> dict:
    """The basics run in one dict for the fun report: each step's seconds from washing up (None
    for a step it never reached), the steps still to come, and where it stopped. Reported, not
    gated here: run_bot_test.run_basics checks the run itself."""
    steps = row.get("steps") or {}
    return {
        "steps": {k: steps.get(k) for k in BASICS_STEPS},
        "pending": list(row.get("pending") or BASICS_PENDING),
        "stopped_at": row.get("stopped_at") or "",
        "skipped": dict(row.get("skipped") or {}),
        "downs": int(row.get("downs") or 0),
        "detours": int(row.get("detours") or 0),
    }


def load_baseline(path: Path) -> dict:
    return json.loads(path.read_text()) if path.exists() else {}


def check(summary: dict, baseline: dict) -> list:
    """Returns a list of human-readable problems (empty when the run is fine)."""
    out = []
    limits = baseline.get("limits", {})
    if summary["bots"] == 0:
        return ["no bot reported fun metrics"]
    lim = limits.get("first_reward_s_worst")
    if lim is not None:
        if summary["bots_without_reward"]:
            out.append(f"{summary['bots_without_reward']} bot(s) never got a reward (limit: first reward within {lim:g} s)")
        elif summary["first_reward_s_worst"] > lim:
            out.append(f"slowest first reward {summary['first_reward_s_worst']:g} s, limit {lim:g} s")
    lim = limits.get("longest_dead_s_worst")
    if lim is not None and summary["longest_dead_s_worst"] is not None and summary["longest_dead_s_worst"] > lim:
        out.append(f"longest dead time {summary['longest_dead_s_worst']:g} s, limit {lim:g} s")
    lim = limits.get("longest_wait_s_worst")
    if lim is not None and summary["longest_wait_s_worst"] is not None and summary["longest_wait_s_worst"] > lim:
        out.append(f"longest wait for feedback after acting {summary['longest_wait_s_worst']:g} s, limit {lim:g} s")
    lim = limits.get("rewards_per_min_median")
    if lim is not None and (summary["rewards_per_min_median"] or 0.0) < lim:
        out.append(f"median rewards per minute {summary['rewards_per_min_median']}, needs at least {lim:g}")

    base = baseline.get("baseline", {})
    allowed = float(baseline.get("regression", 0.2))
    slack = baseline.get("slack", {})
    for metric, (key, higher_better) in COMPARED.items():
        was, now = base.get(key), summary.get(key)
        if was is None:
            continue
        if now is None:
            out.append(f"{key}: no value this run (baseline {was:g})")
            continue
        worse = (was - now) if higher_better else (now - was)
        if worse > abs(was) * allowed and worse > float(slack.get(metric, 0.0)):
            pct = 100.0 * worse / abs(was) if was else float("inf")
            out.append(f"{key} got {pct:.0f}% worse: {now:g} vs baseline {was:g} (allowed {allowed * 100:.0f}%)")
    return out


def table(rows: dict, summary: dict) -> str:
    def f(v):
        return "-" if v is None or v == -1 else f"{v:g}"
    lines = ["[bot-test] fun metrics (per fresh bot)",
             "[bot-test]   %-16s %12s %12s %12s %10s %6s" % ("bot", "1st reward s", "dead max s", "wait max s", "items/min", "loops")]
    for name in sorted(rows):
        r = rows[name]
        lines.append("[bot-test]   %-16s %12s %12s %12s %10s %6s" % (
            name, f(r.get("first_reward_s")), f(r.get("longest_dead_s")), f(r.get("longest_wait_s")), f(r.get("rewards_per_min")),
            f(r.get("loops_completed"))))
    lines.append("[bot-test]   %-16s %12s %12s %12s %10s %6s" % (
        "median", f(summary["first_reward_s_median"]), f(summary["longest_dead_s_median"]),
        f(summary["longest_wait_s_median"]), f(summary["rewards_per_min_median"]), ""))
    lines.append("[bot-test]   %-16s %12s %12s %12s %10s %6s" % (
        "worst", "never" if summary["bots_without_reward"] else f(summary["first_reward_s_worst"]),
        f(summary["longest_dead_s_worst"]), f(summary["longest_wait_s_worst"]), "", f(summary["loops_completed"])))
    lines.append(f"[bot-test]   gathering: median {f(summary.get('gather_s_median'))} s in timed gathers per bot")
    why = summary.get("swings_refused_why") or {}
    why_txt = f" ({', '.join(f'{k} {v}' for k, v in why.items())})" if why else ""
    lines.append(f"[bot-test]   combat: {summary.get('swings', 0)} swings by {summary.get('bots_swung', 0)} bot(s), "
                 f"{summary.get('swings_hit', 0)} struck, {summary.get('swings_refused', 0)} more presses refused{why_txt}, "
                 f"{summary.get('kills', 0)} kill(s); {summary.get('swing_probes', 0)} busy probe(s) refused on purpose")
    n = summary.get("night")
    if n:
        lines.append(f"[bot-test]   night: {n['swings']} swings by {n['bots']} bot(s), {n['struck']} struck, "
                     f"{n['downs']} walker(s) down ({f(n['blows_per_down'])} blows a down); "
                     f"{n['guards']} grabs met: {n['parried']} parried, {n['blocked']} blocked, "
                     f"{n['dodged']} dodged, {n['through']} through, {n.get('elsewhere', 0)} landed elsewhere")
    b = summary.get("basics")
    if b:
        skipped = b.get("skipped") or {}
        played = ", ".join(f"{k.replace('_', ' ')} {f(v)} s" if v is not None
                           else f"{k.replace('_', ' ')} skipped" if k in skipped else f"{k.replace('_', ' ')} never"
                           for k, v in b["steps"].items())
        lines.append(f"[bot-test]   basics run: {played}; not played yet: "
                     f"{', '.join(p.replace('_', ' ') for p in b['pending']) or 'none'}"
                     + (f" (skipped: {'; '.join(sorted(set(skipped.values())))})" if skipped else ""))
    return "\n".join(lines)
