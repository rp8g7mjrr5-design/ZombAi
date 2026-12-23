Done: Feet on the stair (ws/builder/stair-underfoot)
The mound stair is now a top you stand on, tread to tread, on the server and in the client's prediction.

Follow-ups:
- [ ] Walkers on the mound stair (and on foundations): `ZombaiView` draws them at `Terrain.height`, so their feet still sink into the treads. Draw them at the higher of that and `MoveSolids.floor_at`, once the owner's #667 (it holds `zombai_view.gd`) has landed. *Fun: the thing coming up the stair after you is on the stair.*
