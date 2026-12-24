Owner, 2026-12-18 (project thread): "Why cant i get a beautiful looking fully polished model".
On 2026-12-24 they picked "Free human base model, our clothes" on the card (over "keep it all
in code" and "artist-made or licensed"). This is the first step: the skin that shows near the
camera.

**What shipped**
- `tools/base_body/fetch_makehuman.sh` (sparse clone of makehumancommunity/makehuman at a
  pinned commit, data folders only) and `tools/base_body/build_base_body.py` (numpy, pyfqmr):
  base mesh hm08 + macro targets (young man, average muscle and weight) + head targets for the
  four Appearance faces; posed by MakeHuman's own rig with linear blend skinning (fingers
  relaxed or rolled into a fist, thumb across; a Zombai's jaw dropped 0.16 rad and head-age and
  head-fat targets); the head fitted per axis by least squares on landmarks (eyes, nose tip,
  lips' line, chin, crown, back of skull, ears) onto the sculpted head's, fading out down the
  neck to 1.42 m inside the collar; the hands rigidly onto our wrists by the forearm and the
  index-to-little knuckle line. Simplified (6,200 triangles a head, 2,600 a pair of hands,
  borders kept). Output `game/assets/base_body/base_body.bin`, about 1 MB, plain arrays;
  rebuilt byte-identical from a fresh fetch.
- `RealBody._base_part(key)` / `_load_base`: the LOD 0 "head", "hands" and "fists" parts come
  from the file; everything after (paint, AO probes on the sculpted field, bone weights by
  position, shader paint for brows, lips, lids) is unchanged, so hair, beards, hoods, eyes,
  blinking and winces still work. Missing file: the sculpted parts stand in.
- Shader: the painted fist creases are gone (the fist has real fingers now).
- Export presets include `assets/base_body/*.bin` for the clients (the server never builds
  bodies).
- CLAUDE.md hard rule 3 gains its second exception; design bible "The human base body"; art
  bible section 3.

**Cost.** Near bodies went down: default 24,800 to 23,832, the busiest 28,448 (was ~29,600).

**What didn't work / watch**
- First fist curls bent the fingers backward: MakeHuman's rotation-plane normals face the back
  of the hand, so curls are negative (`CURL_SIGN`).
- My first mouth landmark picked a point inside the mouth (the midline includes it); now the
  lips' line is 40 % of the way from the nose tip to the chin, on the front surface.
- AO still probes the sculpted field, which only roughly matches the new head; no dark
  patches showed in the shots, but look there first if a face shows odd shading.

**Next (notes to self)**
- The eyes sit a touch deep in the new lids; try the eyeballs 1 to 2 mm forward.
- The far body (12 to 32 m) is still sculpted: bake a far head and hands from the same file
  (simplify to ~600 triangles) so the switch at 12 m doesn't change the face.
- The hair, beard, cap and hood are still sculpted over the old skull. `RealBody._tuck` pulls
  the base head's scalp (and its jaw and neck under a short or full beard, the head key's
  second field 2) 1 mm inside the old surface, at most 15 mm, fading out round the eyes, nose,
  lips and ears. Without it the shaved hair and beards showed skin in patches and the felt
  cap's lining showed over the forehead. Shots of every hair, beard and headwear option:
  project files `art-direction/base-body/`. The shaved hairline is still ragged (it was
  before too); hair rebuilt over the new skull would fix it properly.
