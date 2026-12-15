# The Zombai grab after a swat, the game half (claude/project-thread-x0mb9k)

`ZombaiView.feed` held back any "grab" that arrived within `STAGGER_HOLD` (0.35 s) of a swat
(hound) or a check (sprinter), taking it for a late packet about the grab the blow broke off. A
real new grab in that window showed its telegraph one update (0.2 s) late. That window is wider
than it looks: `swat_at`/`check_at` are stamped after your own hit-stop (`hold`), and the hits
come on the reliable channel while `s2c_gloam` is unreliable, so a fresh grab after the server's
0.5 s swat or check can land inside it.

The fix tells the two apart by when each grab started. Every grab update carries
`windup_left`, so its start is `now - (windup - windup_left)`. The broken grab's start comes from
its last update before the blow (`windup_at`, `windup_left`, which the blow leaves alone). A
late packet about that grab starts within a packet's lateness of it; a new grab can't start
until the swat or check (0.5 s) is over. `FRESH_GRAB_GAP` (0.25 s, more than one 5 Hz send of
jitter, less than a swat) splits them: a later start is a fresh grab and shows on its first
update. Late packets still hold, as before.

Tests: `test_gameplay_swat` (a fresh bite after a swat shows at once and is counted on arrival;
a late update about the broken bite still holds) and `test_gameplay_check` (a fresh swipe after
a check). The existing late-packet tests pass unchanged.

The integrator's second question (#641: the client saw 15 raised grabs, the server 16): a grab
shorter than one wire send can be counted on the server and never shown, but only if a blow
breaks it inside its first 0.2 s (every kind's windup is 0.4 s or more, longer than a send). Then
nobody was hurt by it, so it is not an unseen death: no game change. If `client_zombai` flakes
on the count again, let the bot check forgive a grab the server broke inside one send.

Not done: no bot test change. The bot check already counts a raised grab after the view has the
update (integrate/2026-12-13-grab-hold), so it sees the fresh grab one update sooner, which it
already allows.
