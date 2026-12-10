### Warming hands at a fire (2026-12-10)

- `Client.warm_of(fires, pos, yaw)`: a lit fire within `Campfires.WARM_RADIUS` (4 m) that the traveller faces (fully inside 0.54 rad, gone by `WARM_FACING` 0.9 rad), fading over the outer 45% of the radius. Every traveller, not just you: the client already has the fires list.
- `AvatarAnimator.warm` feeds `AvatarClips.idle(t, winded, cold * (1 - warm), warm)`, so a fire cancels the cold hug. `_warm`: upper arms (-0.6, -side*0.3), elbows -1.2 so the forearms rise in front of the chest, wrists back `WARM_WRIST` (-0.5) so the palms face the flames; every `WARM_RUB` (6.5 s) for `WARM_RUB_LEN` (1.6 s) the arms turn in to bring the hands together and scrub. The fidget fades out while warming.
- Took five tries: the first shots landed mid-rub and hid every change (pick a time past `WARM_RUB_LEN`); arms straight out at -1.25 read as a Zombai reach; turning the forearms over drooped the hands. Bent elbows with the wrists back is what reads as warming.
