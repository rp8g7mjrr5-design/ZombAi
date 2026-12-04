class_name HandInput
## Keys 1 to 4 (the "hand_1" to "hand_4" actions, ControlsOverlay.DEFAULT_BINDS): which hand bar
## slot a key press takes in hand (HandBar.select), or -1 when it isn't one. Pure, for tests.

const ACTIONS := ["hand_1", "hand_2", "hand_3", "hand_4"]


static func slot_for(event: InputEvent) -> int:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return -1
	for i in ACTIONS.size():
		if InputMap.has_action(ACTIONS[i]) and event.is_action(ACTIONS[i]):
			return i
	return -1
