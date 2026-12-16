# BBC file-backed font strikes, 15 December 2026

A 1 ms sample of a six-second live https://www.bbc.com/ capture via
HTTP proxy 127.0.0.1:52610 showed 111 samples in
cpuraster_ct_font_for_face under ChromiumNativeStrike.read_widths.
This is an inclusive sample count. Plain font paths reopened and
parsed the file on each run even at the same size.

Commit 8c2f62ec9 extends the existing 16-slot CoreText strike cache to
absolute regular files. Reuse requires matching path, face index,
point size, device, inode, byte length and nanosecond modification and
change timestamps. The file identity is checked again after creation.
Registered keys take precedence and remain distinct from file entries.
The cache retains exact copies under its existing lock and releases
evicted fonts. The control uses `VOX_REOPEN_FILE_STRIKES=1`, retaining
the common registry check and the existing registered-face cache.
File metadata is a change detector, not a content hash.

The first sampling command had a malformed PID and its late attachment
caught only idle work. Another attachment raced startup. A third guard
returned 125 for a remaining sampler after browser exit zero. The final
wrapper waited for both processes. Browser, sample and guard exited
zero. All four live captures reached 83 headlines and complete readiness.
None of the profiled launches entered the instruction comparison.

## Checks

The staged compiler built cpuraster/exact_strike_cache_darwin_test.v
and platform/chromium_harfbuzz_advance_test.v with `-memory-limit 10G
-cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running`
and production module paths in default GC and `-prealloc -gc none`.
The tests check exact widths, sizes, index rejection, file replacement,
truncation, deletion, registration shadowing a path, eviction, switch
behavior, kerning and HarfBuzz truncation. All compiler, test and guard
exits were zero. Runtime tests used 3 GiB guards and compilation and
browser measurements used 12 GiB guards.

A temporary clang -O3 C11 test measured calling-thread instructions for
500 calls to cpuraster_ct_advances at size 16 with glyphs 36–67 of
/System/Library/Fonts/Supplemental/Arial.ttf. Each call compared all
32 widths byte-for-byte with a cache-disabled read before the interval.
Fresh processes recorded control 469890104, updated 37360010 and
37557575, control 469379337. Median instructions fell 92.02% in
this isolated loop. The compiler, tests and guards exited zero.
Font and test executable SHA-256 remained
525979822591a3447cfc49d943d6f7683508e25543407871c0ed8fed05fd2bd9
and 1b39cb7b7eaf1cb468175fcbb921874df3f241167315796b4a57af85753c5de3.

## Browser comparison

A private native resource cache and eight-worker proxy prefetch
supplied tools/page_archive.py. It sealed 536 responses including
the malformed Freight URL's 404. tools/bbc_replay_clock.py fixed Date,
which [amplifies timers](BBC_TIMER_WAKEUPS.md). Archive and guard exits
were zero. Original author scripts ran on original-origin SOCKS/TLS
replay without forwarding. Each launch used a fresh process, private
profile and cache, 1024×768 document at 2× and two seconds of settlement.
OS file and shader caches were retained.

Exclusive coalition instructions include startup, window or target
setup, exited helpers and owned services through document PNG encoding.
Individual exited identities are unavailable. Vox ends before PNG file
write. Brave brackets CDP delivery and Firefox brackets WebDriver
delivery. Audits, teardown, replay, GPU execution and outside services
are excluded.

Guarded tools/bbc_three_browser_instructions.py --pilot-only recorded
Vox 16537324088, Brave 14503915421–14511264802 and Firefox
48528235478–48535071763. All three browsers, driver and guard exited
zero. Firefox had no separate kernel status. Each pilot defined its own
reference. All reported 83 headlines and body text SHA-256
17c6213cfe34a07626cc73907da9885d1a9a046d532f1fc1a5dec8069468d3ed.
Vox reported three visible decoded images versus two in each peer and
a CORS error for dotcom-bootstrap.js.

Guarded tools/bbc_browser_instructions.py used the fixed archive,
`--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`, the pilot
PNGs and a shared guard PID registry. A run_trial wrapper set the switch
only on control launches. Odd rounds ran control, Vox, Brave and even
rounds reversed the order. Both Vox arms used one production binary
under a publication lease. Separate discovery and validation launches
enabled strike, layout, timer and receiver diagnostics.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16643347105 | 15861648451 | 14383491013 | 14409618524 |
| 2 | 16292193823 | 15733082816 | 14073840127 | 14080485398 |
| 3 | 16690212971 | 15890790645 | 13926342866 | 13938014456 |
| 4 | 16466385666 | 15665392529 | 14065490216 | 14067660036 |
| 5 | 16444396442 | 15836528123 | 14293646793 | 14315416710 |
| 6 | 16324813677 | 15985336084 | 14171876034 | 14173119673 |
| 7 | 16515489300 | 15946019136 | 13970417391 | 13976889094 |
| Median | 16466385666 | 15861648451 | 14073840127 | 14080485398 |

The 33-unit C build used `-prod -parallel-cc` at 8c2f62ec9 on the
active shared checkout. Build inputs matched at verification. The run
covered 05:35:08–05:38:16 MSK on 18 CPUs. One-minute load was very high
at 74.88–198.80. Pilot and comparison guards adopted 20 and 81 processes
without errors, sampling peak RSS 2513207296 and 890568704 bytes
respectively. All four replay diagnostics executed JavaScriptCore
callbacks and matched the reference. Both updated diagnostics logged
938 file strike hits across seven sizes, versus zero for control.

Vox used fewer instructions in all seven rounds. Its median fell by
604737215 instructions (3.67%). Highest candidate over lowest control
was 0.9812. All 14 Vox captures passed content and pixel checks. This
is a same-executable observation under contention. It does not establish
a 10% reduction or measure elapsed live rendering time.

Vox used 12.70% more than Brave's median lower bound. Highest Vox over
lowest Brave lower bound was 1.1478, above parity and the 0.90 goal.
The browser comparison is invalid for acceptance. All content checks
passed, but Brave differed from its unchanged reference twice. Round
three had 70996 different pixels in a 472×266 region at (32,882),
maximum channel delta 15. Round four had 219543 in a 976×549 region at
(536,882), maximum delta 14. Their audits were byte-identical to pilot.
Both failed trials, driver and guard returned 1. All other trials and
all kernel exits were zero. Cross-browser references differed by
2413783 pixels. No trial was retried or excluded.

The updated six-second live proxy check observed 906 file strike hits
and 24 layout updates. It reached complete readiness with 83 headlines
and JavaScriptCore callbacks. Browser and guard exited zero.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Original HTML | aa585dec8571270c63f2e2d6d60058a91b434e2e53cc43d12a62c28b48b0a441 |
| Initial live and pilot Vox | 7b9e546447fc021ad4e410e52ab9e2b012830a1b208b1d4712948150bcc13eef |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 7cb5115229100461ce7d836db9bbb22f08a958ac79cf9ec44d27146ec0020a19 |
| Build inputs | 5eadee22e7e3bf71ed3772a6f0d47b3455c22ca76762250b8cde4ade9fa56ded |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | 082744960f8f6f32fe7923c8846ec24e0fe4e12126300427eff8d444839b8e3b |
| refs/inputs.json | 8eba15f18fcdd3fbda29a7c1598abf52ebeea7458a9df05cd1c4ba0d846e3323 |
| paired/inputs.json | f2b5c7444cf95fd65f6a17d8c8397356c554ee3eebedff13f214a1899dcf1c76 |
| paired/runtime-libraries.json | c6a410b91bd83642623cb8a7aaabae2548b9e1cc77b13b3de8428a66aad2e9a8 |
| refs/vox-0/document.png | b0eba6ee5cf78434eac61c991657d6b4a862e7a1b32954c8d8a6482e8fdf9fd9 |
| refs/brave-0/document.png | dfed72bf87457cdaf9f9873021dda8e9dc93f6409a81ad6671e656411cf03990 |
| refs/firefox-0/document.png | c0a9ed8e758095fff3b9f6c1046fb9efe36724208f0d1ad44fa6f54885a39d9e |
| after/document.png | 3ec4c838d69b61a1a036704e35c58b26b6f75393929e2c5997a55ce46f15eca2 |

## Screenshot checks

Guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh`
passed seven cases exactly and canvas-text within tolerance (2033
different pixels). Three upstream failures persisted for inline-node
(6106), ordered-list (2345) and text-decorations (9976). The same-binary
control reproduced byte-identical actual PNGs for all four non-exact
cases. Both scripts and guards returned 1. No references or tolerances
changed.
