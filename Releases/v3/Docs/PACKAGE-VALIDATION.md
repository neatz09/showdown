# Showdown v2 package/settings validation - 2026-10-17

- Native UCC compiled all 19 classes into the actual Showdown_v2 namespace, with zero errors or warnings. Combined Q2CTF/Showdown source lint passed for 106 classes. Matching versioned cache/localization and compressed redirect files were generated.
- Installer migration preserved custom starting/max health 143/180, armor 42/190, round limit 227, selection time 23, unknown keys and existing input bindings. Existing v2 goal score 11 took priority over legacy value 9. Old sections and UTF-16 User.ini encoding survived.
- A second installation made zero INI changes. Fresh installation retained every shipped default. A conflicting same-version package was rejected before any target writes.
- Dedicated-server/separate-client testing passed 10 assertions, zero failures: customized values loaded in the engine, new controller/HUD/game namespaces resolved and the remote version accessor returned 2.
- The client retained previous Q2CTF/WSUT/Showdown packages with unchanged hashes; the server had no legacy mod binaries. No package mismatch, project ScriptWarning or Critical errors occurred. The minimal test client emitted one stock GUI2K4 loading-screen warning about missing configured background images.

Evidence: `PackageVersioning_20261017/Evidence/migration-result.json`, `install-guards.json`, `live-Showdown.json`; native build/compression output at the artifact root; `System/Namespace-Showdown-Server.log` and `Client/System/Namespace-Showdown-Client.log`.

The prior gameplay build passed 164 online checks; see RELIABILITY-20261017.md. This namespace/settings pass does not claim full-match, high-latency or Showdown WSUT coverage. No production/Steam deployment occurred. Test processes were stopped after verification.
