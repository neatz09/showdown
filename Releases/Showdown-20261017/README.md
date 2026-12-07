# Showdown

## 2026-10-17

- refresh spawn selection with a larger tactical overview, numbered team-state markers, hover feedback, nearby weapon labels and matching scrollbars
- fix remote-client marker and draft-player getters, countdown clock mismatch and departing-picker stalls
- restore consumed map health, ammo and nonweapon pickup bases between rounds and clear death drops
- filter disabled redeemer markers, recognize weapon subclasses and classic sniper, and prevent round-number overflow
- respect team-area restrictions in client selection and clamp starting health to a living value

Build: `ucc make -ini=<absolute path to ShowdownBuild.ini>` from the build install's System directory, with this folder installed as `showdown` beside System. Move the old `showdown.u` and `.ucl` aside first; UCC otherwise skips recompilation.

Game class: `showdown.ShowdownGame`. Settings: `[showdown.ShowdownConfig]` in `Showdown.ini`.

See `AUDIT-20261017.md` for verification and remaining edge cases. The packaged workspace build is `Releases/Showdown-20261017.zip`; it has not been deployed to Steam or a production server.
