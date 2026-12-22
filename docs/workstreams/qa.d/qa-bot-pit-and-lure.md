Done: main's red run on cbca0cf (#738), the stake pit walk and the second /lure (ws/builder/bot-pit-and-lure)
Both bot checks failed on ordinary play (a walker turned aside on its way in, a second wounded grazer); they still fail on a real fault.

Follow-ups:
- [ ] **The pit walk on every run** (only if `pit_walk_round` shows up often in CI's bot stats): `/raise pitwalk` picks a moment or a side with no fire within `Gloam.FIRE_KEEPAWAY` of the way in, so the bot test always sees a walker fall in. *Fun: your stake pit is proven to work, every time.*
