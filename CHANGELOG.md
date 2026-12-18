# Showdown releases

## Version 4 - 2026-12-18

- Draw a pointer on the spawn draft map; the engine showed none, so it was hard to tell which pin a click would take.
- Add a RANDOM button to the draft map (bottom-right, shown on your turn) that picks a random open spawn.
- Add an end-of-round summary between rounds: the result, every kill in order (killer, weapon, victim) and who was left standing with health and armor.
- When the draft timer runs out, tell the player which spawn they were given ("TIME UP - AUTO-ASSIGNED SPAWN n - near ..."), on the draft screen or over the start of the round.
- Remove unused code: the old spawn list box and scroll bar classes, the click-catcher button and unused screen-position helpers.
- Add `Tests/run-tie-test.ps1` and the `Tests/ShowdownTieProbe` package: an in-game regression test (59 checks, including the auto-assign notice, RANDOM button and round summary) for tie/draw resolution, disconnects and map picks. `-Manual` starts a two-client play session.

## Version 3 - 2026-12-07

- Fix rounds stalling after a tie: deaths in one frame are judged together, a full wipe is always a draw, and a decided round (including the last enemy leaving) can no longer sit until the time limit.
- Sudden-death health drain is at least 1 so a tied sudden death always ends.
- Redesign the spawn draft screen: live level behind, title bar with map, round and clock, red/blue score banners with team draft rosters, and a floor-plan map built from the path network where spawn pins are clicked directly. The start lists are gone; stacked starts are fanned out on the map.
- Fix spawn pins not responding to mouse clicks: the GUI controller keeps mouse buttons to itself, so an input interaction now takes the left press and locks in the highlighted pin.
- Drop the black boxes behind weapon and powerup icons on the draft map; icons get a soft shadow instead.
- Remove the per-death `GotoState ... Label not found` script warning when a player is knocked out of a round.

## Version 2 - 2026-10-17

- Compile actual versioned namespaces, with matching localization, cache records and redirect filenames.
- Add a backup-making installer to migrate INI sections, class references and client preferences while preserving customized/current-version settings.
- Enforce immutable numbered releases and SHA256 verification; changed distributed binaries require a new version.

## Version 1 - 2026-10-17

- Establish the current selector and reliability build as the first numbered release.
- Display the version in the game name, spawn selector, startup log and server details.
- Include the tactical spawn selector, checked overflow starts and retained pickup resets from the prior dated builds.
- Preserve the `showdown` package name, game class and existing Showdown INI sections.
