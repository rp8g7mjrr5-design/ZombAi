class_name HitSound
## Which smack your landed blow makes (Sfx.hit): the weapon you swing (SwingPrediction.weapon_for,
## the same pick as Server.weapon_of) and what it struck. Pure, for tests and the bot test.


## A tool in hand (Weapons.TOOLS, Combat 3) lands with the blunt smack of its tier's club or
## maul: a wooden haft, or a stone head that clacks.
const TOOL_SOUNDS := {"wooden_axe": "wooden_club", "wooden_pickaxe": "wooden_club", "stone_axe": "stone_maul", "stone_pickaxe": "stone_maul"}


## The cache key for a weapon and target, e.g. "stone_maul/walker". Anything unknown is bare hands.
static func key(weapon: String, target: String) -> String:
	weapon = str(TOOL_SOUNDS.get(weapon, weapon))
	var w := weapon if Sfx.HIT_SHAPES.has(weapon) else Weapons.FISTS
	var t := target if target == Sfx.HIT_GRAZER else Sfx.HIT_WALKER
	return "%s/%s" % [w, t]


static func stream(k: String) -> AudioStreamWAV:
	var parts := k.split("/")
	return Sfx.hit(parts[0], parts[1] if parts.size() > 1 else Sfx.HIT_WALKER)
