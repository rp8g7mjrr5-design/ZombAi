extends TestCase
## Client stream: a hit knocks a traveller's body back for a moment (AvatarAnimator.recoil).


func test_a_hit_knocks_the_chest_back_and_dips_the_knees() -> void:
	var anim := AvatarAnimator.new()
	var calm := anim._compose()
	anim.hurt()
	anim.hurt_t = 0.08
	var hit := anim._compose()
	check((hit.Spine as Vector3).x < (calm.Spine as Vector3).x - 0.12, "the chest knocked back")
	check((hit.root_pos as Vector3).y < (calm.root_pos as Vector3).y - 0.02, "the knees give")
	check(((hit.LeftUpperArm as Vector3).z - (calm.LeftUpperArm as Vector3).z) > 0.08, "the shoulders hunch")


func test_it_is_quick() -> void:
	var anim := AvatarAnimator.new()
	check_eq(anim.recoil(), 0.0, "never hurt: nothing")
	anim.hurt()
	check(anim.recoil() < 0.05, "it starts from nothing, no pop")
	anim.hurt_t = 0.08
	check(anim.recoil() > 0.9, "full almost at once")
	anim.hurt_t = AvatarAnimator.RECOIL
	check_eq(anim.recoil(), 0.0, "gone by RECOIL")


func test_lying_down_it_doesnt_recoil() -> void:
	var anim := AvatarAnimator.new()
	anim.body = "down"
	anim.hurt()
	anim.hurt_t = 0.08
	check_eq(anim.recoil(), 0.0, "a body on the ground stays there")
