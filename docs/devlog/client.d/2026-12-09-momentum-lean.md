# The momentum lean

- `AvatarAnimator.momentum` (x pitch, y bank) follows the smoothed ground acceleration
  `_accel` (already measured for the gear springs) in the facing's frame: `MOMENTUM_LEAN`
  0.011 rad per m/s^2 past a 1.5 m/s^2 dead zone (net jitter and the walk's own sway), at
  most 0.14 forward, 0.12 back, 0.16 to a side, eased at 7/s.
- It goes on Root's pitch and roll. Root sits on the ground, so the body tilts about the feet
  and the planted feet barely move; `ground_feet` doesn't read Root's rotation and doesn't
  need to at these angles. The neck takes back 55% so the head stays level (the test checks
  the head tilts less than the hips).
- Off under a swing or a guard and off the ground: those set their own balance.
- Numbers from the shot script: a 6 m/s run round a 3.75 m bend banks 0.085 rad (5 degrees),
  a hard stop from 6 m/s sits back 0.09, a 14 m/s^2 start leans 0.095. Restrained on purpose
  (art bible: restrained motion); raise `MOMENTUM_LEAN` if it reads too little in play.
