Done: owner direction 2026-11-30, realistic characters slimmed to run well (claude/project-thread-061gho)
Every survivor and Zombai near the camera is a `RealBody` (about 20k triangles near, 4k far), the carved figure past 32 m and while a body builds.

Follow-ups:
- [ ] **A disk cache for built bodies** (`user://real_body/v<VERSION>/<key>.res`), so a look you have seen before shows at once on the next launch.
- [ ] **Soften the faces**: smoother jaw and cheek unions in `RealBody._head`, and try the eyes a touch deeper in the sockets.
- [ ] **Crowd shot in the smoke test** with 40 realistic walkers, to check the far LOD at a horde night.
