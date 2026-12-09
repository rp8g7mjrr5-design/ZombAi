# Claimed land on the map (2026-12-09)

`MapWindow.claims(pieces)` turns every boundary stone in `BuildPieces.placed` into a ring:
the stone's sheet point and CLAIM_RADIUS on the sheet. `_draw` paints the rings under every other mark: yours in
HudStyle.EMBER with a faint wash (LAND_WASH 0.14), others' in MAP_INK. The legend gains "Your
land" once you have one. There is no new wire: the client already has every piece within the
s2c_pieces list, and a claim is a piece. Checked by eye with a software-GL render under xvfb (a
dark ring reads well on the painted relief). The art bible's restraint holds: a line and a
wash, no icons or text on the sheet.

Follow-up: a faint ring on the ground in build mode, so the edge is visible in the world too.
