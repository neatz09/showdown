# Showdown checkpoint - October 17, 2026

Latest package: `Releases/Showdown-20261017-r2.zip`. Canonical source: `Classes` (19 classes). See `README.md` and `RELIABILITY-20261017.md` for changes and final validation.

Completed: selector redesign and initial bug fixes; safe nearby overflow starts with explicit pause/retry when none fit; original map pickup retention including loose weapons and mapper overrides; correct settled pickup positions on slopes; delayed-powerup timing and drop cleanup.

Final verification: clean source checker/predictor and UCC build; dedicated server plus two separate clients, 82 checks each on Rankin and FaceClassic, 164 total with zero failures. Final server/client logs have no ScriptWarnings or Critical errors. Tests and evidence are under `Reliability_20261017`; use the Complete logs identified in the reliability document.

No pending implementation/checks for this package. Remaining candidates from the user's list: stacked markers/floor distinction, WSUT integration and broader full-match scenarios. WSUT/high-latency coverage was not claimed in this pass.

All isolated test processes were stopped after verification. Packages are local only; no Steam/production deployment and no Git commit. Q2CTF was not modified.
