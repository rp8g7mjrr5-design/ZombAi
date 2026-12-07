# The dodge's stamina leaves the bar on the press (ws/builder/dodge-stamina-on-press)

Client follow-up from #337 (the swing's cost on the press). `_dodge` now calls
`vitals_bar.spend(VitalsBar.dodge_points(vitals_bar.stamina), "dodge")` when `Prediction.start_dash`
shows the dash; `_on_dodged` for you calls `vitals_bar.release("dodge")` first, whether allowed
(the server sends `s2c_vitals` before `s2c_dodge`, so the drop is already in) or refused (the
points come back). `dodge_points` is `ceil(Vitals.COSTS.dodge)` capped at what is left, because
the server's dodge spends `min(cost, stamina)`.

**Why holds are now kept per kind.** #337 held one number, and any stamina drop cleared it. With
two kinds of press that breaks: a dodge out of a swing whose answer is still on its way would
either overwrite the swing's hold or, worse, the swing's `s2c_swing` confirm (`release()`) would
give the dodge's 25 points back for a round trip, the bar jumping up then down. So `VitalsBar`
keeps `_holds` (`"swing"`, `"dodge"` -> points, age), `held` is their sum, `release(kind)` drops
one, and each ages out alone after `HELD_SECONDS`. A drop now *settles* holds oldest first by
its size (`VitalsBar.settle`) instead of clearing everything, so a block's drain that slips in
before the dodge's own drop keeps the bar where it was drawn. The swing calls keep their default
kind, so `client.gd`'s swing lines and #337's tests are unchanged.

Bot check: `client_dodge.gd` mirrors the hold (from `s2c_vitals`) and checks the answering drop
lands within 2 points of the drawn bar; more than a quarter off fails. Stats `spend_matched`,
`spend_off`, `spend_worst`. `client_swing.gd` still mirrors the old clear-on-drop rule, which is
the same as `settle` for a single swing.

Not done: the guard's block drain is not predicted (it depends on the hit, which only the server
knows), so a block still shows a round trip later. Not worth predicting.
