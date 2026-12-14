Done: **A crouch to sneak** (follow-ups from the ambush and the sneak) (ws/builder/crouch)
Hold C: a creep at 0.3 of the run, soft steps, and walkers, brutes and crawlers see you at 0.45 of their sight by day (0.7 at night); protocol v28.

Follow-ups:
- [ ] Playtest a quiet clear of a grade 3 ruin crouched and tune `Crouch.SIGHT_SHARE_DAY`, `Gloam.AMBUSH` and `SIGHT_BEHIND` with it (the tuning half of the crouch item; numbers are first guesses).
- [ ] A crouch-walk for the day herds: grazers bolt later from a crouched hunter (`Wildlife` flee radius), if hunting still feels like luck.
- [ ] Someone walking into view while another is already crouched sees them standing until they next press C (s2c_crouch goes at login and on change only, like s2c_block); send it as a body enters view if a playtest notices.
- [ ] The camera sinks a little with you when you crouch (client, `ActionCamera`), if the low body alone doesn't read from over the shoulder.
