### The brute's heave (2026-12-10)

- `ZombaiBody._heave(p, t, still)`, called at the end of `lumber` with `still = 1 - go`: one breath every `TAU / HEAVE_RATE` (about 3.5 s). The breath in (`pow(max(sin), 0.7)`, quick and full) straightens the spine and chest by up to `HEAVE`, lifts the head 0.12 rad, spreads the upper arms 0.07 rad and raises the root 1.2 cm; the breath out sags the other way, gentler.
- Walking it fades out (the stride's own roll and sink carry the weight). Walkers and sprinters are unchanged.
- `t` already carries a per-walker offset, so two brutes side by side never breathe together (see the shots: one in, one out).
