### Hounds sniff when they stand (2026-12-10)

- `HoundBody.sniff(t)`: each `SNIFF_BOUT` (7 s) the head is down (`SNIFF_PITCH` 1.05 rad) casting `SNIFF_SWEEP` side to side with a fast snuffle in bursts for about 62% of it, then up (`LISTEN_PITCH`) and turned to one side, alternating sides bout to bout, then down again. The body tips 0.08 rad forward while the nose is down.
- `pose()` blends it in by stillness (smoothstep 0.2..1.2 m/s) only for the unaware states, `wander` and `drawn`. A hunting hound that stands still keeps its head up.
- New `head_yaw` key in the pose; `apply` turns the Head node by it.
- Standing legs no longer pace in place: the idle leg sway is scaled by (1 - still).
- The nose only gets to about 0.45 m off the ground; the neck is baked into the body mesh so the head can't reach further without a neck node. Reads fine at play distance.
- Follow-up idea: the listen could fire when you make noise nearby instead of on a timer, which would make sneaking past a pack a real read.
