# Showdown package-versioning checkpoint - October 17, 2026

Current version: **2**. Latest release: `Releases/Showdown-v2.zip`, unpacked `Releases/v2`. See `VERSIONING.md` for new package names, installation/migration and build workflow. Stable INI filenames are preserved; active sections now use versioned namespaces. `PACKAGE-VALIDATION.md` records the native build, settings migration and old-package client checks.

Local artifacts only; no Steam/production deployment or Git commit. Earlier checkpoint follows as historical context and uses the previous release names/workflow.

---

# Showdown checkpoint - October 17, 2026

Latest package: `Releases/Showdown-v1.zip` (unpacked: `Releases/v1`). Root `VERSION` is 1; canonical source: `Classes` (19 classes). See `README.md`, `VERSIONING.md` and `RELIABILITY-20261017.md` for changes and validation. Earlier dated releases remain unchanged.

Completed: selector redesign and initial bug fixes; safe nearby overflow starts with explicit pause/retry when none fit; original map pickup retention including loose weapons and mapper overrides; correct settled pickup positions on slopes; delayed-powerup timing and drop cleanup.

Versioning adds ReleaseVersion, Showdown v1 game/menu labels, startup logging and a ShowdownVersion server detail. The package name, game class and INI sections remain stable. package-release.ps1 validates synchronized identifiers and matching staged source, rejects overwrites and produces an immutable numbered folder/ZIP with SHA256 manifest. All 9 focused version assertions passed on a dedicated server and separate client without ScriptWarnings/Critical errors; evidence is under `Version1_20261017`. See VERSIONING.md for the process-scoped script invocation required by this workstation.

Final verification: clean source checker/predictor and UCC build; dedicated server plus two separate clients, 82 checks each on Rankin and FaceClassic, 164 total with zero failures. Final server/client logs have no ScriptWarnings or Critical errors. Tests and evidence are under `Reliability_20261017`; use the Complete logs identified in the reliability document.

No pending implementation/checks for this package. Remaining candidates from the user's list: stacked markers/floor distinction, WSUT integration and broader full-match scenarios. WSUT/high-latency coverage was not claimed in this pass.

All isolated test processes were stopped after verification. Packages are local only; no Steam/production deployment and no Git commit. Q2CTF was not modified.
