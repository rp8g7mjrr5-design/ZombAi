class_name Gloam
## The Gloam walker, server side (Phase 2 build-ahead, `docs/vision.md` "The Gloam"): the
## kingdom's dead, emptied by the Dimming. The rules only, as pure functions over plain data
## like Wildlife and Vitals, so they are unit tested without a server. The server owns one
## state from new_state() and calls step() every tick with the players and the fires.
##
## What a walker does (our own undead, inspired by the genre, never copied):
## - **Shambles by day, quicker at night.** DAY_SPEED is a third of a walking player's, so by
##   day you can always walk away; NIGHT_SPEED is still slower than you walk, so a night caught
##   out is dangerous only when they gather.
## - **Drawn by noise.** Every swing and every finished gather is a noise; a walker within
##   NOISE_RADIUS that isn't already hunting shambles to where it came from. It sees a player
##   only up close (SIGHT_DAY / SIGHT_NIGHT), then hunts them until they are LOSE_RADIUS away.
## - **A grab you can read.** In reach it raises its arms for GRAB_WINDUP (the telegraph), then
##   grabs whoever is still within GRAB_REACH for GRAB_DAMAGE through Vitals. Step back during
##   the windup and it closes on air. A heavy blow from a weapon you made (at least
##   BREAK_POISE damage) during the windup staggers it and breaks the grab; a bare-handed
##   haymaker only jolts it, so with empty hands stepping back is the answer (qa's night runs,
##   2026-11-25: four haymakers used to stun-lock a walker before its grab ever closed).
## - **Goes down to a few blows**: KINDS.walker.hp is more than a grazer's (12), three spear
##   haymakers or about five bare-handed swings, **to the head** (below).
## - **Only the brain** (owner, 2026-12-15: "zombai only die if you attack the brain. it would
##   be cool if zombies arms and legs could come off and they crawl"). A swing carries where the
##   reticle points (c2s_attack_aimed: the camera's pitch and shoulder) and zone_of says where
##   it lands: the head, the chest, an arm, a leg (or, on one down on the ground, its head or
##   its back). On BRAIN_KINDS only the head takes health, HEAD_MULT as hard; other blows still
##   rock it, break its grab and knock it over. Blows on a limb add up to limb_hp and take it
##   off: each arm lost takes ARM_LOST_BLOW off its grab (with none it only bites), a leg lost
##   drops it and it comes up a crawler. The hounds are whole-body; so is a swing with no aim
##   (strike's zone "": bots, dev rigs).
## - **Ember keeps them wary.** A walker never comes within FIRE_KEEPAWAY of a lit fire (the
##   server passes campfires and torches once players can place them; none yet).
## - **Only where someone is.** Walkers rise only near online players, outside the Spawn
##   Meadow's SAFE_RADIUS, a few per player (more at night, more for a crowd), and crumble
##   once nobody is near (`docs/vision.md`: nothing attacks what nobody is there to defend).
## - **The ruins are guarded** (`docs/vision.md`: "the Zombai ... thickest round the ruins").
##   When a player comes within GUARD_WAKE of a ruin's pad, its guards rise on the pad, out of
##   sight of everyone, as many as GUARD_DAY / GUARD_NIGHT give its grade (a Quiet farmstead
##   has one by day, a Deadly castle a pack). They wander their ruin and go back to it after a
##   chase. Put them down and the ruin refills only slowly (GUARD_EVERY_*), and never within
##   GUARD_MIN of a player, so a small ruin you cleared stays clear while you search it. Open
##   ground stays thin: guards count against the players' own caps, so near a ruin nothing
##   else rises.
## - **A safe first minute ashore** (basics 2). For ASHORE_GRACE seconds after you wash up
##   (a login, or coming to after a knock-down) and while you stay within ASHORE_RADIUS of
##   where you came ashore, no walker rises that near you and none takes notice of you: the
##   server passes such a player with an `ashore` point (in_grace). The ones already about
##   go on wandering. Strike one and the grace is over (the server ends it), so a fight you
##   start is a real fight. A bound walker (/gloam) ignores the grace: it is a test.
## - **Nights come in rounds** (basics 2, 2026-11-30). A night is not one long trickle: from
##   nightfall the dead come in waves of ROUND_WAVE seconds, each followed by a ROUND_LULL in
##   which nothing new rises in the open (the ones already up still hunt). A wave starts at
##   once (every player's next rise is due within seconds), rises faster (RISE_EVERY_WAVE) and
##   each round allows ROUND_CAP_STEP more about you than the last, up to ROUND_CAP_MAX extra:
##   the deep of the night is the worst of it. Rounds are pure maths on the world clock
##   (night_round), so the client hears a wave come without a protocol change. Only for
##   players who are online, like every rise; ruin guards keep their own refill.
##
## - **The sprinter** (Combat 5, `docs/research/combat_plan.md`). Late in the night (from
##   SPRINTER_ROUND of the night's rounds, in a wave) some of what rises is a sprinter: fast
##   (SPRINTER_SPEED, quicker than a walker and than your guarded walk, slower than your run),
##   fragile (KINDS.sprinter.hp: one weapon haymaker, two bare-handed), alone or in pairs
##   (SPRINTER_PAIR), never more than SPRINTER_NEAR about one player. It notices you from
##   further off (SPRINTER_SIGHT) and its blow is a quick swipe: a short windup
##   (KINDS.sprinter.windup, still longer than Guard.PARRY_WINDOW), 8 damage, a short
##   recovery. The swipe uses the grab's state and path ("grab" on the wire, Server.hurt
##   with the guard), so one guard and parry rule covers every blow; any heavy blow breaks
##   its swipe (poise 0). It is the night's: at dawn every sprinter not bound to a test
##   crumbles where it stands.
##
## - **The brute** (combat plan milestone 2, "the brute"; 2026-12-09). Deep in the night (from
##   BRUTE_ROUND, in a wave) one of what rises near you may be a brute, never more than
##   BRUTE_NEAR about a player; a grim ruin (BRUTE_GRADE and worse) keeps one among its night
##   guards. Big and slow (BRUTE_*_SPEED: you can always walk away, though not backpedal far),
##   it takes a lot of putting down (KINDS.brute.hp: about five club haymakers) and no blow
##   rocks it back or breaks its slam (steady, poise past any weapon). Its blow is a two-armed
##   overhead slam with a long, plain tell (KINDS.brute.windup), 30 damage from further off
##   (reach), and a held guard does little against it: unless parried, the slam crushes the
##   guard (crushes: only CRUSH_SHARE blocked, the guard knocked down). So it asks for a new
##   answer: read the tell and dodge, or time the parry, then punish the long recovery
##   (KINDS.brute.recover) after it slams the ground. A trip still drops it like any walker.
##   In the open it is the night's and crumbles at dawn like a sprinter.
##
## - **The crawler** (owner, 2026-12-07, the clumsy dead; 2026-12-09). A walker already cut
##   down to CRAWL_HP of its health that trips hard enough to go face down may not get up:
##   about CRAWL_CHANCE of those trips it stays down and becomes a crawler, dragging itself
##   after you at CRAWLER_SPEED, never stumbling again (it's on the ground), and the others go
##   over it like a body. Its blow is a lunge for your ankles: a shorter tell, shorter reach,
##   10 damage, and any heavy blow breaks it. Easy to walk away from, nasty to back into in
##   a crowd, and a quick finish for the one who knocked it down. Its health carries over.
##
## - **The hound pack** (combat plan milestone 2, "the hound pack"; 2026-12-09). From
##   HOUND_ROUND of the night, in a wave, a rise near you may be a pack of HOUND_PACK hounds
##   (never a second pack about you): the kingdom's hunting dogs, dead with their masters.
##   They see you from far off (HOUND_SIGHT) and run in faster than you can run
##   (HOUND_SPEED), but they don't rush you all at once: they circle you at HOUND_RING, each
##   its own way round, and one at a time (a packmate darting or biting holds the rest) one
##   darts straight in for a quick bite (KINDS.hound: a short tell, 7 damage) and runs back
##   out to the ring. Fragile (12 hp: one club haymaker, two bare-handed ones) and any heavy
##   breaks a bite. Turn to face the one coming in and hit it as it darts, or parry it. They
##   never trip, and like the sprinters they are the night's: gone at dawn.
##
## - **Finish the fallen** (2026-12-09). A haymaker on a walker that is down on the ground (a
##   trip, while it lies there, or a crawler) hits GROUND_HEAVY times as hard: knock one over
##   and you have a moment to finish it, so the clumsy dead's trips are a reward you earn.
##
## - **Clumsy dead** (owner, 2026-12-07: "zombies shouldn't walk in a straight line and they
##   should trip and fall and trip over each other"). A walker on the move never beelines: its
##   heading weaves either side of the line to its target (WEAVE_ANGLE, two slow sines of its
##   own, so no two weave alike), fading out within WEAVE_NEAR so the last steps still close
##   on you and the grab's telegraph is where you expect it. A sprinter weaves less
##   (WEAVE_SPRINTER): it wants you. Now and then (about every STUMBLE_EVERY seconds of
##   chasing) it stumbles: a lurch that slows it for STUMBLE_SECONDS; TRIP_SHARE of those are
##   a full trip instead, face down for TRIP_SECONDS (TRIP_FALL to go over, sliding on,
##   TRIP_LIE on the ground, TRIP_GETUP to get back up). In a crowd they shoulder each other
##   apart (SEPARATE) and one that walks into another stumbles or trips (TANGLE_EVERY); one
##   that walks over a downed walker, or a body put down in the last BODY_SECONDS, goes over
##   much more often (BODY_EVERY): a pile-up. A trip is an opening for you: it can't grab from
##   the ground, and a heavy blow on a stumbling walker knocks it over. After either it is
##   steady for CLUMSY_REST, so nothing trips twice in a row. Nothing here can surprise you
##   into harm: it never trips mid-grab, and getting up always ends in the plain hunt. A bound
##   test walker (/gloam) walks straight and only trips when told ("/gloam trip"), so the bot
##   test stays exact. The rolls use their own generator (`trip_rng`), so rises are unchanged.
##   On the wire a stumble and a trip are two more STATES (the windup_left value carries their
##   seconds left); a client that doesn't know them draws a walker standing still.
##
## Players call them the Zombai (owner's name, `docs/vision.md`); the code kept "Gloam".
## On by default since the client draws them (2026-11-25); `--gloam=0` / AIMMO_GLOAM=0 turns
## rising off, and the hidden /gloam dev command raises one walker bound to its caller for the
## bot test. Not saved: a restart clears them.
##
## Facing like Wildlife: yaw's forward is Vector3(sin(yaw), 0, cos(yaw)). Distances are flat.

## Per kind: label, hp, body radius (Weapons.targets_hit), grab damage.
## windup / start / reach / recover: its blow's telegraph, how close it starts it, how close a
## player must still be when it closes, and the pause after. poise: the least heavy blow that
## breaks that windup (BREAK_POISE for a walker; 0 for a sprinter, any haymaker).
const KINDS := {
	"walker": {"label": "Zombai", "hp": 30.0, "radius": 0.45, "grab_damage": 15.0,
		"windup": 0.9, "start": 1.5, "reach": 2.0, "recover": 1.2, "poise": 12.0},
	"sprinter": {"label": "Sprinter", "hp": 14.0, "radius": 0.4, "grab_damage": 8.0,
		"windup": 0.45, "start": 1.6, "reach": 2.1, "recover": 0.7, "poise": 0.0},
	# The brute (see the header): nothing breaks its slam (poise past any blow) and no blow
	# staggers it (steady); its slam crushes a held guard (crush).
	"brute": {"label": "Brute", "hp": 110.0, "radius": 0.6, "grab_damage": 30.0,
		"windup": 1.3, "start": 1.9, "reach": 2.6, "recover": 2.0, "poise": 1000.0,
		"steady": true, "crush": true, "tall": 1.16},
	# The crawler (see the header): a walker whose legs went in a bad fall. Its blow is a
	# lunge for your ankles; any heavy breaks it.
	"crawler": {"label": "Crawler", "hp": 30.0, "radius": 0.45, "grab_damage": 10.0,
		"windup": 0.7, "start": 1.3, "reach": 1.7, "recover": 1.4, "poise": 0.0},
	# The hound (see the header): the kingdom's hunting dogs, dead with their masters. They
	# run in a pack, circle you and dart in one at a time for a quick bite.
	"hound": {"label": "Hound", "hp": 12.0, "radius": 0.4, "grab_damage": 7.0,
		"windup": 0.4, "start": 1.5, "reach": 1.9, "recover": 0.6, "poise": 0.0},
}
## Kinds on the wire (protocol v21), by index. The brute (index 2) needs no bump: a client
## that doesn't know an index draws a walker, timed by the server's windup_left all the same.
## The crawler (index 3) likewise: an older client draws a walker standing where it crawls.
const KIND_ORDER := ["walker", "sprinter", "brute", "crawler", "hound"]

## Movement, m/s. GameConfig.WALK_SPEED is 6.
const DAY_SPEED := 1.8
const NIGHT_SPEED := 3.4
const WANDER_SPEED := 0.8 ## idle shuffle around where it rose
const WANDER_RADIUS := 8.0
## Building 5: a walker heading on that gains less than this share of its stride is held up,
## and beats on the built piece in front of it (BuildPieces.blocking).
const BASH_STUCK := 0.4
## Walking round (2026-12-09): stuck against something it can't beat down (a workbench, a
## stone wall, a chest), a walker turns DETOUR_TURN off its line for DETOUR_SECONDS and walks
## along it, then heads in again. No pathfinding: enough to round a bench or a hut's corner, so
## nobody is safe just standing behind a bench.
const DETOUR_TURN := PI * 0.5
## A brute's slam dodged late (a close call, overreach) buries its fists: its recovery runs this
## much longer than KINDS.brute.recover.
const BRUTE_BURIED := 1.2
## Floored (2026-12-10): two haymakers within FOLLOW_UP on a brute with its fists still buried
## (BRUTE_BURIED, after a late dodge) take its legs: it goes over like any walker (a trip), down
## for the finish (GROUND_HEAVY). Read the tell, dodge late, two haymakers, finish it.
const DETOUR_SECONDS := 1.4

## Senses, metres.
const NOISE_RADIUS := 25.0
const SIGHT_DAY := 9.0
const SIGHT_NIGHT := 14.0
const LOSE_RADIUS := 22.0 ## a hunted player this far off is lost; it goes to where it last saw them
## Behind its back (2026-12-09, the sneak): by day a walker, brute or crawler that hasn't seen
## anyone looks ahead. Someone more than FRONT_HALF off its facing is noticed only within
## SIGHT_BEHIND, under every melee weapon's reach (bare hands 1.4), so you can creep up and
## swing first: the ambush (AMBUSH). By night the dead are restless and sense all round (the
## waves keep their bite), and sprinters and hounds always do (they hunt by ear and nose).
const FRONT_HALF := deg_to_rad(75.0)
const SIGHT_BEHIND := 1.2

## The grab, metres and seconds.
const GRAB_START := 1.5 ## starts the windup this close (centre to centre)
const GRAB_REACH := 2.0 ## at the end of the windup, a player still this close is grabbed
const GRAB_WINDUP := 0.9 ## arms up: the telegraph (Weapons.MAX_WINDUP for players is 0.9 too)
const GRAB_RECOVER := 1.2 ## after a grab, hit or miss
const STAGGER_SECONDS := 0.7 ## a heavy blow staggers it (and breaks a grab in its windup)
## The shove (2026-12-09): a heavy blow that staggers a walker also drives it back STAGGER_SHOVE
## metres, away from whoever struck it, over SHOVE_SECONDS at the start of the stagger. It rocks
## back off you, room opens up, and the hit reads from across the field. Walls still stop it
## (_place). A brute doesn't rock back (steady), so it isn't shoved either.
const STAGGER_SHOVE := 0.8
const SHOVE_SECONDS := 0.25
## Knocked into (2026-12-09): a walker driven back by the shove into another of the dead on its
## feet knocks it off balance: that one stumbles (stumble, as on a body underfoot). Swing into
## the front of a pack and the ones behind it falter. Each shove knocks each walker once.
const PAIR_GAP := 1.1 ## "/gloam pair": the second rises this far straight behind the first
## They falter (2026-12-10): put one down with a heavy blow and the others coming for you within
## FALTER_RADIUS of it flinch, staggered FALTER_SECONDS: a kill buys you a breath to turn on the
## next. Not a brute (steady) or a hound (its pack is cowed instead), nor one already mid-blow.
const FALTER_RADIUS := 5.0
const FALTER_SECONDS := 0.6
## Clawed (2026-12-10): a walker that overreaches (a grab dodged late) lunges on through where you
## were; the nearest other of the dead within CLAW_EXTRA past its reach, inside CLAW_ARC of its
## lunge, takes the claws and stumbles (a grab of its own is off). Slip out from between two and
## they maul each other. Not a brute (steady) or a hound or crawler (low and quick).
const CLAW_EXTRA := 0.6
## Legged (2026-12-10): a snap shot from a bow (a light draw) that strikes a sprinter on the run
## at you (hunting, not mid-swipe) takes its legs: it goes down (trip), open to the finish. The
## answer to the fast one from range. A full draw just hits harder (it usually kills one outright).
## The quake (2026-12-10): a brute's slam that meets only earth (dodged late, Gloam.overreach)
## shakes the ground where its fists land, QUAKE_AT along its facing: any other of the dead on
## its feet within QUAKE_RADIUS of that spot is thrown down (trip), open to the finish. Bait the
## slam into a crowd. Not another brute, a hound (sure-footed) or a crawler (already down).
const QUAKE_AT := 2.0
const QUAKE_RADIUS := 1.5
## In the last GRAB_COMMIT of a windup (the close call's window, Dodge.CLOSE_CALL) a grab no
## longer turns after you: it lunges where you were, so a late dodge leaves it reaching at air.
const GRAB_COMMIT := 0.35
const CLAW_ARC := 0.9 ## rad either side of its facing
## They come round you (2026-12-10): of the dead hunting one player, the nearest comes straight
## on; each of the others heads for a point turned FLANK_ANGLE (more for the third on) off its
## line round the prey, alternating sides, FLANK_SHRINK of the way in, so they spiral out to your
## flanks instead of queueing in front. Inside FLANK_CLOSE past its blow's start it comes straight.
## Not hounds (they ring), crawlers (too slow to go round) or a bound test walker (walks straight)
## unless it is marked "flanks" (the "/gloam flank" rig).
const FLANK_ANGLE := 1.1
const FLANK_MAX := 2.4
const FLANK_SHRINK := 0.75
const FLANK_CLOSE := 1.0
## A grab parried (Guard.parries) staggers it this long: longer than a grab's own GRAB_RECOVER,
## so the parry buys you a free swing (a fist haymaker lands in about 0.6 s).
const PARRY_STAGGER := 1.6
## The parry shove (2026-12-09): a parried grab also rocks the walker back PARRY_SHOVE metres,
## away from whoever parried it, over SHOVE_SECONDS (as the heavy blow's shove; walls still stop
## it, and it can knock one pressed up behind it off balance). Only a short step: from where a
## grab starts (GRAB_START) it stays inside bare hands' reach, so the parry's free swing is still
## free (checked in test_gameplay_parry_shove.gd). A brute is never shoved.
const PARRY_SHOVE := 0.35
## The riposte (2026-12-09): the first blow on a walker reeling from a parry (while that
## PARRY_STAGGER lasts) hits RIPOSTE times as hard. A parry and a bare-handed haymaker take a
## walker from 30 to 16.5: the read pays in damage, not only in time.
const RIPOSTE := 1.5
## A heavy blow must hit this hard to break a grab in its windup: every crafted weapon's heavy
## does (16 and up), bare hands' haymaker (9) doesn't (checked in test_gameplay_gloam.gd).
## Outside the windup any heavy blow still staggers. The client mirrors it (ZombaiView.struck).
const BREAK_POISE := 12.0
## The jab's hitch (2026-12-11, owner: "the combat isn't really fun"): a light blow on a walker
## that is coming at you (not winding up, recovering, reeling or off its feet) knocks it back a
## step: it hitches, staggered JAB_HITCH, and is driven JAB_SHOVE metres away from you over
## SHOVE_SECONDS. Before this a jab took health and nothing else, and the walker kept walking
## into you as if you'd swung at air. Only a plain walker (the sprinter is checked, the crawler
## kicked, the hound swatted, the brute steady), never its grab (poise still guards the windup,
## so a jab never stops a grab you didn't read), at most once in JAB_EVERY seconds (mashing jabs
## never locks one in place), and it never knocks the one behind it over (only a haymaker's
## shove does). A hitch is not a reel: it doesn't set up a follow-through (FOLLOW_UP).
const JAB_HITCH := 0.4
const JAB_SHOVE := 0.3
const JAB_EVERY := 1.2
## The rescue (2026-12-09): poise only guards a walker's grab on whoever is hitting it. Winding
## up on someone else, any haymaker breaks it (bare hands too): run in and pull it off your
## friend. It turns on you instead, so the two of you can take turns. A brute still shrugs.

## Fire, metres: a walker turns away from a lit fire this close.
const FIRE_KEEPAWAY := 6.0

## Rising and crumbling.
const SAFE_RADIUS := 40.0 ## never rises this close to the world's spawn (the meadow's starter ring ends at 34 m)
const RISE_MIN := 26.0 ## rises at least this far from every player (out of sight, never under your feet)
const RISE_MAX := 40.0
const PER_PLAYER_DAY := 1
const PER_PLAYER_NIGHT := 3
const CROWD_RADIUS := 40.0 ## players this close together share a cap that grows with the crowd
const CROWD_BONUS := 1 ## each extra player in a crowd adds this many on top of PER_PLAYER
const MAX_WALKERS := 32 ## the whole world's cap (8 players at night, plus the ruins' guards)
const RISE_EVERY_DAY := 45.0 ## seconds between rise attempts per player
const RISE_EVERY_NIGHT := 12.0
const CRUMBLE_RADIUS := 70.0 ## a walker with no player this close for CRUMBLE_SECONDS is gone
const CRUMBLE_SECONDS := 20.0
## Ruin guards, by grade (Ruins.GRADE_NAMES: 1 Quiet .. 4 Deadly).
const GUARD_DAY := {1: 1, 2: 2, 3: 3, 4: 4}
const GUARD_NIGHT := {1: 2, 2: 4, 3: 5, 4: 7}
const GUARD_WAKE := 50.0 ## a player this far outside a ruin's pad wakes its guards
const GUARD_MIN := 18.0 ## a guard rises at least this far from every player (beyond a night's sight)
const GUARD_PAD := 0.85 ## guards rise inside this fraction of the pad's radius
const GUARD_EVERY_DAY := 60.0 ## seconds between refills of one ruin's guards
const GUARD_EVERY_NIGHT := 20.0
## The landmarks bite back (generator v4, Basics 4). One barrow in BARROW_HAUNT keeps a risen
## dead in its broken doorway at night (haunted): the first of its night guards rises there,
## standing still and facing out (RuinLayout's barrow `mouth`), so you see it from the heath
## before you reach the grave goods. It holds the doorway until it sees you; after a chase it
## goes back to it.
const BARROW_HAUNT := 3
## The old battlefield's dead lie among the shields on its line (the `shield_line` pieces) and
## get up when you cross it: a player within LINE_BAND of a run of the line (either side, along
## its width plus LINE_ENDS) wakes LINE_DEAD_DAY / LINE_DEAD_NIGHT of them, LINE_NEAR_MIN to
## LINE_NEAR_MAX from you along the line, already down and getting up (a trip past its fall,
## LINE_LIE left lying), so they read as the fallen rising, not walkers popping in. Once a
## visit: the line rests again once nobody is near the field (like the guards' wake).
const LINE_DEAD_DAY := 2
const LINE_DEAD_NIGHT := 3
const LINE_BAND := 3.0
const LINE_ENDS := 1.0
const LINE_SPREAD := 1.2 ## metres either side of the line they lie (the shields lean and lie in about that)
const LINE_NEAR_MIN := 4.0
const LINE_NEAR_MAX := 13.0
const LINE_LIE := 0.8 ## seconds still lying when they come into view, then TRIP_GETUP to stand
## The burning ground's lime pit (v4): the dead they limed there climb out at night. The first
## player (not in their first minute ashore) within PIT_WAKE of the pit wakes it once a visit:
## PIT_DEAD of them rise in the pit, PIT_SPREAD of its middle and at least PIT_CLEAR from
## everyone, down and getting up like the battlefield's fallen, hunting the one who came close.
## They count as the ground's guards. Walkers for now: rotbellies once that type exists.
const PIT_DEAD := 2
const PIT_WAKE := 12.0
const PIT_SPREAD := 1.8
const PIT_CLEAR := 4.0
## The forest's feeding grounds (CountrySpots' "feeding_ground", v4): the sign means what it
## says. At night a hound pack idles at one (wandering round the carcass) once a player (not
## ashore) comes within FEED_WAKE, rising while everyone is at least FEED_CLEAR off (out of
## sight of the carcass, so you come over the rise and see them there). One pack a ground at a
## time; after one is put down or crumbles, FEED_REST seconds before the next. Night's own: gone
## at dawn.
const FEED_WAKE := 55.0
const FEED_CLEAR := 30.0
const FEED_REST := 240.0
## The plague hamlet (v4): its cordon was put up to keep the dead in, and it did. Its guards rise
## inside the cordon (PLAGUE_REACH of the middle, inside RuinLayout.PLAGUE_CORDON) and it keeps
## PLAGUE_EXTRA_DAY / _NIGHT more than its grade alone.
const PLAGUE_REACH := 13.5
const PLAGUE_EXTRA_DAY := 1
const PLAGUE_EXTRA_NIGHT := 3
## Washing ashore: a player's first minute about their landing is quiet (in_grace).
const ASHORE_GRACE := 60.0 ## seconds after washing up (a login, or coming to after a knock-down)
const ASHORE_RADIUS := 40.0 ## ... while within this of where they came ashore (like SAFE_RADIUS)
const SUMMON_DISTANCE := 7.0 ## /gloam raises a walker this far in front of you
const SUMMON_FAR := 16.0 ## "/gloam far" raises one this far off, past any walker's sight, unbound and unaware
const SUMMON_BEHIND := 4.0 ## "/gloam behind" (by day) raises one this far off with its back to you, unaware
const BEHIND_LINGER := 6.0 ## ... ambling straight away from you this long before it wanders as it likes

## Night rounds (see the header). With WorldClock's 40-minute day a night is 1056 s: rounds
## 1 to 4 are a full wave and lull each (240 s), round 5 a short last wave cut off by dawn.
## Midnight falls 48 s into round 3.
const ROUND_WAVE := 150.0
const ROUND_LULL := 90.0
const RISE_EVERY_WAVE := 8.0 ## seconds between rise attempts per player in a wave (12 at night otherwise)
const WAVE_ARRIVE := 3.0 ## a wave's first rise for each player is due within this many seconds
const ROUND_CAP_STEP := 1 ## each round allows this many more about each player than the last
const ROUND_CAP_MAX := 3 ## ... up to this many on top of PER_PLAYER_NIGHT

## What a walker leaves (gameplay backlog "fighting pays into crafting", 2026-11-30): a scrap
## of the clothes it died in. The first one a player puts down in a login always leaves cloth,
## so the first won fight teaches that fighting pays; after that CLOTH_CHANCE, and never more
## than CLOTH_PITY put-downs in a row without any (bad luck stays short).
## The sprinter (Combat 5).
const SPRINTER_SPEED := 5.0 ## m/s: past a walker (3.4) and a guarded walk (2.3), under a run (6.0)
const SPRINTER_SIGHT := 20.0 ## it notices you from further off than a walker at night (14)
const SPRINTER_LOSE := 30.0
const SPRINTER_ROUND := 3 ## from this round of the night, in a wave
const SPRINTER_CHANCE := 0.35 ## of a wave's rises near a player, when the round allows
const SPRINTER_PAIR := 0.5 ## chance a second rises beside the first
const SPRINTER_NEAR := 2 ## never more sprinters than this about one player
const SPRINTER_PAIR_GAP := 2.5 ## metres between a pair as they rise

## The brute (see the header).
const BRUTE_DAY_SPEED := 1.4 ## m/s: slower than a walker by day (1.8) ...
const BRUTE_NIGHT_SPEED := 2.6 ## ... and by night (3.4), but past a guarded walk (2.3)
const BRUTE_ROUND := 4 ## from this round of the night, in a wave
const BRUTE_CHANCE := 0.25 ## of a wave's rises near a player, when the round allows
const BRUTE_NEAR := 1 ## never more than one about a player
const BRUTE_GRADE := 3 ## a ruin of this grade or worse keeps one among its night guards
## A crushed guard (the slam on a raised guard, not parried) takes only this share of the blow
## (Vitals.BLOCK_SHARE is 0.75 for anything else) and is knocked down.
const CRUSH_SHARE := 0.35
const CRUSH_LOCK := 0.9 ## seconds before a crushed guard can come up again
const WEAVE_BRUTE := 0.22 ## rad: it lumbers nearly straight at you

## The hound pack (see the header).
const HOUND_SPEED := 6.4 ## m/s running in and darting: a touch past your run (6.0)
const HOUND_CIRCLE_SPEED := 3.6 ## m/s round the ring
const HOUND_RING := 5.0 ## metres from its prey that the pack circles at
const HOUND_SIGHT := 24.0
const HOUND_LOSE := 35.0
const HOUND_ROUND := 2 ## from this round of the night, in a wave
const HOUND_CHANCE := 0.12 ## of a wave's rises near a player, when the round allows
const HOUND_PACK := 3
const HOUND_PACK_GAP := 1.8 ## metres between packmates as they rise
const HOUND_DART := Vector2(2.4, 5.0) ## seconds round the ring between one hound's darts
const HOUND_ORBIT_AHEAD := 0.6 ## rad ahead on the ring it runs for
## Cowed (2026-12-09): when a hound goes down, the rest of its pack breaks off. Any packmate
## darting in springs back out to the ring, and none darts again for HOUND_COWED seconds. Drop
## one and you get a breath; the pack is worth focusing down one at a time.
const HOUND_COWED := 3.0
## Swatted (2026-12-09): a blow of any weight on a hound darting in or winding up its bite turns
## it away, the bite off, for HOUND_SWAT before it heads back out to its ring. A light jab (0.12 s
## to land) beats the bite's 0.4 s windup: the quick answer to the quick dead.
const HOUND_SWAT := 0.5
## Checked (2026-12-10): a blow of any weight, a quick jab too, on a sprinter winding up its
## swipe knocks it off its line: the swipe is off and it reels back SPRINTER_CHECK_SHOVE, staggered
## for SPRINTER_CHECK seconds. Its whole body is in the swipe (no poise), so the quick dead are
## answered quickly, as with the swatted hound; a heavy still staggers it as before.
const SPRINTER_CHECK := 0.5
const SPRINTER_CHECK_SHOVE := 0.5
## Check and punish (2026-12-10): the first blow within SPRINTER_CHECK_RIPOSTE of a check lands as a
## riposte (RIPOSTE), as after a parry: jab, then haymaker, puts a sprinter down even bare-handed
## (4 + 9 x 1.5 against its 14). Long enough for a jab's recovery and a haymaker's windup.
const SPRINTER_CHECK_RIPOSTE := 1.0
## Followed through (2026-12-10): a second heavy blow on a walker or sprinter within FOLLOW_UP
## seconds of the heavy that staggered it puts it over (a trip: down for the finish, GROUND_HEAVY).
## Two haymakers in rhythm and the third lands on the ground. Not a brute (steady), a crawler
## (already down) or a hound (sure-footed). The window fits the slowest haymaker swung straight
## again (the stone maul's 1.73 s, the club's 1.51 s; Weapons.swing_seconds) with a little slack:
## at 1.3 s only bare hands and spears could ever follow through (fixed 2026-12-10).
const FOLLOW_UP := 2.0
## Kicked (2026-12-09): a light blow on a crawler at your feet (not once its claw is winding up)
## knocks it back CRAWLER_KICK and holds it reeling CRAWLER_KICK_SECONDS: jab, step, finish.
const CRAWLER_KICK := 0.7
const CRAWLER_KICK_SECONDS := 0.4
## The broken pack (2026-12-09): drop two of a pack and the last one standing bolts: it runs
## HOUND_BOLT_DIST straight away from where its packmate fell, noticing no one, and is gone into
## the dark HOUND_BOLT_SECONDS later. Thin a pack and the fight is won.
const HOUND_BOLT_DOWNS := 2
const HOUND_BOLT_DIST := 30.0
const HOUND_BOLT_SECONDS := 5.0

## Finishing the fallen (see the header): a heavy blow on a walker that is down (is_down: face
## down after a trip, or a crawler) hits this many times as hard.
const GROUND_HEAVY := 2.0

## Only the brain (see the header, owner 2026-12-15). Where a blow lands (zone_of): the aim's
## height on the body from the swinger's camera pitch, and its side from where the aim line
## crosses it. The aim line runs through the action camera's pivot (ActionCamera.PIVOT_HEIGHT
## above the feet, SHOULDER to the side), which is where the reticle points.
const AIM_PIVOT := 1.65 ## ActionCamera.PIVOT_HEIGHT (a unit test keeps them equal)
const AIM_SHOULDER := 0.6 ## ActionCamera.SHOULDER
const AIM_PITCH_MIN := -1.25 ## ActionCamera.PITCH_MIN / PITCH_MAX: a pitch past these is clamped
const AIM_PITCH_MAX := 0.85
## The bands of a standing body, metres above its feet (times KINDS' "tall"): the head from
## HEAD_FROM up (anything over the shoulders is the head: generous, so a blow aimed at the head
## lands there), the legs below LEGS_TO, and between them the trunk: an arm if the line crosses
## more than TRUNK_HALF off its middle, else the chest.
const HEAD_FROM := 1.4
const LEGS_TO := 0.8
const TRUNK_HALF := 0.12
## One down on the ground (is_down: a trip, a crawler) is all low: a blow aimed under DOWN_HEAD
## comes down on its head, one aimed higher only lands across its back.
const DOWN_HEAD := 0.9
## A blow to the head hits this much harder: the brain is the only kill, and a good one ends it.
const HEAD_MULT := 1.5
## A limb comes off once the blows on it pass this share of the kind's hp (an arm, a leg).
const ARM_SHARE := 0.4
const LEG_SHARE := 0.5
## Each arm it has lost takes this share off its blow; with both gone it only bites.
const ARM_LOST_BLOW := 0.35
## The kinds the brain rule covers (the hounds are dogs: they still go down to any blow).
const BRAIN_KINDS := ["walker", "sprinter", "brute", "crawler"]
## The zones, and the bit each limb sets in a walker's `limbs` (the ones it has lost; s2c_gloam
## carries it, WIRE_STRIDE). Left and right are the walker's own.
const ZONES := ["head", "chest", "back", "arm_l", "arm_r", "leg_l", "leg_r"]
const LIMB_BITS := {"arm_l": 1, "arm_r": 2, "leg_l": 4, "leg_r": 8}

## The crawler (see the header).
const CRAWLER_SPEED := 1.0 ## m/s, day or night: a slow drag, but it never stops coming
const CRAWL_HP := 0.5 ## a walker trips into a crawler only at or under this share of its health ...
const CRAWL_CHANCE := 0.5 ## ... and then about half the time
const WEAVE_CRAWLER := 0.12

## Clumsy dead (see the header).
const WEAVE_ANGLE := 0.5 ## rad a walker's heading swings either side of its target
const WEAVE_SPRINTER := 0.18 ## ... a sprinter's
const WEAVE_NEAR := 4.0 ## metres from its target where the weave starts fading (gone at blow_start)
const WEAVE_PERIOD := Vector2(2.4, 4.2) ## seconds per weave, picked per walker
const STUMBLE_EVERY := 16.0 ## mean seconds of chasing between stumbles (hunt, drawn)
const STUMBLE_SECONDS := 0.8
const STUMBLE_SLOW := 0.35 ## of its speed while it lurches
const TRIP_SHARE := 0.3 ## of random stumbles that are a full trip
const TRIP_FALL := 0.75 ## seconds to go over ...
const TRIP_LIE := 1.0 ## ... on the ground ...
const TRIP_GETUP := 1.4 ## ... and back up
const TRIP_SECONDS := TRIP_FALL + TRIP_LIE + TRIP_GETUP
const TRIP_SLIDE := 0.9 ## metres it pitches forward going over (a sprinter twice that)
const CLUMSY_REST := 3.0 ## seconds steady after a stumble or a trip
const SEPARATE := 0.85 ## centre to centre: closer than this, two walkers shoulder apart
const TANGLE := 0.7 ## walking into another this close (ahead of it) tangles its feet ...
const TANGLE_EVERY := 1.5 ## ... about once in this many seconds of contact
const TANGLE_TRIP := 0.45 ## of tangles that are a trip
const BODY_REACH := 0.8 ## walking within this of a downed walker or a body ...
const BODY_EVERY := 0.35 ## ... goes over about once in this many seconds there
const BODY_TRIP := 0.7 ## of those, a trip (else a stumble)
const BODY_SECONDS := 6.0 ## a body put down lies this long (ZombaiView.LIE_SECONDS)

const CLOTH_ITEM := "cloth"
const CLOTH_CHANCE := 0.4
const CLOTH_PITY := 3

const STATES := ["wander", "drawn", "hunt", "grab", "recover", "stagger", "wary", "stumble", "trip"]
## States that are already busy: noise doesn't draw them, a blow doesn't redirect them.
const BUSY := ["hunt", "grab", "recover", "stagger", "stumble", "trip"]
## States in which a walker hasn't seen anyone: wandering, or shuffling toward a noise. The first
## blow on one there is an ambush and lands AMBUSH times as hard (a quiet arrow, a club from
## behind): sneaking up pays.
const UNAWARE := ["wander", "drawn"]
const AMBUSH := 2.0


## A fresh, empty Gloam: {walkers: Array, next_id, rng, rise_at: {player_key: seconds},
## guard_at: {ruin_id: seconds}, downs}. Each walker is {id, kind, pos, yaw, home, hp, state,
## until, target, prey, bound, lonely_since, grab_at, grabs, struck, ruin} (ruin: the id of
## the ruin it guards, or -1; a guard also has ruin_pos and wake, its ruin's wake ring).
static func new_state(seed_extra: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(WorldGen.config().seed) + 409 + seed_extra
	var trips := RandomNumberGenerator.new()
	trips.seed = int(WorldGen.config().seed) + 977 + seed_extra
	return {"walkers": [], "next_id": 0, "rng": rng, "rise_at": {}, "guard_at": {}, "downs": 0, "wave_round": 0,
		"trip_rng": trips, "clumsy": true, "bodies": [], "trips": 0, "stumbles": 0}


## --- Night rounds ---

## Seconds since nightfall (WorldClock.NIGHT_START) at `world_seconds`, or -1.0 when it isn't
## night.
static func night_elapsed(world_seconds: float) -> float:
	if not WorldClock.is_night(world_seconds):
		return -1.0
	return fposmod(WorldClock.day_fraction(world_seconds) - WorldClock.NIGHT_START, 1.0) * WorldClock.DAY_SECONDS


## Which round of the night it is at `world_seconds`: {round, wave, left}. round is 0 by day
## (and wave false), else 1 for the first wave after nightfall, 2 for the next, and so on; wave
## says whether the dead are coming (true) or it's the lull after that round's wave (false);
## left is the seconds until that changes (or until dawn, whichever is first; 0 by day).
static func night_round(world_seconds: float) -> Dictionary:
	var e := night_elapsed(world_seconds)
	if e < 0.0:
		return {"round": 0, "wave": false, "left": 0.0}
	var cycle := ROUND_WAVE + ROUND_LULL
	var n := int(floor(e / cycle))
	var into := e - float(n) * cycle
	var wave := into < ROUND_WAVE
	var left := (ROUND_WAVE - into) if wave else (cycle - into)
	left = minf(left, WorldClock.seconds_until_next_phase(world_seconds))
	return {"round": n + 1, "wave": wave, "left": maxf(left, 0.0)}


## How many more walkers round `n` allows about each player than an ordinary night.
static func round_bonus(n: int) -> int:
	return clampi((n - 1) * ROUND_CAP_STEP, 0, ROUND_CAP_MAX)


## One line for the server log when a wave starts or ends ("" when `r` is day).
static func describe_round(r: Dictionary) -> String:
	var n := int(r.get("round", 0))
	if n <= 0:
		return ""
	if bool(r.wave):
		return "night round %d: the dead are rising (%d about each player, %ds)" % [n, PER_PLAYER_NIGHT + round_bonus(n), roundi(float(r.left))]
	return "night round %d is over: a lull (%ds)" % [n, roundi(float(r.left))]


## Whether a player who came ashore at `ashore_pos` at `ashore_at` (seconds; -INF when they
## never did or the grace was ended) and now stands at `pos` is still in their safe first
## minute: under ASHORE_GRACE seconds since, and within ASHORE_RADIUS of the landing.
static func in_grace(ashore_pos: Vector3, ashore_at: float, pos: Vector3, now: float) -> bool:
	return grace_left(ashore_pos, ashore_at, pos, now) > 0.0


## Seconds of the safe first minute left (0 once over), as in_grace counts it.
static func grace_left(ashore_pos: Vector3, ashore_at: float, pos: Vector3, now: float) -> float:
	if not is_finite(ashore_at) or now < ashore_at:
		return 0.0
	if _flat(pos).distance_to(_flat(ashore_pos)) > ASHORE_RADIUS:
		return 0.0
	return maxf(0.0, ASHORE_GRACE - (now - ashore_at))


## Whether `p` (a player as step gets them) is in their safe first minute.
static func ashore(p: Dictionary) -> bool:
	return p.has("ashore")


## Whether (x, z) is inside the safe ring of anyone in their first minute ashore.
static func near_landing(x: float, z: float, players: Array) -> bool:
	for p in players:
		if ashore(p) and Vector2(x - p.ashore.x, z - p.ashore.z).length() < ASHORE_RADIUS:
			return true
	return false


static func max_hp(kind: String) -> float:
	return float(KINDS.get(kind, KINDS.walker).hp)


static func radius(kind: String) -> float:
	return float(KINDS.get(kind, KINDS.walker).radius)


static func grab_damage(kind: String) -> float:
	return float(KINDS.get(kind, KINDS.walker).grab_damage)


static func speed(night: bool) -> float:
	return NIGHT_SPEED if night else DAY_SPEED


static func sight(night: bool) -> float:
	return SIGHT_NIGHT if night else SIGHT_DAY


static func _kind(kind: String) -> Dictionary:
	return KINDS.get(kind, KINDS.walker)


## Seconds kind's blow winds up before it closes (the walker's grab 0.9, the sprinter's swipe 0.45).
static func windup_seconds(kind: String) -> float:
	return float(_kind(kind).windup)


static func blow_start(kind: String) -> float:
	return float(_kind(kind).start)


static func blow_reach(kind: String) -> float:
	return float(_kind(kind).reach)


static func blow_recover(kind: String) -> float:
	return float(_kind(kind).recover)


## The least heavy blow that breaks kind's windup.
static func poise(kind: String) -> float:
	return float(_kind(kind).poise)


## How fast walker `w` closes on a player or a noise.
static func speed_of(w: Dictionary, night: bool) -> float:
	match str(w.kind):
		"sprinter":
			return SPRINTER_SPEED
		"brute":
			return BRUTE_NIGHT_SPEED if night else BRUTE_DAY_SPEED
		"crawler":
			return CRAWLER_SPEED
		"hound":
			return HOUND_CIRCLE_SPEED if circling(w) else HOUND_SPEED
	return speed(night)


## Whether hound `w` is out on the ring round its prey (not running in, not darting).
static func circling(w: Dictionary) -> bool:
	return str(w.kind) == "hound" and bool(w.get("ringed", false)) and not bool(w.get("darting", false))


## Whether no blow staggers kind (the brute): a heavy only turns it on you.
static func steady(kind: String) -> bool:
	return bool(_kind(kind).get("steady", false))


## Whether kind's blow crushes a raised guard (the brute's slam): CRUSH_SHARE blocked, guard down.
static func crushes(kind: String) -> bool:
	return bool(_kind(kind).get("crush", false))


## Whether kind is the night's own and crumbles at dawn (sprinters and brutes in the open; a
## ruin's guard stays with its ruin).
static func of_the_night(w: Dictionary) -> bool:
	return str(w.get("was", w.kind)) in ["sprinter", "brute", "hound"] and int(w.bound) < 0 and int(w.get("ruin", -1)) < 0


## How far off walker `w` notices someone.
static func sight_of(w: Dictionary, night: bool) -> float:
	match str(w.kind):
		"sprinter":
			return SPRINTER_SIGHT
		"hound":
			return HOUND_SIGHT
	return sight(night)


static func lose_of(w: Dictionary) -> float:
	match str(w.kind):
		"sprinter":
			return SPRINTER_LOSE
		"hound":
			return HOUND_LOSE
	return LOSE_RADIUS


static func kind_index(kind: String) -> int:
	return maxi(KIND_ORDER.find(kind), 0)


## Sprinters within CRUMBLE_RADIUS of `pos`.
static func sprinters_near(state: Dictionary, pos: Vector3) -> int:
	return kind_near(state, pos, "sprinter")


## Walkers of `kind` within CRUMBLE_RADIUS of `pos`.
static func kind_near(state: Dictionary, pos: Vector3, kind: String) -> int:
	var n := 0
	for w in state.walkers:
		if str(w.kind) == kind and _flat(w.pos).distance_to(_flat(pos)) <= CRUMBLE_RADIUS:
			n += 1
	return n


static func count(state: Dictionary) -> int:
	return state.walkers.size()


static func get_by_id(state: Dictionary, id: int) -> Dictionary:
	for w in state.walkers:
		if int(w.id) == id:
			return w
	return {}


## Raises a walker at `pos` (ground height from Terrain). `bound` >= 0 ties it to one
## player (the /gloam dev command): it only ever hunts them. Returns the new walker.
static func rise(state: Dictionary, pos: Vector3, now: float, bound: int = -1, kind: String = "walker") -> Dictionary:
	var p := Vector3(pos.x, Terrain.height(pos.x, pos.z), pos.z)
	var w := {
		"id": int(state.next_id), "kind": kind, "pos": p, "yaw": 0.0, "home": p,
		"hp": max_hp(kind), "state": "wander", "until": now, "target": p, "prey": -1,
		"bound": bound, "lonely_since": -1.0, "grab_at": 0.0, "grabs": 0, "struck": 0, "ruin": -1,
	}
	state.next_id = int(state.next_id) + 1
	state.walkers.append(w)
	return w


## A noise at `pos` (a swing landing, a gather finishing): every walker within `radius` that
## isn't hunting or mid-grab shambles towards it. Returns the ids it drew.
static func noise(state: Dictionary, pos: Vector3, now: float, radius: float = NOISE_RADIUS) -> Array:
	var drawn: Array = []
	for w in state.walkers:
		if str(w.state) in BUSY or now < float(w.get("bolting_until", -INF)):
			continue # (the last of a broken pack, bolting, hears nothing: it would come back in)
		if _flat(w.pos).distance_to(_flat(pos)) <= radius:
			w.state = "drawn"
			w.target = pos
			w.until = now
			drawn.append(int(w.id))
	return drawn


## One tick. `players` is an Array of {id: int, pos: Vector3, ashore?: Vector3} (ashore only
## while the player is in their safe first minute: in_grace); `fires` an Array of Vector3
## (lit campfires and torches). Returns {grabs: [{walker, player, damage}], missed: [walker
## ids whose grab closed on air], crumbled: [ids]}.
static func step(state: Dictionary, players: Array, fires: Array, now: float, dt: float, night: bool) -> Dictionary:
	var out := {"grabs": [], "missed": [], "crumbled": [], "bashes": []}
	var keep: Array = []
	var packs_busy := {} # pack id -> a packmate is darting or biting: the rest keep circling
	for w in state.walkers:
		if str(w.kind) == "hound" and (bool(w.get("darting", false)) or str(w.state) in ["grab", "recover"]):
			packs_busy[int(w.get("pack", -1))] = true
	var flanks := _flanks(state, players)
	for w in state.walkers:
		w.flank = float(flanks.get(int(w.id), 0.0))
	for w in state.walkers:
		if _crumbles(w, players, now) or (not night and of_the_night(w)) or now >= float(w.get("bolting_until", INF)):
			out.crumbled.append(int(w.id)) # (a sprinter or a brute in the open is the night's: gone at dawn)
			continue
		keep.append(w)
		if str(w.kind) == "hound":
			w.pack_busy = packs_busy.has(int(w.get("pack", -1)))
		_think(w, players, now, night, out)
		if str(w.kind) == "hound" and (bool(w.get("darting", false)) or str(w.state) in ["grab", "recover"]):
			packs_busy[int(w.get("pack", -1))] = true # the rest of the pack waits its turn
		_move(w, fires, dt, night, now)
	state.walkers = keep
	_knock_into(state, now)
	_crowd(state, now, dt)
	return out


## They come round you: walker id -> the angle (rad, signed) each one hunting a player turns off
## its line (FLANK_ANGLE), for all but the nearest to that player. Only the unbound walkers,
## sprinters and brutes hunting someone in `players`.
static func _flanks(state: Dictionary, players: Array) -> Dictionary:
	var by_prey := {}
	for w in state.walkers:
		if not str(w.state) in ["hunt", "grab", "recover", "stagger"] or int(w.get("prey", -1)) < 0 \
				or (int(w.bound) >= 0 and not bool(w.get("flanks", false))) or str(w.kind) in ["hound", "crawler"]:
			continue # (one already on you holds its place in the ranking: the rest keep their sides)
		var prey := _player(players, int(w.prey))
		if prey.is_empty():
			continue
		if not by_prey.has(int(w.prey)):
			by_prey[int(w.prey)] = []
		by_prey[int(w.prey)].append([_flat(w.pos).distance_to(_flat(prey.pos)), int(w.id), str(w.state) == "hunt"])
	var out := {}
	for pid in by_prey:
		var near: Array = by_prey[pid]
		near.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		for r in range(1, near.size()):
			if not bool(near[r][2]):
				continue
			var side := 1.0 if r % 2 == 1 else -1.0
			out[int(near[r][1])] = side * minf(FLANK_ANGLE * (1.0 + float((r - 1) / 2)), FLANK_MAX)
	return out


## Whether walker `w` has had nobody within CRUMBLE_RADIUS for CRUMBLE_SECONDS (a bound
## walker whose player left goes at once).
static func _crumbles(w: Dictionary, players: Array, now: float) -> bool:
	if int(w.bound) >= 0:
		return _player(players, int(w.bound)).is_empty()
	var near := false
	for p in players:
		if _flat(w.pos).distance_to(_flat(p.pos)) <= CRUMBLE_RADIUS or _guards_near(w, p.pos):
			near = true
			break
	if near:
		w.lonely_since = -1.0
		return false
	if float(w.lonely_since) < 0.0:
		w.lonely_since = now
	return now - float(w.lonely_since) >= CRUMBLE_SECONDS


static func _player(players: Array, id: int) -> Dictionary:
	for p in players:
		if int(p.id) == id:
			return p
	return {}


## Who walker `w` may hunt: everyone, or only its bound player.
static func _candidates(w: Dictionary, players: Array) -> Array:
	if int(w.bound) < 0:
		return players
	var p := _player(players, int(w.bound))
	return [] if p.is_empty() else [p]


static func _think(w: Dictionary, players: Array, now: float, night: bool, out: Dictionary) -> void:
	var cands := _candidates(w, players)
	match str(w.state):
		"stagger", "recover", "stumble", "trip":
			var crawls := str(w.state) == "trip" and bool(w.get("crawl", false)) \
				and now >= float(w.get("tripped_at", now)) + TRIP_FALL + TRIP_LIE
			if now < float(w.until) and not crawls:
				return
			if str(w.state) in ["stumble", "trip"]:
				w.steady_until = now + CLUMSY_REST
			if str(w.kind) == "hound":
				w.darting = false # back out to the ring after a bite, a miss or a blow
				w.ringed = false
				w.dart_at = now + _dart_gap(w, now)
			if str(w.state) == "trip" and bool(w.get("crawl", false)):
				if not w.has("was"):
					w.was = str(w.kind) # a sprinter or brute on the ground is still the night's
				w.kind = "crawler" # its legs are gone: it never gets up, it drags itself on
				w.erase("crawl")
			w.state = "hunt" if int(w.prey) >= 0 else ("drawn" if bool(w.get("was_drawn", false)) else "wander")
		"grab":
			if int(w.get("bash", -1)) >= 0:
				# Building 5: the blow lands on the piece in its way (the server takes the hit points).
				if now < float(w.grab_at):
					return
				w.state = "recover"
				w.until = now + blow_recover(str(w.kind))
				out.bashes.append({"walker": int(w.id), "piece": int(w.bash)})
				w.bash = -1
				return
			var prey := _player(cands, int(w.prey))
			if now < float(w.grab_at):
				if not prey.is_empty() and float(w.grab_at) - now > GRAB_COMMIT:
					w.yaw = _yaw_to(w.pos, prey.pos) # (in its last GRAB_COMMIT it's committed: it lunges where you were)
				return
			w.state = "recover"
			w.until = now + blow_recover(str(w.kind))
			if not prey.is_empty() and _flat(w.pos).distance_to(_flat(prey.pos)) <= blow_reach(str(w.kind)) \
					and BuildPieces.between(w.pos, prey.pos) < 0:
				w.grabs = int(w.grabs) + 1
				out.grabs.append({"walker": int(w.id), "player": int(prey.id), "damage": blow_damage(w)})
			else:
				out.missed.append(int(w.id))
			return
	# Hunting: keep after the prey until it is out of reach of the senses.
	if str(w.state) == "hunt":
		var prey := _player(cands, int(w.prey))
		if not prey.is_empty() and int(w.bound) < 0 and ashore(prey):
			prey = {} # they came to somewhere quiet (a knock-down): it lost them
		if prey.is_empty() or _flat(w.pos).distance_to(_flat(prey.pos)) > lose_of(w):
			w.state = "drawn" if not prey.is_empty() else "wander"
			w.target = prey.pos if not prey.is_empty() else w.home
			w.prey = -1
		else:
			w.target = prey.pos
			var fl := float(w.get("flank", 0.0))
			var off := _flat(w.pos) - _flat(prey.pos)
			if fl != 0.0 and off.length() > blow_start(str(w.kind)) + FLANK_CLOSE:
				# They come round you: aim for a point turned off its line round the prey.
				var side := off.normalized().rotated(fl) * maxf(off.length() * FLANK_SHRINK, blow_start(str(w.kind)) + 0.5)
				w.target = Vector3(prey.pos.x + side.x, prey.pos.y, prey.pos.z + side.y)
			if str(w.kind) == "hound":
				_hound_hunt(w, prey, now)
				if not bool(w.get("darting", false)):
					return
			if _flat(w.pos).distance_to(_flat(prey.pos)) <= blow_start(str(w.kind)):
				w.darting = false
				var wall := BuildPieces.between(w.pos, prey.pos)
				if wall >= 0:
					if BuildPieces.bash_damage(str(w.kind), BuildPieces.placed_piece(wall)) > 0.0:
						_start_bash(w, wall, now) # you are behind a wall: it beats on that
					return # behind stone it can't hurt, it can only stand and wait
				w.bash = -1
				w.state = "grab"
				w.grab_at = now + windup_seconds(str(w.kind))
				w.yaw = _yaw_to(w.pos, prey.pos)
			return
	if now < float(w.get("bolting_until", -INF)):
		return # the last of a broken pack: running for it, it sees no one (HOUND_BOLT_DOWNS)
	# Not hunting: anyone close enough to see? (Not someone in their first minute ashore,
	# unless this is a bound test walker.)
	var noticed := cands if int(w.bound) >= 0 else cands.filter(func(p): return not ashore(p))
	var seen := _nearest_seen(w, noticed, night)
	if not seen.is_empty():
		w.state = "hunt"
		w.prey = int(seen.id)
		w.target = seen.pos
		return
	if str(w.state) == "drawn" and _flat(w.pos).distance_to(_flat(w.target)) < 1.0:
		w.state = "wander" # nothing here: it lingers where the noise was (a guard goes home)
		if int(w.get("ruin", -1)) < 0:
			w.home = w.pos
	if str(w.state) == "wander" and bool(w.get("mouth", false)):
		w.target = w.home # the barrow's dead holds its doorway
		if _flat(w.pos).distance_to(_flat(w.home)) < 0.35:
			w.target = w.pos
			w.yaw = float(w.get("mouth_yaw", w.yaw)) # back in the doorway, it looks out again
		return
	if str(w.state) == "wander" and now >= float(w.until):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([int(w.id), int(now * 10.0)])
		var a := rng.randf() * TAU
		var r := rng.randf() * WANDER_RADIUS
		w.target = Vector3(w.home.x + cos(a) * r, 0.0, w.home.z + sin(a) * r)
		w.until = now + rng.randf_range(4.0, 9.0)


## A hunting hound's plan: run in to its ring (HOUND_RING) round `prey`, then circle it
## (target a point HOUND_ORBIT_AHEAD round the ring, its own way round) until its next dart is
## due and no packmate is darting or biting (pack_busy); then it darts straight in for the bite
## (the plain hunt from there). After a bite or a miss it goes back out to the ring.
static func _hound_hunt(w: Dictionary, prey: Dictionary, now: float) -> void:
	var d := _flat(w.pos) - _flat(prey.pos)
	if bool(w.get("darting", false)):
		return
	if not bool(w.get("ringed", false)):
		if d.length() > HOUND_RING + 0.6:
			return # still running in
		if d.length() < HOUND_RING - 0.6:
			# Just bitten (or missed): it springs back out to the ring, straight away from you.
			var out := d.normalized() if d.length() > 0.01 else Vector2(1, 0)
			w.target = Vector3(prey.pos.x + out.x * HOUND_RING, 0.0, prey.pos.z + out.y * HOUND_RING)
			return
		w.ringed = true
		if not w.has("dart_at"):
			w.dart_at = now + _dart_gap(w, now)
	if now >= float(w.get("dart_at", INF)) and not bool(w.get("pack_busy", false)):
		w.darting = true
		w.ringed = false
		return
	var a := atan2(d.y, d.x) + HOUND_ORBIT_AHEAD * float(w.get("orbit", 1.0))
	w.target = Vector3(prey.pos.x + cos(a) * HOUND_RING, 0.0, prey.pos.z + sin(a) * HOUND_RING)


## Hound `fallen` just went down at `now`: the rest of its pack is cowed (HOUND_COWED). Any
## darting in turns back out to the ring, and none darts again before now + HOUND_COWED. A
## bite already in its windup still comes. Returns how many were cowed.
static func _cow_pack(state: Dictionary, fallen: Dictionary, now: float) -> int:
	var pack := int(fallen.get("pack", -1))
	if pack < 0:
		return 0
	var n := 0
	for o in state.walkers:
		if str(o.kind) != "hound" or int(o.get("pack", -1)) != pack or o == fallen:
			continue
		if bool(o.get("darting", false)):
			o.darting = false
			o.ringed = false # it springs back out (_hound_hunt)
		o.dart_at = maxf(float(o.get("dart_at", 0.0)), now + HOUND_COWED)
		o.cowed_until = now + HOUND_COWED
		n += 1
	state.cowed = int(state.get("cowed", 0)) + n
	if not state.has("pack_downs"):
		state.pack_downs = {}
	state.pack_downs[pack] = int(state.pack_downs.get(pack, 0)) + 1
	if n == 0 or (n == 1 and int(state.pack_downs[pack]) >= HOUND_BOLT_DOWNS):
		state.pack_downs.erase(pack) # the pack is done with: gone, or its last one bolts
	if n == 1 and not state.pack_downs.has(pack):
		for o in state.walkers:
			if str(o.kind) == "hound" and int(o.get("pack", -1)) == pack and o != fallen:
				_bolt(state, o, fallen.pos, now)
	return n


## Hound `w`, the last of its pack, bolts from `from` (where its packmate fell): see HOUND_BOLT_DOWNS.
static func _bolt(state: Dictionary, w: Dictionary, from: Vector3, now: float) -> void:
	var away := _flat(w.pos) - _flat(from)
	if away.length() < 0.01:
		away = Vector2(sin(float(w.yaw)), cos(float(w.yaw)))
	away = away.normalized() * HOUND_BOLT_DIST
	w.state = "drawn"
	w.prey = -1
	w.darting = false
	w.ringed = false
	w.target = Vector3(w.pos.x + away.x, 0.0, w.pos.z + away.y)
	w.bolting_until = now + HOUND_BOLT_SECONDS
	state.bolts = int(state.get("bolts", 0)) + 1


## Seconds round the ring before hound `w`'s next dart (HOUND_DART, its own each time).
static func _dart_gap(w: Dictionary, now: float) -> float:
	return lerpf(HOUND_DART.x, HOUND_DART.y, fposmod(float(w.id) * 0.618 + now * 0.37, 1.0))


## The nearest of `players` within `radius` of `pos`, or {}.
## The nearest of `players` that walker `w` (not hunting) notices: anyone within its sight
## ahead (sight_of), only those within SIGHT_BEHIND behind it (sees), anyone at all for a
## bound test walker.
static func _nearest_seen(w: Dictionary, players: Array, night: bool) -> Dictionary:
	if int(w.bound) >= 0 and not w.has("feed"): # (a "/gloam feeding" pack is bound but must still see you)
		return _nearest(w.pos, players, INF)
	var best: Dictionary = {}
	var best_d := INF
	for p in players:
		var d := _flat(w.pos).distance_to(_flat(p.pos))
		if d < best_d and sees(w, p.pos, night, bool(p.get("crouch", false))):
			best_d = d
			best = p
	return best


## Whether walker `w` would notice someone standing at `pos` (the sneak, FRONT_HALF): within
## sight_of ahead of it, by day within SIGHT_BEHIND behind. At night, and for sprinters and
## hounds, all round. Someone `crouched` (Crouch, protocol v28) is noticed only within
## Crouch.sight_share of that sight by the dead a crouch fools; SIGHT_BEHIND stays as it is.
static func sees(w: Dictionary, pos: Vector3, night: bool, crouched: bool = false) -> bool:
	var d := _flat(w.pos).distance_to(_flat(pos))
	var reach := sight_of(w, night)
	if crouched:
		reach *= Crouch.sight_share(str(w.kind), night)
	if d > maxf(reach, SIGHT_BEHIND):
		return false
	if night or str(w.kind) in ["sprinter", "hound"] or d <= SIGHT_BEHIND:
		return true
	return not behind(w, pos)


## Whether `pos` is behind walker `w`: more than FRONT_HALF off the way it faces.
static func behind(w: Dictionary, pos: Vector3) -> bool:
	var off := absf(angle_difference(float(w.yaw), _yaw_to(w.pos, pos)))
	return off > FRONT_HALF


static func _nearest(pos: Vector3, players: Array, radius: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	for p in players:
		var d := _flat(pos).distance_to(_flat(p.pos))
		if d <= radius and d < best_d:
			best_d = d
			best = p
	return best


static func _move(w: Dictionary, fires: Array, dt: float, night: bool, now: float = 0.0) -> void:
	var st := str(w.state)
	if st == "stagger" and now < float(w.get("shove_until", -INF)):
		# Rocked back by a heavy blow: it slides away from the hitter, walls still in the way.
		var step: Vector2 = (w.shove as Vector2) * (float(w.get("shove_m", STAGGER_SHOVE)) / SHOVE_SECONDS) * dt
		_place(w, _flat(w.pos) + step)
		return
	if st in ["grab", "recover", "stagger"]:
		return
	if st in ["stumble", "trip"]:
		_lurch(w, dt, night, now)
		return
	var v := 0.0
	match st:
		"hunt", "drawn":
			v = speed_of(w, night)
		"wander", "wary":
			v = WANDER_SPEED
	var to := _flat(w.target) - _flat(w.pos)
	var stop := blow_start(str(w.kind)) * 0.8 if st == "hunt" and not circling(w) else 0.3
	if to.length() <= stop:
		v = 0.0
	var dir := to.normalized() if to.length() > 0.01 else Vector2.ZERO
	if st in ["hunt", "drawn"] and dir != Vector2.ZERO:
		dir = dir.rotated(-weave(w, now, to.length())) # (yaw = atan2(x, y): +yaw turns the other way round)
		if now < float(w.get("detour_until", -INF)):
			dir = dir.rotated(float(w.get("detour_side", 1.0)) * DETOUR_TURN) # stepping round what's in the way
	# Ember keeps them wary: inside a fire's ring, walk straight out of it; heading into one,
	# stop at its edge.
	for f in fires:
		var from_fire := _flat(w.pos) - _flat(f)
		if from_fire.length() < FIRE_KEEPAWAY:
			dir = from_fire.normalized() if from_fire.length() > 0.01 else Vector2(1, 0)
			v = maxf(v, DAY_SPEED) # backs off briskly
			w.state = "wary"
			break
		var next := _flat(w.pos) + dir * v * dt
		if next.distance_to(_flat(f)) < FIRE_KEEPAWAY:
			v = 0.0
	if st == "wary" and v > 0.0 and fires.all(func(f): return _flat(w.pos).distance_to(_flat(f)) >= FIRE_KEEPAWAY):
		w.state = "wander"
		if int(w.get("ruin", -1)) < 0:
			w.home = w.pos
		w.until = 0.0
	if v <= 0.0 or dir == Vector2.ZERO:
		if dir != Vector2.ZERO:
			w.yaw = atan2(dir.x, dir.y)
		return
	var stride := minf(v * dt, to.length()) if st != "wary" else v * dt
	var was := _flat(w.pos)
	_place(w, was + dir * stride)
	w.yaw = atan2(dir.x, dir.y)
	# Building 5: pushing at something built and getting nowhere, it beats on it (no pathfinding,
	# the plan says): a glancing slide along a wall walks on.
	if st in ["hunt", "drawn"] and stride > 0.005 and (_flat(w.pos) - was).dot(dir) < stride * BASH_STUCK:
		var pid := BuildPieces.blocking(w.pos, dir, MoveSolids.WALKER_RADIUS)
		if pid >= 0 and BuildPieces.bash_damage(str(w.kind), BuildPieces.placed_piece(pid)) > 0.0:
			_start_bash(w, pid, now) # (stone holds against all but a brute)
		else:
			_detour(w, now)


## Walker `w` is walking into something it can't beat down (a workbench, stone, a chest) and getting
## nowhere: it steps round it, turning DETOUR_TURN to one side for DETOUR_SECONDS. Its own side
## first (by id), then the other side if it is still stuck after a detour.
static func _detour(w: Dictionary, now: float) -> void:
	if now < float(w.get("detour_until", -INF)):
		if now - float(w.get("detour_from", now)) > DETOUR_SECONDS * 0.5:
			w.detour_side = -float(w.get("detour_side", 1.0)) # that side is blocked too: try the other
			w.detour_from = now
			w.detour_until = now + DETOUR_SECONDS
		return
	if not w.has("detour_side"):
		w.detour_side = 1.0 if int(w.id) % 2 == 0 else -1.0
	w.detour_from = now
	w.detour_until = now + DETOUR_SECONDS
	w.detours = int(w.get("detours", 0)) + 1


## Walker `w` raises its arms at piece `pid` (BuildPieces), the grab's windup and state, so the
## client draws the same telegraph; the blow lands in Gloam.step's "bashes".
static func _start_bash(w: Dictionary, pid: int, now: float) -> void:
	w.darting = false # (a hound's dart ends at the wall)
	w.state = "grab"
	w.bash = pid
	w.grab_at = now + windup_seconds(str(w.kind))


## Moves walker `w` to the flat point `at`, inside the world, on the ground. It walks round a
## workbench (or a wall) instead of through it, sliding along the side it meets (MoveSolids);
## when that gets it nowhere it beats on the piece in the way (`_move`, Building 5).
static func _place(w: Dictionary, at: Vector2) -> void:
	var y: float = (w.pos as Vector3).y if w.has("pos") else Terrain.height(at.x, at.y)
	var lim := WorldGen.half_size() - 1.0
	var out := MoveSolids.settle(Vector3(clampf(at.x, -lim, lim), y, clampf(at.y, -lim, lim)), y, MoveSolids.WALKER_RADIUS)
	out.x = clampf(out.x, -lim, lim)
	out.z = clampf(out.z, -lim, lim)
	w.pos = out


## Every walker being shoved (STAGGER_SHOVE) that has come up against another walker on its feet
## knocks that one into a stumble, once per shove. Returns the ids knocked.
static func _knock_into(state: Dictionary, now: float) -> Array:
	var knocked: Array = []
	for w in state.walkers:
		if str(w.state) != "stagger" or now >= float(w.get("shove_until", -INF)) or bool(w.get("nudge", false)):
			continue
		var done: Array = w.get("knocked", [])
		for o in state.walkers:
			if o == w or done.has(int(o.id)):
				continue
			var reach := radius(str(w.kind)) + radius(str(o.kind)) + 0.05
			if _flat(w.pos).distance_to(_flat(o.pos)) > reach:
				continue
			done.append(int(o.id))
			if stumble(state, o, now, false):
				knocked.append(int(o.id))
				state.knocks = int(state.get("knocks", 0)) + 1
		w.knocked = done
	return knocked


## --- Clumsy dead ---

## The angle (rad) walker `w`'s heading is turned off the line to its target at `now`, `dist`
## metres away: two slow sines of its own, full out past WEAVE_NEAR and nothing by the time it
## is close enough to raise its arms. A bound test walker walks straight.
static func weave(w: Dictionary, now: float, dist: float) -> float:
	if int(w.get("bound", -1)) >= 0:
		return 0.0
	var id := int(w.id)
	var amp := {"sprinter": WEAVE_SPRINTER, "brute": WEAVE_BRUTE, "crawler": WEAVE_CRAWLER, "hound": 0.0}.get(str(w.kind), WEAVE_ANGLE) as float
	var fade := smoothstep(blow_start(str(w.kind)), WEAVE_NEAR, dist)
	var period := lerpf(WEAVE_PERIOD.x, WEAVE_PERIOD.y, fposmod(float(id) * 0.6180339, 1.0))
	var ph := float(id) * 2.399963
	var s := 0.7 * sin(TAU * now / period + ph) + 0.3 * sin(TAU * now / (period * 0.43) + ph * 1.7)
	return amp * fade * s


## Walker `w` stumbles (`trip` false: a lurch, slowed, still on its feet) or trips (goes over
## face down and gets back up) at `now`. Only from walking; never mid-grab, never while it is
## steady after the last one. Returns whether it did.
static func stumble(state: Dictionary, w: Dictionary, now: float, trip: bool) -> bool:
	var st := str(w.state)
	if str(w.kind) in ["crawler", "hound"]:
		return false # already on the ground (a crawler), or sure-footed (a hound)
	if not st in ["hunt", "drawn", "wander", "stumble"] or (st == "stumble" and not trip):
		return false
	if st != "stumble" and now < float(w.get("steady_until", -INF)):
		return false
	if st != "stumble":
		w.was_drawn = st == "drawn" # what it goes back to when it is up (hunting wins if it has prey)
	w.state = "trip" if trip else "stumble"
	w.tripped_at = now
	if trip and str(w.kind) == "walker" and int(w.bound) < 0 and float(w.hp) <= max_hp("walker") * CRAWL_HP:
		var rng: RandomNumberGenerator = state.get("trip_rng", null)
		if rng != null and rng.randf() < CRAWL_CHANCE:
			_will_crawl(w, now)
	w.until = now + (TRIP_SECONDS if trip else STUMBLE_SECONDS)
	if trip:
		state.trips = int(state.get("trips", 0)) + 1
	else:
		state.stumbles = int(state.get("stumbles", 0)) + 1
	return true


## The overreach (2026-12-09): walker `id`'s grab just closed on air because its prey dodged it
## late (a close call, Dodge.CLOSE_CALL): it lunges after nothing and lurches off balance, a
## stumble as long as its recovery would have been (blow_recover), so a heavy blow now knocks it
## over (strike). Not a hound (sure-footed); a brute (steady) keeps its feet but is buried
## (BRUTE_BURIED). Returns whether it did either.
static func overreach(state: Dictionary, id: int, now: float) -> bool:
	var w := get_by_id(state, id)
	if w.is_empty() or str(w.state) != "recover" or str(w.kind) in ["crawler", "hound"]:
		return false
	if steady(str(w.kind)):
		# Buried (2026-12-09): a brute doesn't lose its feet, but a slam that met only earth
		# leaves its fists in the ground BRUTE_BURIED longer: the window to punish it.
		w.until = float(w.until) + BRUTE_BURIED
		w.buried_until = float(w.until) # Floored: two haymakers before it pulls free put it over
		w.buried = int(w.get("buried", 0)) + 1
		state.buried = int(state.get("buried", 0)) + 1
		_quake(state, w, now)
		return true
	w.was_drawn = false
	w.state = "stumble"
	w.tripped_at = now
	w.until = now + blow_recover(str(w.kind))
	w.overreached = int(w.get("overreached", 0)) + 1
	state.overreaches = int(state.get("overreaches", 0)) + 1
	_claw(state, w, now)
	return true


## Legged: an arrow from a snap shot just struck walker `id` (still standing). A sprinter on
## the run at someone goes down (Legged, above QUAKE_AT). Returns whether it did.
static func legged(state: Dictionary, id: int, now: float) -> bool:
	var w := get_by_id(state, id)
	if w.is_empty() or str(w.kind) != "sprinter" or str(w.state) != "hunt":
		return false
	w.state = "trip"
	w.tripped_at = now
	w.until = now + TRIP_SECONDS
	w.darting = false
	state.legged = int(state.get("legged", 0)) + 1
	return true


## The quake: brute `w`'s slam just met only earth; the others on their feet round where its
## fists landed are thrown down (see QUAKE_AT). Returns their ids (also w.quaked).
static func _quake(state: Dictionary, w: Dictionary, now: float) -> Array:
	var spot := _flat(w.pos) + Vector2(sin(float(w.yaw)), cos(float(w.yaw))) * QUAKE_AT
	var out: Array = []
	for o in state.walkers:
		if o == w or steady(str(o.kind)) or str(o.kind) in ["hound", "crawler"]:
			continue
		if not str(o.state) in ["hunt", "drawn", "wander", "grab", "stagger", "recover", "stumble"]:
			continue
		if _flat(o.pos).distance_to(spot) > QUAKE_RADIUS:
			continue
		o.state = "trip"
		o.tripped_at = now
		o.until = now + TRIP_SECONDS
		o.bash = -1
		out.append(int(o.id))
	w.quaked = out
	state.quakes = int(state.get("quakes", 0)) + out.size()
	return out


## Clawed: walker `w` just overreached; the nearest other within its reach plus CLAW_EXTRA, inside
## CLAW_ARC of its facing, stumbles (see CLAW_EXTRA). Returns that one's id, or -1.
static func _claw(state: Dictionary, w: Dictionary, now: float) -> int:
	var best: Dictionary = {}
	var best_d := blow_reach(str(w.kind)) + CLAW_EXTRA
	var facing := Vector2(sin(float(w.yaw)), cos(float(w.yaw)))
	for o in state.walkers:
		if o == w or steady(str(o.kind)) or str(o.kind) in ["hound", "crawler"]:
			continue
		if not str(o.state) in ["hunt", "drawn", "wander", "grab", "stagger", "recover"]:
			continue
		var off := _flat(o.pos) - _flat(w.pos)
		if off.length() > best_d or off.length() < 0.01 or absf(facing.angle_to(off)) > CLAW_ARC:
			continue
		best = o
		best_d = off.length()
	if best.is_empty():
		return -1
	best.state = "stumble"
	best.tripped_at = now
	best.until = now + STUMBLE_SECONDS
	best.bash = -1
	w.clawed = int(best.id)
	state.claws = int(state.get("claws", 0)) + 1
	return int(best.id)


## The hidden "/gloam trip": walker `id` trips now if it is on its feet and walking. Returns
## whether it did.
static func trip(state: Dictionary, id: int, now: float) -> bool:
	var w := get_by_id(state, id)
	return not w.is_empty() and stumble(state, w, now, true)


## The hidden "/gloam crawl": walker `id` trips now and won't get up: it comes up a crawler.
## Returns whether it went over.
static func cripple(state: Dictionary, id: int, now: float) -> bool:
	var w := get_by_id(state, id)
	if w.is_empty() or str(w.kind) != "walker" or not stumble(state, w, now, true):
		return false
	_will_crawl(w, now)
	return true


## Walker `w`, going over at `now`, won't get up: it lies its TRIP_LIE and then drags itself
## on as a crawler (see _think), with no get-up. (Its trip keeps the full TRIP_SECONDS on the
## wire, so a client times the fall as for any trip.)
static func _will_crawl(w: Dictionary, _now: float) -> void:
	w.crawl = true


## A stumbling walker lurches on slowly along its heading; a tripping one pitches forward as it
## goes over (TRIP_SLIDE through TRIP_FALL, easing out) and then lies where it fell.
static func _lurch(w: Dictionary, dt: float, night: bool, now: float) -> void:
	var fwd := Vector2(sin(float(w.yaw)), cos(float(w.yaw)))
	var t := now - float(w.get("tripped_at", now))
	var step := 0.0
	if str(w.state) == "stumble":
		step = speed_of(w, night) * STUMBLE_SLOW * dt
	elif t < TRIP_FALL:
		var slide := TRIP_SLIDE * (2.0 if str(w.kind) == "sprinter" else 1.0)
		step = slide * 2.0 * (1.0 - t / TRIP_FALL) / TRIP_FALL * dt # d/dt of slide * (1 - (1 - t/F)^2)
	if step > 0.0:
		_place(w, _flat(w.pos) + fwd * step)


## Whether walker `w` is down on the ground (a trip, past going over and before it is up; a
## crawler always: the others go over it).
static func is_down(w: Dictionary, now: float) -> bool:
	if str(w.kind) == "crawler":
		return true
	if str(w.state) != "trip":
		return false
	var t := now - float(w.get("tripped_at", now))
	return t >= TRIP_FALL * 0.6 and t < TRIP_FALL + TRIP_LIE + TRIP_GETUP * 0.5


## The crowd, once a tick after everyone moved: walkers closer than SEPARATE shoulder apart (a
## walker busy with a grab or on the ground holds its spot and the other gives way); then the
## rolls: a random stumble while chasing, a tangle walking into another, a fall over a downed
## walker or a fresh body. Rolls only when state.clumsy (tests turn it off for exact motion).
static func _crowd(state: Dictionary, now: float, dt: float) -> void:
	var walkers: Array = state.walkers
	var n := walkers.size()
	for i in n:
		for j in range(i + 1, n):
			var a: Dictionary = walkers[i]
			var b: Dictionary = walkers[j]
			var d := _flat(b.pos) - _flat(a.pos)
			var gap := d.length()
			if gap >= SEPARATE:
				continue
			var push := (d / gap if gap > 0.001 else Vector2(1, 0).rotated(float(i + j))) * (SEPARATE - gap)
			var a_holds := str(a.state) in ["grab", "recover", "trip"]
			var b_holds := str(b.state) in ["grab", "recover", "trip"]
			if a_holds and b_holds:
				continue
			var share := 0.0 if a_holds else (1.0 if b_holds else 0.5)
			_place(a, _flat(a.pos) - push * share)
			_place(b, _flat(b.pos) + push * (1.0 - share))
	var bodies: Array = (state.get("bodies", []) as Array).filter(func(b): return now - float(b.at) < BODY_SECONDS)
	state.bodies = bodies
	if not bool(state.get("clumsy", true)):
		return
	if not state.has("trip_rng"):
		var r := RandomNumberGenerator.new()
		r.seed = 977
		state.trip_rng = r
	var rng: RandomNumberGenerator = state.trip_rng
	for w in walkers:
		var st := str(w.state)
		if int(w.bound) >= 0 or not st in ["hunt", "drawn", "wander"] or now < float(w.get("steady_until", -INF)) or str(w.kind) in ["crawler", "hound"]:
			continue
		var fwd := Vector2(sin(float(w.yaw)), cos(float(w.yaw)))
		var here := _flat(w.pos)
		# Over the fallen: a walker on the ground, or a fresh body.
		var over := false
		for o in walkers:
			if int(o.id) != int(w.id) and is_down(o, now) and here.distance_to(_flat(o.pos)) <= BODY_REACH:
				over = true
				break
		if not over:
			for b in bodies:
				if here.distance_to(_flat(b.pos)) <= BODY_REACH:
					over = true
					break
		if over and rng.randf() < dt / (BODY_EVERY * (2.0 if st == "wander" else 1.0)):
			stumble(state, w, now, rng.randf() < BODY_TRIP)
			continue
		if st == "wander":
			continue
		# Into another's back: feet tangle.
		var tangled := false
		for o in walkers:
			if int(o.id) == int(w.id) or str(o.state) == "trip":
				continue
			var d := _flat(o.pos) - here
			if d.length() <= TANGLE and d.dot(fwd) > 0.0:
				tangled = true
				break
		if tangled and rng.randf() < dt / TANGLE_EVERY:
			stumble(state, w, now, rng.randf() < TANGLE_TRIP)
			continue
		# Just its own feet.
		if rng.randf() < dt / STUMBLE_EVERY:
			stumble(state, w, now, rng.randf() < TRIP_SHARE)


## --- Being struck ---

## True while walker `w` hasn't seen anyone (UNAWARE): a blow now is an ambush.
static func unaware(w: Dictionary) -> bool:
	return str(w.get("state", "")) in UNAWARE


## Every walker as a hit target for Weapons.targets_hit: [{id: "w<id>", pos, radius}]. The
## string ids keep walkers apart from the grazers' int ids in one swing.
static func targets(state: Dictionary) -> Array:
	var out: Array = []
	for w in state.walkers:
		out.append({"id": target_key(int(w.id)), "pos": w.pos, "radius": radius(str(w.kind))})
	return out


static func target_key(id: int) -> String:
	return "w%d" % id


## The walker id in a target key ("w3" -> 3), or -1.
static func id_of_key(key: Variant) -> int:
	var s := str(key)
	if typeof(key) != TYPE_STRING or not s.begins_with("w") or not s.substr(1).is_valid_int():
		return -1
	return s.substr(1).to_int()


## How tall kind stands against a walker (the bands of zone_of scale with it).
static func tall(kind: String) -> float:
	return float(_kind(kind).get("tall", 1.0))


## Where a blow lands on walker `w` (one of ZONES), swung by a player whose feet are at `from`,
## facing `yaw`, with the camera at `pitch` (ActionCamera's: + looks up) over the `side`
## shoulder (+1 right, -1 left): the reticle's line, from the camera's pivot, at the walker.
## Standing: the head (HEAD_FROM up), a leg (under LEGS_TO), else an arm on the side the line
## crosses, or the chest when it crosses the middle (TRUNK_HALF). Down on the ground
## (is_down): the head when the blow comes in low (DOWN_HEAD), else across its back.
static func zone_of(w: Dictionary, from: Vector3, yaw: float, pitch: float, side: float, now: float) -> String:
	var fwd := Vector2(sin(yaw), cos(yaw))
	var right := Vector2(-cos(yaw), sin(yaw)) # yaw's forward is +z at 0, so its right is -x
	var origin := _flat(from) + right * AIM_SHOULDER * clampf(side, -1.0, 1.0)
	var off := _flat(w.pos) - origin
	var along := maxf(off.dot(fwd), 0.0)
	var p := clampf(pitch, AIM_PITCH_MIN, AIM_PITCH_MAX) if is_finite(pitch) else 0.0
	var h := from.y + AIM_PIVOT + tan(p) * along - float((w.pos as Vector3).y)
	if is_down(w, now):
		return "head" if h < DOWN_HEAD else "back"
	h /= tall(str(w.kind))
	if h >= HEAD_FROM:
		return "head"
	# Where the line crosses it, from its middle, and which of its own sides that is.
	var cross := -off.dot(right)
	var its_left := Vector2(cos(float(w.yaw)), -sin(float(w.yaw)))
	var left := (right * cross).dot(its_left) > 0.0
	if h < LEGS_TO:
		return "leg_l" if left else "leg_r"
	if absf(cross) <= TRUNK_HALF:
		return "chest"
	return "arm_l" if left else "arm_r"


## "left arm" for "arm_l" (logs and the dev command).
static func zone_label(zone: String) -> String:
	var side := " left" if zone.ends_with("_l") else (" right" if zone.ends_with("_r") else "")
	return (side + " " + zone.get_slice("_", 0)).strip_edges()


## The limb zones (LIMB_BITS) set in `bits`, in ZONES order.
static func limbs_in(bits: int) -> Array:
	var out: Array = []
	for z in ZONES:
		if LIMB_BITS.has(z) and bits & int(LIMB_BITS[z]) != 0:
			out.append(z)
	return out


## The limbs walker `w` has lost (LIMB_BITS), 0 for none.
static func limbs_of(w: Dictionary) -> int:
	return int(w.get("limbs", 0))


static func has_lost(w: Dictionary, zone: String) -> bool:
	return limbs_of(w) & int(LIMB_BITS.get(zone, 0)) != 0


## How many arms walker `w` has lost (0, 1 or 2).
static func arms_lost(w: Dictionary) -> int:
	return int(has_lost(w, "arm_l")) + int(has_lost(w, "arm_r"))


## What walker `w`'s blow does: its kind's grab_damage, less ARM_LOST_BLOW for each arm gone.
static func blow_damage(w: Dictionary) -> float:
	return grab_damage(str(w.kind)) * (1.0 - ARM_LOST_BLOW * float(arms_lost(w)))


## How much a limb in `zone` takes before it comes off, for kind.
static func limb_hp(kind: String, zone: String) -> float:
	return max_hp(kind) * (LEG_SHARE if zone.begins_with("leg") else ARM_SHARE)


## A blow of `damage` lands on walker `w`'s limb `zone`. Once the blows there pass limb_hp, the
## limb comes off: an arm takes ARM_LOST_BLOW off its blow (with both gone it can only bite),
## a leg takes it off its feet: it goes over (a trip) and comes up a
## crawler. Returns whether it came off.
static func _wound(state: Dictionary, w: Dictionary, zone: String, damage: float, now: float) -> bool:
	if has_lost(w, zone) or str(w.kind) == "crawler":
		return false
	if not w.has("wounds"):
		w.wounds = {}
	w.wounds[zone] = float(w.wounds.get(zone, 0.0)) + maxf(damage, 0.0)
	if float(w.wounds[zone]) < limb_hp(str(w.kind), zone):
		return false
	w.limbs = limbs_of(w) | int(LIMB_BITS[zone])
	state.severed = int(state.get("severed", 0)) + 1
	if zone.begins_with("leg"):
		# On one leg it can't stand: over it goes, and it drags itself on (_think).
		w.was_drawn = str(w.state) == "drawn"
		w.state = "trip"
		w.tripped_at = now
		w.until = now + TRIP_SECONDS
		w.darting = false
		w.erase("staggered_at")
		_will_crawl(w, now)
		state.trips = int(state.get("trips", 0)) + 1
	return true


## A blow of `damage` from player `by` standing at `from` lands on walker `id`. A heavy blow
## (`stagger`) staggers it; in a grab's windup only one of at least BREAK_POISE does, and
## breaks the grab (a weaker one leaves the grab coming). Any blow turns it on whoever
## struck it. A heavy blow on one that is down hits GROUND_HEAVY as hard. At 0 hp it is gone.
## Returns {down: bool, broke_grab: bool, grounded: bool, swatted: bool, ...} or {} for an unknown id.
## `zone` (zone_of, ZONES) is where it landed: on the brain kinds only a blow to the head takes
## health, and a limb's blows take the limb ("severed" names it). "" is the whole body (a
## swing with no aim: bots and the dev rigs), as before the brain rule.
static func strike(state: Dictionary, id: int, by: int, from: Vector3, now: float, damage: float, stagger: bool, zone: String = "") -> Dictionary:
	var w := get_by_id(state, id)
	if w.is_empty():
		return {}
	w.struck = int(w.struck) + 1
	var grounded := is_down(w, now)
	var ambush := unaware(w)
	var riposte := now < float(w.get("riposte_until", -INF))
	w.erase("riposte_until") # only the first blow
	if grounded and stagger:
		damage *= GROUND_HEAVY # a haymaker on one that's down: the finish
	elif ambush:
		damage *= AMBUSH # it never saw you coming
	elif riposte:
		damage *= RIPOSTE # it's reeling from your parry
		state.ripostes = int(state.get("ripostes", 0)) + 1
	# Only the brain (owner, 2026-12-15): with a zone, a blow anywhere but the head takes no
	# health; on a limb it wounds it until it comes off. A blow to the head hits HEAD_MULT as hard.
	var brain := zone != "" and str(w.kind) in BRAIN_KINDS
	var severed := false
	var was_winding := str(w.state) == "grab" and now < float(w.get("grab_at", -INF))
	var force := damage # how hard it was hit, wherever: a body blow still breaks a grab (poise)
	if brain and zone != "head":
		if LIMB_BITS.has(zone):
			severed = _wound(state, w, zone, damage, now)
		damage = 0.0
	elif brain:
		damage *= HEAD_MULT
		state.head_blows = int(state.get("head_blows", 0)) + 1
	w.hp = maxf(float(w.hp) - maxf(damage, 0.0), 0.0)
	if float(w.hp) <= 0.0:
		state.walkers.erase(w)
		state.downs = int(state.downs) + 1
		if not state.has("bodies"):
			state.bodies = []
		state.bodies.append({"pos": w.pos, "at": now}) # the others can trip over it
		if str(w.kind) == "hound":
			_cow_pack(state, w, now)
		var faltered: Array = _falter(state, w, by, now) if stagger and str(w.kind) != "hound" else []
		return {"down": true, "broke_grab": false, "grounded": grounded, "ambush": ambush, "riposte": riposte, "faltered": faltered, "zone": zone}
	var broke := false
	var swat := false
	var felled := false
	var floored := false
	var check := false
	var kick := false
	var was_after := int(w.get("prey", -1))
	if int(w.bound) < 0 or int(w.bound) == by:
		w.prey = by
	var winding := str(w.state) == "grab" and now < float(w.grab_at)
	# The rescue: winding up on someone else, any haymaker pulls it off them (not a brute).
	var rescue := winding and stagger and was_after >= 0 and was_after != by and not steady(str(w.kind))
	if severed and zone.begins_with("leg"):
		broke = was_winding # its leg went from under it: it's going over (_wound), the grab with it
		felled = true
	elif str(w.state) == "trip":
		pass # on the ground: it takes the blow where it lies and gets up in its own time
	elif str(w.state) == "stumble" and stagger:
		w.steady_until = -INF
		stumble(state, w, now, true) # caught off balance: a heavy blow puts it over
	elif stagger and winding and force < poise(str(w.kind)) and not rescue:
		pass # bare hands (or any blow on a brute): it shrugs the haymaker off and the blow still comes
	elif stagger and steady(str(w.kind)) and str(w.state) == "recover" and now < float(w.get("buried_until", -INF)):
		if now - float(w.get("staggered_at", -INF)) <= FOLLOW_UP:
			# Floored (2026-12-10): the second haymaker while its fists are still in the dirt.
			felled = true
			floored = true
			w.erase("staggered_at")
			w.erase("buried_until")
			w.was_drawn = false
			w.state = "trip"
			w.tripped_at = now
			w.until = now + TRIP_SECONDS
			state.trips = int(state.get("trips", 0)) + 1
			state.floored = int(state.get("floored", 0)) + 1
		else:
			w.staggered_at = now # it doesn't rock back, but the next one in rhythm floors it
	elif stagger and steady(str(w.kind)):
		if not str(w.state) in ["grab", "recover"]:
			w.state = "hunt" # a brute doesn't rock back: it only turns on you
			w.target = from
	elif stagger and not rescue and not str(w.kind) in ["crawler", "hound"] \
			and now - float(w.get("staggered_at", -INF)) <= FOLLOW_UP and str(w.state) != "trip":
		# Followed through (2026-12-10): it was still reeling from your last haymaker: over it goes.
		broke = winding
		felled = true
		w.erase("staggered_at")
		w.was_drawn = false
		w.state = "trip"
		w.tripped_at = now
		w.until = now + TRIP_SECONDS
		state.trips = int(state.get("trips", 0)) + 1
		state.follow_throughs = int(state.get("follow_throughs", 0)) + 1
	elif stagger:
		broke = winding
		w.staggered_at = now
		if rescue:
			state.rescues = int(state.get("rescues", 0)) + 1
		w.state = "stagger"
		w.until = now + STAGGER_SECONDS
		_shove(w, from, now, STAGGER_SHOVE)
	elif str(w.kind) == "hound" and (winding or bool(w.get("darting", false))):
		# Swatted (2026-12-09): any blow, a quick jab too, on a hound darting in or about to
		# bite turns it away: the bite is off and it springs back out to its ring.
		broke = winding
		swat = true
		w.state = "recover"
		w.until = now + HOUND_SWAT
		w.darting = false
		w.ringed = false
		w.dart_at = now + HOUND_SWAT + _dart_gap(w, now)
		state.swats = int(state.get("swats", 0)) + 1
	elif str(w.kind) == "sprinter" and winding and not stagger:
		# Checked (2026-12-10): a jab as it winds up its swipe knocks it off its line.
		broke = true
		check = true
		w.state = "stagger" # reels back (_shove moves only a staggered one)
		w.until = now + SPRINTER_CHECK
		w.target = from
		_shove(w, from, now, SPRINTER_CHECK_SHOVE)
		w.riposte_until = now + SPRINTER_CHECK_RIPOSTE # off its line: the next blow punishes it
		state.checks = int(state.get("checks", 0)) + 1
	elif str(w.kind) == "crawler" and not str(w.state) in ["grab", "recover", "stagger"]:
		# Kicked (2026-12-09): a jab knocks a crawler back off your ankles (its claw, once
		# raised, still comes: kick it before that).
		kick = true
		w.state = "stagger"
		w.until = now + CRAWLER_KICK_SECONDS
		w.target = from
		_shove(w, from, now, CRAWLER_KICK)
		state.kicks = int(state.get("kicks", 0)) + 1
	elif str(w.kind) == "walker" and str(w.state) in ["hunt", "drawn", "wander", "wary"] and now >= float(w.get("jab_ok_at", -INF)):
		# The jab's hitch (JAB_HITCH): knocked back a step, then on at you again.
		w.jab_ok_at = now + JAB_EVERY
		w.state = "stagger"
		w.until = now + JAB_HITCH
		w.target = from
		_shove(w, from, now, JAB_SHOVE)
		w.nudge = true # a jab's step back never knocks the one behind over (_knock_into)
		state.hitches = int(state.get("hitches", 0)) + 1
	elif not str(w.state) in ["grab", "recover", "stagger", "stumble"] and now >= float(w.get("bolting_until", -INF)):
		w.state = "hunt"
		w.target = from
	return {"down": false, "broke_grab": broke, "grounded": grounded, "ambush": ambush, "riposte": riposte, "rescued": was_after if rescue and broke else -1, "swatted": swat, "kicked": kick, "felled": felled, "floored": floored, "checked": check, "zone": zone, "severed": zone if severed else ""}


## They falter: walker `fallen` was just put down by a heavy blow from player `by`; the others
## hunting `by` within FALTER_RADIUS of it flinch (see FALTER_SECONDS). Returns their ids.
static func _falter(state: Dictionary, fallen: Dictionary, by: int, now: float) -> Array:
	var out: Array = []
	for o in state.walkers:
		if str(o.state) != "hunt" or int(o.get("prey", -1)) != by or steady(str(o.kind)) or str(o.kind) in ["hound", "crawler"]:
			continue
		if _flat(o.pos).distance_to(_flat(fallen.pos)) > FALTER_RADIUS:
			continue
		o.state = "stagger"
		o.until = now + FALTER_SECONDS
		out.append(int(o.id))
	state.falters = int(state.get("falters", 0)) + out.size()
	return out


## Walker `id`'s grab was parried at `now` (Guard.parries): it reels back, staggered for
## PARRY_STAGGER instead of its usual recovery. Returns false for an unknown id.
## With `from` (the parrier's position) it is also rocked back PARRY_SHOVE from there.
static func parried(state: Dictionary, id: int, now: float, from: Variant = null) -> bool:
	var w := get_by_id(state, id)
	if w.is_empty():
		return false
	w.state = "stagger"
	w.until = now + PARRY_STAGGER
	w.parried = int(w.get("parried", 0)) + 1
	w.riposte_until = now + PARRY_STAGGER
	if str(w.kind) == "sprinter":
		# Tumbled (2026-12-09): a sprinter's whole body is in its swipe, so a parry throws it
		# off its feet: down on the ground for TRIP_SECONDS, open to the finish (GROUND_HEAVY).
		w.state = "trip"
		w.tripped_at = now
		w.until = now + TRIP_SECONDS
		state.tumbles = int(state.get("tumbles", 0)) + 1
		return true
	if from is Vector3 and not steady(str(w.kind)):
		_shove(w, from, now, PARRY_SHOVE)
	return true


## Starts walker `w` sliding `metres` away from `from` over SHOVE_SECONDS (_move), knocking
## anyone it backs into once (_knock_into).
static func _shove(w: Dictionary, from: Vector3, now: float, metres: float) -> void:
	var away := _flat(w.pos) - _flat(from)
	w.shove = away.normalized() if away.length() > 0.01 else Vector2(sin(float(w.yaw)), cos(float(w.yaw))) * -1.0
	w.shove_m = metres
	w.shove_until = now + SHOVE_SECONDS
	w.erase("knocked")
	w.erase("nudge")


## --- Rising near players ---

## How many walkers may be about player `p` (one of `players`): PER_PLAYER (day or night),
## plus CROWD_BONUS for each other player within CROWD_RADIUS, so a band draws more than a
## lone traveller, but a crowd's cap is shared (counted over walkers near any of them).
static func cap_near(p: Dictionary, players: Array, night: bool) -> int:
	var crowd := 0
	for o in players:
		if int(o.id) != int(p.id) and _flat(o.pos).distance_to(_flat(p.pos)) <= CROWD_RADIUS:
			crowd += 1
	return (PER_PLAYER_NIGHT if night else PER_PLAYER_DAY) + crowd * CROWD_BONUS


## Walkers within CRUMBLE_RADIUS of `pos` (the ones that count against a player's cap).
## A ruin's guards count for everyone near that ruin, wherever on its pad they stand.
static func count_near(state: Dictionary, pos: Vector3) -> int:
	var n := 0
	for w in state.walkers:
		if _flat(w.pos).distance_to(_flat(pos)) <= CRUMBLE_RADIUS or _guards_near(w, pos):
			n += 1
	return n


## Whether `w` guards a ruin whose wake ring (pad radius + GUARD_WAKE) `pos` stands in. A
## guard stays while anyone is that near its ruin, even on the far side of a big pad.
static func _guards_near(w: Dictionary, pos: Vector3) -> bool:
	if int(w.get("ruin", -1)) < 0:
		return false
	return _flat(w.ruin_pos).distance_to(_flat(pos)) <= float(w.wake)


## Rise attempts for every player who is due one (RISE_EVERY_DAY / _NIGHT apart, per player):
## a walker rises RISE_MIN..RISE_MAX from them on dry, standable ground, never within
## SAFE_RADIUS of the world's spawn and never closer than RISE_MIN to any player, while the
## walkers about them are under cap_near and the world under MAX_WALKERS. Returns the new
## walkers' ids.
##
## `rounds` is night_round() at the world's time, or {} for the plain night and day rules (the
## unit tests' and /gloam's world). In a round's lull nothing rises in the open; in its wave
## rises come every RISE_EVERY_WAVE, the cap grows by round_bonus, and when a new wave starts
## every player's next rise is brought forward to within WAVE_ARRIVE seconds.
static func rise_near_players(state: Dictionary, players: Array, now: float, night: bool, rounds: Dictionary = {}) -> Array:
	var rng: RandomNumberGenerator = state.rng
	var risen: Array = rise_at_ruins(state, players, now, night, Ruins.all())
	if night:
		risen.append_array(rise_at_feeding_grounds(state, players, now, feeding_grounds()))
	var n := int(rounds.get("round", 0)) if night else 0
	var wave := n > 0 and bool(rounds.get("wave", false))
	var every := RISE_EVERY_WAVE if wave else (RISE_EVERY_NIGHT if night else RISE_EVERY_DAY)
	var bonus := round_bonus(n) if wave else 0
	var arriving := wave and int(state.get("wave_round", 0)) != n
	state.wave_round = n if wave else 0
	for p in players:
		var key := str(p.id)
		if not state.rise_at.has(key):
			state.rise_at[key] = now + every * rng.randf_range(0.5, 1.0) # nobody is met by one on login
			continue
		if arriving:
			state.rise_at[key] = now + WAVE_ARRIVE * rng.randf_range(0.2, 1.0) # staggered, so a band isn't met all at once
		if n > 0 and not wave:
			continue # the lull: nothing new in the open; rise_at stays as it is for the next wave
		if now < float(state.rise_at[key]) or ashore(p):
			continue # first minute ashore: nothing rises for them (rise_spot keeps others' off too)
		state.rise_at[key] = now + every
		if count(state) >= MAX_WALKERS or count_near(state, p.pos) >= cap_near(p, players, night) + bonus:
			continue
		var spot := rise_spot(p.pos, players, rng)
		if spot == Vector3.INF:
			continue
		var kind := "walker"
		if wave and n >= SPRINTER_ROUND and sprinters_near(state, p.pos) < SPRINTER_NEAR and rng.randf() < SPRINTER_CHANCE:
			kind = "sprinter"
		elif wave and n >= BRUTE_ROUND and kind_near(state, p.pos, "brute") < BRUTE_NEAR and rng.randf() < BRUTE_CHANCE:
			kind = "brute"
		elif wave and n >= HOUND_ROUND and kind_near(state, p.pos, "hound") == 0 and rng.randf() < HOUND_CHANCE \
				and count_near(state, p.pos) + HOUND_PACK <= cap_near(p, players, night) + bonus:
			risen.append_array(rise_pack(state, spot, now, players))
			continue
		risen.append(int(rise(state, spot, now, -1, kind).id))
		if kind == "sprinter" and rng.randf() < SPRINTER_PAIR and sprinters_near(state, p.pos) < SPRINTER_NEAR \
				and count(state) < MAX_WALKERS and count_near(state, p.pos) < cap_near(p, players, night) + bonus:
			var a := rng.randf() * TAU
			var x := spot.x + cos(a) * SPRINTER_PAIR_GAP
			var z := spot.z + sin(a) * SPRINTER_PAIR_GAP
			if may_rise_at(x, z, players, WorldGen.spawn_point()):
				risen.append(int(rise(state, Vector3(x, 0.0, z), now, -1, "sprinter").id)) # a pair
	# Forget players who left.
	for key in state.rise_at.keys():
		var here := false
		for p in players:
			if str(p.id) == key:
				here = true
				break
		if not here:
			state.rise_at.erase(key)
	return risen


## A hound pack rises about `spot`: HOUND_PACK hounds a HOUND_PACK_GAP apart where the ground
## allows (at least the first), sharing a pack id, each circling its own way. Inside
## MAX_WALKERS. Returns their ids.
static func rise_pack(state: Dictionary, spot: Vector3, now: float, players: Array, bound: int = -1) -> Array:
	var ids: Array = []
	var pack := -1
	for i in HOUND_PACK:
		if count(state) >= MAX_WALKERS:
			break
		var a := TAU * float(i) / float(HOUND_PACK)
		var at := spot if i == 0 else spot + Vector3(cos(a) * HOUND_PACK_GAP, 0.0, sin(a) * HOUND_PACK_GAP)
		if i > 0 and bound < 0 and not may_rise_at(at.x, at.z, players, WorldGen.spawn_point()):
			continue
		var w := rise(state, at, now, bound, "hound")
		if pack < 0:
			pack = int(w.id)
		w.pack = pack
		w.orbit = 1.0 if i % 2 == 0 else -1.0
		ids.append(int(w.id))
	return ids


## --- Ruin guards ---

## Brutes guarding ruin `ruin_id`.
static func _brutes_of(state: Dictionary, ruin_id: int) -> int:
	var n := 0
	for w in state.walkers:
		if int(w.get("ruin", -1)) == ruin_id and str(w.kind) == "brute":
			n += 1
	return n


## How many guards a ruin of `grade` keeps (GUARD_DAY / GUARD_NIGHT).
static func guard_cap(grade: int, night: bool) -> int:
	return int((GUARD_NIGHT if night else GUARD_DAY).get(clampi(grade, 1, 4), 1))


## Walkers guarding ruin `ruin_id`.
static func guards_of(state: Dictionary, ruin_id: int) -> int:
	var n := 0
	for w in state.walkers:
		if int(w.get("ruin", -1)) == ruin_id:
			n += 1
	return n


## Guards rise at every ruin a player is near (`ruins` as Ruins.all() gives them). A ruin
## nobody woke yet fills to guard_cap at once; after that it gets one more every
## GUARD_EVERY_* while under its cap. A ruin nobody is near is forgotten, so it is full again
## when someone comes back. Inside MAX_WALKERS. Returns the new walkers' ids.
static func rise_at_ruins(state: Dictionary, players: Array, now: float, night: bool, ruins: Array) -> Array:
	var risen: Array = []
	if not state.has("guard_at"):
		state.guard_at = {}
	var every := GUARD_EVERY_NIGHT if night else GUARD_EVERY_DAY
	var awake := {}
	for r in ruins:
		var c := _flat(r.pos)
		var near := false
		for p in players:
			if _flat(p.pos).distance_to(c) <= float(r.radius) + GUARD_WAKE:
				near = true
				break
		if not near:
			continue
		var key := int(r.id)
		awake[key] = true
		if str(r.get("kind", "")) == "old_battlefield":
			risen.append_array(rise_on_the_line(state, r, players, now, night))
		if night and str(r.get("kind", "")) == "burning_ground":
			risen.append_array(rise_from_the_pit(state, r, players, now))
		var fresh: bool = not state.guard_at.has(key)
		if not fresh and now < float(state.guard_at[key]):
			continue
		state.guard_at[key] = now + every
		var want := ruin_guard_cap(r, night) - guards_of(state, key)
		for i in (want if fresh else mini(want, 1)):
			if count(state) >= MAX_WALKERS:
				break
			# A haunted barrow's first night guard rises in its doorway (BARROW_HAUNT).
			var mouth := _free_mouth(state, r, players) if night and haunted(r) else {}
			var spot: Vector3 = mouth.pos if not mouth.is_empty() else guard_spot(r, players, state.rng)
			if spot == Vector3.INF:
				break
			# A grim ruin's night guard includes one brute (BRUTE_GRADE), the first to rise.
			var brute := night and int(r.grade) >= BRUTE_GRADE and _brutes_of(state, key) == 0
			var w := rise(state, spot, now, -1, "brute" if brute else "walker")
			w.ruin = key
			w.ruin_pos = r.pos
			w.wake = float(r.radius) + GUARD_WAKE
			w.home = Vector3(r.pos.x, w.pos.y, r.pos.z).lerp(w.pos, 0.5) # wanders the heart of its ruin
			w.yaw = state.rng.randf() * TAU
			if not mouth.is_empty():
				w.home = w.pos
				w.yaw = float(mouth.yaw)
				w.mouth_yaw = float(mouth.yaw)
				w.mouth = true # holds the doorway (_think: it stands, it doesn't wander)
			risen.append(int(w.id))
	for key in state.guard_at.keys():
		if not awake.has(key):
			state.guard_at.erase(key)
	for woke in ["line_woke", "pit_woke"]:
		var lines: Dictionary = state.get(woke, {})
		for key in lines.keys():
			if not awake.has(key):
				lines.erase(key) # nobody near the field (or the pit): its dead lie down again for the next visit
	return risen


## How many guards ruin `r` keeps: guard_cap by its grade, and a plague hamlet's cordon holds
## PLAGUE_EXTRA_DAY / _NIGHT more.
static func ruin_guard_cap(r: Dictionary, night: bool) -> int:
	var n := guard_cap(int(r.grade), night)
	if str(r.get("kind", "")) == "plague_hamlet":
		n += PLAGUE_EXTRA_NIGHT if night else PLAGUE_EXTRA_DAY
	return n


## How far from ruin `r`'s middle its guards rise: GUARD_PAD of its pad, or inside the plague
## hamlet's cordon (PLAGUE_REACH).
static func guard_reach(r: Dictionary) -> float:
	if str(r.get("kind", "")) == "plague_hamlet":
		return minf(PLAGUE_REACH, float(r.radius) * GUARD_PAD)
	return float(r.radius) * GUARD_PAD


## --- The landmarks bite back (generator v4) ---

## Whether ruin `r` is a barrow that keeps a risen dead in its doorway at night: one barrow in
## BARROW_HAUNT, the same ones on every machine and every restart (from the site alone).
static func haunted(r: Dictionary) -> bool:
	if str(r.get("kind", "")) != "barrow_tomb":
		return false
	return posmod(hash([int(r.id), int(r.get("layout_seed", 0))]), BARROW_HAUNT) == 0


## Barrow `r`'s doorway in the world: {pos, yaw} (yaw facing out of the mound), or {} for a
## ruin that isn't a barrow.
static func barrow_mouth(r: Dictionary) -> Dictionary:
	if str(r.get("kind", "")) != "barrow_tomb":
		return {}
	var plan := RuinLayout.plan(r)
	if not plan.has("mouth"):
		return {}
	var dir: Vector2 = (plan.mouth_dir as Vector2).rotated(-float(r.get("rot", 0.0)))
	var at := RuinLayout.to_world(r, plan.mouth)
	at = MoveSolids.settle(at, at.y, MoveSolids.WALKER_RADIUS) # clear of the jambs and the dragged-out chest
	return {"pos": at, "yaw": atan2(dir.x, dir.y)}


## The doorway of haunted barrow `r` if nobody holds it yet and it may rise there now (every
## player GUARD_MIN off, good ground), else {}.
static func _free_mouth(state: Dictionary, r: Dictionary, players: Array) -> Dictionary:
	for w in state.walkers:
		if int(w.get("ruin", -1)) == int(r.id) and bool(w.get("mouth", false)):
			return {}
	var m := barrow_mouth(r)
	if m.is_empty() or not good_ground(m.pos.x, m.pos.z):
		return {}
	for p in players:
		if _flat(p.pos).distance_to(_flat(m.pos)) < GUARD_MIN:
			return {}
	return m


## The old battlefield `r`'s line in the world: one {from, to} segment per run of shields.
static func battle_line(r: Dictionary) -> Array:
	var out: Array = []
	if str(r.get("kind", "")) != "old_battlefield":
		return out
	for piece in RuinLayout.plan(r).get("pieces", []):
		if str(piece.piece) != "shield_line":
			continue
		var half := Vector2(float(piece.width) * 0.5, 0.0).rotated(-float(piece.rot))
		var a := RuinLayout.to_world(r, (piece.pos as Vector2) - half)
		var b := RuinLayout.to_world(r, (piece.pos as Vector2) + half)
		out.append({"from": Vector2(a.x, a.z), "to": Vector2(b.x, b.z)})
	return out


## Whether `pos` is on the line (within LINE_BAND of a run, LINE_ENDS past its ends).
static func on_the_line(line: Array, pos: Vector3) -> bool:
	var p := _flat(pos)
	for seg in line:
		var a: Vector2 = seg.from
		var b: Vector2 = seg.to
		var along := (b - a).normalized()
		var t := (p - a).dot(along)
		if t < -LINE_ENDS or t > a.distance_to(b) + LINE_ENDS:
			continue
		if absf((p - a).dot(along.orthogonal())) <= LINE_BAND:
			return true
	return false


## The first player on battlefield `r`'s line wakes its dead (once a visit; `line_woke`): up to
## LINE_DEAD_DAY / _NIGHT rise among the shields LINE_NEAR_MIN..LINE_NEAR_MAX from them, down
## and getting up (see LINE_LIE), hunting them, counted as the field's guards. Inside
## MAX_WALKERS. Returns their ids.
static func rise_on_the_line(state: Dictionary, r: Dictionary, players: Array, now: float, night: bool) -> Array:
	var risen: Array = []
	if not state.has("line_woke"):
		state.line_woke = {}
	var key := int(r.id)
	if state.line_woke.has(key):
		return risen
	if not state.has("lines"):
		state.lines = {}
	if not state.lines.has(key):
		state.lines[key] = battle_line(r) # the plan, worked out once per field
	var line: Array = state.lines[key]
	var waker := {}
	for p in players:
		if not ashore(p) and on_the_line(line, p.pos):
			waker = p
			break
	if waker.is_empty() or line.is_empty():
		return risen
	state.line_woke[key] = now
	var rng: RandomNumberGenerator = state.rng
	var sp := WorldGen.spawn_point()
	for k in (LINE_DEAD_NIGHT if night else LINE_DEAD_DAY):
		if count(state) >= MAX_WALKERS:
			break
		var spot := Vector3.INF
		for attempt in 16:
			var seg: Dictionary = line[rng.randi() % line.size()]
			var a: Vector2 = seg.from
			var b: Vector2 = seg.to
			var at := a.lerp(b, rng.randf()) + (b - a).normalized().orthogonal() * rng.randf_range(-LINE_SPREAD, LINE_SPREAD)
			var d := at.distance_to(_flat(waker.pos))
			if d < LINE_NEAR_MIN or d > LINE_NEAR_MAX or not good_ground(at.x, at.y) or BuildPieces.warded(at.x, at.y):
				continue
			if Vector2(at.x - sp.x, at.y - sp.z).length() < SAFE_RADIUS:
				continue
			var crowded := false
			for p in players:
				if _flat(p.pos).distance_to(at) < LINE_NEAR_MIN:
					crowded = true
					break
			for w in state.walkers:
				if _flat(w.pos).distance_to(at) < SEPARATE * 1.5:
					crowded = true
					break
			if not crowded:
				spot = Vector3(at.x, Terrain.height(at.x, at.y), at.y)
				break
		if spot == Vector3.INF:
			continue
		var w := rise(state, spot, now, -1, "walker")
		w.ruin = key
		w.ruin_pos = r.pos
		w.wake = float(r.radius) + GUARD_WAKE
		w.home = Vector3(r.pos.x, w.pos.y, r.pos.z).lerp(w.pos, 0.5)
		get_up(w, now, waker.pos)
		w.prey = int(waker.id) # it got up for you
		w.target = waker.pos
		w.from_the_line = true
		risen.append(int(w.id))
	return risen


## Walker `w` is one of the fallen getting up at `now`: down on the ground (a trip past its
## fall, LINE_LIE still to lie, then TRIP_GETUP to stand), turned towards `toward`. On the
## wire it is a trip with that much left, so every client draws it lying and getting up.
static func get_up(w: Dictionary, now: float, toward: Vector3) -> void:
	w.yaw = _yaw_to(w.pos, toward)
	w.state = "trip"
	w.tripped_at = now - TRIP_FALL - (TRIP_LIE - LINE_LIE)
	w.until = float(w.tripped_at) + TRIP_SECONDS
	w.was_drawn = false


## Burning ground `r`'s lime pit in the world, or Vector3.INF for a ruin that has none.
static func lime_pit(r: Dictionary) -> Vector3:
	if str(r.get("kind", "")) != "burning_ground":
		return Vector3.INF
	for piece in RuinLayout.plan(r).get("pieces", []):
		if str(piece.piece) == "lime_pit":
			return RuinLayout.to_world(r, piece.pos)
	return Vector3.INF


## At night the first player within PIT_WAKE of burning ground `r`'s lime pit wakes it (once a
## visit; `pit_woke`): up to PIT_DEAD of the limed dead rise in the pit, down and getting up
## (get_up), hunting them, counted as the ground's guards. Inside MAX_WALKERS. Returns their ids.
static func rise_from_the_pit(state: Dictionary, r: Dictionary, players: Array, now: float) -> Array:
	var risen: Array = []
	if not state.has("pit_woke"):
		state.pit_woke = {}
	var key := int(r.id)
	if state.pit_woke.has(key):
		return risen
	if not state.has("pits"):
		state.pits = {}
	if not state.pits.has(key):
		state.pits[key] = lime_pit(r) # the plan, worked out once per ground
	var pit: Vector3 = state.pits[key]
	if pit == Vector3.INF:
		return risen
	var waker := {}
	for p in players:
		if not ashore(p) and _flat(p.pos).distance_to(_flat(pit)) <= PIT_WAKE:
			waker = p
			break
	if waker.is_empty():
		return risen
	state.pit_woke[key] = now
	var rng: RandomNumberGenerator = state.rng
	var sp := WorldGen.spawn_point()
	for k in PIT_DEAD:
		if count(state) >= MAX_WALKERS:
			break
		var spot := Vector3.INF
		for attempt in 16:
			var at := _flat(pit) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * PIT_SPREAD
			if not good_ground(at.x, at.y) or BuildPieces.warded(at.x, at.y):
				continue
			if Vector2(at.x - sp.x, at.y - sp.z).length() < SAFE_RADIUS:
				continue
			var crowded := false
			for p in players:
				if _flat(p.pos).distance_to(at) < PIT_CLEAR:
					crowded = true
					break
			for w in state.walkers:
				if _flat(w.pos).distance_to(at) < SEPARATE * 1.5:
					crowded = true
					break
			if not crowded:
				spot = Vector3(at.x, Terrain.height(at.x, at.y), at.y)
				break
		if spot == Vector3.INF:
			continue
		var w := rise(state, spot, now, -1, "walker")
		w.ruin = key
		w.ruin_pos = r.pos
		w.wake = float(r.radius) + GUARD_WAKE
		w.home = Vector3(r.pos.x, w.pos.y, r.pos.z).lerp(w.pos, 0.5)
		get_up(w, now, waker.pos) # clawing up out of the lime
		w.prey = int(waker.id)
		w.target = waker.pos
		w.from_the_pit = true
		risen.append(int(w.id))
	return risen


## Every feeding ground on this world (CountrySpots' "feeding_ground" spots, which every client
## draws as a stripped carcass; v4 islands only) as world positions. Worked out once per world.
static var _feeds: Array = []
static var _feeds_key := ""

static func feeding_grounds() -> Array:
	var key := str(WorldGen.config())
	if key != _feeds_key:
		_feeds = []
		for s in CountrySpots.spots_of("feeding_ground", FieldRuns.make()):
			_feeds.append(Vector3(s.pos.x, Terrain.height(s.pos.x, s.pos.y), s.pos.y))
		_feeds_key = key
	return _feeds


## At night a hound pack idles at every feeding ground in `feeds` (world positions) a player
## (not ashore) is within FEED_WAKE of: it rises there while everyone is FEED_CLEAR off, one
## pack a ground at a time and FEED_REST after the last one went, and wanders round the carcass
## until it sees someone. Inside MAX_WALKERS (the whole pack fits or none rises). Returns the
## new hounds' ids.
static func rise_at_feeding_grounds(state: Dictionary, players: Array, now: float, feeds: Array) -> Array:
	var risen: Array = []
	if not state.has("feed_rest"):
		state.feed_rest = {}
	var held := {}
	for w in state.walkers:
		if w.has("feed"):
			held[int(w.feed)] = true
	for i in feeds.size():
		var f: Vector3 = feeds[i]
		if held.has(i):
			state.feed_rest[i] = now + FEED_REST # the rest starts once its pack is gone
			continue
		if now < float(state.feed_rest.get(i, -INF)):
			continue
		var near := false
		var clear := true
		for p in players:
			var d := _flat(p.pos).distance_to(_flat(f))
			if d <= FEED_WAKE and not ashore(p):
				near = true
			if d < FEED_CLEAR:
				clear = false
		if not near or not clear:
			continue
		if count(state) + HOUND_PACK > MAX_WALKERS or not good_ground(f.x, f.z) or BuildPieces.warded(f.x, f.z):
			continue
		var sp := WorldGen.spawn_point()
		if Vector2(f.x - sp.x, f.z - sp.z).length() < SAFE_RADIUS:
			continue
		var ids := rise_pack(state, f, now, [], -1)
		for id in ids:
			var w := get_by_id(state, int(id))
			w.feed = i
			w.home = f # it idles round the carcass
			w.yaw = state.rng.randf() * TAU
		risen.append_array(ids)
		state.feed_rest[i] = now + FEED_REST
	return risen


## A place on ruin `r`'s pad for a guard to rise, at least GUARD_MIN from every player, or
## Vector3.INF if none was found in a few tries.
static func guard_spot(r: Dictionary, players: Array, rng: RandomNumberGenerator) -> Vector3:
	var sp := WorldGen.spawn_point()
	for attempt in 12:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * guard_reach(r)
		var x: float = r.pos.x + cos(a) * d
		var z: float = r.pos.z + sin(a) * d
		if Vector2(x - sp.x, z - sp.z).length() < SAFE_RADIUS or not good_ground(x, z) or near_landing(x, z, players):
			continue
		var too_close := false
		for p in players:
			if Vector2(x - p.pos.x, z - p.pos.z).length() < GUARD_MIN:
				too_close = true
				break
		if too_close:
			continue
		return Vector3(x, Terrain.height(x, z), z)
	return Vector3.INF


## A place for a walker to rise near `pos`, or Vector3.INF if none was found in a few tries.
static func rise_spot(pos: Vector3, players: Array, rng: RandomNumberGenerator) -> Vector3:
	var sp := WorldGen.spawn_point()
	for attempt in 12:
		var a := rng.randf() * TAU
		var r := rng.randf_range(RISE_MIN, RISE_MAX)
		var x := pos.x + cos(a) * r
		var z := pos.z + sin(a) * r
		if may_rise_at(x, z, players, sp):
			return Vector3(x, Terrain.height(x, z), z)
	return Vector3.INF


## Whether something may rise at (x, z): outside the spawn's SAFE_RADIUS (`sp` is
## WorldGen.spawn_point()), off anyone's landing, on good ground and RISE_MIN from every player.
static func may_rise_at(x: float, z: float, players: Array, sp: Vector3) -> bool:
	if Vector2(x - sp.x, z - sp.z).length() < SAFE_RADIUS or near_landing(x, z, players):
		return false
	if not good_ground(x, z) or BuildPieces.warded(x, z):
		return false # (a lit brazier wards its claim: they walk in from outside)
	for p in players:
		if Vector2(x - p.pos.x, z - p.pos.z).length() < RISE_MIN:
			return false
	return true


## Dry land inside the world: where a walker can stand (steep ground is fine, they climb).
static func good_ground(x: float, z: float) -> bool:
	var lim := WorldGen.half_size() - 4.0
	if absf(x) > lim or absf(z) > lim:
		return false
	return Terrain.height(x, z) >= Terrain.water_level() + 0.3


## The hidden /gloam dev command: a walker (or `kind`, "/gloam sprinter") bound to player `id`
## rises SUMMON_DISTANCE in front of `pos` along `yaw`. Returns it.
static func summon(state: Dictionary, id: int, pos: Vector3, yaw: float, now: float, kind: String = "walker", distance: float = SUMMON_DISTANCE) -> Dictionary:
	var at := Vector3(pos.x + sin(yaw) * distance, 0.0, pos.z + cos(yaw) * distance)
	var w := rise(state, at, now, id, kind if KINDS.has(kind) else "walker")
	w.yaw = _yaw_to(w.pos, pos)
	return w


## --- On the wire (protocol v10; the kind since v21; the lost limbs in it since v29) ---

## Values per walker in to_wire / s2c_gloam: [id, x, z, yaw, state_index, windup_left, kind].
const WIRE_STRIDE := 7
## The kind value carries the lost limbs too (v29): KIND_ORDER index + WIRE_LIMBS * limbs
## (LIMB_BITS), so the stride stays 7. A v28 client reads a walker with a limb gone as an
## unknown kind (a plain walker), but v29 turns those away at login anyway.
const WIRE_LIMBS := 100 ## past any kind index (an unknown kind still reads as a walker)


## Every walker within `radius` of `pos` (flat distance), in id order, as s2c_gloam carries
## them: [id, x, z, yaw, STATES index, windup_left, kind]. windup_left is the seconds until a
## raised grab or swipe closes (state "grab"), else 0, so the client can draw the telegraph in
## time. kind: its KIND_ORDER index plus WIRE_LIMBS times the limbs it has lost (LIMB_BITS).
static func to_wire_near(state: Dictionary, pos: Vector3, radius: float, now: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var here := _flat(pos)
	for w in state.walkers:
		if float(w.hp) > 0.0 and _flat(w.pos).distance_to(here) <= radius:
			out.append_array(PackedFloat32Array([float(w.id), w.pos.x, w.pos.z, float(w.yaw),
				float(STATES.find(str(w.state))), windup_left(w, now), float(kind_index(str(w.kind)) + WIRE_LIMBS * limbs_of(w))]))
	return out


## Seconds until walker `w`'s raised grab closes, or 0 when it isn't winding up. For a
## stumble or a trip, the seconds until it is steady and walking again (the client times the
## fall and the get-up on it).
static func windup_left(w: Dictionary, now: float) -> float:
	if str(w.state) in ["stumble", "trip"]:
		return maxf(0.0, float(w.until) - now)
	if str(w.state) != "grab":
		return 0.0
	return maxf(0.0, float(w.get("grab_at", now)) - now)


## to_wire's flat array back into [{id, x, z, yaw, state, windup_left, kind, limbs}] (client and bots).
static func from_wire(entries: PackedFloat32Array) -> Array:
	var out: Array = []
	var i := 0
	while i + WIRE_STRIDE <= entries.size():
		var si := int(entries[i + 4])
		var ki := posmod(int(entries[i + 6]), WIRE_LIMBS)
		var limbs := int(entries[i + 6]) / WIRE_LIMBS if entries[i + 6] >= 0.0 else 0
		out.append({"id": int(entries[i]), "x": entries[i + 1], "z": entries[i + 2], "yaw": entries[i + 3],
			"state": STATES[si] if si >= 0 and si < STATES.size() else "wander", "windup_left": entries[i + 5],
			"kind": KIND_ORDER[ki] if ki >= 0 and ki < KIND_ORDER.size() else "walker", "limbs": limbs})
		i += WIRE_STRIDE
	return out


## "Zombai 3: 22/30 health, 1.4 m from you, grab." for the /gloam dev command.
static func describe_walker(w: Dictionary, from: Vector3) -> String:
	return "%s %d: %d/%d health, %.1f m from you, %s." % [KINDS.get(str(w.kind), KINDS.walker).label, int(w.id),
		roundi(float(w.hp)), roundi(max_hp(str(w.kind))), _flat(w.pos).distance_to(_flat(from)), str(w.state)]


## One line for the server log.
static func describe(on: bool) -> String:
	if not on:
		return "off (no walkers rise; /gloam raises one where dev commands are on)"
	return "on: walkers rise near players, %d each by day, %d at night (in rounds: %ds waves, %ds lulls, up to %d more), ruins guarded by grade, at most %d" % [
		PER_PLAYER_DAY, PER_PLAYER_NIGHT, roundi(ROUND_WAVE), roundi(ROUND_LULL), ROUND_CAP_MAX, MAX_WALKERS]


static func _yaw_to(from: Vector3, to: Vector3) -> float:
	var d := _flat(to) - _flat(from)
	return atan2(d.x, d.y)


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## Does a walker put down now leave cloth? `downs_before` is how many this player put down
## earlier in this login, `dry` how many of those in a row left nothing, `roll` a 0..1 draw.
static func drops_cloth(downs_before: int, dry: int, roll: float) -> bool:
	return downs_before == 0 or dry + 1 >= CLOTH_PITY or roll < CLOTH_CHANCE
