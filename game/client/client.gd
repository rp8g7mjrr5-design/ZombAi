extends Node
## Desktop client: login screen, 3D world, avatars, camera, movement input, and chat.
## The client never decides where anyone is; it renders the server's snapshots.

const CONFIG_PATH := "user://client.cfg"

var net: Node
var world: Node3D
var camera: Camera3D
var avatars := {} ## peer id -> {node, body: Node3D, skel: Skeleton3D, anim: AvatarAnimator, target: Vector3, yaw: float, name: String}
var my_id := 0
var logged_in := false
var seq := 0
var cam_yaw := 0.0 ## the slow orbit behind the login screen
var cam := ActionCamera.new() ## the over-the-shoulder camera while playing
var _send_accum := 0.0
var _last_sent := Vector2(INF, INF)
## Your own avatar walks the moment you press a key and is reconciled with the server's
## snapshots (client-side prediction); everyone else is eased toward their snapshots.
var prediction := Prediction.new()
var swing_prediction := SwingPrediction.new() ## your own swing, shown on the press
var hit_feel := HitFeel.new() ## hit-stop and camera kick on a landed blow, jolt and red edge on a grab

var ui: CanvasLayer
var shore_cover: ShoreCover ## "Washing ashore" over a big world's build (made on first use)
var title_screen: TitleScreen ## the front door: sign in, settings, what's new
var address_edit: LineEdit
var name_edit: LineEdit
var password_edit: LineEdit
var connect_button: Button
var status_label: Label
var chat_panel: PanelContainer
var chat_log: RichTextLabel
var chat_edit: LineEdit
var chat_feed := ChatFeed.new()
## The chat's backing: shown only once there is something to read or you are typing, so an
## empty chat is just its input line, not a big grey box over the meadow (owner, 2026-12-06).
var _chat_bg: StyleBoxFlat
const CHAT_BG_ALPHA := 0.5
var hud_label: Label
var help_label: Label
var sfx_chime: AudioStreamPlayer
var sfx_arrive: AudioStreamPlayer
var settings: ClientSettings
var settings_menu: SettingsMenu
var pause_menu: PauseMenu ## Esc while you play: Resume, Settings, Controls, appearance, home, Quit
## Settings or Controls was opened from the Esc menu: closing it goes back there.
var _back_to_menu := false
var sfx_open: AudioStreamPlayer ## a window opens (Sfx.flap)
var sfx_close: AudioStreamPlayer ## a window closes (Sfx.flap)
var sfx_hover: AudioStreamPlayer ## the pointer or keyboard focus reaches a button (Sfx.tick, soft)
var sfx_press: AudioStreamPlayer ## a button is pressed (Sfx.press)
var look_window: LookWindow ## character creation (first login) and "Change appearance"
var _look_hid: Array = [] ## the HUD pieces the appearance window hid, shown again on close
var sfx_tick: AudioStreamPlayer ## a row stepped in the appearance window (Sfx.tick)
var time_dial: TimeDial
var compass: CompassStrip
var gather_prompt: GatherPrompt
var vitals_bar: VitalsBar ## health and stamina, bottom centre (protocol v7 s2c_vitals)
var hand_bar_view: HandBarView ## the hand bar's four slots, just right of the health bar (keys 1 to 4)
var sfx_draw: AudioStreamPlayer ## a hand bar key took something in hand or put it away (Sfx.draw)
var sfx_crack: AudioStreamPlayer ## a tool or weapon just cracked (Sfx.crack, Combat 4)
var sfx_snap: AudioStreamPlayer ## a tool or weapon broke (Sfx.snap, Combat 4)
var wear: Variant = null ## {item: fraction left} (s2c_wear, Wear.from_wire); null until the first one
var needs_icon: NeedsIcon ## hunger, left of the health bar, only when you're hungry (protocol v12 s2c_needs)
var thirst_icon: NeedsIcon ## thirst, left of the hunger mark, only when you're thirsty (survival plan step 3)
var sfx_drink: AudioStreamPlayer ## a drink from a lake, a river or a waterskin
var sfx_eat: AudioStreamPlayer ## you ate something (F)
var sfx_sizzle: AudioStreamPlayer ## meat went onto the fire (E at a lit campfire)
var sfx_rummage: AudioStreamPlayer ## searching a ruin's crate, chest, sack or body (Loot)
var sfx_lift: AudioStreamPlayer ## taking a dropped bundle up off the ground (Sfx.bundle(true))
## Ruin loot (Loot): the running search {key, kind, started} or {}, the spots searched this
## login {key: when (seconds)}, and the world's loot spots (RuinLayout), rebuilt when the
## world changes.
var _search := {}
var _searched := {}
var _loot_spots: Array = []
var _loot_cfg := {}
## Knocked down: the screen goes dark and you come to, lying in Spawn Meadow, and get up.
## No words (owner, 2026-11-25); CAME_TO_DARK s fully dark, then CAME_TO_FADE s back to light.
var came_to_shade: ColorRect
var hurt_edge: ColorRect ## HitFeel's red edge when a blow lands on you
var _came_to_t := INF
const LOOK_ZOMBAI_RANGE := 12.0 ## m: a traveller glances at a Zombai this close
const LOOK_FRIEND_RANGE := 6.0 ## m: with no Zombai about, a traveller standing still looks at someone this close
var _ground_fn := Callable(Terrain, "height") ## the turf under a foot (AvatarAnimator ctx.ground)
const CAME_TO_DARK := 0.35
const CAME_TO_FADE := 1.1
const CAME_TO_LIE := 0.7 ## s you lie there before getting up
var gather_watch := GatherWatch.new() ## everyone's gathers -> node hits and empty looks
var hand_kit := HandKit.new() ## what each traveller in view holds: the tool at work, the weapon swung
## Your hand bar (HandBar: keys 1 to 4, what you fight with), null until s2c_hands. A press of 1
## to 4 changes this copy at once, so the hand answers the key; s2c_hands then settles it.
var hands = null
var sfx_haul := {} ## node kind -> AudioStreamPlayer for Sfx.haul(kind)
var craft_window: CraftWindow
var sfx_craft: AudioStreamPlayer
var notice_line: NoticeLine ## centre-screen system notices (chat is for talking)
var sfx_nope: AudioStreamPlayer
var sfx_miss: AudioStreamPlayer ## a left-click that did nothing (GatherPrompt.click_missed)
var sfx_close_call: AudioStreamPlayer ## a grab's hands slapping shut on air behind your dodge (Sfx.close_call)
var _ramped_move := Vector2.ZERO ## the move you hold, eased by Momentum: what is predicted and sent
var _pack := {} ## your pack's counts (s2c_inventory): its weight picks your dodge (Burden)
var sfx_hurt: AudioStreamPlayer ## you lost health (VitalsBar thump)
var grime := Grime.new() ## mud and blood on every traveller in view (looks only)
var footsteps: Footsteps ## turf steps in time with every avatar's walk cycle
var reticle: Reticle
## Left-click gathering: a press the game itself took (cursor captured, no window or button
## under it) since the last frame, and whether that press is still held.
var _click_tap := false
var _click_down := false
var _dodge_held_until := -INF ## a dodge pressed just before the last one was over goes then (Dodge.BUFFER), until this clock
var _winded_until := -INF ## when the stamina bar last ran dry, plus Vitals.WINDED_SECONDS
## The attack keys (AttackInput): a right-click the game took since the last frame, when your
## own swing ends (from s2c_swing, on the _now() clock), and when the last c2s_attack went out.
var guard_input := GuardInput.new() ## right click held: the block (protocol v18)
## C held: the crouch (protocol v28). The same press-answer-retry rules as the guard: down on
## the press, the server's word after, asked again while held if the server stood you up.
var crouch_input := GuardInput.new()
var crouched := {} ## peer id -> true while they are crouched (s2c_crouch), kept for bodies not yet in view
var _charge_at := -1.0 ## when a left press that wants a swing went down (AttackInput.charge), -1 for none
var _charge_cancel := false ## that swing cancels a gather first
var sfx_guard: AudioStreamPlayer ## a blow landing on your raised guard
var sfx_parry: AudioStreamPlayer ## your guard raised in the last instant throws a grab off (Combat 2)
var _swing_until := 0.0
var _jump_at := -INF ## when Space last started your hop (Jump), on _now()'s clock
var _jump_token := 0 ## moves on with every hop, so a landing scuff belongs to its own jump
var _attack_sent_at := -INF
const SWING_TURN_RATE := 32.0 ## 1/s: how fast your body turns into your own swing (else 14)
var _swing_yaw := 0.0 ## the yaw your last swing went out with (SwingAim)
var _face_swing_until := -INF ## you face _swing_yaw until then: the swing's blow has landed
## The walker or grazer your swing settled on ({id, herd}, SwingAim.locked), or {}: the blow
## follows it through the windup (SwingTrack), from _swing_yaw0 at _swing_at until _swing_lands.
var _swing_lock := {}
var _swing_yaw0 := 0.0
var _swing_at := -INF
var _swing_lands := -INF
var sfx_whoosh_light: AudioStreamPlayer
var sfx_whoosh_heavy: AudioStreamPlayer
var sfx_thwack: AudioStreamPlayer ## your swing landed on something
var controls_overlay: ControlsOverlay
var pack_window: PackWindow
var pack_button: Button
var players_panel: PlayersPanel
var chest_window: ChestWindow ## your chest, open beside it (Building 4b, protocol v25)
var map_window: MapWindow ## the world map (M)
var players_button: Button
var controls_button: Button
var perf_overlay: PerfOverlay
## Item icons, drawn on a background thread from the moment the game starts.
var icon_shelf := IconShelf.new()
var herd := HerdView.new() ## the grazers in view (protocol v6), smoothed
var grazers: GrazerFigures ## draws them, in the world
var impact := ImpactPrediction.new() ## your blow felt the frame it lands, before the server's word
var zombai := ZombaiView.new() ## the Zombai walkers in view (protocol v10), smoothed
var zombai_figures: ZombaiFigures ## draws them and gives them voices, in the world
var night_rounds_cue := NightRoundsCue.new() ## hears a night's wave start (Gloam.night_round)
var sfx_rising: AudioStreamPlayer ## the far chorus when a wave starts (Sfx.rising)
var sfx_dawn: AudioStreamPlayer ## a night counted at dawn (Sfx.dawn, with the DawnTally card)
var dawn_tally: DawnTally ## "3 days survived", quietly at dawn (s2c_needs days and best_days)
var _args := {} ## command-line test hooks
var place_ghost: PlaceGhost ## the campfire you are about to set down (B), in the world
var placing := false ## a campfire or workbench is held up (pack right-click, or B): the ghost follows your aim
var _place_sent := false ## c2s_place("campfire") is out; waiting for s2c_place_result
var fires: Array = [] ## the campfires the server last sent ({id, pos, left}, CampfireProps.from_wire)
var _fires_follow := 0.0 ## seconds since the fire lights last moved to the nearest fires
var _hurt_at := -INF ## seconds (engine clock) you last lost health: a fight is on for Vitals.COMBAT_SECONDS
var _held_toasts: Array = [] ## [item, count] hauls that came in mid-fight, shown once it ends
var sfx_kindle: AudioStreamPlayer ## a campfire you set down catches
var placed_benches: PlacedBenches ## the workbenches players set down (s2c_benches, protocol v15)
var dropped_sack: DroppedSack ## the sack you dropped when knocked down (s2c_sack, protocol v17)
var ground_drops: GroundDropsView ## stacks dropped from packs, for anyone to pick up (s2c_drops, protocol v22)
var _pickup_sent := -1000.0 ## when E last asked to pick up a drop, so a held key sends one
var place_kind := Campfires.ITEM ## what B is setting down: "campfire" or "workbench" (Benches.ITEM)
var my_bench := Vector3.INF ## where your own workbench stands, if you set one down
var built_pieces: BuiltPieces ## the timber pieces players built (s2c_pieces, protocol v24), and the build ghost
var building := "" ## build mode (Building 3): the BuildPieces kind the ghost shows, "" when not building
var _pieces: Array = [] ## the last s2c_pieces, from_wire form
var _my_build := BuildPieces.new_state() ## your own pieces as a BuildPieces state, for the ghost's snap
var _unbuild_sent := -10.0
var _door_sent := -10.0
var _chest_sent := -10.0
var _bench_sent_at := Vector3.INF ## the spot a c2s_place("workbench") that is out aimed at


func start(p_net: Node, args: Dictionary) -> void:
	net = p_net
	settings = ClientSettings.load_from()
	# The saved Graphics level must be in force before the world is built: flora and motes
	# read Quality.level when they build, so a saved Low starts thin instead of building the
	# full Medium world and thinning it afterwards (qa's request, 2026-11-23).
	Quality.use(settings.graphics_quality)
	icon_shelf.start() # draws while you're on the login screen, so the first toast never hitches
	_setup_input()
	_build_ui()
	_build_audio()
	world = WorldBuilder.build()
	world.add_child(RuinKit.build()) # the ruin set pieces (Basics 4); none on Ashgrove
	world.set_meta("world_config", WorldGen.config())
	add_child(world)
	grazers = GrazerFigures.new()
	grazers.setup()
	world.add_child(grazers)
	zombai_figures = ZombaiFigures.new()
	zombai_figures.setup()
	world.add_child(zombai_figures)
	place_ghost = PlaceGhost.new()
	place_ghost.setup()
	world.add_child(place_ghost)
	placed_benches = PlacedBenches.new()
	world.add_child(placed_benches)
	built_pieces = BuiltPieces.new()
	built_pieces.setup()
	world.add_child(built_pieces)
	dropped_sack = DroppedSack.new()
	world.add_child(dropped_sack)
	ground_drops = GroundDropsView.new()
	world.add_child(ground_drops)
	camera = Camera3D.new()
	camera.far = 600.0
	camera.fov = 65.0
	add_child(camera)
	camera.position = Vector3(30, 25, 30)
	camera.look_at(Vector3(0, 2, 0))
	_apply_settings(settings)

	net.login_result.connect(_on_login_result)
	net.player_joined.connect(_on_player_joined)
	net.player_left.connect(_on_player_left)
	net.snapshot.connect(_on_snapshot)
	net.chat_message.connect(_on_chat)
	net.system_message.connect(_on_system)
	net.world_time.connect(_on_world_time)
	net.world_config.connect(_on_world_config)
	net.gather_begun.connect(_on_gather_begun)
	net.gather_ended.connect(_on_gather_ended)
	net.gather_result.connect(_on_gather_result)
	net.inventory_changed.connect(_on_inventory)
	net.pack_layout_changed.connect(func(p: Array): pack_window.seed_places(p))
	net.nodes_depleted.connect(_on_nodes_depleted)
	net.node_state.connect(_on_node_state)
	net.craft_result.connect(_on_craft_result)
	net.place_result.connect(_on_place_result)
	net.campfires_changed.connect(_on_campfires)
	net.benches_changed.connect(_on_benches)
	net.pieces_changed.connect(_on_pieces)
	net.chest_changed.connect(_on_chest)
	net.sack_changed.connect(_on_sack)
	net.drops_changed.connect(func(entries: PackedFloat32Array): ground_drops.sync(entries))
	net.held_changed.connect(_on_held)
	net.hands_changed.connect(_on_hands)
	net.wear_changed.connect(_on_wear)
	net.roster_changed.connect(_on_roster)
	net.unstuck_result.connect(_on_unstuck)
	net.wildlife_changed.connect(_on_wildlife)
	net.gloam_changed.connect(_on_zombai)
	net.gloam_struck.connect(_on_zombai_struck)
	net.vitals_changed.connect(_on_vitals)
	net.needs_changed.connect(func(needs: Dictionary):
		needs_icon.on_needs(needs)
		thirst_icon.on_needs(needs)
		dawn_tally.on_needs(needs))
	net.attack_refused.connect(_on_attack_refused)
	net.swing_begun.connect(_on_swing_begun)
	net.dodged.connect(_on_dodged)
	net.swing_landed.connect(_on_swing_landed)
	net.block_changed.connect(_on_block)
	net.crouch_changed.connect(_on_crouch)
	net.look_changed.connect(_on_look)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _set_status("Could not reach the server.", true))
	multiplayer.server_disconnected.connect(_on_server_disconnected)

	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	address_edit.text = str(args.get("address", cfg.get_value("login", "address", _default_address())))
	name_edit.text = cfg.get_value("login", "name", "")
	# Test hooks: --name=X --password=Y --autoconnect --screenshot=path.png --quit-after=8
	if args.has("name"):
		name_edit.text = str(args.name)
	if args.has("password"):
		password_edit.text = str(args.password)
	title_screen.focus_first.call_deferred()
	if args.has("open-settings"):
		settings_menu.open()
	if args.has("open-menu"):
		_open_menu_after_login.call_deferred()
	if args.has("open-workbench"):
		_open_workbench_after_login.call_deferred()
	if args.has("show-perf"):
		perf_overlay.toggle() # test hook: the F3 overlay in a screenshot
	if args.has("open-controls"):
		_open_controls_after_login.call_deferred()
	if args.has("open-pack"):
		_open_pack_after_login.call_deferred()
	if args.has("open-players"):
		_open_players_after_login.call_deferred()
	if args.has("open-map"):
		_open_map_after_login.call_deferred()
	if args.has("open-look"):
		_open_look_after_login.call_deferred()
	if args.has("autoconnect"):
		_on_connect_pressed.call_deferred()
	_args = args
	if args.has("screenshot"):
		_screenshot_later(str(args.screenshot), float(args.get("quit-after", "8")))


## Test hook (--open-workbench): opens the workbench window once logged in, as E would.
func _open_workbench_after_login() -> void:
	while not logged_in or not avatars.has(my_id):
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	craft_window.open(avatars[my_id].node.position)


## Test hook (--open-menu): opens the Esc menu once logged in, as Esc would.
func _open_menu_after_login() -> void:
	while not logged_in:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	pause_menu.open()


## Test hook (--open-controls): opens the F1 controls overlay once logged in, as F1 would.
func _open_controls_after_login() -> void:
	while not logged_in:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	controls_overlay.open()


## Test hook (--open-pack): opens the I pack window once logged in, as I would.
func _open_pack_after_login() -> void:
	while not logged_in:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	var spec := str(_args.get("open-pack", ""))
	if spec.contains(":"):
		# Test hook (--open-pack=ash_wood:12,stone:4): show that pack (display only, never sent),
		# and just before a --screenshot one more of the first item arrives, so the shot catches
		# that slot's gold glow and "+1" (see _screenshot_later).
		pack_window.seed_pack(_pack_spec(spec))
	pack_window.open()


## Test hook (--open-map): opens the M map once logged in and its sheet is painted, as M would.
## --open-map=2 opens it zoomed in that far on you.
func _open_map_after_login() -> void:
	while not logged_in or not avatars.has(my_id):
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	map_window.prepare()
	while not map_window.is_ready():
		await get_tree().process_frame
	map_window.open()
	var z := str(_args.get("open-map", "")).to_float()
	if z > 1.0:
		map_window.zoom = z
		map_window.center = MapWindow.clamp_center(z, MapWindow.uv_of(avatars[my_id].node.position))
	map_window.queue_redraw()


## Test hook (--open-players): opens the O players panel once logged in, as O would.
## --open-players=Ash,Wren adds those names to the real roster (display only), and just
## before a --screenshot the first of them arrives, so the shot catches the gold "just arrived".
func _open_players_after_login() -> void:
	while not logged_in:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	var spec := str(_args.get("open-players", ""))
	if spec != "":
		players_panel.on_roster(_players_spec(spec, players_panel.entries, true))
	players_panel.open()


## Test hook (--open-look, or --open-look=roll for a random look): opens the appearance
## window once logged in, as the Esc menu's "Change appearance" would.
func _open_look_after_login() -> void:
	while not logged_in or not avatars.has(my_id):
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	if not look_window.visible:
		_open_look(false)
	if str(_args.get("open-look", "")) == "roll":
		var r := RandomNumberGenerator.new()
		r.seed = 11
		look_window.set_look(Appearance.random(r))


## The real roster plus "Ash,Wren" as made-up players (negative ids, which no real peer has),
## for the test hook; `hold_first` leaves the first made-up player out (they arrive later).
## An old "Ash:9" spec still works: the number is ignored.
static func _players_spec(spec: String, real: Array, hold_first: bool) -> Array:
	var out: Array = []
	for r in real:
		if int(r.id) > 0:
			out.append({"id": int(r.id), "name": str(r.name)})
	var i := 0
	for part in spec.split(","):
		var name := part.split(":")[0].strip_edges()
		if name != "":
			if not (hold_first and i == 0):
				out.append({"id": -1 - i, "name": name})
			i += 1
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.name).nocasecmp_to(str(b.name)) < 0)
	return out


## "ash_wood:12,stone:4" -> {"ash_wood": 12, "stone": 4} (the --open-pack test hook).
static func _pack_spec(spec: String) -> Dictionary:
	var inv := {}
	for part in spec.split(","):
		var kv := part.split(":")
		if kv.size() == 2:
			inv[kv[0]] = kv[1].to_int()
	return inv


func _screenshot_later(path: String, wait: float) -> void:
	if str(_args.get("open-pack", "")).contains(":"):
		await get_tree().create_timer(maxf(0.0, wait - 0.4)).timeout
		var inv := _pack_spec(str(_args["open-pack"]))
		if not inv.is_empty():
			var first := str(inv.keys()[0])
			inv[first] = int(inv[first]) + 1
			pack_window.seed_pack(inv)
		await get_tree().create_timer(0.4).timeout
	elif str(_args.get("open-players", "")) != "":
		await get_tree().create_timer(maxf(0.0, wait - 0.4)).timeout
		players_panel.on_roster(_players_spec(str(_args["open-players"]), players_panel.entries, false))
		await get_tree().create_timer(0.4).timeout
	elif _args.has("show-notice"):
		# Test hook (--show-notice): a centre-screen refusal notice, just before the shot.
		await get_tree().create_timer(maxf(0.0, wait - 0.4)).timeout
		var words = _args["show-notice"]
		notice_line.show_notice(words if words is String and words != "" else "This ash is spent; it comes back in about 3 minutes. The nearest ash is 23 m to the north-east.")
		await get_tree().create_timer(0.4).timeout
	elif _args.has("show-vitals"):
		# Test hook (--show-vitals=hp:stamina, default 34:20): the health and stamina bar just
		# after a hit from full, caught with the chip still showing.
		await get_tree().create_timer(maxf(0.0, wait - 0.3)).timeout
		var parts := str(_args["show-vitals"]).split(":")
		var hp := int(parts[0]) if parts.size() > 0 and parts[0].is_valid_int() else 34
		var st := int(parts[1]) if parts.size() > 1 and parts[1].is_valid_int() else 20
		vitals_bar.visible = true
		vitals_bar.on_vitals(100, 100, 100, 100)
		_on_vitals(hp, 100, st, 100)
		await get_tree().create_timer(0.3).timeout
	elif _args.has("show-toast"):
		# Test hook (--show-toast=ash_wood): a "+2 Ash wood" toast with its icon, just before the shot.
		await get_tree().create_timer(maxf(0.0, wait - 0.4)).timeout
		var item := str(_args["show-toast"])
		gather_prompt.show_toast(GatherPrompt.toast_text({"qty": 2, "label": Inventory.label(item), "in_pack": 6}), item)
		await get_tree().create_timer(0.4).timeout
	else:
		await get_tree().create_timer(wait).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[client] screenshot saved to ", path)
	get_tree().quit(0)


func _default_address() -> String:
	var f := "res://client/default_server.txt"
	if FileAccess.file_exists(f):
		var t := FileAccess.get_file_as_string(f).strip_edges()
		if t != "":
			return t
	return "127.0.0.1:%d" % GameConfig.DEFAULT_PORT


# --- input ---

func _setup_input() -> void:
	ControlsOverlay.install_input() # every default key lives in one table, shown by the F1 overlay


## Tab (and I) open and shut the pack before the GUI sees the key: Tab is also Godot's "next
## control" key, so a button clicked earlier (the Pack button) would swallow it as focus
## navigation and the pack would never open (owner, 2026-12-15: "Tab should open inventory").
## Typing in chat, the login screen, the menus and the look window keep the key.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.is_action("toggle_pack")):
		return
	if not logged_in or settings_menu.visible or pause_menu.visible or look_window.visible or chat_edit.has_focus():
		return
	_toggle_pack()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if placing:
			_cancel_place()
		elif look_window.visible:
			look_window.cancel()
		elif controls_overlay.visible:
			controls_overlay.close()
		elif pack_window.visible:
			pack_window.close()
		elif players_panel.visible:
			players_panel.close()
		elif chest_window.visible:
			chest_window.close()
		elif map_window.visible:
			map_window.close()
		elif craft_window.visible:
			craft_window.close()
		elif chat_edit.has_focus():
			chat_edit.release_focus()
		elif settings_menu.visible:
			settings_menu.close()
		elif not logged_in:
			settings_menu.open() # the login screen has no game menu
		else:
			pause_menu.toggle()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.is_action("toggle_perf"):
		perf_overlay.toggle() # works anywhere, even on the login screen, and never takes the cursor
		get_viewport().set_input_as_handled()
		return
	if not logged_in or settings_menu.visible or pause_menu.visible:
		return
	if look_window.visible:
		# Up/Down pick a row, Left/Right step it, R rolls, Enter saves (keys held repeat).
		if event is InputEventKey and event.pressed:
			var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
			if look_window.key(code):
				get_viewport().set_input_as_handled()
				return
		# Drag anywhere off the window to turn the camera round your traveller.
		if event is InputEventMouseMotion and (event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT)) != 0:
			look_window.drag(event.relative.x)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.is_action("toggle_controls"):
		if not craft_window.visible and not pack_window.visible and not players_panel.visible and not map_window.visible:
			controls_overlay.toggle()
			if controls_overlay.visible:
				chat_edit.release_focus()
				sfx_open.play()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.is_action("toggle_pack"):
		_toggle_pack()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.is_action("toggle_players"):
		_toggle_players()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.is_action("toggle_map"):
		_toggle_map()
		get_viewport().set_input_as_handled()
		return
	if controls_overlay.visible or pack_window.visible or players_panel.visible or map_window.visible or chest_window.visible:
		return
	if craft_window.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.is_action("interact"):
			craft_window.close()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam.turn(look_delta(event.relative, settings))
	elif event is InputEventMouseButton and event.pressed and building != "" and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# Build mode: the wheel goes through the pieces instead of zooming.
		_start_build(BuildMode.step(building, -1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and placing and (event.is_action("click_use") or event.is_action("block")):
		# While the ghost is up, left click sets it down and right click puts it away (owner,
		# 2026-12-01: "place stuff with left click like a regular game"): neither swings,
		# gathers nor blocks.
		if event.is_action("click_use"):
			_confirm_place()
		else:
			_cancel_place()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.is_action("click_use") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_click_tap = true
			_click_down = true
			get_viewport().set_input_as_handled()
		elif event.is_action("block") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			get_viewport().set_input_as_handled() # held, read each frame in _update_guard
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam.zoom(-1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam.zoom(1.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			chat_feed.wake()
			chat_edit.grab_focus()
			get_viewport().set_input_as_handled()
		elif event.is_action("place"):
			# B: hold up the first thing you can set down; B again holds up the next one you
			# carry, or puts it away. Left click sets it down.
			# With a hammer in the pack, after those comes build mode (Building 3).
			if building != "":
				_cancel_place()
			elif placing:
				var nxt := PlaceGhost.next_kind(gather_prompt.pack, place_kind)
				if nxt != "":
					_start_place(nxt)
				elif BuildMode.has_hammer(gather_prompt.pack):
					_start_build(BuildMode.first_kind(_my_build))
				else:
					_cancel_place()
			elif PlaceGhost.first_kind(gather_prompt.pack) == "" and BuildMode.has_hammer(gather_prompt.pack):
				_start_build(BuildMode.first_kind(_my_build))
			else:
				_start_place()
			get_viewport().set_input_as_handled()
		elif event.is_action("eat"):
			# Eat the best food in the pack (Server.eat_request, carried by c2s_place). The
			# hunger mark filling and the bite sound are the answer.
			# F drinks instead when thirst is the worse need and there is water to hand.
			var me_pos: Vector3 = avatars[my_id].node.position if avatars.has(my_id) else Vector3.ZERO
			net.play.c2s_place.rpc_id(1, NeedsIcon.f_word(needs_icon.hunger, thirst_icon.hunger, gather_prompt.pack, Needs.at_fresh_water(me_pos)))
			get_viewport().set_input_as_handled()
		elif event.is_action("jump"):
			_jump() # Space: hop (Jump), drawn on the press
			get_viewport().set_input_as_handled()
		elif event.is_action("dodge"):
			# Ctrl: dodge the way you hold the move keys, or straight back (Dodge.heading). It
			# answers on the press: the dash, the body's dodge and the rush of air start here
			# (Prediction), and s2c_dodge confirms it or takes it back.
			_dodge(Dodge.heading(_move_vector(), ActionCamera.facing_yaw(cam.move_yaw())))
			get_viewport().set_input_as_handled()
		elif HandInput.slot_for(event) >= 0:
			_take_in_hand(HandInput.slot_for(event))
			get_viewport().set_input_as_handled()
		elif event.is_action("use_bandage"):
			# Put a bandage on (Server.use_bandage, carried by c2s_place). The health bar
			# filling is the answer; only a refusal says anything.
			net.play.c2s_place.rpc_id(1, Vitals.BANDAGE_ITEM)
			get_viewport().set_input_as_handled()
		elif event.is_action("swap_shoulder"):
			settings.shoulder_right = not settings.shoulder_right
			cam.side = settings.shoulder_side()
			settings.save_to()
			get_viewport().set_input_as_handled()


## Camera yaw and pitch change for a mouse movement, after sensitivity and invert Y.
static func look_delta(relative: Vector2, s: ClientSettings) -> Vector2:
	return Vector2(-relative.x * 0.006, -relative.y * 0.004 * s.pitch_sign()) * s.mouse_sensitivity


func _apply_settings(s: ClientSettings) -> void:
	AudioServer.set_bus_volume_db(0, s.volume_db())
	AudioServer.set_bus_mute(0, s.master_volume <= 0.0)
	camera.far = s.draw_distance
	camera.fov = s.field_of_view
	cam.side = s.shoulder_side()
	Quality.use(s.graphics_quality)
	for sun in world.find_children("*", "DirectionalLight3D", true, false):
		sun.shadow_enabled = s.shadow_quality > 0
		if s.shadow_quality > 0:
			sun.directional_shadow_max_distance = s.shadow_distance()


## True while a window that frees the cursor is open (Settings, the workbench, the F1 controls).
func window_open() -> bool:
	return settings_menu.visible or pause_menu.visible or craft_window.visible or controls_overlay.visible or pack_window.visible or players_panel.visible or look_window.visible or map_window.visible or chest_window.visible


## Tab, I or the Pack button: open or shut the pack window (not over another window).
func _toggle_pack() -> void:
	if craft_window.visible or controls_overlay.visible or settings_menu.visible or pause_menu.visible or players_panel.visible or map_window.visible:
		return
	pack_window.toggle()
	if pack_window.visible:
		chat_edit.release_focus()
		sfx_open.play()


## O or the Players button: open or shut the players panel (not over another window).
func _toggle_players() -> void:
	if craft_window.visible or controls_overlay.visible or settings_menu.visible or pause_menu.visible or pack_window.visible or map_window.visible:
		return
	players_panel.toggle()
	if players_panel.visible:
		chat_edit.release_focus()
		sfx_open.play()


## M: open or shut the world map (not over another window), on you and facing the camera's way.
func _toggle_map() -> void:
	if craft_window.visible or controls_overlay.visible or settings_menu.visible or pause_menu.visible or pack_window.visible or players_panel.visible:
		return
	if avatars.has(my_id):
		map_window.feed(avatars[my_id].node.position, CompassStrip.heading(cam.yaw))
	map_window.toggle()
	if map_window.visible:
		chat_edit.release_focus()
		sfx_open.play()


func _move_vector() -> Vector2:
	if chat_edit.has_focus() or window_open():
		return Vector2.ZERO
	var f := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var r := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	# You face where the camera looks while you move, so backing off is a walk, not a run
	# (Movement.limit_for_facing; the server caps it the same way).
	return _capped_move(ActionCamera.move_vector(f, r, cam.move_yaw()))


## `m` capped as the server caps it: by your facing, a crouch and a raised guard. The eased
## move (Momentum) is capped again, so a turn or a raised guard never runs ahead of the server.
func _capped_move(m: Vector2) -> Vector2:
	m = Movement.limit_for_facing(m, _swing_yaw if _facing_swing() else ActionCamera.facing_yaw(cam.move_yaw()))
	if crouch_input.up:
		m = Crouch.limit_move(m) # crouched, you creep, as on the server
	return Guard.limit_move(m) if guard_input.up else m # a guard is held at a walk, as on the server


## Whether your body is still committed to your last swing: from the press until its blow
## lands (Server._on_input holds your facing the same way).
func _facing_swing() -> bool:
	return _now() < _face_swing_until


## Whether your swing is still turning after the one it settled on (SwingTrack): in its windup.
func _tracking() -> bool:
	return not _swing_lock.is_empty() and _now() < _swing_lands and _facing_swing()


## Turn your swing after the walker (or grazer) it settled on, where you see it now, within
## SwingTrack.follow's bound (the server takes the same yaw only within the same bound).
func _follow_lock() -> void:
	if not _tracking():
		return
	var id := int(_swing_lock.id)
	var now := _now()
	var at: Vector3
	if bool(_swing_lock.get("herd", false)):
		if not herd.has(id):
			_swing_lock = {}
			return
		at = herd.position(id, now)
	else:
		if not zombai.has(id):
			_swing_lock = {}
			return
		at = zombai.position(id, now)
	var from: Vector3 = prediction.position if prediction.has_position else (avatars[my_id].node as Node3D).position
	_swing_yaw = SwingTrack.follow(_swing_yaw0, SwingTrack.yaw_to(from, at, _swing_yaw), _swing_at, now, _swing_lands)
	if avatars.has(my_id):
		avatars[my_id].yaw = _swing_yaw


## What a swing may settle on (SwingAim): the walkers and grazers you see, where you see them.
func _swing_targets() -> Array:
	var now := _now()
	var out := []
	for id in zombai.walkers.keys():
		var k := zombai.kind(int(id))
		out.append({"id": int(id), "pos": zombai.position(int(id), now), "radius": float(Gloam.KINDS.get(k, Gloam.KINDS.walker).radius)})
	for cid in herd.ids():
		out.append({"id": int(cid), "pos": herd.position(int(cid), now), "radius": Wildlife.BODY_RADIUS, "herd": true})
	return out


func _process(delta: float) -> void:
	icon_shelf.pump() # draws the item icons ahead, 3 ms a frame, until they are all done
	perf_overlay.step(delta)
	if avatars.has(my_id): # a roof and a fire mend you (Shelter): the health bar glows warm
		var me_at: Vector3 = avatars[my_id].node.position
		vitals_bar.shelter = Shelter.level(me_at, Shelter.warm_in(fires, me_at))
	vitals_bar.step(delta)
	hand_bar_view.step(delta, pack_window.visible)
	needs_icon.step(delta)
	thirst_icon.step(delta)
	notice_line.step(delta)
	if dawn_tally.step(delta, in_fight()):
		sfx_dawn.play()
	_step_came_to(delta)
	_step_hurt_edge()
	if not _held_toasts.is_empty() and not in_fight():
		for h in _held_toasts:
			gather_prompt.on_result(str(h[0]), int(h[1]))
		_held_toasts.clear()
	if pause_menu.visible:
		pause_menu.refresh_home(Time.get_ticks_msec())
	pack_window.step(delta, avatars[my_id].node.position if logged_in and avatars.has(my_id) else Vector3.INF)
	players_panel.step(delta)
	map_window.step(delta)
	grazers.sync(herd, _now(), delta)
	zombai_figures.eyes.clear()
	zombai_figures.loud.clear()
	for aid in avatars:
		var ap := (avatars[aid].node as Node3D).position
		zombai_figures.eyes.append(ap)
		if (avatars[aid].anim as AvatarAnimator).speed > HoundBody.PRICK_SPEED:
			zombai_figures.loud.append(ap)
	zombai_figures.ear_pos = prediction.position if logged_in and prediction.has_position else Vector3.INF
	zombai_figures.ear_forward = -camera.global_transform.basis.z if camera.is_inside_tree() else Vector3.ZERO
	zombai_figures.sync(zombai, _now(), delta)
	if logged_in and night_rounds_cue.step(delta, TimeDial.current_seconds()):
		sfx_rising.play()
	# What you hold, eased in and out (Momentum): you build to a run and slow to a stop with
	# some weight, and that eased move is what is predicted and sent.
	_ramped_move = Momentum.toward(_ramped_move, _move_vector(), delta) if logged_in else Vector2.ZERO
	_ramped_move = _capped_move(_ramped_move) if _ramped_move != Vector2.ZERO else _ramped_move
	var move := _ramped_move
	if logged_in and prediction.has_position:
		# seq + 1 is the input that will carry this frame's walk to the server.
		prediction.advance(seq + 1, move, delta)
		_step_held_dodge()
	var t := 1.0 - exp(-14.0 * delta)
	var ear: Vector3 = prediction.position if logged_in and prediction.has_position else camera.position
	for id in avatars:
		var a: Dictionary = avatars[id]
		var n: Node3D = a.node
		var hop := 0.0
		if id == my_id and prediction.has_position:
			hop = Jump.height(_now() - _jump_at) # your hop is drawn here, on top of the walk
			n.position = prediction.position + Vector3(0, hop, 0)
		else:
			n.position = n.position.lerp(a.target, t)
		# Into your own swing the body turns fast (SWING_TURN_RATE): it is square on the line
		# the blow is checked along before the windup ends, even a quick jab's.
		n.rotation.y = lerp_angle(n.rotation.y, a.yaw, 1.0 - exp(-SWING_TURN_RATE * delta) if id == my_id and _facing_swing() else t)
		# The whole body moves on its skeleton: idle, walk and run by rendered speed; while
		# gathering it turns to the node and works it (AvatarAnimator).
		var anim: AvatarAnimator = a.anim
		var gathering: Dictionary = ResourceNodes.get_by_id(int(gather_watch.running[id])) if gather_watch.running.has(id) else {}
		var ctx := {"pos": n.position, "yaw": n.rotation.y, "gather": gathering, "ground": _ground_fn, "height": hop}
		_look_for(id, n, anim, ctx)
		anim.cold = cold_of(grime.wet(id), Lamps.night_glow(DayNight.now_fraction()))
		anim.warm = warm_of(fires, n.position, n.rotation.y + anim.turn)
		var wl := Terrain.water_level()
		anim.wade = clampf(wl - n.position.y, 0.0, 2.0) if is_finite(wl) else 0.0
		anim.wounded = wound_of(vitals_bar.hp, vitals_bar.max_hp) if id == my_id and vitals_bar.known else 0.0
		anim.step(delta, ctx)
		anim.apply(a.skel)
		RealBody.set_wince(a.skel, anim.wince()) # straining, hurt: on the near face only
		RealBody.set_pant(a.skel, anim.pant()) # winded: gasping through an open mouth
		grime.step(id, n.position, delta)
		RealBody.set_wear(a.skel, grime.mud(id), grime.blood(id), grime.wet(id)) # mud, blood, wet
		_update_hand(id, a)
		footsteps.step(id, n, anim, my_id, ear)
	if not logged_in:
		# Slow orbit over the world behind the login screen.
		cam_yaw += delta * 0.05
		camera.position = Vector3(sin(cam_yaw) * 60.0, 32.0, cos(cam_yaw) * 60.0)
		camera.look_at(Vector3(0, 2, 0))
		return
	_update_chat_fade(delta)
	_update_mouse_capture()
	cam.set_free_look(Input.is_action_pressed("free_look") and not chat_edit.has_focus() and not window_open())
	_send_accum += delta
	if _send_accum >= GameConfig.TICK_DT:
		_send_accum = 0.0
		if move != _last_sent or move != Vector2.ZERO or placing or seq % 10 == 0 or _tracking():
			seq += 1
			# While moving you face where the camera looks (or your kept heading in free-look);
			# while placing a campfire you turn to aim it, standing still.
			var yaw: float = ActionCamera.facing_yaw(cam.move_yaw()) if move != Vector2.ZERO or placing else (avatars[my_id].yaw if avatars.has(my_id) else 0.0)
			if _facing_swing():
				_follow_lock()
				yaw = _swing_yaw # committed to the blow until it lands (the server holds it too)
			net.c2s_input.rpc_id(1, seq, move, yaw)
			_last_sent = move
			if avatars.has(my_id):
				avatars[my_id].yaw = yaw # turn now; the server only echoes what we sent
		else:
			seq += 1
	if avatars.has(my_id):
		var me: Node3D = avatars[my_id].node
		cam.rolling = Dodge.is_dashing(prediction.dash, prediction.clock)
		var xf := cam.step(me.position, delta, Callable(Terrain, "height"), ActionCamera.camera_solids(me.position))
		if look_window.visible:
			# The appearance window: face your traveller from the front, a little to one side.
			var portrait := look_camera(me.position, avatars[my_id].yaw + look_window.orbit)
			camera.transform = camera.transform.interpolate_with(portrait, 1.0 - exp(-8.0 * delta))
		else:
			camera.transform = HitFeel.kicked(xf, hit_feel.camera_tilt(_now()))
		if compass.due(delta):
			compass.feed(cam.yaw, me.position, other_positions(), herd_positions())
		if map_window.visible:
			map_window.feed(me.position, CompassStrip.heading(cam.yaw))
		_update_gather(delta, me.position, xf.origin, -xf.basis.z)
		_update_guard()
		_update_crouch()
		_update_bench(delta, me.position)
		_update_cook(me.position)
		_update_pickup(me.position)
		_update_search(me.position)
		_update_drink(me.position)
		_update_place(delta, me.position)
		_update_door(me.position)
		_update_chest(me.position)
		_follow_fires(delta, me.position)
		hud_label.text = hud_text(WorldGen.world_name(), avatars.size())
		perf_overlay.where = "%.0f, %.0f" % [me.position.x, me.position.z]


## The "[E] Chop Ember Ash" prompt: press or hold E near a node to start a timed gather on
## it (c2s_gather_start), E again or moving stops it (c2s_gather_cancel). The node it targets
## is the one under the reticle (look-to-interact), else the nearest live one. Left-click
## does the same on the node under the reticle only; only a click the game took counts (see
## _unhandled_input), so the click that closes a window or presses a button never gathers.
func _update_gather(delta: float, my_pos: Vector3, eye: Vector3, look: Vector3) -> void:
	var free := not chat_edit.has_focus() and not window_open()
	var held := Input.is_action_pressed("interact") and free
	var pressed := Input.is_action_just_pressed("interact") and free
	_click_down = _click_down and free and Input.is_action_pressed("click_use")
	var click_pressed := _click_tap and free
	_click_tap = false
	var now := Time.get_ticks_msec() / 1000.0
	var was_gathering := gather_prompt.gathering()
	var op := gather_prompt.update(delta, my_pos, TimeDial.current_seconds(), now, held, pressed, _move_vector() != Vector2.ZERO, eye, look, _click_down, click_pressed)
	var t := gather_prompt.current_target()
	var swinging := _now() < _swing_until
	var attack := AttackInput.decide(click_pressed, false, op, t, was_gathering, false, swinging, _now() - _attack_sent_at, guard_input.up)
	if not attack.is_empty():
		# Tap or hold? The press starts a charge; the release (light) or the hold (heavy)
		# sends the swing (AttackInput.charge).
		_charge_at = _now()
		_charge_cancel = bool(attack.cancel_gather)
		attack = {}
	if _charge_at >= 0.0:
		if guard_input.up or not free:
			_charge_at = -1.0
		else:
			var kind := AttackInput.charge(_charge_at, Input.is_action_pressed("click_use"), _now())
			if kind != "":
				attack = {"kind": kind, "cancel_gather": _charge_cancel or gather_prompt.gathering()}
				_charge_at = -1.0
	if attack.is_empty() and gather_prompt.click_missed and not swinging and sfx_miss != null:
		sfx_miss.play()
	reticle.active = not t.is_empty() and bool(t.can)
	_highlight_target(-1 if t.is_empty() or chat_edit.has_focus() else int(t.id))
	match str(op.get("op", "")):
		"start":
			net.play.c2s_gather_start.rpc_id(1, int(op.node))
		"cancel":
			net.play.c2s_gather_cancel.rpc_id(1)
	if not attack.is_empty():
		# The server never cuts a gather short for a swing: cancel it first (reliable, ordered).
		if bool(attack.cancel_gather) and str(op.get("op", "")) != "cancel":
			net.play.c2s_gather_cancel.rpc_id(1)
		# The blow goes where the reticle points, and settles on the walker it is on (SwingAim).
		var weapon := SwingPrediction.weapon_for(gather_prompt.pack, hands)
		var aim_at := _swing_targets()
		var swing_yaw := SwingAim.yaw_for(my_pos, eye, look, weapon, str(attack.kind), aim_at, ActionCamera.facing_yaw(cam.move_yaw()))
		# ... and follows the one it settled on through its windup (SwingTrack; melee only).
		var lock := SwingAim.locked(my_pos, eye, look, weapon, str(attack.kind), aim_at) if SwingTrack.tracks(weapon) else {}
		_swing_lock = {} if lock.is_empty() else {"id": int(lock.id), "herd": bool(lock.get("herd", false))}
		_swing_yaw0 = swing_yaw
		_swing_at = _now()
		_swing_lands = _now() + Weapons.hit_at(weapon, str(attack.kind))
		net.play.c2s_attack.rpc_id(1, str(attack.kind), swing_yaw)
		_attack_sent_at = _now()
		# You face the blow until it lands (the server holds it too): the body never turns
		# off the line the blow is checked along.
		_swing_yaw = swing_yaw
		var a := Weapons.attack(weapon, str(attack.kind))
		_face_swing_until = _now() + (float(a.windup) + float(a.active) if not a.is_empty() else 0.0)
		if avatars.has(my_id):
			avatars[my_id].yaw = swing_yaw # turn into the blow now, not the old heading
			_predict_swing(str(attack.kind))
	_apply_node_ops(gather_watch.tick(now))


## The workbench: "[E] Use Workbench" when you stand at it (and no node is in reach), E opens
## the crafting window. Its Craft presses go out as c2s_craft (see _setup_ui).
func _update_bench(delta: float, my_pos: Vector3) -> void:
	# A door of yours within reach takes E first (_update_door), and build mode keeps E for
	# taking pieces down.
	var at_bench := CraftWindow.near_bench(my_pos) and gather_prompt.current_target().is_empty() and building == "" \
		and BuildPieces.door_near(_my_build, "me", my_pos).is_empty() and BuildPieces.chest_near(_my_build, "me", my_pos).is_empty() \
		and BuildPieces.brazier_near(_my_build, "me", my_pos).is_empty() and BuildPieces.drum_near(_my_build, "me", my_pos).is_empty()
	var free := not chat_edit.has_focus() and not window_open()
	gather_prompt.show_hint("[E] Use Workbench" if at_bench and free else "")
	# The bench glows warm exactly while its prompt shows (a no-op when nothing changes).
	var lit := at_bench and free
	var spawn_bench := world.get_node_or_null("Workbench")
	var at_spawn := spawn_bench != null and Vector2(my_pos.x, my_pos.z).distance_to(Crafting.workbench_xz()) <= Crafting.BENCH_RANGE
	Workbench.set_highlight(spawn_bench, lit and at_spawn)
	placed_benches.set_highlight(my_pos, lit and not at_spawn)
	if at_bench and free and Input.is_action_just_pressed("interact"):
		craft_window.open(my_pos)
		sfx_open.play()
	craft_window.tick(delta, my_pos)


## Cooking: standing at a lit campfire (Campfires.WARM_RADIUS) with raw meat in the pack shows
## "[E] Cook 3 raw meat"; E sends c2s_place("cook") and the server cooks all of it at once.
func _update_cook(my_pos: Vector3) -> void:
	var raw := int(gather_prompt.pack.get("raw_meat", 0))
	var free := not chat_edit.has_focus() and not window_open() and not placing
	if raw <= 0 or not free or not gather_prompt.current_target().is_empty() or CraftWindow.near_bench(my_pos):
		return
	if not at_lit_fire(my_pos):
		return
	gather_prompt.show_hint("[%s] Cook %d raw meat" % [NeedsIcon.key_name("interact", "E"), raw])
	if Input.is_action_just_pressed("interact"):
		net.play.c2s_place.rpc_id(1, "cook")


## A stack lying on the ground (GroundDrops, protocol v22): standing at one shows
## "[E] Pick up 12 Ash wood"; E sends c2s_place("pickup") and the haul toast is the answer.
## It takes E before a ruin's crate or the water, because you stand at it on purpose.
func _update_pickup(my_pos: Vector3) -> void:
	var free := not chat_edit.has_focus() and not window_open() and not placing and _search.is_empty()
	if not free or not gather_prompt.current_target().is_empty() or CraftWindow.near_bench(my_pos):
		return
	if int(gather_prompt.pack.get("raw_meat", 0)) > 0 and at_lit_fire(my_pos):
		return # the cook prompt has this E
	var d: Dictionary = ground_drops.nearest(my_pos)
	if d.is_empty():
		return
	gather_prompt.show_hint(GroundDrops.prompt(str(d.item), int(d.n), NeedsIcon.key_name("interact", "E")))
	if Input.is_action_just_pressed("interact") and _now() - _pickup_sent > 0.3:
		_pickup_sent = _now()
		net.play.c2s_place.rpc_id(1, "pickup")
		_stoop_for() # at once, before the server answers: the hand goes down on the press


## Taking a bundle up (dropping and taking in sound and motion): you stoop to it
## (AvatarClips.stoop) and a light hessian rustle comes from it (Sfx.bundle(true)). If the pack
## is full the server's "no room" note follows; the stoop still reads as having tried.
func _stoop_for() -> void:
	if avatars.has(my_id):
		(avatars[my_id].anim as AvatarAnimator).stoop()
	if sfx_lift != null:
		sfx_lift.play()


## Whether a drop lies within reach of `pos`: its prompt has the E (_update_pickup).
func at_drop(pos: Vector3) -> bool:
	return ground_drops != null and not ground_drops.nearest(pos).is_empty()


## Ruin loot (Loot): standing at a crate, chest, sack or body in a ruin shows
## "[E] Search the chest"; E sends c2s_place("search") and the bar fills for
## Loot.SEARCH_SECONDS while the server searches. Walking off stops it. What you find comes
## back as haul toasts (s2c_gather_result), the end as s2c_place_result("search").
func _update_search(my_pos: Vector3) -> void:
	var now := _now()
	if not _search.is_empty():
		var p := clampf((now - float(_search.started)) / Loot.SEARCH_SECONDS, 0.0, 1.0)
		gather_prompt.show_progress(Loot.text("begin", str(_search.kind)), p)
		if now - float(_search.started) > Loot.SEARCH_SECONDS + 3.0:
			_search = {} # the answer never came: let the player try again
		return
	var free := not chat_edit.has_focus() and not window_open() and not placing
	if not free or not gather_prompt.current_target().is_empty() or CraftWindow.near_bench(my_pos):
		return
	if int(gather_prompt.pack.get("raw_meat", 0)) > 0 and at_lit_fire(my_pos):
		return # the cook prompt has this E
	if at_drop(my_pos):
		return # the pickup prompt has it
	# Your own sack first, as the server does (search_start): it is what you walked back for.
	var spot := Loot.nearest([own_sack_spot()], my_pos) if not own_sack_spot().is_empty() else {}
	if spot.is_empty():
		spot = Loot.nearest(loot_spots(), my_pos)
	if spot.is_empty():
		return
	var k := Sacks.SPOT_KEY if str(spot.kind) == Sacks.KIND else Loot.key(spot)
	if _searched.has(k) and now - float(_searched[k]) < Loot.REFILL:
		gather_prompt.show_hint("Searched", true)
		return
	gather_prompt.show_hint(Loot.prompt(str(spot.kind), NeedsIcon.key_name("interact", "E")))
	if Input.is_action_just_pressed("interact"):
		_search = {"key": k, "kind": str(spot.kind), "started": now}
		net.play.c2s_place.rpc_id(1, "search")
		sfx_rummage.play()


## Fresh water (Needs.at_fresh_water): at a lake or river, "[E] Drink" (or "[E] Fill
## waterskins" when you're not thirsty but carry empty ones); E sends c2s_place("drink").
func _update_drink(my_pos: Vector3) -> void:
	var free := not chat_edit.has_focus() and not window_open() and not placing and _search.is_empty()
	if not free or not gather_prompt.current_target().is_empty() or CraftWindow.near_bench(my_pos):
		return
	if int(gather_prompt.pack.get("raw_meat", 0)) > 0 and at_lit_fire(my_pos):
		return # the cook prompt has this E
	if not Loot.nearest(loot_spots(), my_pos).is_empty() or at_drop(my_pos):
		return # the search or pickup prompt has it
	var empties := int(gather_prompt.pack.get("waterskin", 0))
	var thirsty := thirst_icon.hunger < roundi(Needs.FULL_AT)
	if (not thirsty and empties <= 0) or not Needs.at_fresh_water(my_pos):
		return
	var key := NeedsIcon.key_name("interact", "E")
	gather_prompt.show_hint("[%s] Drink" % key if thirsty else "[%s] Fill waterskins" % key)
	if Input.is_action_just_pressed("interact"):
		net.play.c2s_place.rpc_id(1, "drink")


## The running world's loot spots, rebuilt when the world changes (a wipe, a new server).
func loot_spots() -> Array:
	var cfg := WorldGen.config()
	if cfg != _loot_cfg:
		_loot_cfg = cfg
		_loot_spots = RuinLayout.all_loot_spots()
	var own := own_sack_spot()
	if not own.is_empty():
		return [own] + _loot_spots
	return _loot_spots


## Your dropped sack as a Loot spot (DroppedSack.spot), or {} when none lies out.
func own_sack_spot() -> Dictionary:
	return dropped_sack.spot() if dropped_sack != null else {}


## Whether `pos` is within Campfires.WARM_RADIUS of a fire the server says is burning.
func at_lit_fire(pos: Vector3) -> bool:
	for f in fires:
		var fp: Vector3 = f.pos
		if Vector2(fp.x - pos.x, fp.z - pos.z).length() <= Campfires.WARM_RADIUS:
			return true
	return false


## World's warm glow on the node E would gather (the one under the reticle, else the nearest).
func _highlight_target(id: int) -> void:
	var nodes := world.get_node_or_null("ResourceNodes") as Node3D
	if nodes == null:
		return
	if id >= 0:
		NodeProps.set_highlight(nodes, id, true)
	else:
		var lit := NodeProps.highlighted(nodes)
		if lit >= 0:
			NodeProps.set_highlight(nodes, lit, false)


## The cursor is captured (hidden, mouse turns the camera) while you play, and freed while you
## type in chat, have Settings open, or the game window is in the background.
func _update_mouse_capture() -> void:
	var want := ActionCamera.wants_capture(logged_in, chat_edit.has_focus(), window_open(), get_window().has_focus())
	var mode := Input.MOUSE_MODE_CAPTURED if want else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode
	reticle.visible = logged_in and not window_open()


## The top-left line: where you are and who is here. No coordinates (owner, 2026-12-06:
## dev info made the HUD feel unfinished; F3 still shows the numbers).
static func hud_text(world_name: String, online: int) -> String:
	return "%s  ·  %d online" % [world_name, online]


## Rendered positions of every other player in the world (for the compass strip).
func other_positions() -> Array:
	var out: Array = []
	for id in avatars:
		if id == my_id:
			continue
		var n: Node3D = avatars[id].node
		if n.position.y > -50.0: # not yet placed by a snapshot
			out.append(n.position)
	return out



## Every grazer in view where it is drawn, for the compass strip's herd marks.
func herd_positions() -> Array:
	var now := _now()
	var out: Array = []
	for id in herd.ids():
		out.append(herd.position(id, now))
	return out

## Fades the chat panel (and the time dial's readout, keeping its disk) when chat is quiet.
func _update_chat_fade(delta: float) -> void:
	var a := chat_feed.step(delta, chat_awake())
	chat_panel.modulate.a = a
	time_dial.label.modulate.a = a / ChatFeed.FULL_ALPHA
	_chat_bg.bg_color.a = CHAT_BG_ALPHA if chat_feed.line_count > 0 or chat_edit.has_focus() else 0.0


## Chat stays fully visible while you type in it, have a menu open, or point at it.
func chat_awake() -> bool:
	if chat_edit.has_focus() or window_open():
		return true
	return chat_panel.get_global_rect().has_point(get_viewport().get_mouse_position())


# --- network events ---

func _on_connect_pressed() -> void:
	var n := name_edit.text.strip_edges()
	var e := Validation.check_name(n)
	if e == "":
		e = Validation.check_password(password_edit.text)
	if e != "":
		_set_status(e, true)
		return
	var parsed := Transport.parse_address(address_edit.text, "enet")
	var made := Transport.create_client(parsed[0], parsed[1], parsed[2])
	if made[1] != OK:
		_set_status("Could not start a connection: %s" % error_string(made[1]), true)
		return
	multiplayer.multiplayer_peer = made[0]
	connect_button.disabled = true
	_set_status("Connecting to %s..." % address_edit.text, false)
	var cfg := ConfigFile.new()
	cfg.set_value("login", "address", address_edit.text)
	cfg.set_value("login", "name", n)
	cfg.save(CONFIG_PATH)


func _on_connected() -> void:
	_set_status("Connected. Logging in...", false)
	net.c2s_login.rpc_id(1, GameConfig.PROTOCOL_VERSION, name_edit.text.strip_edges(), password_edit.text)


func _on_login_result(ok: bool, message: String, id: int, character: Dictionary) -> void:
	if not ok:
		if message.contains("out of date") and Updater.restart_for_update(get_tree()):
			_set_status("A new version is out. Restarting to update...", false)
			return
		_set_status(message, true)
		connect_button.disabled = false
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
		return
	my_id = id
	logged_in = true
	night_rounds_cue.reset() # a login mid-wave plays nothing; the next wave does
	placed_benches.sync([]) # this server's benches follow as s2c_benches
	_on_pieces(PackedFloat32Array()) # and what's built, as s2c_pieces
	dropped_sack.sync(PackedFloat32Array()) # and your sack, if one lies out, as s2c_sack
	ground_drops.reset() # and anything lying on the ground, as s2c_drops (lands silently)
	var saved := Benches.from_save(str(character.get("bench", "")))
	my_bench = saved.pos if not saved.is_empty() else Vector3.INF
	password_edit.text = ""
	title_screen.visible = false
	chat_panel.visible = true
	chat_feed.wake()
	time_dial.visible = true
	time_dial.refresh()
	compass.visible = true
	gather_prompt.visible = true
	vitals_bar.visible = true
	needs_icon.visible = true
	thirst_icon.visible = true
	hud_label.visible = true
	# The corner key hints and the Players / Pack / ? buttons stay hidden (owner, 2026-12-06:
	# mouse buttons and key hints on the HUD read as a dev build). I, O, M, F1 and Esc open
	# them all, and the chat line and the Esc menu say so.
	help_label.visible = false
	controls_button.visible = false
	pack_button.visible = false
	players_button.visible = false
	players_panel.set_me(id)
	settings_menu.set_in_game(true)
	pause_menu.set_title(WorldGen.world_name())
	_spawn(id, character.name, character.appearance_seed, Vector3(character.x, character.y, character.z), character.yaw, Appearance.normalize(character.get("look", {})))
	# First time here (or never chose): make your traveller. Not for the automated test
	# clients (--autoconnect), which must start playing at once; --open-look shows it to them.
	if not Appearance.is_chosen(character.get("look", {})) and not _args.has("autoconnect"):
		_open_look.call_deferred(true)
	herd.clear()
	crouched.clear()
	grazers.clear()
	zombai.clear()
	zombai_figures.clear()
	prediction.reset()
	swing_prediction.reset()
	impact.reset()
	hit_feel.reset()
	guard_input.reset()
	crouch_input.reset()
	_charge_at = -1.0
	prediction.place(Terrain.clamp_to_world(Vector3(character.x, character.y, character.z)))
	cam.place(Vector3(character.x, character.y, character.z), character.yaw + PI)
	craft_window.seed_pack(character.get("inventory"))
	pack_window.seed_places(character.get("pack", []))
	pack_window.seed_pack(character.get("inventory"))
	hand_bar_view.set_pack(character.get("inventory") if character.get("inventory") is Dictionary else {})
	notice_line.show_notice(message, false) # "Welcome back, Ash." centre screen, not in chat
	sfx_arrive.play()


func _on_server_disconnected() -> void:
	_cancel_place()
	for id in avatars.keys():
		_on_player_left(id)
	logged_in = false
	prediction.reset()
	swing_prediction.reset()
	impact.reset()
	DayNight.clear_sync() # back to this machine's clock (same epoch, so the sky doesn't jump)
	multiplayer.multiplayer_peer = null
	title_screen.visible = true
	title_screen.focus_first.call_deferred()
	chat_panel.visible = false
	time_dial.visible = false
	compass.visible = false
	gather_prompt.visible = false
	gather_prompt.hide_all()
	vitals_bar.visible = false
	vitals_bar.hide_all()
	hand_bar_view.hide_all()
	wear = null
	needs_icon.visible = false
	needs_icon.hide_all()
	thirst_icon.visible = false
	thirst_icon.hide_all()
	_search = {}
	_searched = {}
	notice_line.hide_all()
	dawn_tally.hide_all()
	gather_watch.reset()
	herd.clear()
	grazers.clear()
	zombai.clear()
	zombai_figures.clear()
	craft_window.reset()
	_highlight_target(-1)
	hud_label.visible = false
	help_label.visible = false
	controls_button.visible = false
	controls_overlay.visible = false
	pack_window.reset()
	pack_button.visible = false
	players_panel.reset()
	chest_window.on_chest(-1, {})
	map_window.reset()
	settings_menu.set_in_game(false)
	pause_menu.reset()
	_back_to_menu = false
	look_window.reset()
	_look_hid.clear() # the logout already hid the HUD; the next login shows it
	players_button.visible = false
	players_button.text = PlayersPanel.button_text(0)
	reticle.visible = false
	reticle.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	connect_button.disabled = false
	_set_status("Disconnected from the server.", true)


func _on_player_joined(id: int, player_name: String, appearance_seed: int) -> void:
	if not avatars.has(id):
		_spawn(id, player_name, appearance_seed, Vector3(0, -100, 0), 0.0)


func _on_player_left(id: int) -> void:
	gather_watch.forget(id)
	hand_kit.forget(id)
	footsteps.forget(id)
	grime.forget(id)
	crouched.erase(id)
	if avatars.has(id):
		avatars[id].node.queue_free()
		avatars.erase(id)


func _on_snapshot(_tick: int, entries: Array) -> void:
	var i := 0
	while i + 4 < entries.size():
		var id: int = entries[i]
		if avatars.has(id):
			var a: Dictionary = avatars[id]
			a.target = Vector3(entries[i + 1], entries[i + 2], entries[i + 3])
			if id == my_id:
				# Replay the walk the server hasn't seen on top of where it has you.
				var snaps_before := prediction.snaps
				prediction.reconcile(a.target, net.last_ack_seq)
				if prediction.snaps != snaps_before:
					# A teleport (Return to Spawn Meadow): the camera goes with you, not across the map.
					cam.jump_to(prediction.position)
				i += 5
				continue
			a.yaw = entries[i + 4]
			if a.node.position.y < -50.0:
				a.node.position = a.target # first sighting: no slide-in from nowhere
		i += 5


## The grazers in view (protocol v6, about 5 a second): smoothed by HerdView, drawn by
## GrazerFigures; a bolt kicks up dust and snorts where it happens, and one that looks up at you
## from close by huffs (freeze, or it bolts).
func _on_wildlife(entries: PackedFloat32Array) -> void:
	if not logged_in:
		return
	var now := _now()
	var me: Vector3 = avatars[my_id].node.position if avatars.has(my_id) else Vector3.INF
	grazers.play_events(herd.feed(entries, now), herd, now, me)


## The Zombai walkers in view (protocol v10, about 5 a second): smoothed by ZombaiView, drawn
## and voiced by ZombaiFigures; arms coming up rasp where they happen. No words on screen in a
## fight (owner, 2026-11-25): the raised arms and the rasp are the warning.
func _on_zombai(entries: PackedFloat32Array) -> void:
	if not logged_in:
		return
	var now := _now()
	var events := zombai.feed(entries, now)
	zombai_figures.play_events(events, zombai, now)
	for e in events:
		if str(e.event) == "trip" and built_pieces != null:
			built_pieces.pit_sprung(zombai.walkers[int(e.id)].to) # where the server has it: over your stakes?


## s2c_gloam_hits: a blow landed on walkers. Each one struck jerks (a heavy blow rocks it
## back) and the ones put down go over where they stood with a thud; your own connecting blow
## smacks. The fall says it: no "Zombai down." text (owner, 2026-11-25).
func _on_zombai_struck(peer_id: int, kind: String, walker_ids: Array, downed: Array) -> void:
	if not logged_in:
		return
	var bf := _blow_feel(kind, walker_ids)
	var feel := str(bf.feel)
	var finish := bool(bf.finish)
	var hold := HitFeel.stop_seconds(feel) if peer_id == my_id else 0.0
	# Your blow already landed on screen (ImpactPrediction): the smack, the hit-stop and the
	# jerk played then; this only says what it did (a reel, a fall, a kill).
	var answered := impact.confirm(_now()) if peer_id == my_id else {}
	if not answered.is_empty():
		hold = 0.0
	if bool(bf.ambush):
		ambushes_seen += 1
	var events := zombai.struck(kind, walker_ids, downed, _now(), hold, answered.get("walkers", []), blow_knocks(peer_id, kind, walker_ids))
	if zombai_figures != null:
		zombai_figures.play_events(events, zombai, _now()) # a swatted hound's yelp (the rest are silent here)
	var ranged := Weapons.ranged(hand_kit.weapon_of(peer_id))
	if not walker_ids.is_empty() and ranged:
		_cut_arrow(peer_id, zombai.position(int(walker_ids[0]), _now()))
	if not events.is_empty() and not ranged:
		grime.struck(peer_id) # a little of it on them (not from an arrow, at range)
	if peer_id == my_id and not events.is_empty() and answered.is_empty():
		_play_hit(Sfx.HIT_WALKER, FINISH_PITCH if finish else 1.0)
		_feel_blow(feel)
	elif peer_id != my_id and not events.is_empty():
		_play_hit_at(peer_id, Sfx.HIT_WALKER, FINISH_PITCH if finish else 1.0)


## Which way `peer_id`'s `kind` blow knocks each of `walker_ids` (walker id -> Knockback.push), as
## the server works it out: from where they stand, the way they swung, with what's in their hand.
## Empty when we don't see the swinger (the reels then rock straight back).
func blow_knocks(peer_id: int, kind: String, walker_ids: Array) -> Dictionary:
	var out := {}
	if not avatars.has(peer_id):
		return out
	var n: Node3D = avatars[peer_id].node
	if n == null or not is_instance_valid(n):
		return out
	var yaw := _swing_yaw if peer_id == my_id else float(avatars[peer_id].get("yaw", n.rotation.y))
	var weapon := hand_kit.weapon_of(peer_id) if hand_kit != null else ""
	for w in walker_ids:
		var id := int(w)
		if zombai.has(id):
			out[id] = Knockback.push(n.position, yaw, weapon, kind, zombai.position(id, _now()))
	return out


## How a `kind` blow landing on `walker_ids` now feels (HitFeel): {feel, finish, ambush}.
## A haymaker that puts a reeling one over (Gloam.FOLLOW_UP) is the combo's payoff: it catches a
## beat longer, dips the camera a touch deeper and smacks deeper (HitFeel "over"); so does one on
## a walker down on the ground (Gloam.GROUND_HEAVY) and the haymaker that punishes a checked
## sprinter (Gloam.SPRINTER_CHECK_RIPOSTE). A blow on one that hadn't seen anyone yet (an ambush,
## Gloam.AMBUSH) smacks deeper too.
func _blow_feel(kind: String, walker_ids: Array) -> Dictionary:
	var now := _now()
	var over := kind == "heavy" and walker_ids.any(func(w): return zombai.follows_through(int(w), now))
	var grounded := kind == "heavy" and walker_ids.any(func(w): return zombai.grounded(int(w), now))
	var punish := kind == "heavy" and walker_ids.any(func(w): return zombai.punishes(int(w), now))
	var ambush := walker_ids.any(func(w): return zombai.has(int(w)) and zombai.state(int(w)) in Gloam.UNAWARE)
	return {"feel": HitFeel.feel_for(kind, over or grounded or punish), "finish": grounded or ambush or over or punish, "ambush": ambush}


## Your own predicted swing reached its blow (`token` still its swing: no dodge cut it short).
## If a walker you see is surely in it (ImpactPrediction.sure_hits, from where you stand, facing
## `yaw`, the way you swung), the blow lands now: the smack, the hit-stop, the camera dip and the
## walker's jerk, on the frame your weapon reaches it instead of a round trip later.
func _impact_now(weapon: String, kind: String, token: int) -> void:
	if not logged_in or not avatars.has(my_id) or int(avatars[my_id].get("swing_token", 0)) != token:
		return
	_follow_lock() # the blow's last turn after its walker, this frame
	var yaw := _swing_yaw # where the blow went: the press, turned after its walker (SwingTrack)
	var now := _now()
	var from: Vector3 = prediction.position if prediction.has_position else (avatars[my_id].node as Node3D).position
	var list := []
	for id in zombai.walkers.keys():
		var k := zombai.kind(int(id))
		list.append({"id": int(id), "pos": zombai.position(int(id), now), "radius": float(Gloam.KINDS.get(k, Gloam.KINDS.walker).radius)})
	var ids := ImpactPrediction.sure_hits(from, yaw, weapon, kind, list)
	if ids.is_empty():
		return
	var bf := _blow_feel(kind, ids)
	var feel := str(bf.feel)
	zombai.pre_struck(ids, now, HitFeel.stop_seconds(feel))
	_play_hit(Sfx.HIT_WALKER, FINISH_PITCH if bool(bf.finish) else 1.0)
	_feel_blow(feel)
	impact.feel(ids, feel, now)


## Vitals.KNOCKED_DOWN_TEXT arrived: you were knocked down and the server moved you to Spawn
## Meadow. The screen drops dark, then lifts on you lying there, getting back up.
func _came_to() -> void:
	_came_to_t = 0.0
	if came_to_shade != null:
		came_to_shade.visible = true
		came_to_shade.color.a = 1.0
	if avatars.has(my_id):
		var anim: AvatarAnimator = avatars[my_id].anim
		anim.lie_down()


## Opacity of the knocked-down shade `t` seconds after it dropped: dark, then easing to clear.
static func came_to_alpha(t: float) -> float:
	if t < CAME_TO_DARK:
		return 1.0
	var k := clampf((t - CAME_TO_DARK) / CAME_TO_FADE, 0.0, 1.0)
	return 1.0 - k * k * (3.0 - 2.0 * k)


func _step_came_to(delta: float) -> void:
	if _came_to_t == INF:
		return
	var before := _came_to_t
	_came_to_t += delta
	if before < CAME_TO_DARK + CAME_TO_LIE and _came_to_t >= CAME_TO_DARK + CAME_TO_LIE and avatars.has(my_id):
		(avatars[my_id].anim as AvatarAnimator).get_up()
	if came_to_shade != null:
		came_to_shade.color.a = came_to_alpha(_came_to_t)
		came_to_shade.visible = came_to_shade.color.a > 0.0
	if _came_to_t >= CAME_TO_DARK + CAME_TO_FADE and _came_to_t >= CAME_TO_DARK + CAME_TO_LIE:
		_came_to_t = INF


## The red edge: SMOULDER, clear in the middle, rising only in a band round the screen's edge,
## so the fight stays in view (art bible section 10). `strength` is HitFeel.edge().
static func _hurt_edge_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform vec4 tint : source_color;
uniform float strength = 0.0;
void fragment() {
	vec2 d = min(UV, 1.0 - UV);
	float e = min(d.x * 1.6, d.y);
	float band = 1.0 - smoothstep(0.0, 0.16, e);
	COLOR = vec4(tint.rgb, tint.a * strength * band * band);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", HitFeel.EDGE_COLOR)
	return m


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## The server's clock (at login and every WORLD_TIME_SYNC_SECONDS). DayNight keeps it and
## runs it on between syncs; the sky and the time dial both read it from there.
## The server says which world it runs (s2c_world, right after the login answer). Today's
## Ashgrove server sends Ashgrove's config, which this client already built, so nothing
## happens. A different world (an island) is built now, before anything else about it
## arrives: terrain streams in around you (TerrainStream), and avatars, herds and the
## Zombai move over to the new world unchanged.
## Worlds bigger than this (m) get the "Washing ashore" cover while they build.
const COVER_OVER_M := 1000.0


func _on_world_config(config: Dictionary) -> void:
	var want := WorldGen.parse("") if config.is_empty() else config
	if map_window != null:
		map_window.settle() # a map sheet still drawing reads WorldGen: let it finish first
	WorldGen.apply(want)
	if map_window != null:
		map_window.prepare(MapWindow.PAINT_DELAY) # the M map, painted once you're ashore
	if world != null and world.get_meta("world_config", {}) == WorldGen.config():
		return
	var t := Time.get_ticks_msec()
	if WorldGen.size_m() > COVER_OVER_M:
		if shore_cover == null:
			shore_cover = ShoreCover.new()
			add_child(shore_cover)
		shore_cover.show_now()
		# The beaches, coast, forest and flora from this machine's last visit when it has
		# them (WorldCache): most of the old wait. The draw below only reads the caches.
		var w := Time.get_ticks_msec()
		var how := WorldCache.warm()
		print("[client] world data %s in %d ms" % [how, Time.get_ticks_msec() - w])
	var old := world
	world = WorldBuilder.build()
	world.add_child(RuinKit.build()) # the ruin set pieces (Basics 4); none on Ashgrove
	MoveSolids.ensure() # their walls stop you, filed now under the cover, not on your first step (from the world file: read cell by cell)
	world.set_meta("world_config", WorldGen.config())
	if old != null:
		for child in old.get_children():
			if child == grazers or child == zombai_figures or child == place_ghost or child == placed_benches or child == built_pieces or child == dropped_sack or child == ground_drops or avatars.values().any(func(a): return a.node == child):
				child.reparent(world, false)
		remove_child(old)
		old.free() # now, not at the end of the frame: nothing outside it points into it any more
	add_child(world)
	_apply_settings(settings)
	if logged_in and avatars.has(my_id):
		var me: Node3D = avatars[my_id].node
		prediction.place(Terrain.clamp_to_world(me.position))
	if shore_cover != null:
		shore_cover.done()
	_show_fires() # the new world's Campfires node starts empty
	print("[client] built world %s in %d ms" % [str(WorldGen.config()), Time.get_ticks_msec() - t])


func _on_world_time(world_seconds: float) -> void:
	DayNight.set_world_seconds(world_seconds)
	if time_dial and time_dial.visible:
		time_dial.refresh()


func _on_chat(from_name: String, text: String) -> void:
	chat_feed.append(chat_log, ChatFeed.chat_line(TimeDial.current_seconds(), from_name, text))
	sfx_chime.play()


func _on_system(text: String) -> void:
	if text == Vitals.KNOCKED_DOWN_TEXT:
		_came_to()
		return # the fade and getting up say it: no words (owner, 2026-11-25)
	var echo := gather_prompt != null and gather_prompt.on_system(text)
	if echo:
		return # the bar and the toast already said it
	if notice_line == null: # not set up (unit tests of the chat handlers): chat as before
		chat_feed.append(chat_log, ChatFeed.system_line(TimeDial.current_seconds(), text))
		return
	var paired := notice_line.paired_reason() != "" # its refusal already played the nope
	match notice_line.on_system(text):
		"chat": # someone arrived or left (or a long dev answer): about people, so chat
			chat_feed.append(chat_log, ChatFeed.system_line(TimeDial.current_seconds(), text))
		"notice":
			if not paired and sfx_nope != null:
				sfx_nope.play()


# --- timed gathering (protocol v3, Net/Play) ---

func _on_gather_begun(peer: int, node_id: int, seconds: float) -> void:
	gather_watch.begun(peer, node_id)
	hand_kit.gather_begun(peer, HandKit.own_tool(node_id, gather_prompt.pack) if peer == my_id else HandKit.tool_from_seconds(node_id, seconds))
	if peer == my_id:
		gather_prompt.on_begun(node_id, seconds, Time.get_ticks_msec() / 1000.0)


func _on_gather_ended(peer: int, node_id: int, reason: String) -> void:
	_apply_node_ops(gather_watch.ended(peer, node_id, reason))
	hand_kit.gather_ended(peer)
	if peer == my_id:
		if gather_prompt.on_ended(node_id, reason) != "":
			notice_line.note_refusal(reason) # the server's longer line may only repeat it
			sfx_nope.play()


func _on_gather_result(item_id: String, count: int) -> void:
	if in_fight():
		# A clean fight has no words on screen (owner direction 10): the haul sound says it
		# now, and the toast waits until the fight is over (cloth off a walker, a hunt's hide).
		_held_toasts.append([item_id, count])
	else:
		gather_prompt.on_result(item_id, count)
	var kind := ""
	for k in ResourceNodes.KINDS:
		if str(ResourceNodes.KINDS[k].item) == item_id:
			kind = k
	var p: AudioStreamPlayer = sfx_haul.get(kind, sfx_haul.get("ash"))
	if p:
		p.play()


## s2c_roster: everyone online, for the players panel and the count on its button.
func _on_roster(entries: Array) -> void:
	players_panel.on_roster(entries)
	players_button.text = PlayersPanel.button_text(players_panel.entries.size())


## The bench's answer to a Craft press: the window shows the server's words; a success also
## gets the toast with the product's icon and the craft sound.
## The answer to the Esc menu's "Return to Spawn Meadow". On ok the next snapshot carries
## you home (prediction snaps, the camera jumps with it in _on_snapshot); the menu closes so
## you see the meadow, and the words show centre screen, never in chat.
func _on_unstuck(ok: bool, text: String, wait_seconds: float) -> void:
	pause_menu.home.answered(ok, wait_seconds, Time.get_ticks_msec())
	pause_menu.refresh_home(Time.get_ticks_msec())
	notice_line.show_notice(text, not ok)
	if ok:
		pause_menu.visible = false # the arrival sound marks it, not the close flap
		sfx_arrive.play()
	else:
		sfx_nope.play()


func _on_craft_result(recipe_id: String, ok: bool, text: String) -> void:
	pack_window.crafting.on_craft_result(recipe_id, ok, text)
	var r := craft_window.on_craft_result(recipe_id, ok, text)
	if str(r.crafted) != "":
		gather_prompt.show_toast(CraftWindow.toast_text(str(r.crafted)), str(r.crafted))
		sfx_craft.play()
	elif str(r.get("repaired", "")) != "":
		sfx_craft.play() # the bench window's status line says it; the knock of the bench is the answer


## The answer to c2s_place (a bandage put on, from H). Success is told by the sound and the
## health bar filling (a clean fight: no words); a refusal says why, centre screen.
func _on_place_result(item: String, ok: bool, reason: String, text: String) -> void:
	if item == Benches.ITEM:
		_place_sent = false
		if ok:
			# The bench standing there (s2c_benches) and the knock of wood are the answer.
			my_bench = _bench_sent_at
			_cancel_place()
			sfx_craft.play()
			gather_prompt.show_toast("Workbench set down", Benches.ITEM)
			return
		if placing:
			place_ghost.refuse()
	if item == Campfires.ITEM:
		_place_sent = false
		if ok:
			# The fire itself (s2c_campfires) and its catch are the answer: no words.
			_cancel_place()
			sfx_kindle.play()
			return
		if placing:
			place_ghost.refuse() # red for a moment, so you see this spot won't do
	if item == "build":
		_place_sent = false
		if ok:
			sfx_craft.play() # the knock of the hammer, and the piece standing there, are the answer
			return
	if item == "door" and ok:
		return # the door swinging, and its creak (BuiltPieces), are the answer
	if item == "beat" and (ok or reason == "sounding"):
		return # the drum's own beat (BuiltPieces) is the answer
	if item == "feed" and ok:
		sfx_craft.play() # the brazier catching is the answer
		return
	if item in ["repair", "upgrade"] and ok:
		sfx_craft.play() # the knocks of the hammer, and the piece whole again, are the answer
		return
	if item == "unbuild" and ok:
		sfx_craft.play()
		if not in_fight():
			notice_line.show_notice(text, false) # what came back
		return
	if item == "search":
		if str(_search.get("key", "")) == Sacks.SPOT_KEY:
			pass # your own sack is never "searched": s2c_sack says whether anything is left
		elif ok and not _search.is_empty():
			_searched[str(_search.key)] = _now()
		elif reason == "empty" and not _search.is_empty():
			_searched[str(_search.key)] = _now()
		_search = {}
		sfx_rummage.stop()
		if ok:
			if text.contains("nothing left"):
				gather_prompt.show_toast("Nothing left", "", GatherPrompt.NOTICE)
			return # the haul toasts already said what you found
		if text == "": # walked off or went down: the bar going away says it
			return
	if item == "pickup" and ok:
		return # the haul toast (s2c_gather_result) already said what you picked up
	if ok:
		if item == Vitals.BANDAGE_ITEM:
			sfx_craft.play()
			if avatars.has(my_id): # the strip wound round the forearm (AvatarClips.bandage)
				(avatars[my_id].anim as AvatarAnimator).bandage()
		elif item == "eat":
			sfx_eat.play()
		elif item == "drink":
			sfx_drink.play()
			if text.begins_with("You fill") or text.contains("and fill"):
				gather_prompt.show_toast("Filled your waterskin", "full_waterskin")
		elif item == "cook":
			sfx_sizzle.play()
			gather_prompt.show_toast(text.trim_suffix(".").replace("You cook ", "Cooked ").replace(" over the fire", ""), "cooked_meat")
		return
	if text != "" and not in_fight():
		notice_line.show_notice(text, true)
	sfx_nope.play()


## True for Vitals.COMBAT_SECONDS after you last lost health: a clean fight shows no words
## (design bible direction 10), so refusals then are told by sound and colour only.
func in_fight() -> bool:
	return Time.get_ticks_msec() / 1000.0 - _hurt_at < Vitals.COMBAT_SECONDS


## --- Campfires: on screen and set down with B ---

## s2c_campfires: every fire burning in the world. Drawn by the world's Campfires node.
func _on_campfires(entries: PackedFloat32Array) -> void:
	fires = PlaceGhost.fires_from_wire(entries)
	_show_fires()


func _show_fires() -> void:
	if world == null:
		return
	var near := prediction.position if logged_in and prediction.has_position else Vector3.INF
	CampfireProps.sync(world.get_node_or_null(CampfireProps.NODE_NAME), fires, near)


## About once a second the few fire lights move to the fires nearest you.
func _follow_fires(delta: float, my_pos: Vector3) -> void:
	_fires_follow += delta
	if _fires_follow < 1.0 or fires.is_empty():
		return
	_fires_follow = 0.0
	CampfireProps.follow(world.get_node_or_null(CampfireProps.NODE_NAME), my_pos)


## The campfire you'd set down, from the pack the client was last sent.
func has_campfire() -> bool:
	return int(gather_prompt.pack.get(Campfires.ITEM, 0)) > 0


## What B sets down from this pack: a workbench you carry first (it is rare and you made it
## to set it down), else a campfire; "" for nothing (PlaceGhost.first_kind).
static func place_kind_for(pack: Dictionary) -> String:
	return PlaceGhost.first_kind(pack)


## s2c_benches: every workbench players set down. Drawn by the world's PlacedBenches node.
func _on_benches(entries: PackedFloat32Array) -> void:
	placed_benches.sync(Benches.from_wire(entries))


## s2c_sack (v17): the sack you dropped when knocked down, drawn where you fell (DroppedSack),
## or gone once you took it all back.
## s2c_hands (protocol v19): your hand bar as the server keeps it.
func _on_hands(slots: PackedStringArray, held: int) -> void:
	hands = HandBar.normalize({"slots": Array(slots), "held": held})
	hand_bar_view.show_bar(hands)


## s2c_wear (v20, Combat 4): how worn your tools and weapons are. A thing that just got to its
## crack (Wear.CRACKED_AT) plays one dry crack and gets its mark on the hand bar; one that broke
## plays the snap. No words: the sound and the faint empty slot say it (a clean fight). The first
## message after login is not news and plays nothing.
func _on_wear(left: Dictionary, broke: String) -> void:
	var now := Wear.from_wire(left)
	var cracks := HandBarView.newly_cracked(wear, now) if wear is Dictionary else []
	wear = now
	hand_bar_view.set_wear(now)
	craft_window.set_wear(now)
	if broke != "" and Wear.wears(broke):
		sfx_snap.play()
	elif not cracks.is_empty():
		sfx_crack.play()


## s2c_held (v23): another traveller's rest hand changed. They draw it (AvatarClips.draw, the
## same hip draw as yours) and the new item comes out at the hip; one that broke snaps where
## they stand. No words: you see the spear come out and hear the club go.
func _on_held(peer_id: int, item: String, how: String) -> void:
	if peer_id == my_id:
		return
	var changed := hand_kit.held(peer_id, item)
	if not avatars.has(peer_id):
		return
	if how == "broke":
		_play_at(peer_id, "Snap", sfx_snap)
	elif changed:
		(avatars[peer_id].anim as AvatarAnimator).draw(HeldItems.drawn_from_back(item))


## Plays `own`'s sound from where traveller `peer_id` stands (a 3D player named `player_name` on
## their avatar, made the first time).
func _play_at(peer_id: int, player_name: String, own: AudioStreamPlayer) -> void:
	var node: Node3D = avatars[peer_id].node
	if node == null or not is_instance_valid(node):
		return
	var p := node.get_node_or_null(player_name) as AudioStreamPlayer3D
	if p == null:
		p = AudioStreamPlayer3D.new()
		p.name = player_name
		p.unit_size = 3.0
		p.max_distance = Footsteps.HEAR_RANGE
		p.volume_db = -4.0
		node.add_child(p)
	p.stream = own.stream
	p.play()


## Keys 1 to 4: the item comes into your hand on the press (HandBar.select on our copy; the body
## shows it next frame), and c2s_hand asks the server, whose s2c_hands settles it. No text: the
## hand is the answer, and a press mid-fight never puts words on screen.
func _take_in_hand(slot: int) -> void:
	if hands is Dictionary:
		var was := HandBar.held_item(hands, gather_prompt.pack)
		HandBar.select(hands, slot)
		hand_bar_view.show_bar(hands) # the slot lights on the press, before the server answers
		var now := HandBar.held_item(hands, gather_prompt.pack)
		if now != was:
			sfx_draw.pitch_scale = HandBarView.draw_pitch(now != "")
			sfx_draw.play()
			if avatars.has(my_id): # the hand goes to the hip for it (AvatarClips.draw)
				(avatars[my_id].anim as AvatarAnimator).draw(HeldItems.drawn_from_back(now))
	net.play.c2s_hand.rpc_id(1, slot)


## Right-click on `item` in the pack (PackWindow.use_kind `kind`). Food, drink and bandages go
## to the server as c2s_place(item), as F and H do but for this very stack (Server.place_request:
## eat_request, drink_request, use_bandage); the hunger, thirst or health bar filling is the
## answer. A weapon or tool is taken in hand: the slot it sits on, else the first free one
## (HandBar.slot_for_use), is set and selected, as dragging it to the bar and pressing its key would.
func _use_from_pack(item: String, kind: String) -> void:
	if multiplayer.multiplayer_peer == null or not logged_in:
		return
	if kind in ["eat", "drink", "bandage"]:
		net.play.c2s_place.rpc_id(1, item)
		return
	if kind != "hold" or not (hands is Dictionary):
		return
	var slot := HandBar.slot_for_use(hands, item, gather_prompt.pack)
	if str(hands.slots[slot]) != item:
		_set_hand_slot(slot, item)
		HandBar.assign(hands, slot, item, gather_prompt.pack) # shown at once; s2c_hands has the last word
	if int(hands.held) != slot: # taking what is already in hand leaves it there
		_take_in_hand(slot)


## The pack asked for a weapon or tool on hand bar slot `slot` (a key 1 to 4 over it, or dragged
## onto the bar). The bar is the server's: our copy waits for s2c_hands, which lights the slot.
func _set_hand_slot(slot: int, item: String) -> void:
	if multiplayer.multiplayer_peer != null and logged_in:
		sfx_tick.play()
		net.play.c2s_hand_set.rpc_id(1, slot, item)


func _on_sack(entries: PackedFloat32Array) -> void:
	dropped_sack.sync(entries)


## Hold `what` up (the pack's right-click, B's next pick), or the first thing B picks when "".
func _start_place(what: String = "") -> void:
	if window_open() or chat_edit.has_focus():
		return
	if what == "":
		what = place_kind_for(gather_prompt.pack)
	if not PlaceGhost.can_place(what) or int(gather_prompt.pack.get(what, 0)) <= 0:
		what = ""
	if what == "":
		if not in_fight():
			notice_line.show_notice(Campfires.refusal_text("no_item"), true)
		sfx_nope.play()
		return
	place_kind = what
	placing = true
	_place_sent = false


func _cancel_place() -> void:
	placing = false
	_place_sent = false
	building = ""
	if place_ghost != null:
		place_ghost.drop()
	if built_pieces != null:
		built_pieces.hide_ghost()
		built_pieces.hide_claims()


## Build mode (Building 3): hold up `kind`'s ghost. Left click builds it, the wheel or B goes
## through the pieces, right click puts the hammer away.
func _start_build(kind: String) -> void:
	if window_open() or chat_edit.has_focus():
		return
	if place_ghost != null:
		place_ghost.drop()
	building = kind
	placing = true
	_place_sent = false


## s2c_pieces: every piece built (BuildPieces), drawn by BuiltPieces; your own also make the
## state your ghost snaps to.
func _on_pieces(entries: PackedFloat32Array) -> void:
	_pieces = BuildPieces.from_wire(entries)
	_my_build = BuildPieces.mine_state(_pieces)
	built_pieces.sync(_pieces)


## Your own workbench as BuildPieces.plan wants it: where you set it down this session, else
## the nearest standing bench (the server knows whose is whose and decides).
func _own_bench_for(aim: Vector2) -> Dictionary:
	if my_bench != Vector3.INF:
		return {"pos": my_bench}
	return BuildMode.nearest_bench(Benches.placed, aim)


func _build_plan(my_pos: Vector3) -> Dictionary:
	var yaw := ActionCamera.facing_yaw(cam.move_yaw())
	var aim := BuildMode.aim(my_pos, yaw, building)
	var plan := BuildPieces.plan(_my_build, "me", building, aim, yaw, _own_bench_for(aim), Benches.placed, my_pos.y)
	var theirs := BuildPieces.others_refusal(_pieces, building, aim) if bool(plan.ok) else ""
	if theirs != "":
		plan.ok = false
		plan.reason = theirs
	plan.aim = aim
	plan.yaw = yaw
	return plan


func _confirm_build() -> void:
	if _place_sent or not avatars.has(my_id):
		return
	var plan := _build_plan(avatars[my_id].node.position)
	var why := str(plan.reason)
	if why == "" and not BuildPieces.can_pay(gather_prompt.pack, building):
		why = "cost"
	if why != "":
		if not in_fight():
			notice_line.show_notice(BuildPieces.refusal_text(why), true)
		sfx_nope.play()
		return
	var aim: Vector2 = plan.aim
	net.play.c2s_build.rpc_id(1, building, aim.x, aim.y, float(plan.yaw))
	_place_sent = true


func _update_build(my_pos: Vector3) -> void:
	if window_open() or not BuildMode.has_hammer(gather_prompt.pack):
		_cancel_place()
		return
	var plan := _build_plan(my_pos)
	var ok := bool(plan.ok) and BuildPieces.can_pay(gather_prompt.pack, building)
	var shown := BuildMode.ghost_piece(plan, building, _my_build)
	built_pieces.show_ghost(shown, ok)
	built_pieces.show_claims(_pieces, my_pos, BuildMode.lit_wards(_my_build, fires))
	# E takes down the piece of yours you aim at (Building 4); the server finds it the same way.
	var yaw := ActionCamera.facing_yaw(cam.move_yaw())
	var target := BuildPieces.target(_my_build, "me", my_pos, yaw)
	var hint := BuildMode.hint_text(building, str(plan.reason) if not plan.ok else ("" if ok else "cost"))
	var down := BuildMode.take_down_text(target, NeedsIcon.key_name("interact", "E"))
	if down != "":
		hint += "  ·  " + down
	# R mends it when walkers have been at it (Building 5), for half its cost; on a whole timber
	# piece, it builds it up in stone (milestone 2).
	var mend := BuildMode.mend_text(target, NeedsIcon.key_name("repair", "R"))
	if mend != "":
		hint += "  ·  " + mend
	gather_prompt.show_hint("" if in_fight() else hint, true)
	if not target.is_empty() and Input.is_action_just_pressed("interact") and _now() - _unbuild_sent > 0.3:
		_unbuild_sent = _now()
		net.play.c2s_place.rpc_id(1, "unbuild")
	if mend != "" and Input.is_action_just_pressed("repair") and _now() - _unbuild_sent > 0.3:
		_unbuild_sent = _now()
		net.play.c2s_place.rpc_id(1, BuildMode.r_word(target))


## s2c_chest: the chest you opened, and what it holds after each move (-1 when it shut).
func _on_chest(id: int, items: Dictionary) -> void:
	var was := chest_window.visible
	chest_window.on_pack(_pack)
	chest_window.on_chest(id, items)
	if chest_window.visible and not was:
		chest_edit_release()
		sfx_open.play()


func chest_edit_release() -> void:
	chat_edit.release_focus()


## Building 4b: by a chest of yours, "[E] Open your chest"; E sends c2s_chest("open") and the
## window opening is the answer. With it open, E shuts it; walking off shuts it too.
func _update_chest(my_pos: Vector3) -> void:
	if chest_window.visible:
		var mine := BuildPieces.chest_near(_my_build, "me", my_pos)
		if mine.is_empty() or (Input.is_action_just_pressed("interact") and not chat_edit.has_focus()):
			chest_window.close()
		return
	var free := not chat_edit.has_focus() and not window_open() and not placing
	if not free or not gather_prompt.current_target().is_empty():
		return
	var c := BuildPieces.chest_near(_my_build, "me", my_pos)
	if c.is_empty():
		return
	gather_prompt.show_hint(BuildMode.chest_text(c, NeedsIcon.key_name("interact", "E")))
	if Input.is_action_just_pressed("interact") and _now() - _chest_sent > 0.3:
		_chest_sent = _now()
		net.play.c2s_chest.rpc_id(1, "open", "", 0)


## Building 4: by a door of yours, "[E] Open the door"; E sends c2s_place("door") and the
## door swinging (s2c_pieces) and its knock are the answer.
func _update_door(my_pos: Vector3) -> void:
	var free := not chat_edit.has_focus() and not window_open() and not placing
	if not free or not gather_prompt.current_target().is_empty():
		return
	var d := BuildPieces.door_near(_my_build, "me", my_pos)
	var word := "door"
	var hint := BuildMode.door_text(d, NeedsIcon.key_name("interact", "E"))
	if d.is_empty(): # a brazier of yours: E feeds it (milestone 2)
		d = BuildPieces.brazier_near(_my_build, "me", my_pos)
		word = "feed"
		hint = BuildMode.brazier_text(d, NeedsIcon.key_name("interact", "E"))
	if d.is_empty(): # an alarm drum of yours: E beats it, calling your friends home
		d = BuildPieces.drum_near(_my_build, "me", my_pos)
		word = "beat"
		hint = BuildMode.drum_text(d, NeedsIcon.key_name("interact", "E"))
	if d.is_empty():
		return
	gather_prompt.show_hint(hint)
	if Input.is_action_just_pressed("interact") and _now() - _door_sent > 0.3:
		_door_sent = _now()
		net.play.c2s_place.rpc_id(1, word)


## The spot the server will use: in front of you, the way you face (you turn to the camera
## while placing, and that yaw goes out with every input).
func place_spot(my_pos: Vector3) -> Vector3:
	var yaw := ActionCamera.facing_yaw(cam.move_yaw())
	if place_kind == Benches.ITEM:
		return Benches.spot_in_front(my_pos, yaw)
	return Campfires.spot_in_front(my_pos, yaw)


## Why what you are placing can't go at `spot` by the rules the client can see ("" if it can).
func place_reason(spot: Vector3) -> String:
	if place_kind == Benches.ITEM:
		return PlaceGhost.bench_reason_at(fires, spot, my_bench)
	return PlaceGhost.reason_at(fires, spot)


func _place_refusal(why: String) -> String:
	return Benches.refusal_text(why) if place_kind == Benches.ITEM else Campfires.refusal_text(why)


func _confirm_place() -> void:
	if building != "":
		_confirm_build()
		return
	if not placing or _place_sent or not avatars.has(my_id):
		return
	var spot := place_spot(avatars[my_id].node.position)
	var why := place_reason(spot)
	if why != "":
		# The ghost is already red; say why unless a fight is on.
		place_ghost.refuse()
		if not in_fight():
			notice_line.show_notice(_place_refusal(why), true)
		sfx_nope.play()
		return
	# The aim is already on the server: while placing, every input carries the camera's yaw.
	net.play.c2s_place.rpc_id(1, place_kind)
	_bench_sent_at = spot if place_kind == Benches.ITEM else Vector3.INF
	_place_sent = true


func _update_place(delta: float, my_pos: Vector3) -> void:
	if not placing:
		return
	if building != "":
		_update_build(my_pos)
		return
	if window_open() or int(gather_prompt.pack.get(place_kind, 0)) <= 0:
		_cancel_place()
		return
	var spot := place_spot(my_pos)
	var rot := Benches.rot_for(ActionCamera.facing_yaw(cam.move_yaw()))
	place_ghost.show_at(spot, place_reason(spot), delta, place_kind, rot)
	# How to set it down, under the reticle; nothing in a fight (the ghost's colour says enough).
	gather_prompt.show_hint("" if in_fight() else PlaceGhost.hint_text(place_kind), true)


func _on_inventory(items: Dictionary) -> void:
	_pack = items
	chest_window.on_pack(items)
	gather_prompt.pack = items
	craft_window.seed_pack(items)
	pack_window.seed_pack(items)
	hand_bar_view.set_pack(items)


## At login: every node that is empty right now (the rest show live, in case they were
## empty in an earlier session).
func _on_nodes_depleted(ids: Array) -> void:
	var dead := {}
	for id in ids:
		dead[int(id)] = true
	gather_prompt.spent = dead
	MoveSolids.set_nodes_down(ids) # the prediction walks over emptied nodes, as the server does
	var nodes := world.get_node_or_null("ResourceNodes") as Node3D
	if nodes == null:
		return
	for n in ResourceNodes.all():
		NodeProps.set_depleted(nodes, int(n.id), dead.has(int(n.id)))


func _on_node_state(node_id: int, depleted: bool) -> void:
	# The prompt stops offering it at once; its empty look may wait for the last hit.
	if depleted:
		gather_prompt.spent[node_id] = true
	else:
		gather_prompt.spent.erase(node_id)
	MoveSolids.set_node_down(node_id, depleted)
	_apply_node_ops(gather_watch.node_state(node_id, depleted, Time.get_ticks_msec() / 1000.0))


func _apply_node_ops(ops: Array) -> void:
	var nodes := world.get_node_or_null("ResourceNodes") as Node3D
	if nodes == null:
		return
	for op in ops:
		if op[0] == "hit":
			NodeProps.play_hit(nodes, int(op[1]))
		elif op[0] == "deplete":
			NodeProps.set_depleted(nodes, int(op[1]), bool(op[2]))


func _on_chat_submitted(text: String) -> void:
	var clean := Validation.clean_chat(text)
	chat_edit.text = ""
	chat_edit.release_focus()
	if clean != "" and logged_in:
		net.c2s_chat.rpc_id(1, clean)


func _spawn(id: int, player_name: String, appearance_seed: int, pos: Vector3, yaw: float, look: Dictionary = {}) -> void:
	var node := wrap_avatar(Carved.build(player_name, appearance_seed, id == my_id, look))
	RealBody.dress(node.get_node("Body/Skeleton"), Carved.style(look, appearance_seed)) # carved until it is built
	node.position = pos
	node.rotation.y = yaw
	if id == my_id:
		# Your own name would hang right in front of the over-the-shoulder camera.
		for tag in node.find_children("*", "Label3D", false, false):
			tag.visible = false
	world.add_child(node)
	var anim := AvatarAnimator.new()
	anim.clock = float(posmod(appearance_seed, 997)) * 0.731 # friends standing together never sway in step
	anim.crouched = crouched.has(id) # already low when they come into view (s2c_crouch at login)
	avatars[id] = {"node": node, "body": node.get_node("Body"), "skel": node.get_node("Body/Skeleton"), "anim": anim, "target": pos, "yaw": yaw, "name": player_name, "seed": appearance_seed, "look": look}
	if id == my_id:
		pack_window.set_traveller(player_name, appearance_seed, look) # you, facing you, in the pack


## Where avatar `id` looks (AvatarAnimator ctx.look, rad off its facing): you look where the
## camera looks; anyone else glances at the nearest Zombai in front of them; with none about,
## one standing still looks at the nearest traveller near them (you too) now and then
## (SocialLook), or straight on.
func _look_for(id: int, n: Node3D, anim: AvatarAnimator, ctx: Dictionary) -> void:
	var facing := n.rotation.y + anim.turn
	if id == my_id:
		ctx["look"] = wrapf(ActionCamera.facing_yaw(cam.yaw) - facing, -PI, PI)
		ctx["look_pitch"] = -(cam.pitch - ActionCamera.PITCH_DEFAULT) * 0.6
		return
	var best := LOOK_ZOMBAI_RANGE * LOOK_ZOMBAI_RANGE
	var now := _now()
	for zid in zombai.walkers:
		var zp := zombai.position(int(zid), now)
		var d2 := Vector2(zp.x - n.position.x, zp.z - n.position.z).length_squared()
		if d2 < best and d2 > 0.04:
			var rel := wrapf(atan2(zp.x - n.position.x, zp.z - n.position.z) - facing, -PI, PI)
			if absf(rel) < AvatarAnimator.LOOK_BEHIND:
				best = d2
				ctx["look"] = rel
	if ctx.has("look") or anim.speed > 0.5 or not SocialLook.looking(id, now):
		return
	var near := LOOK_FRIEND_RANGE * LOOK_FRIEND_RANGE
	for oid in avatars:
		if oid == id:
			continue
		var op: Vector3 = (avatars[oid].node as Node3D).position
		var look := SocialLook.at(n.position, facing, op, AvatarAnimator.LOOK_BEHIND)
		var d2 := Vector2(op.x - n.position.x, op.z - n.position.z).length_squared()
		if not look.is_empty() and d2 < near:
			near = d2
			ctx["look"] = look.yaw
			ctx["look_pitch"] = look.pitch


## Puts what avatar `id` holds now (HandKit) in its right hand. HeldItems.attach keeps the
## node when nothing changed, and a rebuilt body (_restyle) gets its item back next frame.
## During a draw (keys 1 to 4) the change waits for the hand to reach the hip (swap_due).
func _update_hand(id: int, a: Dictionary) -> void:
	var want := hand_kit.want(id, _now(), gather_prompt.pack if id == my_id else null, hands if id == my_id else null)
	var skel: Skeleton3D = a.skel
	# Mid-draw, the old item stays until the hand reaches the hip, where the new one comes out.
	if HeldItems.held(skel) != want and (a.anim as AvatarAnimator).swap_due():
		HeldItems.attach(skel, want)
	# Hands free, an axe or club hangs at your side where the camera behind you can see it; it
	# comes up into the work grip as the arms go to a swing, chop, guard or draw.
	HeldItems.set_carry(skel, HeldItems.carry_for((a.anim as AvatarAnimator).action_weight))
	RealBody.set_fist(skel, (a.anim as AvatarAnimator).fists(HeldItems.held(skel))) # guarding, or punching
	var t := DayNight.now_world_seconds()
	HeldItems.light_torch(skel, id == my_id, t, Lamps.night_glow(DayNight.now_fraction()))
	HeldItems.animate_flame(skel, t)


## Redraws avatar `id` in `look` (Appearance; {} = their seed look) where it stands, keeping
## its name tag and its animation state.
func _restyle(id: int, look: Dictionary) -> void:
	if not avatars.has(id):
		return
	var a: Dictionary = avatars[id]
	var node: Node3D = a.node
	var old: Node3D = a.body
	var body := Carved.build(str(a.name), int(a.seed), id == my_id, look)
	RealBody.dress(body.get_node("Skeleton"), Carved.style(look, int(a.seed)))
	for tag in body.find_children("*", "Label3D", false, false):
		body.remove_child(tag)
		tag.free()
	body.name = "Body"
	node.remove_child(old)
	old.queue_free()
	node.add_child(body)
	a.body = body
	a.skel = body.get_node("Skeleton")
	if id == my_id:
		pack_window.set_traveller(str(a.name), int(a.seed), look)


## s2c_look (v8): peer_id saved a look, or this is the look of someone who just came into the
## world. Your own, while the window is open, only updates what Cancel goes back to.
func _on_look(peer_id: int, look: Dictionary) -> void:
	if not avatars.has(peer_id):
		return
	var lk := Appearance.normalize(look)
	avatars[peer_id].look = lk
	if peer_id == my_id and look_window.visible:
		look_window.original = lk
		return
	_restyle(peer_id, lk)


## Opens the appearance window on your current look (`creating` on first login).
func _open_look(creating: bool) -> void:
	if not logged_in or not avatars.has(my_id):
		return
	for w in [craft_window, controls_overlay, pack_window, players_panel, map_window]:
		if w.visible:
			w.close()
	chat_edit.release_focus()
	_hide_hud_for_look(true)
	look_window.open(avatars[my_id].look, int(avatars[my_id].seed), creating)


## The HUD and chat step aside while you make your traveller, so the figure is all you see,
## and come back as they were when the window shuts.
func _hide_hud_for_look(hide: bool) -> void:
	if hide:
		for n in look_hud_nodes():
			if n.visible and not _look_hid.has(n):
				n.visible = false
				_look_hid.append(n)
		return
	if logged_in:
		for n in _look_hid:
			if is_instance_valid(n):
				n.visible = true
	_look_hid.clear()


## What steps aside for the appearance window: every HUD piece the login shows.
func look_hud_nodes() -> Array:
	return [chat_panel, time_dial, compass, gather_prompt, vitals_bar, hand_bar_view, needs_icon, thirst_icon, dawn_tally,
		hud_label, help_label, controls_button, pack_button, players_button]


## The appearance window's camera: in front of a traveller at `pos` facing `yaw`, at chest
## height a little over two metres off, looking at their upper body (the window sits on the
## left, so the figure is framed right of centre).
static func look_camera(pos: Vector3, yaw: float) -> Transform3D:
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var eye := pos + fwd * 2.5 + right * 0.55 + Vector3(0, 1.45, 0)
	var target := pos + right * 0.55 + Vector3(0, 1.15, 0)
	return Transform3D.IDENTITY.looking_at(target - eye, Vector3.UP).translated(eye)


## Puts the built avatar ("Body", holding its Skeleton) under a steady root, with the name tag
## moved up to that root so it stays level whatever the body is doing.
static func wrap_avatar(body: Node3D) -> Node3D:
	var root := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	for tag in body.find_children("*", "Label3D", false, false):
		body.remove_child(tag)
		root.add_child(tag)
	return root


func _set_status(text: String, is_error: bool) -> void:
	title_screen.set_status(text, is_error)


# --- UI construction ---

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var hud_theme := HudStyle.theme(true) # the bits that sit over the world
	var theme := HudStyle.theme() # one quiet look for every window and button (art bible section 9)

	# The front door: wordmark, the sign-in on leather, what's new (TitleScreen).
	title_screen = TitleScreen.new()
	title_screen.setup(theme, PatchNotes.to_bbcode(PatchNotes.load_text()))
	title_screen.enter_requested.connect(_on_connect_pressed)
	title_screen.settings_requested.connect(func(): settings_menu.open())
	title_screen.quit_requested.connect(func(): get_tree().quit())
	ui.add_child(title_screen)
	address_edit = title_screen.address_edit
	name_edit = title_screen.name_edit
	password_edit = title_screen.password_edit
	connect_button = title_screen.connect_button
	status_label = title_screen.status_label

	# Chat, bottom-left.
	chat_panel = PanelContainer.new()
	chat_panel.theme = hud_theme
	chat_panel.anchor_top = 1.0
	chat_panel.anchor_bottom = 1.0
	chat_panel.offset_left = 16
	chat_panel.offset_top = -260
	chat_panel.offset_right = 476
	chat_panel.offset_bottom = -16
	chat_panel.visible = false
	chat_panel.modulate = Color(1, 1, 1, ChatFeed.FULL_ALPHA)
	# Chat sits over the world all the time, so it is the quietest panel: lighter, no edge.
	_chat_bg = HudStyle.flat_panel(CHAT_BG_ALPHA)
	_chat_bg.border_color = Color(0, 0, 0, 0)
	chat_panel.add_theme_stylebox_override("panel", _chat_bg)
	ui.add_child(chat_panel)
	var chat_box := VBoxContainer.new()
	chat_panel.add_child(chat_box)
	chat_log = RichTextLabel.new()
	chat_log.bbcode_enabled = true
	chat_log.scroll_following = true
	chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_box.add_child(chat_log)
	chat_edit = LineEdit.new()
	chat_edit.placeholder_text = "Press Enter to chat · %s for controls" % ControlsOverlay.key_text("toggle_controls")
	chat_edit.max_length = GameConfig.CHAT_MAX
	chat_edit.text_submitted.connect(_on_chat_submitted)
	chat_box.add_child(chat_edit)

	# Sun/moon dial with the in-game time, just above the chat.
	time_dial = TimeDial.new()
	time_dial.anchor_top = 1.0
	time_dial.anchor_bottom = 1.0
	time_dial.offset_left = 16
	time_dial.offset_top = -316
	time_dial.offset_right = 476
	time_dial.offset_bottom = -266
	time_dial.visible = false
	ui.add_child(time_dial)
	time_dial.setup(hud_theme)

	# Compass strip, top centre: cardinal points, other players, and the way home.
	compass = CompassStrip.new()
	compass.anchor_left = 0.5
	compass.anchor_right = 0.5
	compass.offset_left = -CompassStrip.WIDTH * 0.5
	compass.offset_right = CompassStrip.WIDTH * 0.5
	compass.offset_top = 44
	compass.offset_bottom = 44 + CompassStrip.HEIGHT
	compass.visible = false
	ui.add_child(compass)
	compass.setup(hud_theme)

	# Gather prompt and "+2 ash wood" toasts, bottom centre.
	gather_prompt = GatherPrompt.new()
	gather_prompt.anchor_left = 0.5
	gather_prompt.anchor_right = 0.5
	gather_prompt.anchor_top = 1.0
	gather_prompt.anchor_bottom = 1.0
	gather_prompt.offset_left = -GatherPrompt.WIDTH * 0.5
	gather_prompt.offset_right = GatherPrompt.WIDTH * 0.5
	gather_prompt.offset_top = -170
	gather_prompt.offset_bottom = -170 + GatherPrompt.HEIGHT
	gather_prompt.visible = false
	gather_prompt.icons = icon_shelf
	ui.add_child(gather_prompt)
	gather_prompt.setup(hud_theme)

	# Health and stamina, bottom centre: where an action game keeps them.
	vitals_bar = VitalsBar.new()
	vitals_bar.anchor_left = 0.5
	vitals_bar.anchor_right = 0.5
	vitals_bar.anchor_top = 1.0
	vitals_bar.anchor_bottom = 1.0
	vitals_bar.offset_left = -VitalsBar.WIDTH * 0.5 + 30.0 # the bars centre; the number hangs right
	vitals_bar.offset_right = VitalsBar.WIDTH * 0.5 + 30.0
	vitals_bar.offset_top = -44
	vitals_bar.offset_bottom = -44 + VitalsBar.HEIGHT
	vitals_bar.visible = false
	ui.add_child(vitals_bar)
	vitals_bar.setup(hud_theme)
	# The hand bar's four slots, just right of the bars: what is on keys 1 to 4 and what you hold.
	hand_bar_view = HandBarView.new()
	hand_bar_view.anchor_left = 0.5
	hand_bar_view.anchor_right = 0.5
	hand_bar_view.anchor_top = 1.0
	hand_bar_view.anchor_bottom = 1.0
	hand_bar_view.offset_left = vitals_bar.offset_right + 14.0
	hand_bar_view.offset_right = hand_bar_view.offset_left + HandBarView.WIDTH
	hand_bar_view.offset_top = -12.0 - HandBarView.HEIGHT
	hand_bar_view.offset_bottom = -12.0
	hand_bar_view.icons = icon_shelf
	ui.add_child(hand_bar_view)
	hand_bar_view.setup(hud_theme)
	needs_icon = NeedsIcon.new()
	needs_icon.anchor_left = 0.5
	needs_icon.anchor_right = 0.5
	needs_icon.anchor_top = 1.0
	needs_icon.anchor_bottom = 1.0
	needs_icon.offset_left = vitals_bar.offset_left - NeedsIcon.SIZE - 12.0 # just left of the bars
	needs_icon.offset_right = needs_icon.offset_left + NeedsIcon.SIZE
	needs_icon.offset_top = -52
	needs_icon.offset_bottom = -52 + NeedsIcon.SIZE + 6.0
	needs_icon.visible = false
	ui.add_child(needs_icon)
	needs_icon.setup(hud_theme)
	thirst_icon = NeedsIcon.new()
	thirst_icon.configure("thirst", "full_waterskin", "Drink")
	thirst_icon.partner = needs_icon
	thirst_icon.anchor_left = 0.5
	thirst_icon.anchor_right = 0.5
	thirst_icon.anchor_top = 1.0
	thirst_icon.anchor_bottom = 1.0
	thirst_icon.offset_left = needs_icon.offset_left - NeedsIcon.SIZE - 8.0 # left of the hunger mark
	thirst_icon.offset_right = thirst_icon.offset_left + NeedsIcon.SIZE
	thirst_icon.offset_top = needs_icon.offset_top
	thirst_icon.offset_bottom = needs_icon.offset_bottom
	thirst_icon.visible = false
	ui.add_child(thirst_icon)
	thirst_icon.setup(hud_theme)
	# System notices and refusals, centre screen just above the reticle (chat is for talking).
	notice_line = NoticeLine.new()
	notice_line.anchor_left = 0.5
	notice_line.anchor_right = 0.5
	notice_line.anchor_top = 0.5
	notice_line.anchor_bottom = 0.5
	notice_line.offset_left = -NoticeLine.WIDTH * 0.5
	notice_line.offset_right = NoticeLine.WIDTH * 0.5
	notice_line.offset_top = -150
	notice_line.offset_bottom = -150 + NoticeLine.HEIGHT
	ui.add_child(notice_line)
	notice_line.setup(hud_theme)
	dawn_tally = DawnTally.new()
	dawn_tally.name = "DawnTally"
	dawn_tally.anchor_left = 0.5
	dawn_tally.anchor_right = 0.5
	dawn_tally.anchor_top = 0.5
	dawn_tally.anchor_bottom = 0.5
	dawn_tally.offset_left = -DawnTally.WIDTH * 0.5
	dawn_tally.offset_right = DawnTally.WIDTH * 0.5
	dawn_tally.offset_top = -250 # above the notice line, under the compass
	dawn_tally.offset_bottom = -250 + DawnTally.HEIGHT
	ui.add_child(dawn_tally)
	dawn_tally.setup(hud_theme)
	came_to_shade = ColorRect.new()
	came_to_shade.name = "CameToShade"
	came_to_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	came_to_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	came_to_shade.color = Color(0.02, 0.015, 0.01, 0.0)
	came_to_shade.visible = false
	ui.add_child(came_to_shade)
	hurt_edge = ColorRect.new()
	hurt_edge.name = "HurtEdge"
	hurt_edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt_edge.material = _hurt_edge_material()
	hurt_edge.visible = false
	ui.add_child(hurt_edge)

	# Centre reticle for the action camera: what you look at is what E gathers.
	reticle = Reticle.new()
	reticle.setup()
	reticle.visible = false
	ui.add_child(reticle)

	hud_label = Label.new()
	hud_label.theme = hud_theme
	hud_label.position = Vector2(16, 12)
	HudStyle.quiet_label(hud_label, 15, HudStyle.TEXT)
	hud_label.visible = false
	ui.add_child(hud_label)

	help_label = Label.new()
	help_label.theme = hud_theme
	help_label.text = ControlsOverlay.corner_hint()
	help_label.anchor_left = 1.0
	help_label.anchor_right = 1.0
	help_label.offset_left = -542
	help_label.offset_right = -202
	help_label.offset_top = 12
	help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	HudStyle.quiet_label(help_label, 15, HudStyle.TEXT)
	help_label.visible = false
	ui.add_child(help_label)

	# "?" button beside the corner hint: the same controls list as F1, for mouse players.
	controls_button = Button.new()
	controls_button.theme = hud_theme
	controls_button.text = "?"
	controls_button.tooltip_text = "Controls (%s)" % ControlsOverlay.key_text("toggle_controls")
	controls_button.focus_mode = Control.FOCUS_NONE
	controls_button.anchor_left = 1.0
	controls_button.anchor_right = 1.0
	controls_button.offset_left = -44
	controls_button.offset_right = -16
	controls_button.offset_top = 10
	controls_button.offset_bottom = 38
	controls_button.visible = false
	controls_button.pressed.connect(func():
		if not craft_window.visible and not settings_menu.visible and not pause_menu.visible and not pack_window.visible and not players_panel.visible and not map_window.visible:
			controls_overlay.toggle()
			if controls_overlay.visible:
				sfx_open.play())
	ui.add_child(controls_button)

	# "Pack" button left of the "?": the same window as I, for mouse players.
	pack_button = Button.new()
	pack_button.theme = hud_theme
	pack_button.text = "Pack"
	pack_button.tooltip_text = "Pack (%s)" % ControlsOverlay.key_text("toggle_pack")
	pack_button.focus_mode = Control.FOCUS_NONE
	pack_button.anchor_left = 1.0
	pack_button.anchor_right = 1.0
	pack_button.offset_left = -104
	pack_button.offset_right = -52
	pack_button.offset_top = 10
	pack_button.offset_bottom = 38
	pack_button.visible = false
	pack_button.pressed.connect(_toggle_pack)
	ui.add_child(pack_button)

	# "Players 5" button left of "Pack": the same panel as O, with the live head count.
	players_button = Button.new()
	players_button.theme = hud_theme
	players_button.text = PlayersPanel.button_text(0)
	players_button.tooltip_text = "Who is online (%s)" % ControlsOverlay.key_text("toggle_players")
	players_button.focus_mode = Control.FOCUS_NONE
	players_button.anchor_left = 1.0
	players_button.anchor_right = 1.0
	players_button.offset_left = -194
	players_button.offset_right = -112
	players_button.offset_top = 10
	players_button.offset_bottom = 38
	players_button.visible = false
	players_button.pressed.connect(_toggle_players)
	ui.add_child(players_button)

	# The F1 controls overlay, centre screen.
	perf_overlay = PerfOverlay.new()
	perf_overlay.setup(hud_theme)
	ui.add_child(perf_overlay)
	controls_overlay = ControlsOverlay.new()
	controls_overlay.setup(theme)
	controls_overlay.closed.connect(func():
		sfx_close.play()
		_back_from_window())
	ui.add_child(controls_overlay)

	# The I pack window, centre screen.
	pack_window = PackWindow.new()
	pack_window.icons = icon_shelf
	pack_window.setup(theme)
	pack_window.hand_slot_at = func(grid_pos: Vector2) -> int:
		return hand_bar_view.slot_at_global(pack_window.grid_to_global(grid_pos))
	pack_window.hand_set_requested.connect(_set_hand_slot)
	pack_window.closed.connect(func(): sfx_close.play())
	pack_window.move_requested.connect(func(item: String, index: int, x: int, y: int, turned: bool):
		if multiplayer.multiplayer_peer != null and logged_in:
			net.play.c2s_pack_move.rpc_id(1, item, index, x, y, turned))
	# Right-click a campfire or workbench in the pack: the pack shuts and it is held up where it
	# would go, ready for a left click (owner, 2026-12-01).
	pack_window.place_requested.connect(func(item: String):
		pack_window.close()
		_start_place(item))
	# Right-click food, a drink, a bandage, a weapon or a tool: eat it, drink it, put it on, take
	# it in hand (owner, 2026-12-15). The pack stays open so you see the count drop.
	pack_window.use_requested.connect(_use_from_pack)
	pack_window.drop_requested.connect(func(item: String, index: int):
		if multiplayer.multiplayer_peer != null and logged_in:
			net.play.c2s_pack_drop.rpc_id(1, item, index))
	pack_window.craft_requested.connect(func(id: String):
		if multiplayer.multiplayer_peer != null and logged_in:
			net.play.c2s_craft.rpc_id(1, id))
	ui.add_child(pack_window)

	# The O players panel, centre screen.
	players_panel = PlayersPanel.new()
	players_panel.setup(theme)
	players_panel.closed.connect(func(): sfx_close.play())
	ui.add_child(players_panel)
	chest_window = ChestWindow.new()
	chest_window.setup(theme)
	chest_window.closed.connect(func():
		sfx_close.play()
		if net != null and net.play != null and logged_in:
			net.play.c2s_chest.rpc_id(1, "close", "", 0))
	chest_window.move_requested.connect(func(op: String, item: String, n: int):
		net.play.c2s_chest.rpc_id(1, op, item, n))
	ui.add_child(chest_window)

	# The M world map, over the whole screen (it dims the world behind its sheet).
	map_window = MapWindow.new()
	map_window.setup(theme)
	map_window.closed.connect(func(): sfx_close.play())
	ui.add_child(map_window)

	# The workbench window, centre screen (E at the Spawn Meadow workbench).
	craft_window = CraftWindow.new()
	craft_window.icons = icon_shelf
	craft_window.setup(theme)
	craft_window.closed.connect(func(): sfx_close.play())
	craft_window.craft_requested.connect(func(id: String):
		if multiplayer.multiplayer_peer != null and logged_in:
			net.play.c2s_craft.rpc_id(1, id))
	ui.add_child(craft_window)

	settings_menu = SettingsMenu.new()
	settings_menu.setup(settings, theme)
	settings_menu.changed.connect(_apply_settings)
	settings_menu.closed.connect(func():
		if not settings_menu.quiet_close:
			sfx_close.play()
		_back_from_window())
	ui.add_child(settings_menu)

	pause_menu = PauseMenu.new()
	pause_menu.setup(theme)
	pause_menu.resumed.connect(func(): sfx_close.play())
	pause_menu.settings_requested.connect(func():
		_back_to_menu = true
		settings_menu.open())
	pause_menu.controls_requested.connect(func():
		_back_to_menu = true
		controls_overlay.open())
	pause_menu.look_requested.connect(func(): _open_look(false))
	pause_menu.home_requested.connect(func(): net.play.c2s_unstuck.rpc_id(1))
	pause_menu.quit_requested.connect(func(): get_tree().quit())
	ui.add_child(pause_menu)

	look_window = LookWindow.new()
	look_window.setup(theme)
	look_window.previewed.connect(func(lk: Dictionary): _restyle(my_id, lk))
	look_window.saved.connect(func(lk: Dictionary):
		if multiplayer.multiplayer_peer != null and logged_in:
			net.play.c2s_set_look.rpc_id(1, lk)
			avatars[my_id].look = lk)
	look_window.closed.connect(func():
		_hide_hud_for_look(false)
		sfx_close.play())
	look_window.ticked.connect(func(delta: int):
		sfx_tick.pitch_scale = Sfx.tick_pitch(delta)
		sfx_tick.play())
	ui.add_child(look_window)

	# Every window eases in when it opens (UiMotion); the map covers the screen, so it fades
	# without the settle. Every button ticks under the pointer and knocks when pressed.
	for w in [settings_menu, controls_overlay, pack_window, players_panel, craft_window, look_window]:
		UiMotion.watch(w)
	UiMotion.watch(map_window, false)
	UiMotion.watch(title_screen, false)
	(func(): UiMotion.wire_buttons(ui, func(): sfx_hover.play(), func(): sfx_press.play())).call_deferred()


## Settings or Controls closed: if the Esc menu opened it, go back to the menu.
func _back_from_window() -> void:
	if _back_to_menu and logged_in:
		pause_menu.open()
	_back_to_menu = false


func _build_audio() -> void:
	sfx_chime = AudioStreamPlayer.new()
	sfx_chime.stream = Sfx.chime()
	sfx_chime.volume_db = -8.0
	add_child(sfx_chime)
	sfx_draw = AudioStreamPlayer.new()
	sfx_draw.stream = Sfx.draw()
	sfx_draw.volume_db = -9.0
	add_child(sfx_draw)
	sfx_crack = AudioStreamPlayer.new()
	sfx_crack.stream = Sfx.crack()
	sfx_crack.volume_db = -5.0
	add_child(sfx_crack)
	sfx_snap = AudioStreamPlayer.new()
	sfx_snap.stream = Sfx.snap()
	sfx_snap.volume_db = -3.0
	add_child(sfx_snap)
	sfx_open = AudioStreamPlayer.new()
	sfx_open.stream = Sfx.flap(true)
	sfx_open.volume_db = -6.0
	add_child(sfx_open)
	sfx_close = AudioStreamPlayer.new()
	sfx_close.stream = Sfx.flap(false)
	sfx_close.volume_db = -6.0
	add_child(sfx_close)
	sfx_hover = AudioStreamPlayer.new()
	sfx_hover.stream = Sfx.tick()
	sfx_hover.volume_db = -24.0
	sfx_hover.pitch_scale = 1.3
	add_child(sfx_hover)
	sfx_press = AudioStreamPlayer.new()
	sfx_press.stream = Sfx.press()
	sfx_press.volume_db = -8.0
	add_child(sfx_press)
	sfx_tick = AudioStreamPlayer.new()
	sfx_tick.stream = Sfx.tick()
	sfx_tick.volume_db = -10.0
	add_child(sfx_tick)
	for kind in ResourceNodes.KINDS:
		var p := AudioStreamPlayer.new()
		p.stream = Sfx.haul(kind)
		p.volume_db = -6.0
		add_child(p)
		sfx_haul[kind] = p
	sfx_craft = AudioStreamPlayer.new()
	sfx_craft.stream = Sfx.craft()
	sfx_craft.volume_db = -4.0
	add_child(sfx_craft)
	sfx_rising = AudioStreamPlayer.new()
	sfx_rising.stream = Sfx.rising()
	sfx_rising.volume_db = -7.0
	add_child(sfx_rising)
	sfx_dawn = AudioStreamPlayer.new()
	sfx_dawn.stream = Sfx.dawn()
	sfx_dawn.volume_db = -8.0
	add_child(sfx_dawn)
	sfx_kindle = AudioStreamPlayer.new()
	sfx_kindle.stream = Sfx.kindle()
	sfx_kindle.volume_db = -5.0
	add_child(sfx_kindle)
	sfx_eat = AudioStreamPlayer.new()
	sfx_eat.stream = Sfx.eat()
	sfx_eat.volume_db = -5.0
	add_child(sfx_eat)
	sfx_sizzle = AudioStreamPlayer.new()
	sfx_sizzle.stream = Sfx.sizzle()
	sfx_sizzle.volume_db = -6.0
	add_child(sfx_sizzle)
	sfx_drink = AudioStreamPlayer.new()
	sfx_drink.stream = Sfx.drink()
	sfx_drink.volume_db = -5.0
	add_child(sfx_drink)
	sfx_rummage = AudioStreamPlayer.new()
	sfx_rummage.stream = Sfx.rummage()
	sfx_rummage.volume_db = -4.0
	add_child(sfx_rummage)
	sfx_lift = AudioStreamPlayer.new()
	sfx_lift.stream = Sfx.bundle(true)
	sfx_lift.volume_db = -6.0
	add_child(sfx_lift)
	sfx_nope = AudioStreamPlayer.new()
	sfx_nope.stream = Sfx.nope()
	sfx_nope.volume_db = -9.0
	add_child(sfx_nope)
	sfx_close_call = AudioStreamPlayer.new()
	sfx_close_call.stream = Sfx.close_call()
	sfx_close_call.volume_db = -3.0
	add_child(sfx_close_call)
	sfx_miss = AudioStreamPlayer.new()
	sfx_miss.stream = Sfx.miss()
	sfx_miss.volume_db = -12.0
	add_child(sfx_miss)
	sfx_whoosh_light = AudioStreamPlayer.new()
	sfx_whoosh_light.stream = Sfx.whoosh(false)
	sfx_whoosh_light.volume_db = -10.0
	add_child(sfx_whoosh_light)
	sfx_guard = AudioStreamPlayer.new()
	sfx_guard.stream = Sfx.guard_knock()
	sfx_guard.volume_db = -4.0
	add_child(sfx_guard)
	sfx_parry = AudioStreamPlayer.new()
	sfx_parry.stream = Sfx.parry_crack()
	sfx_parry.volume_db = -2.0
	add_child(sfx_parry)
	sfx_whoosh_heavy = AudioStreamPlayer.new()
	sfx_whoosh_heavy.stream = Sfx.whoosh(true)
	sfx_whoosh_heavy.volume_db = -8.0
	add_child(sfx_whoosh_heavy)
	for heavy in [false, true]:
		var tw := AudioStreamPlayer.new()
		tw.stream = Sfx.twang(heavy)
		tw.volume_db = -5.0
		add_child(tw)
		sfx_twang[heavy] = tw
	sfx_thwack = AudioStreamPlayer.new()
	sfx_thwack.stream = Sfx.thwack()
	sfx_thwack.volume_db = -6.0
	add_child(sfx_thwack)
	sfx_hurt = AudioStreamPlayer.new()
	sfx_hurt.stream = Sfx.hurt()
	sfx_hurt.volume_db = -8.0
	add_child(sfx_hurt)
	sfx_arrive = AudioStreamPlayer.new()
	sfx_arrive.stream = Sfx.arrive()
	sfx_arrive.volume_db = -6.0
	add_child(sfx_arrive)
	footsteps = Footsteps.new()
	footsteps.build(self)


func _exit_tree() -> void:
	icon_shelf.finish() # stop drawing icons ahead
	RealBody.finish() # and the realistic-body builder


## s2c_vitals (protocol v7): once at login, then on every whole-point change.
func _on_vitals(hp: int, max_hp: int, stamina: int, max_stamina: int) -> void:
	if stamina <= 0 and vitals_bar.stamina > 0:
		_winded_until = _now() + Vitals.WINDED_SECONDS # running dry winds you (Vitals.spend)
	var c := vitals_bar.on_vitals(hp, max_hp, stamina, max_stamina)
	if c.thump:
		sfx_hurt.play()
		_hurt_at = Time.get_ticks_msec() / 1000.0
	if c.hurt:
		hit_feel.hurt(int(c.lost), _now()) # a grab, not hunger's slow wear: jolt and red edge
		if avatars.has(my_id):
			(avatars[my_id].anim as AvatarAnimator).hurt() # and your traveller's face screws up
		grime.hurt(my_id)


## s2c_swing (v7): someone in view, maybe you, started a swing. Their body plays it: the
## wind-up, the blow and the recovery, timed by the weapon's numbers and stretched to the
## server's `seconds` so the blow lands on screen when the server lands it.
func _on_swing_begun(peer_id: int, weapon: String, kind: String, seconds: float) -> void:
	if not avatars.has(peer_id):
		return
	if peer_id == my_id:
		vitals_bar.release() # the server's s2c_vitals (sent first) already carries the real cost
		if swing_prediction.on_swing(weapon, kind, _now()) == "confirm":
			return # already on screen since the press
	_show_swing(peer_id, weapon, kind, seconds)


## How badly hurt you are, 0..1, for your own traveller's wounded stance (AvatarClips.wounded):
## nothing above WOUND_FROM of your health, all of it by WOUND_FULL. Only your own health
## reaches the client, so only you carry your wounds.
const WOUND_FROM := 0.45
const WOUND_FULL := 0.15
static func wound_of(hp: int, max_hp: int) -> float:
	if max_hp <= 0 or hp <= 0:
		return 0.0
	return 1.0 - smoothstep(WOUND_FULL, WOUND_FROM, float(hp) / float(max_hp))


## How much a traveller at `pos` facing `yaw` is warming their hands (AvatarAnimator.warm,
## 0..1): a lit fire within Campfires.WARM_RADIUS that they face (inside WARM_FACING), most of
## it close in, fading towards the edge of the warmth.
const WARM_FACING := 0.9 ## rad either side of straight ahead
static func warm_of(fire_list: Array, pos: Vector3, yaw: float) -> float:
	var best := 0.0
	for f in fire_list:
		var q: Vector3 = f.pos
		var d := Vector2(q.x - pos.x, q.z - pos.z)
		var dist := d.length()
		if dist > Campfires.WARM_RADIUS or dist < 0.3:
			continue
		var rel := absf(wrapf(atan2(d.x, d.y) - yaw, -PI, PI))
		var k := (1.0 - smoothstep(WARM_FACING * 0.6, WARM_FACING, rel)) * (1.0 - smoothstep(Campfires.WARM_RADIUS * 0.55, Campfires.WARM_RADIUS, dist))
		best = maxf(best, k)
	return best


## How chilled a traveller is (AvatarAnimator.cold, 0..1): soaked through and out after dark.
## Wet by day, the sun keeps you warm; dry at night, your clothes do.
static func cold_of(wet: float, night: float) -> float:
	return smoothstep(0.25, 0.8, wet) * smoothstep(0.3, 0.9, night)


## Your own click, the frame it goes out: unless the server is sure to refuse it (winded, short
## of stamina, knocked down), the swing plays now, wind-up, weapon and whoosh, instead of a
## round trip later (SwingPrediction). s2c_swing then only confirms it.
func _predict_swing(kind: String) -> void:
	var weapon := SwingPrediction.weapon_for(gather_prompt.pack, hands)
	if not SwingPrediction.predictable(vitals_bar.known, vitals_bar.hp, vitals_bar.stamina, _now(), _winded_until, weapon, kind):
		return
	if Weapons.ranged(weapon) and Inventory.count(gather_prompt.pack, Weapons.ARROW) <= 0:
		return # no arrows: the server says so (Weapons.REFUSALS "arrows")
	var secs := swing_prediction.start(weapon, kind, _now())
	if secs > 0.0:
		_show_swing(my_id, weapon, kind, secs)
		_swing_until = swing_prediction.ends_at()
		vitals_bar.spend(int(ceilf(Weapons.stamina_cost(weapon, kind)))) # the cost leaves the bar with the click


## Someone's swing, shown: the body plays it, the weapon is in hand, and the whoosh is timed
## to the blow.
func _show_swing(peer_id: int, weapon: String, kind: String, seconds: float) -> void:
	if not avatars.has(peer_id):
		return
	var a := Weapons.attack(weapon, kind)
	if a.is_empty():
		return
	var total := float(a.windup) + float(a.active) + float(a.recovery)
	var k := seconds / total if seconds > 0.0 and total > 0.0 else 1.0
	(avatars[peer_id].anim as AvatarAnimator).swing(swing_clip(kind, peer_id, weapon), float(a.windup) * k, float(a.active) * k, float(a.recovery) * k)
	hand_kit.swung(peer_id, weapon, _now(), seconds if seconds > 0.0 else total)
	if peer_id == my_id:
		_swing_until = _now() + (seconds if seconds > 0.0 else total)
	# The whoosh comes with the blow, not the wind-up: the wind-up is the quiet telegraph.
	var token := int(avatars[peer_id].get("swing_token", 0)) + 1
	avatars[peer_id].swing_token = token
	var release := get_tree().create_timer(AttackInput.blow_delay(weapon, kind, seconds)).timeout
	if Weapons.ranged(weapon):
		release.connect(_loose.bind(peer_id, weapon, kind, token)) # a bow twangs and the arrow flies
	else:
		release.connect(_swing_whoosh.bind(peer_id, kind == "heavy", token))
		# Your own swing shown on the press: its blow lands on screen when it reaches a walker.
		if peer_id == my_id and not swing_prediction.pending.is_empty():
			release.connect(_impact_now.bind(weapon, kind, token))


## Which body clip a swing plays: a haymaker at a Zombai down on the ground in front of the
## swinger is a downward finishing chop ("finish", AvatarClips.swing), so the killing blow on
## a crawler or a tripped walker looks like one. Otherwise the weapon picks it
## (AvatarClips.clip_for): a bow always plays "shoot", a spear thrusts ("thrust", "lunge"),
## everything else plays as swung.
func swing_clip(kind: String, peer_id: int, weapon: String) -> String:
	var clip := AvatarClips.clip_for(kind, weapon)
	if Weapons.ranged(weapon) or kind != "heavy" or not avatars.has(peer_id):
		return clip
	var n: Node3D = avatars[peer_id].node
	if zombai.grounded_in_swing(n.position, float(avatars[peer_id].yaw), weapon, _now()):
		return "finish"
	return clip


var sfx_twang := {} ## heavy (bool) -> AudioStreamPlayer: your own bow loosing (Sfx.twang)
var arrows_in_flight := {} ## peer id -> their last ArrowFlight, while it flies
var arrows_loosed := 0 ## arrows drawn leaving a bow (tests, bot test)
var arrows_stuck := 0 ## loosed arrows a wall or a crest stopped (ArrowPath): they stick and quiver


## A bow shot looses (Weapons.RANGED), unless a dodge cut the draw short since: the twang (yours
## in your ears, anyone else's from where they stand) and the arrow flying its full range along
## their facing, until a hit cuts it short (_cut_arrow).
func _loose(peer_id: int, weapon: String, kind: String, token: int) -> void:
	if not avatars.has(peer_id) or int(avatars[peer_id].get("swing_token", 0)) != token:
		return
	var node: Node3D = avatars[peer_id].node
	if node == null or not is_instance_valid(node):
		return
	var heavy := kind == "heavy"
	if peer_id == my_id:
		if sfx_twang.has(heavy):
			(sfx_twang[heavy] as AudioStreamPlayer).play()
	elif node.is_inside_tree():
		var p := node.get_node_or_null("Twang") as AudioStreamPlayer3D
		if p == null:
			p = AudioStreamPlayer3D.new()
			p.name = "Twang"
			p.unit_size = 4.0
			p.max_distance = Footsteps.HEAR_RANGE
			node.add_child(p)
		p.stream = Sfx.twang(heavy)
		p.play()
	var flight := ArrowFlight.new()
	flight.name = "Arrow"
	if node.get_parent() != null:
		node.get_parent().add_child(flight)
	var yaw := float(avatars[peer_id].get("yaw", node.rotation.y))
	var reach := Weapons.reach(weapon, kind)
	var stop := ArrowPath.stop(node.position, yaw, reach) # stops at a wall
	flight.launch(node.position, yaw, stop, stop < reach - 0.05) # and sticks there, quivering
	if stop < reach - 0.05:
		arrows_stuck += 1
	arrows_in_flight[peer_id] = flight
	arrows_loosed += 1


## A shot from `peer_id` struck something at `target`: their arrow in the air stops there.
func _cut_arrow(peer_id: int, target: Vector3) -> void:
	var f = arrows_in_flight.get(peer_id)
	if f == null or not is_instance_valid(f):
		arrows_in_flight.erase(peer_id)
		return
	var flight := f as ArrowFlight
	var flat := Vector2(target.x - flight.from.x, target.z - flight.from.z)
	flight.cut(flat.length())


## The blow's whoosh, unless a dodge cut that swing short since (its token moved on).
func _swing_whoosh(peer_id: int, heavy: bool, token: int) -> void:
	if avatars.has(peer_id) and int(avatars[peer_id].get("swing_token", 0)) == token:
		_whoosh(peer_id, heavy)


## Space: a hop (Jump), answered on the press: the legs dip, the body leaves the turf and lands
## with a scuff. Not while knocked down, mid-dodge, crouched, gathering or already in the air.
## Drawn on your screen only for now (see Jump's header): the server never hears of it.
func _jump() -> void:
	if not avatars.has(my_id) or not prediction.has_position:
		return
	var now := _now()
	var down := vitals_bar.known and vitals_bar.hp <= 0
	var busy := down or Dodge.is_busy(prediction.dash, prediction.clock) or crouch_input.up \
		or gather_watch.running.has(my_id) or placing
	if not Jump.can_start(now - _jump_at, busy):
		return
	_jump_at = now
	(avatars[my_id].anim as AvatarAnimator).jump()
	_jump_token += 1
	get_tree().create_timer(Jump.LENGTH).timeout.connect(_jump_land.bind(_jump_token))


## Your hop came down: the feet catch with a scuff (Footsteps.land), unless another hop started.
func _jump_land(token: int) -> void:
	if token != _jump_token or not avatars.has(my_id):
		return
	footsteps.land(my_id, avatars[my_id].node, my_id, prediction.position)


## Ctrl: a dodge heading `yaw`. Unless the server is sure to refuse it (knocked down, winded,
## no stamina, or the last dash and its recovery still on), it starts here at once: you dash
## (Prediction.start_dash), your body dodges and the air rushes, the same frame, and its stamina
## leaves the bar (VitalsBar.spend, given back if the server refuses). Always asks the server,
## which answers with s2c_dodge. Your pack's weight picks the dodge (Burden): a light pack
## and a medium one roll, a heavy one hops.
func _dodge(yaw: float) -> void:
	_dodge_held_until = -INF
	var kind := Burden.class_of(_pack)
	_face_swing_until = -INF # a dodge cuts the swing: you are free to turn
	_swing_lock = {}
	if dodge_predictable(vitals_bar.known, vitals_bar.hp, vitals_bar.stamina, _now(), _winded_until) \
			and avatars.has(my_id) and prediction.start_dash(yaw, kind, Dodge.carry(_ramped_move, yaw)):
		_show_dodge(my_id, yaw, kind)
		vitals_bar.spend(VitalsBar.dodge_points(vitals_bar.stamina, kind), "dodge") # the cost leaves the bar as you roll
		_watch_close_calls()
	elif Dodge.is_busy(prediction.dash, prediction.clock):
		# Mid-dash the server would only say "busy". Pressed just before the roll is over, the
		# press is held and goes the moment it may (_step_held_dodge), heading where the keys
		# point then; mashing earlier than that does nothing.
		if Dodge.buffers(prediction.dash, prediction.clock):
			_dodge_held_until = prediction.clock + Dodge.BUFFER + Dodge.BUFFER_MARGIN
		return
	net.play.c2s_dodge.rpc_id(1, yaw)


## A held dodge press (Dodge.BUFFER) goes as soon as the last dodge is over, heading the way
## the move keys point now (Dodge.heading). Run every frame.
func _step_held_dodge() -> void:
	if _dodge_held_until == -INF:
		return
	if prediction.clock > _dodge_held_until or not logged_in:
		_dodge_held_until = -INF
	elif Dodge.buffer_ready(prediction.dash, prediction.clock):
		_dodge(Dodge.heading(_move_vector(), ActionCamera.facing_yaw(cam.move_yaw())))


## Whether a dodge pressed now is shown before the server answers: only when it will almost
## surely be allowed (Vitals.check's "dead", "winded" and "tired" read off the bars), so a
## refused press never drags you back. Pure, for tests.
static func dodge_predictable(known: bool, hp: int, stamina: int, now: float, winded_until: float) -> bool:
	return known and hp > 0 and stamina > 0 and now >= winded_until


## Someone's dodge heading `yaw`, shown: their swing is cut short (no blow, no whoosh for it),
## their body dodges (AvatarClips.dodge, the roll, dash or hop of their load `kind`), the dash
## is a light rush of air, and as it ends the feet land with a scuff on the turf (or a splash
## in a marsh).
func _show_dodge(peer_id: int, yaw: float, kind: String = "medium") -> void:
	var a: Dictionary = avatars[peer_id]
	a.swing_token = int(a.get("swing_token", 0)) + 1
	var anim := a.anim as AvatarAnimator
	anim.dodge(wrapf(yaw - float(a.yaw), -PI, PI), kind)
	hand_kit.swing_cut(peer_id)
	if peer_id == my_id:
		_swing_until = 0.0
	_whoosh(peer_id, false)
	var token := int(a.get("dodge_token", 0)) + 1
	a.dodge_token = token
	get_tree().create_timer(float(Dodge.kind_data(kind).dash)).timeout.connect(_dodge_land.bind(peer_id, token))


## A dodge's dash ended: the feet catch with a scuff (Footsteps.land), unless that dodge was
## taken back (a refused press) or another started since (its token moved on).
func _dodge_land(peer_id: int, token: int) -> void:
	if not avatars.has(peer_id) or int(avatars[peer_id].get("dodge_token", 0)) != token:
		return
	var ear: Vector3 = prediction.position if logged_in and prediction.has_position else camera.position
	footsteps.land(peer_id, avatars[peer_id].node, my_id, ear)


## s2c_dodge (v16): someone in view, maybe you, dodged; the move comes in the snapshots. Your
## own was shown on the press, so its answer only confirms it (Prediction.confirm_dash); one
## you didn't see coming (refused locally, then allowed) shows now. A refused dodge (seconds 0)
## takes your predicted dash back, eased, and says nothing: no words in a fight (owner
## direction 10). Winded or tired, the stamina bar flashes with the nope, as for a swing.
func _on_dodged(peer_id: int, yaw: float, seconds: float, reason: String) -> void:
	if peer_id == my_id:
		vitals_bar.release("dodge") # allowed: s2c_vitals (sent first) carried the cost; refused: it comes back
	if peer_id == my_id and (reason != "" or seconds <= 0.0):
		prediction.cancel_dash()
		if avatars.has(my_id): # the dash is taken back, so it never lands
			avatars[my_id].dodge_token = int(avatars[my_id].get("dodge_token", 0)) + 1
		if reason == "winded" or reason == "tired":
			vitals_bar.flash_stamina()
			sfx_nope.play()
		return
	if reason != "" or seconds <= 0.0 or not avatars.has(peer_id):
		return
	if peer_id == my_id and not prediction.dash.is_empty() and float(prediction.dash.answered) < 0.0:
		prediction.confirm_dash()
		return
	_show_dodge(peer_id, yaw, Dodge.kind_of_seconds(seconds)) # the dash's length says roll, dash or hop


## Right after your dodge goes: every walker in view whose raised grab on you closes within
## Dodge.CLOSE_CALL is watched, and when its hands close on air you hear and feel the close
## call (the server gives the stamina back the same moment).
func _watch_close_calls() -> void:
	var now := _now()
	for wid in zombai.ids():
		var kind := zombai.kind(int(wid))
		var left := close_call_left(zombai.state(int(wid)), zombai.windup(int(wid), now), kind,
			_flat_dist(prediction.position, zombai.position(int(wid), now)))
		if left > 0.0:
			get_tree().create_timer(left).timeout.connect(_close_call_check.bind(int(wid)))


## Seconds until a walker's grab closes, if a dodge pressed now reads it as a close call, else
## -1: it must be in its raised grab (`state` "grab", `windup` 0..1 through it, `kind`'s
## windup long), within reach of you plus a step (`dist` m), and Dodge.is_close_call. Pure.
static func close_call_left(state: String, windup: float, kind: String, dist: float) -> float:
	if state != "grab" or dist > Gloam.blow_reach(kind) + 0.6:
		return -1.0
	var left := (1.0 - clampf(windup, 0.0, 1.0)) * Gloam.windup_seconds(kind)
	return left if Dodge.is_close_call(left) else -1.0


## A watched grab's moment: if you are out of its reach, its hands slap shut on air.
func _close_call_check(wid: int) -> void:
	if not logged_in or not zombai.has(wid):
		return
	var now := _now()
	if _flat_dist(prediction.position, zombai.position(wid, now)) <= Gloam.blow_reach(zombai.kind(wid)):
		return
	hit_feel.close_call(now)
	zombai.mark_buried(wid, now) # a brute's fists go in the dirt: two haymakers floor it
	if sfx_close_call != null:
		sfx_close_call.play()


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## The block (protocol v18): right click held raises your guard, answered on the press
## (GuardInput); while you hold it and can't guard yet (your swing or dash still playing) it
## asks again until the arms come up. Not while a window, the chat or a placing ghost has the mouse.
func _update_guard() -> void:
	var free := not chat_edit.has_focus() and not window_open() and not placing and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var held := free and Input.is_action_pressed("block")
	var can := _now() >= _swing_until and not Dodge.is_dashing(prediction.dash, prediction.clock)
	match guard_input.update(held, can, _now()):
		"raise":
			_charge_at = -1.0
			net.play.c2s_block.rpc_id(1, true)
			_show_guard(my_id, true)
		"lower":
			net.play.c2s_block.rpc_id(1, false)
			_show_guard(my_id, false)


## s2c_block (v18): someone's guard went up or down, or a blow landed on it (blocked > 0).
## Yours follows GuardInput (the press already showed it); a blow on any guard in view is a
## dull knock on the forearms and the body rocks back. A parry (reason "parry", Combat 2) is a
## hard crack instead, and yours holds the frame and kicks the camera like a landed heavy blow
## while the walker reels (its stagger comes in s2c_gloam). A brute's slam crushing a guard
## (reason "crush") knocks it like any blow, kicks your own camera, and the guard comes down
## (s2c_block raised false follows). No words (owner direction 10).
func _on_block(peer_id: int, raised: bool, blocked: float, reason: String) -> void:
	if peer_id == my_id:
		guard_input.on_server(raised, _now())
		raised = guard_input.up
	_show_guard(peer_id, raised)
	if blocked <= 0.0 or not avatars.has(peer_id):
		return
	if reason == "parry":
		_guard_sound(peer_id, sfx_parry, "ParryCrack")
		(avatars[peer_id].anim as AvatarAnimator).parry() # the forearms shove the grab off
		if peer_id == my_id:
			_feel_blow("heavy")
		return
	(avatars[peer_id].anim as AvatarAnimator).block_hit()
	_guard_knock(peer_id)
	if reason == "crush" and peer_id == my_id:
		_feel_blow("heavy") # a brute's slam beat your guard down: the frame holds and the camera kicks


## The crouch (protocol v28, Crouch): C held drops you low at once (the body sinks, the walk
## slows to a creep, your steps go soft) and c2s_crouch(true) goes out; let go and you stand.
## Not while the chat or a window has the keys: opening one stands you up.
func _update_crouch() -> void:
	var held := not chat_edit.has_focus() and not window_open() and Input.is_action_pressed("crouch")
	match crouch_input.update(held, true, _now()):
		"raise":
			net.play.c2s_crouch.rpc_id(1, true)
			_show_crouch(my_id, true)
		"lower":
			net.play.c2s_crouch.rpc_id(1, false)
			_show_crouch(my_id, false)


## s2c_crouch (v28): someone crouched or stood up. Yours follows the key (the press already
## showed it); the server standing you up (a knock-down) takes it back until you press again.
func _on_crouch(peer_id: int, down: bool) -> void:
	if peer_id == my_id:
		crouch_input.on_server(down, _now())
		down = crouch_input.up
	_show_crouch(peer_id, down)


func _show_crouch(peer_id: int, down: bool) -> void:
	if down:
		crouched[peer_id] = true
	else:
		crouched.erase(peer_id)
	if avatars.has(peer_id):
		(avatars[peer_id].anim as AvatarAnimator).crouched = down


func _show_guard(peer_id: int, up: bool) -> void:
	if avatars.has(peer_id):
		(avatars[peer_id].anim as AvatarAnimator).block(up)


## A blow landing on a guard: yours flat, anyone else's from where they stand.
func _guard_knock(peer_id: int) -> void:
	_guard_sound(peer_id, sfx_guard, "GuardKnock")


## `own` for you, or a 3D copy of its sound on player `peer_id`'s body (a child named `node_name`).
func _guard_sound(peer_id: int, own: AudioStreamPlayer, node_name: String) -> void:
	if peer_id == my_id:
		own.play()
		return
	var node: Node3D = avatars[peer_id].node
	if node == null or not is_instance_valid(node):
		return
	var p := node.get_node_or_null(node_name) as AudioStreamPlayer3D
	if p == null:
		p = AudioStreamPlayer3D.new()
		p.name = node_name
		p.unit_size = 3.0
		p.max_distance = Footsteps.HEAR_RANGE
		p.volume_db = -6.0
		p.stream = own.stream
		node.add_child(p)
	p.play()


## The air moving as a blow comes through: yours flat, anyone else's from where they stand.
func _whoosh(peer_id: int, heavy: bool) -> void:
	if not avatars.has(peer_id):
		return
	var own := sfx_whoosh_heavy if heavy else sfx_whoosh_light
	if peer_id == my_id:
		own.play()
		return
	var node: Node3D = avatars[peer_id].node
	if node == null or not is_instance_valid(node):
		return
	var p := node.get_node_or_null("Whoosh") as AudioStreamPlayer3D
	if p == null:
		p = AudioStreamPlayer3D.new()
		p.name = "Whoosh"
		p.unit_size = 3.0
		p.max_distance = Footsteps.HEAR_RANGE
		p.volume_db = -6.0
		node.add_child(p)
	p.stream = own.stream
	p.play()


## s2c_swing_hits: yours always (even [] for a whiff), others' only on a hit. Every grazer
## struck flinches at once, a jolt of dust and a snort, before the next s2c_wildlife has it
## bolt; your own connecting blow lands with a dull smack.
func _on_swing_landed(peer_id: int, kind: String, creature_ids: Array) -> void:
	var now := _now()
	# Your own blow holds the grazer for the same hit-stop as your swing (HitFeel), as it does
	# a walker, so both ends of the blow catch together; someone else's lands at once.
	var hold := HitFeel.stop_seconds(kind) if peer_id == my_id else 0.0
	for id in creature_ids:
		if herd.has(int(id)):
			grazers.bolt(int(id), herd, now, true, hold)
	if not creature_ids.is_empty() and herd.has(int(creature_ids[0])) and Weapons.ranged(hand_kit.weapon_of(peer_id)):
		_cut_arrow(peer_id, herd.position(int(creature_ids[0]), now))
	if peer_id == my_id and not creature_ids.is_empty():
		_play_hit(Sfx.HIT_GRAZER)
		_feel_blow(kind)
	elif peer_id != my_id and not creature_ids.is_empty():
		_play_hit_at(peer_id, Sfx.HIT_GRAZER)


## Your blow's smack, per weapon in hand and per target (Sfx.hit): built once per pair, then
## swapped onto sfx_thwack, so a club on a walker and a spear in a deer each sound their own.
var _hit_streams := {}


var hits_heard_from_others := 0 ## others' landed blows played on their bodies (tests, bot test)
const FINISH_PITCH := 0.78 ## your smack on a walker that's down, or ambushed: deeper (Gloam.GROUND_HEAVY, AMBUSH)
var ambushes_seen := 0 ## blows on walkers that hadn't seen anyone (tests)


## Someone else's blow landed (s2c_gloam_hits, s2c_swing_hits): the same smack per weapon and
## target as yours (HitSound), from where they stand, so a friend's maul across the camp sounds
## like a maul. Their weapon is the one their last s2c_swing named (HandKit.weapon_of).
func _play_hit_at(peer_id: int, target: String, pitch: float = 1.0) -> void:
	if not avatars.has(peer_id):
		return
	var node: Node3D = avatars[peer_id].node
	if node == null or not is_instance_valid(node):
		return
	var key := HitSound.key(hand_kit.weapon_of(peer_id), target)
	if not _hit_streams.has(key):
		_hit_streams[key] = HitSound.stream(key)
	var p := node.get_node_or_null("HitSmack") as AudioStreamPlayer3D
	if p == null:
		p = AudioStreamPlayer3D.new()
		p.name = "HitSmack"
		p.unit_size = 3.0
		p.max_distance = Footsteps.HEAR_RANGE
		p.volume_db = -3.0
		p.position = Vector3(0.0, 1.2, 0.6) # out at the end of their arm, where the blow lands
		node.add_child(p)
	p.stream = _hit_streams[key]
	p.pitch_scale = pitch
	if p.is_inside_tree():
		p.play()
	hits_heard_from_others += 1


func _play_hit(target: String, pitch: float = 1.0) -> void:
	var key := HitSound.key(SwingPrediction.weapon_for(gather_prompt.pack, hands), target)
	if not _hit_streams.has(key):
		_hit_streams[key] = HitSound.stream(key)
	sfx_thwack.stream = _hit_streams[key]
	sfx_thwack.pitch_scale = pitch
	sfx_thwack.play()


## Your blow connected: the swing holds a hair at the impact and the camera dips and settles
## (HitFeel). Motion only, no words (owner direction 10).
func _feel_blow(kind: String) -> void:
	var stop := hit_feel.blow_landed(kind, _now())
	if avatars.has(my_id):
		(avatars[my_id].anim as AvatarAnimator).hit_stop(stop)


## The red edge follows HitFeel: in at once when a blow lands on you, gone in half a second.
func _step_hurt_edge() -> void:
	if hurt_edge == null:
		return
	var a := hit_feel.edge(_now())
	hurt_edge.visible = a > 0.0
	if hurt_edge.visible:
		(hurt_edge.material as ShaderMaterial).set_shader_parameter("strength", a)


## s2c_attack_refused: "busy" is dropped quietly (a mashed button); being winded or tired
## reddens the stamina bar with the nope, so the "no" points at the bar (no words mid-fight,
## owner, 2026-11-25).
func _on_attack_refused(_kind: String, reason: String) -> void:
	vitals_bar.release() # a refused swing costs nothing: the points held on the press come back
	_face_swing_until = -INF # no swing: nothing to face
	_swing_lock = {}
	if swing_prediction.on_refused(_now()) and avatars.has(my_id):
		# The swing shown on the press is taken back: the arms ease out of it, no blow sounds.
		avatars[my_id].swing_token = int(avatars[my_id].get("swing_token", 0)) + 1
		(avatars[my_id].anim as AvatarAnimator).cancel_swing()
		hand_kit.swing_cut(my_id)
		_swing_until = 0.0
	if reason == "winded" or reason == "tired":
		vitals_bar.flash_stamina()
		sfx_nope.play()
	elif reason == "arrows":
		sfx_nope.play() # no words mid-fight (owner direction): the empty quiver is the nope
