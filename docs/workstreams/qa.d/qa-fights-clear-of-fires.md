Done: "The bot test's one-off `[client_dodge] 1.79 m off the server after a dodge settled` (run 48481385835), and bot06906_8 on main at 8045bdc (run 48546234104) getting no answer to any `/gloam` command and a sprinter that "closed at 0.3 m/s" for one bot only" (the bot06906_8 half; ws/builder/fights-clear-of-fires)
A lit campfire near bot *_8 held its summoned sprinter at the fire's ring; the scripted fights now wait until the bot stands clear of every lit fire, a failed sprinter fight lays its walker to rest, and any knock-down counts as a teleport for the view checks.

Follow-ups:
- [ ] The bot test's one-off `[client_dodge] 1.79 m off the server after a dodge settled` (run 48481385835): still unexplained; a dodge that ends against a lit fire's ring or a built piece is the first thing to rule out.
- [ ] `gameplay_ashore_grace` and the night bots (`qa_night_walkers`) don't wait for `clear_of_fires()`: add it if a night fight ever stalls by a fire.
