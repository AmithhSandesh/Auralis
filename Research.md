# Product research · 14 November 2026

Sources: [Lumn](https://www.trylumn.xyz/), [Verci](https://www.verci.xyz/), [LRCLIB API documentation](https://lrclib.net/docs). Public product pages were retrieved directly for feature research, including Verci's published style reference image. Supplied DMGs were mounted read-only and application Info.plist metadata inspected. No app executable was patched or incorporated; no activation was bypassed.

| Capability | Lumn website | Verci website | Auralis first build |
|---|---|---|---|
| Pricing | $9.99 one-time | $9.99 one-time | No license/payment/subscription code |
| Music integration | Music and Spotify | Music and Spotify | Desktop Music/Spotify via Automation; live integration unverified |
| Edge lighting | Color, thickness, glow, music sync | Paired with Lumn | Two-color lighting, adjustable glow/thickness, optional system-audio loudness response |
| Artwork colors | Album artwork palette | Automatic palette | Approximate palette from available artwork |
| Lyrics | Not advertised | Real word timing, third-party coverage | API line timing; enhanced LRC imports for real word timing |
| Styles | Ambient rim | Ship, Fisheye, Fisheye Visual, Visual | Four original approximations, no Metal lens shader |
| Lock screen | Glass now-playing card | Word-synced lyrics | Not implemented; unlocked desktop only |
| Keep display awake | Not verified | During playback | Optional public IOKit assertion, released when inactive |
| Menu bar | Settings | Settings | Quick toggles and reopen app |

Both product websites state macOS 14 or later. The supplied Lumn 1.1 and Verci 1.1.1 bundles instead declare a minimum of macOS 15.0 in Info.plist. Both contain compiled native application executables rather than editable source projects. Source is required for a direct maintainable merge.

The public websites do not identify a reusable licensed word-timing service. Auralis uses the publicly documented LRCLIB API instead. The API documentation now describes a separate Lyricsfile YAML field for word data; this build intentionally supports LRC inputs only and states that limitation in its UI/documentation.

## Version 1.1 update

The strict LRCLIB lookup failed for the selected Apple Music track. LRCLIB search returned no matching entry, while the public lyrics.ovh artist/title endpoint returned untimed lyrics. The updated running app successfully retrieved and displayed that fallback. Real timestamps remain required for singing synchronization; untimed pages are labeled as reading mode. A separate live LRCLIB request verified automatic timed lyric download.

New lookup path: exact LRCLIB → relaxed parameters → ranked LRCLIB search → lyrics.ovh. Public API references: [LRCLIB documentation](https://lrclib.net/docs), [lyrics.ovh API](https://lyricsovh.docs.apiary.io/).
