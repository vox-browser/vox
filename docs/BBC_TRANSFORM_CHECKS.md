# BBC transform checks, 15 December 2026

A six-second live proxy capture with VOX_PROFILE_INSTRUCTIONS,
VOX_DIAGNOSTIC_LOAD_STAGES and VOX_DIAGNOSTIC_THREAD_LOAD_STAGES
showed 16 passes each through paint projection and scrollable overflow.
Instrumentation was excluded from measured rounds.

Commit 281aa73ae reads the retained keyword for translate, rotate, scale
and transform without unpacking optional style values when every slot is
absent or none. Animated styles, serialized values and non-default
transforms use the existing resolver.

## Checks and protocol

The staged compiler initially rejected three bare nil fields in the
compositor test oracle. After marking them unsafe, both
css/compositor_geometry_test.v and layout/overflow_alignment_test.v
compiled with -enable-globals -memory-limit 10G -cc clang -skip-running.
Both ran with VOX_TRACE_TRANSFORM_DEFAULTS=1 and again with
VOX_RETAIN_TRANSFORM_READS=1 under 3 GiB guards. All final compiler,
test and guard exits were 0. The tests cover individual transform
properties, animation, serialized input and translated child overflow.

The live capture and eight-worker prefetch used HTTP proxy 127.0.0.1:52610.
tools/page_archive.py and tools/bbc_replay_clock.py sealed 587 responses
including a malformed Freight URL returning 404. Original scripts ran
at original origins over SOCKS/TLS replay without forwarding.
[Fixed Date increases timer activity](BBC_TIMER_WAKEUPS.md).

Exclusive coalition instructions cover fresh launch, window setup,
owned services and exited helpers through encoded document PNG. Vox ends
before writing the file. Brave brackets CDP delivery and Firefox brackets
WebDriver delivery. External services, GPU execution, replay, content audits
and teardown are excluded. Each launch used a private profile and cache,
retained OS caches, a 1024×768 document at 2× and two seconds to settle.
Browser drivers used 12 GiB guards with PID adoption.

tools/bbc_three_browser_instructions.py --pilot-only supplied unchanged
per-engine PNGs. Vox used 16509608079 instructions, Brave 158.1.100.62
used 14190784883–14191109683 and Firefox 162.0 used
49563480007–49565399167. All had 89 headlines and body text SHA-256
58248179a2c3edb687ee1bae18b8b8a63168839743c9bbb9f696bfe7b0d5e04c.
Vox decoded three visible images, Brave and Firefox two. All browsers,
driver and guard exited 0. Firefox has only this pilot.

## Matched comparison

tools/bbc_browser_instructions.py --repeat 7 --timeout 65 used the pilot
references and --control-vox-app Build/v/Vox.app under a publication
lease. A run_trial wrapper set VOX_RETAIN_TRANSFORM_READS=1 only on
control and VOX_TRACE_TRANSFORM_DEFAULTS=1 only during discovery and
validation. Both diagnostic candidates logged at least 30000 hits.
The -prod build used 33 parallel C units and started at dirty a731ed525.
Verification at dirty 281aa73ae confirmed the same build input hash
81c9fd4a630b3e166cdb6984c3e29d8209bc299ed66b6b3795549f46f5681e75.

Discovery counted 17192885573 control and 16758343759 candidate.
Validation counted 17184570008 control and 16989370968 candidate.
All four exited 0 with exact content and pixels.

| Round | Control | Direct check | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 17028462697 | 17005971497 | 14548254183 | 14565146437 |
| 2 | 17023025270 | 17018169091 | 14313946548 | 14322549737 |
| 3 | 17070532721 | 16840026611 | 14123646361 | 14139378200 |
| 4 | 16999213747 | 16715638856 | 14212026019 | 14212026019 |
| 5 | 16958907044 | 16858066059 | 14268255676 | 14272089109 |
| 6 | 17252328072 | 16753296852 | 14240187165 | 14240629612 |
| 7 | 16958358364 | 16952643445 | 14069663199 | 14097028703 |
| Median | 17023025270 | 16858066059 | 14240187165 | 14240629612 |

Odd rounds ran left to right, even rounds reversed. One-minute load
ranged from 11.13 to 14.21 on 18 CPUs between 00:25:47 and 00:27:53 MSK.
The candidate used fewer instructions in all seven rounds. The median
fell 0.97%. The ranges overlap and the paired differences varied from
4856179 to 499031220 instructions. Vox remained 18.38% above Brave's
median lower bound. The conservative ratio was 1.210 and
10 × 17018169091 > 9 × 14069663199. Driver and guard exited 1.

All 21 launches exited 0 with exact per-engine pixels and content,
89 headlines and matching pilot text. Vox and Brave references differed
at 2432554 of 3145728 pixels. Pilot and comparison guards adopted 20 and
77 PIDs without errors and peaked at 2513338368 and 936755200 bytes.

## Live and screenshot checks

Both live checks completed with 124 image elements and an initialized
JavaScriptCore context. The candidate dispatched timers and recorded
at least 92000 direct checks. Browser and guard exits were 0. The live
headline count changed from 88 to 89. These functional checks cannot
establish a live rendering-time improvement.

Guarded compare_screenshots.sh with SCREENSHOT_REUSE_PRODUCTION=1
had seven exact matches. Canvas-text passed within tolerance (2033
different pixels). Inline-node (6106), ordered-list (2345) and
text-decorations (9976) failed. All four PNGs matched the control
byte for byte. Both commands and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | b9918119f248d286d54d485a1758f02b42c4078142d784f0fdd9eebcba5d2930 |
| Pilot Vox | 7741609600bfd03b8f6b89a0579189fafef09d31ce0e25f5c63cf38c42275ed0 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 7b1adb7f68840a365bfc54bb0154be60ccf043218e9be9a31c409123f3644455 |
| fixed/manifest.json | b861aad20dd4556d90c0088a94be3cbc0fcd11e771b9f412a6de55023465490b |
| tri/inputs.json | eccb92d8fb86a2b1e55224db101ba30346e93963a3f0e30cee6d3a8c01982ff3 |
| paired/inputs.json | c997c397b3d2e5310cde1fe4f898e7b2815220acc681e3e7ae61ea8a84bb4d80 |
| paired/runtime-libraries.json | 114f78072d8360d4f93de8a157646ea2b537378ae66bff5b342c286fed12ad61 |
| tri/vox-0/document.png | 52cc1cccc52d11e82ae2c367bc3556dcacb9b138c8917be92ee9b1100b8d20d4 |
| tri/brave-0/document.png | 63b83770757d02a0649ef9989e88ebc684a591456ee5728a898de3f1027811c4 |
| tri/firefox-0/document.png | c0b60d6050554c3b26f5f3483dffb44e675c1e8af555bd01af01b1b009d21e61 |
| after/document.png | 36185c282225d403b3f009c87ed288f6686ebffe7135eb33d73a60907429ce9f |
