## Old gallows (v4)

- `IslandGen.GALLOWS` (grade 1, radius 10, two per 3 km island), `_place_gallows` (seed*4643+127, after the inns): picks a road point, sets the site's rot so its local +x runs along the road and +z faces it, and stands the site `GALLOWS_ROAD` (7.5 m) back from the road. It is kept only if the road really runs past the front and no road runs through the centre (a bend or a junction would put the road through the stage).
- `RuinLayout.old_gallows`: gallows (stage, trap, two posts, beam, braces, 2-3 cut ropes, steps, a fallen ladder), a gibbet to one side (post, arm, strut, chain, a tipped cage of four bars and three bands), and three graves of the hanged behind, sometimes all opened. Loot: two bodies, a sack. Grade 1, so no chest.
- `RuinKit._gallows`, `_gibbet`. The posts, beam, gibbet post and arm are far parts, so the frame reads from down the road.
- I wanted crossroads gallows, but roads only meet in or near towns, where spacing turns them away; roadside it is. A crossroads finder is a follow-up.
- Note to self: the graves hide in tall grass in the shot; that suits a shallow pit of the hanged, but if players miss them, clear the grass on graves.
