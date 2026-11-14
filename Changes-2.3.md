# Auralis 2.3 — crash isolation and audio recovery

- Isolate NSAppleScript in the signed AuralisAutomation helper. The SwiftUI process no longer loads or executes music scripting. The earlier 2.2 workaround was insufficient for the reported recurrence.
- Use native Core Audio process taps on macOS 14.2+ for audio-only capture; retain the older ScreenCaptureKit fallback for macOS 14.0/14.1.
- Serialize capture start/stop, reconcile cancellation and target changes, and add explicit retry/settings actions.
- Show capture failure codes and precise suspension reasons. Stop permission-denial retry loops.
- Register capture sample arrival and distinguish no buffers from silence. Recover from missed display-wake notification when the app activates.
- Add 3 helper isolation checks and 11 asynchronous lifecycle checks; 83 deterministic checks total.

Personal Apple silicon build. Ad-hoc signed, not notarized. macOS capture permission remains mandatory; signing identity changes can require reapproval. Spotify live playback is not verified on this Mac.
