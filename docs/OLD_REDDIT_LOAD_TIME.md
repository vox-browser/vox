# Old Reddit load and render measurements

The target is `https://old.reddit.com/r/UkraineRussiaReport/` with scripting
and normal request filtering enabled. Live Brave parity remains unverified.

## Stable cold-load replay on December 3, 2026

Rebuilt the August 23 replay with 148 successful responses and no missing
discovered resources. Both browsers received the same five requested external
scripts with their original bytes. Two pilots showed that Reddit randomly
chooses the text of its signup banner. One Brave capture also began below the
top of the document. The fixed replay seeds a synthetic guest cookie, fixes
the random draw during the original banner initializer, and disables scroll
anchoring. The Brave observer verified a scroll offset of zero at capture.
Brave used sRGB and hid its overlay scrollbar. The earlier pilots remain
separate from the seven measured pairs.

Each timed run used a fresh process, an empty profile and HTTP cache, and the
browser's default code-cache and filtering policy. The host kept its OS
caches. Both browsers waited for document readiness and the listing selector
before a 250 ms settle. The endpoint was the complete 1024×768, scale-1 PNG
from the native capture in Vox and DevTools in Brave. The start was the direct
Vox process launch or the Brave LaunchServices request. All 25 post IDs and
their order matched the archived document in every run. Vox executed LibJS,
kept JavaScriptCore uninitialized, and reported zero script diagnostics. Every
PNG matched its own browser's reference exactly in RGBA.

| Pair | Baseline Vox with LibJS (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1333.651 | 1321.014 |
| 2 | 1370.855 | 1449.094 |
| 3 | 1401.149 | 1295.344 |
| 4 | 1370.948 | 1292.848 |
| 5 | 1439.388 | 1441.113 |
| 6 | 1369.513 | 1385.565 |
| 7 | 1353.497 | 1302.079 |
| Median | 1370.855 | 1321.014 |

Baseline Vox won three pairs. The median paired Vox delay was 12.637 ms.
The separate browser medians differed by 49.841 ms. The 18-CPU host's
one-minute load ranged from 227.20 to 244.55 at launch. All browser and memory
guard exits were zero. The 3 GiB guard adopted the Brave roots and sampled
1,219,166,208 bytes at peak.

The baseline Vox publication was `20261203-020304-351b1cb8`, parallel
production C at `3374e449a` with dirty source inputs and executable SHA-256
`ab24e26f68aacabc2d5ed4b19fc819c4f7063dc2dedc629ead7caef394b83509`.
Brave 158.1.100.59 used Chromium 158.0.8127.92 and the executable and
framework hashes recorded below for December 2. The sealed replay manifest
SHA-256 was `4b17592360548d892a4c058084e722d8214c924b5aba345456659d7a19dc9f99`.
The decoded reference SHA-256 values were
`90dbf9031c6650b74ff500db81811c6b60c795fc1b1ed348b3ec46ed791c960d` for Vox
and `eddfd4778d7bfb0e98e232b98a9cca25e465b50a12c1f248a911a42cf36b07f7`
for Brave.

A separate instrumented pair measured 2,329,129,506 exclusive main-thread
instructions in JavaScript and bindings with the bytecode cache enabled and
2,261,586,857 with it disabled. A second pair measured 2,302,503,904
instructions with the native cache enabled and 2,077,640,257 with it
disabled. Each visit recorded 27 JavaScript stage calls, and each pair
matched in RGBA. The native cache switch also changes the default in-process
frontend caching policy. Both pairs characterize cache work and host
variability independently of the wall-time cohort.

Commit `a4ce0706e` places each serialized bytecode executable in one buffer
and reserves its instruction range in bulk. The record length, alignment,
checksum, and deterministic padding retain their previous byte layout. The
codec and disk-cache tests passed with default GC, `-gc none`, and
`-prealloc -gc none` using V `0.5.2 3c6a222`, C, `-enable-globals`, and a
10 GiB compiler limit. The full disk-cache test built with `-prod` could not
load the file because the compiler omitted the assertions that populate it.
A separate probe confirmed this behavior. The preallocation run with
assertions exited zero. The guarded upstream AST comparison matched 99 of
100 fixtures and reproduced the known `classes.js` mismatch.

Commit `e48545de3` batches the fixed fields of the native-cache key.
The encoder emits the same little-endian byte sequence. The key encoder
and native-cache execution and reuse tests passed with the same compiler
and guards under default GC, `-gc none`, and `-prealloc -gc none`.
The focused compiler's checkout was `c61dd27f96`.

A direct live request returned HTTP 403, and the new clean Vox process reached
Reddit's sign-in page. The frozen comparison measures the archived listing.

### Production run with both cache changes

Publication `20261203-041210-3a04533c` at `fe2c4f221` contained both
changes and passed headless smoke. It used parallel production C and
executable SHA-256
`8df516184886c18efeb9d83bb2d59054e7953647d46278e648f2bde753dfc660`.
Its V compiler SHA-256 was
`a140ebf097633d65e1915ffac9ef2d823df84ce83e2ceeba9e6de35a44db9d92`.
The baseline compiler hash was
`42d828b5cf2829a73be66ce0cf94c331eb1febe140a5ed5d67d6e27841f5cac7`.
Both production receipts recorded dirty source inputs.

| Pair | Vox with both cache changes (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1751.413 | 1561.425 |
| 2 | 1983.268 | 1560.391 |
| 3 | 1842.830 | 1722.613 |
| 4 | 1817.522 | 1657.564 |
| 5 | 1993.028 | 1648.928 |
| 6 | 1748.569 | 1686.917 |
| 7 | 1843.545 | 1727.846 |
| Median | 1842.830 | 1657.564 |

Vox lost all seven pairs. The median paired delay was 159.959 ms.
Both browsers took longer than in the baseline cohort. One-minute load at
launch ranged from 88.64 to 93.70. Every capture passed the same content,
engine and exact-pixel checks. All browser and guard exits were zero, and
the 3 GiB guard observed a peak of 1,208,745,984 bytes. Median sampled Vox
main-thread CPU time was 1008.822 ms, up from 846.834 ms in the baseline.

In a separate instrumented replay the updated build ran 2,268,517,930
exclusive main-thread JavaScript and binding instructions with the bytecode
cache enabled and 2,187,495,124 with it disabled. Both runs had 27 JavaScript
stage calls. The cache-enabled instruction count for the earlier build was
2,329,129,506. The builds differ in compiler identity and other source
inputs, so the comparison cannot establish either cache change's wall-time
effect.

### Build with the baseline compiler

Publication `20261203-042108-6eb11871` kept the optimized source inputs
(`82de5614aa5037b576fe650c6466a0af27076626a9f0e66f490998717d322d43`)
and used the baseline compiler with parallel production C. It passed headless
smoke and had executable SHA-256
`ecbe7b2dc243ae7123510ebd180d61beea2b9052276cdd0db00db98e77fd7d3d`.

| Pair | Vox with baseline compiler (ms) | Brave (ms) | Brave pixels changed |
| ---: | ---: | ---: | ---: |
| 1 | 1563.429 | 1516.198 | 258 |
| 2 | 1473.883 | 1557.657 | 0 |
| 3 | 1451.081 | 1489.005 | 0 |
| 4 | 1783.314 | 1536.257 | 0 |
| 5 | 1473.161 | 1498.961 | 0 |
| 6 | 1681.314 | 1544.375 | 0 |
| 7 | 1626.061 | 1542.240 | 1834 |
| Median | 1563.429 | 1536.257 | |

Vox won three pairs, with a median paired delay of 47.231 ms. One-minute
load at launch ranged from 55.74 to 62.24. Every Vox capture matched its
reference. The two altered Brave captures differ in thumbnail-sized areas.
The observer retained all seven pairs and rejected the cohort with exit 2.
All browser exits were zero, and the 3 GiB guard observed a peak of
1,137,934,336 bytes. The smaller observed delay remains diagnostic.

## LibJS cold-load diagnosis on December 2, 2026

An unsigned-in Vox visit reached Reddit's sign-in page. A fresh Brave
visit timed out waiting for the listing. The comparison below replayed
148 frozen responses at their original HTTPS URLs in both browsers.
The [public August 23 snapshot](https://web.archive.org/web/20260823182837id_/https://old.reddit.com/r/UkraineRussiaReport/)
provided the listing HTML. The replay supplied the original author scripts
and kept outside requests from reaching the network.

Each run opened a new browser process with an empty profile and HTTP cache.
The window captured a 1024×768 document viewport at scale 1 with zero fixed
settle delay. Each browser waited for document readiness and a listing-post
selector, and each audit confirmed all 25 posts in order. The interval runs
from process launch to a complete native PNG in Vox and from the
LaunchServices request to the complete DevTools PNG response in Brave.
Vox ran LibJS with JavaScriptCore uninitialized and the default cold code
caches. Its replay reported an exception from Reddit's missing guest
tracking cookie.

| Pair | Vox with LibJS (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 2883.821 | 2125.770 |
| 2 | 2994.224 | 2740.287 |
| 3 | 2024.753 | 2812.881 |
| 4 | 2068.575 | 3924.973 |
| 5 | 2123.512 | 1555.715 |
| 6 | 2024.670 | 1697.702 |
| 7 | 2005.819 | 1531.993 |
| Median | 2068.575 | 2125.770 |

Vox finished later in five of seven pairs. The median paired delay was
326.968 ms. The 18-core host's one-minute load ranged from 118.74 to
157.79 across these launches. Relative to each engine's first PNG, other
captures differed by up to 13,503 RGBA pixels in Vox and 367,518 in Brave.
The variable screenshots and host contention make the timing diagnostic.
All measured browser roots and the 3 GiB guard exited zero. The guard
adopted the LaunchServices roots and sampled 1,120,845,824 bytes at peak.
The initial Brave launch directly from the executable failed to start
DevTools and supplied no timed capture.

Vox build `20261202-210229-6b3e542f` used parallel production C at
`6e03f7e72` with executable SHA-256
`87eae8d4acc1de74a2a1b461dc6ea414e82d99146418229bccd6858fbaebf290`.
Brave 158.1.100.59 used Chromium 158.0.8127.92 and executable SHA-256
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`.
The Brave framework SHA-256 was
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
The replay manifest SHA-256 was
`1790d786cf491719a5adcac20132bd250df8f1a9d335828d949437494d963899`.
Executable, dependency and replay input identities were checked during the
cohort. The OS caches were retained.

A separate LibJS trace seeded the synthetic guest cookie and kept native
lookup enabled. Two alternating pairs started with empty caches and held
background bytecode completion disabled. Turning off the persistent
bytecode cache reduced the exclusive main-thread instructions attributed
to JavaScript execution and bindings from 2,890,748,278 to 2,666,300,758
and from 2,818,403,302 to 2,651,778,439. The separate trace measures cache
overhead in the browser's JavaScript phase. Its varying captures leave
the elapsed impact unresolved. The seeded manifest SHA-256 was
`0c092a3c0e21b7a78d09f9d431c7e82404610573b7ef96ce8587f5453d2b5e1a`.

Commit `05ff8afe8` appends compiled-code cache integers and UTF-16
spans in bulk on little-endian hosts. The byte layout tests cover
unaligned fields, padding, empty strings and lone surrogates. V
`0.5.2 3c6a222` compiled and ran `code_cache_codec_test.v` and
`code_cache_test.v` with C, `-enable-globals` and `-memory-limit 10G`
under both default GC and `-gc none`. All four executions and their
guards exited zero. The codec test also passed with `-prod -prealloc -gc none`.
The upstream AST driver exited 1 with 99 of 100 exact matches and the
previously recorded `classes.js` mismatch. Browser timing with the
new codec awaits the shared production build.

## Startup change

Commit `a475e724` starts the configured macOS filter helper on a background
thread while the initial HTTP(S) window is prepared. Preparation and actual
request checks share the existing lock; requests still evaluate their filters
before network access. Disabled filtering and unconfigured helpers remain
no-ops, initialization errors remain sticky, and idle release retains its
normal lifetime. Local documents and headless engine checks skip preparation.

All 12 cases in `adblock/worker_backend_darwin_test.v` passed with current V
under both Boehm and `-gc none`, including the new preparation lifecycle and
first-request race cases. Actual child exits are zero in
`worker-boehm-checked.guard.json` and `worker-none-checked.guard.json` under the
raw evidence directory below. The private-`VTMP` production build compiled
and signed successfully in
302.08 seconds, with unchanged owned-source/compiler hashes. Its following
comparison stage failed because the harness expected the older compiler's
`main__` function prefix; current V emits an unprefixed function and a relative
`src.c` compiler input. Thus `production-compatible.json` has actual build
exit 0, while `production-private-tmp.guard.json` has whole-pipeline exit 1
(12,418,596,864-byte sampled aggregate peak). The corrected comparison retains
the generated C, compiler command and 127 native link inputs, then recompiles
both candidate and control from one frozen preprocessed input.

Earlier unsuccessful attempts remain in the evidence directory: the bounded
preallocation check failed before compilation (`production-retry.json`), one
build was interrupted by the 17:34:22 MSK host reboot (no exit status), and a
post-reboot build lost a shared temporary object directory (exit 1 after
170.71 seconds). These attempts receive no production validation credit.

## Measurement boundary

`VOX_MEASURE_NATIVE_SUBMISSION=1` reports
`navigation_to_first_native_layer_submission` and
`document_install_to_first_native_layer_submission` from the existing Cocoa
submission callback. These finish after the rendered image reaches
`layer.contents` and its transaction is submitted. They do not measure physical
display scanout. The older `*_first_document_paint` draw-tail endpoint remains
separate: returning from V drawing can precede Cocoa submission.
The native-only flag leaves detailed phase/style profiling disabled.
`LADYBIRD_DEBUG_TIMING=1` also enables these endpoints, but enables profiling
and is reserved for the independent eligibility/diagnostic run.

The harness also timestamps receipt of the native-submission log from process
launch. This includes startup and log delivery, so it is an upper-bound receipt
measurement rather than an internal engine timestamp. It checks that moving
filter preparation before navigation also helps the complete startup path.
Whole-process screenshot/exit duration is recorded separately.

The existing document-submission state tests cover current installation and
navigation identity, exactly-once reporting, stale frames and independent tabs.
Their four cases passed during this investigation; raw logs and guard exits
are in `Build/urr-load-20261026-150653/submission.log` and
`validate.guard.json`. The latter also retains an unrelated failed build setup;
it is not a whole-pipeline pass.

## Validation workload

The private archive is replayed at its original HTTPS URLs through a local
CONNECT proxy and private TLS CA. Outside network access is denied. Each trial
uses a fresh process, an empty settings profile, a fresh resource-cache copy,
JavaScript enabled and a 1024 by 768 CSS-pixel viewport.
`LADYBIRD_SCREENSHOT_SCALE=2` explicitly selects device-pixel ratio 2 and a
2x capture; comparisons use the cropped document viewport at logical size.
Captures use the normal two-second delay for stable final pixels; the native
submission timestamp is recorded at the earlier first document submission.
A later screenshot does not establish the contents of that earlier frame.
Archive digest:
`8c536761e0df95512bc77ac046c52a128becde4b6a08e0baea0a0216cba310ce`.
The archive contains private page data and is not committed.

Raw commands, generated compiler inputs, executable/library identities, host
load, logs and captures are retained privately (directory mode 0700) in
`Build/urr-load-20261026-150653/`.
`diagnose.py`, `offline-replay.py`, `paired.py` and `matched.py` in that directory
record the exact local harness. All expensive work runs under the repository
memory guard; focused runtime children have a 3 GiB limit.

A matched control uses the candidate's frozen preprocessed C and captured native inputs,
with only the early filter-preparation function returning immediately. Request
filtering remains lazy and enabled in the control; its startup thread returns
immediately. This isolates the change
from concurrent edits elsewhere in the checkout. An independent eligibility
run precedes four control/candidate pairs, alternating order so each build
runs first twice. Each timed capture must match the independently identified
eligibility image exactly; every pair also compares the document pixels.
Timed trials enable only native submission timing and reject detailed
phase/style profiling.

The corrected matched run failed before compilation when the main volume ran
out of space (`frozen-validation.guard.json`, actual child exit 1). Its log and
command are retained as `frozen-candidate.*.disk-full`. Verified duplicate
generated C was replaced with a hard link; private compiler scratch moved to
the existing temporary test volume. Two subsequent queued CLI attempts ended
before execution; their empty guard reports are not results. The current retry
runs independently of the CLI session, with its command, PID and log recorded in
`socks-resume-20261026-212904.start.json`. It remains queued behind the shared
guard; no matched performance result is available yet. The successful production
build and focused tests above do not establish a load-time improvement.

## Access limitation

Initial live checks received HTTP 403 (Vox's available proxy route and a fresh
Brave direct profile); a Brave SOCKS attempt timed out. Those are access
failures, not page-load measurements. Archived Brave FCP and full-load timings
use different transport and endpoints from native layer submission and cannot
establish parity. Earlier archived diagnostics also used the default logical
screenshot device-pixel ratio 1 and do not supply matched comparison credit.
The fresh live check launches the preserved candidate bundle directly, recording
its PID and executable hash; it does not reuse an already running application.
An independent local HTTP access check at 19:14:36 MSK on 2026-10-26 still
received HTTP 403 (`live-access-refresh.json`); it is not a browser benchmark.

The supplied SOCKS route, `socks5h://127.0.0.1:1337`, connected successfully
at approximately 21:08 MSK on 2026-10-26, but Reddit returned HTTP 403 with a
1,522-byte network-policy block page (`socks-access.json`). A separate HTTP
access check using the existing imported session at 21:35 MSK timed out during
connection establishment (`socks-session-access.json`, curl exit 28); it did not
receive the requested document. Neither check supplies browser timing credit.
Fresh Vox and Brave checks through this same route are queued before the
archived comparison. They test anonymous access and the existing imported
session separately, with fresh profiles and caches and without reusing running
browser processes. Private cookie values are excluded from logs and commits.

No scrolling or display-presentation claim follows from these load measurements.
