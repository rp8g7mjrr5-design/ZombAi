extends "res://tests/bot_test/bot_behaviour.gd"
## Bot behaviour (gameplay, basics 2): a safe first minute ashore. Right after its first
## login one bot (the one named *_5) asks the hidden "/gloam status" dev command, which with no
## walker of its own standing says how much of its quiet first minute is left
## ("No walker of yours is standing. Ashore: N s of quiet left."). N must be in
## (0, Gloam.ASHORE_GRACE]: the server started the grace when it washed up. Status never
## raises a walker, so this can't upset gameplay_gloam (bot *_3, after the reconnect).
## The walker rules themselves are in tests/unit/test_gameplay_ashore_grace.gd.
##
## The server drops a line that lands inside the chat cooldown and says so at most once per
## window, so on a busy CI runner a /gloam status bunched behind another behaviour's command
## can vanish with no reply (CI on main and on PR #282, 2026-12-02). So it asks up to
## MAX_ASKS times, re-asking on a timeout or a "slow down" for its own line, and fails only
## when every ask went unanswered. Three asks still finish well inside the 60 s grace.

const MY_SUFFIX := "_5"
const ASK_AFTER := 2.0
const ANSWER_TIMEOUT := 5.0
const PREFIX := "No walker of yours is standing. Ashore: "
const MAX_ASKS := 3
const REASK_GAP := 0.8

var _me := false
var _ask_at := -1.0
var _sent_at := -1.0
var asked := 0
var answered := 0
var grace_left := -1


func setup(net: Node) -> void:
	net.system_message.connect(_on_system)


func on_login(reconnect: bool, _character: Dictionary) -> void:
	_me = str(bot.bot_name).ends_with(MY_SUFFIX)
	if _me and not reconnect:
		_ask_at = bot.elapsed + ASK_AFTER


func on_play(_delta: float) -> void:
	if not _me:
		return
	if _ask_at >= 0.0 and bot.elapsed >= _ask_at:
		_ask_at = -1.0
		asked += 1
		_sent_at = bot.elapsed + 30.0 # until it actually leaves the queue
		bot.send_command("/gloam status", func(): _sent_at = bot.elapsed)
	elif _sent_at >= 0.0 and _sent_at <= bot.elapsed and bot.elapsed - _sent_at > ANSWER_TIMEOUT:
		_sent_at = -1.0
		if not _reask():
			fail("no answer to /gloam status after washing up (%d asks)" % asked)


## Ask again after a dropped line. False once every ask is spent.
func _reask() -> bool:
	if asked >= MAX_ASKS:
		return false
	_ask_at = bot.elapsed + REASK_GAP
	return true


func _on_system(text: String) -> void:
	if _sent_at < 0.0 or _sent_at > bot.elapsed:
		return # nothing of ours is out (still queued, or already answered)
	if text == ChatCommands.TOO_FAST:
		_sent_at = -1.0
		if not _reask():
			fail("/gloam status kept landing too fast after washing up (%d asks)" % asked)
		return
	if not text.begins_with("No walker of yours"):
		return
	_sent_at = -1.0
	answered += 1
	if not text.begins_with(PREFIX):
		fail("just washed up but no quiet minute: %s" % text)
		return
	grace_left = text.substr(PREFIX.length()).to_int()
	if grace_left <= 0 or grace_left > ceili(Gloam.ASHORE_GRACE):
		fail("a first minute of %d s: %s" % [grace_left, text])


func on_finish() -> void:
	if not _me:
		return
	stat("asked", asked)
	stat("answered", answered)
	stat("grace_left", grace_left)
	if asked > 0 and answered == 0 and _sent_at >= 0.0 and _sent_at <= bot.elapsed:
		fail("never heard how long the first minute ashore lasts")
