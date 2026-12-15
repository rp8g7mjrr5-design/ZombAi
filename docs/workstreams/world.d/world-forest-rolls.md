Part done: "Basics 3, the forest and flora rolls without threads" (claude/project-thread-9z41sl)
A wood-or-field answer from the island's own noises (`WorldGen.wood_or_field`, exact at any height) lets the forest skip the ground on fields for tries only a wood keeps, and the wildflowers skip woods before reading it: about 50 to 110 ms off the forest and 110 to 170 ms off the flora, spot for spot the same.

Follow-ups (keep in the same item):
- [ ] The forest's kept trees still pay most of `Props.scatter`: the slope's two heights (about 165 ms v3, 250 ms v4) and the beach ring `near_sand_at` (about 240 ms, 335 ms, 16 `surely_dry` looks a tree on low ground, true for only about 140 trees). An exact "no sand within r" for the whole ring at once (one floor for the disc) would be the next real cut.
- [ ] The boulders (about 100 ms) want forest, stone hills or pine hills: on "field" spots only the stone hills' height rules can keep one, so a ceiling under them (mount at most 0.25 and `surely_dry` not over `SNOW_LINE`) could skip those reads too. Small; only with the ring above.
