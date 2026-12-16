# Career (story missions): where it stands and what it would take

Status in this port: **not built.** The Vita beta's README lists the career (challenges, progression, unlocks)
and online play as "not in this beta yet", and the upstream skate-3-rust-engine says gameplay parity is still
in progress. Converting more packs cannot add it: the data is already on the disc, it is the *code that runs
it* that does not exist yet.

What the free-skate beta already has that the career builds on: the sim, the districts and parks, the Object
Dropper, the front-end menus (the "ChallengeMap" entry is there but empty), customization, and the pack format.

What the career needs, in the order it can be built (each step is useful on its own):

1. **Progression store.** One save file for cash, unlocks and challenge results (the customization survey, step 4,
   already waits for it: shop locks and the career's unlock store are the same thing).
2. **Challenge data reader.** Decode the challenge definitions that ship in `missions.big` / the district data
   (objectives, locations, score targets, rewards) into a plain table at bake time.
3. **A handful of objective types** (score, line, trick, distance, "get to the marker"), each as a small piece
   of Rust that reads sim events. Start with the simplest and play them from a debug menu.
4. **The retail script natives.** Retail drives tutorial and story objectives with scripts (the object-dropper survey
   counts 25 natives for tutorial objectives alone); that needs a reader for the script format and an
   implementation of each native.
5. **Career front end.** The map, the team, the unlock screens, cutscene triggers.

Realistic scale: steps 1-3 are weeks of focused work; 4-5 are the bulk and are best done together with (or on top
of) the upstream engine's own career work, so the code is not written twice. Following upstream, and sending the
port's needs back to it, is the cheapest way to get missions.
