## Slower dodge (owner request, 2026-12-16)
The owner found the dodge janky, too quick and too far. `Dodge.KINDS`: light 4.2 m / 0.30 s -> 2.9 m / 0.48 s (recover 0.18 -> 0.22), medium 3.2 / 0.25 -> 2.4 / 0.42 (recover 0.25 -> 0.30), heavy 2.3 / 0.34 -> 1.8 / 0.52 (recover 0.42 -> 0.45).
- The dash now eases out (`Dodge.eased`, 1 - (1 - x)^2): top speed is twice the average, so early clearance of a late-read grab is about what it was even though the dash is longer. `Prediction.dash_unseen` uses the same curve so reconciliation matches the server.
- The old "average speed beats a walk" test became "the push (peak speed) beats a walk": a heavy hop averaging 3.5 m/s would otherwise fail it.
- Light 2.9 m = TAU * AvatarClips.ROLL_RADIUS: one turn of the curled body, so the roll no longer skates 4.2 m on one somersault (likely a big part of "janky").
- Heavy must stay > 1.7 m to clear a brute's slam (test_gameplay_brute). Not tried: changing the clips' key times; they already scale with each kind's dash and recover.
- Next: watch the bot test's close-call and settle stats; if late dodges miss more, tune `Gloam.GRAB_COMMIT` rather than speeding the dodge back up.
