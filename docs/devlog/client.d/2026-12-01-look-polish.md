# Character creation polish (ws/builder/look-polish, 2026-12-01)

Picked "Basics 1: polish character creation" from the client backlog: Basics 1 is the basic with
the least recent work, and the item was small and client-only. Fun: making your traveller feels
quick and yours, with nothing on screen but the figure and every press clicking back.

What shipped:
- `LookWindow` keeps a keyboard `row` (lit in ember on its name). `key(keycode)` handles
  Up/Down/W/S (pick, wrapping), Left/Right/A/D (step), R (roll) and Enter (save), and returns
  false for anything else, so Esc still reaches the client's cancel. Clicking an arrow moves the
  row there too, so mouse and keys never disagree.
- `ticked(delta)` fires on every step and roll; the client plays `Sfx.tick()` (a 45 ms dry
  wooden click) at `Sfx.tick_pitch(delta)`: +8% forward, -8% back, flat on a roll.
- `client._hide_hud_for_look()` hides `look_hud_nodes()` (chat panel, time dial, compass, gather
  prompt, vitals, needs and thirst icons, the top-left labels and the three buttons) on open and
  shows back only what it hid on close; logout clears the list. `notice_line` is left alone on
  purpose: it fades itself in and out every frame, and a notice during creation is worth seeing.
- Key repeats (echo) are accepted, so holding Right scrolls through a row.
- The client reads `physical_keycode` first, like the input table, so W/S/A/D sit in the same
  place on any layout.

Not done: the carved hood (split into a follow-up; the carved figure is only the far LOD since
#273, so it needs a look at range before spending on it).

Owner's files: owner branches pushed in the last 3 days touch `client.gd`, but all of them are
already squash-merged into `main` (#273, #279), so nothing here can collide with open work.

Bot test: no server or protocol change, and bots don't drive the window (it is client UI), so no
new bot behaviour; the unit tests cover the window's logic and CI's client smoke opens it with
`--open-look`.
