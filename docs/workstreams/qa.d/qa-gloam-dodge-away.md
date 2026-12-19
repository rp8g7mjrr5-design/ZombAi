Done: Keep CI green: #719's PR run red on `gameplay_gloam` "walker 9's grab landed through our dodge" (run 50408997864) (ws/builder/gloam-dodge-away)
The gloam bot dodges away from where the wire shows its walker; a dash a solid cut short is counted and tried again, and a hurt with the walker out of reach isn't read as its grab.

Follow-ups:
- [ ] If `gameplay_gloam`'s `dodges_walled` or `other_hurts` are often above 0 in CI, start the /gloam fight clear of built pieces too, not just fires (`clear_of_fires`).
