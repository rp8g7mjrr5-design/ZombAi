Done: Basics 2: paler near rags for the sprinter (ws/builder/sprinter-pale-rags)
The near sprinter's Zombai cloth is bleached by a `rag_bleach` shader dye set from `SprinterBody.style`; the carved far figure uses the same sum (`RealBody.bleach`).

Follow-ups:
- [ ] Check the bleached sprinter in a real island night on a GPU (client's "watch the sprinter in a real night" item): if the pale rags read too bright under the moon, lower `SprinterBody.BLEACH` (one number, near and far move together). *Fun: pale is a warning, never a glow.*
