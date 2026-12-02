Combat 1, the block (ws/builder/hold-block, protocol v18). Picked as the top gameplay item: no
playtest reports, `main` not red, no open PRs, and the weekly review moved the fight up now the
zombie-survival basic plays end to end. Fun: the walker's grab becomes something you answer,
not only something you back away from.

What shipped
- `game/shared/guard.gd` (`Guard`): pure rules. `covers(yaw, me, from)` is a 100 degree arc
  either side of your facing; `check` refuses a raise mid-swing or mid-dash ("busy") or at 0
  health; `limit_move` caps the move to `SPEED` (0.38, the backpedal's walk).
- Server: `block_request` / `_lower_guard` / `_send_block`, `s.guard = {"since": t}` (the
  `since` is for Combat 2's parry window). The walker's grab passes
  `Guard.is_up and Guard.covers(...)` into `hurt(..., blocking)`, so `Vitals.hit`'s existing
  rule does the rest (15 -> 3.75 health and 9 stamina). A swing, a dodge and a knock-down drop
  the guard; raising cancels a gather. Lowering is not rate limited (`_play_allowed` only on the
  raise) so a quick tap can never leave a guard stuck up.
- Wire: `c2s_block(raised)` and `s2c_block(peer, raised, blocked, reason)` on Net/Play, frozen
  copies `net_v17.gd` / `net_play_v17.gd`. One s2c carries raise, lower, refusal and "a blow
  landed on it" (blocked > 0), so a friend's guard taking a knock shows and sounds too.
- Client: right click is now `block` (rebindable action; the `click_heavy` action is gone),
  `GuardInput` answers on the press (arms up, walk slows) and re-asks every 0.2 s while held
  and refused, so holding block through your own swing raises it as soon as you are free.
  Heavy moved to a held left click: `AttackInput.charge` - let go within 0.25 s and it's a jab
  on the release, still held at 0.25 s and the haymaker winds up then. Nothing swings while
  the guard is up. `AvatarClips.block(jolt)` + `AvatarAnimator.block()/block_hit()`, and
  `Sfx.guard_knock()` (lower and rounder than `thwack`). Placing a ghost: right click still puts
  it away (it reads the `block` action now).
- Bot: `gameplay_gloam` gains a BLOCK step after the dodge: raise, wait for the grab, check the
  health drop is the guard's share and that s2c_block names the blow, lower. qa_fun_metrics
  counts s2c_block as an answer. `anim_strips.gd` has a "block" clip; strips are in
  `/mnt/project-files/gameplay/hold-block/`.

Calls I made (and why)
- The light swing now goes out on the release, not the press (#297 predicted it on the press).
  A hold-for-heavy on the same button can't know which swing you mean until you let go or the
  hold time passes; a click is under 0.1 s, so it still answers inside the 100 ms rule. If it
  feels late in play, the fix is to show the jab's windup on the press and only send on release.
- No direction-less block: a grab from behind gets through. Turning to face what grabs you is
  the skill, and with the camera-facing body that's just looking at it.
- Winded guards still come up but take nothing (Vitals' rule, unchanged): the empty bar is the tell.
- Per-weapon hit sounds (in the original item) are split out as a follow-up; hit-stop and the
  camera kick had already landed in #299.

Not done / watch for
- Only the walker's grab goes through the guard; any future blow (sprinter swipe) must pass
  `blocking` too (follow-up in the backlog note).
- The pose was only checked on the strip renderer (side and three-quarter), not in a lit world
  scene: client has a request for noon and night shots.
- Holding left click on open ground and sweeping the reticle onto a node can start a gather
  while the swing is still charging (gather_prompt sees the held click). Harmless, but if it
  shows in play, stop `_click_down` while `_charge_at >= 0`.
