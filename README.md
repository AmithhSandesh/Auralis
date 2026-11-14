# Auralis — light + lyrics

A native, subscription-free Mac app combining ambient edge lighting, synchronized desktop lyrics and a floating now-playing card. This is an original first build inspired by the public features of Lumn and Verci, not a merged or modified copy of either product.

## Install

1. Open **Auralis-1.0-AppleSilicon.dmg** and drag **Auralis.app** to **Applications**.
2. Open Auralis. Select **Try preview** to explore without music or capture permissions.
3. Open the **desktop app** Spotify or Apple Music and play a song. Browser-based Spotify and other music players are not supported.
4. Allow Automation for Spotify/Music when macOS requests it. If previously denied, use **Playback → Automation settings**.
5. For audio-reactive lighting, select **Lighting → Enable audio** and approve macOS's screen/system audio capture request. You may need to quit and reopen Auralis after changing that permission.

This personal build is ad-hoc signed, not Apple Developer ID signed or notarized. If macOS blocks it, use **System Settings → Privacy & Security → Open Anyway** after reviewing the source. Do not disable Gatekeeper. The disk image is read-only; copy the app before granting permissions.

Requires an **Apple silicon Mac** and **macOS 14 or later**. Built and launched on macOS 27.2.1; older supported OS versions were not available for testing. No account, activation, purchase, or subscription is implemented.

## Use

- **Lighting:** enable edge lighting; select Still, Flow or Music; adjust thickness, glow and brightness; choose your two colors or use album artwork. Music mode measures system-audio loudness and follows transients; it does not analyze tempo/BPM. Without audio capture, Music mode remains steady.
- **Lyrics:** select Ship, Fisheye, Fisheye Visual or Visual. Set text size, position, colors and timing adjustment. Positive timing adjustment advances lyrics.
- **Playback:** control the current desktop music player, show/hide the now-playing card and select a display. The currently playing player takes priority. Spotify wins if both players are playing.
- **Menu bar:** use the waveform icon to pause visuals, reopen settings or quit. Closing the settings window leaves the app running.
- **Preview:** shows original sample text with sample word timings. It is not a real song or a demonstration of lyric coverage.

Overlays ignore mouse events so normal apps remain usable. They join desktop spaces and request visibility alongside full-screen apps; individual full-screen applications may vary.

## Lyrics

Auralis uses [LRCLIB](https://lrclib.net/docs) for online lyric lookup. Title, artist, album and duration are sent on song changes; results are saved locally. Availability and accuracy depend on the service, song version and metadata. An internet connection is required for uncached lookups.

This version reads the API's `syncedLyrics` LRC field. It does not parse the API's separate Lyricsfile YAML format. Standard API results normally provide **line timing**. The four display styles render a stack of lines when only line timing exists.

For **true word-by-word timing**, import a UTF-8 enhanced `.lrc` file for the current track. Each word needs an explicit timestamp. Word timings are never guessed from line duration. With word data, the styles display a large word stack, highlighting the word currently being sung. A small sample is included as `Example-Word-Timing.lrc`.

The final lyric remains until the next timestamp or playback ends. Insert an empty timestamped line to clear lyrics during instrumental passages. Imported lyrics are associated with the current song; import while that song is selected.

## Differences from Lumn and Verci

- **No secure lock-screen overlay.** Visuals are for the unlocked desktop and apps. The app hides its windows when the Mac locks; it does not replace or alter the login screen.
- **No exact visual parity.** Ship and fisheye styles use SwiftUI perspective and scaling. There is no equivalent of Verci's Metal lens shader. The symbol vocabulary is smaller.
- Word timing requires enhanced LRC data; there is no promise of Verci's advertised coverage.
- Album-color extraction is an original approximation. There is no screen-color sampling or notch-specific contour.
- The now-playing card is a translucent desktop card, not Lumn's lock-screen liquid-glass implementation. Playback controls are in the app rather than the click-through overlay.
- No automatic updater, launch-at-login control or Intel binary is included.

## Privacy and storage

No analytics, telemetry, microphone access, audio recording or audio uploads. Optional ScreenCaptureKit capture processes audio samples only; no screen images are processed or saved. The audio stream is stopped when disabled or when the process exits. Spotify artwork is fetched from Spotify's supplied HTTPS artwork URL; Apple Music artwork is read locally when available.

Preferences are in the macOS defaults domain `local.auralis.desktop`. Saved/imported lyric files are under `~/Library/Application Support/Auralis/Lyrics/`. No credentials or private lyric API tokens are included.

## Build from source

The source and original icon are included under the MIT license. Apple command-line developer tools are required; there are no external code dependencies.

```sh
./build.sh
```

The script creates `Auralis.app`, ad-hoc signs it and runs seven parser/synchronization checks. It uses a temporary-directory compiler cache. To run the checks separately:

```sh
./Auralis.app/Contents/MacOS/Auralis --self-test
```

The installed macOS SDK must support SwiftUI and ScreenCaptureKit. Rebuilding changes the signature; macOS may request permissions again.

## Verification

- Release build compiled for arm64 with macOS 14 deployment target.
- Seven lyric parser/synchronization checks passed.
- App launch, settings interface, lighting preview and timed sample words inspected through the Mac UI.
- Public LRCLIB example request returned HTTP 200 with timed lyrics.
- A costly initial gradient was identified by process sampling and replaced.
- Live Spotify/Music playback, Automation approval, system-audio capture, multiple physical displays, lock/unlock transitions and older macOS versions **have not been tested end to end**. These need testing on your normal setup; this is a first build, not a fully verified replacement.
