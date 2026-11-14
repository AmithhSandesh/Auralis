# Auralis 2.3 validation

## Report and repair

The supplied report identifies Auralis 2.2 (6), installed in Applications, crashing in SwiftUI MainActor/SerialExecutor handling during window hit testing. The prior move of NSAppleScript onto the app main thread did not eliminate the recurrence. Version 2.3 moves all scripting into a separately signed helper process; the SwiftUI process no longer executes NSAppleScript. Requests have script and process deadlines, and failures return connection errors.

## Audio

The ScreenCaptureKit path returned permission denial (-3801). Full-screen hiding and paused playback also suspended capture. Both capture permission sections were inspected and enabled with user authorization, including the required quit/reopen steps; ScreenCaptureKit continued to reject capture. macOS 14.2+ now uses Core Audio process taps to capture audio without display/window enumeration. The older SCK fallback remains for 14.0/14.1 and was not live-verified here.

Live capture from the installed 2.3 app was verified with Apple Music and Music-player-only selection. The UI showed “Live music response · Music”; observed levels changed from 0.0934 to 0.4129, and the activity display changed from Gentle flow / 1.3× orbit to Driving rhythm / 2.1× orbit. This confirms real incoming samples rather than a decorative animation. No audio was recorded or uploaded.

## Checks and limits

- 83 deterministic checks passed: previous 69 checks, 3 helper IPC/error checks and 11 asynchronous capture lifecycle checks.
- Lifecycle coverage includes overlapping starts, cancellation while starting, permission failure without repeated requests, explicit retry, target change during start, replacement capture and stopping active capture.
- Repeated tab/preset interaction and multiple permission-related restarts were observed with the 2.3 build. No new Auralis crash report appeared during those checks. This is an observed test result, not a guarantee against every future crash.
- Installed app, nested helper and packaged app signatures verified. Source snapshot matches the compiled sources.
- Original 2.2 app backed up locally before the authorized repair installation; user music/lyrics caches were not cleared.
- Full-screen hiding was disabled to permit live visual/audio testing. Audio opt-in is enabled. User-approved macOS permissions are enabled.
- Spotify live playback unverified; player selection has fixture coverage. Core Audio’s 14.2–25 PID path and old SCK fallback were not live-tested on this macOS 27.2.1 Mac.
- Ad-hoc signed, not notarized. Future rebuilds may require macOS permission reapproval.
