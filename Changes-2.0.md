# Auralis 2.0

## Fixed

- Atomic preference restoration and color persistence.
- Full band identities, source/recording identity and stale result rejection.
- Per-recording timing offsets and remembered manual recording selection.
- Numeric and HTTP-date backoff handling across lyric providers.
- Stereo energy measurement and smoothed attack/release.
- Legacy LRC import access after identity migration.
- Malformed timestamp bounds and import size limits.

## Added

- Online Lyricsfile YAML word/line timing, spacing and end times via vendored Yams.
- Setup diagnostics, full lyric reader and manual recording search.
- Five built-in presets, custom presets and settings import/export.
- Accurate/Vivid dominant artwork palettes and smooth transitions.
- Selected-player/system audio filters, bass response and sensitivity.
- Capture suspension/reconciliation for inactive, hidden and sleeping states.
- Energy saver, battery/Low Power adaptation and paused/absent player polling backoff.
- Global shortcut registration plus native Controls menu commands.
- Quick Controls, optional Dock hiding and launch-at-login integration.
- Presentation/full-screen/app exclusion controls.
- Stable display identifiers, per-display layers and fallback behavior.
- Lyric drag editing, separate interactive player panel, corners/insets and notch-aware geometry.
- Cache controls, privacy-conscious diagnostic export and release preparation scripts.

## Verification and remaining work

48 deterministic checks pass; live timed/fallback retrieval and native app/UI checks pass. Hardware-specific and long-running validation remains as detailed in README. Developer ID/notarization and signed automatic update delivery remain unconfigured because publisher credentials and hosting were not supplied. Secure lock-screen display remains unsupported.
