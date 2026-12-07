# Showdown reliability update - October 17, 2026

## Overflow starts

When the next picker has no unclaimed eligible start, Showdown searches around enabled authored starts. It adds a numbered overflow start to the same replicated draft pool only after the candidate passes these checks:

- Full player-sized sweep from the authored start and placement clearance, using at least a 30-unit radius and 48-unit half-height and allowing for larger pawn classes.
- Static, sufficiently level floor support under the center and all four footprint corners; moving platforms are excluded.
- Clearance from other draft starts, a small height change from the source and a nearby search radius.
- No water, damaging or destructive physics volume.
- The source start belongs to the picker's team when team-area spawning is enabled.

Overflow starts inherit the source's team and rotation. Bots use the authored source as their navigation anchor after spawning. Generated starts are removed at each round reset and are generated again if needed, so old placements do not survive changes to doors or hazards.

The existing 64-start storage limit remains enforced. If no safe candidate exists, the selector explicitly displays a paused draft warning, the server announces it once and retries every five seconds. A freed eligible start or a departing player allows the draft to resume. No occupied start is reused and no unchecked location is assigned.

Implementation: `ShowdownGame.BeginNextDraftTurn`, `CreateOverflowStart`, `ShowdownSpawnSafety.Validate` and `ShowdownOverflowStart`.

## Pickups

Original map pickups, including loose weapons and pickups attached to bases, are now retained after normal collection. `ShouldRespawn` puts the tracked actor in native Pickup's Disabled state. `Pickup.SetRespawn` then calls the state's empty StartSleeping function, leaving it hidden and unavailable until the next round. This preserves mapper-set amounts, sounds, events and subclass data on the original actor.

Between rounds, Showdown restores collision, AI desireability, pickup-base and inventory-marker links. Retained actors keep their settled map position and rotation; forcing an earlier transform snapshot could lift settled ammo above a sloping floor, which FaceClassic exposed during testing. Loose weapons keep their custom ammo quantities. Delayed powerups return to WaitingForMatch during the draft and receive their normal delay when the round starts; the existing immediate-powerup setting still applies. Death drops are removed, and disabled Redeemers remain excluded.

Custom pickups that explicitly destroy themselves instead of using the normal SetRespawn lifecycle still use class/transform reconstruction as a fallback; arbitrary private state from a destroyed actor cannot be recovered by this mechanism.

## Verification

The production package contains 19 classes. The source checker passed, the predictor reported `ok`, and production UCC compilation completed with zero errors/warnings.

The isolated regression fixture restricts the initial draft to one authored start for two separate clients. It verifies automatic overflow creation, unique assignments and both players spawning alive at separated positions. It also verifies a visible pause and recovery when starts are disabled, the 64-slot bound, actual customized pickup grants, one-use dormancy, preservation of the original actors and overrides, no duplicate resources, removal of death drops, delayed powerup behavior, remote-client hide/show updates and subsequent round transitions. Existing selection/replication/disconnect checks are included.

Authoritative artifacts live under `Reliability_20261017`. Production source is `Classes`; diagnostic probes are excluded from release packages. This update does not claim WSUT or high-latency verification.

Final results: **82 checks on DM-Rankin and 82 on CTF-FaceClassic, zero failures (164 total)**. Final server and both client logs on each map contain no ScriptWarnings or Critical errors.

- Build: `Reliability_20261017/System/ReliabilityBuildSettled.log` (core and probe, zero errors/warnings).
- Final fixture: `Reliability_20261017/System/ReliabilityProbeComplete.log` (zero errors/warnings).
- Servers: `Reliability-RankinComplete-Server.log` and `Reliability-FaceComplete-Server.log` in the artifact's System directory.
- Clients: corresponding `Reliability-<map>Complete-Red.log` / `Blue.log` under RedClient/System and BlueClient/System.

Earlier intermediate logs are retained as diagnostics. They include the sloping-floor regression and fixture corrections for delayed armor availability, immediate recollection by standing receivers and separate-client startup with `-newwindow`. The Complete logs above are the final results.

Current package: `Releases/Showdown-20261017-r2.zip`. Earlier releases remain unchanged. This build is saved in the workspace and has not been installed into Steam or a production server.
