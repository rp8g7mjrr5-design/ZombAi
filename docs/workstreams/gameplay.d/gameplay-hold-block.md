Done: "Combat 1: a block you can press" (ws/builder/hold-block)
Protocol v18: hold right click to block (c2s_block / s2c_block, `Guard`), the walker's grab passes `blocking` when it comes from in front, you walk while guarding; a held left click swings heavy. Hit-stop and camera kick had already landed (#299); the per-weapon hit sound is split out below.

Follow-ups:
- [ ] A hit sound per weapon and target (the rest of Combat 1's "hits that feel heavy"): today every landed blow is one `Sfx.thwack()`; a club, a spear and bare fists on a walker and on a grazer should each sound their own. *Fun: you hear what you hit with.*
- [ ] The guard against a walker's grab only: when Combat 5's sprinter swipes, pass `Guard.covers` and the guard state through its hit too (`Server.hurt(..., blocking)`), and the same for any blow added later. *Fun: one guard rule for every blow.*
