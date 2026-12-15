# Basic controls: Tab, right-click to use, Space jumps, Ctrl dodges (owner request, 2026-12-15)

Owner, in the project thread: "Tab should open inventory. Right clicking should eat or interact
with something in the inventory. I should jump with space and dodge roll with a different key."

- **Tab** joins I on `toggle_pack` (Tab listed first, so the Pack button and F1 say Tab). It is
  read in a new `client._input`, before the GUI: Tab is Godot's focus-next key, so in
  `_unhandled_input` a button that had focus (the Pack button after a click) would eat it.
  Chat focus, the login screen, the menus and the look window keep the key.
- **Right-click in the pack** (`PackWindow.use_kind`): food eats that stack, a drink drinks,
  bandages go on (all `c2s_place(item)`, which the server already took: `eat_request(id, item)`,
  `drink_request`, `use_bandage`), a weapon or tool goes on the hand bar
  (`HandBar.slot_for_use`) and is taken in hand; campfires and workbenches are held up as before.
  Raw meat is food, so right-click eats it raw (it hurts, as F does as a last resort).
- **Space jumps** (`game/client/jump.gd`): the animator's takeoff, air and land bodies were
  already there with nobody driving them. Your hop is drawn on your own screen only: the node is
  lifted by `Jump.height` over the predicted position and the animator gets it as `height`.
- **Dodge is on Ctrl** (either Ctrl key; Godot's physical KEY_CTRL). Alt is free look and Shift
  is left free for a sprint key one day.

Why the jump is client-only: other players seeing it needs a new RPC (s2c_jump) and so a
protocol bump, and #667 already holds the one open bump PR (docs/workstreams.md: at most one).
Putting the hop in the snapshots' y instead would trip the bot test's "nobody floats" desync
check and the jumper's own reconcile. So: no server change, nothing to desync; the follow-up is
in the client backlog note.

No bot-test behaviour: the jump never touches the network, and the right-click uses messages
the bots already send (c2s_place with an item, c2s_hand_set, c2s_hand). Unit tests:
`tests/unit/test_client_basic_controls.gd`.
