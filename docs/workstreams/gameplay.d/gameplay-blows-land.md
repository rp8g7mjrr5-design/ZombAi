Done: owner thread 2026-12-17, "combat in general sucks right now we need to make it more precise" (claude/project-thread-t368yx)
A melee swing that settled on a walker follows it through its windup within SwingTrack's bound (client and server), and the server strikes walkers and grazers where the swinger was shown them over the last 0.5 s as well as where they are now (SwingTrack.as_seen). ImpactPrediction trusts more of the swing to match.

Follow-ups:
- [ ] Measure the client's real view lag on the live world (WebSocket, Railway) and trim SwingTrack.SEEN_SECONDS to it if it is well under 0.5 s.
- [ ] The bow: the server already checks arrows against where you saw the target; consider a short travel time for the arrow so leading a far shot is a skill, not lag.
