# Showdown package versioning

Current release: **2**, compiled as `Showdown_v2.u`. Game class: `Showdown_v2.ShowdownGame`.

The settings file remains `showdown.ini`, with active section `[Showdown_v2.ShowdownConfig]`. The installer migrates `[showdown.ShowdownConfig]` or earlier versioned sections. Stable `config(Showdown)` declarations retain the established filename.

Underlying gameplay verification is documented in `RELIABILITY-20261017.md` (164 passing online checks). Package/settings checks are documented separately in `PACKAGE-VALIDATION.md`.

Every release uses its own compiled namespace, localization/cache records and compressed redirect names. The pipeline rewrites source references and embeds imported assets before UCC compiles them. Simply renaming a compiled binary is insufficient. Any changed distributed binary requires the next version. Existing numbered releases are immutable.

## Preserve existing settings

Extract the ZIP and stop the game/server before running its installer:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install-Showdown-v2.ps1 -SystemPath '<UT2004>\System'
```

Settings filenames remain stable. The installer migrates old or earlier-version class sections into the new namespace, preserving customized values. Existing current-version settings take priority, missing values come from the latest older section and then release defaults. Old sections, unknown keys and input bindings are retained. Changed INIs receive unique backup files. Reinstalling does not reset settings. Do not copy release defaults over an existing customized INI.

Class references in game URLs, voting options and package registrations inside System INIs are migrated too. Update external launch scripts and hosting control panels manually; these are outside the System INIs. Upload matching `Redirect/*.u.uz2` files to the redirect. Old packages can remain installed; no cache deletion is needed.

Canonical developer source/root defaults retain their family names. Ship the rewritten `Source`, `System` and `Config` from the release. The original config declarations retain established filenames.

## Build the next version

Synchronize root `VERSION`, `ReleaseVersion`/`GameName` in the game class, localized game labels, root build INI and changelog. Prepare a fresh isolated build runtime beside writable System, with native compiler/dependencies and content paths supplied by a base compiler INI. From the project directory:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\package-release.ps1 -Action stage -StageRoot '<fresh build root>' -BaseIni '<compiler ini>' -ReleaseDate 'YYYY-MM-DD'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\package-release.ps1 -Action build -StageRoot '<fresh build root>'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\package-release.ps1 -Action package -StageRoot '<fresh build root>'
```

The workspace `ReleaseTools` pipeline rejects stale output, source/version disagreement, modified binaries and existing releases. It produces `Releases/vN`, `Releases/Showdown-vN.zip` and `release-vN.json` with SHA256 hashes. Never compile root unprocessed source for distribution.
