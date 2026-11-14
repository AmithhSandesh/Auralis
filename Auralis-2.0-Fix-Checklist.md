# Audit follow-through — Auralis 2.0

This checklist distinguishes implemented code, verified behavior and external/platform work that remains. It does not claim every feature was tested on every device.

| Audit item | Status | Verification / limit |
|---|---|---|
| Saved palette resets | Fixed | Real-model color restore and complete preferences round-trip regressions |
| Incorrect band-name truncation | Fixed | Rejects Earth vs Earth, Wind & Fire; preserves Simon & Garfunkel |
| Recording/player cache invalidation | Fixed | Stable player ID where available, source and duration; late old result rejected |
| Global offset leaks | Fixed | Per-recording offsets; source/version isolation tests |
| HTTP-date Retry-After | Fixed | Shared parser; numeric/date tests |
| First-channel-only audio | Fixed | Actual stereo processor fixtures; left/right-only parity |
| Abrupt audio response | Fixed | Attack/release smoothing, sensitivity and bass-energy mode |
| Online word timing | Added | Documented Lyricsfile format; parser tests and real selected-track word data displayed |
| Untimed lyrics presented like karaoke | Improved | Manual reader default; optional duration-based reading explicitly labeled untimed |
| Manual lyric correction | Added | Search recordings, save choice, per-recording offset and enhanced imports |
| Legacy imported files | Preserved | Migration regression with isolated legacy file |
| First-run setup | Added | Player/Automation/lyric/optional-audio diagnostics inspected in running app |
| Presets | Added | Five built-ins, named presets, JSON import/export; scene application regression and UI check |
| Artwork quality | Improved | Dominant-color grouping, Accurate/Vivid options and gradual transitions |
| Everyday controls | Added | Menu modes/presets, Quick Controls window, configurable pause choices and mode cycle |
| Pause shortcut | Verified in app | Native shortcut toggled Active off/on; global registration reports conflicts; background keyboard contexts need broader testing |
| Login/Dock controls | Implemented | Native APIs; login opt-in must be tested after installation/approval |
| Static/hidden rendering | Improved | Model clock tests, hidden windows ordered out, reduced polling when paused/absent |
| Power-aware behavior | Added | Energy saver, battery/Low Power 15 fps adaptation; model regression |
| Capture lifecycle/source | Implemented | Suspend/reconcile policy and player-only filter; real permission-enabled interruption/wake tests still needed |
| Multi-monitor management | Implemented | UUID selection, per-screen layers and fallback; physical multi-monitor tests pending |
| Layout/interactive player | Implemented | Explicit drag edit and separate clickable panel; additional interaction testing advised |
| Notch handling | Implemented | Public safe-area metadata and contour geometry regression; notched hardware validation pending |
| Quiet/full-screen behavior | Added | Presentation mode UI checked; automatic full-screen bounds detection remains best effort |
| Accessibility | Improved | Reduce Motion regression, keyboard controls, stable full reader; full VoiceOver/contrast audit pending |
| Cache/diagnostics | Added | Downloads separated from imports; local state-only diagnostic export |
| Signing/notarization | **Blocked externally** | No valid Developer ID identity installed; hardened-runtime/notary release workflow supplied |
| Signed automatic updates | **Not configured** | Requires publisher signing identity, a chosen updater/channel and hosted feed/artifacts |
| Secure lock-screen display | **Unsupported** | Separate platform feasibility work; ordinary desktop overlays do not implement it |
| Translation, extra players, broader paid lyric coverage | **Deferred** | These were future scope in the audit; providers, quality and potential operating cost need separate decisions |
| Long-term compatibility/energy certification | **Not complete** | One Mac and OS tested; physical devices, supported older OS versions and extended sessions remain |

The delivered app remains a local, subscription-free personal build. The externally blocked items were not bypassed, purchased, published or represented as completed.
