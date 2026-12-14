# Discord homepage over SOCKS5

On 2026-12-14 the public [Discord homepage](https://discord.com/) rendered
in Vox on macOS through the configured SOCKS5 proxy. The headline, artwork,
login link and both main buttons were visible. The status bar reported an
unhandled promise rejection ("Request has been terminated"). No account was
used. Login, chat, calls and signed-in advertising remain untested.

A sample showed JavaScriptCore assigning a media source and waiting for a
proxied download on the main thread. Vox now stages up to four progressive
downloads per document on workers. It still downloads whole files before
opening them locally.

The original log allowed Discord's `/api/v9/track/ott`. A separate updated
run blocked it and Google Tag Manager. Chrome also requested
`/api/v9/science`. Focused tests cover Science, tracking and Quest routes,
the disabled setting and unrelated URLs. Blocking Quest requests can make
Quests unavailable. This does not establish universal ad or tracker coverage.

## Live timing diagnostics

Each trial used a fresh process, private profile and empty browser cache,
the same SOCKS5 endpoint, default scripting, a 1280 × 800 document target
and a two-second settle setting. OS caches were retained. Vox used default
filters and a window PNG including chrome. Its time includes process exit.
Chrome for Testing 159.0.8154.6 used Playwright from launch through the
viewport PNG after the load event, excluding shutdown.

| Trial order | Vox seconds | Chrome seconds |
| --- | ---: | ---: |
| Chrome then Vox | 14.88 | 14.114 |
| Vox then Chrome | 14.91 | 64.895 |
| Chrome then Vox | 16.73 | 12.132 |
| Median | 14.91 | 14.114 |

All six guarded commands exited zero. The second Chrome capture lacked
navigation items. Network responses were live, other compiles were active
and the endpoints differ. **No speed win is established.** A separate Vox
trace showed background images pending until about 8.5 seconds, interactive
readiness at 11.2 seconds and capture readiness at 14 seconds.

Earlier exploratory runs used different settings. Vox with request logging,
the shared disk cache and a taller window took 109.55 seconds. Chrome's
first connection closed (exit 1), then a logged run took 19.644 seconds.
These are unsuitable for calculating an improvement percentage.

The measured parallel production build included the media change before
its commit. Executable SHA-256 values were
`fd88e0017c5aac5023388c372a8adc29ae19af65da9ee0c215dff10d87da5996` for Vox
and `cc8feb37062c287a2670c2dcb5d4de081a5fbeeb4a1a152e0ad2399b5bc6416f` for Chrome.
The Vox executable and Build/v dylib hashes stayed unchanged across the trials.
