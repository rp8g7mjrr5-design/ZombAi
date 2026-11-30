# Combat plan (owner-approved, 2026-11-30)

The owner asked to "think about how combat should work" and took every recommended pick
("ok", 2026-11-30). It fills in `docs/vision.md` "Combat" and the fight half of roadmap Phase 2;
where they differ in detail, this file is the newer word. The full write-up is the Claude Doc
"ZombAi combat plan".

## What is on main (2026-11-30)
- **Swings:** left click light, right click heavy, aimed where you face; windups 0.12 to 0.85 s,
  a dodge cancels them; heavy blows stagger a Zombai (`Weapons`).
- **Weapons:** bare hands, wooden spear and club (by hand), stone spear and maul (bench). You
  swing the best one in your pack (`Server.weapon_of`). No wear.
- **Stamina:** 100; light 8, heavy 22, dodge 25; refills 40/s after 0.6 s; winded 1 s at 0 (`Vitals`).
- **Dodge:** Space, 3.2 m in 0.25 s, no invincibility frames (`Dodge`, PR 270).
- **Block:** the rule exists (`Vitals.hit(..., blocking)`: 75% off for stamina) but **no input
  sets it and no hit passes it**. Not playable.
- **The Zombai:** one type, the walker (30 hp, one move: arms up 0.9 s, grab for 15; a crafted
  heavy in the windup breaks it) (`Gloam`). A struck walker flinches 0.25 s on the client.
- **Going down** drops a sack of half your two biggest stacks (PR 271).
- Grazers only flee (faster than you run). No PvP, ranged weapons or armour yet.

## The eight decisions (owner-approved)
1. **Controls:** left click light, **hold left click for heavy**, **hold right click to block**.
   Left click on a node still gathers. Rebindable like every other action.
2. **Parry:** yes, generous. A block raised in the last 0.25 s before a hit lands makes the
   attacker reel back staggered (`Gloam.STAGGER_SECONDS`), costs no stamina, and plays a hard
   crack. No slow motion, no text (owner direction 10).
3. **What is in your hands:** a **hand bar of four slots** (keys 1 to 4); you fight with the item
   you hold, shown on the body. Tools hit too, weaker than a weapon of their tier. Replaces
   "you swing the best one you carry" (design bible direction 11).
4. **Wear:** weapons and tools wear and break; repair at the workbench for half their materials.
   About 150 hits for wood and 300 for stone to start. A crack sound and a cracked icon warn near
   the end; a break happens only after a swing lands, never mid-swing. Old saves load at full
   condition.
5. **Zombai types:** milestone 1 adds the **sprinter** (fast, fragile, at night, alone or in
   pairs: hear it, turn, block or parry). The **brute** comes with base building milestone 2
   (it breaks stone walls there); the **hound pack** with milestone 2 here; the **soldier**
   (shield) and the **Bell-wight** in Phase 4, as `docs/vision.md` lists.
6. **How deadly:** one walker is easy, three are a real fight, a night crowd means fight well or
   run. The grab stays 15 (about 4 through a block); the sprinter's swipe is 8 and quick. Server
   difficulty (gentle, normal, hard) scales only Zombai numbers and speed, never the player's
   numbers.
7. **Ranged:** a **short bow in milestone 2** (ash wood and plant fibre; arrows you make and
   pick back up), mainly to hunt grazers you can't outrun. Crossbows and fire arrows stay in
   Phase 4 with ruin loot.
8. **PvP:** unchanged (owner, 2026-11-25): off by default, a server option, never in the spawn
   meadow; the same block, parry and dodge rules apply when a server turns it on. Milestone 1
   builds nothing for PvP.

## Three gaps to close first
- **A block you can press:** an input, a held-block state on the server, and the walker's grab
  (`Server.hurt` from the Gloam step) passing `blocking`.
- **One enemy, one move:** a second type that asks for a different answer.
- **Hits that feel heavy:** a short hit-stop on contact (about 60 ms on a heavy, less on a
  light), a small camera nudge, and a sound per weapon and target. Rides with the block PR.

## Milestones
**1. "Hold your ground" (roadmap Phase 2, Week 02, with night rounds).** Done when a fresh
character with a wooden club can put down three walkers and a sprinter at night by blocking,
parrying and dodging, and goes down if they only mash; every hit, block, parry and break is told
by motion and sound with no text; bots block, parry and dodge in the bot test; a weapon wears and
is repaired; a before and after clip of a night fight goes to the owner. Small PRs, in order:
1. Block on right click held, heavy on left click held (protocol bump); the grab goes through the
   block rule; hit-stop, camera nudge and per-weapon hit sounds.
2. The parry window and the reel-back.
3. The hand bar: four slots, the held item on the body, tools as weak weapons.
4. Wear and bench repair (add-only save change; old items at full condition).
5. The sprinter: its own look, a quick swipe with a short tell, night only.
6. Bot test: bots block, parry, dodge and fight a night skirmish; wear and repair; the clip.

**2. "Bring a bow" (alongside base building milestone 2, Week 04).** The short bow and arrows,
hunting grazers at range, the brute, the hound pack.

**3. "Iron and shields" (Phase 4).** Soldiers whose shields only a heavy or a flank gets past,
iron weapons from smithing, the first armour, crossbows and fire arrows, the Bell-wight.

All numbers are starting values in the shared data files (`Weapons`, `Vitals`, `Gloam`).

*Fun:* the block and parry turn the walker's grab from something you back away from into
something you answer, the parry crack is the moment worth clipping, and picking spear or club
before a ruin is a small choice that pays off in the fight.
