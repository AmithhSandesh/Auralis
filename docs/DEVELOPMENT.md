# Development and history

## Repository layout

- `Source/`: native application code and deterministic checks.
- `Vendor/Yams/`: bundled Yams 6.2.2 and CYaml/libyaml source and licenses.
- `Info.plist`, `AppIcon.icns`, `Entitlements.plist`: app metadata and signing inputs.
- `build.sh`: offline dependency compilation, app build, signing and checks.
- `release.sh`: optional Developer ID signing/notarization workflow. Requires your own configured identity and notary keychain profile.
- `docs/releases/`: version notes, archive checksums and a machine-readable manifest.
- `docs/validation/`: saved product audit, fix checklist and validation reports.
- `docs/USER_GUIDE.md`: full guide from the delivered 2.3 source snapshot.
- `assets/`: original project icon for the repository README.

Installers and original source ZIPs are GitHub Release attachments. Generated app bundles, build caches, credentials, user settings and downloaded lyric caches are excluded from Git.

## Historical source snapshots

There were no existing Git commits in this workspace. The history was reconstructed from six saved source archives, in their version order. Each `vX.Y` tag points at that archive's source snapshot plus the repository's release notes and ignore rules. Every archived source file was compared byte-for-byte with its tagged Git blob. The manifest records the original ZIP/DMG SHA-256 values, sizes and snapshot commit IDs. The source ZIP and DMG attached to each release are the original saved files; they were not rebuilt or silently modified during publication.

For example:

```sh
git log --reverse --oneline
git show v1.2:Source/Disco.swift
git diff v2.1 v2.2 -- Source/
git switch --detach v2.0
```

Tags are archival, including earlier bugs. Main contains the latest source and the polished repository docs. Documentation commits are separate from version snapshots. Each release’s SHA-256 file can verify the downloaded original artifacts with `shasum -a 256 -c` in their download directory.

## Testing and release limits

`--self-test` runs synchronous parser, matching, product, layout, rhythm and player-selection checks. `--lookup-tests` runs provider fixtures, not live network requests. Version 2.3 adds --capture-tests for asynchronous lifecycle checks: 83 checks total, including 3 isolated helper checks and 11 lifecycle cases. The 2.2 total was 69. Historical versions were checked for archive integrity, bundle version and tag/source identity during publication; this does not mean every old build was recompiled or live-tested again.

The 2.2 move of scripting onto the app main thread did not eliminate the recurring executor crash. Version 2.3 isolates NSAppleScript in Source/Helpers/AutomationHelper.swift, built and signed as AuralisAutomation. Source/AutomationBridge.swift exchanges structured replies through pipes with a bounded child lifetime. The main app no longer executes scripting. Modern audio capture uses ProcessAudioTap.swift, with the older SCK fallback retained for macOS 14.0/14.1. Apple's API guidance: https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/Multithreading/ThreadSafetySummary/ThreadSafetySummary.html.

Do not claim universal lyric coverage, exact BPM detection, Intel support, secure lock-screen overlays, verified Spotify playback or Apple notarization based on the existing checks. The capture path requires the user's macOS permission. Apple Music audio-only capture was live-verified in 2.3; platform fallback branches were not. Current distributed binaries are ad-hoc signed.

## Contributing

Describe the player, macOS version, display configuration and reproducible steps when reporting a bug. Avoid uploading private song caches or audio recordings. Changes to parser/matching/rhythm behavior should include focused regression cases; visual changes should retain full-line readability and Reduce Motion behavior.
