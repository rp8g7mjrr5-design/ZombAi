Done: Basics 3, `Motes.build`'s pool (about 12 ms every landing, every spark rolled from the resource nodes in GDScript) (ws/builder/motes-at-dusk)
`Motes.build()` makes an empty node; the pool is rolled by `Motes.fill()` the first time the motes show (dusk or a night landing). A daytime landing's sparks went from about 15.6 ms (build plus the login's set_dark pass) to about 5.9 ms.

Follow-ups:
- [ ] Basics 3, the first dusk's 12 ms: roll the motes' pool in slices over the evening (`DayNight` repaints from about sun height 0.3 down), so the dusk frame that turns them on finds them rolled. Only if a frame-time trace on a real client shows that one-off frame. *Fun: no hitch as the sun goes down.*
- [ ] Basics 3, the login's `set_dark` pass (about 5.8 ms for 4,093 nodes; it was 3.8 with the old ids map): the client calls `NodeProps.set_depleted` for every node at login, even the live ones that are already live. Let `_on_nodes_depleted` only touch nodes whose state changed (it needs `client.gd`; mind the owner's open PRs there). *Fun: you're swinging an axe the moment you land.*
