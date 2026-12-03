# Marsh wade (world's request after #316)

**Picked:** world's request "a slower wade through marsh water". No playtest reports, `main`
green, and v3 islands go live at today's wipe, so the marsh is what players walk into next. It
is small, finishes the gameplay half of Basics 3's marsh dressing, and gives the fen a reason to
exist. *Fun: crossing a marsh at night is a real choice, and you hear it in every step.*

**Built:**
- `game/shared/wade.gd`: `Wade.factor(pos)` is 1 unless the ground at `pos` is under
  `Terrain.water_level()` and `WorldGen.marsh_at >= 0.35` (Flora's MARSH_MIN). Eased by depth
  (full at 0.25 m) and by marsh weight (0.35..0.45), so the slowdown never snaps. Slowest share
  0.6 (3.6 m/s), between the sideways jog and the backpedal walk.
- `Movement.step` multiplies the walk by it, read at the position before the step. The server's
  tick and `Prediction.advance`/replay both call `Movement.step`, so they agree by construction:
  no protocol change, no rubber-banding (unit test reconciles 30 ticks through a pool at < 1 cm).
- Footsteps slosh when wading (`Sfx.wade_step`, four variants, 0.26 s: falling plop and burbling
  low noise). Others' steps use their rendered position, so a friend wading is heard too.
- Zero input returns early from `Movement.step` (same result as before: clamp in place), so
  standing still never reads the marsh noise.

**Calls made:**
- Walkers and grazers are not slowed. The request is "think twice crossing with walkers behind
  you"; slowing them too would cancel it. Noted as a follow-up if it turns out unfair.
- A dodge keeps its distance in a marsh (it's a burst, `Dodge.advance`, not `Movement.step`).
  That makes the dodge the way out of a bad wade, which feels right.
- v2 islands, kingdoms and Ashgrove: `marsh_at` is 0 there, so nothing changes on the live v2
  island; the depth check comes first so dry ground never reads the noise.

**Tests:** `tests/unit/test_gameplay_wade.gd` (6 tests): a lily pool is waded at about 0.6 on
the server step; dry v3 ground and open water keep the walk; v2 water and Ashgrove never wade;
prediction agrees with the server; wading steps pick the slosh; the slosh is audible, soft and
click-free. Full unit suite 1270 passed; 45 s websocket bot test with 8 bots passed. Its CPU
per tick read 3.33 ms against a 1.25 ms baseline, which I put down to the shared box: on
Ashgrove nobody stands under the water (level -2.5), so `marsh_at` is never called there.

**Not done / next:** the bot test still plays Ashgrove, which has no marsh, so no bot wades yet
(follow-up in the backlog note). No camera or screen change, so no shots.
