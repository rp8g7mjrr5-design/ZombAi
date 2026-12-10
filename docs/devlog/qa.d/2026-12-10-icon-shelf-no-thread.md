_Builder run, 07:07 Central._

**What:** `main` went red three times today in `test_client_item_icons::test_shelf_draws_on_a_thread`
(runs 48504184469, 48513765170, 48546234104), each time with the icon thread stopping short
(82, 81 and 83 of 84 icons) and no new icon for 30 s, the window the 2026-12-09 fix had already
widened twice. The first of those runs then **crashed the whole test process with signal 11**
in the next test (`test_workbench_rows_show_icons`, which draws icons on the main thread), so only
314 of about 2,090 tests ran. It is not slowness: drawing all 84 icons takes about 2.4 to 2.9 s
here, and one icon is at most about 130 ms.

**Reproduced locally once** (first full suite run after `--import`): 82 of 84, 30 s stall,
then signal 11 in `test_every_gather_toast_gets_its_items_icon`, exit 134. The backtrace is in a
libc copy (`memmove`) under nested GDScript calls on the main thread, so the thread left memory
bad behind it. I could not catch it again: about 50 more runs (child mode writing to a file, the
parent through its pipe, and 40 back to back runs of the shelf alone under CPU load) were all
clean, and the official 4.3 build has no symbols, so gdb would not have named the frames anyway.
I never found which engine call the thread trips on. `ItemIcons` keeps no state it writes
while drawing, and nothing else draws icons at the same time in that test, so it looks like an
engine-side problem with running GDScript on a thread here, not a race in our code.

**Fix:** take the thread out. `IconShelf.start()` now just queues the wanted icons;
`IconShelf.pump(budget_usec = 3000)` draws them on the main thread, a pixel row at a time, until
its slice of the frame is spent, and the client calls it at the top of `_process`. Same pixels:
`ItemIcons.rasterise` is now `prepared()` plus `rasterise_rows()` (world's file, no look change),
and the test compares band by band drawings against `ItemIcons.image`. About 2.4 s of drawing
spreads over the first ~13 s of frames at 60 fps, on the login screen for most players;
`texture()` still draws on demand if a toast comes first, as before. The bot behaviour
`client_item_icons` pumps it every play frame, like the client.

**Tests:** the thread test is replaced by `test_shelf_draws_ahead_a_slice_a_frame` (one row per
pump with no time to spare, counted in rows, not timed, so it can't flake on a busy runner;
many rows with time; same pixels) and `test_a_stopped_shelf_stops_drawing`.

**Why this item:** a red `main` comes first, and qa's backlog put this flake above everything.
A crash in the test process could just as well be a crash on a player's login screen.

**Next self:** if `RealBody`'s or `TerrainStream`'s threads (real client only) ever show the same
stall-then-crash, do the same: slice the work on the main thread. The bot test's dodge flake and
bot06906_8's silent `/gloam` are still open (backlog note).
