Draw motion on the hand bar (ws/builder/draw-motion; follow-up from #325).

What shipped:
- `AvatarClips.draw(t)`: 0.5 s. The right hand drops back to the hip (0.16 s), closes on the
  item, and brings it forward to a carry (0.4 s), the chest turning a little after it and the eyes
  dropping to the belt. `DRAW_SWAP` (0.2 s) is when the hand is at the hip.
- `AvatarAnimator.draw()` plays it only over an idle upper body (or restarts a draw), on foot;
  never over a swing, gather, block or the bench, and not lying, sitting or mid-dodge. A gather
  that starts mid-draw takes the arms. `swap_due()` is false only in the draw's first 0.2 s.
- The draw blends over `AvatarClips.DRAW_BONES` only (spine, chest, neck, head, right arm), and
  skips the standing-stance legs, so the left arm keeps its walk swing and the feet keep their
  idle weight shift.
- `Client._take_in_hand` starts it when the key changes what you hold (same test as the draw
  sound); `_update_hand` keeps the old item until `swap_due()`, so the swap happens at the hip.
- `anim_strips.gd` has `draw` and `draw_walk` clips (renders the swap with `HeldItems`).

Calls made:
- Only your own avatar draws. Nobody is told another player's bar yet (gameplay's "others see
  what you hold" follow-up). When that lands, call `anim.draw()` for that peer when its held
  item changes at rest, and `_update_hand` already waits on `swap_due()` for every avatar.
- No draw when the hand changes because a gather starts or a swing's hold ends: those already
  have their own motion, and a draw on every gather start would be busy.
- The sound (`Sfx.draw`) still plays on the press, as the hand starts moving; the item shows
  0.2 s later at the hip. A press is still answered at once by the sound and the slot lighting.

Not done / next time:
- Shots are from the old skinned strip figure (`AvatarBuilder.skinned`), not RealBody in a
  real scene. Check the draw on RealBody in game; the hip reach may want a touch more turn.
- A spear might read better drawn from over the shoulder than from the hip; one motion for all
  today.
