**What:** the client half of "Basics 2: days survived" (gameplay's request, #318). `DawnTally`
(`game/client/dawn_tally.gd`) reads `days` and `best_days` from every `s2c_needs`. When `days`
goes up within a login, a two-line card fades in for about 6 s, 250 px above the screen centre
(over the notice line, under the compass): "3 days survived", then "Your best yet" in brass
when the run just beat the best, or "Best 7" in soft text when there is a best to beat. A soft
rising pair plays with it (`Sfx.dawn`, G4 to D5, quieter and slower than the arrival chime).
It steps aside with the rest of the HUD for the appearance window.

**Calls I made:** the first `s2c_needs` after a login only takes note (logging in is not a
dawn, and the server also counts a missed night at login: that's not a sunrise you saw, so no
card). "Never during a fight" uses the client's existing `in_fight()` (hurt in the last
`Vitals.COMBAT_SECONDS`): a count waits for the fight to end, up to 2 minutes, and a card
already showing fades out in 0.25 s if you get hit. A knock-down (days to 0) drops a card still
waiting. The very first night isn't called "your best yet" (there was nothing to beat); level
with the best shows nothing under the headline. Headline is a count of days ("1 day survived"),
not "Day N", because `days` counts nights lived through, not the calendar day.

**Tests:** `test_client_dawn_tally.gd` (8: words, fades, login, the card and its sound, fights,
a long fight, knock-down and logout, the sound's length). Bot behaviour `client_dawn_tally.gd`
feeds the real server's `s2c_needs` into the card: no card on login, one card per rise with
the right headline, never "Your best yet" below the best. In a 45 s 8-bot websocket run, bot_4
(gameplay_days' counted night) got exactly one card.

**Not done:** no before/after shots this run (headless only; the card is two `HudStyle.quiet_label`
lines on no panel, the same look as the notice line). A short scripted render at noon and night
is a follow-up.
