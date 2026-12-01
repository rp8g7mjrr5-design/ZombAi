# Left click places (owner, 2026-12-01)

Owner: "We should place stuff with left click like a regular game."

What changed:
- Left click already set a held-up fire or bench down and right click put it away (#243, #267),
  but the only way to hold one up was B, B again also set it down, and nothing on screen said
  left click worked. Now:
  - Right-click (or double-click) a campfire or workbench in the pack (`PackWindow.use_at`,
    `place_requested`): the pack shuts and the ghost is up, aimed where you face.
  - B holds up the first placeable you carry (bench first, as before); B again holds up the
    next kind you carry, or puts it away when there is none (`PlaceGhost.next_kind`). B no longer
    confirms: left click is the one place button.
  - While a ghost is up, a dim line under the reticle says "Left click: set down the campfire ·
    Right click: put it away" (`PlaceGhost.hint_text`), hidden in a fight (clean fight rule).
  - The F1 list and the pack hover text say the same.
- `PlaceGhost.ITEMS` is the one list of placeable items; add a chest or the hammer's pieces there.

Doesn't clash with the plans: the combat plan's held right-click block (docs/research/combat_plan.md)
and hold-left heavy never fire while a ghost is up, because the placement branch in
`_unhandled_input` eats both buttons first. The base-building plan's hammer build mode
(docs/research/base_building_plan.md) should reuse the same rule: left click places, right click
or Esc leaves, and benches and fires stay free placement.

Not done: no hotbar exists, so "pick the item" is the pack's right-click or B. A craft of a
campfire or bench does not hold it up on its own; worth trying once the hammer lands. No protocol
change; the server path (c2s_place) is untouched.
