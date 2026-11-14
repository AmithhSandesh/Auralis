# Auralis 2.0 verification

## Automated checks

The frozen delivery binary passed **48 deterministic checks**:

- 7 LRC timestamp/parser cases, including malformed and oversized timestamps.
- 7 song-matching/text cleanup cases.
- 29 real-model/product regressions: complete palette restoration, all-settings round trip, artist identity, source/recording identity, stale result rejection, per-recording offsets, retry formats, stereo audio, smoothing/bass, Lyricsfile word data, malformed YAML, timed-versus-untimed UI state, static rendering policy, reduced motion, presentation/lock capture policy, preset behavior, import validation, battery frame rate, legacy imports and notch geometry.
- 5 deterministic provider fixtures: relaxed lookup, ranked search, online fallback, rate-limit fallback and cancellation.

Two live checks separately passed for timed lyrics and the selected-song online fallback. No lyric content was printed to the verification logs.

## Native application checks

The release candidate launched on macOS 27.2.1 / Apple silicon. Setup identified Apple Music and existing Automation access. Real online word-timed data was displayed, presets changed modes/brightness, presentation mode toggled, and the pause shortcut changed Active off and back on. Manual search returned 20 recordings with durations/timing badges. The accessible full lyric reader was present.

The last UI correction ensures timed results do not also display untimed paging controls; this is covered by the real-model regression.

## Performance spot check

A brief earlier 2.0 UI candidate sample, with one display, settings visible and audio capture off, reported approximately 174M memory in macOS top. Two interval samples reported Focus at 1.6%/2.4% CPU and Disco at 2.4%/3.1% CPU. Ignore the initial top sample. Subsequent final refinements further backed off paused/absent player polling.

These are short process-level observations, not battery-life measurements, GPU benchmarks or a final performance guarantee. Extended sessions, other Macs, display configurations and permission-enabled capture need separate measurements.

## Explicit limits

- Developer ID identity availability check found zero valid identities. The installer is ad-hoc signed, not notarized. A publisher release script is included.
- No hosted signed update feed/updater channel is configured.
- Secure lock-screen overlays are unsupported.
- Multi-monitor reconnects, physical notch displays, fresh permission grant/revocation, login registration, capture interruption/wake recovery and supported older macOS installations were not verified end to end.
- Native accessibility controls and a stable reader were inspected; a full VoiceOver/contrast assessment was not run.

See the fix checklist for implemented versus externally blocked/platform-dependent items.
