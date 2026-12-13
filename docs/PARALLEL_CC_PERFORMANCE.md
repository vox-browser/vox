# Single C unit vs `-parallel-cc` builds: page instruction counts

Recorded 2026-11-05 on the `OPTIMIZED_SITES.md` workloads that still have, or
could be given, a frozen page. Both builds compile the same generated C; only
the C compile differs:

- **single**: one clang unit with the production `-O3 -mllvm
  -inline-threshold=1500` flags (`sh build-prod-browser.sh --no-parallel-cc`).
- **parallel**: the default build, 33 units with `-flto=thin` and the same
  inline threshold at link time.

These prealloc builds optimize C directly; they do not pass V's literal
`-prod` option. Since November 6, `sh build-prod-browser.sh --prod` requests
literal V `-prod`, one C unit, and no custom C `-O3` or inlining options.
The allocator and native rendering backends retain their usual settings.
Its receipt records `c_compile.v_prod: true`. Automatic commit builds on macOS
and manual builds with `sh build-prod-browser.sh --prod --parallel-cc` request
literal V `-prod -parallel-cc`, with V's per-unit optimization defaults and
no LTO. Vox falls back to one C unit when the compiler cannot split its native
headers. The historical table below covers the custom C optimization flags,
and the literal-mode scrolling comparison is at the end of this document.

The main Vox process's own retired instructions at `capture_document_encoded`
(fresh launch through encoded document PNG), median of 7 alternating pairs:

| Site | single | parallel | Median change | Paired change (parallel higher) |
| --- | ---: | ---: | ---: | ---: |
| Hacker News homepage (archived) | 1.608B | 1.621B | +0.85% | +1.12% (7/7) |
| Lobsters homepage (frozen) | 4.973B | 4.977B | +0.09% | +0.27% (5/7) |
| CNN homepage (frozen) | 21.690B | 22.215B | +2.42% | +1.81% (6/7) |
| Wikipedia portal (archived 2026-11-05) | 4.204B | 4.220B | +0.38% | +0.45% (5/7) |
| vlang.io (archived 2026-11-05) | 25.522B | 25.558B | +0.14% | +0.24% (4/7) |

Whole-coalition counts (the `OPTIMIZED_SITES.md` scope, including the filter
helper) change by +0.68%, +0.40%, +4.93%, +0.43% and −0.13% at the median.
They are noisier: on several launches of both builds, two extra short-lived
tasks joined the app's resource coalition and added up to 13B instructions,
mostly in the first pairs after each site's replay server started. Excluding
those launches, CNN changes by +3.68% (6/4 trials) and Hacker News by +1.32%.
Vox's own count is unaffected by them.

Captured PNGs are byte-identical between the builds on Hacker News, Lobsters,
CNN and Wikipedia. vlang.io's capture varies between launches of either build
(three hashes occur in both). All 70 launches passed their content checks.

**Reading:** ThinLTO keeps the split build within about 1% of one unit on most
pages; the JavaScript-heavy CNN page pays about 2%. Use `--no-parallel-cc` for
maximum binary performance and whenever comparing with single-unit results.

## Build cost in retired instructions

The stages that differ between the modes, with the same staged compiler and
production arguments. Every process is counted: the V process, each clang call
and ld (two runs per mode, alternating):

| Stage | single | parallel |
| --- | ---: | ---: |
| V: parse, check, generate C | 152.2B | 201.5B |
| Compile generated C | 2,438.3B / 2,423.7B, one `cc1` | 838.6B / 827.7B in 33 units (largest 38.8B) + 12.0B / 13.0B shared-header preprocessing |
| Link | 4.7B / 4.5B | 2,232.5B / 2,221.3B, ThinLTO optimization and code generation |
| Two small native sources | 10.6B / 10.4B | 6.7B / 6.6B |
| **Total** | **2,606B / 2,591B** | **3,291B / 3,270B** |

The split build retires about 26% more instructions: ThinLTO repeats work per
module, and V's own count is about 50B higher. Its time advantage comes from the
critical path. The single build runs 2.43 trillion instructions in one
single-threaded `cc1`, which took 318 s even on a quiet host (load 9). The split
build's largest unit is 38.8B, and its ThinLTO link spreads 2.22 trillion
instructions over the cores: 379 s of CPU in 34 s (load 10–25).

The counts are per process. A child's instruction count is not added to its
parent's when it exits, so a wrapper reads each process's final hardware counter
before reaping it. In the runs that hit the cache, the counted processes cover
98.6–98.9% of the build tree's CPU time; the rest is the wrappers' own
startup. To count `cc1`, compiles run it in-process (`-fintegrated-cc1`), and
multi-job clang calls run the driver's own job list; the xcrun `/usr/bin/clang`
stub (about 30M instructions per call) is bypassed. Two of the four runs missed
V's native-object cache because other sessions changed native inputs. Their
object compiles are excluded, and V's count comes from the runs with cache hits;
earlier `time -l` readings of the V process agree (151–152B single, 201–217B
parallel). Evidence:
[instruction counts per process](performance/parallel-cc-build-instructions-20261105.json).

## Build time

### Literal production builds with the native-header patch

The current V driver keeps programs with quoted application headers in one C unit.
Vox's cached V build carries the native-header checks from V commits
`4835527753`, `4032303d32`, and `57cb0da449`, ported to V source revision
`edda834b92`. The checks preprocess the owner and shared units, reject
replicated mutable state, and keep functions using owner-only definitions in
the owner unit. Vox shares timer, tab watcher, and Wasm stack state across the
units. The staged UI2 audio implementation and path caches stay in the owner.

The timing uses the macOS production recipe in private stages, with
`VOX_BUILD_SUPERVISED=1`, `VOX_BUILD_BACKEND=c`, `VOX_BUILD_V_PROD=1`, and
`VOX_BUILD_C_MODE=parallel` or `single`. Both use the same prepared V binary,
Apple Clang 21.0.0, and the default preallocation runtime. The guard measures
`sh build-prod-browser.sh` through bundle signing, including dependency and
ad-block worker preparation. Each build has the usual 12 GiB guard. Each
startup smoke check launches a fresh process and profile under the 3 GiB guard.

The parallel build starts at 09:08:07 on the 18-core host. It compiles and
links 33 browser C units in 129.88 s and completes the guarded build in
388.98 s with a peak of 10.23 GiB. Build, signature verification, and startup
smoke all exit 0. The cold compiler preparation is outside that timing and
takes 148.98 s in a separate guarded run.

The first single-unit control exits 1 after generation because the private
harness omitted its supervisor receipt. The corrected control verifies the
same source fingerprints and reaches LTO. Its 900 s benchmark timeout stops
the link, with guard exit 125 and child exit 137. The host's one-minute load
rises above 150 during that link. The parallel build's one-minute load is
53.37 at entry and 79.18 at exit. These are observed wall times on a shared
host with variable contention. The parallel run finishes in less than 44% of
the time the corrected single-unit run has already spent at its timeout.

The single-unit objects are retained before the timeout and linked again with
the same linker arguments under the production 2700 s timeout. The restarted
link takes 605.25 s with one-minute load of 150.85 at entry and 154.83 at exit.
The link, packaging, signature verification, and fresh startup smoke all exit
0. The single-unit executable SHA-256 is
`3be2d3fe3165ff20c29481b849a3b3cff39aadecdf46295e28ea35bbc8555f79`.
Both bundles contain the same AVIF library (SHA-256
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`).
The restarted link verifies the control output after the timeout.

The timed checkout's production input hash is
`1ed4e987674f34d2e6eecf51e891e8040d17dbf8d0e357ef083152888215caa0`.
The prepared compiler SHA-256 is
`fa043e9626c5bfa8c98bfdb1e4701719e52b91da9dce3a129db48fd50551fb8a`,
and the signed parallel executable SHA-256 is
`ee3f880f31ffc36e9273d5b128308031587dc86e70a3ff55f38cd4f48e90bda9`.

### Literal production builds and Hacker News first render

Measured on 2026-11-30 on the shared 18-core macOS host. Each mode ran the
full supervised `sh build-prod-browser.sh` recipe in a private staging directory,
with the C backend, literal `-prod`, preallocation, and a warm compiler cache.
Build wall time runs through bundle signing. The production input fingerprint
was `7fbd6e42a0c808f2ee83b1f4640647d2e573b5d809e4ec533d99e3dab537ffb3`
at `453a7ef2e` plus working-tree changes. Both builds used the same prepared V
binary, Apple Clang 21.0.0, AVIF library, and ad-block worker.

| Mode | Full production build | HN navigation to first native layer submission, median (range) | HN document install to submission, median (range) |
| --- | ---: | ---: | ---: |
| `-prod`, 1 C unit | 1,160.58 s | 919 ms (620–1,074 ms) | 513 ms (378–559 ms) |
| `-prod -parallel-cc`, 33 C units | 749.28 s | 761 ms (671–1,034 ms) | 477 ms (386–609 ms) |

The parallel build took 35.4% less wall time in this pair. One-minute load
went from 99.78 to 134.36 for parallel and from 140.85 to 54.09 for single.
Build guard, signature, and fresh startup smoke checks all exited 0. Build
peak sampled RSS was 7.36 GiB for parallel and 6.13 GiB for single.

Seven pairs of fresh browser processes alternated which build went first.
Both modes replayed the archived Hacker News home page over loopback HTTP
with JavaScriptCore, author scripts enabled, private empty profiles and
HTTP caches, and a 1024×768 CSS viewport at 2× scale. OS filesystem and shader
caches were retained. `VOX_MEASURE_NATIVE_SUBMISSION=1` and
`VOX_PROFILE_INSTRUCTIONS=1` enabled the native submission timer. It stops
when Cocoa submits the first document image to its layer, before the separate
screenshot check. That check used the unchanged reference, a 2 s settling
delay, and an audit of all 30 story IDs. All 14 captures matched the reference
pixel for pixel and all browser and guard exits were 0.

Navigation timings by pair in milliseconds were 974, 680, 924, 919, 620,
1,074, and 685 for single, and 925, 671, 1,034, 734, 680, 1,027, and 761
for parallel. The parallel result was lower in four pairs, with a median
paired difference of −9 ms. With overlapping ranges and one-minute load
from 45.40 to 54.00, the trials show no consistent render-time advantage.
The executable SHA-256 values were
`bf98340fc15f02c9291c6625f4ce56a303b52bc104612166103e6a2071d1072b`
for single and `0c210aa7f58ca8ab6c51ab254837f6eb6343d6da9ab7983c7c97685730eb1a8f`
for parallel.

### Earlier custom C optimization builds

The same stages timed, alternating on the shared 18-core host (load 93–170):

| Run | Mode | C generation | C compile + link | Total | CPU | Peak RSS |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| p1 | parallel | 159 s | 316 s | 476 s | 592 s | 4.5 GB |
| s1 | single | 124 s | 895 s | 1,019 s | 473 s | 9.4 GB |
| s2 | single | 25 s | 589 s | 614 s | 470 s | 9.0 GB |
| p2 | parallel | 40 s | 183 s | 224 s | 594 s | 4.5 GB |

The split compile and link is 2.8–3.2× faster and the whole stage 2.1–2.7×
faster in neighbouring runs; it uses about 25% more CPU (ThinLTO and repeated
header parsing per unit) and half the peak memory. Its advantage depends on free
cores: on 2026-11-04 the ThinLTO split compile took 136 s (load 32–68) against
370–432 s for one unit (load 12–63), and 51–63 s without LTO. The remaining
production steps (Rust, Skia/Graphite libraries,
ad-block helper, signing) are the same in both modes. Raw timings:
[build-time evidence](performance/parallel-cc-build-time-20261105.json).

## Method and limits

- One V generation (V branch `parallel-cc-native-headers` at `57cb0da449`,
  prealloc runtime) of vox2 `d4bb0d8d8` plus the shared working tree; the full
  C (SHA256 `e8a4a174…`) was compiled both ways. The bundles differ only in
  `Contents/MacOS/Vox`.
- Fresh process and private empty profile/cache per launch, 1024×768,
  JavaScriptCore, 5 s settle, replayed responses only. Wikipedia and vlang.io
  use new archives because their earlier fixtures were deleted. Old Reddit is
  not measured: its fixture is gone and the live page redirects to login.
- Differences from the site reports: no Brave trials, cold caches (the CNN and
  Lobsters reports used warm cache templates), and the endpoint stable-task-set
  ownership audit is off because cold-cache helpers start and exit during
  capture. These are build-to-build comparisons, not new Brave ratios.
- Host load averaged 45–100 (other sessions); alternation balances it.

Evidence: [per-trial counts and identities](performance/parallel-cc-ab-20261105.json),
[driver, analysis and receipts](performance/raw/parallel-cc-ab-20261105.tar.gz).

## Literal `-prod` versus `-prod -parallel-cc`: vlang.io scrolling

Measured November 6 with GPU scrolling enabled in both modes. Both V
generations consumed the same verified 4,638-file source/header closure.
Single-unit `-prod` uses `-O2 -flto -mllvm -inline-threshold=75`; the actual
33-unit parallel plan uses V's per-unit `-O2`/`-O3` defaults without LTO.
No custom ThinLTO or inline-threshold-1500 options are added.

Seven alternating counter pairs, with 600 precise native wheel inputs per
fresh process, give these medians for the main process (all threads):

| Mode | CPU time, ms | Retired instructions | Scroll-changing publications |
| --- | ---: | ---: | ---: |
| `-prod` | 5,288.52 | 35,139,338,700 | 534 |
| `-prod -parallel-cc` | 5,166.39 | 39,558,848,211 | 496 |

Single-unit instructions are lower in all seven pairs, with an **11.2% lower
median total**. Input coalescing produces fewer publications in the parallel
runs. Normalizing each trial by its scroll-changing publications gives median
CPU costs of **9.85 versus 11.09 ms/publication**, and **67.12M versus 82.02M
instructions/publication**. Those are 11.2% and 18.2% lower for single-unit
`-prod`. These normalized costs include background/media work in the main
process; they are not isolated render costs.

Separate unprofiled timing pairs show mixed wall-time changes:

| Pair | Mode | Mean updateLayer, ms | Scroll publications/s | Interval median / p95 / max, ms | Over 16.67 ms |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | `-prod` | 9.83 | 82.32 | 8.79 / 25.47 / 99.83 | 15.2% |
| 1 | `-prod -parallel-cc` | 10.15 | 70.78 | 10.82 / 28.28 / 182.55 | 27.5% |
| 2 | `-prod` | 12.99 | 68.18 | 10.27 / 37.35 / 155.29 | 22.6% |
| 2 | `-prod -parallel-cc` | 12.17 | 71.64 | 9.29 / 33.88 / 102.56 | 22.1% |

This establishes an observed instruction-efficiency difference, with no
consistent wall-time win in these trials. Smooth 60 fps remains open.
Publication throughput uses the entire first-to-last actual input window and
does not measure physical display scanout.

The workload is a 42-response original-origin vlang.io replay, including its
video, at 1708×953 document pixels and 2× backing. Each run uses an empty private
profile/cache, automatic script policy, ten seconds of settling after the
matching title, and nominal 120 Hz delta-8 input reversing every 150 events.
OS filesystem/shader caches are retained. All 20 final trials complete 600
inputs and exit normally. Separate GPU diagnostics observe 2,224/2,508 GPU
draws during the input/publication period, with maximum channel error three
in both modes. The 18-core host's one-minute load ranges from 6.37 to 13.25.

CPU counters cover first wheel dispatch through completion of both the last
dispatch and its first publication. Startup, settling, child processes, GPU
execution and outside services are excluded. Raw legacy `user_ns`/`system_ns`
fields contain Mach ticks; the derived report converts them with the measured
125/3 ns timebase. Calibration against `CLOCK_PROCESS_CPUTIME_ID` agrees to
0.0023%. Raw summaries are retained unchanged. The reader is fixed, and all
45 precise-scroll tests pass, including a native CPU-clock scale check.

The final cohort holds the canonical bundle's publication lease and changes
only its V executable. Shared native publications between build attempts
updated the renderer; the final cohort pins the same newer installed renderer
for both variants and verifies its loaded identity and GPU parity. This is a
comparison of V executable modes with one common renderer. The original
signed executable is restored byte-for-byte after both controllers. Rejected
source/build attempts, the corrected buffered-log analysis failure, original
counter data, all input/publication timestamps, identities and exits remain in
the [report](performance/vlang-literal-prod-compare-20261106.json) and
[raw evidence](performance/raw/vlang-literal-prod-compare-20261106.tar.gz).
