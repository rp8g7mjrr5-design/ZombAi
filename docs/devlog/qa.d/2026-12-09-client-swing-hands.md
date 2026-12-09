### 2026-12-09: client_swing reads the hand bar

PR 365's second bot run failed: "bot_7: [client_swing] shown with wooden_club on the press, but the
server swung wooden_spear". Root cause: the behaviour guessed the weapon with
`SwingPrediction.weapon_for(pack)` and no hand bar, so it fell back to the best weapon in the pack
(club), while the server swings what is in hand (`HandBar.weapon_for`), and gameplay_hand_bar had
put the spear in hand. client.gd passes its `hands`; the bot now keeps the same copy (s2c_hands,
plus its own c2s_hand presses applied at once, as client.gd does). Unit test
`test_bot_client_swing_hands.gd` fails without the fix.
