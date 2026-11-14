# Auralis 2.1 validation

- 53 parser, matcher, model, display and motion checks passed.
- 5 automatic online lookup fixture checks passed.
- Running app checked against Apple Music: complete current/neighbor lines, word-timed highlighting and Neon display visible without cropped words in the observed lines.
- Confirmed macOS Reduce Motion was supplying static lighting. Turned off the app’s respect-Reduce-Motion preference for the requested animation; system accessibility settings unchanged. Verified edge bars visible after the change.
- Final source archive matches the compiled Swift sources.
- Personal Apple silicon build, macOS 14 minimum. Ad-hoc signed; not Apple-notarized. Provider coverage varies. Audio capture remains optional and was not enabled for this visual check.
