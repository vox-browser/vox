# BBC DOM string conversions, 15 December 2026

**Rejected.** The full launch median increased 0.447% and six rounds
regressed. Commit 9da42dd18 restored the three implementation files
and kept the regression tests. Host contention and launch variation
limit causal attribution. The smaller conversion cost did not translate
to a demonstrated BBC improvement.

Commit d16cec28f shared the JavaScriptCore string conversion buffer with
Web IDL bindings. When the maximum UTF-8 size including the terminator
fits in 256 bytes, JSC writes directly to the stack. The caller owns
a copy of the exact payload. Large strings keep the heap conversion.
Throwing coercions propagate the original JavaScript value.

## Diagnostics and tests

A live six-second BBC capture via HTTP proxy 127.0.0.1:52610 attributed
5.20 billion main-thread instructions to JavaScript and bindings after
subtracting instrumented children. The system sampler could not attach.
A separate VOX_COMPACT_QUERY_DIAGNOSTICS=1 launch recorded 2046
childNodes prefetch queries. These launches used binary SHA-256
9c7c2c4b2df4b301cdda3ae3661083b6b29a3c3d9313cf2b8ddb6e7e6ac75f36.
The native JSC profiler succeeded in another live launch on
819e91fb08c3dd94bdb5883c5b33b1ac93b561df43930d3ac1d656f25a93b81d.
Of 1228 traces, 376 contained __queryElements, including 128 with
getBoundingClientRect called from oA or oD. Samples include layout
triggered by scripts. All three diagnostic browsers and guards and the
browser and guard in the failed sampler attempt exited zero.

The staged V compiler used -memory-limit 10G -enable-globals -cc clang
-w -skip-running on browserjs/jsc_string_buffer_test.v with default GC
and again with -prealloc -gc none. Fresh processes ran both paths
under 3 GiB guards, checking conversion boundaries, embedded NULs,
surrogates, exception identity and arena ownership. Compiler, runtime
and guard exits were zero.

A temporary preallocated test used Python HTMLParser start tags from
the archived BBC HTML. Excluding img, audio and video, it generated
7818 strings in triples of numbered element key, tag and HTML or SVG
namespace. These approximate binding arguments. Each process converted
already rooted JSC strings five times and checked all outputs after
the calling-thread interval. Result lengths totaled 576660 bytes.
Test source SHA-256 was
a23cfecda3259b9105703d5acc6c589ac67c090b3e7bd79741c040a774282f73.

| Path | Instructions | Arena growth in bytes |
| --- | ---: | ---: |
| Control | 113572617 | 4781557 |
| Updated | 91950530 | 1251093 |
| Updated | 91433722 | 1251093 |
| Control | 113801291 | 4781557 |

Median instructions fell 19.3% and arena usage fell 73.8% in the
isolated loop. Compiler, browserjs test and guard exits were zero.

## Browser comparison

The live private cache and eight-worker proxy prefetch supplied
tools/page_archive.py and tools/bbc_replay_clock.py with 543 responses
including the malformed Freight URL's 404. Original scripts ran with
[fixed Date](BBC_TIMER_WAKEUPS.md) over original-origin SOCKS/TLS
replay without forwarding. Each launch used a new process, private
profile and cache, retained OS caches, 1024×768 document at 2× and
two seconds to settle.

Exclusive coalition instructions include startup, window setup, owned
services and exited helpers through PNG encoding. Vox ends before file
write. Brave brackets CDP delivery and Firefox brackets WebDriver delivery.
Individual exited identities are unavailable. Replay, audits, teardown,
GPU execution and outside services are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox
16882366746, Brave 158.1.100.62 14304048436–14309397622 and Firefox
162.0 47774923318–47777308387. All passed with 84 headlines and body
text SHA-256 eac483735ac912ce1d95761a470dcfed12c2ea6c6c091a36096031721594efe4.
Vox decoded three visible images and its peers two. Browser, driver
and guard exits were zero. Firefox has only the pilot.

tools/bbc_browser_instructions.py --repeat 7 --timeout 65 used unchanged
pilot references and --control-vox-app Build/v/Vox.app under a shared
publication lease. A run_trial wrapper set VOX_HEAP_IDL_STRINGS=1
only for the control. Host callback, timer dispatch and buffer diagnostics
ran separately in discovery and validation. Both benchmark drivers
used 12 GiB guards with PID adoption.

The production build used -prod -parallel-cc and 33 C units.
The dirty checkout started at d16cec28f and verified at dd91b37d0.
Both build input SHA-256 values were
4fa0625046a9ba8457e40feacf18cd347da3d1e0c1870ee1a6cfc5cee47a5891.

| Diagnostic | Path | Exit | Instructions | Inline IDL observed | JSC initialized | Timer dispatched |
| --- | --- | ---: | ---: | --- | --- | --- |
| discovery | control | 0 | 16570610255 | False | True | True |
| validation | control | 0 | 16843375302 | False | True | True |
| discovery | vox | 0 | 16904355396 | True | True | True |
| validation | vox | 0 | 16882363231 | True | True | True |

Odd rounds ran left to right and even rounds in reverse.

| Round | Control | Updated | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16861795518 | 17170565625 | 14389390557 | 14394844552 |
| 2 | 16509344292 | 16541410971 | 14428893190 | 14437397262 |
| 3 | 16710747345 | 16727854894 | 14268715829 | 14292718574 |
| 4 | 16447344884 | 16817649134 | 14289471464 | 14301338618 |
| 5 | 16829285860 | 16841662253 | 14283536435 | 14295946128 |
| 6 | 16704959821 | 16779671142 | 14325122727 | 14325573141 |
| 7 | 16669271010 | 16424084995 | 14247233960 | 14271954906 |
| Median | 16704959821 | 16779671142 | 14289471464 | 14301338618 |

The updated path used fewer instructions in 1 of 7 rounds with both Vox counts.
The change between available medians was +0.447%.
The experimental Vox median was 17.43% above Brave's lower median.
Maximum observed Vox divided by minimum Brave was 17170565625/14247233960 = 1.2052.
The 18-CPU host had one-minute load averages of 21.94–41.03
between 01:50:16 and 01:52:36 MSK.
The result misses the Brave target and does not establish a live speedup.

| Guard | Driver and guard exit | Peak RSS bytes | Adopted PIDs | Adoption error |
| --- | ---: | ---: | ---: | --- |
| tri | 0 | 2509963264 | 20 | None |
| paired | 1 | 859602944 | 80 | None |

The 21 trials and their kernel exits were zero. Each passed content
and per-engine pixel checks. Runtime library validation passed.
Brave and Vox reference screenshots differed at 2436536 of 3145728
pixels. Both Vox modes made 4093 native element queries in each
diagnostic. The heap control median was 16.90% above Brave's lower
median. This control used the experimental binary's switch. It does
not measure a separately compiled post-revert binary.

## Browser verification

The pinned experimental binary reached the complete live BBC homepage
with 84 headlines and JavaScriptCore initialized through the same proxy.
It logged use of the new buffer. The live browser and guard exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh covered
svg-image-source-switch-same-size, both paint server ID collisions,
gradient stop movement, offset, animation and insertion, gradient
transform and href changes, hidden inherited style and removal from
defs. All eleven matched exactly. The script and guard exited zero.

The default smoke suite returned seven exact images and canvas-text
within tolerance at 2033 differing pixels. Inline-node (6106),
ordered-list (2345) and text-decorations (9976) failed. The four
nonexact images matched the same binary's heap control byte for byte.
Both scripts and guards exited 1.

The restored source passed the same focused tests in default GC and
preallocated modes. All compiler, test and guard exits were zero.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | 115d681ba59f4fcfad7da1a4d7574b353598decf8aa13b1b3291c088f275336d |
| Pilot Vox | 9c7c2c4b2df4b301cdda3ae3661083b6b29a3c3d9313cf2b8ddb6e7e6ac75f36 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 01e5c39c1b6803efb8b12b43c75b21a6af39833e0914942da7a3dfe4430d2ab6 |
| fixed/manifest.json | 05dc2dd0bfc0ff4a9e8434b318e80552e97a9a47b3f4def457fb61f840b378cc |
| tri/inputs.json | 25a1486406a733ad5d5136a1d7b01a13fd26ecb62192de8d83583e2b0b7ad48e |
| paired/inputs.json | 4d0d0603abcd55e25bc0f85ac6cf50527263ca052787a1867d2d1b6885c1bf47 |
| paired/runtime-libraries.json | 719b7c8d1fe9a4643b2ff83667aadbc21d599a4322a2c93999a912dc41e79035 |
| tri/vox-0/document.png | e7f12909904af6056000f2f5c4b0e420dfdd173c494f8fb7220d8701e073b0d0 |
| tri/brave-0/document.png | f6074557d80a6fe8839ce96c444384d4fc930c47faba71c76bdf02ac2bfc8dcd |
| tri/firefox-0/document.png | dcfdab1e536b591a4dbe834e756a0f7bc408a2b001e8fdb3bc68d06a68c21bd6 |
| after/document.png | cdd54470f637fe99bc975d8d7d0567e48986b0010aa9a6aba73f3ac54599cdcb |
| testiso | 887e1fa085eac07abfc495ab851b3680f2f01d71fb458571d58835672d89fa0b |
| values | 46d66602d0eccde2b7bb9457b6a6d9c1d1fdc698324a817fa653a0f855887525 |
