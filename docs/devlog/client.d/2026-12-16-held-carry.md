## 2026-12-16 — held-carry (owner playtest: "I still dont see my tool or weapons in my hands")

Cause, reproduced on a real client (seeded stone axe, slot 1 lit, `HeldItems.held` = stone_axe):
the item was in the hand all along, but `HeldItems.GRIP` (the work grip) points the haft ahead
of the hand, so from the over-the-shoulder camera it runs straight away from you and the body
hides it. The pack figure is seen from the front, which is why the pack showed it.

What shipped:
- `HeldItems.CARRY_DOWN` (axes, pickaxes, club, maul) hang at your side when the arms are free:
  `grip(id, carry)` turns the work grip `CARRY_PITCH` (1.9 rad) down and `CARRY_OUT` (0.35 rad)
  out from the thigh, round the grip point in the palm, so the hand never lets go.
- `carry_for(action_weight)`: the item is fully in the work grip by half the arms' blend into a
  swing, chop, guard or draw, so it is in place before the blow. `client._update_hand` calls
  `set_carry` every frame for every avatar, so other players' kit reads too.
- Spears, the torch and the bow keep the work grip (a spear hung down trails in the dirt; the
  torch flame must burn upright).

Tried: pitch 1.0 to 3.0 and outward tilt -0.35 to 0.35 on the real client; 2.0 straight down
sat behind the right leg from the back, +0.35 out clears it. Shots: project files
`animation/held-carry/`.

Not done: no bot behaviour (client-only rendering, nothing on the wire). The pack figure keeps
the work grip; if the owner wants the two to match, `PackPreview.set_kit` can call `set_carry(_skel, 1.0)`.
