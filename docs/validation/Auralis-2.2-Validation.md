# Auralis 2.2 validation

- 64 parser, matcher, model, layout, rhythm and player-selection regression checks; 5 provider fixture checks.
- Synthetic musical pulses at identical peak loudness verify faster onsets produce faster orbit motion. Sustained loud audio is not treated as a fast beat; silence settles, phase stays continuous and invalid energy stays finite.
- Both player-selection paths verified with fixtures: playing vs paused, both playing/current retained, foreground takeover, no running player.
- Spotify live playback unverified because Spotify is not installed.
- Running app checked with Apple Music: complete word-synced lyrics, Aurora artwork clouds, visible perimeter comet trails and wave bars. Preset/style controls work after the music-reader threading correction.
- UI testing found an existing NSAppleScript background-thread defect also affecting the baseline build. Corrected to the API-required main thread; metadata/artwork Apple events have two-second timeouts. UI and Apple Music lookup worked afterward.
- Live audio capture was not enabled/granted in this test. Rhythm response was tested deterministically; actual response depends on macOS capture permission and the music’s onsets. No guaranteed BPM estimate.
- Final source archive matches compiled sources. Ad-hoc signing only, not notarized. macOS 14+, Apple silicon.
