### Birch crowns sway (follow-up from the reeds sway)

- `Flora.layer_material("BirchCrowns")` now returns the reeds' world-sway foliage material ("reeds": 0.14 m at the top, t² from the crown's foot). That's no new material, so the node and flora cap stays at 9. The crown's foot sits on the trunk and doesn't move, so it never slides off.
- `test_birch_crowns_sway_with_the_reeds` holds it.
