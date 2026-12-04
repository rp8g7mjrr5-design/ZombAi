# The hand bar on screen, 2026-12-04, ws/builder/hand-bar-on-screen

**What shipped:** `HandBarView` (`game/client/hand_bar_view.gd`): four 40 px pockets right of
the health bar (bottom centre, `vitals_bar.offset_right + 14`), icons only (IconShelf's 32 px
toast icons), the held slot on a lighter pocket with a 2 px `HudStyle.EMBER` rim, a carried-no-
more item faint (0.3). A change lights the slot for 0.3 s (`GLOW`, 0.32 alpha, easing off) and
wakes the bar to full for 3 s, then it settles to 0.5 over 0.8 s; full whenever the pack is
open. Hidden while nothing is on it. Key presses light the slot on the press (our copy, before
`s2c_hands`). New `Sfx.draw()` (0.18 s leather slide and a wooden tock, pitched 1.06 taking up,
0.88 putting away). `PackWindow`: keys 1 to 4 over a hovered stack (or the stack being dragged)
emit `hand_set_requested(slot, item)` for weapons and tools; a drag let go over the bar
(`hand_slot_at`, which the client points at the view) does the same and leaves the stack where
it was; a non-holdable stack let go over the bar snaps back instead of dropping on the ground.
The client sends `c2s_hand_set` with a tick; `s2c_hands` lights the slot.

**Calls I made, and why:**
- *No key numbers on the slots.* Direction 10 says no text on screen in a fight; left to right
  is 1 to 4 and F1 names the keys. If playtests show people don't find the keys, a number could
  show only while the pack is open.
- *Right of the health bar, not under it.* The bars sit at -44 px from the bottom; under them
  there is no room, and left of them are the hunger and thirst marks. This keeps the "you"
  cluster together at the bottom centre.
- *Rests at half strength instead of vanishing.* Unlike the health bar, you need to see what
  you hold before a fight starts, not after.
- *With the pack open, 1 to 4 never reach the hands* (PackWindow eats them), so setting a slot
  can't also swap your weapon.
- *The draw motion on the body is not in this PR.* The item already swaps on the press (HandKit
  reads the bar) and the sound sells the draw; a real arm clip in `AvatarClips` is its own item
  (follow-up), sized for a run of its own.

**Tests:** `test_client_hand_bar_view.gd` (layout and gaps, what each slot shows, which slot
glows, fade and pulse timings, the node, no words in the source, keys and drags from the pack,
a log over the bar snapping back). Bot behaviour `client_hand_bar.gd`: every bot runs the real
view on its `s2c_hands`/`s2c_inventory`; slots and the marked slot always match the server, on
screen exactly when non-empty, and the slot taken lights the moment the answer lands (bot `_5`:
5 of 5 presses lit in a 45 s 8-bot ENet run). Full unit suite: 1314 passed.

**Shot:** `/mnt/project-files/client/hand-bar/hand-bar-states.png` (noon olive and night
backdrops; at rest with the club held, just after key 2, bare hands at rest), rendered with
opengl3 under xvfb at 1.5x.

**Next self:** the draw motion clip; then consider gathering with the held tool (gameplay's
follow-up from #324) now that the bar is visible.
