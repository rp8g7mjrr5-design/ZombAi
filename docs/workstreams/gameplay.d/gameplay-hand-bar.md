Done: **Basics 2, Combat 3: the hand bar.** (ws/builder/hand-bar)
Four slots on keys 1 to 4, `Server.weapon_of` swings what you hold (`HandBar`), tools hit as weak weapons (`Weapons.TOOLS`), saved in `characters.hand_bar` (migration 0012), protocol v19.

Follow-ups:
- [ ] Others see what you hold at rest: today another traveller's hand shows the last thing they swung or gathered with (`HandKit`), because nobody is told another player's bar. Add the held item to `s2c_hands`' sibling for everyone in view (or to the snapshot) at the next protocol bump. *Fun: you see a friend draw a spear before the walker reaches them.*
- [ ] Gathering still picks the best tool in the pack (`Gathering.tool_for`), whatever you hold. Decide whether the held tool should do the work (and an empty hand gathers by hand) once the bar is on screen and players can see what they hold. *Fun: the axe in your hand is the axe that chops.*
