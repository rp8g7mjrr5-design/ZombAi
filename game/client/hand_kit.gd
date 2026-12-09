class_name HandKit
extends RefCounted
## What each traveller in view holds in their right hand in the world (HeldItems on their
## skeleton), so the axe you just made is the axe chopping the pine, and the club a friend
## swings is a club, not an empty fist.
##
## The hand shows, first to last:
## 1. while gathering: the tool doing the work (the best one for that node kind; bare hands
##    hold nothing). Yours comes from your own pack (Gathering.tool_for); anyone else's is read
##    from the gather's length in s2c_gather_begin, which the server works out from that same
##    best tool (GatherChannel.seconds_at), so it is exact without a protocol change;
## 2. while swinging and for a short while after: the weapon the server swung (s2c_swing),
##    fists holding nothing;
## 3. at rest: for you, what you hold on your hand bar (HandBar.held_item, keys 1 to 4; before
##    s2c_hands arrives, PackPreview.held_for: your best weapon, else your best tool); for anyone
##    else, what the server says they hold (s2c_held, protocol v23), or before that arrives the
##    last thing seen in their hand.
##
## Pure (no nodes): the client feeds it events and asks `want(...)` each frame; tests check it
## headless.

const SWING_HOLD := 1.5 ## seconds a swung weapon stays in hand after the swing ends
const SECONDS_TOLERANCE := 0.02 ## how close a gather's seconds must be to a tool's to name it

## peer id -> {"gather": tool or "", "gathering": bool, "weapon": id, "swing_until": time,
## "last": the last thing seen in hand}
var _peers := {}


## The tool someone gathering node `node_id` for `seconds` holds: the candidate whose bar
## length matches (Gathering.TOOLS for that kind, best first), "" for bare hands or no match.
static func tool_from_seconds(node_id: int, seconds: float) -> String:
	var node := ResourceNodes.get_by_id(node_id)
	var kind := str(node.get("kind", ""))
	for tool in Gathering.TOOLS.get(kind, []):
		if absf(GatherChannel.seconds_at(node_id, {str(tool): 1}) - seconds) <= SECONDS_TOLERANCE:
			return str(tool)
	return ""


## Your own tool on node `node_id` with pack `inv` (exact: the server picks the same one).
static func own_tool(node_id: int, inv: Dictionary) -> String:
	return Gathering.tool_for(str(ResourceNodes.get_by_id(node_id).get("kind", "")), inv)


## The item a hand shows for `weapon` ("fists" and anything HeldItems can't draw hold nothing).
static func drawable(id: String) -> String:
	return id if HeldItems.has(id) else ""


func _peer(id: int) -> Dictionary:
	if not _peers.has(id):
		_peers[id] = {"gather": "", "gathering": false, "weapon": "", "swing_until": -INF, "last": ""}
	return _peers[id]


## s2c_gather_begin: `tool` is own_tool for you, tool_from_seconds for anyone else.
func gather_begun(id: int, tool: String) -> void:
	var p := _peer(id)
	p.gather = drawable(tool)
	p.gathering = true
	p.last = p.gather


## s2c_gather_end.
func gather_ended(id: int) -> void:
	if _peers.has(id):
		_peers[id].gathering = false


## s2c_swing at time `now`, lasting `seconds`.
func swung(id: int, weapon: String, now: float, seconds: float) -> void:
	var p := _peer(id)
	p.weapon = drawable(weapon)
	p.swing_until = now + maxf(seconds, 0.0) + SWING_HOLD
	p.gathering = false # the server cancels a gather before a swing
	p.last = p.weapon


## The weapon `id` last swung (s2c_swing), "" for bare hands or before any swing: what their
## landed blow sounds like (HitSound.key).
func weapon_of(id: int) -> String:
	return str(_peers.get(id, {}).get("weapon", ""))


## A dodge cut the swing short: back to the rest hand at once.
func swing_cut(id: int) -> void:
	if _peers.has(id):
		_peers[id].swing_until = -INF


## s2c_held (v23): `id` holds `item` at rest ("" for bare hands). Returns whether their rest
## hand changed (the client plays their draw then).
func held(id: int, item: String) -> bool:
	var p := _peer(id)
	var was := str(p.get("rest", p.last))
	p.rest = drawable(item)
	p.last = p.rest
	return was != str(p.rest)


## The peer left view.
func forget(id: int) -> void:
	_peers.erase(id)


## What `id` holds at `now`. `own_pack` is your pack when `id` is you, null for anyone else;
## `own_hands` your hand bar (HandBar) once the server sent it.
func want(id: int, now: float, own_pack = null, own_hands = null) -> String:
	var p: Dictionary = _peers.get(id, {})
	if bool(p.get("gathering", false)):
		return str(p.gather)
	if now < float(p.get("swing_until", -INF)):
		return str(p.weapon)
	if own_pack is Dictionary and own_hands is Dictionary:
		return drawable(HandBar.held_item(own_hands, own_pack))
	if own_pack is Dictionary:
		return PackPreview.held_for(own_pack)
	return str(p.get("rest", p.get("last", "")))
