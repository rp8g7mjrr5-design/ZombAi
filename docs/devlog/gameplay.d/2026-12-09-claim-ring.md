# The claim ring in build mode (2026-12-09)

A follow-up from the claim and the palisade: the map showed claims, but on the ground you had
to guess where 30 m ran out, and the palisade wants to be laid along that edge.
`BuildPieceProps.claim_pegs(at)` gives a peg every CLAIM_PEG_GAP (3 m) round CLAIM_RADIUS,
each on the ground under it (sunk 8 cm), none in water: 63 for a full ring. `BuiltPieces`
holds two more MultiMeshes (yours in the ghost's pale tint, others' in its smoulder) built in
`show_claims(pieces, near)` only when the set of claims within CLAIM_RING_RANGE (120 m) of
you changes, and shown only while build mode is open (`_update_build`; `_cancel_place`
hides them). Two extra draw calls in build mode, none otherwise. Client only: no server or
protocol change, so the bot test is unchanged and the unit tests cover it.

Tried first: one MultiMesh with per-instance colours, but the ghost materials are unshaded
see-through StandardMaterial3D with a fixed albedo; two instances kept the ghost's look.
