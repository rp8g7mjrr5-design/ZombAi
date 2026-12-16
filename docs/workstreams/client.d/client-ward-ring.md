Done: **See the hearth ward** (follow-up from the hearth ward): a faint warm ring of light at your claim's edge in build mode while a lit brazier wards it (ws/builder/ward-ring)
In build mode a faint ember band lies just inside your pegs while a fire burns in a brazier of yours on your claim; read by the server's own `BuildPieces.ward_centres` from the pieces and fires the client already gets.

Follow-ups:
- [ ] Look at the ward band on a real GPU at golden hour and at night under Forward+ (CI and the shots render on Compatibility): if it disappears under tall grass from over the shoulder, raise `BuildPieceProps.WARD_LIFT` a little or widen `WARD_BAND`, never brighter than `BuiltPieces.WARD_ALPHA` 0.2.
