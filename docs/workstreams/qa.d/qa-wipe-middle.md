Done: "Hard rules 1 and 6, the wipe in the middle" (the other half of the restart item) (ws/builder/wipe-middle)
A wipe phase beside the basics run: a 1.5 km island wiped 95 s after it starts (`--wipe-in`), one bot sent off by the wipe and one back from the one-minute warning, both checked on the new island and in the store; it found and fixed the wipe line never reaching players.

Follow-ups:
- [ ] The wipe phase plays on generator v4 with wipes rolling v4 again, so it never crosses generators. At the next generator bump (v5), run it once from the old to the new version (a v4 island wiping into v5) and check nothing built on the old one stands up on the new.
- [ ] The real client after a wipe: it gets the line and the connection drops, then the player logs in by hand. Check in a client smoke run that the line shows on the login screen (or wherever the client puts a send-off reason), not only in the chat feed that closes with the world.
