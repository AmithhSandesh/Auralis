# Auralis functional audit — 2.3 and maintenance patch 2.3.1

## Summary

The installed 2.3 build passed 83 automated checks. Live testing reproduced a vivid-preset mode regression and a blocking Core Audio startup call. The maintenance patch preserves the chosen animation mode, retains unresolved capture errors, moves Core Audio lifecycle calls off the UI thread and bounds their wait to eight seconds. The expanded installed patch passes 90 automated checks. This is not a claim that every function is fully validated.

## Live checks

| Function | Observed result |
| --- | --- |
| Apple Music metadata | Connected; title/artist/artwork changed with playback. |
| Online and cached lyrics | Untimed reading mode and real word-timed/cached results observed. |
| Lyric styles | Aurora, Karaoke, Neon, Cinema and Glass each selected successfully; preview full lines and word highlight visible without clipping in the observed sample. |
| Lighting modes | Still, Flow, Music and Disco selected successfully. |
| Built-in scenes | Ambient, Focus, Cinema, Night and Disco applied their expected mode. |
| Settings export/import | Exported valid JSON with 37 settings; imported the same temporary snapshot and restored Music mode. |
| Global shortcuts | Command-Shift-L paused/resumed visuals; Command-Shift-M advanced Music to Disco. |
| Presentation mode | On/off control responded and was restored off. |
| Audio enable/disable/retry in 2.3 | Live nonzero varying samples observed before the restart test; disable/re-enable and retry worked. |
| Audio source switching in 2.3 | Music-player-only and all-system-audio both produced live signals, then player-only was restored. |
| Vivid preset in 2.3 | FAILED: Music was changed to Flow, suspending capture. Fixed in 2.3.1; live patch retained Music selection. |
| Core Audio restart | FAILED during audit: AudioDeviceStart blocked the UI thread in a sampled 2.3.1 intermediate build. Final patch runs HAL off-main and shows a recoverable timeout instead of freezing. The final build’s first device start timed out with a responsive UI. Switching to All system audio and then Music player only recovered live capture; both produced nonzero signals. Initial device availability remains a recoverable operational limitation, not a universal startup pass. |

## Final live confirmation

The final installed 2.3.1 build retained Music mode after Apply vivid preset and continued to show Live music response / Music with changing nonzero levels. Switching back from all-system capture to music-player-only capture succeeded. The temporary 37-key settings export was imported again; Music mode, music-player-only source and the original 90% brightness were restored. No new crash report was observed in this audit; the deliberately blocked intermediate test instance was force-quit.

## Automated checks

90 checks: parser/synchronization, recording matching, stale responses, preferences, stereo/bass processing, YAML word timing, layouts, rhythm/player selection, helper IPC, capture cancellation/denial/target changes, mode preservation, retained failure messaging, off-main HAL work and deadline handling. Test transcript is retained locally in work/audit-2.3/patch-checks.log.

## Not live-verified

Spotify playback (not installed), second-monitor reconnect/per-monitor routing, physical notch hardware, real lock/sleep/wake cycles, login-at-boot, Dock hiding, custom preset creation/removal, file-based lyric import and all provider failure scenarios. Fixtures cover portions of these behaviors, but no exhaustive live pass is claimed. No downloaded lyric cache was cleared during this audit.

Signing is ad-hoc, not notarized. Any hardware/permission-related capture timeout is a remaining operational limitation rather than a passing test. Temporary settings backup remains local in /tmp and is excluded from source/release archives.
