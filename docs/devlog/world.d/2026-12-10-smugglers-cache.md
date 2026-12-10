### Smugglers' cache (generator v4)
- `IslandGen._place_smugglers` (seed*6151+233): the same sea-beach search as the salt pans (SALT_LOOK spots near the wet sand, past the pad's blend), but the spot farthest from any road wins, and it must be at least r+20 m off one. It faces the sea (local +z), like the pans.
- `RuinLayout.smugglers_cache`, grade 2: boat (reused), `contraband` (new: kegs with iron hoops under a three-panel oiled tarp, weighted with stones), firering (reused), `lantern_post` (new: unlit, no glow). Loot is a chest under the tarp, a body by the boat and a sack by the fire.
- My first keg colour (WORKED_WOOD lerp TRUNK) failed the muted check (saturation over 0.45); greyed it toward ROCK.
- Next: the tarp's ends are open. A gable end panel would close it, but the kegs showing through reads as intended for now.
