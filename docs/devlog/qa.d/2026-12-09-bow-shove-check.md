## The bow's shove check after "knocked into" (2026-12-09)

Every PR after #457 failed `[gameplay_bow] ... only driven back 0.00 m` (and once 0.09), always
with `knocked_into=1`. #457 put a second walker just behind the first. A full draw's shove drives
the first into it, knocks it over, and stops there: the walker it hit was in the way. So the
distance on the wire is small or zero, and the knock is the proof of the shove. The check now
waives the distance when the knock happened. It also measures from the last wire that didn't show
the walker reeling, not from the wire at the hit, because under CI load an s2c_gloam that already
shows the shove can arrive before s2c_gloam_hits. My own mistake in #457: the local run read
`shoved_m=0.22 knocked_into=1`, just over the 0.096 floor, and I didn't see how close that was.
