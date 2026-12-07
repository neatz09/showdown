# Showdown

Current release: **version 2**, `Releases/Showdown-v2.zip`. Game class: `Showdown_v2.ShowdownGame`. Settings remain in `showdown.ini`, active section `[Showdown_v2.ShowdownConfig]`. Use the included installer to preserve custom settings. See `VERSIONING.md` for the current build/install workflow and `PACKAGE-VALIDATION.md` for validation. The following version-1 notes are historical.

## Version 1 - 2026-10-17

- establish the current selector and reliability build as version 1 with matching game, menu, log and server-detail identifiers
- add version consistency checks and immutable numbered release packages with source and sha256 manifests

## 2026-10-17 - reliability update

- add checked nearby overflow starts when the draft exhausts authored starts, with a visible pause and retry if no safe placement exists
- preserve original map pickups, loose weapons and mapper overrides across rounds without lifting settled ammo above sloping floors
- retain delayed powerup timing, restore pickup collision and navigation links, and clear death drops

## 2026-10-17

- refresh spawn selection with a larger tactical overview, numbered team-state markers, hover feedback, nearby weapon labels and matching scrollbars
- fix remote-client marker and draft-player getters, countdown clock mismatch and departing-picker stalls
- restore consumed map health, ammo and nonweapon pickup bases between rounds and clear death drops
- filter disabled redeemer markers, recognize weapon subclasses and classic sniper, and prevent round-number overflow
- respect team-area restrictions in client selection and clamp starting health to a living value

See `RELIABILITY-20261017.md` for the underlying gameplay verification and `AUDIT-20261017.md` for the initial selector review. Prior releases remain unchanged. No build has been deployed to Steam or a production server.
