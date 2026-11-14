# Auralis 1.2 — product and engineering audit

Audited 14 November 2026. Scope: the delivered 1.2 source, build/signature information, previous interface verification and targeted isolated reproductions. This audit does not change the application or its installed settings. It is not a long-duration performance, security or device-compatibility certification.

The app currently provides an original native music companion: four lighting modes, artwork palettes, online lyric lookup with fallback, optional system-audio response, desktop lyric overlays and a now-playing card. To become a polished product, its next release should prioritize correctness, predictable behavior, effortless setup and low background cost. Adding many more effects before those foundations would increase the testing burden.

## 1. Findings to fix first

P1 = fix before presenting the next release as dependable. P2 = important correctness/polish issue. Evidence labels distinguish reproduced behavior from code observations and unmeasured risks.

| Priority | Finding | Evidence | User impact | Recommended correction |
|---|---|---|---|---|
| P1 | Saved palette values can be overwritten while restoring preferences | Reproduced using the actual Model.swift implementation, with only its defaults store redirected to an isolated suite. Primary restored; secondary, lyric color and highlight did not. | Custom colors can revert after relaunch. | Load a complete preferences snapshot before assigning published properties; suppress persistence during restore. Add a round-trip test covering every setting. |
| P1 | Band names containing commas or ampersands are truncated | Actual SongMatch code produced `Earth` from `Earth, Wind & Fire` and `Simon` from `Simon & Garfunkel`. A same-title, same-duration record credited to `Earth` was accepted for the first band. | Wrong lyrics can be accepted; valid fallback lyrics can be missed. | Preserve full artist identities. Separate collaboration handling from punctuation in band names; search full artist first and rank explicit artist credits conservatively. |
| P2 | Source/duration changes do not necessarily invalidate the current song state | Track.key contains only artist/title/album. Isolated actual Track instances with different players and durations shared the key; setTrack uses that key to decide whether to reload lyrics/artwork. | Same-metadata recordings or player switches can retain stale content. This was not reproduced through two live players. | Read a stable per-player track ID; include recording identity/duration in invalidation and cache confidence. |
| P2 | Fallback provider mishandles HTTP-date Retry-After values | LyricsService.swift handles dates for LRCLIB, but its lyrics.ovh path parses only numeric seconds and substitutes 60 seconds otherwise. Code/protocol inspection; no live throttling was induced. | It can retry earlier than a provider requested. | Share one tested numeric/date retry parser across providers. |
| P2 | Audio response analyzes the first channel only | Audio.swift sums `channels[0]`; other channels are unused. Code-confirmed algorithm limitation. | A track with sound mainly in the other stereo channel can give a weak response. | Combine channel energy correctly, smooth attack/release and normalize sensitivity. Test left-only, right-only, stereo and silence fixtures. |

Code locations in this workspace:

- Palette restore and persistence: [Model.swift:97](https://github.com/AmithhSandesh/Auralis/blob/v1.2/Source/Model.swift#L97), [Model.swift:115](https://github.com/AmithhSandesh/Auralis/blob/v1.2/Source/Model.swift#L115).
- Artist matching: [LyricsService.swift:42](https://github.com/AmithhSandesh/Auralis/blob/v1.2/Source/LyricsService.swift#L42).
- Song identity: [Model.swift:8](https://github.com/AmithhSandesh/Auralis/blob/v1.2/Source/Model.swift#L8).
- Fallback retry handling: [LyricsService.swift:170](https://github.com/AmithhSandesh/Auralis/blob/v1.2/Source/LyricsService.swift#L170).
- Audio measurement: [Audio.swift:36](https://github.com/AmithhSandesh/Auralis/blob/v1.2/Source/Audio.swift#L36).

## 2. Essential product gaps

### Reliable lyrics and synchronization — highest product priority

Automatic fetching exists, but broad automatic word-level coverage does not. The client reads LRCLIB's LRC field and does not consume its separate Lyricsfile word data. An additional format/provider integration should be evaluated with real coverage measurements before making karaoke claims.

Untimed reading mode is labeled honestly, but changing four-line pages every 12 seconds is a reading aid. It cannot follow vocals. With ten pages and a four-minute song, the current rule reaches the last page at 108 seconds and remains there for over two minutes. Keep untimed text in a clearly separate reader presentation; avoid making it appear to be a synchronized premium feature.

Add:

- Visible Word-synced / Line-synced / Untimed badges.
- A manual search and recording-selection tool when automatic matching fails.
- Per-song timing adjustment instead of one global offset affecting every track.
- A remembered “use this version” choice and optional local timing correction.
- Instrumental/error notices that fade away from the desktop instead of occupying its center indefinitely.
- Cache size, clear-cache and refresh controls. Keep manual imports separately identifiable from downloaded results.

For a distributed product, evaluate provider operating terms, coverage, attribution, availability and ongoing costs. Do not assume the existence of a public endpoint establishes a sustainable product agreement. This audit did not establish those agreements or their prices.

### First-run setup that explains what is happening

There is no dedicated onboarding flow or consolidated permission status. Users currently have to infer whether missing lyrics mean no song, denied Automation, a network problem or no provider coverage.

Add a small setup screen with independently visible states:

1. Music player detected.
2. Automation connected, or an actionable explanation.
3. Lyrics loaded, unavailable or retrying.
4. Optional audio response enabled or disabled.

Only ask for a permission when the relevant feature is requested. Include a working preview, retry action and permission settings links. Music playback and lyric fetching should remain usable without audio-capture permission.

### Native Mac convenience

Missing essentials include launch at login, a compact control panel, configurable global pause/mode shortcuts and a signed update mechanism. Keep full settings available, while making everyday operation possible from the menu bar. Add an option to hide the Dock icon.

Use a stable Developer ID identity and notarization for normal distribution; the inspected 1.2 app is ad-hoc signed with no TeamIdentifier. Apple's notarization workflow requires an appropriate Developer ID signature, hardened runtime and related release preparation. This requires the publisher's developer credentials; it cannot be represented as already completed. [Apple notarization documentation](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).

Launch-at-login should use the supported system service-management flow and remain user-controlled. [Apple SMAppService documentation](https://developer.apple.com/documentation/servicemanagement/smappservice).

### Better control of where visuals appear

The current selector uses display names, which are not unique identifiers; two identical monitors can share a name. Windows are recreated on display changes, and there is no fallback policy if a selected screen disappears.

Add stable display identification, fallback to the built-in/main display, individual monitor controls, independent lyric placement and a deliberate display-disconnect/reconnect test. Include per-edge lighting, corner/margin controls and notch-aware layout where supported.

Add a presentation/quiet mode and optional full-screen app exclusions. A user should be able to hide every overlay immediately without searching for settings. Keep the normal overlay click-through; provide an explicit edit mode for dragging/sizing elements and an optional interactive player card.

## 3. Performance and audio quality

These are code-observed gaps; actual CPU, GPU and battery costs were not benchmarked during this audit.

- TimelineView requests updates every 1/15 second whenever enabled and unlocked, including Still mode and cases where all visual layers are switched off. Static lighting should redraw only when relevant state changes.
- There is no low-power/battery policy or adaptive quality setting.
- The audio stream has no app-level suspend/resume policy tied to inactive visuals, lock or sleep. Whether macOS independently interrupts it needs testing. Explicit lifecycle handling should avoid unnecessary capture and recover predictably on wake.
- Audio callbacks publish levels into the same large observable model used by settings, playback and lyrics. Limit UI publication rate and isolate the audio/render state.
- The capture filter has no selected-player audio option. Other system sounds can influence the lighting. Add a source selector or clearly label System audio.
- The pulse measures loudness; there is no bass-band analysis, onset detection or tempo estimator. Add sensitivity and attack/release controls first, then a measured bass/onset mode. Do not label generic volume pulsing as accurate beat detection.

Benchmark the actual packaged app with a single display and two displays, across Still/Flow/Music/Disco, paused playback, all layers off, sleep/wake and a sustained session. Record CPU, GPU, memory and energy before choosing smoother frame-rate options. A higher frame rate is useful only if the app remains unobtrusive.

## 4. Visual and accessibility polish

The current artwork sampler picks highly saturated pixels and forces them to bright colors. That creates vivid light but can overrepresent a small accent or invent a secondary hue. Add dominant-color clustering, an Accurate/Vivid palette choice, gradual crossfades between tracks and a monochrome-art fallback.

Add named, editable presets such as Ambient, Focus, Disco, Cinema and Night. Each preset should save mode, palette behavior, brightness, glow, speed and lyric visibility. Preset import/export is useful after local settings persistence is dependable.

Respect macOS Reduce Motion; offer low-motion/static alternatives, strong text contrast, keyboard-operable controls and readable text scaling. Review controls with VoiceOver and test light/dark wallpaper backgrounds. No deliberate strobe mode is needed for the requested flowing Disco effect. [Apple reduced-motion criteria](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/reduced-motion-evaluation-criteria).

The large, permanently dark settings window is currently the main experience. A smaller everyday panel, clearer source/status labels and less intrusive desktop notices would improve perceived quality more than additional decorative effects.

## 5. Features to defer

- Translation and transliteration: useful, but introduce separate language-quality, source and potential service-cost questions.
- More music players/browser playback: add adapters after the existing two players have reliable integration tests. Do not promise universal now-playing support without a supported capture path.
- Secure lock-screen visuals: still a major gap relative to the initial inspiration. Treat it as a separate macOS feasibility investigation, not an ordinary overlay toggle or a promised release feature.
- Cloud accounts, social feeds, a theme marketplace and AI artwork: unnecessary for the requested local, subscription-free product at this stage.

## 6. Recommended release sequence

| Order | Scope | Definition of done |
|---|---|---|
| 1 — Reliability | Palette restore, artist identity, recording/cache invalidation, retry parser, stereo audio | New deterministic regressions pass; custom settings survive restart; late results never replace the current track. |
| 2 — Everyday usability | Guided setup, launch at login, compact menu controls, global pause, per-song offsets, improved untimed reader | A fresh user can reach working visuals and lyrics without assistance, and can diagnose a missing result. |
| 3 — Product polish | Saved presets, palette transitions, display management, quiet mode, reduced motion and energy controls | Modes remain usable across wallpapers, full-screen apps, sleep/wake, multiple monitors and accessibility settings. |
| 4 — Distribution | Stable signing, notarized installer, signed updates, diagnostics and compatibility matrix | Install/update works on every advertised macOS version; release checks run on the actual packaged app. |
| 5 — Differentiation | Improved word-timing coverage, bass/onset lighting, optional additional player adapters | Benefits demonstrated on a representative set of songs/devices; unsupported states remain clearly explained. |

## 7. Release checks that are currently missing

The existing parser, matching and network fixture checks are useful but narrow. In particular, the cancellation fixture does not assert that the actual model rejects a delayed previous-song response after switching songs.

Before calling the product dependable, test:

- Complete preference save/relaunch/restore, including all colors and Disco speed.
- Rapid song changes, seek backward/forward, pause/resume, repeat and source switching.
- Collaborative artists versus punctuation within real band names.
- Timed, untimed, instrumental, no-result, malformed response, HTTP 429 and offline/reconnected states.
- Permission grant, denial, revocation and recovery after relaunch.
- Left-only/right-only/stereo audio, silence, capture interruption and wake recovery.
- Screen disconnect/reconnect, two same-name monitors, Spaces and full-screen apps.
- Reduce Motion, keyboard-only operation, readable contrast and VoiceOver.
- Packaged-app installation and updates on each supported macOS release.
- Long-running CPU/GPU/memory/energy measurements with a fixed benchmark setup.

This audit produced recommendations and isolated reproductions only. It did not implement these changes or produce a new app version.
