# BBC timer registration, 15 December 2026

The initial six-second live proxy trace recorded 450 HTML timer tasks.
Commit 4f094d800 removes the second copy of the handler and arguments
from each timer record. The clock callback retains the task and its
payload. The timer ID is already the map key and repeat state belongs
to the clock and task. Registration stores nesting in the initial map
write, eliminating a lookup, argument clone and second write.

## Focused verification

In html/, timer_interval_coalescing_test.v and timer_source_task_test.v passed with default GC and
-prealloc -gc none. The interval test now checks distinct arguments after collection,
interval rearming and cancellation. global_scope_native_timeout_test.v
passed with default GC, window_or_worker_global_scope_test.v and
back_forward_cache_timer_test.v with preallocation. The staged compiler
used the production module path and `-memory-limit 10G -cc clang -w
-enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running`.
Compiles, tests and guards exited zero. Execution guards used 3 GiB
and compiler and browser guards used 12 GiB.

A temporary preallocated test compiled before and after the source
change installed 32 batches of 100 one-shot 250 ms timers with empty
argument lists on a window event loop with a manual clock. Each batch
ran through process_timers(250). Every run observed 3200 callbacks
and an empty map after each batch. Both test binaries and the test
source retained their hashes. All four runs and guards exited zero.

| Run | Bytes per map value | Calling-thread instructions |
|---|---:|---:|
| Original | 752 | 129177766 |
| Compact | 72 | 110443825 |
| Compact | 72 | 110065207 |
| Original | 752 | 128590507 |

Median instructions fell 14.45% on this isolated test without -prod
or author JavaScript. This measures the timer workflow only. The browser
cohort compares production Vox against Brave. No matched production
before/after cohort was collected, so the page-level effect is unknown.

## Launch through document PNG

HTTP proxy 127.0.0.1:52610 supplied the homepage and private cache
with eight prefetch workers. tools/page_archive.py sealed 536 responses
including the malformed Freight URL's 404. tools/bbc_replay_clock.py
fixed Date, [increasing timer work](BBC_TIMER_WAKEUPS.md). Original
scripts ran over original-origin SOCKS/TLS replay without forwarding.
Fresh processes used private profiles and caches, a 1024×768 document at
2× and two seconds to settle. OS filesystem and shader caches persisted.

Exclusive coalition counters include startup, target or window setup,
readiness polling, owned services, exited helpers and PNG encoding.
Exited helper identities are unavailable. Vox ends before disk write,
Brave includes CDP delivery and Firefox brackets WebDriver delivery.
Audits, teardown, replay, GPU execution and outside services are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded these
single launches. The first driver and guard exited 1 when the published
Vox executable changed during Firefox. That set is invalid. A shared
publication lease protected the new references and subsequent measurements.

| Pilot | Vox | Brave | Firefox |
|---|---:|---:|---:|
| Invalid | 15751401851 | 14712301793–14741255476 | 49065681617–49094502534 |
| References | 15767404463 | 14561449067–14580647162 | 47843900380 |

All individual pilot trials and the reference driver and guard exited zero.
Firefox lacks a separate kernel exit record. Body text SHA-256 was
9e776681d99396d7efdf9048a85789938a231aae17692d877c5f0cab5a31ead6
with 83 headlines. Vox reported three visible decoded images and each
peer two. Brave 158.1.100.62 and Firefox 162.0 used the
[same binaries as the prior comparison](BBC_RULE_TREE_LOOKUPS.md).

The managed -prod parallel C build used 33 units, starting at
903828042 and verified at 903828042 with stable build inputs.
A separate VOX_TRACE_TIMER_RECORDS replay logged
3716 timer registrations. Its 23654598728 instrumented instructions
are excluded. Diagnostic browser, driver and guard exited zero.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90 ran with
the locked reference PNGs. Runtime discovery ran separately. Odd rounds
ran Vox first and even rounds ran Brave first.

| Round | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|
| 1 | 15800033784 | 14562280723 | 14590887626 |
| 2 | 15665596360 | 14456847694 | 14456899103 |
| 3 | 15456348448 | 14283459227 | 14284958980 |
| 4 | 15710808299 | 14243018116 | 14245873128 |
| 5 | 15558558513 | 14459327205 | 14486147489 |
| 6 | 15536816442 | 14163896788 | 14190340320 |
| 7 | 15685070355 | 14465074635 | 14465074635 |
| Median | 15665596360 | 14456847694 | 14456899103 |

Vox versus Brave lower median was +8.36%.
Maximum Vox over minimum Brave lower bound was 1.1155.
The 0.90 gate failed. Driver and guard exited 1.
Launches spanned 09:41:23–09:42:51 MSK
with one-minute loads 20.16–39.02 on 18 CPUs. Reference and cohort guards
adopted 21 and 62 processes. Peak sampled cohort
RSS was 936214528 bytes.

**Target missed.** These results are diagnostic. All 14 content
audits passed and kernel exits were zero. Brave round five differed
from its unchanged reference by 70996 pixels and exited the trial
with status 1, invalidating acceptance. All other trials exited zero
with matching per-engine references. The two reference PNGs differed
by 2411026 pixels. No samples were excluded.

The diagnostic Vox PNG matched its pilot byte for byte. JavaScriptCore
initialized and the trace contained 5801 JavaScript execution and
binding stages. dotcom-bootstrap.js reported a CORS error.

## Live and screenshot verification

A six-second live capture through the same HTTP proxy with a new
profile and cache reached complete readiness on BBC Home, with 83
headlines and 463 compact timer registrations. Browser and guard exited
zero. This verifies execution only.

With SCREENSHOT_REUSE_PRODUCTION=1, guarded compare_screenshots.sh
runs on the reference and production builds both exited 1. The 11
actual PNGs matched byte for byte between builds. Seven matched
upstream exactly. Canvas-text passed with 2033 differing pixels.
Inline-node (6106), ordered-list (2345) and text-decorations (9976)
exceeded upstream tolerances in both runs. Each executable hash held
through its suite.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | d9083bea5a46313374a7a6d994374863eae76d03b5b14014969ed1c477993ae5 |
| Invalid pilot Vox | a40a289d06791280a1ce327db715d838411df4e608f3b96bcf4d952b7e40ec49 |
| Reference Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Reference firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Reference Vox | 88fb3b8ce8ac08cd7b9dbf39699ac9aef88fc828d924a878e59c2b8dfb304c5f |
| Production Vox | 03887e714e3aeb2237407f8a382c839312486504cad2a9925235347fe73ca77b |
| Build inputs | 252c03d7471c1e33105e7f0ad4d1741fddb77adb5a8300d67df091e4f3f70a62 |
| Compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| frozen/manifest.json | a7d71fd74197a2e5b17b1d2d0d009d8bf35f8b1afe68b593a40e5ae43273dee4 |
| refs/vox-0/document.png | ca6e5faa842dfe176bae46906a6f8a68fe6c1f2bed30436e36264e9ecab69400 |
| refs/brave-0/document.png | 5537355b0867b0bda523692dda58a9b6d4fc21486a64aad319fed63d295fd904 |
| refs/firefox-0/document.png | 7d76f29fa876026de180d27d2ccc47fd7fdd77b145c2e5c4a81f661320989286 |
| cohort/inputs.json | 592a1679a6b3d00bbc6100c77792206433409467325297b05a796bfa9ea2c584 |
| cohort/pairs.json | 602ca0ebe26cdd33d96600dec5d425d310272faf787f65dee427886daeefda80 |
| baseline | 4899c22e44ce7ec6248e8023ac47820b0883ab57d62966d5d7bb20e73806abf5 |
| candidate | 7907eb5f1802ed562fe2a9a92b90f8d90017f2b1c0e4180b2c98e52131b09ee6 |
| Timer test source | dca38570be6eecf68ec6ee6c2df487bb18da1934a5cbd1bb9cd21bcff8647774 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
