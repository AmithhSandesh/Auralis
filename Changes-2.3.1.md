# Auralis 2.3.1 — functional audit fixes

- Apply vivid preset changes appearance while preserving the current animation mode, including Music and Still. It no longer silently stops music response by selecting Flow.
- Preserve unresolved capture errors across pause/resume and clear them on explicit retry/success.
- Move Core Audio tap/device creation, startup and teardown onto a serial background worker. Slow HAL operations cannot freeze the SwiftUI main thread.
- Bound HAL waits to eight seconds. Late startup completion is cleaned up and does not publish a stale result.
- 90 automated checks pass. Live checks cover Apple Music, online/cached/untimed lyrics, five lyric styles, four lighting modes, five built-in scenes, settings import/export, presentation mode, both global shortcuts, audio disable/enable/retry and both capture sources.

A native device startup timeout was observed and recovered by switching to All system audio and back to Music player only. The patch reports this failure and keeps the UI responsive; it does not guarantee that the audio service is always immediately available. Spotify, multiple physical monitors, login-at-boot and actual lock/sleep cycles are not fully live-verified. See the functional audit report for exact limits.

Personal Apple silicon build, macOS 14+. Ad-hoc signed, not notarized.
