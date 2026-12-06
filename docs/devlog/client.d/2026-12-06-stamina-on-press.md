# Stamina leaves the bar on the press (ws/builder/stamina-on-press)

Client backlog's top item. When `SwingPrediction` shows your swing on the press, `client.gd`
now calls `vitals_bar.spend(ceil(Weapons.stamina_cost(weapon, kind)))`. `VitalsBar` keeps those
points in `held`, off the drawn bar only: `stamina` stays the server's number, so
`SwingPrediction.predictable` and the winded logic still read the truth.

How the hold ends:
- The server spends before it sends `s2c_swing`, both reliable on the same ordered channel, so
  the answering `s2c_vitals` comes first. `answers_spend` takes any stamina **drop** as the
  answer and clears `held`; a regen tick that slipped in first only rises, so the points stay off
  and the bar never bounces up then down.
- `s2c_swing` for you and `s2c_attack_refused` both call `release()` (after a confirm the drop is
  already in; after a refusal the points come back). Anything unanswered is given back after
  `HELD_SECONDS` (2 s, `SwingPrediction.ANSWER_SECONDS`).

Not tried: lowering `stamina` itself on the press. It would have made the next press's
`predictable` check read a guess, and a double spend could follow a regen tick.

Bot check: `client_swing.gd` mirrors the hold and checks the server's answering vitals lands
within `SPEND_SLACK` (2) points of the drawn bar; more than a quarter off fails. Stats:
`spend_matched`, `spend_off`, `spend_worst`.

Known: a cost that rounds to no whole-point change (none today; the cheapest light swing costs
more than a point) would hold until the confirm, a round trip, then come back. Harmless.

This run also fixed #336's red CI: the night check wanted a walker "grabbed" line, but all
that night's grabs were sprinters, logged as "swiped" (see gameplay's night-wear note).
