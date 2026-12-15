extends TestCase
## Every press the client can send on Net/Play is heard back by the fun metrics
## (qa_fun_metrics.gd), so a new RPC can't turn main red after it merges by looking like a press
## nobody answered (13ae8d1: c2s_pack_move's s2c_pack wasn't heard; fixed in #254).
##
## ANSWERS names, for each c2s_* on Net/Play, the Net signal(s) its answer arrives on. A new
## c2s_* fails here until it is added, and every signal named must be connected in
## qa_fun_metrics.gd.

const NET_PLAY := "res://shared/net_play.gd"
const FUN := "res://tests/bot_test/behaviours/qa_fun_metrics.gd"

const ANSWERS := {
	"c2s_gather_start": ["gather_begun", "gather_ended"],
	"c2s_gather_cancel": ["gather_ended"],
	"c2s_craft": ["craft_result"],
	"c2s_unstuck": ["unstuck_result"],
	"c2s_attack": ["swing_begun", "attack_refused"],
	"c2s_attack_aimed": ["swing_begun", "attack_refused"],
	"c2s_set_look": ["look_changed"],
	"c2s_place": ["place_result"],
	"c2s_pack_move": ["pack_layout_changed"],
	"c2s_pack_drop": ["pack_layout_changed"],
	"c2s_dodge": ["dodged"],
	"c2s_block": ["block_changed"],
	"c2s_crouch": ["crouch_changed"],
	"c2s_hand": ["hands_changed"],
	"c2s_hand_set": ["hands_changed"],
	"c2s_build": ["place_result"],
	"c2s_chest": ["chest_changed", "place_result"],
}


static func play_presses() -> Array:
	var out: Array = []
	for line in FileAccess.get_file_as_string(NET_PLAY).split("\n"):
		if line.begins_with("func c2s_"):
			out.append(line.substr(5, line.find("(") - 5))
	return out


func test_every_press_has_a_named_answer() -> void:
	var presses := play_presses()
	check(presses.size() >= 10, "read the presses from net_play.gd: %s" % [presses])
	for p in presses:
		check(ANSWERS.has(p), ("%s has no answer named here: add the Net signal its answer arrives on to "
			+ "ANSWERS and connect it in qa_fun_metrics.gd (m.feedback), or every bot that sends it "
			+ "looks like it waited for nothing") % p)
	for p in ANSWERS:
		check(presses.has(p), "%s is in ANSWERS but no longer on Net/Play" % p)


func test_every_answer_is_heard_by_the_fun_metrics() -> void:
	var src := FileAccess.get_file_as_string(FUN)
	var net_src := FileAccess.get_file_as_string("res://shared/net.gd")
	for p in ANSWERS:
		for sig in ANSWERS[p]:
			check(net_src.contains("signal %s(" % sig), "%s: Net has no signal %s" % [p, sig])
			check(src.contains("net.%s.connect(" % sig), "%s is answered on %s, which qa_fun_metrics.gd doesn't hear" % [p, sig])
