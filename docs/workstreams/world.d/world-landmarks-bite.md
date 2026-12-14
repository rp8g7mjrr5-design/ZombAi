Done (part 1): **Basics 4: the landmarks bite back (v4)**, the barrows and the battlefield (claude/project-thread-dry3nl)
One barrow in three keeps a risen dead standing in its doorway at night (`Gloam.haunted`, `barrow_mouth`); crossing the old battlefield's line gets 2 (3 at night) of its dead up off the ground among the shields (`Gloam.rise_on_the_line`, `get_up`). Both only exist on generator v4 islands.

Follow-ups:
- [ ] **Basics 4: the landmarks bite back, part 2 (v4)**: the rest of the item, using the same spawn hooks in `Gloam.rise_at_ruins`: a rotbelly or two rising from the burning ground's lime pit at night, a pack idling at a forest feeding ground, and a denser spawn inside the plague hamlet's cordon (gameplay's Requests from world, 2026-12-09). *Fun: each grim place has its own way of biting.*
- [ ] Watch the battlefield's rising on a real client at night (a short render): the fallen appear already down (a trip past its fall), so check the first frame doesn't show a stander snapping flat; if it does, give `ZombaiFigures` a "start lying" pose for walkers that appear mid-trip.
