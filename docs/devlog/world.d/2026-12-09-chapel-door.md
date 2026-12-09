### Chapel front dressing (follow-up from #295)

- `RuinKit._chapel_front_dress` adds a plinth either side of the door, alternating long and short quoins up both front corners, jamb blocks and a proud lintel at the door, and a few thin darker courses across each half. Everything is 7 cm proud of the front face.
- It uses its own rng (the piece's seed + 1), so the rest of every chapel (wall tops, gable courses, rafters) is drawn exactly as before. This is a client-only look on the live v3 island: no loot spots or layout change. The new parts are near-range (not `far`); the far silhouette is unchanged.
- `landmark_shots.gd` gets a `chapel-door` view. Before/after: `/mnt/project-files/world/chapel-door/`.
