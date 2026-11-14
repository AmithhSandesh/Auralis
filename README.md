# Auralis 1.2 — flowing Disco lights + automatic lyrics

A native, subscription-free music companion for Apple silicon Macs with macOS 14 or later.

## Install / update

1. Quit every running copy of Auralis from its menu-bar icon (or press Command-Q in its window).
2. Open **Auralis-1.2-AppleSilicon.dmg**.
3. Drag **Auralis.app** into **Applications**. Replace the older copy if prompted.
4. Open the copy in Applications. Open the desktop Spotify or Apple Music app and play a song.
5. Allow Automation if macOS asks. A rebuilt personal app may need approval again.

No lyric import, account, activation, purchase or subscription is required for automatic online lyrics. Internet is required for uncached songs. Browser-based Spotify is not supported.

This is an ad-hoc signed personal build, not an Apple-notarized commercial release. If macOS blocks it, use **System Settings → Privacy & Security → Open Anyway** after reviewing the source. Do not disable Gatekeeper. Copy the app out of the disk image before granting permissions.

## New in 1.2: Disco lighting

Select **Lighting → Animation → Disco**. The new mode sits alongside Still, Flow and Music; it does not replace them. It is also available from the waveform menu-bar icon under **Lighting mode**.

- Color bands flow continuously around the rounded screen bezel, including the corners.
- Leave **Follow album artwork** enabled to use the current song's artwork hues. When the song changes, the palette follows the new artwork. If artwork is unavailable or that toggle is off, the existing Primary/Secondary colors are used.
- **Flow speed** adjusts the travel rate from 0.25× to 2.50×. Mode and speed are saved between launches.
- Brightness, thickness and glow continue to control the ribbon. Apply vivid preset increases its intensity without switching away from Disco.
- Optional **Enable audio** adds a system-audio loudness pulse while preserving Disco mode. Without audio capture, the colors still flow and breathe gently; motion is not synchronized to the beat.

The mode was compiled, selected and visually inspected with Apple Music artwork. Existing parser, song-matching and lookup fixture checks passed. Audio capture was not re-tested for this update.

## What's fixed in 1.1

The first build stopped after a strict LRCLIB title/artist/album/duration match failed. Version 1.1 automatically:

1. Tries an exact LRCLIB lookup.
2. Retries without restrictive album and duration parameters.
3. Searches cleaned song/artist metadata and ranks matching recordings.
4. Uses **lyrics.ovh** as a second online source when LRCLIB has no usable lyrics.
5. Saves the result locally and retries temporary failures with backoff. Rate-limit responses are respected.

Search matching rejects the wrong artist, live/remix title differences and substantially different track durations. It handles common feature-credit and album-edition differences.

The current song tested in Apple Music, **Take What You Need — The Chainsmokers**, had no LRCLIB entry but did have lyrics through lyrics.ovh. Version 1.1 fetched and displayed those in the running app without importing a file. A separate live lookup verified timed lyric retrieval.

## How lyrics display

- **Timed lyrics available:** lines follow playback automatically. If enhanced LRC word timestamps exist, words highlight individually. The app never guesses sung word timings.
- **Only untimed lyrics available:** the lyrics appear in clearly labeled **reading mode**. Automatic reading pages change every 12 seconds of playback; this is a reading aid and does **not** follow the singer. Turn automatic paging off and use Previous/Next in the Lyrics tab if preferred. The full text is available in the scrollable reader.
- **Nothing published by the sources yet:** a visible status explains the failure and the app retries automatically; it no longer silently leaves an unexplained blank canvas.
- **During an intro:** a countdown shows when timed lyrics begin.
- **Paused playback:** loaded lyrics remain visible.

Provider coverage varies. Internet access cannot guarantee that every song has published lyrics or real synchronization data. Imported enhanced LRC files remain an optional way to supply word timing, not a requirement for online lyric fetching. This build reads LRCLIB's LRC field and does not parse its separate Lyricsfile YAML field.

Successful timed results are cached for up to seven days; untimed results are rechecked after ten minutes. Failures retry after 30 seconds, increasing to eight minutes; a longer provider rate-limit delay takes precedence. Retry lookup forces a refresh while still respecting provider limits. Results from a cancelled previous-song lookup cannot replace the new song.

## Brighter lighting

Version 1.1 upgrades the muted 1.0 appearance to the **vivid preset** once: 100% brightness, 8 px core, glow 56 and Flow animation. Custom changes after this upgrade are preserved. Use **Lighting → Apply vivid preset** to restore it at any time.

The edge now has a bright color core, a white-hot fine highlight, a near bloom and a broad halo. Artwork hues are boosted to full brightness and rich saturation. Quiet audio no longer makes Music mode nearly disappear. Music mode without audio permission uses a gentle flowing glow.

For real audio response, choose **Lighting → Enable audio** and approve system audio/screen capture if macOS asks. You may need to quit and reopen after changing permission. Audio is measured live; no microphone is used and no audio is recorded or uploaded. This is loudness/transient response, not BPM analysis.

## Controls

- **Lighting:** Still, Flow or Music; thickness, glow, brightness and colors; artwork palette; optional audio response; display selection.
- **Lyrics:** styles, text size, screen position, lyric/highlight colors, timing offset, reading controls and a full lyric reader. Positive offset advances timed lyrics.
- **Playback:** previous/play-pause/next, floating player card and permission shortcuts. The playing app takes priority; Spotify wins if both players are playing.
- **Menu bar:** pause visuals, toggle layers, reopen settings or quit.
- **Try preview:** original sample text with sample word timing. Preview is not a real song or a coverage promise.

Overlays ignore clicks so normal apps remain usable. Closing the settings window leaves Auralis running.

## Remaining limits

No secure lock-screen overlay; visuals appear over the unlocked desktop/apps. Fisheye styles approximate perspective with SwiftUI, not a Metal lens shader. No notch-specific contour, screen-color sampling, automatic updater, launch-at-login control or Intel binary. Word-level coverage depends on real word timestamps. Lumn/Verci visual parity is not claimed.

## Privacy

No analytics, telemetry, microphone, audio recording or audio upload. LRCLIB receives title, artist, album and duration during lookup; fallback requests send artist/title to lyrics.ovh. Spotify artwork is retrieved from the URL Spotify supplies; Music artwork is read locally when available. ScreenCaptureKit processes audio buffers only; no screen images are processed or saved.

Preferences: macOS defaults domain `local.auralis.desktop`.
Lyrics: `~/Library/Application Support/Auralis/Lyrics/` (LRC imports and cached JSON).

## Build and checks

Source, original icon and original preview text are provided under MIT. No third-party code dependencies are required. Install Apple's command-line developer tools, then:

```sh
./build.sh
./Auralis.app/Contents/MacOS/Auralis --lookup-tests
```

Optional live network checks (two real provider lookups; no lyric text printed):

```sh
./Auralis.app/Contents/MacOS/Auralis --live-lyrics-test
```

Verification completed for 1.1:

- Seven parser/synchronization checks.
- Seven song-matching/text-cleanup checks.
- Five deterministic online-lookup fixture checks, including fallback, rate limit and cancellation.
- Two real internet lookup checks: synchronized lyrics and the selected Apple Music song's fallback.
- Running app detected Apple Music and artwork, downloaded lyrics automatically, and displayed its reader.
- Bright edge lighting visually inspected on macOS 27.2.1.

System-audio capture, multiple physical displays and older macOS versions were not retested in this update. The build targets macOS 14 and later, but was tested on macOS 27.2.1.
