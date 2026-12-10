## Follow-through window fits every weapon (2026-12-10)
- **Bug:** `Gloam.FOLLOW_UP` was 1.3 s, but two heavies swung back to back land one whole swing apart (`Weapons.swing_seconds`): the club's is 1.51 s and the stone maul's 1.73 s. The heaviest weapons, the ones built to stagger, could never follow through. The unit and bot tests only swung bare hands (0.92 s), so they missed it.
- **Fix:** `FOLLOW_UP` 2.0 s (the maul plus slack). `test_every_weapon_can_follow_through_with_itself` checks every melee weapon and tool's heavy cycle plus 0.2 s fits, so a slower weapon later fails the test, not the fight. `test_a_club_puts_one_over_in_two` swings a club twice.
- **Feel:** bare hands get a looser rhythm (any second haymaker inside 2 s). A walker that has come out of its 0.7 s stagger and raised its arms still shrugs off bare hands (the poise branch comes first); a club breaks the grab and puts it over.
- Local bot test with the night on passed (night bots swing clubs).
