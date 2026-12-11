extends TestCase
## The Zombai on screen (protocol v10): ZombaiView's smoothing, windup timing, blows and
## bodies; ZombaiBody's drained look and poses; ZombaiFigures' pose choice; their sounds.


func _wire(list: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for e in list:
		out.append_array(PackedFloat32Array([float(e[0]), float(e[1]), float(e[2]), float(e[3]),
			float(Gloam.STATES.find(str(e[4]))), float(e[5]) if e.size() > 5 else 0.0,
			float(Gloam.KIND_ORDER.find(str(e[6]))) if e.size() > 6 else 0.0]))
	return out


func test_first_sighting_is_placed_on_the_ground() -> void:
	var v := ZombaiView.new()
	var ev := v.feed(_wire([[4, 60.0, 12.0, 0.3, "wander"]]), 1.0)
	check_eq(ev.size(), 1)
	check_eq(str(ev[0].event), "appear")
	var p := v.position(4, 1.0)
	check_near(p.x, 60.0, 0.001, "placed at once")
	check_near(p.y, Terrain.height(60.0, 12.0), 0.001, "on the ground")
	check_near(v.facing(4, 1.0), 0.3, 0.001)
	check_eq(v.state(4), "wander")


func test_updates_blend_without_jumping() -> void:
	var v := ZombaiView.new()
	v.feed(_wire([[1, 0.0, 0.0, 0.0, "hunt"]]), 0.0)
	v.feed(_wire([[1, 1.0, 0.0, 0.0, "hunt"]]), 1.0)
	check_near(v.position(1, 1.0).x, 0.0, 0.001, "starts where it was drawn")
	check_near(v.position(1, 1.0 + ZombaiView.BLEND).x, 1.0, 0.001, "lands on the server's spot")
	v.feed(_wire([[1, 30.0, 0.0, 0.0, "hunt"]]), 2.0)
	check_near(v.position(1, 2.0).x, 30.0, 0.001, "a jump past SNAP_DIST is placed, not slid")


func test_raised_arms_are_an_event_and_timed_to_the_server() -> void:
	var v := ZombaiView.new()
	v.feed(_wire([[2, 0.0, 0.0, 0.0, "hunt"]]), 0.0)
	var ev := v.feed(_wire([[2, 0.0, 0.0, 0.0, "grab", Gloam.GRAB_WINDUP * 0.75]]), 0.2)
	check(ev.any(func(e): return str(e.event) == "windup"), "arms up is a moment: %s" % [ev])
	check_eq(v.windups, 1)
	check_near(v.windup(2, 0.2), 0.25, 0.001, "a quarter through the windup, from windup_left")
	check_near(v.windup(2, 0.2 + Gloam.GRAB_WINDUP * 0.75), 1.0, 0.001, "closes when the server's grab does")
	check_near(v.windup(2, 5.0), 1.0, 0.001, "never past 1")
	ev = v.feed(_wire([[2, 0.0, 0.0, 0.0, "grab", Gloam.GRAB_WINDUP * 0.5]]), 0.4)
	check(not ev.any(func(e): return str(e.event) == "windup"), "the same windup isn't a second moment")
	v.feed(_wire([[2, 0.0, 0.0, 0.0, "recover"]]), 0.6)
	check_near(v.windup(2, 0.6), 0.0, 0.001, "no windup once it's recovering")


func test_turning_on_you_is_a_groan_moment() -> void:
	var v := ZombaiView.new()
	v.feed(_wire([[3, 0.0, 0.0, 0.0, "wander"]]), 0.0)
	var ev := v.feed(_wire([[3, 0.0, 0.0, 0.0, "hunt"]]), 0.2)
	check(ev.any(func(e): return str(e.event) == "hunt"), "it saw you")
	v.feed(_wire([[3, 0.0, 0.0, 0.0, "stagger"]]), 0.4)
	ev = v.feed(_wire([[3, 0.0, 0.0, 0.0, "hunt"]]), 0.6)
	check(not ev.any(func(e): return str(e.event) == "hunt"), "back on its feet after a stagger isn't a new sighting")


func test_blows_flinch_stagger_and_put_down() -> void:
	var v := ZombaiView.new()
	v.feed(_wire([[5, 10.0, 0.0, 1.0, "hunt"], [6, 12.0, 0.0, 0.0, "hunt"]]), 0.0)
	var ev := v.struck("light", [5], [], 1.0)
	check_eq(str(ev[0].event), "struck")
	check_near(v.since_flinch(5, 1.1), 0.1, 0.001, "it jerks")
	check_eq(v.state(5), "stagger", "a light blow hitches it a step back (Gloam.JAB_HITCH)")
	check(not v.follows_through(5, 1.5), "a hitch is not a reel: no follow-through off it")
	v.struck("heavy", [6], [], 1.0)
	check_eq(v.state(6), "stagger", "a heavy blow staggers at once, before the next update")
	# Arms raised: the blow doesn't say whether it was a weapon (Gloam.BREAK_POISE), so the
	# view only jerks it and waits for the server.
	var raised := ZombaiView.new()
	raised.feed(_wire([[7, 14.0, 0.0, 0.0, "grab", 0.6]]), 1.0)
	raised.struck("heavy", [7], [], 1.1)
	check_eq(raised.state(7), "grab", "a raised grab isn't predicted broken")
	check_near(raised.since_flinch(7, 1.2), 0.1, 0.001, "but it jerks")
	raised.feed(_wire([[7, 14.0, 0.0, 0.0, "stagger"]]), 1.3)
	raised.feed(_wire([[7, 14.0, 0.0, 0.0, "grab", 0.8]]), 1.4)
	check_eq(raised.state(7), "grab", "a late update never hides a raised grab under a stagger")
	ev = v.struck("heavy", [5], [5], 2.0)
	check_eq(str(ev[0].event), "down")
	check(not v.has(5) and v.bodies() == [5], "it's a body now")
	check_eq(v.state(5), "down")
	check_near(v.facing(5, 3.0), 1.0, 0.001, "lies facing the way it fell")
	# It's gone from the server; the next update must not make the body "leave".
	ev = v.feed(_wire([[6, 12.0, 0.0, 0.0, "hunt"]]), 2.2)
	check(v.bodies() == [5], "the body stays")
	check(not ev.any(func(e): return int(e.id) == 5), "no leave for a body")
	# A late packet that still has it doesn't stand it back up.
	v.feed(_wire([[5, 10.0, 0.0, 1.0, "hunt"], [6, 12.0, 0.0, 0.0, "hunt"]]), 2.3)
	check(not v.has(5), "a late packet doesn't raise the dead")
	check_near(v.sink(5, 2.0 + ZombaiView.LIE_SECONDS), 0.0, 0.001, "lies still first")
	check(v.sink(5, 2.0 + ZombaiView.LIE_SECONDS + ZombaiView.SINK_SECONDS * 0.9) > 0.3, "then sinks")
	check_eq(v.expire(2.0 + ZombaiView.LIE_SECONDS), [])
	check_eq(v.expire(2.0 + ZombaiView.LIE_SECONDS + ZombaiView.SINK_SECONDS), [5])
	check(v.bodies().is_empty(), "and is gone")
	check_eq(v.downs, 1)


func test_empty_update_means_they_left_view() -> void:
	var v := ZombaiView.new()
	v.feed(_wire([[1, 0.0, 0.0, 0.0, "wander"], [2, 5.0, 0.0, 0.0, "wander"]]), 0.0)
	var ev := v.feed(PackedFloat32Array(), 0.2)
	check_eq(ev.size(), 2)
	check(v.ids().is_empty(), "both gone")
	v.feed(_wire([[1, 0.0, 0.0, 0.0, "wander"]]), 0.4)
	v.clear()
	check(v.ids().is_empty() and v.bodies().is_empty(), "clear forgets everything")


func test_body_is_a_drained_traveller_without_a_pack() -> void:
	for variant in ZombaiBody.VARIANTS:
		var parts := ZombaiBody.parts(variant)
		var src := AvatarBuilder.parts(90210 + variant * 7919)
		check_eq(parts.size(), src.size() - 2, "pack and bedroll gone (variant %d)" % variant)
		for p in parts:
			check(not (p.limb == "" and (p.pos as Vector3).z < AvatarSkeleton.BACK_FROM), "nothing on its back")
			var c: Color = p.color
			check(c.s < 0.4, "drained, never vivid: %s" % [c])
		var head: Color = parts[1].color
		check(head.b >= head.r, "ash-cold flesh, not warm skin: %s" % [head])
		check(head.g <= head.b + 0.02, "grey, never zombie green: %s" % [head])


func test_poses_read_at_a_glance() -> void:
	var walk := ZombaiBody.shamble(0.25, 1.8, 3.0)
	check((walk.Spine as Vector3).x + (walk.Chest as Vector3).x > 0.2, "hunched over")
	check(absf((walk.Head as Vector3).z) > 0.15, "head lolled to one side")
	var arms_up := ZombaiBody.grab(1.0)
	for s in ["Left", "Right"]:
		check((arms_up[s + "UpperArm"] as Vector3).x < -1.3, "both arms reach straight out at the end of the windup")
	var start := ZombaiBody.grab(0.0)
	check((start.LeftUpperArm as Vector3).x > -0.6, "arms still low as the windup starts")
	check((arms_up.root_pos as Vector3).z > 0.15, "the lunge")
	var rocked := ZombaiBody.stagger(0.12)
	check((rocked.Spine as Vector3).x < 0.0, "a heavy blow rocks it back")
	var down := ZombaiBody.fall(ZombaiBody.FALL + 3.0)
	check((down.root_pos as Vector3).y < -0.6, "put down, it lies on the ground")
	check_eq(down, ZombaiBody.fall(ZombaiBody.FALL + 6.0), "and lies still: no breathing")


func test_figures_pick_the_pose_for_the_state() -> void:
	var grab := ZombaiFigures.pose_for("grab", 0.0, 0.0, 1.0, 1.0, INF, INF, 0.0, 1.0)
	check((grab.LeftUpperArm as Vector3).x < -1.3, "grab: arms up")
	var hit := ZombaiFigures.pose_for("hunt", 0.0, 1.8, 1.0, 0.0, INF, 0.0, 0.0, 1.0)
	var calm := ZombaiFigures.pose_for("hunt", 0.0, 1.8, 1.0, 0.0, INF, INF, 0.0, 1.0)
	check((hit.Spine as Vector3).x < (calm.Spine as Vector3).x - 0.2, "a struck walker jerks back")
	var down := ZombaiFigures.pose_for("down", 0.0, 0.0, 1.0, 0.0, INF, INF, 5.0, 1.0)
	check((down.root_pos as Vector3).y < -0.6, "down: lying")
	check_eq(ZombaiBody.variant_of(7), ZombaiBody.variant_of(7), "a walker keeps its body")
	check(ZombaiBody.size_of(3) > 0.9 and ZombaiBody.size_of(3) < 1.05, "real proportions, a little variety")


func test_their_sounds_are_generated_and_audible() -> void:
	for i in Sfx.GROAN_VARIANTS:
		var g := Sfx.groan(i)
		check(g.data.size() > Sfx.RATE, "a groan lasts about a second")
		check(_peak(g) > 0.1, "and can be heard")
	var r := Sfx.rasp()
	check_near(float(r.data.size()) / 2.0 / Sfx.RATE, Sfx.RASP_LENGTH, 0.01)
	check(_peak(r) > 0.1, "the rasp can be heard")
	check(Sfx.RASP_LENGTH < Gloam.GRAB_WINDUP, "the rasp is over before the grab closes")


func _peak(w: AudioStreamWAV) -> float:
	var top := 0
	for i in range(0, w.data.size(), 2):
		var s := w.data[i] | (w.data[i + 1] << 8)
		if s >= 32768:
			s -= 65536
		top = maxi(top, absi(s))
	return float(top) / 32767.0


## --- the sprinter on screen (Combat 5, protocol v21) ---

func test_the_view_knows_a_sprinter_and_times_its_short_swipe() -> void:
	var v := ZombaiView.new()
	v.feed(_wire([[9, 0.0, 0.0, 0.0, "hunt", 0.0, "sprinter"], [10, 5.0, 0.0, 0.0, "hunt"]]), 0.0)
	check_eq(v.kind(9), "sprinter")
	check_eq(v.kind(10), "walker")
	var left := Gloam.windup_seconds("sprinter")
	v.feed(_wire([[9, 0.0, 0.0, 0.0, "grab", left, "sprinter"]]), 0.1)
	check_near(v.windup(9, 0.1 + left * 0.5), 0.5, 0.001, "half through its own 0.45 s windup")
	check_near(v.windup(9, 0.1 + left), 1.0, 0.001, "the arm lands when the server's swipe does")


func test_the_sprinter_lopes_hunched_with_long_loose_arms() -> void:
	var lope := ZombaiFigures.pose_for("hunt", 0.25, 4.5, 1.0, 0.0, INF, INF, 0.0, 1.0, "sprinter")
	var shamble := ZombaiFigures.pose_for("hunt", 0.25, 4.5, 1.0, 0.0, INF, INF, 0.0, 1.0)
	var bow := (lope.Spine as Vector3).x + (lope.Chest as Vector3).x
	check_near(bow, SprinterBody.HUNCH, 0.05, "its back bowed about SprinterBody.HUNCH")
	check(bow > (shamble.Spine as Vector3).x + (shamble.Chest as Vector3).x + 0.2, "lower than a walker's hunch")
	check((lope.Head as Vector3).x < -0.25, "head up, eyes on you")
	check(absf((lope.LeftUpperArm as Vector3).x - (lope.RightUpperArm as Vector3).x) > 0.4, "its arms swing with the lope")
	check((lope.LeftLowerArm as Vector3).x > -1.0, "loose elbows, never pumping fists")
	var other := ZombaiFigures.pose_for("hunt", 0.75, 4.5, 1.0, 0.0, INF, INF, 0.0, 1.0, "sprinter")
	check((lope.LeftUpperLeg as Vector3).x * (other.LeftUpperLeg as Vector3).x < 0.0, "the legs stride, half a cycle apart")
	var still := ZombaiFigures.pose_for("wander", 0.0, 0.0, 2.0, 0.0, INF, INF, 0.0, 1.0, "sprinter")
	check_eq(still, SprinterBody.stance(2.0, 1.0), "standing, it is its hunched stance")


func test_the_sprinters_feet_hold_the_ground() -> void:
	# A longer leg covers more ground a stride: fewer strides a metre than the traveller's run.
	for s in [2.0, 3.5, 5.0]:
		var spm := SprinterBody.strides_per_metre(s)
		check_near(spm * SprinterBody.LEG_STRETCH, AvatarClips.cadence(s) / s, 0.0001, "at %.1f m/s" % s)
		check(spm < ZombaiBody.strides_per_metre(s), "longer strides than a walker's drag at %.1f m/s" % s)


func test_the_swipe_tell_reads_then_rakes_through() -> void:
	var sd := 1.0 # the left arm swipes
	var start := ZombaiFigures.pose_for("grab", 0.0, 0.0, 1.0, 0.0, INF, INF, 0.0, sd, "sprinter")
	var cocked := ZombaiFigures.pose_for("grab", 0.0, 0.0, 1.0, SprinterBody.SWIPE_COCK, INF, INF, 0.0, sd, "sprinter")
	var landed := ZombaiFigures.pose_for("grab", 0.0, 0.0, 1.0, 1.0, INF, INF, 0.0, sd, "sprinter")
	check((cocked.LeftUpperArm as Vector3).x < -2.0, "cocked: the arm high, the tell")
	check((cocked.LeftUpperArm as Vector3).x < (start.LeftUpperArm as Vector3).x - 1.5, "a big, readable change")
	check((cocked.RightUpperArm as Vector3).x > -1.0, "one arm only: not the walker's two-handed grab")
	check((landed.LeftUpperArm as Vector3).x > -1.0, "landed: raked down and through")
	check((landed.LeftUpperArm as Vector3).z < 0.0, "across the body")
	check((landed.root_pos as Vector3).z > 0.25, "it lunges in with the blow")
	var recover := ZombaiFigures.pose_for("recover", 0.0, 0.0, 1.0, 0.0, INF, INF, 0.0, sd, "sprinter")
	check_eq(recover, landed, "it holds the follow-through while it recovers")
	var walker := ZombaiFigures.pose_for("grab", 0.0, 0.0, 1.0, 1.0, INF, INF, 0.0, sd)
	check((walker.RightUpperArm as Vector3).x < -1.3, "a walker still reaches with both arms")
	var right := ZombaiFigures.pose_for("grab", 0.0, 0.0, 1.0, SprinterBody.SWIPE_COCK, INF, INF, 0.0, -1.0, "sprinter")
	check((right.RightUpperArm as Vector3).x < -2.0, "the other side swipes with the other arm")


func test_a_sprinter_is_drawn_on_its_own_body_and_heard_further() -> void:
	expect_error("Parameter \"m\" is null") # meshes on the headless dummy renderer
	var figs := ZombaiFigures.new()
	figs.setup()
	var v := ZombaiView.new()
	v.feed(_wire([[9, 0.0, 0.0, 0.0, "hunt", 0.0, "sprinter"], [10, 5.0, 0.0, 0.0, "hunt"]]), 0.0)
	figs.sync(v, 0.0, 0.016)
	check_eq(figs.live_nodes(), 2)
	var spr: Node3D = figs.get_node("Walker9")
	var wal: Node3D = figs.get_node("Walker10")
	var sk_s: Skeleton3D = spr.get_node("Skeleton")
	var sk_w: Skeleton3D = wal.get_node("Skeleton")
	var arm_s := sk_s.get_bone_rest(sk_s.find_bone("LeftLowerArm")).origin.length()
	var arm_w := sk_w.get_bone_rest(sk_w.find_bone("LeftLowerArm")).origin.length()
	check_near(arm_s / arm_w, SprinterBody.ARM_STRETCH, 0.001, "the sprinter wears its stretched skeleton")
	check(spr.scale.is_equal_approx(Vector3.ONE * spr.scale.x), "and is never scaled unevenly")
	var voice_s: AudioStreamPlayer3D = spr.get_node("Voice")
	var voice_w: AudioStreamPlayer3D = wal.get_node("Voice")
	check(voice_s.max_distance > voice_w.max_distance + 15.0, "you hear a sprinter from further off")
	check(ZombaiFigures._next_groan(9, "hunt", 0.0, "sprinter") < ZombaiFigures._next_groan(9, "hunt", 0.0), "and more often")
	figs.clear()
	figs.free()


func test_the_sprinters_keen_is_generated_and_higher_than_a_groan() -> void:
	for i in Sfx.KEEN_VARIANTS:
		var k := Sfx.keen(i)
		check_near(float(k.data.size()) / 2.0 / Sfx.RATE, Sfx.KEEN_LENGTH, 0.01)
		check(_peak(k) > 0.1, "the keen can be heard")
		check(_peak(k) < 0.9, "and isn't a roar")
	check(Sfx.RASP_LENGTH / ZombaiFigures.SPRINTER_RASP_PITCH < Gloam.windup_seconds("sprinter"),
		"its quicker rasp is over before the swipe lands")


## --- the clumsy dead (2026-12-07) ---

func test_the_view_times_a_trip_to_the_server() -> void:
	var v := ZombaiView.new()
	v.feed(_wire([[3, 0.0, 0.0, 0.0, "hunt"]]), 0.0)
	var ev := v.feed(_wire([[3, 0.2, 0.0, 0.0, "trip", Gloam.TRIP_SECONDS - 0.3]]), 1.0)
	check(ev.any(func(e): return str(e.event) == "trip"), "its feet going is a moment")
	check_near(v.since_trip(3, 1.0), 0.3, 0.001, "begun when the server says, not when we heard")
	v.feed(_wire([[3, 0.2, 0.0, 0.0, "trip", Gloam.TRIP_SECONDS - 0.5]]), 1.2)
	check_near(v.since_trip(3, 1.2), 0.5, 0.001, "and it doesn't restart on every update")
	v.struck("heavy", [3], [], 1.3)
	check_eq(v.state(3), "trip", "a heavy blow on the ground isn't drawn as a stagger")
	v.feed(_wire([[3, 0.2, 0.0, 0.0, "trip", Gloam.TRIP_SECONDS - Gloam.TRIP_FALL - 0.2]]), 1.4)
	v.struck("heavy", [3], [3], 1.5)
	check(v.fell_prone(3), "put down on the ground, it stays face down")
	check_eq(v.since_trip(3, 1.5), INF)


func test_the_trip_goes_over_face_first_and_gets_up() -> void:
	var stand := ZombaiFigures.pose_for("trip", 0.0, 0.0, 1.0, 0.0, INF, INF, 0.0, 1.0, "walker", 0.0)
	var lying := ZombaiFigures.pose_for("trip", 0.0, 0.0, 1.0, 0.0, INF, INF, 0.0, 1.0, "walker", Gloam.TRIP_FALL + 0.5)
	var up := ZombaiFigures.pose_for("trip", 0.0, 0.0, 1.0, 0.0, INF, INF, 0.0, 1.0, "walker", Gloam.TRIP_SECONDS)
	check((stand.root_pos as Vector3).y > -0.15, "it starts on its feet")
	check((lying.root_pos as Vector3).y < -0.7, "on the ground")
	check((lying.Hips as Vector3).x > 1.2, "face down, not on its back")
	check((lying.root_pos as Vector3).z > 0.2, "forward of where it tripped")
	check(absf((up.root_pos as Vector3).y - (ZombaiBody.shamble(0.0, 0.0, 0.0, 1.0).root_pos as Vector3).y) < 0.01, "back up into its hunch")
	var lurch := ZombaiFigures.pose_for("stumble", 0.0, 0.0, 1.0, 0.0, INF, INF, 0.0, 1.0, "walker", 0.2)
	check((lurch.Hips as Vector3).x > 0.3, "a stumble lurches forward")
	check((lurch.root_pos as Vector3).y > -0.3, "but stays on its feet")
	var prone_body := ZombaiFigures.pose_for("down", 0.0, 0.0, 1.0, 0.0, INF, INF, 5.0, 1.0, "walker", INF, true)
	check((prone_body.Hips as Vector3).x > 1.2, "a body put down after a trip lies face down")


func test_your_blow_holds_the_walker_in_the_hit_stop() -> void:
	var v := ZombaiView.new()
	v.feed(_wire([[5, 10.0, 0.0, 1.0, "hunt"], [6, 12.0, 0.0, 0.0, "hunt"], [7, 14.0, 0.0, 0.0, "hunt"]]), 0.0)
	var stop := HitFeel.stop_seconds("heavy")
	v.struck("heavy", [5], [], 1.0, stop)
	check(v.held(5, 1.0) and v.held(5, 1.0 + stop * 0.9), "it catches with your swing")
	check(not v.held(5, 1.0 + stop), "and lets go when your swing does")
	check(v.since_flinch(5, 1.0 + stop * 0.5) < 0.0, "its jerk starts after the hold")
	check_near(v.since_stagger(5, 1.0 + stop + 0.1), 0.1, 0.001, "and so does its reel")
	v.struck("light", [6], [], 1.0)
	check(not v.held(6, 1.0), "someone else's blow lands at once")
	check_near(v.since_flinch(6, 1.1), 0.1, 0.001)
	v.struck("light", [7], [7], 2.0, stop)
	check(v.held(7, 2.0), "a walker put down holds too")
	check(v.since_down(7, 2.0 + stop * 0.5) < 0.0, "and goes over after it")


func test_a_held_walker_keeps_its_pose_on_screen() -> void:
	var figs := ZombaiFigures.new()
	figs.setup()
	var v := ZombaiView.new()
	v.feed(_wire([[5, 0.0, 0.0, 0.0, "hunt"]]), 0.0)
	figs.sync(v, 0.5, 0.016)
	var before: Dictionary = (figs.poses[5] as Dictionary).duplicate()
	v.struck("heavy", [5], [], 0.5, HitFeel.stop_seconds("heavy"))
	figs.sync(v, 0.52, 0.016)
	check_eq(figs.poses[5], before, "held: the pose doesn't move in the hit-stop")
	check_eq(figs.drawn, 1, "but it is still drawn")
	figs.sync(v, 0.5 + HitFeel.stop_seconds("heavy") + 0.05, 0.016)
	check(figs.poses[5] != before, "after it, the reel plays")
	figs.clear()
	figs.free()


func test_a_sprinter_reels_and_goes_over_quicker() -> void:
	var t := ZombaiBody.FALL / SprinterBody.QUICK + 0.01
	var spr := ZombaiFigures.pose_for("down", 0.0, 0.0, 1.0, 0.0, INF, INF, t, 1.0, "sprinter")
	var wal := ZombaiFigures.pose_for("down", 0.0, 0.0, 1.0, 0.0, INF, INF, t, 1.0)
	check_eq(spr, ZombaiBody.fall(ZombaiBody.FALL + 1.0), "the sprinter already lies still")
	check(wal != spr, "the walker is still going over")
	check_eq(ZombaiFigures.clip_pace("walker"), 1.0, "a walker keeps its pace")
	var s_half := ZombaiFigures.pose_for("stagger", 0.0, 0.0, 1.0, 0.0, 0.2, INF, 0.0, 1.0, "sprinter")
	var w_same := ZombaiFigures.pose_for("stagger", 0.0, 0.0, 1.0, 0.0, 0.2 * SprinterBody.QUICK, INF, 0.0, 1.0)
	check_eq(s_half, w_same, "its stagger is the walker's, played quicker")
