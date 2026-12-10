extends TestCase
## Fighting pays into crafting (gameplay backlog, basics 2, 2026-11-30): a walker you put down
## sometimes leaves a scrap of cloth (always the first in a login, never more than a short run
## without), cloth is also woven from plant fibre at a bench, and a cloth bandage heals twice
## a fibre one. H picks the cloth one only when you're hurt by more than a fibre one heals.

const ServerScript := preload("res://server/server.gd")
const DT := 0.05


## A spot on dry ground well outside the meadow (as in test_gameplay_gloam.gd).
func _field() -> Vector3:
	for r in range(60, 200, 5):
		for a in 16:
			var ang := TAU * a / 16.0
			var x := cos(ang) * r
			var z := sin(ang) * r
			if Gloam.good_ground(x, z) and Gloam.good_ground(x + 12, z) and Gloam.good_ground(x - 12, z):
				return Vector3(x, Terrain.height(x, z), z)
	return Vector3(80, 0, 0)


func _server(at: Vector3, inv: Dictionary = {}) -> Node:
	var srv: Node = ServerScript.new()
	srv.test_now = 100.0
	srv.dev_commands = true
	srv.loot_rng.seed = 7
	var ch := CharacterData.normalize({"name": "Weaver", "inventory": inv})
	ch.x = at.x
	ch.y = at.y
	ch.z = at.z
	srv.sessions[1] = {"logged_in": true, "character": ch, "move": Vector2.ZERO, "yaw": 0.0, "seq": -1,
		"last_chat": -1000.0, "last_command": -1000.0, "last_too_fast": -1000.0, "last_gather": -1000.0,
		"channel": {}, "login_attempts": 0, "inv_dirty": false}
	return srv


func _sent(srv: Node, id: int, method: String) -> Array:
	var out: Array = []
	for m in srv.test_outbox:
		if m[0] == id and m[1] == method:
			out.append(m[2])
	return out


func test_the_first_walker_always_pays_and_bad_luck_stays_short() -> void:
	check(Gloam.drops_cloth(0, 0, 0.99), "the first walker in a login always leaves cloth")
	check(Gloam.drops_cloth(3, 0, 0.0), "a low roll leaves cloth")
	check(not Gloam.drops_cloth(3, 0, 0.99), "a high roll leaves nothing")
	check(Gloam.drops_cloth(5, Gloam.CLOTH_PITY - 1, 0.99), "never more than CLOTH_PITY in a row without")
	check(Gloam.CLOTH_CHANCE > 0.2 and Gloam.CLOTH_CHANCE < 0.7, "sometimes, not always")
	# Over many put-downs the share lands near the chance, a little above it (the pity).
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var dry := 0
	var got := 0
	for i in range(1, 1001):
		if Gloam.drops_cloth(i, dry, rng.randf()):
			got += 1
			dry = 0
		else:
			dry += 1
	check(got > 380 and got < 560, "about half the walkers pay (%d of 1000)" % got)


func test_cloth_and_the_cloth_bandage_are_real_items_and_recipes() -> void:
	for id in [Gloam.CLOTH_ITEM, Vitals.CLOTH_BANDAGE_ITEM]:
		check(Inventory.ITEMS.has(id) and Inventory.ITEM_ORDER.has(id), "%s is an item" % id)
		check(Crafting.RECIPE_ORDER.has(id), "%s is in the craft list" % id)
		check(ItemIcons.has_icon(id), "%s has its own icon" % id)
	var far := Vector3(500.0, 0.0, 500.0)
	check_eq(Crafting.check({"plant_fibre": 5}, "cloth", far), "bench", "weaving takes a bench")
	var at_bench := Vector3(Crafting.workbench_xz().x, 0.0, Crafting.workbench_xz().y)
	check_eq(Crafting.check({"plant_fibre": 5}, "cloth", at_bench), "", "five fibre at the bench")
	check_eq(Crafting.check({"cloth": 1, "plant_fibre": 1}, "cloth_bandage", far), "", "bound anywhere")
	check(Crafting.check({"plant_fibre": 1}, "cloth_bandage", far) != "", "needs the cloth")
	check_eq(Crafting.parse_recipe("weave"), "cloth")
	check_eq(Crafting.parse_recipe("cloth bandage"), "cloth_bandage")
	# Weighed against the fibre bandage: the same health per fibre the slow way, double per press.
	var fibre_per_hp := 3.0 / Vitals.BANDAGE_HEAL
	var cloth_per_hp := (5.0 + 1.0) / Vitals.CLOTH_BANDAGE_HEAL
	check(absf(cloth_per_hp - fibre_per_hp) < 0.01, "the bench route costs what fibre bandages do (%.3f vs %.3f)" % [cloth_per_hp, fibre_per_hp])
	check_eq(Vitals.CLOTH_BANDAGE_HEAL, Vitals.BANDAGE_HEAL * 2.0, "twice the healing")


func test_h_picks_the_right_bandage() -> void:
	var v := Vitals.full()
	v.hp = 80.0
	check_eq(Vitals.pick_bandage(v, true, true), Vitals.BANDAGE_ITEM, "a scratch never eats the good one")
	check_eq(Vitals.pick_bandage(v, false, true), Vitals.CLOTH_BANDAGE_ITEM, "the good one when it is all you have")
	v.hp = 40.0
	check_eq(Vitals.pick_bandage(v, true, true), Vitals.CLOTH_BANDAGE_ITEM, "badly hurt: the cloth one")
	check_eq(Vitals.pick_bandage(v, true, false), Vitals.BANDAGE_ITEM)
	check_eq(Vitals.pick_bandage(v, false, false), "")


func test_a_cloth_bandage_heals_twice_as_much_on_the_server() -> void:
	var srv := _server(Vector3(60.0, Terrain.height(60.0, 60.0), 60.0), {"bandage": 1, "cloth_bandage": 1})
	srv.hurt(1, 80.0)
	var r: Dictionary = srv.place_request(1, "bandage")
	check(r.ok, "H goes on")
	check_eq(str(r.text), Vitals.bandage_text("cloth"), "it says clean cloth")
	check_eq(Inventory.count(srv.sessions[1].character.inventory, "cloth_bandage"), 0, "the cloth one was used")
	check_eq(Inventory.count(srv.sessions[1].character.inventory, "bandage"), 1, "the fibre one is kept")
	for i in int((Vitals.BANDAGE_SECONDS + 0.5) / DT):
		srv.test_now += DT
		Vitals.tick(srv.vitals_of(1), DT, srv.test_now)
	check_near(float(srv.vitals_of(1).hp), 20.0 + Vitals.CLOTH_BANDAGE_HEAL, 0.5, "healed 70")
	# Named outright, it goes on even for a scratch.
	srv.vitals_of(1).hp = 95.0
	srv.give_item(1, "cloth_bandage", 1)
	check(srv.place_request(1, "cloth_bandage").ok, "c2s_place(\"cloth_bandage\") uses that one")
	check_eq(Inventory.count(srv.sessions[1].character.inventory, "cloth_bandage"), 0)
	check_eq(str(srv.place_request(1, "cloth_bandage").reason), "no_item", "none left")
	srv.free()


func test_putting_a_walker_down_leaves_cloth_in_your_pack() -> void:
	var at := _field()
	var srv := _server(at)
	for n in 6:
		srv._on_chat(1, "/gloam")
		srv.sessions[1].last_command = -1000.0
		srv.test_now += GameConfig.CHAT_COOLDOWN + 0.1
		check_eq(Gloam.count(srv.gloam), 1, "a walker stands")
		var w: Dictionary = srv.gloam.walkers[0]
		w.hp = 0.5 # one blow from down
		var yaw := atan2(w.pos.x - at.x, w.pos.z - at.z)
		srv.sessions[1].swing = {}
		srv.vitals_of(1).stamina = 100.0
		w.pos = at + Vector3(sin(yaw), 0.0, cos(yaw)) * 1.2
		check(srv.attack_request(1, "light", yaw).ok, "swing goes")
		srv.test_now += Weapons.swing_seconds(Weapons.FISTS, "light") + 0.01
		srv._tick_swings(srv.test_now)
		check_eq(Gloam.count(srv.gloam), 0, "down")
		if n == 0:
			check_eq(Inventory.count(srv.sessions[1].character.inventory, "cloth"), 1, "the first one always leaves cloth")
			check_eq(_sent(srv, 1, "s2c_gather_result"), [["cloth", 1]], "with the haul toast")
	var cloth := Inventory.count(srv.sessions[1].character.inventory, "cloth")
	check(cloth >= 2 and cloth <= 6, "six walkers, at least two scraps (%d)" % cloth)
	check_eq(int(srv.sessions[1].gloam_downs), 6)
	check_eq(_sent(srv, 1, "s2c_gather_result").size(), cloth, "one toast per scrap")
	srv.free()


func test_with_a_full_pack_the_cloth_falls_where_the_walker_went_down() -> void:
	var at := _field()
	var srv := _server(at)
	for item in ["stone", "pine_wood", "plant_fibre", "ash_wood", "flint"]:
		while srv.give_item(1, item, 10) > 0:
			pass
	var ch: Dictionary = srv.sessions[1].character
	check_eq(PackGrid.room_for(ch.inventory, ch.get("pack", []), "cloth"), 0, "no room for a scrap of cloth")
	srv._on_chat(1, "/gloam")
	var w: Dictionary = srv.gloam.walkers[0]
	w.hp = 0.5
	var yaw := atan2(w.pos.x - at.x, w.pos.z - at.z)
	w.pos = at + Vector3(sin(yaw), 0.0, cos(yaw)) * 1.2
	var fell := Vector3(w.pos)
	srv.vitals_of(1).stamina = 100.0
	check(srv.attack_request(1, "light", yaw).ok, "swing goes")
	srv.test_now += Weapons.swing_seconds(Weapons.FISTS, "light") + 0.01
	srv._tick_swings(srv.test_now)
	check_eq(Gloam.count(srv.gloam), 0, "down")
	check_eq(Inventory.count(ch.inventory, "cloth"), 0, "nothing went in the full pack")
	check_eq(_sent(srv, 1, "s2c_gather_result"), [], "no haul toast")
	var lying := GroundDrops.list(srv.drops).filter(func(d): return str(d.item) == "cloth")
	check_eq(lying.size(), 1, "the cloth lies on the ground")
	if lying.size() == 1:
		var p: Vector3 = lying[0].pos
		check(Vector2(p.x - fell.x, p.z - fell.z).length() < 0.5, "where the walker went down")
	srv.free()
