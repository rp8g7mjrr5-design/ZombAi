# Bot test: the gloam bot dodges away from its walker, and a walled dodge is tried again (ws/builder/gloam-dodge-away)

**Why:** #719 (a docs and `tools/` PR, no game code) went red on its PR run (CI run
50408997864, Bot tests): `bot37189_3: [gameplay_gloam] walker 9's grab landed through our
dodge`, and so `never dodged walker 9's grab`. Its stats: `dodges=1 dodge_refusals={}`, so the
server accepted the dodge, and `trip_wire=True stepped_in=3`. A dodge escapes a grab only by
distance (`Gloam` resolves the grab when `grab_at` passes, on flat distance <= the walker's
reach of 2.0 m; the walker stands still through its windup). So after a full accepted dash the
bot can only be grabbed if it dashed toward the walker or a solid cut the dash short. The bot
dodged `Dodge.heading(Vector2.ZERO, _face)`: straight back from the facing it held since
/gloam. That holds only while the walker comes straight down that line. After the trip and
three step-ins, it can stand off the line, and a bench, wall or tree behind the bot (bot 3 is
a basics-run bot with a camp) stops the dash. I couldn't read the server log: the artifact
download host is blocked from this session, so which of the two it was is a guess.

**What changed (only `tests/bot_test/behaviours/gameplay_gloam.gd`):**
- `dodge_yaw(me, seen, face)`: the dodge heads straight away from where s2c_gloam last showed
  the walker, as a player backs off the arms they see. With no wire or the walker on top of us,
  it is the old straight-back.
- When health drops after the dodge was sent: if the wire puts the walker past its reach plus
  0.4 m (`out_of_its_reach`), it wasn't its grab (another of the dead, the cold), so it's
  counted in `other_hurts` and the dodge still stands. If the dash covered under half the
  shortest dodge's distance (`dodge_walled`), it's counted in `dodges_walled` and re-armed for
  the next grab. After `DODGE_TRIES` (3) walled tries, it goes on to the block so the rest of
  the fight is still tested. A full dash that is still grabbed fails as before, now with the
  metres moved and the walker's distance in the message.
- The end checks: "never dodged" doesn't fire after 3 walled tries, and "never blocked" still
  applies after them.

**Tests:** `tests/unit/test_bot_gloam_dodge.gd` (5 cases, using the cloth test's fake bot):
the dodge's heading for a walker in front, behind, missing and on top; the walled and reach
rules; a walled dodge re-arms and after 3 goes to the block with no failure; a hurt with the
walker out of reach is set aside; a full dash still grabbed fails. I didn't run the bot test
locally: the gloam fight only runs in long runs (bot *_3, at least 120 s), so CI's full run is
the check. I re-ran #719's failed jobs; it changes no game code.

**Notes to next run:** if `dodges_walled` or `other_hurts` show up often in CI stats, move
the gloam fight further from the bot's camp (`clear_of_fires` only checks fires, not built
pieces) instead of loosening these checks.
