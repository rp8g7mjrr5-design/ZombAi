Done: part of "**Keep `main` green and CI quick.**": main's red run 50107632351 (gameplay_gloam's "left no cloth") (ws/builder/cloth-pickup-retry)
gameplay_gloam presses E again until the cloth's toast comes and says whether the cloth never fell or was never taken.

Follow-ups:
- [ ] If any behaviour still sends a lone c2s_place that the server may drop within `PLAY_REQUEST_GAP` of another behaviour's, give it the same retry (or do the bot-level TOO_FAST item, which would cover c2s_place too). *Fun: fixes reach players the same day.*
