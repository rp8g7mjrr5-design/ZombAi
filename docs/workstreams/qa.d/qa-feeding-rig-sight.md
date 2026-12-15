Done (part of): "Keep `main` green and CI quick" (claude/project-thread-tovykl, carries ws/builder/night-posts-clear's fix too)
`/gloam feeding` rigs its pack at `HOUND_SIGHT + WANDER_RADIUS + 4` (36 m) instead of 30 m: a hound wandering its 8 m came to 22 m, inside its 24 m sight, and hunted (#652's bot test run 49424382021).

Follow-ups:
- [ ] #652 is superseded by this PR (it carries #652's two commits). Close #652 once this one lands.
- [ ] Other `/gloam` rigs that promise "past its sight" with a wandering walker: check each keeps sight + WANDER_RADIUS of room (only `feeding` and the bow's night `SUMMON_FAR` say so; the bow's walker is unbound and only lingers, so it was left alone).
