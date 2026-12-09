# Leather tannings per traveller (wear and variety)

- `Palette.LEATHER_TINTS` holds five multipliers on the leather colour; `Carved.leather_tint(seed)`
  picks one by `hash(seed * 7919 + 131)` and `Carved.style` stores it as `leather_tint`.
- The far carved figure multiplies its `leather` and `dark` colours by it; the near RealBody
  shader multiplies the leather kind (k == 4) by a `leather_tint` vec3 uniform, set per look
  material, so it costs no extra draw or material beyond one per distinct look.
- Didn't work: the first tints (x0.68 to x1.22) were invisible at play distance; the leather's
  painted scuffs swamp them. Doubled the spread (smoke x0.45, pale x1.5).
- Bug caught by the test: `Color.to_html()` clamps above 1.0, so the pale tint (all channels
  over 1) keyed the same look material as untinted leather. The key uses `str()` now.
- The Zombai get a tint too (their style starts from a traveller's); their clothes shader drains
  it with the rest, which reads fine.
