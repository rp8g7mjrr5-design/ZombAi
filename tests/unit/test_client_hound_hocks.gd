extends TestCase
## Client stream: the hound's hind legs bend at the stifle and hock like a dog's (HoundBody "hind").


func _hind_end() -> Vector3:
	var knee := Vector3(0, -HoundBody.HIND_THIGH * cos(HoundBody.HIND_STIFLE), HoundBody.HIND_THIGH * sin(HoundBody.HIND_STIFLE))
	var hock := knee + Vector3(0, -HoundBody.HIND_SHIN * cos(HoundBody.HIND_HOCK), -HoundBody.HIND_SHIN * sin(HoundBody.HIND_HOCK))
	return hock + Vector3(0, -HoundBody.HIND_CANNON * cos(HoundBody.HIND_CANNON_TILT), HoundBody.HIND_CANNON * sin(HoundBody.HIND_CANNON_TILT))


func test_the_hind_paw_stands_on_the_ground_under_the_hip() -> void:
	var paw := _hind_end()
	check_near(-paw.y, HoundBody.LEG_LENGTH, 0.04, "as long as a front leg (%.3f)" % -paw.y)
	check(absf(paw.z) < 0.08, "the paw lands under the hip, not out behind it (%.3f)" % paw.z)


func test_the_hock_points_back() -> void:
	var knee_z := HoundBody.HIND_THIGH * sin(HoundBody.HIND_STIFLE)
	var hock_z := knee_z - HoundBody.HIND_SHIN * sin(HoundBody.HIND_HOCK)
	check(knee_z > 0.05, "the stifle sits forward")
	check(hock_z < -0.03, "the hock sits back, a dog's crooked hind leg")


func test_the_hounds_back_legs_wear_the_hind_mesh_and_stay_cheap() -> void:
	var m := HoundBody.meshes()
	check(m.has("hind"), "a hind leg mesh")
	var h := HoundBody.build()
	var body := h.get_node("Body")
	check((body.get_node("Leg0") as MeshInstance3D).mesh == m.leg, "front legs straight")
	check((body.get_node("Leg2") as MeshInstance3D).mesh == m.hind and (body.get_node("Leg3") as MeshInstance3D).mesh == m.hind, "back legs crooked")
	check(HoundBody.triangles() < 1000, "still cheap: %d triangles" % HoundBody.triangles())
	h.free()


func test_the_tail_hangs_and_curves_down() -> void:
	var tips := []
	var a := HoundBody.TAIL_ROOT
	var prev := -1.0
	for ang in HoundBody.TAIL_BENDS:
		check(float(ang) > prev, "each third droops more than the last")
		prev = float(ang)
		a += Vector3(0, -sin(ang), -cos(ang)) * HoundBody.TAIL_LENGTH / float(HoundBody.TAIL_BENDS.size())
	check(a.y < HoundBody.TAIL_ROOT.y - 0.2, "the tip hangs well below the root (%.2f)" % a.y)
	check(a.y > 0.15, "but clear of the ground")
	check(a.z < HoundBody.TAIL_ROOT.z and a.z > HoundBody.TAIL_ROOT.z - 0.25, "behind the rump, not stuck out")
	# each tail piece's +Y runs from its tip back up toward the root
	var n := 0
	for pc in HoundBody.pieces():
		if pc.layer == "body" and pc.shape == "cyl" and (pc.pos as Vector3).z < -0.35:
			var up := Basis.from_euler(pc.rot) * Vector3.UP
			check(up.y > 0.0 and up.z > 0.0, "a tail piece leans back up to the rump")
			n += 1
	check_eq(n, HoundBody.TAIL_BENDS.size(), "the tail is its bends")
