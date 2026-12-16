# BBC JavaScriptCore host arguments, 15 December 2026

**Rejected.** Commit e96732e83 copied nonempty argument vectors into persistent V
storage with arrays.carray_to_varray. A callback can reenter the engine
without sharing its vector with the caller. JS value rooting stays
unchanged. VOX_APPEND_HOST_ARGUMENTS=1 selects the previous append loop.
Both paths use an empty V array for zero arguments.

## Focused checks

browserjs/native_callback_call_test.v passed with default GC and
`-prealloc -gc none` on both paths, including a null empty input,
repeated pointers, distinct storage, arguments up to 257 slots,
strict receivers, reentry and exception propagation. Tests used the
staged compiler, production module path and
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running`.
Compilers and browser jobs ran under 12 GiB guards, focused tests under
3 GiB. All focused test processes and guards exited zero.

A temporary preallocated test called a JavaScriptCore native function
returning its last argument, with one, two and five arguments per
iteration. Each process warmed the loop once, then measured the copying
helper alone and the JavaScript loop separately with calling-thread
counters. Each phase checked the sum 160000 over 20000 iterations.

| Instructions | Control | Bulk | Bulk | Control |
|---|---:|---:|---:|---:|
| 60000 copies | 54972127 | 43809355 | 43953527 | 55274093 |
| 60000 callbacks | 159298294 | 148203069 | 149045274 | 160440761 |

Median instructions fell 20.39% for copying and 7.03% for
the full loop in this isolated test without -prod.

## Launch through document PNG

HTTP proxy 127.0.0.1:52610 supplied the live cache and eight-worker
prefetch. tools/page_archive.py sealed 536 responses including a
malformed Freight URL returning 404. tools/bbc_replay_clock.py fixed
Date, [increasing timer work](BBC_TIMER_WAKEUPS.md). The replay kept
author scripts and original HTTPS origins on local SOCKS/TLS without
forwarding. Fresh private profiles and caches, 1024×768 at 2×, two
seconds settle and retained OS filesystem and shader caches applied
throughout. Vox ran offscreen and Brave used secondary display policy.

Exclusive coalition counters include startup, window or target setup,
readiness polls, owned services, exited helpers and PNG encoding.
Exited helper identities are unavailable. Vox ends before disk write,
Brave includes CDP delivery and Firefox brackets WebDriver delivery.
Post-capture audits, teardown, replay, GPU execution and outside services
are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded the
previous Vox build at 15506094450, Brave at 14783322421–14784229450
and Firefox at 44606531295–44608134497. All three passed content
checks with 83 headlines and body text SHA-256
6dd22d0687b7993eec9ec8f19fbacc24fd5c3709fd077254035b454c286fcb3b.
Vox reported three visible decoded images and one unavailable local
fallback. The others reported two and zero respectively. Browser,
driver and guard exits were zero. Firefox lacks a kernel exit record.

The managed -prod parallel C build used 33 units
starting at e96732e83 and verified at
a7d12bd37 with stable build inputs. A separate
VOX_TRACE_HOST_ARGUMENTS replay recorded 18753 nonempty copies totaling
71705 arguments and 6401 JavaScript execution and binding stages.
JavaScriptCore initialized. The audit recorded a CORS error for
dotcom-bootstrap.js. Its PNG matched the Vox pilot byte for byte.
The diagnostic (25419957243 instructions) is excluded.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used a shared publication lease
and a run_trial wrapper setting the append flag only for controls.
Odd rounds launched control, bulk and Brave. Even rounds reversed order.

| Round | Control | Bulk | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15537143836 | 15765172719 | 14590082703 | 14597938104 |
| 2 | 15501110629 | 15608157906 | 14235292894 | 14237342606 |
| 3 | 15517671717 | 16010513870 | 14601134164 | 14616427331 |
| 4 | 15332269918 | 15877619539 | 14484957436 | 14499579484 |
| 5 | 15594612956 | 15573168355 | 14480454124 | 14482280929 |
| 6 | 15559926533 | 15526884005 | 14394769570 | 14396325742 |
| 7 | 15674251177 | 15291309098 | 14357251059 | 14359259318 |
| Median | 15537143836 | 15608157906 | 14480454124 | 14482280929 |

Bulk minus control median was +71014070 instructions (+0.457%).
Bulk won 3 rounds. Maximum bulk over minimum
control was 1.0442.
Against Brave lower median the difference was +7.79%.
Maximum bulk over minimum Brave lower bound was 1.1247.
The cohort failed acceptance. Driver and guard exited 1.

From 10:34:11 to 10:37:44 MSK the one-minute load ranged
from 81.36 to 135.95 on 18 CPUs. Pilot and cohort guards adopted
20 and 81 processes. Peak sampled cohort RSS was
863879168 bytes. All 21 kernel exits were zero. The first Brave validation exited 1.
The other 20 validations exited zero. Endpoint ownership and content checks passed.
Only the first Brave capture differed from its reference, by 306407 pixels.
For that capture the difference bounds were 1480×549 at
(32,882) with maximum channel error 18 and 1032 pixels over 3.
The unchanged exact-pixel requirement disqualifies this cohort.
All instruction comparisons are diagnostic. Cross-engine references differed by
2436562 pixels. No launch was excluded.

The candidate regressed against control in rounds 1 through 4.
Variation across launches exceeded the median difference under high
host load. The isolated callback improvement did not yield a demonstrated
BBC benefit. The control median was 7.30% above the Brave lower median.
No elapsed rendering improvement was established.

Restored the original implementation and replaced the helper test with
a public binding test passing zero arguments and 257 alternating object
references through JavaScriptCore. The restored callback suite passed
under default GC and preallocation. The control numbers above come
from the experiment binary, not a new production build after restoration.

## Live check

The same binary reached BBC Home through the live proxy, with
83 headlines, 16519 nonempty copies and 58140 arguments.
The six-second diagnostic used a fresh profile and cache. Browser
and guard exited zero. It establishes path coverage only.

With SCREENSHOT_REUSE_PRODUCTION=1, both guarded compare_screenshots.sh
runs exited 1. All 11 actual PNGs matched byte for byte between arms.
Seven matched upstream exactly. Canvas-text passed with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) exceeded upstream tolerances in both arms. The executable hash
remained stable across live and screenshot checks.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 2b89e81bb070be75bb8fa2aec068cd0ecc51a9cb49595f646abae58ad7fb48d3 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Pilot Vox | 8979eb05df5e81cf64d2b94413cefc3841d0b9b9981a5a98bb4542273d064713 |
| Matched Vox | ee37ef1441b37808b996acdc2df655733394b07bdb73ae25c9d51ffb1ba3db83 |
| Build inputs | 55d8831ff7bff3a97b897f379775b88ae52fd6129db003d2a95a3f75edcbc1f9 |
| Compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| probe | eb5d91eb2374f380a9fab4b8a2ff93f86596c2bbc5dabae657bd3438c6a9b718 |
| frozen/manifest.json | 2b42a4d1d472965606211426acfc9aa1f5bd39af0efe68eedf62e4b498f9ba0f |
| refs/vox-0/document.png | a7ad2b2f0e1a419a090e45a07eeaf5e260cfe38b74b4b6a60f0925d847a2475a |
| refs/brave-0/document.png | 15d1b59ca7630d62c3f00d4b49f1d5876372f8b378031e31d7117423b886462b |
| refs/firefox-0/document.png | 76837baa9d1455e3809ff60bde22a85e747cfeda3cea0787dbd6095c71a2b091 |
| cohort/inputs.json | 863a5f420a8ac2ad8d45ccf35e213aab945658d3981d824f6256e7afa4a5eea3 |
| cohort/pairs.json | 9cecc5883434f25e6570a4ee4b73e62a6787baf9c3b7d069c83f22c93b836c91 |
| Probe source | 3ac79ff33929ced671d503e9d7a8f7a77faaba170476a2a59214b90c37093d02 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
