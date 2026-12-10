### Hay meadow (generator v4)
- `IslandGen._place_hay_meadows` (seed*6197+241): farmland first, then farmland or moor, kept off the roads. It's a plain copy of the sawpit placer.
- `RuinLayout.hay_meadow`: 3 or 4 haystacks across the back (z -6), two rows of stooks, the cart reused as a wain with a new `hay_load` over it, a body in the stubble with a `scythe` beside it.
- Kit: `_haystack` is six RuinRound courses (it bellies out, then draws in) and is seen far off. `_stook_row` makes pairs of leaning sheaves, with about one in seven knocked flat. `_hay_load` lists with the cart's fixed roll (0.22 about BACK, as `_cart` leaves it). `_scythe` is new.
- Tried: haystacks on the RuinThatch layer at first, but that's a box layer, so they came out as stepped square blocks; switched to RuinRound. I also tried two ropes over each stack, but as thin boxes they stuck out of the top like boards, so I took them out.
