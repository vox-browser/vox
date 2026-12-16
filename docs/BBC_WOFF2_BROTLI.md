# BBC WOFF2 decoding on macOS, 14 December 2026

Commit 87e16067b uses macOS libcompression for the Brotli stream inside
WOFF2. The table directory bounds the output. One extra byte distinguishes
an overlong stream from a perfect fit. Font reconstruction stays in V.
Other platforms keep the V Brotli implementation.

## Font checks

A separate six-second sample of a proxied BBC launch showed Brotli bit
reads in worker threads converting WOFF2 fonts. Both paths passed
gfxfont/woff_test.v, including exact sfnt hashes, trailing data,
truncation and mismatched lengths. The staged V 0.5.3 compiler used
-memory-limit 10G -enable-globals -cc clang -skip-running, then each
test ran under a 3 GiB guard. Compiler, tests and guards exited 0.

A temporary -prod driver ran convert_woff2_to_sfnt on 20 BBC fonts and
92 tracked WOFF2 files. The 110 successful sfnt SHA-256 digests matched.
Both rejected incorrect_compressed_size and invalid_numtables. Summed
process instruction deltas around successful conversions were 926477625
with system Brotli and 4572694839 with V Brotli, one pass each in that
order. Both runs and guards exited 0. This isolates font conversion.

## Browser protocol

The HTTP proxy at 127.0.0.1:52610 served a six-second live check and
eight-worker prefetch for tools/page_archive.py and tools/bbc_replay_clock.py.
The 580 responses include a malformed Freight URL returning 404.
Original-origin SOCKS/TLS replay kept author scripts and disabled forwarding.
[Fixed Date increases timer activity](BBC_TIMER_WAKEUPS.md).

Fresh processes, private profiles and caches, retained OS caches,
1024×768 document at 2× and two seconds to settle. Exclusive coalition
instructions include startup, window creation, owned services and exited
tasks through encoded document PNG. Vox ends before writing the file.
Brave brackets CDP delivery and Firefox brackets WebDriver delivery.
External services, GPU execution, replay, audits and teardown are excluded.

Guarded tools/bbc_three_browser_instructions.py --pilot-only supplied
per-engine PNGs. Vox counted 17972924471, Brave 158.1.100.62 counted
14765233149–14772576797 and Firefox 162.0 counted 47034769407–47036421559.
Each had 88 headlines and body text SHA-256
142be18e2870483979b84d9f4feff75b7bcea751c3e9b3edb5470129788ff269.
Vox decoded three visible images, Brave and Firefox two. All three,
the driver and guard exited 0. Firefox has only this pilot.

## Matched replay

The first production build stopped on a source membership change and the
next passed smoke but was superseded. The published build started at dirty
ce0362963 and verified at dirty df1a66483 with matching input hash
96f127cd0e9e5ba490f458a9fe838d2ce6c3c98b01ddf8b68e97e64bf00096ea.
Both the pilot and comparison used -prod and 33 parallel C units.

tools/bbc_browser_instructions.py --repeat 7 --timeout 65 used the pilot
references and --control-vox-app Build/v/Vox.app under a shared publication
lease. A run_trial wrapper set VOX_RETAIN_V_WOFF2_BROTLI=1 only for control.
Separate discovery and validation launches set VOX_TRACE_WOFF2_BROTLI=1
and logged six system decodes per candidate. Controls counted 17990795940
and 18066121550, candidates 17560666300 and 17717754903. All four exited
0 with exact pixels and content. No trace flag was set in measured rounds.

| Round | V control | System Brotli | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18199747374 | 17588448962 | 14524281172 | 14525391716 |
| 2 | 18074962337 | 17722830828 | 14033881105 | 14046461947 |
| 3 | 18101579448 | 17702701702 | 14081501445 | 14082123793 |
| 4 | 17692949840 | 18102306584 | 13756009733 | 13790705972 |
| 5 | 17736731207 | 17955414369 | 14214281613 | 14231068060 |
| 6 | 18270968955 | 17833075632 | 14283831425 | 14283831425 |
| 7 | 18030430428 | 17856536713 | 14102273857 | 14102376126 |
| Median | 18074962337 | 17833075632 | 14102273857 | 14102376126 |

Odd rounds ran left to right, even rounds reversed. Median instructions
fell 1.34%. Rounds 4 and 5 regressed. One-minute load ranged from
107.14 to 175.98 on 18 CPUs between 23:21:58 and 23:27:03 MSK.
Contention and overlapping ranges make the full-page gain uncertain.
Vox remained 26.46% above Brave's median lower bound. The conservative
ratio was 1.316 and 10 × 18102306584 > 9 × 13756009733. The driver
and guard exited 1. No rendering-time improvement is established.

All 21 browsers exited 0 with exact per-engine pixels and content,
88 headlines and matching pilot text. Vox lacked Arial for
BBCReithSans-fallback. Cross-engine references differed at 2434619 of
3145728 pixels. The 12 GiB guards adopted 20 and 78 PIDs without errors
in pilot and comparison, peaking at 2422407168 and 927989760 bytes.

## Live and screenshot checks

Both six-second live captures through the HTTP proxy completed with
88 headlines, an initialized JavaScriptCore context and direct timer
dispatch. The candidate logged six system decodes. Browser and guard
exits were 0. Image element counts changed from 121 to 136, so these
are functional checks only.

Guarded compare_screenshots.sh with SCREENSHOT_REUSE_PRODUCTION=1
had seven exact cases and canvas-text passed within tolerance (2033
different pixels). Inline-node (6106), ordered-list (2345) and
text-decorations (9976) failed. All four non-exact PNGs were byte-identical
with VOX_RETAIN_V_WOFF2_BROTLI=1. Both commands and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | afa642ba181c67d9bb4b3b79d1c960e0472344290e3f0d4769087c8f67c55ae5 |
| Pilot Vox | 68a46a98960b52abc9d750edf7d65c0a854c4162622dc5ce43803a9e44352a68 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 2c38aff03ea8e5bef15feb7eedaefd8e41968bf84d969e3ee75ab17dba39b891 |
| fixed/manifest.json | 1bc82628286623490c1d59eedc93e7115a1cc42438998f2ba0cda2ba216d2ed5 |
| tri/inputs.json | eba80b4d6090dc340e9dd3b4c6f213ee619a31ac078ae9e2f039a09997d0f661 |
| paired/inputs.json | 667f5f516323363c2655007184138d5f7abf2d32dee443a692ac824d80fd9f8a |
| paired/runtime-libraries.json | dba435090761e56c1c2d1da7fc234713652dda446d74c4a18af77fed8c61611d |
| tri/vox-0/document.png | 09f98dcf1cb3020755847554a70b1374b400b7c8cd7706340ce25caa40322241 |
| tri/brave-0/document.png | ed5f9e4d7f6d7b59d19268ac6ce6a69b32b669d699e62c8b2243f83cb5c0ad4b |
| tri/firefox-0/document.png | 362f1d58d39909aee39f4e5547418d8b9e9eddfe943ed4b9c8a72d64ef12c092 |
| after/document.png | 07e3ed057c278d754c7f94a9ff0fe729dc1f6bab712486c7a20db630b943fe3d |
