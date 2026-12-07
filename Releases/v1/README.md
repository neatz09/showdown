# Showdown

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

Build: `ucc make -ini=<absolute path to ShowdownBuild.ini>` from the build install's System directory, with this folder installed as `showdown` beside System. Move the old `showdown.u` and `.ucl` aside first; UCC otherwise skips recompilation.

Game class: `showdown.ShowdownGame`. Settings: `[showdown.ShowdownConfig]` in `Showdown.ini`.

The current numbered build is `Releases/Showdown-v1.zip` (unpacked: `Releases/v1`). See `VERSIONING.md` for the release workflow, `RELIABILITY-20261017.md` for gameplay verification and `AUDIT-20261017.md` for the initial selector review. Prior dated packages remain unchanged. No build has been deployed to Steam or a production server.
