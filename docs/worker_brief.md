# Worker brief (read this instead of the bibles)

One page for every automated run (owner, 2026-11-25: runs cost the owner's usage, so read
this and only open a bible section your item names). `CLAUDE.md` still comes first; this
file never relaxes a hard rule. The integrator keeps it current when the bibles change.

## The game
ZombAi: a grounded, third-person open-world zombie survival sandbox. A fallen medieval
kingdom on generated maps with risk-graded ruins, the Zombai (our undead), building and
surviving on servers of up to about 100 players, each with its own rules. One-time buy.
**Not an MMO.** Today's live Railway world is one such server, capped at 8: never break it.
Since 2026-11-26 it runs a 3 km generated island (`AIMMO_WORLD=1126:2:3000`) that wipes on the
first Thursday of each month (`AIMMO_WIPE=monthly`); players wash up on a random beach. Since the
3 December wipe the live island runs generator v3 (biomes and real hills, #262), so v3 is frozen
now: anything that changes its land, props, nodes or ruins goes behind v4 (live from the 7 January
wipe). CI's bot test plays Ashgrove plus a short island phase on v2 and v3 (#306), so test
deeper island paths yourself.

## The current goal: the basics first (design bible, owner direction 9)
Until these four play end to end in a real session, they come before any polish:
1. **Character customization** on the realistic body (owner 2026-11-30): every saved Appearance choice shows,
   and a new player picks a look before they play.
2. **Zombie survival:** the Zombai walker on screen and in the fight, hunger and thirst,
   a workbench you build, the first night.
3. **A generated map** from a seed (roadmap Phase 1), big enough to explore, fast to load.
4. **Landmarks with loot:** ruins seen from a distance, walked to, searched for loot worth
   the walk (crates, chests, bodies, graded by the ruin).
Where they stand (integrator, 2026-12-23): every location kind on the live island has a set piece and
loot by place, base building has landed (Buildings 1 to 6), the scenery is solid, you can crouch to
sneak, and v4's grim places bite back. The basics run bot plays every basic end to end on v4 on every
run: a fresh character picks a look, washes up, searches a ruin, makes camp, hunts and cooks, and holds
its fire through the first night; the bot test also restarts the server and plays a monthly wipe
mid-run. The island's scenery draws inside the render budget on all five test seeds (at most 284 draw
calls of 300), and CI fails a change that takes it over 290 (#738, #740). Log huts can be walked into
(#741). v4 freezes at the 7 January wipe: a change to its land, props or ruins lands before then or waits
for v5. What is left: the last of the island's load time (first landing: 4.7 to 5.6 s on a release build
over the five seeds against an aim of 3 s, nearly all of it the roll, in many small steps and, on a real GPU, the shaders; return landing:
reading the island file, which could start behind the login screen, and its `install`) and the far hood.
Nothing left on the basics? Fix bugs or add tests for the basics before polishing anything.

## Fun comes first (the first rule)
If it isn't fun, it isn't worth shipping. Before you build, write one sentence on what a
player will feel that they didn't before. In practice: every action answers within about
100 ms (sound, motion, flash, number); a first reward within about 60 s of spawning; every
loop ends in a payoff you can see, hear and use; no dead time; always one clear next goal.

## One character level and a tree (design bible, owner direction 5, 2026-11-27)
Tools, gear, the base and what you know come first. On top: one character level (cap 30), XP
from gathering, crafting, cooking, looting, fighting and surviving nights, one point a level,
spent on a five-branch tree (Survival, Gathering, Crafting, Fighting, Scavenging). Nodes make
you better at things, never flat damage or health, about 25% at most per thing, and never
unlock an item, recipe, node or place. Free daily respec at the bedroll; kept across wipes. Old
2026-11-24 XP stays in saves untouched and is not converted.

## A grounded survival kit (design bible, owner direction 11, 2026-11-26)
A little magic is fine (owner, 2026-12-02): the faint ember glow on resource nodes stays, and
potions and scrolls are welcome; still no magic tools, enchanting or spells. Tools and weapons
come in tiers: wood by hand (axe, pickaxe, club, spear), then stone at the bench (made from the
wooden one plus stone and plant fibre), metal later. Bare hands can't break rock. Survival
basics over spells: plant fibre from scrub, bandages (H) heal; natural healing stops at half.
Retired items convert in saves, never vanish. The tier idea is the owner's; names, recipes and
look are our own.

## A clean fight (design bible, owner direction 10)
No text on screen in a fight: threats, blows, kills and knock-downs are told by motion and
sound only. Full speed only forward; backing off is a walk, capped on the server. Animations
blend, feet hold the ground, nothing plays twice or snaps.

## The look (art bible sections 0, 11, 12)
Grounded, not cute: real proportions, muted earthy colours (naturals under about 0.45
saturation), the ember glow only on fire and things you can use (a little magic is fine), clear sunny days and real nights,
restrained effects and UI. Characters are realistic, slimmed (`RealBody`: sculpted in code over a free CC0 human base body for the head and hands, owner 2026-12-24,
about 20k triangles near, 4k far, the carved figure past 32 m; owner, 2026-11-30; art bible section 3). Everything procedural (`game/procgen/`), colours from
`palette.gd`, inside the render budget. Nothing named, shaped or laid out after another game.
If your change shows something on screen, read art bible sections 0, 11 and 12 before you
start, and put before/after shots in the PR.

## Never (vision)
- Tell players about a feature before it is on `main` and in the bot test.
- Sell power, safety or progress.
- Let a level or tree node unlock an item, recipe, node or place, or add flat damage or health; add a second kind of level (owner, 2026-11-27).
- Lose a player's save, world or character (add-only migrations, old saves always load).
- Make a death the player couldn't have seen coming.
- Break the official world or raise its cap past what the load test proved.
- Let a server's rules be a surprise.

## Hard rules in one breath (CLAUDE.md has the full text)
Add-only migrations; all tests green before anything lands (CI gates the merge); all art and
sound procedural (but the CC0 base body and the studio intro); no secrets in code; one small finished feature per PR with auto-merge on
and nobody calling merge; never break save compatibility.

## The owner works on the game too
Jacob builds on the side. His branches and PRs (anything not on `ws/`, `claim/` or
`integrate/`) are his: never edit, close, rebase, revert or turn on auto-merge for them, and
stay out of the files they change (`docs/workstreams.md`, "The owner's own work").
