# Showdown versioning

The current selector and reliability build becomes **version 1**. Prior dated packages remain unchanged as historical builds.

Keep these identifiers synchronized when releasing the next whole-number version:

1. Root `VERSION`.
2. `ReleaseVersion` and `GameName` in `Classes/ShowdownGame.uc`.
3. The public game description and localized `GameName` in `showdown.int`.
4. The current release entry in `CHANGELOG.md` and `README.md`.

The selector reads the compiled version accessor. Server startup logs and the `ShowdownVersion` server-detail field report the same identifier. Existing package/game names and `[showdown.ShowdownConfig]` remain stable so INI settings and game URLs carry over.

Compile the core package from a fresh source staging directory, moving old `.u`/`.ucl` output aside first. Verify the version in a live server/client run. Then package with:

```powershell
.\package-release.ps1 -RuntimeSystem '<build runtime>\System' -CompiledSource '<build runtime>\showdown\Classes' -ReleaseDate 'YYYY-MM-DD'
```

The packager rejects inconsistent version labels, source differences and existing numbered releases. It writes `Releases/vN`, `Releases/Showdown-vN.zip` and `release.json` containing version, class count and SHA256 file hashes. No diagnostics or test packages are included. The release date is supplied as a packaging parameter; use the release's local calendar date.

Gameplay package names are not automatically renamed. Rebuilt packages have new GUIDs; distribute the matching package with the release and restart test/server processes before validation.

Version 1 validation: source checker passed for 19 classes, predictor reported `ok`, and UCC compiled the core without warnings. A dedicated-server/separate-client check passed 9 version assertions with no ScriptWarnings or Critical errors, including server details, replicated game name and selector display. Evidence: `Version1_20261017/System/Version1-Final-Server.log`, `Client/System/Version1-Final-Client.log` and `Client/Screenshots/Shot00322.png`. The underlying gameplay build previously passed 164 online checks; those were not repeated for this metadata-only update.

On this workstation, Windows blocks direct `.ps1` execution. Run the local packager with process-scoped permission (this does not change the system's execution policy):

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\package-release.ps1 -RuntimeSystem '<build runtime>\System' -CompiledSource '<build runtime>\showdown\Classes' -ReleaseDate 'YYYY-MM-DD'
```
