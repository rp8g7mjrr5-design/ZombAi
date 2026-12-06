Done: "Basics 2, Combat 4: wear and repair." (ws/builder/wear-repair)
Tools and weapons wear per landed blow and per finished gather (150 wood, 300 stone), crack at 15% left (a sound and a mark on the hand bar), break only after a use lands, repair at any bench for half the raw parts; add-only `characters.wear` (migration 0013), protocol v20 (`s2c_wear`).

Follow-ups:
- [ ] Others hear your weapon break (follow-up from Combat 4): only the owner hears the crack and the snap today, because nobody else is told. Ride the next protocol bump that tells others what you hold (the "others see what you hold" item) with a break event for everyone in view. *Fun: a friend's club snapping mid-fight is a moment you both hear.*
- [ ] Wear in the night skirmish (take with Combat 6): seed a night bot with a club a few uses from its crack (`/vitals wear wooden_club 3`), check it hears the crack and the snap and fights on bare-handed, then repairs at a bench after the night. *Fun: proves the warning really comes before the break.*

