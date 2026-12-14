Done (part 1): **Generator v4 still lands fast with all its new places** (ws/builder/v4-layout-cache)
Measured v4 against v3 on seed 1126: the layout was the big new cost (0.17 s to 1.34 s); it now rides in the client's island file, so a v4 return landing's setup goes from 2.6 s to 1.5 s.

Follow-ups:
- [ ] **Generator v4's first landing, the layout** (follow-up from the v4 layout cache): wrecks, salt pans, smugglers' caches and fishing villages spend about 0.6 s turning away inland spots in `_site_ok`'s shore ring; draw their candidates along the coast instead of the whole disk (changes v4's placements, so before the 7 January wipe). Also `node_spots` (+0.45 s on v4) and the cold `BeachProps` (+0.5 s). *Fun: the first landing on the new island is as quick as the old one's.*
