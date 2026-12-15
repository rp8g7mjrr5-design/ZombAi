Done: "`node_spots`' tree walk off the sand" (follow-up from #653; claude/project-thread-3i3rlt, claim `claim/builder-node-sand`)
The node pass stops reading ground it already read: each spot keeps the height the placement read (`WorldGen._spot_h`), and the look for sand reads the two slope heights only above the sand's top (`_near_sand_lazy`). `node_spots` on seed 1126 at 3 km: v3 about 780 to 640 ms, v4 about 990 to 790 ms, spot for spot the same.

Follow-ups:
- [ ] What is left of the sand ring in `node_spots` is `IslandGen.surely_dry` itself: about 13,000 calls (16 per low tree) at about 5.6 us, 75 ms. A disc-wide "surely dry" would need a proved bound on how fast `swell`, `detail` and `fen` can change over 5 m; only with that proof (an empirical bound could let a tree onto the sand), held to a frozen copy.
- [ ] The walk itself is still about 200 to 300 ms for about 80 trees (4,900 probes, a quarter in the sea): only if node spots lead a landing's timing again.
