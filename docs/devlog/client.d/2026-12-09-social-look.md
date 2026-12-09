# Travellers look at each other (social look)

- `client._look_for`: after the Zombai check, if nothing set a look and the traveller stands
  (anim speed under 0.5 m/s) and is in a looking spell (`SocialLook.looking(id, now)`: 45% of
  each 9 s period, phased by id), it looks at the nearest other traveller within
  `LOOK_FRIEND_RANGE` (6 m) who isn't behind it, eyes to eyes (`SocialLook.at` gives yaw and a
  clamped pitch). The animator's own easing (`LOOK_RATE`) turns the head in and out, so the
  spells' edges never snap.
- Client only, no protocol: the look is invented locally, the same rule for everyone in view.
  Your own traveller still looks where the camera does.
- A Zombai in view always wins: nobody admires a friend while one is coming.
