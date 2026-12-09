# A base is only attacked while its owner is online (2026-12-09)

The vision's rule ("a base is only attacked by the Zombai while at least one of its owners is
online"); there are no factions yet, so "owners" is the piece's builder. `BuildPieces`
gains `guard_offline` (off by default, so unit tests and the client are untouched) and
`awake` (online owners, lower case); `asleep(owner)` and `bash_damage` returns 0 for an
asleep owner's piece. Because Gloam asks `bash_damage` before it starts a bash (the stone
tier's hook), a walker meets an absent owner's wall the way it meets stone: it stands there
and never reaches whoever shelters behind it. `Server.start` turns the rule on;
`_wake_owners` (every gloam tick, from the logged-in sessions) keeps `awake`.

Tested in `test_gameplay_build_offline.gd` (damage by who is home, a walker standing at an
empty camp with someone else inside, the server's roll of who is home). The bot test's
siege is the online half of it; an offline half would need the bot to log out while a
walker stands at its wall, which the runner can't stage yet.

Next: when factions land, "owners" becomes the faction; PvP raiding (a server rule, off by
default) uses the same hook.
