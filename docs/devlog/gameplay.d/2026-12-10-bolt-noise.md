## A bolting hound hears no noise (2026-12-10)
- **Bug:** CI on #570 and #571 failed `gameplay_bolt` with "hound N bolted but came in to 1.1 m 1.8 s later". `Gloam.noise` (another bot's swing or gather nearby) only skipped walkers in `BUSY`. A bolting hound is "drawn", so the noise set its target back next to us and it ran in.
- **Fix:** `noise` skips a walker while it's bolting (`bolting_until`). Unit test `test_a_noise_doesnt_call_a_bolter_back`. The cause comes from reading the code against the failure. The CI log doesn't show the noise itself.
