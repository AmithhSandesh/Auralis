# Auralis 2.3.1 — crash isolation and audio recovery

A native, subscription-free music companion for Apple silicon Macs with macOS 14 or later. This update fixes the reproducible audit findings and adds setup diagnostics, preset management, recording selection, real online word-data support, audio improvements and Mac integration controls.

## New in 2.3.1

Vivid appearance adjustments preserve your chosen animation mode. Native audio start/stop runs off the UI thread; long HAL waits return a retryable timeout rather than freezing the app. Capture errors survive pause/resume until retry/success. 90 automated checks pass. If an audio-device timeout occurs, use Retry audio or briefly select All system audio, then return to Music player only. Provider, hardware and OS behavior still limit universal live verification.

## Previous 2.3 repair

- Music scripting now runs on the main thread of a **separate bundled helper process**, rather than inside the SwiftUI app. This replaces the incomplete 2.2 threading workaround after a recurring UI main-executor crash was reported. Helper errors/timeouts return a recoverable connection status.
- On macOS 14.2+, a **Core Audio process tap** captures only audio. It does not enumerate windows or start a screen stream. Music-player-only and system-audio modes remain available. macOS 14.0/14.1 retain a ScreenCaptureKit fallback.
- Capture starts are serialized. Cancelling a pending start, changing player targets and disabling capture safely reconcile the final requested state.
- Capture failures display error codes and stop automatic retry loops. **Retry audio** and **Capture permission settings** give explicit recovery controls.
- Audio waiting states explain playback pause, preview, disabled lights, Reduce Motion, lock/sleep, presentation mode and full-screen/app exclusions. Full-screen hiding also suspends audio capture; turn that option off if you want visuals over full-screen apps.
- 83 deterministic checks include 11 asynchronous capture lifecycle cases and 3 isolated helper checks. Live Apple Music capture was verified after switching to the audio-only backend; the measured level and rhythm speed both changed with the song.

After an update, macOS may need you to reapprove the rebuilt app. Enable the appropriate Auralis capture switch under **Privacy & Security → Screen & System Audio Recording**, complete **Quit & Reopen**, start playback and choose **Retry audio** if needed. On current macOS the **System Audio Recording Only** section has a separate switch. Use the installed copy in Applications.

## Previous 2.2 improvements

- Orbiting comet trails, bright cores and rising/falling waves follow the artwork palette.
- With **Lighting → Enable audio**, local audio energy and detected musical onsets drive animation speed: frequent hits increase orbit speed, sparse passages settle down. Continuous loudness alone is not treated as a fast beat. This is a rhythm/activity follower, not a guaranteed BPM estimator.
- Music and Disco both support this live response. Without capture they show a decorative animation. Choose **Music player only** to follow the selected Apple Music or Spotify app; macOS permission is required. Your audio opt-in is remembered across launches. Audio is processed locally, never recorded or uploaded.
- **Lyrics → Aurora** adds slowly drifting artwork-color clouds behind a dark, stable reading surface. The Disco preset selects Aurora. Full lines and real word highlights remain intact.
- Both desktop Apple Music and Spotify are supported. A playing player wins over a paused player. If both play, the foreground player wins; otherwise the existing player remains selected. Spotify's duration conversion, artwork URL and player ID are retained. Spotify was not installed for live verification; player-selection fixtures cover both paths.

### Recommended setup

Choose **Lighting → Disco**, then **Enable audio**, keep **Music player only**, and approve the macOS capture permission yourself. If the colors are static because of Reduce Motion, use the explicit **Enable animation in Auralis** button. Select **Lyrics → Aurora**. The speed slider multiplies the automatic response. Brightness, glow and sensitivity stay adjustable. Not all music has clear onsets; ambient or sustained passages intentionally use gentle motion.

The earlier 2.2 threading change did not eliminate the reported crash. Version 2.3 isolates the entire scripting runtime in a helper with bounded requests. Older releases remain archived and should not be used for this repair.

## Previous 2.1 improvements

- Fast flowing color chases and rising/falling bars on all four edges, using the song artwork palette. Disco selects vivid colors and a 2× default speed; speed adjusts from 0.5× to 5×.
- Complete lyric lines with measured wrapping and full canonical text, even when word timing is incomplete. Previous/current/next lines stay clear of the player card.
- Karaoke, Neon, Cinema and Glass styles with stronger contrast.
- If Reduce Motion keeps Disco still, Lighting shows an explicit **Enable animation in Auralis** button. This changes only the app preference.
- Wave animation works without capture; optional audio adds real audio energy. Provider timing and lyric coverage still vary by recording.

## Install / update

1. Quit older copies of Auralis using its menu-bar icon or Command-Q in its window.
2. Open **Auralis-2.3.1-AppleSilicon.dmg** and drag **Auralis.app** into **Applications**, replacing the older copy.
3. Open the copy in Applications. Visit **Setup** to check player, Automation, lyrics and optional audio response.
4. Open desktop Apple Music or Spotify and play a song. Allow Automation when macOS asks.
5. Audio capture is optional. Enable it only if you want real audio-reactive lighting, and approve the system permission yourself.

This delivered build is **ad-hoc signed, not Apple-notarized**. The Mac used to build it has no valid Developer ID signing identity. If macOS blocks launch, review the source and use **System Settings → Privacy & Security → Open Anyway**. Do not disable Gatekeeper. Rebuilt personal apps may require Automation/capture approval again.

No user account, activation, software subscription or lyric import is required for automatic online lyrics. Browser-based players are not supported.

## Audit fixes

- Preferences restore from one complete snapshot; color restoration cannot overwrite the remaining saved colors.
- Full band identities are preserved. Commas and ampersands no longer reduce “Earth, Wind & Fire” to “Earth.” Explicit feature credits can still be normalized conservatively.
- Track identity includes player, stable player ID when available, metadata and recording duration. Different recordings do not share stale lyric/artwork state.
- Timing adjustments are remembered per recording instead of leaking globally into other songs.
- Both providers use the same numeric/HTTP-date Retry-After parser.
- Audio processing combines all channels, including right-only stereo material, with attack/release smoothing.
- Malformed/oversized lyric timestamps and oversized imports are bounded.
- Old LRC files remain readable after identity migration. Downloaded and imported data are kept distinct for cache clearing.

## Music, lyrics and recording selection

The automatic path is LRCLIB exact lookup → relaxed lookup → ranked search → lyrics.ovh fallback. The app prefers real word-timed data when returned by the service and otherwise uses real line timing. It reads LRCLIB's documented **Lyricsfile YAML** format through the bundled Yams parser, including word spacing, Unicode and end times.

A running-app check successfully displayed online word-timed lyrics for the selected Apple Music track. Availability still depends on each provider and recording. Missing word timing is never invented, and there is no guarantee of coverage for every song.

The Lyrics tab contains:

- Word/line/untimed source status.
- Per-song timing adjustment; positive values advance timed lyrics.
- A static full-text reader for timed and untimed results.
- Manual title/artist search, recording lengths and a remembered **Use** choice.
- Optional enhanced LRC or Lyricsfile YAML import, up to 2 MB.
- Manual untimed reading pages by default. Optional automatic reading pages spread across the track duration; this is explicitly not synchronization to the singer.

Untimed lyrics remain readable without pretending to be karaoke. Instrumental/error notices fade from the desktop after the initial notice period; their status remains in the app. Paused playback retains the current lyrics. New song changes cancel old requests, and the model rejects late results from previous recordings.

## Lighting, presets and layout

Choose **Still**, **Flow**, **Music** or **Disco**. Disco moves color ribbons around the bezel; optional live audio adds a loudness/bass pulse. Its speed, thickness, glow and brightness remain adjustable.

Artwork palettes use dominant-color grouping. Select **Accurate** for restrained artwork colors or **Vivid** for brighter saturated hues. Changes crossfade over about one second; Reduce Motion removes that transition.

Built-in presets: **Ambient**, **Focus**, **Disco**, **Cinema**, **Night**. Save named custom presets and export/import a settings JSON file from Lighting. Imported values are validated. Presets change the visual scene without enabling login items or granting permissions.

Settings includes corner radius, edge inset and an explicit lyric-position edit mode. In edit mode, drag the lyrics on screen, then click **Done** at the top or **Finish editing** in Settings. Normal overlays remain click-through. Presentation/hidden states exit editing automatically.

The border uses public notch/safe-area metadata where available. Its geometry is tested; physical behavior on a notched Mac still needs testing. No software can illuminate the camera cutout itself.

Display selection uses stable UUIDs instead of display names. Configure lighting, lyrics and player visibility per display. Disconnecting a selected monitor falls back to the main screen without forgetting the selected monitor, so reconnection can restore it. Physical multi-monitor reconnect behavior still needs testing.

## Audio response

Audio is off until explicitly enabled in the app. Select **Music player only** to isolate the currently selected desktop Music/Spotify process, or **All system audio** to include other apps. The app supports smoothed **Loudness** and **Bass energy** responses plus sensitivity adjustment. Bass energy is not a BPM estimator or a promise of exact beat tracking.

An enabled request becomes **armed** while playback is paused or visuals are hidden. Capture suspends during pause, presentation mode, lock and sleep, and is reconciled when active playback/visibility returns. Permission revocation produces a status instead of silently claiming to listen. Switching source or player restarts the capture filter when needed.

No microphone, audio recording or audio upload. The modern Core Audio path receives audio only. The older ScreenCaptureKit fallback discards tiny screen buffers without processing or saving images. macOS may display its capture indicator while the feature is active.

## Everyday Mac controls

- The waveform menu contains layer toggles, presets, presentation mode and a compact Quick Controls window.
- Default pause/resume: **Command-Shift-L**. Change it to Command-Option-L, Control-Option-L, or Disabled in Settings.
- Default mode cycle: **Command-Shift-M**, active when shortcuts are enabled. Registration conflicts are reported in Settings. The native Controls menu provides the same commands.
- Optional **Launch at login** uses macOS Service Management. Copy the app into Applications first; enable it yourself in Settings and approve Login Items if macOS asks.
- Optional **Hide Dock icon** keeps menu-bar access.
- Optional **Clickable floating player** uses a separate small panel, so the rest of the desktop still ignores overlay clicks.
- **Presentation mode** explicitly hides every overlay. App exclusions accept bundle IDs. Automatic full-screen hiding uses visible window bounds and can vary by app; presentation mode is the reliable manual override.

## Energy and accessibility

Static scenes stop their animation clock when there is no changing lyric/player content. Animated scenes use 15 fps in Energy Saver, on battery or in system Low Power Mode; otherwise 30 fps. Player/lyric progress may still require updates. Player polling backs off while paused or absent and responds to available playback notifications.

Hidden windows are ordered out. Audio publications are isolated from the general settings model and throttled; stereo/bass processing runs on its serial queue. Long-run battery/GPU measurements are not established by the short local checks.

Respect Reduce Motion is on by default and supplies a static lighting alternative. Standard settings remain keyboard-accessible. The full lyric reader is stable text, while desktop overlay text is hidden from accessibility traversal to avoid a constantly changing reading target. Full VoiceOver certification is not claimed.

## Privacy, storage and diagnostics

No analytics or telemetry. Lyric lookup sends title/artist/album/duration to LRCLIB; fallback sends artist/title to lyrics.ovh. Spotify artwork comes from Spotify's supplied HTTPS URL; Music artwork is read locally.

Preferences and named scenes are local in `local.auralis.desktop`. Per-recording corrections and choices may contain music metadata locally. Cache/imports live under `~/Library/Application Support/Auralis/Lyrics/`. Clear downloaded cache preserves manual imports and remembered recording choices.

**Export diagnostics** writes app/OS and feature states, not song titles, lyric text, audio or credentials. Exporting is local; nothing is automatically sent to a developer.

## Checks and distribution limits

The update includes 48 deterministic checks: seven LRC parser checks, seven matching checks, 29 product/reliability regressions and five provider fixtures. Separate live tests verify timed lyrics and online fallback. Running-app checks covered Setup, presets, online word data, presentation controls and the pause shortcut.

Testing used one Apple silicon Mac on macOS 27.2.1. Minimum deployment target is 14.0. Multiple physical displays, a notched display, actual older macOS installations, fresh permission grant/revocation, login registration and long-duration battery behavior remain validation tasks. Audio DSP is tested with fixtures; capture behavior needs permission-enabled testing on the normal setup.

**External release work remains:** Developer ID signing and notarization require publisher credentials; signed automatic updates additionally require an update delivery service and a configured feed. Neither is silently simulated. The app reports its personal-build status. Secure lock-screen overlays remain unsupported and require a separate platform feasibility investigation.

## Build from source

Apple command-line developer tools are required. Yams 6.2.2 and its C YAML sources are vendored with license notices, so the build does not fetch dependencies. Original Auralis code remains MIT-licensed.

```sh
./build.sh
```

This stages build inputs/cache outside the Documents folder, compiles static YAML libraries and the app, signs the personal build and runs deterministic checks. Live checks are optional:

```sh
./Auralis.app/Contents/MacOS/Auralis --live-lyrics-test
```

A publisher with credentials can use `release.sh`, setting `AURALIS_SIGN_IDENTITY` to an installed Developer ID identity and `AURALIS_NOTARY_PROFILE` to a configured notarytool keychain profile. It signs with hardened runtime and timestamp, submits the DMG, staples and validates the ticket. It does not enroll an account, purchase credentials or configure update hosting.
