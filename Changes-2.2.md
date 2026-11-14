# Auralis 2.2

- Continuous audio-driven orbit clock: onset/activity detection adjusts speed, energy expands edge waves, and detected hits add short soft pulses. No phase jumps when the rate changes. Silence settles down. No fabricated BPM or Spotify Web API dependency.
- Layered orbiting comet trails on the rounded/notched screen edge in Music and Disco modes.
- Aurora lyrics: animated artwork-color clouds behind stable full-line lyrics, dark contrast, real word highlighting, complete canonical text and measured wrapping.
- Deterministic selection for Apple Music and Spotify; the active foreground player wins when both play, otherwise the current player remains selected. Audio filter follows the selected app.
- Audio opt-in survives relaunch. Capture remains subject to macOS permission and suspends while paused, hidden or locked.
- Corrected an existing music-reader threading issue found during UI testing: NSAppleScript now runs on its required main thread, with bounded metadata/artwork event timeouts. Confirmed preset/style controls work and Apple Music word-synced lyrics render after the fix.
- 69 deterministic checks, including 11 new rhythm/player checks. Spotify live playback was not verified because it is not installed.

Personal Apple silicon build, macOS 14+. Ad-hoc signed, not notarized.
