<p align="center">
  <img src="assets/auralis-icon.png" width="112" alt="Auralis icon">
</p>

<h1 align="center">Auralis</h1>
<p align="center"><strong>Your music, in light and words.</strong><br>Native macOS edge lighting, artwork colors and synchronized desktop lyrics.</p>

<p align="center">
  <a href="https://github.com/AmithhSandesh/Auralis/releases/latest">Download latest release</a> ·
  <a href="docs/USER_GUIDE.md">User guide</a> ·
  <a href="CHANGELOG.md">Version history</a> ·
  <a href="docs/DEVELOPMENT.md">Build from source</a>
</p>

Auralis is an original, subscription-free SwiftUI/AppKit music companion for **Apple silicon Macs running macOS 14 or later**. It pairs the desktop Apple Music or Spotify app with flowing screen-edge light, artwork-derived colors, full-line lyrics and a floating now-playing card.

**Current version: 2.3.1.** Personal builds are ad-hoc signed and **not Apple-notarized**. Historical releases are archived for traceability; use the latest build for fixes. Intel Macs and browser players are not supported by these binaries.

## 2.3.1 functional audit

The latest maintenance patch preserves Music/Still mode when applying the vivid appearance preset, retains actionable capture errors, and runs Core Audio lifecycle calls off the UI thread with bounded waits. The installed patch passes **90 automated checks**. Live app tests covered lyric styles, lighting modes/presets, settings export/import, shortcuts, presentation mode and both audio sources.

One native audio startup timed out, then recovered through source switching. The UI now remains responsive and offers Retry audio. Spotify and physical hardware/power scenarios remain partly unverified. Read the [full functional audit](docs/validation/Auralis-2.3.1-Functional-Audit.md) for the exact pass/limitation matrix.

## 2.3 reliability repair

Version 2.2’s main-thread scripting workaround did not eliminate a recurring SwiftUI executor crash. **2.3 runs music scripting in a separate signed helper**, with bounded requests and recoverable errors. The SwiftUI process no longer executes NSAppleScript.

On **macOS 14.2+**, a native **Core Audio process tap** measures audio without a screen stream or window enumeration. This replaces the display-capture path that continued returning permission denial on the development Mac. macOS 14.0/14.1 retain the older ScreenCaptureKit fallback. Both require the appropriate macOS capture permission; no microphone is used.

Capture startup is serialized, cancellation and player changes are reconciled safely, and permission failures stop automatic request loops. Lighting now offers **Retry audio**, **Capture permission settings**, and precise waiting reasons. Full-screen hiding also suspends capture; switch it off if you want visuals/audio response over full-screen apps.

**Live Apple Music capture was verified** from the installed 2.3 build: measured levels changed from 0.09 to 0.41, and rhythm activity changed from Gentle flow / 1.3× orbit to Driving rhythm / 2.1× orbit. No audio was recorded or uploaded. See the [2.3 validation report](docs/validation/Auralis-2.3-Validation.md).

## What it does

| Feature | Experience |
| --- | --- |
| Music-aware lighting | Local audio energy and detected musical onsets change orbit speed, edge-wave reach and soft pulses. Faster detected activity produces faster motion; sustained passages settle into a gentle flow. |
| Artwork colors | Accurate or Vivid palette extraction with transitions and manual color controls. |
| Disco orbits | Layered comet trails and rising/falling waves follow the rounded screen perimeter, with speed, thickness, glow and brightness controls. |
| Complete lyrics | Canonical full lines, measured wrapping, previous/current/next context and real word highlighting when supplied by the provider. |
| Aurora presentation | Drifting artwork-color clouds behind a dark reading surface; Karaoke, Neon, Cinema and Glass are also available. |
| Two desktop players | Apple Music and Spotify metadata, playback position and controls through macOS Automation. A playing app wins over a paused app; foreground playback takes priority when both play. |
| Everyday controls | Scene presets, settings import/export, per-display layouts, global shortcuts, quiet/presentation mode and energy/accessibility controls. |

The audio follower reacts to energy and onset activity; it is **not a guaranteed BPM estimator**. Gentle or beatless music may produce little rhythmic activity. Without audio capture, motion is decorative rather than driven by the song’s sound.

## Install and start

1. Download **Auralis-2.3.1-AppleSilicon.dmg** from the [latest release](https://github.com/AmithhSandesh/Auralis/releases/latest).
2. Quit older copies, open the DMG and drag **Auralis.app** into **Applications**, replacing the previous copy.
3. Open Auralis, start a song in desktop **Apple Music** or **Spotify**, and approve macOS Automation when requested.
4. Choose **Lighting → Disco → Enable audio** for automatic fast/slow response. Keep **Music player only** selected and approve the capture permission yourself.
5. Choose **Lyrics → Aurora**. The Disco preset also selects Aurora.

If Reduce Motion keeps animation still, Lighting explains why and offers **Enable animation in Auralis**, an app-only override. Your audio opt-in is remembered, but macOS permission is still required.

If macOS blocks this personal, unnotarized build, review the source and use the normal **Privacy & Security → Open Anyway** flow if you choose to trust it. Do not disable Gatekeeper. Rebuilt copies may need permissions again.

## Lyrics and privacy

Automatic lookup tries **LRCLIB exact lookup → relaxed lookup → ranked search → lyrics.ovh fallback**. It uses real line/word timing when available. Untimed results are labeled as reading mode; no vocal timing is invented. A recording picker, per-song offset, cached results and local imports help with mismatches.

- Audio is processed locally. No microphone, audio recording or audio upload.
- Artwork comes from the player-provided URL or local Apple Music artwork.
- Online lyric lookups send song metadata to the lyric providers. Coverage and synchronization vary by recording.
- Preferences and cached lyrics stay in your Mac user account. There is no telemetry or account system.
- Capture suspends when the app is inactive, playback pauses, visuals are hidden or the screen locks. Secure lock-screen overlays are unsupported.

See the [user guide](docs/USER_GUIDE.md) for permissions, settings and troubleshooting, and [third-party notices](Third-Party-Notices.md) for service and dependency information.

## Build and test

Install Apple’s Xcode Command Line Tools, then on an Apple silicon Mac:

```sh
git clone https://github.com/AmithhSandesh/Auralis.git
cd Auralis
./build.sh
```

The build script compiles the bundled Yams/libyaml sources, builds the app, signs it locally and runs its deterministic checks. It does not need a package download. Build output is `Auralis.app`; temporary compiler work stays outside Git.

```sh
./Auralis.app/Contents/MacOS/Auralis --self-test
./Auralis.app/Contents/MacOS/Auralis --lookup-tests
./Auralis.app/Contents/MacOS/Auralis --capture-tests
```

Version 2.3.1 has **90 passing deterministic checks** covering parsing, matching, stale-response handling, preferences, stereo audio, word timing, lyric fitting, rhythm behavior, player selection, isolated scripting IPC and asynchronous capture lifecycle changes. The provider fixture checks do not require live service calls. [Validation details](docs/validation/Auralis-2.3-Validation.md) distinguish automated checks from live observations.

Apple Music’s live word-synced display and Aurora controls were visually checked. **Spotify live playback remains unverified**; its selection logic has fixture coverage. Live Apple Music capture was verified with the new audio-only backend. The macOS 14.0/14.1 fallback and 14.2–25 process-ID selection branch were not live-tested on the macOS 27 development Mac. Signing verification does not imply Apple notarization.

## Release history

| Tag | Main change |
| --- | --- |
| [v1.0](docs/releases/v1.0.md) | Initial native lighting, lyrics and player companion. |
| [v1.1](docs/releases/v1.1.md) | Automatic online lyric fallbacks, reading mode and vivid lighting. |
| [v1.2](docs/releases/v1.2.md) | Separate flowing Disco mode with adjustable speed. |
| [v2.0](docs/releases/v2.0.md) | Reliability fixes, real word timing and everyday Mac controls. |
| [v2.1](docs/releases/v2.1.md) | Complete lyric lines, new styles and rising edge waves. |
| [v2.2](docs/releases/v2.2.md) | Rhythm-driven comet orbits, Aurora lyrics and stable player selection. |
| [v2.3](docs/releases/v2.3.md) | Isolated music helper, native audio-only capture and capture lifecycle recovery. |

Each version has a separate commit, annotated tag, release notes and original installer/source artifacts with SHA-256 checksums. The six commits were **reconstructed from saved release archives in version order**. They preserve those snapshots, not a fictional history of intermediate edits or original commit dates. Repository documentation was added in a subsequent commit. Version 2.3 is a new repair commit developed after publication of those six archives. See [development notes](docs/DEVELOPMENT.md) for the layout and historical source checks.

## License and credits

Original Auralis source, icon and sample text are covered by the [MIT license](LICENSE.txt). Yams and libyaml retain their own MIT notices under `Vendor/Yams` and in [third-party notices](Third-Party-Notices.md).

Auralis is an independent implementation inspired by public ambient-lighting and lyric-display features. It does not contain or redistribute Lumn or Verci app bundles. The source license grants no rights to third-party song lyrics, artwork, trademarks or those products.
