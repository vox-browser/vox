# BBC inline style proxies, 14 December 2026

Commit 14bd26933 creates the compact CSSStyleDeclaration proxy on the
first style read or assignment. The element retains its own configurable,
enumerable accessor in the same position. Reads and assignments share
the declaration, including after style attribute mutations. The bootstrap
captures Object.create and Proxy before page code can replace them.

**Both replay diagnostics created 2748 fewer proxies by the time 2750
wrappers existed.** The launch median fell 0.17% under substantial
variation. The seven rounds do not establish a consistent speedup or
a faster live render. Brave used fewer instructions in all rounds.

## Protocol

A six-second live check and eight-worker prefetch used HTTP proxy
127.0.0.1:52610. tools/page_archive.py and tools/bbc_replay_clock.py
sealed 580 responses including the malformed Freight URL's 404.
Original-origin SOCKS/TLS replay had no forwarding and retained author
scripts. The fixed Date [amplifies timer work](BBC_TIMER_WAKEUPS.md).

Guarded tools/bbc_browser_instructions.py --capture-reference --repeat 1
recorded diagnostic Vox 27861026542 and Brave 14767883468–14777575272
instructions. The reference used the production build verified at
f25ca8e85. Trials, driver and guard exited zero. Only its PNGs served as
references.

The same driver used --repeat 7 --timeout 65 --control-vox-app Build/v/Vox.app
with --expected-vox and --expected-brave. A run_trial wrapper set
VOX_EAGER_INLINE_STYLE=1 only on control. Both arms used the new descriptor
helper and captured intrinsics, so this isolates when the proxy is created.
Both leased the same production -prod parallel C build with 33 units,
dirty bf1093c06 verified at 14bd26933. Vox ran JavaScriptCore with
observed page script execution. Brave 158.1.100.62 used V8.

Fresh processes and empty private profiles and caches, 1024×768 at 2×,
two seconds to settle, OS filesystem and shader caches retained. Exclusive
coalition counters cover startup, window and target setup, owned services
and exited helpers through encoded document PNG availability. Vox stops
before file write. Brave brackets CDP delivery. External replay, content
audits, teardown, GPU execution and outside services are excluded.

## Separate diagnostics

Only discovery and validation enabled inline style, timer, layout and
instruction-stage logging during the comparison. VOX_INLINE_STYLE_DIAGNOSTICS=1
reported cumulative counts every 250 bindings. At 2750 bindings both
controls had constructed 2750 proxies and both candidates had constructed
two. This checkpoint counts creations through that binding, not subsequent
accesses. None of the 21 unprofiled audits contained the diagnostic.

| Calling-thread posted message tasks | Tasks | Total instructions | Largest task |
| --- | ---: | ---: | ---: |
| Discovery control | 5 | 3527809176 | 2551103644 |
| Discovery candidate | 6 | 3630177201 | 2508787394 |
| Validation control | 5 | 3540507134 | 2541371121 |
| Validation candidate | 5 | 3545759087 | 2547798074 |

These intervals include other script and layout work. Their totals
increased in both diagnostics and cannot isolate wrapper construction.

## Unprofiled launch instructions

| Round | Eager control | Lazy candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18147601949 | 18273220465 | 14604149593 | 14604756352 |
| 2 | 18116807289 | 18105075542 | 14376923893 | 14380704900 |
| 3 | 18018293546 | 17885538443 | 14419648261 | 14423237901 |
| 4 | 18245148470 | 17899484241 | 14063903262 | 14064772988 |
| 5 | 18207231848 | 18085654360 | 14305681382 | 14307583473 |
| 6 | 17885518877 | 18052462169 | 14092222091 | 14098376500 |
| 7 | 18009519466 | 18299467597 | 14339243390 | 14342447852 |

Medians were 18116807289, 18085654360 and 14339243390–14342447852.
Candidate used 0.17% fewer instructions than control and 26.13% more
than Brave's lower median. Highest candidate divided by lowest Brave
was 1.30117. The 10% gate failed. Rounds two through five improved.
One, six and seven regressed. Median paired savings were 11731747
instructions. The 18-CPU host saw one-minute load 64.99–83.11
at trial starts during 21:39:56–21:43:09 MSK. Control variation exceeded
the difference between medians.

All 21 browser and kernel exits were zero. Every capture matched its
engine's reference, with 87 headlines and body SHA-256
3875fb396cb66c1a2ae8532d2338d8cba2563220bd6697e8462b4000a2708272.
Vox decoded three visible images and Brave two. The references differed
by 2436055 of 3145728 pixels. Driver and guard exited 1 with 78 adopted
processes, no adoption error and 928612352 bytes peak sampled RSS.

## Other checks

Guarded tools/bbc_three_browser_instructions.py --pilot-only measured
Vox 18144226977, Brave 14137233107–14161760132 and Firefox 162.0
46171715479–46184113208. Vox and Brave reproduced the reference PNGs.
Firefox decoded two visible images and established its own reference.
One pilot provides no Firefox median. Trials, driver and guard exited zero.

The separate six-second live proxy check reached complete with 87 headlines,
JavaScriptCore timer dispatch and three proxies at 2750 bindings. The NGAS
bootstrap failed CORS and timed out. Browser and guard exited zero.

V 0.5.3 837e39b used -memory-limit 10G -cc clang -enable-globals -d vox_ui2
-w -skip-running -o CHECK with repository and Build/v/modules on the module
path. Separate 3 GiB guards ran compact/inline_style_test.v and
compact/shared_properties_test.v in both modes. Compilers, tests and guards
exited zero. A guarded Node check of the extracted JavaScript with a counting
Proxy constructor observed zero proxies after binding 2500 elements, then
two after setting one style and reading another. The eager path created
2500 at binding. Node and guard exited zero.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh passed
svg-image-source-switch-same-size pixel-exactly before the driver and
guard exited 1 for a missing nested input path. With explicit HTML paths
for nested cases, all ten remaining SVG cases were pixel-exact and both
exits were zero. They covered both paint server ID collisions, stop
moveBefore, addition, color animation and offset updates, gradient
transform and href updates, hidden inherited style and removal from defs.

The same guarded screenshot command passed seven of eleven default cases.
Differences against upstream were inline-node 6106, ordered-list 2345,
text-decorations 9976 and canvas-text 2033 pixels. Rerunning those four
with VOX_EAGER_INLINE_STYLE=1 produced byte-identical PNGs. Both scripts
and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Replay HTML | 8ab3483c65c9ee6648cb6d8b8d0ec1a82cf481893ebffd7a8b8f1a963dd753e5 |
| Vox refs | 067ff7b88c67561eca28209cd619bdbe1cabc899438ecc310b5ce454dd7aab3b |
| Vox paired | 43ccfaf17bf6d62a61b2177337f5842cb0bae5386c846522de730c66b14926f8 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| fixed/manifest.json | 0948b727df7297c41c4d3b3b69a60e44584a75633d8ab8fa8383c7e3107233b9 |
| paired/inputs.json | 7df56ade3742a698b14ae6bc4ae8d7b9bf944b33beb2142768b85f3f247e07d2 |
| paired/runtime-libraries.json | 4d2a21b7332f31d7f4e49681436f4c32402cb15d13e59d7a224c3f3858516573 |
| refs/pair-1-vox/document.png | 85ae9b422a203dcb8c6b29931e3e8c00ab6abbcb2185262f7f37ea0cf4b2da48 |
| refs/pair-1-brave/document.png | e0f876e0100fad0800b0c7cd58cc976c64cadfb2edd753ba745e70a4c4175883 |
| tri/firefox-0/document.png | 165e61446ac20d50932567ce0eeaaa9e9743357e7af9837140760cf0fa0f6f58 |
