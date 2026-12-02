# Dota 2 patch 7.42a scrolling

The live page stalled while Vox sent empty CSS filter layers to Core Image.
Vox now checks the entire isolated bitmap before running a single blur or drop
shadow. An empty bitmap can be discarded. A nonempty source keeps the full
filter path, including content outside the destination clip that can cast a
shadow inside it. Focused output comparisons are pixel-exact. Live scrolling
still has long frame gaps. [Dota 2 patch 7.42a](https://www.dota2.com/patches/7.42a)

## Live baseline

Two fresh launches used direct live HTTPS, private empty profiles and HTTP
caches, retained OS caches, automatic JavaScript policy, and a 1024×768
document viewport at backing scale 2. A startup probe requested redraws until
the patch title appeared to get past the earlier script wake bug in this
bundle. Input started ten seconds after the matching title. A separate audit
confirmed the patch document at complete readiness, JavaScriptCore executing
in its native context, and 15,620 UTF-8 bytes in the rendered React root.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing publication gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 0.28 | 1,818 / 1,916 / 1,916 ms | 2/2 | 240 / 5 | 33.87 Hz | 3,154 / 266 ms |
| 2 | 0.32 | 1,430 / 1,435 / 1,435 ms | 2/2 | 240 / 5 | 38.26 Hz | 2,046 / 1,342 ms |

The probe sent 240 precise wheel events at a nominal 60 Hz with delta 8,
reversing every 80 inputs. The endpoint is completed native frame installation
after the outer view paint. Rates count scroll changes over the whole input
window of 7.057 and 6.248 seconds. Physical display scanout was unmeasured.
The 18-CPU host's one-minute load was 49.08→63.17 and 63.17→52.74.
Both browser and driver exits were 0. The shared baseline guard exited 0
and peaked at 2,048,557,056 bytes against its 3 GiB budget.

```sh
VOX_TEST_WINDOW=1 MallocSpaceEfficient=1 sh tools/run_v_tool.sh run_memory_bounded \
  --lock "$job/live.lock" --report "$job/live-guard.json" --limit-gib 3 -- \
  python3 tools/measure_precise_scroll.py \
  --output "$job/native-1" --url https://www.dota2.com/patches/7.42a \
  --require-title 'Dota Patch Notes - 7.42a' --script-policy automatic \
  --width 1024 --height 768 --inputs 240 --delta 8 --reverse-every 80 \
  --settle-seconds 10 --timeout 32 \
  --network-policy 'Direct live HTTPS, empty private HTTP cache and profile, OS caches retained' \
  --insert-library "$startup_probe"
```

The single-unit C production build was based on `4b4019fcc`. Its executable
SHA-256 was `dc25eab492d3658b87caab0ba56e9c7021ab1573b18822fc95477c88b4f534af`.
The AVIF helper SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.

## Diagnostics and checks

- The 12 ms stack probe filled its 1,024-sample buffer and dropped 154 samples.
  Its browser exited 0 and its driver rejected the timing. In the captured
  portion, 661 snapshots were in CSS filter completion and 426 were in its
  rendering path. Raster logging separately showed complete replay during
  large image-driven damage followed by scroll-raster reuse. Shadow and
  background drawing still appeared in slow reused frames.
- A shorter 120-input run logged 172 single-operation Core Image renders of
  2048×1760 pixels during scrolling. A separate caller-checked bitmap probe
  found 172 all-zero inputs of that size in its scrolling window. The
  bitmap-probe browser and guard exited 0. Its driver rejected timing because
  too few publications fell inside the input window. The stack and bitmap
  traces are diagnostic.
- Existing tight-input, sparse-input and color-filter-cache switches produced
  no compact input in their sampled scroll windows. The three browsers
  exited 0. The driver rejected their timing because each sampled too few
  publications. Cropping prototypes changed rendered pixels in the drop-shadow
  fixture and were discarded.
- The focused native fixture passed 160 pixel-exact frame comparisons in
  each of the optimized and ASan/UBSan runs. It verified 56 avoided Core Image
  submissions per run, including eight blur or drop-shadow submissions. Both
  runs used the 3 GiB guard and exited 0.
- The existing drop-shadow color fixture passed all 3,072 comparisons.
  The filter source fixture passed ten exact comparisons, the SVG turbulence
  checks, and 200 filtered Retina frames with a 673,513,472-byte peak RSS.
  Both fixtures and their 3 GiB guard exited 0.

## Browser memory

A fresh window on the `4b4019fcc` build reached 1,923,502,760 bytes of sampled
physical footprint at 25.12 seconds. The median was 1,318,506,912 bytes at
62–72 seconds. The window used the live baseline's network, scale and profile
settings. Fourteen native page-up and page-down events ran from 23.33 to 38.61
seconds, followed by idle time. `proc_pid_rusage` sampled the browser process
tree from launch through 73 seconds. The endpoint capture confirmed complete
readiness and the same 15,620 bytes of React-root text. Browser, driver and
memory guard exited 0. The guard's sampled sum of RSS peaked at 2,038,661,120
bytes. The guard measures resident size and can count shared pages twice.

A separate mapping trace matched `mmap` addresses from callers in the Vox
executable to dirty mappings in a 12-second `vmmap` snapshot. Around 330 MiB
was first allocated in shadow rasterization, including around 165 MiB whose
mapping began at the four-channel float mask allocation. The arena can reuse
mappings after their first allocation, so the trace identifies allocation
sites. A diagnostic reload reached a second document parse and then exited
139 in nested JavaScriptCore XHR header handling. The driver and guard exited
0. The reload could not establish memory retention across reloads.

The rectangular-shadow compute pass now shares its Metal `R32Float` texture
with the paint shader. For the largest supported tile, this avoids a 16 MiB
CPU readback, a 64 MiB CPU staging array and a 64 MiB RGBA texture upload.
The original rectangular-card shadow pixel tolerance passed with and without
MSAA. The colored-shadow test also verified premultiplied channels on the
interior and the blurred edge. The rectangular shadow checks passed in the
default, `-prod -gc none`, and staged production `-prod -gc none -prealloc`
configurations and with Metal API validation enabled. The default run also
passed the blurred-shadow and pooled leaf-surface checks. An initial
`-prealloc` test with the unstaged compiler
exited 139 in `stbi` while loading the reference PNG. The staged production
rerun supplied the compiler and runtime used by the browser build. All checks
ran under the 3 GiB guard. Live memory with the texture change is pending.

## Follow-up scrolling baseline

The next completed single-unit `-prod` build, based on `4aad4baa6`, included
the parser wake and empty-filter fixes. Vox reached the patch title without
the startup probe. The same wheel command and conditions as above used a
40-second timeout and omitted `--insert-library`.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap | Peak sampled RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 28.74 | 17.17 / 111.44 / 319.62 ms | 79/140 | 240 / 225 | 49.07 Hz | 139.81 / 70.72 ms | 1,765,474,304 bytes |
| 2 | 28.92 | 16.99 / 106.31 / 323.42 ms | 80/143 | 240 / 236 | 48.34 Hz | 139.33 / 97.81 ms | 1,745,305,600 bytes |

The complete input windows were 4.871 and 4.944 seconds. The 18-CPU host's
one-minute load was 18.38→26.10 and 29.46→34.39. Browser, driver and guard
exits were 0 for both trials. The executable SHA-256 was
`2bf74b5de62aaf33a0b2e1c538bab9bda8afe89fecb8af683dd218d42e2b3849`.
The AVIF helper SHA-256 was unchanged and the adblocking worker SHA-256 was
`42b2b7c042058cc1fbff8025ea67f83922036683efd40b103050bac05097551c`.
The bundled changes and varying host load limit attribution across baselines.

An endurance diagnostic changed the wheel schedule to 3,000 inputs with a
reversal every 650 inputs. An audit nine seconds after launch confirmed
complete readiness, JavaScriptCore, the 1024×768 Retina viewport and the same
15,620-byte React root. The browser handled all inputs and completed 844
publications. It averaged 9.36 scroll-changing publications per second over
the 75.067-second input window, with a median interval of 126.91 ms, p95 of
180.19 ms, and maximum of 317.93 ms. Of 703 intervals, 605 exceeded 16.67 ms.
Input arrived at 39.95 Hz and the leading and trailing scroll publication
gaps were 153.81 and 73.04 ms. The 18-CPU host's one-minute load rose from
53.89 to 161.23 during this run. Browser, driver and 12 GiB guard exited 0.

The guard measured 2,044,674,048 bytes of peak RSS from launch. A separate
physical-footprint observer covered the final 41.64 seconds with 268 live
samples. Its observed peak was 2,227,933,936 bytes. The median for the first
33 samples was 2,027,409,920 bytes and the median for the last 33 samples was
2,085,245,608 bytes. The fresh Dota tab stayed below 5 GB in this diagnostic.

A separate stack sample on the same build used 240 inputs, delta 48, and a
reversal after 190 events. It sampled stalls at 17 ms and observed 19 stalled
frames with 949 snapshots and zero dropped samples or failures. Of the
snapshots, 397 included portable shadow replay and 192 included the float-mask
upload path that the texture change replaces. Another 170 were in the
empty-layer scan and 117 in tiled CSS gradient drawing. The browser, driver and
3 GiB guard exited 0. This instrumented run verifies the old shadow path was
active during scrolling.

## RAM target against Brave

The comparison uses the simultaneous sum of macOS task physical footprints
for an isolated browser process tree, including renderer and GPU helpers.
The settled result is the median of the final three seconds, twelve seconds
after the ready-document audit. The sampled peak runs from process launch
through that same endpoint. The sampler polls every 50 ms and can miss short
peaks or helpers that exit between samples. The 12 GiB guard measures RSS
separately to bound the job.

The first alternating diagnostic used fresh private profiles and HTTP caches,
direct live HTTPS, default content blocking and author JavaScript. It matched
the 1024×768 document viewport and backing scale of two. Brave used its CDP
viewport override and Vox used its native viewport. Vox's native audit and
Brave's CDP audit verified the patch title, complete readiness, visible
document, loaded fonts, and 133 patch image elements. Vox had 15,620 bytes of
React-root text and Brave's initial audit had 15,236 bytes. A follow-up Brave
audit had 15,620 bytes and matched Vox byte for byte after normalizing the
39 UUIDs generated in inline CSS class names. These live runs did not pin
server responses or compare final pixels.

| Browser and run | Settled footprint | Sampled peak footprint |
| --- | ---: | ---: |
| Vox 1 | 1,134,235,800 B | 1,566,118,736 B |
| Brave 1 | 393,453,512 B | 865,723,584 B |
| Brave 2 | 385,949,616 B | 888,922,008 B |
| Vox 2 | 1,251,397,808 B | 1,663,176,904 B |

The baseline Vox executable was from the single-unit C production build
based on `086d79a4c`. Its SHA-256 was
`4575782cafab004239ad56713933582762b7bc3f6806e876129c061e8e1cbfac`.
Brave reported Chromium `158.0.8127.42`. Each Vox trial ended with a deliberate
SIGTERM after sampling. Both Brave instances exited 0 via `Browser.close`.
The guard exited 0 and observed a peak 1,560,805,376 bytes of aggregate RSS.
One-minute host load at the start of the four trials was 5.30, 6.21, 5.68,
and 6.19 on 18 CPUs.

One Vox snapshot had 825.3 MiB of dirty anonymous memory. A probe on the
following production build (`f67d4df3e`, executable SHA-256
`dcbf80bcd447a22cccab9dec1709ca927f7fb7e773f21f825fd9ffda2fce382f`)
identified 638.6 MiB of cursor-used allocation in the native document arena.
The probe traced the allocations that currently owned each block, including
recycled blocks. Major growth sites included collecting measurement inputs
(62.7 MiB), flex measurement recording (57.1 MiB), and several line-box and
descendant snapshot copy sites. These figures attribute the filled blocks to
the caller that grew the arena and can include later allocations in those
blocks. The recycled-block pool itself held 16.9 MiB at that snapshot.

A diagnostic on that build disabled flex and grid measurement reuse with
`VOX_DISABLE_FLEX_MEASUREMENT_REUSE=1` and
`VOX_DISABLE_GRID_MEASUREMENT_REUSE=1`. It settled at 902,959,064 bytes and
peaked at 1,339,691,736 bytes with a complete patch audit. This demonstrates
the scale of the cache cost while the remaining footprint still exceeds the
Brave baseline. The production behavior must retain the layout algorithms
and document content. The comparison target remains open.

### Retiring flex and grid measurement storage

Flex and grid measurement inputs, rejection maps, and geometry snapshots now
share an arena owned by one layout pass. Committed layout copies the lines,
glyphs and other geometry it consumes before the pool releases its arena.
Temporary measurements can still reuse the same snapshot during the pass.
The recorded cache also avoids a duplicate copy of line-box data.

A second alternating diagnostic exercised the completed `-prod` build with
this change present in its compiled source. It used a minimum nine-second
readiness checkpoint in both browsers, then the same twelve-second settle
window. All four runs audited 133 image elements and 15,620 bytes of root
text. Their normalized content SHA-256 was
`58c17e85055d216d501de74d27b945582d45c17c1fd87d2408c9dc242d82c9da`.
The browser and driver exits were 0 in all four runs. The 3 GiB guard exited
0 with an observed peak 1,195,425,792 bytes of aggregate RSS.

| Browser and run | Settled footprint | Sampled peak footprint |
| --- | ---: | ---: |
| Vox 1 | 882,642,928 B | 1,329,320,664 B |
| Brave 1 | 404,586,536 B | 1,162,158,240 B |
| Brave 2 | 387,145,648 B | 886,202,192 B |
| Vox 2 | 891,588,568 B | 1,321,341,608 B |

The Vox median was 887,115,748 bytes, compared with 395,866,092 bytes for
Brave. One-minute load at trial start was 6.88, 8.90, 9.70, and 11.60 on
18 CPUs. The earlier Vox median was 1,192,816,804 bytes. Other bundled
changes and live network variation limit attribution of the 25.6% observed
difference. Vox still used 2.24 times Brave's settled RAM in the latest
diagnostic. This cohort covered load and idle.

Vox executable SHA-256 was
`e6de499528e972179c46e586aed7c1269ce07a7436bac4fc4e428a9b35fe7405`.
Brave executable SHA-256 was
`91891e4e395cb799e755f9ec5ee501f380560b4365959de0a15b5123ca0aacd5`.
The process-tree driver checked executable and runtime file hashes at each
launch and again after teardown.

The focused storage and flex baseline tests passed with preallocation,
with the measurement arena poisoned on retirement, and with `-gc none`
without preallocation. The C test driver hit the 12 GiB guard. The focused
runs used FastC with two generated `libjs.ExecutionContext` pointer
expressions corrected in scratch before Clang compilation. FastC's option
interpolation limitation blocked the broader geometry-oracle suite. On the
production build, the same arena-poisoning setting also passed a live run of
240 precise wheel inputs, completing 258 publications and exiting 0.
Its 3 GiB guard exited 0 and observed 1,305,624,576 bytes of peak RSS.

The remaining native document arena used 442.2 MiB in a separate candidate
trace. The runtime recycle pool held 111.9 MiB of address space, with about
2.6 MiB of dirty pages in an address-matched snapshot. The largest remaining
document growth sites were map backing storage, layout replay, and CSS
invalidation comparisons. The stylesheet syntax cache retained another
42.7 MiB of used arena space.

Unordered CSS invalidation comparisons now track the first 64 matched rule
positions in a word and use compact extra words for larger lists. The
focused preallocation test verified zero arena growth across 512 repeated
small comparisons. Both descendant and sibling tests verified that reversed
65-entry lists compare equal and that replacing a rule with a duplicate is
detected. The focused C-backend executable and its guard exited 0. The shared
production build still needs to publish this change before measuring its
effect on the live page.

## Follow-up with the CSS comparison change in production

The single-unit C production bundle at `8f0de4a0f` contains both the
measurement storage and the CSS comparison changes. Its executable SHA-256
was `3b23dceb917896c9fe16aa8d6b5485dfb53786ed4ef3d1cd07d8104777c4327a`.
The Brave executable and comparison method were the same as above. Each
audited document was visible at 1024×768, scale 2, with loaded fonts and 133
images. The test checked the complete 15,620-byte patch text with generated
UUIDs normalized. The settled value is the median sampled physical footprint
of the browser process tree over the last 3 seconds of a 12-second observation
after the readiness check. Each launch used live HTTPS, a fresh private
profile and cache, and retained OS caches.

| Earliest check | Trial order | Settled footprint | Sampled peak | Browser exit |
| --- | --- | ---: | ---: | ---: |
| 9 s | Vox 1 | Incomplete patch, 5 images | — | −15 |
| 9 s | Brave 1 | Incomplete patch, 5 images, hidden | — | 0 |
| 9 s | Brave 2 | 385,621,912 B | 801,104,680 B | 0 |
| 9 s | Vox 2 | 834,523,048 B | 1,288,278,696 B | 0 |
| 23 s | Vox 1 | 934,023,176 B | 1,366,266,632 B | 0 |
| 23 s | Brave 1 | 333,570,160 B | 886,464,504 B | 0 |
| 23 s | Brave 2 | 329,899,952 B | 851,255,216 B | 0 |
| 23 s | Vox 2 | Missing item and neutral item text, 133 images | — | −15 |

Both drivers and guards exited 1 because of the rejected trials. The
respective 3 GiB guards observed peaks of 1,154,695,168 and 1,240,727,552 B of
RSS. One-minute load at launch ranged from 32.79 to 54.24 on the 18-CPU host.
The successful pairs remain useful diagnostics and both still favor Brave on
settled footprint. A separate 23-second diagnostic with the stylesheet rule
cache disabled omitted the same item text, so it provided no matched memory
estimate. Its browser exited −15 after rejection and its guard exited 1.

A separate successful allocation trace at 38 seconds showed 402.8 MiB used
in the native document arena and 42.7 MiB of cached stylesheet syntax. Large
document-arena growth sites included the compact DOM bridge's element
response and attribute maps, and line boxes copied from measurement results
into committed layout. The trace samples the allocation stacks where each
arena block grew. Other allocations can share those blocks.

`08729cfc0` limits the stylesheet rule cache to 16 MiB of retained arena
capacity. Cached syntax still converts to independent CSSOM objects, and
over-budget trees still go through ordinary conversion. Its focused
C-backend tests passed normally and with the syntax cache arena poisoned.
`b2d54c0b1` shares the previous pass's published line boxes when replaying a
measurement produces exactly the same lines. Focused FastC tests passed
normally and with the measurement arena poisoned. The tests verified that
changed line boxes survive arena release and that later writes detach from
shared lines. The FastC test used the same scratch compiler workaround
described above.

`e402b6490` gives individual compact element query responses a temporary
workspace. The response graph and encoded JSON stay live through the
JavaScript copy. Element identities, attributes, and lazily initialized
control models keep their native owners. After FastC rejected an existing
script test expression, the focused C build and both runtime checks passed.
The second runtime check poisoned the reply workspace on retirement. The
measured production bundle predates all three changes. Automatic rebuilds
are queued on the shared worker.

### Native scrolling on the measured bundle

Two fresh launches of the same bundle ran 240 precise wheel events at a
nominal 60 Hz with delta 8, reversing every 80 inputs. Input began 23 seconds
after the title matched. Both pre-input audits confirmed the full patch
text, 133 images, and the viewport and live network conditions above. Rates
use the full first-to-last input window and count only completed native
frame installations with changed scroll positions. The probe measures Cocoa
publications. Physical display scanout was unmeasured.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 35.28 | 17.57 / 71.89 / 228.15 ms | 87/152 | 240 / 249 | 55.47 Hz | 85.13 / 0.32 ms |
| 2 | 34.14 | 17.34 / 78.28 / 234.88 ms | 88/149 | 240 / 243 | 54.76 Hz | 95.95 / 17.16 ms |

One-minute host load was 43.11→43.00 and 42.68→42.91. Both browsers and
drivers exited 0. The 3 GiB guard exited 0 and peaked at 1,462,337,536 B RSS.
These trials show that the page still misses many frame deadlines after
loading. They establish baseline behavior for the later memory changes.

## Production build with the stylesheet cache cap

The single-unit C production bundle at `08729cfc0` includes the stylesheet
cache cap. Its executable SHA-256 was
`4812830ce1912f8bb86e16b97dd4af79b5070c1857201732ad53f1cccd0d26bc`.
The latest audited comparison retained the 23-second checkpoint, viewport,
profile, live network policy, process-tree sampler and 12-second observation
period above. The Brave executable and runtime hashes were pinned through each
trial. The content audit still required the full 15,620-byte patch text with
UUID normalization, 133 patch images, and matching title, visibility and
font readiness.

| Trial order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Vox 1 | 749,883,208 B | 1,197,756,928 B | 0 |
| Brave 1 | 334,323,512 B | 887,693,040 B | 0 |
| Brave 2 | 295,690,328 B | 858,595,416 B | 0 |
| Vox 2 | Missing item and neutral item text, 133 images | — | −15 |

The guard and driver exited 1 after rejecting the incomplete Vox run. The
guard observed 1,059,815,424 B of peak process-tree RSS with its 3 GiB cap.
The 18-CPU host's one-minute load at launch was 25.10, 17.05, 15.95 and
14.06. The complete pair places Vox at 2.24 times Brave's settled footprint.
Host load and other bundled changes prevent isolating the CSS cap's effect
from these live observations.

Native Fetch now uses a shared stream read request throughout body delivery
(`011b4c2a7`). Each Fetch consumer receives an independent byte array.
Native reads skip the extra Uint8Array and promise result used for
script-facing reads. Focused body and response handover
tests passed with preallocation. The XHR binding tests initially stopped at
`OPENED` because the fixture drained the HTML queue before delivering
`PendingResponse`'s deferred platform callback. All cases passed once the
fixture drained both queues. The production bundle measured above predates
this change.

Inline measurements and resolved grid-track entries now share the existing
layout-pass arena (`28550f04f`). Probes can reuse cached geometry until the
pass ends. Final layout takes ownership of promoted lines, glyph buffers,
and inline box values before the arena retires. Tests covered matching
previous lines, changed lines, intrinsic glyph ownership, inline box edges,
and independent grid track results. All four focused FastC test files
passed normally and with the measurement and probe arenas poisoned.

Committed subtree replay now shares rare geometry when its backing is
safe to share (`0058ec186`). A write through either state detaches it.
SVG path and grid data retain their copy behavior. The rare-state and
incremental-root tests passed normally and with the targeted arena
poisoning enabled.

`33efcc64d` puts XHR text decoding and the JSON reply in a temporary
workspace. The JavaScript binding copies the text before the workspace
retires. The focused application test reads a 160 KiB response five times
through `response` and `responseText`. It verified text equality and
native document arena growth smaller than one response body. Both
the normal C-backend runtime check and the check with input and reply
workspace poisoning exited 0. Standalone browserjs C compilation hit the
12 GiB guard, so the focused check used the production application's
module layout.

### Longer scroll on the stylesheet-cap build

Two fresh runs used the same viewport, scale and live content audit. Each
sent 720 native precise wheel events at 60 Hz, with delta 16 and a reversal
after input 540. The completed frames reached scroll position 13,791.5 CSS
pixels. These trials use a different workload from the 240-input baseline.
A 50 ms process-tree observer sampled physical footprint from process
discovery. It used receipt of the native scroll log markers to identify the
input interval. Peak footprint in both launches occurred during scrolling.

| Run | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap | Sampled peak footprint |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 13.32 | 59.75 / 93.94 / 2,079.96 ms | 166/170 | 720 / 416 | 56.35 Hz | 123.41 / 18.45 ms | 1,473,581,112 B |
| 2 | 15.25 | 53.79 / 83.22 / 2,159.39 ms | 187/197 | 720 / 466 | 55.65 Hz | 59.39 / 37.02 ms | 1,425,641,528 B |

The input windows lasted 12.759 and 12.920 seconds. Both browsers and drivers
exited 0. The guard exited 0 with a 1,448,312,832-byte RSS peak. One-minute
host load was 14.56→10.65 and 10.65→10.27. These fresh single-tab runs
peaked below the reported 5 GB and still missed most frame deadlines.

A separate 10-second macOS stack sample during the same wheel schedule
recorded 3,966 main-thread samples. It found 1,128 in CSS filter-layer
completion, including 644 in Core Image rendering, and 1,027 in portable
shadow drawing, including Metal readback. Linear gradient shading and
transformed image drawing accounted for another 641 and 524 samples.
The full patch audit, sampler, browser and 3 GiB guard passed. The sample
identifies active rendering work during the stalls. The throughput table
uses the two separate runs without stack sampling.

An injected diagnostic switched off Core Image intermediate caching for the
same browser's CSS filter context. The probe verified the context constructor
in Vox. One run missed the content audit with only five images. The complete
run peaked at 1,384,353,848 B during scrolling and published 7.81
scroll-changing frames per second. The respective one-minute host loads
were 49.47→85.28 and 85.28→103.90. Both browsers and precise-scroll drivers
exited 0. The audit wrapper and its 3 GiB guard exited 1 because the first
document was incomplete. The guard's observed RSS peak was 1,378,615,296 B.
The host load disparity leaves the cache setting's effect unverified.
[Core Image cache option](https://developer.apple.com/documentation/coreimage/cicontextoption/cacheintermediates?language=objc)

## Production build with temporary DOM replay tables

`ef8a858a2` releases the compact DOM bridge's key set and temporary element
tables after each replay batch. Elements and published bridge keys keep
document ownership. A focused preallocation test built tables for 512 keyed
lookups with the C backend and verified zero document-arena growth during
construction. The tests also passed with both replay workspaces poisoned.

The next single-unit C `-prod` bundle passed its startup check. Its executable
SHA-256 was `16c404942668946b797186d3133dba0a7dd84b200e355e7596b2f02966514caa`
and its AVIF library SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The build was requested at `9df057554`. The sealed compiler inputs and
installed executable included the replay table, element reply and XHR text
workspace changes already present in the checkout. The build and smoke
guards exited 0. Several previous attempts had failed source verification
or lost their sealed compiler inputs during shared build cleanup.

Nine SVG reftests on this bundle matched pixel for pixel. They covered
same-size image replacement, gradient removal and updates, stop reordering,
paint-server ID collisions, and inherited style changes. The screenshot
driver and 3 GiB guard exited 0.

### Live memory

Fresh Vox and Brave processes used private profiles and HTTP caches, retained
OS caches, and loaded the live HTTPS page directly at 1024×768 and scale 2.
The process-tree sampler read physical footprint every 50 ms from launch.
The settled value is the median of the final three seconds of a 12-second
observation after a content check at about 23 seconds. Brave reported
Chromium `158.0.8127.42` and retained the same executable hash as the earlier
comparison. The executable, framework, and helper hashes stayed fixed.

The audit requires 133 images and equality with the complete patch text
after replacing generated UUIDs. The first attempt mistakenly required word
boundaries and missed UUIDs in CSS class names. It rejected both Vox launches
and the first Brave launch at 15,620 raw bytes and 133 images. The other Brave
launch independently had five images. The browser exits were −15, 0, 0,
and −15 in that order. No launch in that attempt reached the settled
measurement. The driver and guard exited 1, with 1,057,914,880 B of peak
sampled RSS observed by the guard.

| Corrected audit order | Document at checkpoint | Settled footprint | Sampled peak | Browser exit |
| --- | --- | ---: | ---: | ---: |
| Vox 1 | Missing item and neutral item notes, 133 images | — | — | −15 |
| Brave 1 | Incomplete patch, 5 images | — | — | 0 |
| Brave 2 | Incomplete patch, 5 images | — | — | 0 |
| Vox 2 | Complete patch, 133 images | 744,804,240 B | 1,200,034,376 B | 0 |

The corrected driver and guard exited 1 after the incomplete documents.
The guard observed 1,074,888,704 B of peak process-tree RSS. One-minute host
load at launch ranged from 7.21 to 15.23 on 18 CPUs. The complete Vox
launch audited the page 23.17 seconds after launch and had 56 samples in its
settled window. This cohort supplies no matched Brave measurement. The
latest matched fixed-checkpoint comparison remains 749,883,208 B for Vox
and 334,323,512 B for Brave at settled footprint.

A separate pair allowed up to 65 seconds for complete text, images, and
fonts. Vox wrote an audit every four seconds. Brave started sampling content
at 23 seconds and could check every four seconds thereafter. Both were
complete at the first checkpoint, about 23.01 seconds after launch. The
profiles, browser identities, process-tree sampler and 12-second observation
were unchanged. The different audit schedule makes this a separate
diagnostic.

| Diagnostic order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Brave | 318,480,472 B | 845,308,040 B | 0 |
| Vox | 732,450,728 B | 1,169,199,736 B | 0 |

Both audits matched the complete document. The settled windows contained 55
Brave and 56 Vox samples. One-minute host load was 7.03→5.58 for Brave and
5.58→5.29 for Vox. The driver and 3 GiB guard exited 0 and the guard observed
1,041,989,632 B of peak RSS. Vox used 2.30 times Brave's settled footprint
in this pair.

### Sustained native scroll

Two fresh launches passed the same document text and image audit. The
precise-input probe started after a 23-second settle with the patch title.
Each trial delivered 720 native vertical wheel events at nominal 60 Hz,
delta 16, with reversal after input 540. Both reached scroll position
13,791.5 CSS pixels. Throughput uses changed scroll positions in completed
native frame installations after outer view paint, over the entire input
window. This endpoint cannot measure display scanout.

| Run | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 17.05 | 48.35 / 72.79 / 2,151.94 ms | 204/215 | 720 / 482 | 57.02 Hz | 60.16 / 33.55 ms |
| 2 | 15.19 | 55.02 / 85.65 / 2,112.33 ms | 183/194 | 720 / 456 | 56.29 Hz | 64.54 / 19.96 ms |

The input windows lasted 12.609 and 12.774 seconds. The browsers, both
drivers, and the 3 GiB guard exited 0. The guard observed a peak
1,428,291,584 B of process-tree RSS. One-minute load was 5.81→5.72 and
5.72→7.12. Most scroll-changing intervals exceeded one 60 Hz frame budget.
The schedule can reach the bottom before reversing. The table's maximum
interval measures changes in scroll position and includes that stationary
time, as the later trace confirms. Host load and bundled changes differ from
the previous trials, so the throughput difference has no engine attribution.

A separate candidate rendered clipped output rectangles for single Gaussian
blurs and drop shadows with the full source available to Core Image. The
exact native pixel assertion failed in both the optimized and sanitized
fixture. The candidate was reverted before publication.

### Memory map on the following production bundle

A fresh launch of the bundle requested at `a81f48c01` passed the complete
live audit. Its executable SHA-256 was
`b0a6ad63e5e6a11c8b835f92894a1e392f2d1c44ce03cde21fd86182fa74b1b9`.
It settled at 766,250,896 B and peaked at 1,213,026,888 B in the process-tree
sampler. A separate `vmmap -summary` snapshot at 35 seconds reported 476.2 MiB
of dirty untagged mappings, 108.0 MiB of dirty WebKit Malloc regions, and
23.3 MiB of dirty graphics-owned unmapped memory. The snapshot classifies
the mappings by VM tag. It cannot identify their owners within the engine.
Vox, `vmmap`, the driver, and the 3 GiB guard exited 0.

## Arena ownership and dataset replies

A separate probe on the same `b0a6ad63` executable tracked live V arena
block headers, including headers for recycled mappings. It matched the
allocator's caller address against the pinned executable and sampled the
live cursors at the 38-second sampling point. Both launches used private
profiles and caches and the same live page, viewport and scale as the
earlier memory comparison. A block's stack describes where it grew. Its
byte count includes subsequent allocations that share the block.

| Launch | Content audit | Native document arena used | Unscoped arena used | Browser / driver / guard exits |
| --- | --- | ---: | ---: | --- |
| 1 | Missing 384 bytes of item notes, 133 images | 357.95 MiB | 109.12 MiB | 0 / 1 / 1 |
| 2 | Complete patch, 133 images | 316.04 MiB | 108.97 MiB | 0 / 0 / 0 |

The complete launch had 292 document blocks with 323.41 MiB of capacity.
The probe tracked 110,415 header creations and 109,874 retirements, with
no dropped records. The 3 GiB guards observed 1,057,587,200 B and
1,073,315,840 B of peak RSS with the probe active. These runs describe
arena owners under instrumentation. The earlier process-tree footprint
comparison used separate runs.

Stylesheet conversion, CSS invalidation publication, and committed layout
replay grew the document arena. The complete launch included 7.00 MiB of
block use attributed to the stack building attribute snapshots for
`dataset` replies. Those attribute maps only need to survive the host's
copy into JavaScript.

`c7f907fc5` retires dataset request and reply storage together. Native
attribute names, values and mutations remain document-owned. Focused
tests covered repeated replies containing a large unrelated attribute,
live native writes, SVG attribute names, and deletion. Eight repeated
reads retained less than 8 KiB in the document arena. All tests passed
with the reply and request workspaces poisoned, and both C compile and
runtime guards exited 0.

`2093b2408` lets a fresh CSS rule cache grow its unpublished invalidation
match sets in place. An extension of an existing cache and the general
plan union retain their copy-on-write behavior. The focused fixture built
128 descendant and 128 sibling selectors with shared prefixes. It
retained 298,069 B with the unpublished path and 2,206,549 B with the
existing merge. Both produced the same dependency graph. Invalidation
workspace, subset union, and cache extension tests passed normally and
with temporary selector storage poisoned. The C compile and runtime guards
exited 0.

### Live comparison on the dataset bundle

The single-unit C `-prod` dataset bundle had executable SHA-256
`c4ba7ebc9356d98497cda34e851ee5fb00bc9c1718d2c889380cb337a42ff924`.
The sealed inputs and executable contained the dataset workspace. The
build started before the CSS invalidation change. Nine SVG reftests were
pixel-exact on the installed bundle, including same-size image replacement
and paint-server updates. The screenshot driver and its 3 GiB guard
exited 0.

A fresh Brave–Vox pair used the extended readiness protocol above. Both
browsers had 15,620 raw text bytes and matched the normalized text checksum,
133 images, the patch title, and the viewport at the first 23-second
checkpoint. The Vox AVIF library and Brave executable, framework and
helpers retained their previous hashes. The final windows contained 56
Brave and 57 Vox physical footprint samples.

| Order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Brave | 289,824,784 B | 845,373,480 B | 0 |
| Vox | 728,354,632 B | 1,182,732,872 B | 0 |

The driver and guard exited 0. The 3 GiB guard observed 1,380,139,008 B of
peak process-tree RSS. One-minute load was 65.49→63.86 and 63.86→54.54 on
the 18-CPU host. The RAM target remains open. This build contains other
engine changes and ran under higher host load than the preceding pair.

### Scroll boundary audit

Two full live runs on the dataset bundle used the previous 720-event
schedule with reversal after input 540. Both reached the bottom at
13,791.5 CSS pixels on input 416 and stayed there until input 541.
Each run published 238 completed frames at the same position between
those two scroll changes. The longest gap between completed frames
was 161.34 ms and 203.63 ms respectively. This corrects the earlier
interpretation of the roughly two-second gaps between position changes
as rendering stalls. The original timing measurements remain above.

| Run | Scroll publications/s | Median / p95 / max scroll interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 14.33 | 57.61 / 88.05 / 2,093.95 ms | 177/186 | 720 / 444 | 55.38 Hz | 66.67 / 82.66 ms |
| 2 | 9.86 | 85.97 / 148.98 / 2,089.34 ms | 130/138 | 720 / 388 | 51.38 Hz | 81.80 / 76.73 ms |

The input windows lasted 12.982 and 13.993 seconds. Both browser and driver
exits and the 3 GiB guard exit were 0. The guard observed 1,439,662,080 B
of peak RSS. One-minute load was 30.20→23.16 and 23.16→17.01.

### Scroll before reaching the bottom

The corrected schedule reverses after input 360 and keeps all other input
parameters the same. The dataset bundle's two fresh launches completed
the patch audit and reached 12,029 and 12,025 CSS pixels. Both stayed
above the page bottom of 13,791.5 CSS pixels.

| Run | Scroll publications/s | Median / p95 / max scroll interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 12.27 | 86.03 / 123.09 / 175.56 ms | 161/173 | 720 / 196 | 50.99 Hz | 103.80 / 184.94 ms |
| 2 | 10.56 | 98.99 / 143.69 / 208.41 ms | 138/151 | 720 / 170 | 50.30 Hz | 108.35 / 183.28 ms |

The full input windows lasted 14.100 and 14.294 seconds. The longest
intervals between any completed frame publications were 173.10 ms and
205.30 ms. One-minute load was 15.85→15.91 and 15.91→36.79. Both browsers,
both drivers, and the 3 GiB guard exited 0. The guard observed a peak
1,401,405,440 B of process-tree RSS. Most scroll-changing intervals still
missed the 60 Hz frame budget.

A separate run of the corrected schedule sampled the main thread during
frames that exceeded 75 ms. The complete live document produced 113 slow
frames and 577 samples, with no dropped samples or thread snapshot failures.
CSS filter completion appeared in 437 samples. Core Image rendering appeared
in 276 of those samples, and filter source import appeared in 73. These
counts describe the instrumented slow frames. The throughput table uses the
two runs without profiling. The browser, driver, and guard exited 0. The
guard observed 1,393,377,280 B of peak RSS and one-minute host load was
51.13→53.81.

### Live comparison with both memory fixes

The production build requested at `7c6562f89` included the dataset and CSS
invalidation changes. Its single-unit C `-prod` executable SHA-256 was
`4087f96569a5011531befbe58071b20ae101e6e83aeeaa002859e4b68e21c72f`.
The build and startup check exited 0.

The next readiness-controlled live pair used the same identity and content
checks. Brave and Vox both matched the entire patch at the first 23-second
checkpoint. Each settled window contained 56 physical footprint samples.

| Order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Brave | 384,589,888 B | 871,030,680 B | 0 |
| Vox | 707,432,312 B | 1,162,842,744 B | 0 |

Vox used 1.84 times Brave's settled footprint in this pair. The driver and
3 GiB guard exited 0, with 1,369,325,568 B of sampled peak RSS. One-minute
host load was 50.25→42.38 and 42.38→32.51. This bundle also includes
other engine changes, so these data do not isolate either fix's effect.

The class and `:has()` invalidation reftests matched their pixel references
on both bundles. The pseudo-class test differed from its upstream reference
by the same 1,875 pixels on both. The upstream comparison exited 1 on each
bundle. All three actual PNG files were byte-for-byte equal across the
bundles. The extra comparison using the prebuilt pixel tool aborted with
exit 134. Comparing the PNG bytes established the same-output check.

Two more live launches of this build completed the patch audit and ran
the corrected schedule. They reached 12,060.5 and 12,026 CSS pixels.

| Run | Scroll publications/s | Median / p95 / max scroll interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 10.79 | 97.00 / 140.12 / 198.06 ms | 145/157 | 720 / 177 | 49.43 Hz | 104.48 / 181.64 ms |
| 2 | 10.90 | 95.64 / 141.77 / 211.81 ms | 145/156 | 720 / 175 | 50.26 Hz | 94.10 / 190.52 ms |

The input windows lasted 14.546 and 14.305 seconds, with maximum gaps
between completed frame publications of 194.95 and 208.25 ms. One-minute
host load was 86.59→58.05 and 58.05→52.74. Both browser and driver exits
and the 3 GiB guard exit were 0. The guard observed 1,485,225,984 B of
peak RSS. Host contention and bundled changes limit timing attribution.
The scroll runs still show repeated missed frame deadlines.

## Completed bitmap input for spatial filters

`d28c30a42` passes the private bitmap of a completed single blur or drop
shadow to Core Image through immutable `NSData`. The data owns the bitmap
context until Core Image finishes with it. The filter renders the same full
extent as before and avoids the `CGImage` data-provider copy. This path
excludes backdrop snapshots and shared frame buffers.

The filter source fixture matched the copied path pixel for pixel in padded
RGBA and BGRA, in sRGB and Display
P3, after releasing the original context. Clipped blur and drop-shadow frame
publication also matched exactly. The ARC and manual-retain runs completed
200 spatially filtered Retina frames each with stable RSS after warmup. All
20 optimized and ASan/UBSan document-canvas cases passed. The filter source,
manual-retain and canvas jobs and their 3 GiB guards exited 0, with sampled
peak RSS of 777,748,480 B, 598,048,768 B and 891,174,912 B respectively.
[Filter source fixture](../tools/native_css_filter_source_test.m)

Four fresh launches of the same `-O2` manual-retain fixture tested the copy
switch in copied/direct/direct/copied order, with 200 frames per launch.
The 1280×900 canvas at backing scale 2 alternated blur and drop shadow.
Work began before frame 1 and ended after frame 200. Each fixture and the
3 GiB guard exited 0. The guard observed 584,204,288 B of peak RSS.

| Source | Elapsed | Sampled fixture peak RSS | One-minute host load at launch |
| --- | ---: | ---: | ---: |
| Copied | 4.957 s | 526,254,080 B | 37.32 |
| Direct | 5.248 s | 525,598,720 B | 35.53 |
| Direct | 5.151 s | 525,746,176 B | 34.29 |
| Copied | 6.204 s | 525,484,032 B | 32.66 |

The timings overlap and the peak differences are below 1 MB on this fixture.
The managed production build was still pending. The live scrolling effect
and the RAM comparison with Brave remain open.

### Live scrolling with and without the bitmap copy

The next single-unit C `-prod` bundle had executable SHA-256
`e9c5258ec283f042913e0f1dbfa7e0a4b19063ed1b75b7ee8107cd295816fb5e`.
Its frozen source receipt included `d28c30a42`. The AVIF library retained
the `ebde1494` hash above. The Adblock worker SHA-256 was
`8ef704b018d10aee3d88821378ba1baae27f6adde1c60e43c6411ece44e6f0d4`.

The separate `VOX_CSS_FILTER_STAGE_TIMES=1` launch used the same live page
and input schedule as the timing trials. It logged 376 direct imports of
2048×1760 single drop-shadow bitmaps between `SCROLL_POSITION` and the final
record dump, with zero before input setup. Filter completion in that span
totaled 4.102 seconds and the post-input tail was 0.262 seconds. The native
probe prints input records as a batch at completion, so their log positions
cannot isolate the tail. The accumulated time establishes that the direct
path ran during input. The browser and native driver exited 0. An initial
wrapper used the request commit instead of the frozen source commit and
aborted before launch. The next wrapper interpreted the batched input log
incorrectly and exited 1. The preserved diagnostic passed the full content
audit and its guard observed 1,410,662,400 B of peak RSS.

Four fresh unprofiled launches used the corrected 720-input schedule, with
`VOX_DISABLE_DIRECT_CSS_FILTER_BITMAP=1` on the copied trials. Each complete
patch matched 15,620 bytes of text, the normalized checksum, and 133 images
before scrolling. The viewport was 1024×768 at backing scale 2. The input
reversed after 360 events with delta 16. It began 23 seconds after the title
matched. The driver used direct HTTPS, fresh private profiles and caches,
automatic scripting, and retained OS caches. All trials stayed above the
bottom of the document.

| Source | Scroll publications/s | Median / p95 / max scroll interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Copied | 17.56 | 61.45 / 88.84 / 161.55 ms | 219/241 | 720 / 275 | 52.39 Hz | 64.47 / 0.27 ms |
| Direct | 19.56 | 52.71 / 80.00 / 133.97 ms | 229/250 | 720 / 285 | 56.24 Hz | 64.02 / 10.24 ms |
| Copied | 17.95 | 57.28 / 85.95 / 161.73 ms | 222/240 | 720 / 270 | 53.77 Hz | 67.76 / 0.17 ms |
| Direct | 17.95 | 57.77 / 85.42 / 163.86 ms | 219/242 | 720 / 276 | 53.34 Hz | 68.22 / 18.91 ms |

Throughput counts scroll-changing native frame installations after outer view
paint over 13.724, 12.784, 13.372 and 13.479 seconds of input. This endpoint
leaves physical scanout unmeasured. Maximum gaps between all completed
publications were 159.08, 131.78, 159.31 and 161.81 ms. One-minute host load
on 18 CPUs was 9.27→8.36, 8.50→7.45, 7.09→7.04 and 7.04→7.59. All browsers,
drivers and the 3 GiB guard exited 0. The guard observed 1,432,338,432 B of
peak RSS. The faster first direct trial did not repeat, and over 90% of
scroll intervals exceeded 16.67 ms in all four trials.

### Dynamic link stylesheet storage

A caller-checked V arena probe on the previous `4087f965` executable identified
296.81 MiB of document allocation cursors in 279 blocks, with 302.99 MiB of
capacity. The unscoped arenas used 108.41 MiB across 163 blocks. The 38-second
snapshot tracked 107,417 block header allocations and 106,902 retirements
with zero dropped or incomplete records. The main document owner was stable
between 27 and 38 seconds. The fresh patched-page launch passed the complete
audit and was terminated by the driver after the sample window. Browser,
driver and guard exits were −15, 0 and 0. The guard observed 1,100,693,504 B
of peak RSS. This diagnostic includes probe overhead.

One unscoped arena block grew while copying a script-inserted stylesheet to
the CSS bridge's process-wide cache. That stack identifies the allocation
that grew the block. Later allocations can share the block's bytes. The
browser already retained the response in its document session for late link
owners. `a00120094` lets fallback synchronization use that document-owned
text. It clears the fallback entry after a failed replacement and keeps
UTF-16 BOM decoding and the redirect base URL.

The focused CSS fixture verified that a 1 MiB response retains the same text
pointer in the fallback, stays invisible to a second document, and disappears
after a failed response. Browser integration exercised asynchronously supplied
and disk-cached script-inserted sheets. Both C-backend binaries passed with
preallocation and with arena poisoning enabled. Runtime guards exited 0 and
peaked at 24,608,768 B and 100,679,680 B. A first integration compile omitted
the prepared GG and UI2 modules and exited 1. The retried compile used the
browser's module overlays and exited 0. The scoped stylesheet change still
needs isolated same-build memory attribution.

### Live RAM on the stylesheet-response build

An initial Brave–Vox pair passed both content audits and both browsers exited
0. The shared bundle was replaced before the final hash check, so the driver
and guard rejected the pair with exit 1. The sampled settled and peak
footprints were 333,373,432 B and 867,753,904 B for Brave, and 749,260,664 B
and 1,192,464,920 B for the displaced Vox bundle. The guard sampled a peak
1,051,230,208 B of process-tree RSS.

The replacement single-unit C `-prod` bundle had executable SHA-256
`0737ebafdaf1a4203c80452b21a583040e9126d1b7da71183a63ba7b8ad477a2`.
The frozen generated C contained both the document-response bridge and
the native adapter call sites from the stylesheet change. Brave remained on
Chromium `158.0.8127.42`. The executable, native-library, framework and
helper hashes remained fixed in the rerun.

Both browsers opened fresh private profiles with direct live HTTPS and
retained OS caches. They audited the complete patch at 23.01 and 23.18
seconds respectively at 1024×768 and backing scale 2. The process-tree
footprint sampler took 55 observations in each final three-second window,
twelve seconds after the audit.

| Order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Brave | 331,981,008 B | 812,146,608 B | 0 |
| Vox | 733,122,424 B | 1,175,654,792 B | 0 |

One-minute host load was 4.22→4.29 and 4.29→4.51 on 18 CPUs. The driver and
3 GiB guard exited 0. The guard observed 1,095,204,864 B of peak RSS. Vox
used 2.21 times Brave's settled footprint on this pair. The bundle also
contains other engine changes, so the comparison measures total browser
memory on the live patch.

### SVG and grid layout geometry

`2b4e7ff2c` allocates grid track arrays and SVG geometry only for boxes that
use them. Ordinary positioned and flex boxes still retain their scalar
geometry. Grid array copies and published SVG path copies keep their
independent backing storage when a measurement arena retires.

A standalone fixture called the layout and allocator functions emitted by
the production C backend. The before and after compiler receipts were
`20261125-174702-1e7094d1` and `20261125-180110-c0f9257e`. Each fixture
created 1,024 ordinary rare records and cloned each record. Clang compiled
both at `-O0`. The record shrank from 872 B to 336 B. The arena allocation
cursor for the fixture fell from 1,802,216 B to 688,128 B.
The candidate produced the same result with arena poisoning enabled.
Both compiler inputs stayed fixed. The compile and execution guards exited
0 with sampled peak RSS of 4,102,586,368 B and 47,906,816 B respectively.

The V rare-state fixture also passed with FastC and Clang after correcting
two unrelated generated optional `libjs.ExecutionContext` casts in a
temporary C file. That backend reported zero arena bytes for the fixture,
so the allocation result above comes from the production C backend. The
ordinary C-backend test command exceeded its 12 GiB guard. The separate
production C fixture exercised the measured allocation and release path.

The single-unit C `-prod` bundle with the new geometry records had SHA-256
`85a440370b6dc773afdeb6213d63c9505e7ff7912b13698272671202cd1b55cc`.
The frozen generated C matched the candidate's layout implementation.
The next fresh pair used the same direct HTTPS, private profiles, viewport,
scale and content checks. Brave and Vox audited the complete patch at
23.01 and 23.13 seconds. The final three-second settled windows had 52 and
53 samples respectively.

| Order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Brave | 359,080,072 B | 866,443,448 B | 0 |
| Vox | 726,388,552 B | 1,165,824,584 B | 0 |

The executable, native-library and helper identities remained fixed. The
driver and guard exited 0. The 3 GiB guard observed 1,038,368,768 B of peak
RSS. One-minute host load was 5.64→5.29 and 5.29→5.03 on 18 CPUs. The
live comparison places Vox at 2.02 times Brave's settled footprint. It
includes other bundled engine changes and live network variation.

A separate fresh launch of the same executable stayed on the audited patch
without input for 100 seconds. Three-second windows ending at 35, 65, and
95 seconds yielded median footprints of 733,974,344 B, 733,990,728 B, and
733,990,728 B. The sampled peak was 1,168,970,096 B. Executable and library
hashes stayed fixed. Browser, driver and 3 GiB guard exited 0. The guard
observed 1,100,496,896 B peak RSS, with one-minute host load at 5.25→4.31.
This run covers a fresh tab through the first 100 seconds of its lifetime.

### Long-running session observation

An existing Vox process with almost twelve hours of uptime had
21,637,619,328 B of physical footprint. Its mapped executable inode was
different from the current bundle's inode. A read-only `vmmap -summary`
classified 19.7 GiB as dirty untagged memory across 11,012 regions. It also
reported 194.1 MiB of dirty WebKit Malloc and 110.8 MiB of dirty IOSurface
memory. The mapping check and its guard exited 0. A second physical sample
roughly two minutes later was 21,681,807,024 B. The process stayed running.
This observation measures a long-lived session and establishes neither its
loaded page nor the allocation owners within the engine.

A separate two-second, 5 ms stack sample recorded 296 main-thread stacks.
Of these, 289 waited in the event loop and five included a repeating timer
calling UI2 element rendering. The sampler and guard exited 0. The stack
sample measures active calls at that moment. Historical allocations cannot
be attributed from it.

### Tab-loading animation retention

`4debe2649` updates the existing UI2 AppKit vector path for each visible
loading tab. The frame geometry lives in a temporary arena. The native path
takes its own copy of the coordinates before that arena retires. The timer
still reconciles load completion through the regular chrome update.

The mounted AppKit fixture retained 2,256,000 B in the persistent arena
over 600 frames before the change and 0 B after it. The updated fixture
verified changing icon pixels, native control identity, and restoration
of the normal icon on completion. The browser integration fixture also
retained 0 B over 600 timer callbacks. It verified address and document
paint stability and timer stop and restart behavior. Both candidate fixtures
passed with `VOX_ARENA_NO_REUSE='tab loading vector'`, which protects retired
frame storage. All C-backend preallocation compile and runtime guards exited
0. The integration compile guard sampled 6,470,533,120 B of peak RSS and
its 3 GiB runtime guard sampled 51,576,832 B. The fixture reproduced a
specific source of growth during loading. The older session's historical
allocations remain unattributed.

### Live RAM before the animation fix

The fresh Brave–Vox pair used direct HTTPS, empty private profiles and HTTP
caches, retained OS caches, and a visible 1024×768 document at backing scale
2. Both audited the complete patch at 23.01 and 23.13 seconds with loaded
fonts, 133 image elements and 15,620 bytes of matching normalized React-root
text. Each final three-second window contained 51 measurements, ending
twelve seconds after the audit.

| Order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Brave | 324,378,568 B | 882,204,616 B | 0 |
| Vox | 731,991,928 B | 1,182,634,616 B | 0 |

The verified single-unit C `-prod` Vox executable SHA-256 was
`f55877b838c33d7a1d5ffedca5ef2bd64eab9d7851bb153f5235cb080cfc4efb`
from receipt `20261125-181318-8c447b81`. Brave reported Chromium
`158.0.8127.42` with executable SHA-256
`91891e4e395cb799e755f9ec5ee501f380560b4365959de0a15b5123ca0aacd5`.
Native libraries, frameworks and helpers stayed fixed. The driver and 3 GiB
guard exited 0. The guard sampled a 1,059,258,368 B peak RSS. One-minute
host load on 18 CPUs was 4.09→4.33 and 4.33→3.65. Vox used 2.26 times
Brave's settled footprint in this pair. The measured bundle predates the
animation fix.

### Live RAM on the animation-fix build

The shared worker published single-unit C `-prod` receipt
`20261125-182146-d7d3e0ef` with executable SHA-256
`f9c2c07f29c6e7efa43f38735cf65a67dcc56da8ffc6c79dd5bf05fd2e4905ca`.
The frozen generated C contains the scratch vector update and the timer
call site. The production compile and headless smoke guards exited 0.
Their peak RSS was 7,686,914,048 B and 102,563,840 B respectively.

A fresh pair repeated the same viewport, scale, network, profiles and
audit criteria. Brave and Vox passed complete content audits after 23.00
and 23.12 seconds. The final windows held 51 and 52 observations.

| Order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Brave | 330,555,312 B | 853,057,384 B | 0 |
| Vox | 729,141,064 B | 1,169,756,696 B | 0 |

Brave's executable, framework and helper identities remained fixed across
the two pairs. Vox's native helper and library were pinned within each
pair. The driver and 3 GiB guard exited 0. The guard sampled
1,030,389,760 B peak RSS. One-minute host load on 18 CPUs was 5.05→5.80
and 5.80→6.36. Vox still used 2.21 times Brave's settled footprint. The
spinner test measures allocations during loading. The live pair measures
the entire browser and includes other bundled changes and network variation.

### Native wheel scrolling on the animation-fix build

Two fresh launches used the same production executable and pinned AVIF
library and adblock helper. Separate private profiles and HTTP caches
used direct live HTTPS and retained OS caches. Each audit at 22.79 and
22.76 seconds confirmed the complete patch, 133 images, 15,620 bytes
of matching normalized text, and a 1024×768 viewport at backing scale 2.
The native driver waited 23 seconds after the title matched and sent 720
precise wheel inputs at a nominal 60 Hz with delta 16. It reversed direction
after 360 inputs.

| Trial | Scroll publications/s | Median / p95 / max scroll interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 22.90 | 43.97 / 67.50 / 118.64 ms | 276/300 | 720 / 336 | 54.88 Hz | 60.44 / 2.74 ms |
| 2 | 22.51 | 45.68 / 69.53 / 120.24 ms | 269/293 | 720 / 331 | 55.24 Hz | 60.78 / 9.03 ms |

Rates cover the full 13.102- and 13.017-second input windows. The endpoint
was completed native frame installation after outer view paint. Scroll
positions reached 12,092.5 and 12,062.5 CSS pixels and returned toward the
top. One-minute load on 18 CPUs was 6.17→6.44 and 6.44→6.39. Both browsers
and drivers exited 0. The 3 GiB guard exited 0 and sampled 1,358,151,680 B
peak RSS. Roughly 92% of scroll intervals in each trial exceeded the 60 Hz
frame budget.

The guarded driver ran `tools/measure_precise_scroll.py` with
`VOX_TEST_WINDOW=1`, `--script-policy automatic`, `--width 1024 --height 768`,
`--inputs 720 --delta 16 --reverse-every 360 --settle-seconds 23`, and
`--require-title 'Dota Patch Notes - 7.42a'`. It set the native audit delay
to 22 seconds. These are two observations of the published build under live
conditions. Isolating the effect of the animation change on scrolling
would require matched controls.

### Settled memory owners

Two separate instrumented launches used fresh profiles and HTTP caches,
direct live HTTPS, and the 1024×768 viewport at backing scale 2. Each
confirmed the complete patch at the 23-second audit with 133 images and
15,620 bytes of matching normalized React-root text. The pinned production
executable was
`d64a7059bb505fa4b7fe8ae4ecccaaa4e9aa278f19a65ac5da7a247f64ba6b72`.
The AVIF library and adblock helper stayed fixed during each run.

The first valid probe invoked cleanup on the native main thread at 30, 35,
and 40 seconds. It used the executable image slide and validated the resolved
symbols against that binary. Malloc pressure relief and Core Image cache
cleanup each changed the immediate task footprint by 0 B. The Core Image
hardware context existed and the software context was absent. Releasing
the shaping cache returned 1,064,960 B immediately. Three-second footprint
medians ending at 29, 34, 39, and 45 seconds were 709,676,920 B, 709,554,040 B,
709,611,384 B, and 708,530,040 B. Browser, driver, and guard exited 0. The
guard observed 1,025,769,472 B peak RSS. A preliminary run on the previous
executable had a successful page audit and browser exit 0. Shared publication
changed its executable identity during the trial, so the driver and guard
exited 1.

The second probe matched the allocator's block-header allocation symbol
range, tracked recycled header lifetimes, and read live allocation cursors
at 38 seconds. It observed 110,040 block creations, 109,528 retirements,
and 512 live headers with zero drops. The main document arena used
285.93 MiB and unscoped allocations used 101.87 MiB. CSS selector parsing,
invalidation graph merges, layout recording, DOM attribute state and
external-script source copies grew document blocks. An unscoped growth
stack ran through the image response decoder and the deferred PNG array
clone. Its blocks held 15.49 MiB across all allocations they served.
Block-growth stacks identify the allocating call when the block was added.
Their final use includes later allocations in the same block. The sampler's
39-second median was 723,849,104 B. Browser, driver and guard exited 0.
The guard observed 1,058,390,016 B peak RSS. A separate byte-copy-counting
probe aborted at browser startup with exit −6 and supplied no copy counts.
Its driver and guard exited 1.

### Reuse of retained image response bytes

`b743bb6e8` gives the synchronous image decoders a read-only view of the
response body. A deferred PNG shares the encoded bytes when the fetch
worker or cache has already placed them in process-lifetime storage.
Scope-owned responses still copy the encoded bytes once for the deferred
pixel read. The CORS request path preserves its existing owned copy.

The focused 59,912 B PNG fixture used the original allocating path as its
control. Retained arena use fell from 122,446 B to 784 B for the
process-owned response. A temporary response used 60,736 B. The preallocated
C-backend test produced the same counts normally and with the request scope
poisoned. The C-backend `-gc none` test verified exact decoded pixels for
both response paths. The passing compile guards sampled 6,493,061,120 B
and 6,431,883,264 B of peak RSS. Both 3 GiB runtime guards exited 0.
The fixture establishes the encoded-copy reduction with matching image
semantics. Seven local CORS image cases also passed, covering pixel readback,
redirects, origin and credential checks, CSP, cancellation and deduplication.
Their 3 GiB runtime guard exited 0 and sampled 216,465,408 B peak RSS. The
first standalone CORS run pointed the unbundled asset override at bundled
filenames. The rerun supplied the expected asset names and passed.

### Live RAM before the image-response change

The last published single-unit C `-prod` build before the image-response
change was receipt `20261125-183352-aa7514a2` with executable SHA-256
`6f5a192bf9c9e338f41af173ac5c83b23e98db548ba4f4ea629c8b6c1bc625bb`.
A fresh pair used uninstrumented per-process footprint sampling at 50 ms,
direct HTTPS, private profiles and HTTP caches, and retained OS caches.
Both pages passed the full 1024×768 scale-2 patch audit. The settled
medians used 51 samples per browser from the final three of twelve
seconds after the audit. The elapsed audit times were 23.01 seconds for
Brave and 23.17 seconds for Vox.

| Order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Brave | 336,552,048 B | 877,584,448 B | 0 |
| Vox | 727,273,312 B | 1,164,071,328 B | 0 |

The Brave executable and framework stayed fixed on Chromium
`158.0.8127.42`. Both executables, renderer helpers, and native-library
hashes stayed fixed. The driver and 3 GiB guard exited 0. The guard
observed 1,015,742,464 B of peak RSS. One-minute load on 18 CPUs was
7.29→5.70 and 5.70→5.71. Vox used 2.16 times Brave's settled footprint.

### Live RAM on the image-response build

The production worker published single-unit C `-prod` receipt
`20261125-184341-9bfe537b` with executable SHA-256
`ff12fde05da780fe335310d7df448bc913dae54ea5e775b95a7cab749b4ac5c0`.
The frozen C passes the response byte view and ownership flag into the
decoder. The production compile and headless smoke guards exited 0 with
peak RSS of 7,677,771,776 B and 101,924,864 B respectively.

The next pair started Vox first and repeated the same memory and content
protocol. Vox and Brave passed the full patch audits at 23.17 and 23.01
seconds. The final windows held 52 and 53 samples respectively.

| Order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Vox | 714,510,224 B | 1,161,466,440 B | 0 |
| Brave | 332,603,336 B | 879,091,608 B | 0 |

The native AVIF library, adblock helper and all pinned Brave binaries
matched the preceding pair. The driver and 3 GiB guard exited 0. The guard
observed 1,022,558,208 B peak RSS. One-minute host load on 18 CPUs was
3.32→5.38 and 5.38→5.73. Vox used 2.15 times Brave's settled footprint.
The live results include other bundled changes and network variation.
The controlled PNG fixture isolates the allocation effect of the change.

### Retained CSS selector storage

`1c0a3935f` gives short lists of compound and simple selectors exact-sized
backing arrays. Parsing builds up to four entries in a fixed local array.
Longer lists transfer the first four entries to a growable buffer.
Lowercase ASCII selector names reuse their original spelling. Names that
need folding preserve the existing Unicode conversion, and arena
publication shares an owned copy for equal spellings.

A C-backend fixture parsed 384 complex selectors inside native document
storage. The control retained 852,880 B and the candidate retained
697,207 B, a reduction of 155,673 B or 18.25%. An earlier candidate used
a mutable wrapper that V allocated on the heap. It retained 1,149,495 B
and was discarded. The final fixture returned the same count normally
and with `short selector source` and `selector graph` arenas
write-protected after retirement. The control and candidate compile and
3 GiB runtime guards exited 0.

The focused suites passed 27 cases covering source lifetime, both vector
sizes, Unicode names, workspace publication, DOM queries, CSSOM rule
reuse and invalidation dependencies. The affected workspaces passed
again with targeted arena poisoning. The focused compile guard sampled
2,227,027,968 B peak RSS and both 3 GiB runtime guards exited 0. The
non-preallocated C-backend selector fixture also passed.

### Live RAM before the selector-storage change

The prior single-unit C `-prod` executable came from receipt
`20261125-185109-2fd902d5` with SHA-256
`1f7fb4fd495ae2f8186cb0a6cb056e6e8e6a4a59d010f1e5aab01daa5823a789`.
The Brave–Vox pair used fresh profiles and caches, direct HTTPS and
retained OS caches. Each passed the complete 1024×768 scale-2 audit
with loaded fonts, 133 image elements and 15,620 bytes of matching
normalized text. Brave and Vox audited at 23.01 and 23.14 seconds.
The final three-second windows after twelve seconds of settling
contained 54 and 55 samples respectively.

| Order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Brave | 329,981,992 B | 886,988,792 B | 0 |
| Vox | 694,226,736 B | 1,134,514,544 B | 0 |

Executable, framework and helper hashes stayed fixed. Brave reported
Chromium `158.0.8127.42`. The driver and 3 GiB guard exited 0. The
guard sampled 981,319,680 B peak RSS. One-minute host load was
6.19→5.93 and 5.93→4.63 on 18 CPUs. Vox used 2.10 times Brave's
settled footprint.

### Live RAM on the selector-storage build

The production worker published single-unit C `-prod` receipt
`20261125-185951-29d81323` with executable SHA-256
`2a4c5ca263a71dcf1cde0f816881cb89c0f667a2cd1f6e926c2a0fdb52e99847`.
The frozen C uses fixed local arrays for both selector lists. The
production compile and headless smoke guards exited 0 and sampled
7,655,309,312 B and 78,921,728 B peak RSS respectively.

The next pair started Vox first and repeated the same audit and
measurement conditions. Vox and Brave passed the complete patch checks
at 23.15 and 23.01 seconds. The final windows contained 56 and 55
samples respectively.

| Order | Settled footprint | Sampled peak | Browser exit |
| --- | ---: | ---: | ---: |
| Vox | 710,709,064 B | 1,159,942,512 B | 0 |
| Brave | 324,444,224 B | 887,644,176 B | 0 |

The AVIF library, adblock helper and all pinned Brave binaries matched
the preceding pair. Both process trees stayed fixed within each trial.
The driver and 3 GiB guard exited 0. The guard sampled 1,011,908,608 B
peak RSS. One-minute host load was 4.74→5.32 and 5.32→4.90 on 18 CPUs.
Vox used 2.19 times Brave's settled footprint. The candidate's fixture
shows lower selector storage, while the total live footprint rose by
16,482,328 B between builds. The live runs include other changes and
network variation.

### Native wheel scrolling on the selector-storage build

Two fresh launches of the same executable used private profiles and
HTTP caches, direct live HTTPS, retained OS caches, automatic scripting,
and the matching 1024×768 viewport at backing scale 2. Both audits
confirmed the complete patch at 22.84 and 23.04 seconds. The measurements
used `tools/measure_precise_scroll.py` with `VOX_TEST_WINDOW=1`, 720 precise
wheel events at nominal 60 Hz, delta 16, reversal after 360 events and a
23-second settle after the title matched.

| Trial | Scroll publications/s | Median / p95 / max scroll interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 17.28 | 59.54 / 91.16 / 167.04 ms | 219/235 | 720 / 266 | 52.88 Hz | 66.01 / 0.24 ms |
| 2 | 18.54 | 54.06 / 92.85 / 134.25 ms | 230/250 | 720 / 284 | 53.32 Hz | 60.26 / 3.84 ms |

Throughput spans the full 13.597- and 13.484-second input windows. The
endpoint records completed native frame installation after outer view
paint. Scroll positions reached 12,034.5 and 12,066.5 CSS pixels and
returned to the top. One-minute host load on 18 CPUs was 5.14→5.63 and
5.98→6.11. Both browsers, both drivers and the 3 GiB guard exited 0.
The guard sampled 1,347,518,464 B peak RSS. These trials were slower
than the animation-fix observations. The frozen build contains other
engine changes and the comparisons ran under different live conditions.

### Drop-shadow paint diagnostics

Two fresh live launches used the same viewport, backing scale, private
profiles and caches, and direct HTTPS. Both audited the full patch with
133 images, 15,620 bytes of matching React-root text and loaded fonts.
The probes used a 23-second settle after the title matched, then 480
precise wheel inputs at nominal 60 Hz, delta 16, reversing at 240.
The single-unit production executable hashes were
`2a4c5ca263a71dcf1cde0f816881cb89c0f667a2cd1f6e926c2a0fdb52e99847`
and `99d6e8590f0a7c7749c65dc5dc243e4707405edcb1daa6371fae4feaaac7eae5`.
Both used AVIF library SHA-256
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The diagnostic probe validated the filter function's symbol range against
the running executable image. Browser, driver and guard exits were 0 in
both runs. The guards sampled 1,399,734,272 B and 1,643,053,056 B peak RSS.
Host load on 18 CPUs was 6.04→7.00 and 11.93→17.04. These are instrumented
diagnostics and the additional image comparisons ran on the render path.

| Probe | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Direct crop | 15.70 | 66.31 / 113.42 / 178.95 ms | 124/144 | 480 / 169 | 52.22 Hz | 81.76 / 0.26 ms |
| Aligned crop | 12.49 | 81.00 / 145.53 / 193.21 ms | 111/125 | 480 / 145 | 47.86 Hz | 88.42 / 181.08 ms |

The throughput windows were 9.173 and 10.009 seconds from first to last input.
The endpoint was frame installation after native view paint.

The first run recorded zero direct filter sources before input and 258
during input and its tail. All were 2048×1760 drop shadows. The visible
portion had a median area of 79.2%. Median completion took 10.28 ms,
including 2.18 ms to prepare the input, 4.69 ms to render in Core Image
and 2.44 ms to draw in Quartz. Requesting the visible output directly
matched 11 of 20 sampled draws. Rounding the output bands to 64 device
rows matched all 20 draws in the second live probe.

The broader pixel fixture found one-channel rounding differences in 20
of 63 cases for the aligned crop. Keeping the full output and deferring
its render matched all 63 cases, with elapsed times of 6.44 and 6.74
seconds for 200 draws against 4.58 and 4.47 seconds for the immediate
control. Reusing bitmap access and mapping sparse input also took longer
than the immediate control in both fixture runs. These variants were
discarded.

### Temporary attribute setter replies

`d767892ff` gives attribute setters a short-lived serialization workspace.
JavaScriptCore copies the reply before the workspace retires. DOM values,
reactions and invalidation keep their existing owners. The generic element
query uses the same workspace for its attribute setter response.

The C-backend preallocation fixture wrote attributes eight times through
each path on an element with a 36,864-byte unrelated attribute. Both paths
returned the complete attribute snapshot and kept the written Unicode
values after workspace retirement. The combined document-arena growth was
under 64 KiB. All five trusted-attribute tests and both UTF-16 reflection
tests passed, including safeguards for callback exceptions, reentrant
policies, namespace handling and unpaired surrogate values. Both suites
also passed with the reply and input transport workspaces poisoned on
retirement. The compile and runtime guards exited 0. The runtime guards
sampled 84,459,520 B and 66,093,056 B peak RSS respectively.

Nine SVG comparisons passed with zero differing pixels on the previously
completed `99d6e8590f0a7c7749c65dc5dc243e4707405edcb1daa6371fae4feaaac7eae5`
bundle at 800×600. The capture driver and 3 GiB guard exited 0 and all
input, reference and executable hashes matched. This baseline predates
the attribute reply change.

The same completed bundle and Brave Chromium `158.0.8127.42` ran one fresh
live pair in Brave–Vox order. Each used a private profile and cache, direct
HTTPS and a 1024×768 document at scale 2. Both verified visible, complete
content with loaded fonts, 133 images and 15,620 UTF-8 bytes of root text.
The normalized text matched with generated UUIDs replaced. The audits
passed at 23.02 and 23.05 seconds. Settled footprint is the median over
the final three seconds of the following 12-second observation.

| Browser | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: |
| Brave | 335,192,296 B | 883,482,832 B | 51 |
| Vox baseline | 783,421,304 B | 1,218,482,040 B | 52 |

Process identities stayed fixed in both final windows. The browsers,
drivers and 3 GiB guards exited 0. The guards sampled 898,187,264 B and
1,049,837,568 B of peak RSS. One-minute host load on 18 CPUs was
5.54→5.45 and 5.81→4.49. The baseline used 2.34 times Brave's settled
footprint.

The worker then published single-unit C `-prod` receipt
`20261125-192653-2cd495a0` with executable SHA-256
`cdecff67a9324189ef24b4dba842efcaf1995ff8ce820ad8304e0e87c1349712`.
The generated C contains the new reply workspace after the native
mutation call. The compile and headless smoke guards exited 0 and
sampled 7,708,246,016 B and 119,767,040 B peak RSS. All nine SVG
comparisons on the published executable were pixel-exact again. Their
driver and 3 GiB guard exited 0 with 181,829,632 B peak RSS.

The live candidate passed the same document audit at 23.04 seconds.
It settled at **779,702,208 B** across 50 samples and peaked at
1,206,505,408 B. Process identity stayed fixed in the final window.
The browser, driver and 3 GiB guard exited 0. The guard sampled
1,030,733,824 B of peak RSS, and one-minute host load was 7.99→6.68.
The candidate's settled footprint was 2.33 times the Brave observation.
The 3,719,096 B difference between the two Vox builds includes other
production changes and live-run variation.

### Physical footprint breakdown

A separate launch of the published candidate passed the full patch audit at
23.02 seconds. After the 12-second observation, macOS `footprint` reported
778,407,848 B. Its largest category was 506,216,448 B of dirty memory in
untagged mappings, followed by 106,004,480 B in WebKit Malloc and 103,956,480 B
across IOSurface, graphics accelerator and unmapped graphics allocations.
`vmmap -summary` corroborated the untagged total at 482.5 MiB. The older
allocator trace above identifies some retained owners inside anonymous
mappings. The VM category cannot attribute the whole balance to those owners.

The browser, both diagnostic tools, driver and 3 GiB guard exited 0. The
guard observed 1,084,063,744 B peak RSS. Host load was 4.93→4.68 on 18 CPUs.
A preliminary diagnostic on the previous executable coincided with shared
bundle publication. Its browser exited 0 and its driver and guard exited 1
after the identity check. The table and breakdown use the stable launches.

### Resident pages in the allocator's live blocks

A fresh diagnostic launch used the published `cdecff67` executable, a
private profile and cache, and the same live HTTPS document and viewport.
It passed the complete patch audit. The injected probe selected the main
Mach-O executable and matched the block-header allocation caller against
the `vmemory_block_new_sized` symbol range. It tracked the allocator's
headers through reuse and used `mincore` to check mapped pages in each
still-live block. The snapshot completed at 37.44 seconds.

| Blocks | Live blocks | Bytes used by allocation cursors | Resident bytes |
| --- | ---: | ---: | ---: |
| Main document arena | 264 | 297,757,246 B | 292,405,248 B |
| Unscoped arenas | 163 | 98,877,910 B | 98,713,600 B |
| All measured allocator blocks | 513 | 411,712,829 B | 414,334,976 B |

The probe recorded 114,046 header creations, 113,533 retirements and zero
dropped or incomplete records. All 513 page-residency checks succeeded.
Allocation cursors and resident pages measure different quantities. Retired
headers and system allocator mappings are outside these totals. The
browser, driver and 3 GiB guard exited 0. The guard sampled 1,025,097,728 B
peak RSS, and host load on 18 CPUs was 5.71→5.13.

Two document blocks grew while cloning fetched script text. Together they
held 6,275,072 B of resident pages at the snapshot. This is the size of
the blocks reached by those growth stacks, including later allocations.
Two other growth stacks started in CPU pixel arrays for background JPEG and
stb decoding. Their blocks held 30.91 MiB of resident pages. The streamed
Fetch data path accounted for a growth stack with 13.67 MiB of resident
pages in its block. The browser also retained computed style projections,
invalidation queues and committed layout data in the document arena.

### Reuse of external script and stream response bytes

`d03cf6d29` shares immutable external script text when the browser has
already given its response a process-lifetime owner. Other responses
still give the delayed parser task a document-owned copy. Nine parser
request tests passed with the preallocated C backend. The new fixture
verified that both preload and worker-result paths executed directly from
the original 983,040 B buffer and resumed the parser with correct events.

`c2f4112af` removes a duplicate copy at the curl callback boundary and
hands each already-owned delivery buffer directly to the byte stream.
Seven Fetch tests passed, including readback of an owned chunk by
identity after another network delivery. All six native curl transport
tests passed using the existing `VOX_DISABLE_CURL_PIPEWAIT=1` control.
With the default setting, all 64 response bodies and events matched
but the concurrency fixture observed one concurrent connection and
failed its lower-bound assertion. A control that restored both copies
in the generated test code reproduced the same one-connection result
with all 64 bodies and completion events delivered.

A focused preallocation fixture delivered sixteen 256 KiB chunks and
verified every byte at EOF. In the same diagnostic executable, restoring
the copy in the stream enqueue path grew the allocation cursors by
13,112,319 B. Passing the owned chunk through grew them by 8,917,583 B,
a reduction of 4,194,736 B. The fixture starts at the Fetch receiver.
The compile and 3 GiB runtime guards exited 0.

### Live RAM before response-copy changes

A fresh Vox–Brave pair used the same live full-patch audit and process
footprint method as above. Vox was single-unit C `-prod` receipt
`20261125-193430-ae774619`, executable SHA-256
`b0238ff5933a7ae9fc37bc03c0c4ea3a6f45e08bc0a86f56c0bae3477f9cae62`.
Brave reported Chromium `158.0.8127.42`. Both included the complete
15,620-byte patch text and 133 image elements at the 23-second
audit. Final process identities stayed fixed.

| Browser | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: |
| Vox | 767,414,184 B | 1,176,440,744 B | 53 |
| Brave | 351,707,224 B | 870,326,336 B | 54 |

Both browsers, driver and 3 GiB guard exited 0. The guard sampled
959,610,880 B peak RSS. One-minute host load was 5.07→6.15 and 6.15→7.23.
Vox used 2.18 times Brave's settled footprint.

### Live RAM on the response-copy build

Single-unit C `-prod` receipt `20261125-194705-28f9e7fe` installed
executable SHA-256
`a1daa1e8050bedd8657e8e056d2b2c70e64b7222a41a92291d37c9f45e4caade`.
The sealed C contains both source ownership changes. The production
compile and headless smoke guards exited 0 and sampled 7,673,102,336 B
and 101,482,496 B peak RSS. All nine SVG source-switch and paint-server
reftests were pixel-exact at 800×600. The capture and 3 GiB guard exited 0
with pinned executable, resource and fixture hashes.

The next pair ran Brave first with the same audit and memory endpoint.
Brave and Vox confirmed the complete patch at 23.06 and 23.01 seconds,
respectively. Process identities stayed fixed in the final windows.

| Browser | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: |
| Brave | 344,874,856 B | 848,256,872 B | 52 |
| Vox | 675,975,056 B | 1,135,071,912 B | 54 |

The browsers, driver and 3 GiB guard exited 0. The guard sampled
1,000,472,576 B peak RSS. One-minute host load was 4.82→5.80
and 5.80→6.60 on 18 CPUs. The Vox result was 91,439,128 B lower
than the earlier build and 1.96 times the Brave observation.
Both live pairs include variation in the network, launch order,
and shared production changes.

An instrumented launch of the same executable recorded 22 script fetches
totaling 5,740,554 B. The allocation probe found no live block growth
stack through external script completion. A growth trace identifies
the allocation that expanded a block and does not count every copy.
The diagnostic read 594 live blocks at 36.89 seconds after 129,544
creations and 128,950 retirements, with zero dropped or incomplete
records. The main document arena had 353,878,016 B of resident pages,
and unscoped arenas had 98,238,464 B. The live preallocation blocks
held 491,552,768 B altogether.

macOS recorded a 787,681,216 B footprint after the instrumented
snapshot, including 498,335,744 B of dirty untagged memory. Document
blocks that grew while reserving dense map entries accounted for
47,284,224 B of resident pages. Their stacks led mainly through
independent formatting context layout, carried committed layout
records and compatibility box indexing. The browser, driver, footprint
tool and 3 GiB guard exited 0. The guard sampled 1,117,863,936 B peak RSS.
This diagnostic's higher footprint illustrates the run-to-run differences
in retained arenas and includes probe and request-log activity.

### Native scrolling on the response-copy build

Two fresh launches of the same executable used direct HTTPS, private
profiles and caches, retained OS caches, automatic scripting, and a
1024×768 document at backing scale 2. Both audits confirmed the
complete patch. The driver supplied 720 precise wheel events at
nominal 60 Hz after a 23-second settle from the matching title, using
delta 16 and reversing at 360 events.

| Trial | Scroll publications/s | Median / p95 / max scroll interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 21.49 | 47.31 / 71.23 / 123.28 ms | 257/278 | 720 / 316 | 55.59 Hz | 67.23 / 9.80 ms |
| 2 | 20.25 | 49.08 / 82.43 / 124.36 ms | 243/269 | 720 / 305 | 54.12 Hz | 64.10 / 11.10 ms |

Throughput covers the 12.934- and 13.285-second input windows. The
endpoint records frame installation after native view paint. The
document reached 12,031 and 12,063 CSS pixels and returned to the top in
both runs. One-minute host load on 18 CPUs was 5.19→4.27 and 4.27→5.30.
The browsers, drivers and 3 GiB guard exited 0. The guard peaked at
1,379,106,816 B RSS. Both runs remained well below the 60 Hz target.

### Reclaiming paint-box indices between layout passes

`7b8377990` rebuilds the first-box and last-box lookup maps in their
own arena. Replacing the paint tree resets the index. A full relayout
transfers the arena to the new result after clearing the old result's
lookup pointer. The lookup still resolves fragmented boxes in tree
order and keeps the Viewport's containing-block entry.

Three client-geometry fixtures passed, including eight repeated index
rebuilds with zero document-arena growth and a full relayout that
reused the index arena. They also passed with retired paint-tree and
index pages made inaccessible. The standalone layout package compile
exceeded the 12 GiB guard. The passing checks compiled the same test
bodies through the browser module, with 6,491,783,168 B peak compile
RSS. The compile and 3 GiB runtime guards exited 0.

`1d6ccb531` shares an immutable empty record when comparing missing
rare layout inputs. Before the change, the generated C allocated a
default record on each missing-input branch. The focused fixture
repeated matching and differing comparisons 256 times, including
diagnostic lookups, with zero allocation-arena growth. Its staged
preallocation compile and 3 GiB runtime guards exited 0.

### Live RAM with the paint-box index arena

The baseline executable was single-unit C `-prod` receipt
`20261125-195337-07b324e7` with SHA-256
`323b7d19437dff637c0e02e6ee9aca67fe21f0618c9b39779cdeb6e3468c1bef`.
The published single-unit C `-prod` receipt `20261125-200615-9febd3ff`
included the arena change in its generated C. Its executable SHA-256
was `ad82c4507bf9ac39e0bf86bfe8f4558c0b77000c95380a235fdf4109eff73172`.
The candidate build and headless smoke guards exited 0 and sampled
7,669,284,864 B and 133,103,616 B peak RSS.

The pairs used the same fresh profiles, caches, live HTTPS, 1024×768
viewport at scale 2 and full-content audit as above. They ran in
Vox–Brave and Brave–Vox order. Each confirmed the complete patch at
the first 23-second audit. All final process identities stayed fixed.

| Build and browser | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: |
| Baseline Vox | 688,934,704 B | 1,128,681,960 B | 52 |
| Baseline Brave | 333,422,536 B | 856,154,008 B | 57 |
| Index-build Brave | 353,116,032 B | 843,145,040 B | 55 |
| Index-build Vox | 677,121,840 B | 1,124,847,984 B | 55 |

All browsers, drivers and 3 GiB guards exited 0. The guards sampled
1,003,765,760 B and 991,264,768 B peak RSS. One-minute host load
on 18 CPUs was 5.11→4.59, 4.59→6.40, 5.72→5.13 and 5.13→5.92.
The index build used 1.92 times the paired Brave footprint.
The 11,812,864 B drop between Vox observations includes shared
production changes and live-run variation.

### Native scrolling on the paint-box index build

All nine SVG same-size source-switch and paint-server reftests were
pixel-exact on the candidate at 800×600. The capture, comparison and
3 GiB guard exited 0 with pinned browser, library and fixture hashes.
The guard sampled 195,706,880 B peak RSS.

Two fresh launches of the same bundle used the existing precise
wheel workload and complete live patch audit. Each used 720 events,
delta 16, nominal 60 Hz and reversal at 360, after 23 seconds from
the matching title. The 1024×768 viewport had backing scale 2.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 15.07 | 68.43 / 109.96 / 125.26 ms | 183/204 | 720 / 237 | 53.11 Hz | 68.06 / 178.07 ms |
| 2 | 19.10 | 55.82 / 78.79 / 137.47 ms | 226/248 | 720 / 281 | 55.38 Hz | 75.16 / 6.60 ms |

The input windows lasted 13.537 and 12.984 seconds. The endpoint was
completed frame installation after native view paint. The document
reached 12,098.5 and 12,070 CSS pixels and returned to the top. Host load
on 18 CPUs was 5.68→7.25 and 7.39→7.06. Both browsers, drivers and the
3 GiB guard exited 0. The guard sampled 1,294,057,472 B peak RSS.
Throughput was below the prior bundle's two observations. That build
comparison spans other production changes and different run conditions.

In a separate poisoned-arena trial of the same executable, 26 paint-index
blocks totaling 13,107,200 B of capacity retired before wheel input. One
1,048,576 B block retired inside the wheel interval. An interposed `mprotect`
checked successful page protections from the pinned executable's
`poison_prealloc_scope` symbol. Event timestamps excluded a 20 ms margin at
each input boundary. Those sizes describe retired capacity. The trial
completed all 480 wheel events and passed the full patch audit. The browser,
driver and 3 GiB guard exited 0, with 1,282,064,384 B peak sampled RSS and
one-minute load 5.30→5.52 on 18 CPUs. Two preliminary browsers and wheel
drivers completed successfully, but their wrapper and guard exited 1 while
validating the diagnostic flag and the resolved probe path, respectively.

### Live RAM with both layout allocation changes

Single-unit C `-prod` receipt `20261125-201551-cc7fa132` installed executable
SHA-256 `30500d29306cbb90a5dbd32a0eb127b2c370e955e8bcf2dc2cef2ab7da4363cf`.
Its sealed revision `9794688c2` includes both layout changes. The compile
and headless smoke guards exited 0 and sampled 7,669,219,328 B and
101,105,664 B peak RSS.

The next fresh pair ran Vox first. Both browsers confirmed the complete patch
at the first audit, 23.04 and 23.02 seconds after launch, respectively. The
1024×768 viewport at scale 2, direct HTTPS, fresh private profiles and caches,
and retained OS caches matched the earlier pairs. Pinned executables, libraries
and resources stayed fixed, as did process identities during the final window.

| Browser | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: |
| Vox | 684,117,856 B | 1,136,120,272 B | 55 |
| Brave | 314,154,784 B | 858,480,392 B | 56 |

Both browsers, the driver and its 3 GiB guard exited 0. The guard sampled
986,333,184 B peak RSS. One-minute host load was 5.02→5.87 and 5.87→5.45
on 18 CPUs. Vox used 2.18 times Brave's settled footprint. Across the three
pairs, live variation and other production changes overlap the measured
Vox differences.

### Native scrolling with both layout allocation changes

Two further fresh launches of the same executable passed the full live patch
audit. Each sent 720 precise wheel events at nominal 60 Hz, delta 16 and
reversal at 360, after 23 seconds from the matching title. All four scrolling
trials across these two builds pinned `libVoxAVIF.dylib` at SHA-256
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202` and
`VoxAdblockWorker` at `8ef704b018d10aee3d88821378ba1baae27f6adde1c60e43c6411ece44e6f0d4`.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 20.69 | 49.03 / 77.45 / 133.02 ms | 244/267 | 720 / 301 | 55.73 Hz | 63.77 / 3.77 ms |
| 2 | 20.82 | 49.48 / 75.58 / 131.56 ms | 248/270 | 720 / 306 | 55.44 Hz | 60.25 / 10.46 ms |

The first-to-last input windows lasted 12.902 and 12.968 seconds. The
document reached 12,031 and 12,099.5 CSS pixels and returned to the top.
The endpoint was native frame installation after view paint. Both browsers,
drivers and the 3 GiB guard exited 0, with 1,389,346,816 B peak guard RSS.
One-minute host load was 6.31→7.54 and 7.54→6.89 on 18 CPUs.

```sh
VOX_TEST_WINDOW=1 sh tools/run_v_tool.sh run_memory_bounded \
  --lock "$job/scroll.lock" --report "$job/scroll-guard.json" --limit-gib 3 -- \
  python3 tools/measure_precise_scroll.py \
  --binary "$PWD/Build/v/Vox.app/Contents/MacOS/Vox" --output "$job/scroll-1" \
  --url https://www.dota2.com/patches/7.42a --require-title 'Dota Patch Notes - 7.42a' \
  --width 1024 --height 768 --chrome-height 112 --inputs 720 --delta 16 \
  --input-hz 60 --target-hz 60 --reverse-every 360 --settle-seconds 23 --timeout 65 \
  --script-policy automatic \
  --network-policy 'Direct HTTPS, fresh private profile and HTTP cache, retained OS caches' \
  --env "VOX_CAPTURE_AUDIT_PATH=$audit" --env "VOX_CAPTURE_AUDIT_CONFIG=$config" \
  --env VOX_NATIVE_OBSERVATION_DELAY_MS=22000
```

The audit config selects `#dota_react_root` and counts its `img` descendants.
The accepted document had 133 images and 15,620 UTF-8 bytes of patch text.
The UUID-normalized text SHA-256 was
`a17a1ac87c46cd03abde2d0ae3f58d1a1ff600dd72c10e5ef7187f675ce922fe`.

### Capturing the relayout snapshots once

`8c2cac0cf` stores the before and after geometry snapshots by value and
clones their rare geometry only when each snapshot is taken. The previous
generated C allocated temporary `UsedValues` records and cloned the rare
geometry again when publishing the map entry. The focused test binary's
record writer inserts the values directly into the map.

The browser-module fixtures verified that 128 independent contexts preserve
both snapshots after later edits to the source geometry and after eight
workspace retirements. The empty-input comparison fixture also passed.
Both tests ran normally and with `document geometry` arena reuse disabled.
The compile and 3 GiB runtime guards exited 0 with 6,496,305,152 B and
7,782,400 B peak RSS.

The C emitted for the production build of that commit still moved each
local `UsedValues` to heap storage. It did so even on calls that skipped
recording. `fd28b1093` carries both snapshots inline in the `RelayoutRecord`
instead. Inspection of the C from its focused build confirmed both direct
field assignments and the by-value record argument. Both fixtures passed
again, normally and with workspace poisoning. The compile and 3 GiB
runtime guards exited 0 with 6,451,609,600 B and 2,654,208 B peak RSS.
The commit hook requested the shared production rebuild.

A separate diagnostic on `30500d29` tried disabling incremental layout
to estimate how much its live records contributed. The control passed the
full audit at 23.01 seconds and settled at 676,597,576 B. The disabled launch
was still loading with an empty title and zero patch bytes at 59.35 seconds.
The driver closed that browser with SIGTERM and exited 1, as did the guard.
The control exited 0. The guard sampled 985,579,520 B peak RSS. The failed
audit ended the diagnostic before the second pair. It yielded no usable
comparison of the record footprint.

### Live RAM on the first relayout snapshot build

Single-unit C `-prod` receipt `20261125-202827-7588b02e` published executable
SHA-256 `3f021777d017a95715131e6fc059e865a6b70b41431a4151f508653daddd7a1c`.
It includes `8c2cac0cf`. The shared worker was building the inline-record
follow-up when this pair finished. The measured build and headless smoke
guards exited 0, sampling 7,654,080,512 B and 119,832,576 B peak RSS.

The pair ran Brave first with fresh profiles, pinned inputs and the same
viewport and full live patch audit. Both passed at the first audit, 23.05
and 23.06 seconds after launch, respectively.

| Browser | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: |
| Brave | 328,327,088 B | 846,012,336 B | 51 |
| Vox | 688,197,472 B | 1,133,203,968 B | 52 |

Both browsers, driver and 3 GiB guard exited 0. The guard sampled
1,001,652,224 B peak RSS. One-minute host load was 7.44→7.66 and
7.66→7.40 on 18 CPUs. Vox used 2.10 times Brave's settled footprint.

### Releasing relayout record maps by layout pass

`65fcdbef5` gives the last-call, first-call and text-control record maps a
native layout-state arena. The maps copy their values when a pass carries or
clones records. Referenced geometry retains document ownership. Replacing
the published state, rejecting a candidate pass and retiring the document
release the corresponding map buffers. A suspended page keeps its active
records until its layout publisher retires.

Nine focused cases passed through the browser module, both normally and with
`relayout records` and `document geometry` arenas poisoned at retirement.
The native case checked three viewport layouts, record slot ownership,
preserved snapshot data, and rejection of a cloned incremental attempt.
It verified zero capacity in the old record arena after each of two
replacement layouts and after deactivation. The suite also covered first-call
flex answers, retained line painting, and native document retirement.
The test compile and 3 GiB runtime guards exited 0 with 6,481,870,848 B
and 2,736,128 B peak sampled RSS.

An initial lifetime assertion used document destruction as the deactivation
boundary. The fixture now uses the document's inactive-layout hook and tests
the suspended case before deactivation. An expanded browser test run
hit SIGBUS while the nested textarea fixture resolved its focused cursor.
The same test and cursor stack reproduced on a separately compiled control
with the record arena changes reverted. Both runs and their 3 GiB guards
exited 138. This leaves the full browser typing check unresolved.

### Live RAM and readiness before relayout map recycling

The installed single-unit C `-prod` executable remained
`3f021777d017a95715131e6fc059e865a6b70b41431a4151f508653daddd7a1c`.
A fresh Vox–Brave pair held executable, helper and resource hashes fixed
through the same direct HTTPS, private profile and cache protocol. Both
confirmed the complete patch at 23.04 and 23.05 seconds, respectively.

| Browser | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: |
| Vox | 669,339,560 B | 1,121,522,344 B | 56 |
| Brave | 354,492,360 B | 881,811,376 B | 56 |

Both browsers, driver and 3 GiB guard exited 0. The guard sampled
1,031,471,104 B peak RSS. One-minute load was 6.44→6.20 and 6.20→5.63
on 18 CPUs.

A separate Vox diagnostic observed the full patch at 4.16 seconds using a
250 ms repeating native audit. The timing log recorded 28 document layout
passes through shutdown, 14 with tree rebuilds. The logged layout calls
totaled 359.68 ms inclusive of 34.98 ms of style time. The browser, driver
and 3 GiB guard exited 0, with 993,394,688 B peak RSS and one-minute load
6.30→6.07. This startup observation includes audit and timing instrumentation.

### Live RAM on the relayout map build

The shared single-unit C `-prod` build `20261125-205113-4a675b7f` compiled
from `b669cbb35` with the relayout record arena implementation in the
working directory. The generated C contains the arena retirement and the
inline snapshots from `fd28b1093`. The installed executable SHA-256 was
`b27e26e3422e1d900dffe0347b9dce7ff99cd10bddac6bd42578e2e6c456b9cf`.
The production compile and headless smoke guards exited 0 with peak RSS
of 7,703,642,112 B and 79,757,312 B.

The first comparison stopped when Brave's native window stayed hidden.
The second ran Vox first and its full patch passed at 23.05 seconds.
Vox's settled footprint was 735,022,944 B across 52 samples, with a peak of
1,175,507,576 B and one-minute host load 6.42→4.87. The Brave retry also
stayed hidden after a targeted activation attempt. Both Brave runs reached
the expected text, images and viewport. The browser processes exited 0.
The drivers and 3 GiB guards exited 1, with peak guard RSS of 781,598,720 B
and 1,057,423,360 B. The higher Vox observation spans shared build changes
and live-launch variation. The candidate runs establish no matched RAM
comparison against Brave.

The production arena diagnostic audited the full patch at 3.95 seconds.
It observed 29 retirements totaling 10,680,360 B of allocation cursor usage
and 30,388,480 B of reserved capacity, including the retired state's map
storage at shutdown. The largest retired pass used 1,518,496 B. These
figures sum the arena allocations through the launch. The instrumented
browser, driver and 3 GiB guard exited 0. The guard sampled 1,003,667,456 B
peak RSS and one-minute load was 3.92→3.86.

### Native scrolling on the relayout map build

Both fresh launches completed the full native wheel protocol and the live
patch audit. The viewport, backing scale, settle period and input schedule
match the preceding runs. The AVIF library and adblock helper SHA-256 hashes
also match. All nine SVG source-switch and paint-server comparisons were
pixel-exact at 800×600 with executable, helper and reference pins intact.
The capture, comparison and 3 GiB guard exited 0 with 181,059,584 B peak RSS.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 21.58 | 46.30 / 72.63 / 126.53 ms | 262/282 | 720 / 287 | 55.02 Hz | 56.73 / 3.86 ms |
| 2 | 22.99 | 43.44 / 67.39 / 122.08 ms | 278/297 | 720 / 302 | 55.66 Hz | 57.11 / 4.91 ms |

The input windows lasted 13.069 and 12.918 seconds. The document reached
12,065.5 and 12,061 CSS pixels before returning to 4.5 and 0 CSS pixels.
The endpoint was completed native frame installation. Both browsers,
drivers and the 3 GiB guard exited 0, with 1,365,590,016 B peak guard RSS.
One-minute host load was 3.71→3.26 and 3.26→3.60 on 18 CPUs. Roughly 93%
of scroll intervals exceeded 16.67 ms. Host load and other shared
build changes prevent attributing the higher observed rate to record storage.

### Resident pages in the free-block pool

The next production receipt `20261125-205709-4a1ea4df` installed executable
SHA-256 `f5fc8b33a6626ba4e16fdb3902c1754c05c6a8ccee0346f3332d3cb43c36b29f`.
A diagnostic resolved the allocator pool symbol in that executable,
checked its generated C field layout, and verified the UUID and slide
of the loaded Mach-O executable. It sampled the locked pool with `mincore`
while Vox loaded and showed the complete live patch.

At the final sample, around 34 seconds after launch, the 44 free blocks
reserved 46,420,928 B. Their resident pages totaled 2,752,512 B.
All 34 samples accounted for every block. Sampled residency peaked at
51,707,904 B earlier in the launch. The small settled pool residency
accounts for little of the diagnostic's 682,610,552 B settled footprint.
The browser, driver and 3 GiB guard exited 0 with a 990,625,792 B peak
guard RSS and one-minute host load 3.63→4.43.

The first browser launch also passed the content audit and exited 0.
Its probe rejected block lengths that ended within a page, so the driver
and guard exited 1. The successful probe rounded the page count for those
mappings and still accounted for their exact logical sizes.

A separate uninstrumented launch of the same executable confirmed the
full patch at 23.01 seconds. It settled at 667,668,344 B over 52 samples,
with a sampled peak of 1,115,640,440 B and one-minute load 3.43→3.39.
Brave completed the expected patch in a normal native window, but reported
hidden document visibility through 59.70 seconds. Restoring and activating
that private window did not restore visible document state. Both browsers
exited 0. The driver and its 3 GiB guard exited 1 with 969,228,288 B peak
guard RSS. The Vox observation is valid on its own. The last complete
Brave comparison remains the control at 354,492,360 B.

### Releasing the DOM attachment workspace

`59b3c7a53` scopes the dense DOM mirror table, fallback identity map and
inline-fragment cache to one attachment traversal. The published mirrors,
text, caret provider and paintable geometry keep their document lifetime.
Copies of a published mirror can still materialize its earlier visual lines.

Nine attachment fixtures passed through the browser module. Both the normal
run and a run with the `DOM layout attachment` and `inline box pieces`
arenas poisoned passed. The native fixture rebuilt the workspace eight
times, checked ownership of the dense slots, fallback entry and pieces,
and kept document-arena growth below 12 KiB. Published text and visual
lines remained readable. The compile and 3 GiB runtime guards exited 0
with 6,487,408,640 B and 36,012,032 B peak sampled RSS.

### Live control before releasing attachment storage

Single-unit C `-prod` receipt `20261125-210603-b2c6160e` published executable
SHA-256 `217ed8355ca8144364a5a96da3786ccdeb0898d635aacd38546c1f7f23d86a44`.
Vox passed the full patch audit at 23.01 seconds. Its settled footprint
was 671,879,032 B across 52 samples, with a 1,121,702,328 B sampled peak.
Brave loaded the expected title, text, images and viewport, but its
document visibility remained hidden through 59.72 seconds. Its first
activation attempt reported the private process still inactive. Both
browsers exited 0. The driver and 3 GiB guard exited 1 with 978,337,792 B
peak guard RSS. One-minute host load was 5.51→6.12 and 6.12→5.15.

A distinct Brave trial used LaunchServices to open a fresh native instance.
The guard adopted the signed browser PID from the private registry. The
patch text and all 133 images appeared, but at 59.67 seconds the document
still reported hidden visibility and an empty title. The launcher and
browser exited 0. The driver and guard exited 1, with 1,352,269,824 B peak
guard RSS and one-minute host load 3.29→4.58.

### JavaScriptCore collection diagnostic

Four instrumented launches used the same control executable, with a
250 ms native content audit. The probe checked the main Mach-O executable's
UUID, tracked context creation and release, and sampled one live context
group on the main queue about 25 seconds after launch. Each browser passed
the full patch audit before and after its observation window.

The public `JSGarbageCollect` call took 6 µs. The sampled footprint
was 732,778,408 B both immediately before and immediately after the call.
The observation-only run also held steady across its sample. The group
was live in both runs. Upstream implements that public call by reporting
an abandoned object graph. [WebKit JavaScriptCore API implementation](https://raw.githubusercontent.com/WebKit/WebKit/main/Source/JavaScriptCore/API/JSBase.cpp)

A second pinned probe used JavaScriptCore's synchronous debugging collector
and its heap statistics. Heap usage fell from 57,170,359 B to 51,788,125 B
in 5.15 ms. Protected objects stayed at 3,957. Process footprint changed
from 700,338,016 B to 700,518,240 B immediately after collection and was
700,436,320 B one second later. The observation-only run retained its
56,995,816 B sampled heap across the same point. All four browsers,
their drivers and the 3 GiB guards exited 0. The guards sampled
1,017,856,000 B and 996,179,968 B peak RSS. These diagnostic launches
changed the audit cadence and JavaScriptCore calls, so their absolute
footprints vary with instrumentation and live state.

### Live RAM on the attachment workspace build

Single-unit C `-prod` receipt `20261125-212159-e36f0a83` includes
`59b3c7a53` at sealed revision `f2ecdb7f4`. Its executable SHA-256 was
`2b3e7efd95a6e874743f6d486907d231b7d02e9d7fb3cde110c060d84e39649b`.
The production compile and headless smoke guards exited 0, with
7,668,629,504 B and 103,972,864 B peak RSS. Earlier shared attempts
stopped after checkout inputs changed before C preprocessing.

The fresh Vox window confirmed the full patch at 23.03 seconds. It
settled at 721,735,568 B over 52 samples and peaked at 1,180,439,136 B.
Brave completed the full patch but stayed hidden through 59.69 seconds.
Both browsers exited 0. The driver and 3 GiB guard exited 1, with
1,016,971,264 B peak guard RSS. One-minute host load was 3.59→3.50
and 3.50→3.26 on 18 CPUs. The two production builds included other
shared changes and the observations varied across launches.

A separate live diagnostic observed the complete patch at 3.22 seconds.
It logged 46 attachment workspaces totaling 295,648 B of cursor use.
The largest used 11,696 B, with 1,417 dense slots. The live document
created zero inline-fragment cache entries in these traversals.
The browser, driver and 3 GiB guard exited 0, with 963,575,808 B peak
guard RSS and one-minute host load 3.26→3.29. The workspace total
measures released allocation cursors over the launch.

### Native scrolling on the attachment workspace build

Two fresh launches passed the complete patch audit at 1024×768 and scale 2.
They used direct HTTPS, private profiles and caches, automatic JavaScript,
and 720 precise wheels at nominal 60 Hz with delta 16. Input began 23 seconds
after the matching title and reversed at event 360. Both runs pinned the
same AVIF and adblock helper hashes as the relayout map trials.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 22.87 | 44.06 / 68.32 / 120.36 ms | 267/292 | 720 / 295 | 56.31 Hz | 56.44 / 10.36 ms |
| 2 | 22.65 | 44.87 / 67.62 / 122.90 ms | 275/296 | 720 / 301 | 55.02 Hz | 62.13 / 6.74 ms |

The input windows lasted 12.769 and 13.069 seconds. The document reached
12,061 and 12,062.5 CSS pixels, then returned to 0 and 3.5. The endpoint
was completed native frame installation. Both browsers, drivers and the
3 GiB guard exited 0, with 1,354,563,584 B peak guard RSS. One-minute host
load was 3.74→4.81 and 4.81→3.86 on 18 CPUs. The observed rates were within
the prior relayout map build's range and missed most 60 Hz deadlines.

All nine SVG source-switch and paint-server reftests were pixel-exact at
800×600. The pinned build, helpers and reference files stayed unchanged.
The capture, comparison and 3 GiB guard exited 0 with 185,024,512 B peak RSS.

### Footprint regions on the attachment workspace build

Another fresh launch of the same executable passed the full patch audit at
23.02 seconds. It settled at 784,912,272 B across 54 samples and peaked at
1,236,832,912 B. A macOS `footprint` snapshot after the 12-second observation
reported the same settled total for the main process. The largest dirty
categories were 509,853,696 B of untagged mappings, 104,267,776 B of WebKit
Malloc and 103,956,480 B across IOSurface, IOAccelerator and unmapped
graphics allocations. The memory tool, browser, driver and 3 GiB guard
exited 0. The guard sampled 1,097,170,944 B peak RSS. One-minute host
load was 4.16→5.22 on 18 CPUs.

## Resident allocation owners and pending style invalidations

The live control was single-unit C `-prod` receipt `20261125-212936-1293ba54`,
with executable SHA-256
`29080a84257991cb8e599d92a2fc2b0e36c08bad7df0add03d9e78862ba04a11`.
Both launches used fresh profiles and caches, direct HTTPS and a 1024×768
document at scale 2. The complete patch audit checked the visible document,
title, 133 images and the existing 15,620-byte text digest. The memory
endpoint was the median across the last three seconds of a 12-second
observation starting at the first successful audit.

| Vox control | First passing audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Allocation tracing | 23.00 s | 702,697,336 B | 1,125,879,672 B | 52 |
| Standard launch | 23.04 s | 662,703,968 B | 1,106,563,440 B | 54 |

The temporary diagnostic checked the executing Mach-O UUID and allocator
symbol range. It tracked V allocator block creation and frees, then
sampled resident pages with `mincore` on the main queue. At about 35 seconds,
526 live blocks accounted for 419,069,952 resident bytes, with 119,655
observed creations, 119,129 retires and no dropped records. The main
navigation document arena accounted for 294,322,176 resident bytes in
266 blocks. The main thread's base arena accounted for 82,821,120 bytes.
The separate `footprint` snapshot reported 702,566,264 B physical footprint
and 425,820,160 B dirty untagged mappings. Resident pages and physical
footprint are distinct accounting measures.

Seven main document blocks totaling 15,433,728 resident bytes had grown
while converting CSS plans to DOM invalidation rules. Another 22 blocks
totaling 22,495,232 resident bytes had grown while constructing selector
invalidation caches. Growth stacks classify the allocation that opened a
block. They can include bytes subsequently used by other call paths.
Both Vox processes, their drivers and the 3 GiB guards exited 0, with 976,224,256 B
and 968,441,856 B peak guard RSS. One-minute host load was 5.72→5.56
and 8.83→7.29 on 18 CPUs.

`18c44dfcf` scopes CSS plan merges and DOM payload conversion to the
native document's pending invalidation batch. It builds the rule cache
before entering that arena. Descendant and sibling dispatch can continue
reading the plans until the queue drains, and document closure releases any
outstanding batch.

Six staged preallocation cases passed normally and with the pending-plan
and selector-construction arenas poisoned at retirement. The native case
tested a lazy rule-cache rebuild, three class toggles across both descendant
and sibling selectors, placement of queued match data outside the document
arena, public snapshot reads after retirement, and closure with pending
work. The other cases covered existing inert, relational and local-link
invalidation behavior. The compile and 3 GiB test guards exited 0 with
6,473,449,472 B, 10,502,144 B and 36,749,312 B peak RSS.

### Published build and live memory

Single-unit C `-prod` receipt `20261125-214923-2508873f` sealed
`18c44dfcf`. The executable SHA-256 was
`80a967c9d87ada4663e9f3e2f874eb06812489f7c270a3dc51bbb6f3d58ae430`.
The production compile and headless smoke guards exited 0 at peak RSS of
7,706,673,152 B and 89,473,024 B. The AVIF, adblock helper and adblock
asset hashes matched the control runs.

| Vox candidate | First passing audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Standard launch | 23.05 s | 664,817,552 B | 1,121,473,072 B | 54 |
| Allocation tracing | 23.03 s | 660,213,600 B | 1,117,819,464 B | 52 |

The candidate trace observed 111,076 block creations, 110,596 retires
and zero dropped records. The 480 live blocks accounted for
391,315,456 resident bytes. Main document residency was 251,379,712 B
in 232 blocks. The new pending-plan arena had zero used bytes and
16,384 resident bytes. Zero live block growth stacks included the plan
conversion. The separate selector cache construction still appeared in
22 blocks totaling 22,495,232 resident bytes. The physical footprint
snapshot measured 660,082,528 B overall and 398,098,432 B in dirty untagged
mappings. Both fresh processes, their drivers and the 3 GiB guard
exited 0, with 981,712,896 B peak guard RSS. One-minute host load was
5.36→4.80 and 4.80→5.21.

The traces confirm the allocation lifetime change on the live page.
The standard candidate settled 2,113,584 B above its standard control.
Other shared changes and normal variation across live loads limit
attribution of whole-process differences. The last valid Brave
comparison measured 354,492,360 B. The current macOS session was
screen-locked through the live checks, so a fresh visible Brave
comparison remains pending.

### Live precise scrolling and reference pixels

Two fresh processes per build passed the full patch audit. The guarded
`tools/measure_precise_scroll.py` runs used 720 native precise wheel events
at nominal 60 Hz, delta 16 and reversal at event 360. Input began 23
seconds after the matching title. The viewport was 1024×768 at scale 2
with 112 pixels of chrome, automatic JavaScript, fresh profiles and
HTTP caches, and direct HTTPS. The endpoint was completed native frame
installation after view paint.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 21.25 | 47.11 / 72.64 / 129.54 ms | 255/278 | 720 / 282 | 54.95 Hz | 57.99 / 0.48 ms |
| Control 2 | 22.64 | 44.37 / 67.87 / 122.69 ms | 278/297 | 720 / 302 | 54.81 Hz | 55.08 / 0.16 ms |
| Candidate 1 | 23.63 | 42.12 / 66.00 / 118.62 ms | 284/310 | 720 / 313 | 54.81 Hz | 54.72 / 8.92 ms |
| Candidate 2 | 22.67 | 44.65 / 69.42 / 115.84 ms | 271/294 | 720 / 299 | 55.44 Hz | 56.18 / 6.99 ms |

The input periods were 13.084, 13.119, 13.119 and 12.969 seconds. The
document reached 12,064, 12,061, 12,057.5 and 12,062 CSS pixels, then
returned to the top. All browsers, drivers and 3 GiB guards exited 0.
The control and candidate guards sampled 1,306,214,400 B and
1,354,678,272 B peak RSS. One-minute host load on 18 CPUs was
6.77→6.83, 6.83→5.99, 5.21→3.50 and 3.46→4.73. The two cohorts ran in
build order, with lower host load during the candidate runs. Both
cohorts missed most 60 Hz deadlines.

At 800×600, `nth-child-of-class` and `nth-child-of-has` matched their
upstream pixel references for both builds. Each case produced identical
actual PNG bytes across builds. Both comparison and guard runs exited 0
with 163,627,008 B and 177,291,264 B peak guard RSS.

## Releasing temporary image probe allocations

`369394d25` gives layout's intrinsic-size and isolated SVG source probes
a temporary allocator scope. Intrinsic size returns numeric fields.
Isolated SVG parsing runs in the image document's own storage while the
source probe remains readable. Remote probes use the already parsed URL
and remove its fragment only when looking up the fetch response.

Four focused C-backend preallocation cases passed normally and with
`VOX_ARENA_NO_REUSE='layout image probe'`. The native case read a 256 KiB
extensionless SVG response and probed a missing URL eight times without
advancing the document arena cursor. It checked the parsed SVG's retained
URL, view box and relative child URL after the probe retired. The compile,
standard runtime and poisoned runtime guards exited 0 at sampled peak RSS
of 6,453,919,744 B, 21,381,120 B and 262,144 B.

### Live control

Single-unit C `-prod` receipt `20261125-215649-36a0ec39` published
SHA-256 `14f76a2a6e63d0d8b2de5b88f4c65d6a92cf54a1b283b5ea16cd1e34231de3cb`.
A fresh shared publication superseded the previous planned control before
its launcher started a browser. That attempt exited 1 at the identity check.

The live launches used the 1024×768 viewport at scale 2, direct HTTPS and
fresh private profiles and caches. Both passed the full patch audit with
133 images, 15,620 UTF-8 text bytes and the established normalized digest.
The endpoint was the
median browser process-tree physical footprint over the final three seconds
of a 12-second window after the first passing audit.

| Vox control | First passing audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Standard launch | 23.02 s | 673,419,152 B | 1,090,195,344 B | 51 |
| Allocation tracing | 23.05 s | 699,502,480 B | 1,128,632,232 B | 52 |

The diagnostic checked the running Mach-O UUID, sealed allocator header
layout and symbol address ranges. It tracked main-thread V allocator block
creation and retirement under the intrinsic-size and SVG document probes.
At about 35 seconds, 18 intrinsic-size growth blocks held 18,874,368 B of
resident pages. One SVG document growth block held 1,048,576 B. Together
the two paths accounted for 7,088 tracked creations and 7,069 retirements.
`mincore` reported resident pages for every live mapping. The tracker
dropped zero records. A growth stack attributes the block to its first allocation.
Other allocations can use the same block.

Both fresh processes, their drivers and the 3 GiB guards exited 0 with
929,382,400 B and 963,608,576 B peak guard RSS. One-minute host load was
5.01→5.04 and 4.40→5.73 on 18 CPUs.

### Published build and live memory

Single-unit C `-prod` receipt `20261125-220515-c448ff98` sealed
`6638b0783`, which includes `369394d25`. The executable SHA-256 was
`05da72a103b91f93c7a80af2955f8655c8e058a574f91b4929b7c73b216dea64`.
The sealed C and executable contained the two probe paths. The compile
and headless smoke guards exited 0 with 7,673,004,032 B and 131,072,000 B
peak RSS. An earlier shared attempt stopped before C preprocessing
after checkout inputs changed. The AVIF library, adblock helper and
adblock asset hashes matched the controls.

| Vox candidate | First passing audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Standard launch | 23.01 s | 684,543,888 B | 1,095,258,000 B | 52 |
| Allocation tracing | 23.05 s | 677,711,784 B | 1,096,257,400 B | 52 |

The diagnostic counted all 5,248 tracked intrinsic-size blocks and 700
tracked SVG document blocks as retired at the sample. It dropped zero
records. The control still had 19 blocks totaling 19,922,944 resident
bytes whose growth began in these paths. Both candidate processes, their
drivers and the 3 GiB guard exited 0 at a guard peak of 949,125,120 B.
One-minute host load was 3.91→4.60 and 4.31→3.06 on 18 CPUs.

The live trace confirms the shorter allocation lifetime. The standard
candidate measured 11,124,736 B above its standard control. Whole-browser
results include other shared changes and live-load variation. Brave's
last valid visible observation was 354,492,360 B. The macOS session
reported a locked screen for this cohort, so a fresh visible Brave
comparison remains pending.

### Native scrolling and reference pixels

Both builds passed the live full-patch audit on each of two fresh
`tools/measure_precise_scroll.py` launches. The 1024×768 document used a
scale of 2 and default 112-pixel chrome. The runs used direct HTTPS,
private profiles and HTTP caches, retained OS caches and automatic
JavaScript. After 23 seconds from the matching title, each run sent
720 precise wheel events at nominal 60 Hz with delta 16 and reversal at
event 360. The endpoint was completed native frame installation.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 21.72 | 46.42 / 73.11 / 138.52 ms | 257/281 | 720 / 285 | 55.58 Hz | 58.14 / 5.34 ms |
| Control 2 | 21.91 | 45.10 / 70.50 / 130.71 ms | 263/287 | 720 / 290 | 54.88 Hz | 57.63 / 8.85 ms |
| Candidate 1 | 24.36 | 41.26 / 62.68 / 123.18 ms | 297/320 | 720 / 324 | 54.74 Hz | 62.74 / 10.82 ms |
| Candidate 2 | 22.68 | 43.82 / 68.19 / 119.40 ms | 273/293 | 720 / 301 | 55.66 Hz | 54.30 / 3.18 ms |

The first-to-last input windows lasted 12.935, 13.101, 13.135 and
12.919 seconds. The document reached 12,095.5, 12,063, 12,054.5 and
12,028 CSS pixels and returned to 0, 0.5, 0 and 0. All browsers,
drivers and 3 GiB guards exited 0. The guards sampled 1,319,960,576 B
and 1,320,419,328 B peak RSS. One-minute host load on 18 CPUs was
4.06→4.56, 4.56→4.70, 3.06→2.37 and 2.26→3.74. The cohorts ran in
build order and the candidate had lower host load. Most frame intervals
missed the 60 Hz budget.

The nine SVG source-switch and paint-server reftests were pixel-exact
on both builds at 800×600. All corresponding actual PNGs matched byte
for byte across builds. Reference inputs and runtime hashes stayed pinned.
Both comparison and 3 GiB guard runs exited 0, with sampled peak RSS
of 235,143,168 B and 255,787,008 B.

A separate candidate launch used a repeating 250 ms native audit. It
first observed the complete visible patch at 3.81 seconds. Its browser,
driver and 3 GiB guard exited 0 with 950,255,616 B peak guard RSS and
one-minute host load 4.55→4.20. This diagnostic uses an earlier and more
frequent audit than the RAM cohort.

## Copies at the native Fetch boundaries

`e4cfdf3c1` passes libcurl's callback buffer directly to the receiver.
The receiver copies it synchronously into the stream delivery, sniff and
cache storage that it needs. Fetch's full-body collector reads each
delivered chunk during the callback and appends it to its accumulator.
Public incremental callbacks receive independent storage for asynchronous
consumers.

Twelve focused C-backend preallocation tests passed. They exercised the
native body callback with a reused input buffer, compared received chunk
identity for borrowed and public readers, and checked buffered input,
streamed input, EOF and error behavior. The compile and 3 GiB test
guards exited 0, with 6,506,102,784 B and 19,775,488 B peak RSS.

Six broader socket and proxy fixtures failed under the standalone test
driver. Separate private profiles and the pipe-wait override did not
resolve the failures. A control with the original native callback copy
restored reproduced all six failures, including requests with zero active
transfers before any body delivery. The isolated candidate and control
drivers and 3 GiB guards exited 1, with peak RSS of 13,598,720 B and
25,395,200 B. The control compile exited 0 at 6,499,074,048 B peak RSS.

### Live launches and copy diagnostics

The single-unit C `-prod` control was receipt
`20261125-221521-a0ddf206`, executable SHA-256
`f39a97dd16779ec05ce9dce29864188a6132cd6038d5b1f268450f23e78db2aa`.
The shared build published the candidate source in receipt
`20261125-222108-2ad23468` at sealed revision `f2ddd8a44`, with executable
SHA-256 `d61519f126aea5c731df5e1f46b86de4959dde6eb405c812b5a88b28f5313ca4`.
The generated C contained the borrowed reader path and disassembly showed
that the native body callback's direct array clone was gone. Production
compile and headless smoke guards exited 0 at peak RSS of 7,646,740,480 B
and 122,322,944 B. One later control attempt stopped at the identity check
before launch after the shared bundle changed.

Each accepted launch used live direct HTTPS, fresh private profiles and
HTTP caches, and a 1024×768 viewport at scale 2. The visible page matched
the 133-image, 15,620-byte full-patch audit and normalized text checksum.
Settled footprint is the browser process-tree median across the last
three seconds of the 12-second interval after the first passing audit.

| Launch | First passing audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Control standard | 23.03 s | 688,099,192 B | 1,101,041,528 B | 51 |
| Control growth trace | 23.06 s | 668,929,912 B | 1,083,740,024 B | 52 |
| Candidate standard | 23.04 s | 709,447,568 B | 1,124,503,440 B | 52 |
| Candidate growth trace | 23.02 s | 680,955,744 B | 1,098,993,504 B | 54 |

The first diagnostic interposed byte copies and aborted at browser startup
with exit −6. That driver and its guard exited 1. The replacement diagnostic
checked the running Mach-O UUID, allocator header layout and callsite
addresses. At about 35 seconds it found zero block-growth stacks matching
the two clone callsites on either build. Nine native curl GETs completed
with HTTP 200 and transport result 0 in the candidate trace. The allocator
probe measured block growth, so the number and size of live copies remain
unmeasured. All four accepted browsers, drivers and guards exited 0.
The two control guards and the shared candidate guard sampled 959,692,800 B,
948,846,592 B and 977,633,280 B peak RSS. One-minute host load was
5.58→4.93, 22.54→22.47, 16.85→16.74 and 16.74→11.85 on 18 CPUs.

The standard candidate measured 21,348,376 B above its standard control.
The cohorts include different host load, live resources and shared code
changes. The last valid visible Brave result was 354,492,360 B.
The macOS session was locked during this work.

### Native scrolling on the published bundle

Two fresh launches of the candidate passed the full patch audit using
`tools/measure_precise_scroll.py`. Each used 720 precise native wheels at
nominal 60 Hz, delta 16 and reversal at event 360, starting 23 seconds
after the matching title. The document viewport was 1024×768 at scale 2
with 112 pixels of chrome. Both used automatic JavaScript, direct HTTPS,
fresh private profiles and HTTP caches, and retained OS caches.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 21.19 | 47.61 / 74.82 / 128.48 ms | 257/278 | 720 / 283 | 54.80 Hz | 56.86 / 0.16 ms |
| 2 | 21.75 | 46.53 / 71.32 / 120.42 ms | 266/286 | 720 / 291 | 54.67 Hz | 59.00 / 2.04 ms |

The input windows lasted 13.120 and 13.151 seconds. The page reached
12,065.5 and 12,098.5 CSS pixels and returned to 0 and 3.5. The
endpoint was completed native frame installation. Both browsers,
drivers and the 3 GiB guard exited 0, with 1,279,967,232 B peak guard
RSS. One-minute host load was 9.25→6.87 and 6.87→5.79. The cohort
missed most 60 Hz deadlines.

## Recyclable paint projections for native scripted pages

`1915526ed` uses the native projection owner for scripted documents that
opt into recyclable paint trees. The renderer keeps its current projection
and scene through their usual leases. It skips the additional document-
lifetime box and inline-line templates for these documents.

The static and scripted C-backend preallocation fixtures passed normally
and with the projection arenas poisoned on retirement. The scripted fixture
rebuilt the projection eight times. Growth stayed below 4 KiB in both the
document and base arenas. It exercised the empty template indexes, a text
replacement and an older scene kept readable after the update and after
document retirement. The compile and 3 GiB runtime guards exited 0, at
6,445,432,832 B, 37,421,056 B and 245,760 B sampled peak RSS.

### Live controls

Single-unit C `-prod` receipt `20261125-222108-2ad23468` published
SHA-256 `d61519f126aea5c731df5e1f46b86de4959dde6eb405c812b5a88b28f5313ca4`.
The next completed control was receipt `20261125-223156-8e7b835f`,
SHA-256 `8c500c1fcb804fe33add55c1220e4e82ebef25f8e62d365a02a62474345393ab`.
Its sealed predicate still retained templates on native scripted documents.

Each live launch used a fresh private profile and HTTP cache, direct HTTPS,
and a 1024×768 document at scale 2 with automatic JavaScript. The first
passing audit verified the visible, active patch, loaded fonts, 133 images,
15,620 UTF-8 text bytes and the normalized text checksum. The settled
metric is the median process-tree physical footprint in the last three
seconds of the 12-second window after the first passing audit.

| Vox control | First passing audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Earlier bundle, standard | 23.04 s | 671,829,808 B | 1,085,116,208 B | 51 |
| Current control, standard | 23.02 s | 687,034,304 B | 1,107,382,208 B | 51 |
| Current control, allocation trace | 23.01 s | 672,993,096 B | 1,093,521,224 B | 51 |

The allocation probe checked the running Mach-O UUID, allocator header
layout and symbol addresses. It tracked main-thread V allocation-block
creation and retirement and sampled resident pages with `mincore` at
about 35 seconds. Thirteen blocks first allocated by the box projection
held 6,193,152 resident bytes. Eight additional general tree projection
blocks held 2,899,968 resident bytes. The rebase-specific groups observed
zero block creations. A block may contain allocations from several paths
after the initial growth. The tracker dropped no records and received
resident page counts for every live block it classified.

The browsers, drivers and 3 GiB guards exited 0, with sampled peak RSS of
930,316,288 B, 945,487,872 B and 943,243,264 B in table order. One-minute
host load on 18 CPUs was 12.77→9.01, 4.36→3.49 and 5.21→4.48.

### Published candidate

Single-unit C `-prod` receipt `20261125-223742-eabc2c0f` sealed
`5f35fdbd7`, including `1915526ed`. The executable SHA-256 was
`a107b70532e2de398eb471e48b20cd8a3e923ab5a3fd784c06dbf029551ef29e`.
The sealed C checked native projection recycling in the template policy.
The production and headless smoke guards exited 0 with 7,703,117,824 B
and 137,641,984 B peak RSS.

| Vox candidate | First passing audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Standard launch | 23.04 s | 698,355,600 B | 1,106,382,712 B | 54 |
| Allocation tracing | 23.02 s | 671,911,752 B | 1,093,062,496 B | 53 |

The candidate trace classified ten box projection blocks with
5,095,424 resident bytes and eight other tree projection blocks with
3,997,696 resident bytes. Both traces therefore attributed 9,093,120 B
to these growth stacks. The two candidate browsers, drivers and shared
3 GiB guard exited 0. The guard sampled 964,657,152 B peak RSS. One-minute
host load was 4.84→4.57 and 4.57→4.38.

The standard candidate measured 11,321,296 B above the latest standard
control. The figures include shared build changes and live variation.
The last valid visible Brave result remains 354,492,360 B. The macOS
session was locked during these live trials.

### Native scrolling and reference pixels

The completed native wheel runs passed the full patch audit. Each sent
720 precise wheel events at nominal 60 Hz, delta 16 and reversal at
event 360. Input started 23 seconds after the matching title. The
1024×768 document used scale 2 and 112 pixels of chrome with direct
HTTPS, automatic JavaScript, fresh profiles and fresh HTTP caches.
The endpoint was completed native frame installation.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 21.53 | 46.94 / 73.19 / 130.12 ms | 253/277 | 720 / 282 | 55.88 Hz | 57.79 / 6.17 ms |
| Candidate 1 | 21.77 | 46.87 / 71.76 / 125.82 ms | 258/282 | 720 / 288 | 55.51 Hz | 53.78 / 0.18 ms |
| Candidate 2 | 22.74 | 44.14 / 69.29 / 119.89 ms | 274/293 | 720 / 300 | 55.80 Hz | 56.66 / 0.11 ms |

The second control never emitted a scroll start. The driver killed it at
66 seconds and recorded browser exit −9. The control driver group and
3 GiB guard exited 1 with sampled peak RSS of 1,282,686,976 B. Both
candidate browsers, drivers and the 3 GiB guard exited 0 at
1,280,212,992 B peak RSS. One-minute host load for the four attempts
was 3.49→3.83, 3.83→5.45, 4.38→4.35 and 4.35→3.86. The complete input
periods were 12.867, 12.952 and 12.886 seconds. The page reached 12,030.5,
12,066 and 12,029 CSS pixels and returned to 0, 2 and 1.5. Most scroll
intervals missed the 60 Hz budget.

All twelve screenshot reftests matched their upstream references at
800×600 on both builds. They covered nine SVG cases and three live
selection cases. Each actual PNG also matched its counterpart byte
for byte across builds. Both comparison runs and guards exited 0,
with sampled peak RSS of 254,099,456 B and 255,688,704 B.

A 250 ms repeating audit on a fresh candidate first observed the
complete patch at 3.72 seconds. The browser, driver and guard exited 0
at 942,751,744 B peak guard RSS and one-minute host load 4.47→4.63.
The corresponding control audit was rejected after a shared executable
publication changed the input identity before verification. Its browser
exited 0 and its driver and guard exited 1.

### Remaining resident allocation owners

A separate fresh candidate launch audited the full page at 23.02 seconds.
It settled at 669,880,184 B across 51 samples, with a 1,087,164,280 B peak.
The main-thread allocator inventory validated the same binary and block
header layout. It observed 117,135 block creations, 116,798 retirements
and zero dropped records. The 337 live blocks held 370,606,080 resident
bytes. The main navigation document's arena accounted for 262,209,536 B
in 237 blocks. The main thread's unscoped blocks accounted for another
80,953,344 B.

The largest document growth callsites by resident block bytes were device-
coordinate computed style projections at 15,728,640 B, measurement slot
allocation at 11,288,576 B, map insertion at 8,388,608 B, and committed
layout values lookup at 7,618,560 B. Outside the document, growth callsites
included native JPEG decoding, URLPattern matching and Huffman table
construction. These are block allocations grouped by their growth stacks.
Later allocations can share the same blocks.

The macOS footprint summary reported 375 MB of dirty untagged mappings,
105 MB of dirty WebKit Malloc and 41 MB of dirty IOSurface memory in the
tool's display units. The browser, footprint command, driver and 3 GiB
guard exited 0. The guard sampled 911,720,448 B peak RSS. One-minute host
load was 4.63→3.96.

## Deferring device-coordinate layout caches

`38bb72e2b` keeps the coordinate scale on the computed style. Converting
units and cloning anonymous wrappers had each allocated a full resolved
layout record just to set the scale. On the control's arm64 executable the
allocator reserved 4,664 bytes for each such record. Later layout could
replace it with a newly resolved or shared record. The scale now comes
from the style even when its resolved cache is absent or shared. The
provenance checks still require an equal scale before reusing resolved
geometry.

The staged C-backend preallocation runner executed 13 focused tests, both
normally and with retired native document arenas poisoned. They checked
unresolved projections, old cache ownership, zoom, inherited anonymous
geometry, pending author fonts and independent style mutation. The compile
and 3 GiB runtime guards exited 0 at peak RSS of 6,443,991,040 B and
25,837,568 B.

The live control used single-unit C `-prod` receipt
`20261125-224616-908c6971` at sealed revision `802c8ee36`.
Its executable SHA-256 was
`c589c77625fdea080723c8e1a24b916f4236a6ed3d933b7982eff4ac89491df5`.
The control audit observed layout at scale 2 and JavaScriptCore.

The live memory runs used fresh processes, private profiles and HTTP
caches, direct HTTPS, retained OS caches, automatic scripting and a
1024×768 document at scale 2. They verified the visible patch, complete
readiness, loaded fonts, 133 images and 15,620 UTF-8 text bytes. Replacing
39 generated UUIDs with `<uuid>` yielded the established text digest.
The sampler measured process-tree physical footprint from launch at
50 ms intervals. The settled result is the median in the last three
seconds of a 12-second window after the first passing audit.

Single-unit C `-prod` receipt `20261125-225847-5c0feb90` sealed
`ad17b7df0`, including the scale change and a separate cold text-shaping
change. Executable SHA-256 was
`d5d1b545614a51f6b49f138acec437ed83509a1094e5bde512f1e88402467314`.
The generated C writes the scale directly and omits the eager layout
cache call. The compile and headless smoke guards exited 0 at
7,734,394,880 B and 97,222,656 B peak RSS. Two preceding shared build
attempts rejected changed source inputs before preprocessing.

| Run | Full patch audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Vox control with timing logs | 23.02 s | 690,638,712 B | 1,122,963,320 B | 56 |
| Vox control 1 | 23.01 s | 640,094,048 B | 1,092,850,320 B | 58 |
| Vox control 2 | 23.00 s | 644,222,816 B | 1,089,163,824 B | 56 |
| Vox candidate 1 | 23.02 s | 650,678,088 B | 1,104,548,400 B | 55 |
| Vox candidate 2 | 23.03 s | 660,819,832 B | 1,106,858,592 B | 52 |
| Brave 158.1.100.59 | 23.00 s | 338,255,792 B | 887,070,568 B | 55 |

The candidate settled above both controls run with the same settings and
at 1.92–1.95 times the latest live Brave footprint. All six browsers,
drivers and 3 GiB guards exited 0. Peak guard RSS was 989,954,048 B,
990,707,712 B, 998,522,880 B, 1,003,208,704 B, 1,024,901,120 B and
1,202,372,608 B in table order. One-minute host loads on 18 CPUs were
6.93→6.13, 7.11→6.79, 5.97→6.03, 6.38→7.07, 6.30→5.29 and 10.90→9.86.

Brave reported Chromium `158.0.8127.92`. Its executable and framework
SHA-256 hashes were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
All helper binaries were pinned and the settled process tree contained
six processes. CDP verified the full visible patch initially and at the
endpoint. AppKit observed Brave as active when opening the tab. An
earlier attempt incorrectly used document keyboard focus as the HTML
activity check and rejected the result. Its browser exited 0 and the
driver and guard exited 1 at 1,298,219,008 B peak guard RSS.

The native wheel runs used `tools/measure_precise_scroll.py` with
`VOX_TEST_WINDOW=1`, 112 pixels of chrome and a 23-second settle after
the matching title. They issued 720 precise events at nominal 60 Hz,
delta 16 and reversal at event 360. All completed the patch audit, and
throughput covers the first-to-last input interval. The endpoint was
completed native frame installation.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 19.22 | 52.90 / 83.22 / 148.27 ms | 238/259 | 720 / 292 | 53.35 Hz | 63.83 / 0.21 ms |
| Control 2 | 19.79 | 50.75 / 78.33 / 138.90 ms | 240/259 | 720 / 292 | 54.95 Hz | 76.79 / 0.21 ms |
| Candidate 1 | 19.87 | 51.26 / 78.42 / 129.86 ms | 238/259 | 720 / 293 | 55.17 Hz | 65.94 / 7.55 ms |
| Candidate 2 | 21.36 | 48.18 / 72.17 / 133.94 ms | 254/276 | 720 / 311 | 55.65 Hz | 63.23 / 3.59 ms |

The full input windows were 13.476, 13.085, 13.034 and 12.919 seconds.
The document reached 12,064, 12,033.5, 12,065.5 and 12,065.5 CSS pixels
and returned to 0, 0, 1 and 2.5. One-minute host load was 5.32→6.93,
6.93→7.83, 6.82→6.32 and 6.32→6.43. Both guards and all four drivers
and browser processes exited 0. Peak guard RSS was 1,312,505,856 B for
the controls and 1,271,955,456 B for the candidate. The order and shared
source changes limit attribution, and most intervals missed 60 Hz.

The 250 ms repeating load audit first verified the complete patch after
3.98 seconds on the control and 7.92 seconds on the candidate. The two
browsers, drivers and guards exited 0, with peak guard RSS of 802,996,224 B
and 1,032,601,600 B. One-minute host load was 6.49→6.53 and 6.31→6.13.
These single runs are load diagnostics.

All six 800×600 actual PNGs matched across the builds byte for byte.
Five passed their exact references, covering SVG image replacement,
gradient stop updates, selection, table flex-item layout and a fieldset
legend move. The existing collapsed-border colgroup case differed from
its reference by the same 808 pixels on each build. Its mismatch
returned driver and guard exit 1 for both groups, with peak guard RSS of
181,190,656 B and 165,380,096 B.

## Retiring site-compatibility match workspaces

`aa5f50bd8` scopes the URL serialization, matching inputs and regex VM
workspace to each compatibility-rule lookup. User-agent transformations
and feature enablement still consume the resulting boolean outside that
scope. The regex engine reserves a 2,048-entry VM stack per component.

A C-backend preallocation fixture ran 128 lookups with the built-in rule,
alternating the Dota patch URL and a matching Twitch URL. The earlier
lookup body retained 22,419,277 B in the caller's arena. The scoped
lookup retained zero, with identical match decisions. These are arena
bytes from a synchronous fixture. The compile and 3 GiB runtime guards
exited 0 at 1,655,537,664 B and 32,768 B peak RSS.

All five site-compatibility tests passed normally and with the workspace
poisoned at retirement. The regression test verified zero caller-arena
growth for 64 matching and nonmatching calls. The test compile and
runtime guards exited 0 at 1,419,673,600 B and 2,555,904 B peak RSS.
The default Twitch policy test also passed with poisoning. The two Fetch
identity tests passed with the repository adblock assets supplied explicitly
and the workspace poisoned. Their standalone binary requires those assets.
The first asset-free run exited 1 with a network error.

The published single-unit C `-prod` receipt
`20261125-231123-8745b241` sealed `0dd428a2f`, including the matcher
change and a separate text-shaping worker change. The executable SHA-256
was `62a038841ae78ebfe515f47d2d4b514866aab1de87ed917bc8373563ff025513`.
The sealed C bounds the normal URLPattern call with the scratch scope.
The production and smoke guards exited 0 at 7,649,787,904 B and
100,761,600 B peak RSS. An earlier rebuild rejected changed source
inputs before preprocessing.

| Vox run | Full patch audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Site-compatibility build 1 | 23.01 s | 657,248,096 B | 1,112,150,408 B | 54 |
| Site-compatibility build 2 | 23.04 s | 652,398,408 B | 1,087,672,304 B | 52 |

The two fresh launches used the same viewport, backing scale, caches,
script policy and physical-footprint endpoint as above. Browsers,
drivers and 3 GiB guards exited 0 with 1,018,265,600 B and 971,587,584 B
peak guard RSS. One-minute host load was 3.75→5.05 and 5.05→5.04. Both
live footprints overlap the preceding Vox build's 651–661 MB range.
They are 1.93–1.94 times the latest audited Brave result.

The adblock asset hashes and AVIF library hash matched across the three
builds. The latest adblock helper SHA-256 was
`31dfe96b534e9bf5f14ff05f6f5db53b2f9a0bb2001fb27f9060f92bc034da14`,
versus `8ef704b018d10aee3d88821378ba1baae27f6adde1c60e43c6411ece44e6f0d4`
on the other two builds. Each trial verified its runtime inputs before
and after launch. The shared source and helper changes limit attribution.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Site-compatibility build 1 | 21.22 | 48.26 / 72.70 / 133.00 ms | 254/277 | 720 / 314 | 55.09 Hz | 61.84 / 2.91 ms |
| Site-compatibility build 2 | 19.69 | 52.05 / 78.88 / 140.11 ms | 233/257 | 720 / 292 | 55.09 Hz | 64.19 / 3.35 ms |

Both scroll runs used the same native wheel schedule, audited the complete
patch and ended at the top after reaching 12,097.5 and 12,102 CSS pixels.
Both first-to-last input windows lasted 13.052 seconds. The browsers,
drivers and 3 GiB guard exited 0 at 1,222,967,296 B peak guard RSS.
One-minute host load was 5.27→5.75 and 5.75→6.34. Most intervals missed
the 60 Hz budget.

A fresh 250 ms repeating audit verified the full patch after 4.17 seconds.
The browser, driver and guard exited 0, with sampled peak guard RSS of
855,490,560 B and one-minute host load 6.34→6.87. This was a single
load diagnostic.

## Retiring web font decode workspaces

`2456dfcb0` gives WOFF and WOFF2 conversion a temporary allocation
scope. The synchronous CSS loader validates the converted font and
writes the prepared file before releasing the workspace. The platform
file loader keeps the prepared path. The WOFF2 worker copies its final
bytes or error message for the existing asynchronous handoff.

The live control loaded four WOFF faces from Steam's CDN. It followed
the browser's cancellable native HTTP transport. The font audit
identified three Radiance weights and Reaver Semibold. The focused
allocator-header probe captured a complete load at 23.02 seconds.
It settled at 654,561,096 B across 52 samples with a 1,105,072,688 B
sampled peak. The browser, driver and 3 GiB guard exited 0 with
1,015,431,168 B peak guard RSS. One-minute host load was 2.85→3.72.

The fixture downloaded those four declared WOFF files and matched each
prepared SFNT SHA-256 to the corresponding live audit. The downloaded
inputs were pinned by these SHA-256 hashes.

| Font | WOFF bytes | SHA-256 |
| --- | ---: | --- |
| Radiance | 56,932 | `f2b1132830303932306b66581b95eab185f970710b3ebc058476d4e8713dc9bc` |
| Radiance Bold | 62,296 | `b6cd5bf2884df0ae14852f107ddf3681dcef6172f8b2379859800788829d1de4` |
| Radiance Semibold | 64,084 | `08047e308ef23a87ba3ae1a7bc6cfbb9f4490ad165e5771bc9aaa5d063d41f3e` |
| Reaver Semibold | 57,700 | `7d4c12d932d57afacf58b862fa34f67f6d2183c7d38a12535de64796745b6304` |

With one conversion of each font, the earlier body retained 2,934,649 B
in the caller's arena. The scoped CSS loader retained 1,020 B and
produced the same prepared files. Both fixture runs also matched with
the scratch arena poisoned at retirement. The compile and 3 GiB
runtime guards exited 0 at 2,356,264,960 B and 17,612,800 B peak RSS.

Seven CSS font tests and two platform decode tests passed normally
and with retired font workspaces poisoned. They cover format dispatch,
preservation of WOFF and WOFF2 files, bounded caller-arena growth,
worker results and errors, and deferred delivery after document
retirement. The compile and runtime guards exited 0 with
2,227,093,504 B and 26,116,096 B peak RSS.

### Published browser

The control was single-unit C `-prod` receipt
`20261125-231123-8745b241`, executable SHA-256
`62a038841ae78ebfe515f47d2d4b514866aab1de87ed917bc8373563ff025513`.
The matching candidate mode used receipt `20261125-232916-2c643a96`
at sealed revision `2456dfcb0`. Its executable SHA-256 was
`130dfc955e7acca1feccacdced2695561a7765069c9684b437a986ad4ae4ab9f`.
It also contains a separate cold text-shaping change. The
production and headless smoke guards exited 0 at 7,681,245,184 B and
116,752,384 B peak RSS. A preceding shared build rejected changed
source inputs before preprocessing.

All five 800×600 browser captures matched between the two builds
byte for byte. Font-weight range matched its upstream reference
exactly. SVG text font fallback differed by eight pixels and passed
the existing tolerance. Unicode range, first available font including
whitespace, and space glyph width differed from their references
by 4,883, 4,039 and 5,007 pixels respectively on both builds. The
comparison drivers and guards exited 1 for both groups, with
159,252,480 B and 185,237,504 B peak guard RSS.

The first two memory launches and the initial repeating load audit
returned navigation-error documents. All three browsers exited −15
after their audit watchdogs.
The two scrolling browsers timed out waiting for the patch title
and exited −9. The four driver groups and guards exited 1, with
309,313,536 B, 370,573,312 B, 313,868,288 B and 313,016,320 B peak
guard RSS in that order. Those attempts do not measure the patch.
A subsequent fresh launch of the same executable passed the full
audit at 4.16 seconds with a 250 ms observer. The diagnostic browser,
driver and 3 GiB guard exited 0 at 866,664,448 B peak guard RSS.

### Audited live memory and scrolling

The accepted native launches used fresh processes and private profiles
and HTTP caches, direct HTTPS, automatic author JavaScript, retained
OS caches, and a 1024×768 document at backing scale two. The complete
patch audit matched title, visible activity, readiness, loaded fonts,
133 images, 15,620 UTF-8 patch text bytes and the established normalized
text digest. The four prepared SFNT digests matched across both builds.

Physical footprint was sampled from launch at 50 ms. Settled memory is
the final three-second median of the 12-second window following the
first passing audit.

| Trial | Full patch audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Vox control | 23.03 s | 653,479,704 B | 1,095,290,936 B | 51 |
| Vox candidate 1 | 23.03 s | 614,764,408 B | 1,066,045,664 B | 52 |
| Vox candidate 2 | 23.02 s | 631,623,472 B | 1,074,123,000 B | 51 |

All three browsers, drivers and 3 GiB guards exited 0. Peak guard RSS
was 1,013,039,104 B, 978,862,080 B and 970,850,304 B. One-minute host
load was 4.77→4.24, 3.90→4.78 and 4.78→4.31 on 18 CPUs. The candidate
settled 22–39 MB below the control in these launches. The adblock
helper changed from
`31dfe96b534e9bf5f14ff05f6f5db53b2f9a0bb2001fb27f9060f92bc034da14`
to `73e204046e221207eece84456bc7a27a1c31f61a3982710e4a77b4617684b416`.
The AVIF library and adblock asset hashes stayed equal. The shared
changes and direct live loads limit attribution of the total
difference. Vox still uses 1.82–1.87 times the most recent audited
Brave footprint of 338,255,792 B.

The native scroll checks used `tools/measure_precise_scroll.py` with
`VOX_TEST_WINDOW=1`, 112 pixels of browser chrome, 23 seconds of settling
after the title matched, and 720 wheel events at nominal 60 Hz. Each
wheel event moved by 16 with reversal at event 360. All four launches
passed the patch audit. The endpoint was completed native frame
installation, and throughput spans the whole input window.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 23.00 | 44.25 / 66.89 / 125.12 ms | 276/299 | 720 / 336 | 55.31 Hz | 58.72 / 10.19 ms |
| Control 2 | 22.82 | 44.40 / 67.40 / 122.17 ms | 277/299 | 720 / 335 | 54.88 Hz | 59.94 / 9.98 ms |
| Candidate 1 | 21.78 | 46.05 / 73.60 / 123.94 ms | 262/286 | 720 / 322 | 54.74 Hz | 61.00 / 10.26 ms |
| Candidate 2 | 22.43 | 44.91 / 68.58 / 120.92 ms | 268/292 | 720 / 328 | 55.24 Hz | 63.43 / 5.09 ms |

The input windows were 13.000, 13.100, 13.134 and 13.017 seconds.
The document reached 12,061.5, 12,025.5, 12,064.5 and 12,065 CSS
pixels and returned to 0, 0, 1 and 3.5. All browsers, drivers and
3 GiB guards exited 0. Peak guard RSS was 1,262,583,808 B for the
controls and 1,285,111,808 B for the candidate. One-minute host load
was 4.24→4.30, 4.30→4.62, 4.20→3.99 and 3.99→3.88. The later
candidate observations were slower in build order, with most frames
missing the 60 Hz deadline on both builds.

## Reusing response bodies in raster lookups

`ac35b01f1` lets read-only raster callers borrow a filtered image response
whose body already has process-lifetime storage. Temporary responses still
copy. Script and favicon callers keep their owning byte arrays. The JPEG
and profiled WebP keys hash bytes directly, and profiled WebP shares one
digest between its native-size and raster-scope keys.

The focused C-backend preallocation executable ran nine cases normally and
with temporary response storage poisoned on retirement. The existing
Skia-dependent WebP case skipped in both runs. The cases checked 16 reads
of a 256 KiB body. Each read reused the original pointer, removing 4 MiB
of payload copies from that loop and keeping caller-arena growth below
128 KiB. The tests also checked independently writable owned bytes,
same-URL replacement, temporary-body retirement, and sampled PNG and WebP
pixel ownership. The compile and 3 GiB runtime guards exited 0 at
6,468,796,416 B, 52,658,176 B and 73,891,840 B peak RSS.

### Live raster diagnostic

The control used single-unit C `-prod` receipt
`20261125-234627-f55241b8`, executable SHA-256
`f6013547f1bf1dbd210c61c23f2d3d50e9f3b7fe63191d41e8dd3157d0521a5d`.
A separate injected probe checked the executing Mach-O UUID, the cached
reply branch and its compiled frame layout. It observed retained body
lengths after filtering. Of the 445 successful cached reads, seven raster
reads before input copied 634,223 B. One favicon read copied 1,150 B.
During the input window, 67 background image reads copied 2,954,738 B and
370 PNG sampling reads copied 6,634,230 B. The probe matched the input
clock and reported zero errors or drops. These counts are copying volume.
Retained footprint depends on which caller owns each allocation.

The first probe encoded the last six UUID bytes incorrectly and supplied
no counts. Both probe launches passed the live page audit, and both
browsers, drivers and 3 GiB guards exited 0. The guards sampled
1,258,864,640 B and 1,292,337,152 B peak RSS. In a separate fresh launch
the macOS `sample` command could not attach and exited 255. That browser,
driver and guard exited 0.

### Published browser

Single-unit C `-prod` receipt `20261125-235806-5ecefa76` sealed
`1dbc0e20a` with the image change and separate text shaping changes.
The executable SHA-256 was
`166774cee9a288781560cfd3ad53a15a4ed06835a3ffdb67765fe3ffadc09751`.
The build and headless smoke guards exited 0 at 7,674,789,888 B and
89,210,880 B peak RSS. The AVIF library, adblock helper and adblock assets
were identical across the two bundles. An intervening build of older
sources was superseded while a control run held its reader lease.

### Live memory

Each fresh process used a private profile and HTTP cache, retained OS
caches, used direct HTTPS and author JavaScript, and showed the document
in a 1024×768 native viewport at backing scale two. CDP adjusted the real
Brave window before navigation. The audits checked the visible completed
patch, loaded fonts, 133 patch images, 15,620 UTF-8 text bytes and the
established normalized text digest. The browser process trees were sampled
from launch every 50 ms. Settled footprint uses the last three seconds of
the 12-second window following the passing patch audit.

| Trial | First full audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Vox control 1 | 23.05 s | 640,700,280 B | 1,094,586,784 B | 56 |
| Vox control 2 | 23.02 s | 658,263,928 B | 1,092,079,600 B | 55 |
| Brave 1 | 23.00 s | 333,635,456 B | 858,398,400 B | 53 |
| Brave 2 | 23.00 s | 345,841,536 B | 842,964,864 B | 52 |
| Vox candidate 1 | 23.04 s | 638,029,616 B | 1,103,630,848 B | 51 |
| Vox candidate 2 | 23.04 s | 614,223,640 B | 1,071,731,176 B | 51 |

All browser, driver and 3 GiB guard exits were 0. Peak guard RSS was
946,487,296 B, 934,395,904 B, 919,552,000 B, 893,763,584 B, 943,652,864 B
and 926,711,808 B in table order. One-minute load on 18 CPUs was
5.83→5.49, 5.45→5.34, 4.66→3.89, 4.84→4.87, 4.79→4.95 and 5.07→4.12.
Brave 158.1.100.59 reported Chromium 158.0.8127.92. Its executable
and framework matched the hashes in the device-coordinate cache check
above, and all helper binaries stayed fixed during both trials.

The candidate settled 3–44 MB below the two current controls and used
1.78–1.91 times Brave's observed settled footprint. Its peak footprint
overlapped the two controls. Both Vox cohorts ran in build order.
The shared shaping changes and live workload variation limit attribution.

A separate control memory observation settled at 645,992,264 B. Its
`vmmap -summary` reported 358.2 MiB of dirty untagged memory, 109.1 MiB
of dirty WebKit Malloc, 41.3 MiB of dirty IOSurface and 34.6 MiB of dirty
IOAccelerator graphics memory. The browser, mapping command, driver and
guard exited 0 with guard peak RSS of 974,176,256 B.

The same mapping check on the candidate settled at 668,864,328 B. Its
dirty untagged mappings were 372.8 MiB and dirty WebKit Malloc was
111.4 MiB. IOSurface and IOAccelerator graphics matched the control.
The browser, mapping command, driver and guard exited 0 with peak guard
RSS of 975,159,296 B.

### Native input and reference pixels

The wheel benchmark used 23 seconds of settling after the title matched,
then 720 events at nominal 60 Hz, delta 16, reversing at 360. It counts
changed native frame installations over the full input window. Each
browser completed the patch audit.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 22.09 | 45.82 / 70.44 / 119.74 ms | 269/292 | 720 / 330 | 54.40 Hz | 60.78 / 6.71 ms |
| Control 2 | 22.21 | 45.88 / 70.87 / 125.61 ms | 262/288 | 720 / 328 | 55.44 Hz | 60.00 / 3.19 ms |
| Candidate 1 | 23.03 | 43.82 / 67.01 / 114.46 ms | 278/301 | 720 / 341 | 55.02 Hz | 57.90 / 3.93 ms |
| Candidate 2 | 22.47 | 44.67 / 67.53 / 123.99 ms | 272/294 | 720 / 331 | 54.95 Hz | 57.81 / 7.78 ms |

Input windows lasted 13.217, 12.969, 13.069 and 13.085 seconds. Maximum
scroll positions were 12,030.5, 12,028, 12,060.5 and 12,097.5 CSS pixels.
The final positions were 1.5, 1, 0 and 0.5. All four browser, driver and
3 GiB guard runs exited 0. Peak guard RSS was 1,277,263,872 B,
1,267,073,024 B, 1,225,719,808 B and 1,264,680,960 B. One-minute host load
was 5.34→5.33, 5.38→4.87, 4.95→5.07 and 4.12→4.66. Both builds missed
most 60 Hz deadlines.

The candidate lookup probe independently verified the compiled borrow flag,
retained result, frame layout and executing UUID. It counted 463 borrowed
bodies in the input window, covering 10,189,597 B of encoded data. Four more
borrowed bodies before input covered 618,450 B. One favicon still received
an owning copy of 1,150 B. The probe recorded zero errors or drops and
confirmed the full patch audit. Browser, driver and guard exited 0 at
1,276,788,736 B peak guard RSS.

At 800×600, the five JPEG, CSS background, PNG and WebP captures and two
upstream cases matched across builds byte for byte. SVG source replacement
matched its reference exactly on both. `inline-node` differed from its
reference by 6,106 pixels on both. That existing difference caused the
comparison drivers and guards to exit 1. The five independent image
captures exited 0 on both builds. The guards sampled 191,299,584 B and
212,418,560 B of peak RSS.

A separate 250 ms repeating audit first confirmed the full patch at
4.26 seconds on the control and 3.41 seconds on the candidate. Each
browser, driver and 3 GiB guard exited 0 with peak guard RSS of
768,983,040 B and 671,744,000 B. These launches supply individual
readiness observations.

## Retiring PNG color-profile inflation storage

`b03f447c2` gives the PNG ICC inflater a temporary workspace for its
Huffman tables, decoded history and callback collector. The only data
leaving that workspace is the existing native-owned output. Both accepted
and rejected profiles retire their temporary allocations.

A live control's private HTTP cache contained 112 distinct PNGs. Of those,
64 embedded one ICC profile in three distinct zlib streams, with frequencies
60, 2 and 2. A separate live launch of executable
`166774cee9a288781560cfd3ad53a15a4ed06835a3ffdb67765fe3ffadc09751`
also matched the patch audit. An injected probe validated its loaded UUID
and the inflater's output allocation site, recording 62 successful
allocations of 3,144 B. That browser, driver and 3 GiB guard exited 0 at
931,856,384 B peak guard RSS.

The staged C-backend preallocation fixture inflated the three live streams
at their observed frequencies and verified all 64 decoded profiles
byte for byte. The earlier routine left 1,586,461 B in the caller's arena.
The scoped routine left zero. Both runs reproduced those counts with the
inflation arena poisoned on retirement. The compile and two 3 GiB guards
exited 0 at 394,723,328 B, 32,768 B and 4,915,200 B peak RSS.

Four focused browser tests passed in ordinary and poisoned preallocation
runs. They cover native pixel and profile parity for local and fetched PNGs,
bounded inflation, malformed input, and independent native lifetime
after scope retirement. The compile and 3 GiB runtime guards exited 0
at 6,467,960,832 B, 29,179,904 B and 245,760 B peak RSS.

### Remaining resident allocations

A separate launch of the preceding raster build passed the patch audit
at 23.02 seconds and settled at 640,044,824 B. Its main-thread allocation
probe checked the executing UUID, compiler-emitted block layout and native
allocation callsite. At about 32 seconds, 293 live blocks held
344,965,120 resident bytes across 328,403,607 B of allocation cursor use.
The probe recorded 110,117 creations and 109,824 retirements, with zero
invalid or dropped entries. The largest document arena held 232,570,880
resident bytes across 211 blocks. Unscoped main-thread blocks held
76,496,896 B.

In that document arena, groups opened by selector compound parsing and
by style invalidation union array and map clones held 7,995,392 B and
12,091,392 B respectively. Outside the document arena, one growth stack
ran through URL parsing for the dynamic stylesheet scan. The block held
16,613,376 B of resident pages. Growth stacks identify the allocation
that opened a block. Other callers can contribute bytes to the same block.
The browser, driver and guard exited 0 with peak guard RSS of
957,333,504 B and one-minute load 3.97→3.31 on 18 CPUs.

### Published browser

Single-unit C `-prod` receipt `20261126-000936-6b00b0bd` sealed
`45ec1215e` with the PNG workspace change. Executable SHA-256 was
`677caf7dfe22fe7d78187901fe46878159b330a530859c30028a98afacd67ef4`.
The build and headless smoke guards exited 0 with 7,763,542,016 B and
101,220,352 B peak RSS. All pinned native helpers and resources matched
the preceding raster build.

The two fresh live memory runs used the same audit, viewport, cache
conditions and sampling endpoint as the preceding raster cohort.

| Trial | First full audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| PNG workspace 1 | 23.02 s | 651,317,112 B | 1,111,593,544 B | 51 |
| PNG workspace 2 | 23.05 s | 622,481,176 B | 1,080,185,176 B | 51 |

Browsers, drivers and 3 GiB guards exited 0. Peak guard RSS was
968,900,608 B and 938,065,920 B. One-minute load on 18 CPUs was
4.07→4.17 and 4.52→4.17. Settled and peak footprints overlapped the
preceding Vox cohort. Both runs remained above Brave's observed
333,635,456–345,841,536 B settled footprint.

The build's seven 800×600 captures matched the preceding raster build
byte for byte. SVG source replacement remained pixel-exact, and the
existing 6,106-pixel `inline-node` difference remained. The comparison
driver and guard exited 1 with 189,956,096 B peak guard RSS. The five
independent image captures exited 0. A separate 250 ms audit first saw
the complete live patch at 4.50 seconds. Its browser, driver and guard
exited 0 with 882,245,632 B peak guard RSS.

One fresh scrolling attempt reached the patch title and 133 images but
had 15,236 bytes of patch text, with normalized digest
`bcab9ef7b9ba49bdfcf6464c929aebb3696c84479a65ae4371bd21421e9825a3`.
It delivered all 720 inputs and produced 255 completed publications.
The native browser exited 0. The audit driver and guard exited 1 at
1,264,943,104 B peak guard RSS. Its 19.35 scroll publications per second
describes the incomplete document.

Two complete unprofiled launches used the same wheel schedule and native
frame installation endpoint as the preceding cohort.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| PNG workspace 1 | 21.54 | 47.21 / 69.05 / 126.68 ms | 260/280 | 720 / 317 | 55.31 Hz | 58.77 / 6.88 ms |
| PNG workspace 2 | 20.92 | 49.29 / 74.09 / 126.98 ms | 249/272 | 720 / 309 | 55.31 Hz | 61.27 / 8.65 ms |

Both input windows lasted about 13.00 seconds. Maximum scroll positions
were 12,066.5 and 12,064.5 CSS pixels, ending at 1 and 0. The browsers,
drivers and 3 GiB guards exited 0 with 1,329,905,664 B and 1,268,891,648 B
peak guard RSS. One-minute host load was 4.17→4.56 and 4.96→5.49. These
build-order trials were slower than the preceding cohort, and most
frames on both bundles exceeded the 60 Hz budget.

## Batching stylesheet invalidation and retiring parsed URLs

`d964ede12` accumulates invalidation plans for appended stylesheets in a
temporary arena. It merges the completed additions into the published
cache while preserving readers of the previous match sets. The existing
rule indexes and cascade order stay with the style scope. `6d236c4ff`
scopes URL records and parser temporaries to a stylesheet-key lookup.
The resulting serialized keys keep the caller's lifetime.

A diagnostic on single-unit C `-prod` receipt
`20261126-001521-7e07b98a`, executable SHA-256
`9016aa335116c1a1eb5928a4e3ef9676042442d39c5e43cc45c8cc8156bd2976`,
confirmed that the 11,363-rule Dota stylesheet extends an existing
author cache. The three later author additions also used extensions.
The trace completed the live audit at 23.04 seconds, settled at
679,841,632 B and peaked at 1,141,461,576 B. Browser, driver and 3 GiB
guard exited 0 at 999,260,160 B peak guard RSS. One-minute host load
was 4.68→4.30 on 18 CPUs.

The component comparison started each cache with the 28,766 B AOS
stylesheet and appended the 1,648,921 B Dota stylesheet. The captured
response SHA-256 hashes were
`a73040c660ed6058552e3695e2c99bb943ab3b0bd74c11d8ead94bdd92fa604a`
and `f86324bf8ffa19d8af396df2ac7bee29796aff93ccd50deee4fda952ebd79545`.
The C-backend preallocation fixture measured 26,950,245 B of caller-arena
growth with per-selector publication and 12,878,871 B with batching.
All 4,406 published plans and their property keys and feature flags
agreed. Poisoning the retired staging and publication arenas yielded
the same result. The compile and two runtime guards exited 0, peaking
at 2,213,658,624 B, 403,144,704 B and 403,374,080 B of aggregate RSS.

Eighteen focused cache-extension, selector-invalidation, and scope cases
passed normally and with retired workspaces poisoned. The initial new
assertion compared raw map iteration order with a complete rebuild.
Comparing key membership and plan contents preserves the test of
stylesheet semantics. The first runtime and guard exited 1 at
34,799,616 B peak RSS. The corrected guards exited 0 at 23,003,136 B
and 49,004,544 B.

A separate C-backend fixture resolved the two captured stylesheet URLs
256 times each. The earlier parser path used 1,617,910 B in the caller
arena. The scoped path used 43,264 B and returned the same keys, including
with the arena poisoned. The compile and runtime guards exited 0 at
2,303,819,776 B, 32,768 B and 344,064 B peak RSS. Eleven browser CSS cases
also passed under preallocation, poisoned preallocation and Boehm,
covering URL resolution, cached response MIME and redirect policy,
imports and cache extension. The two compile guards sampled
2,219,737,088 B and 2,201,108,480 B. The 3 GiB runtime guards sampled
22,495,232 B, 884,736 B and 45,547,520 B. All exited 0.

### Live controls

The figures below use fresh visible processes, a 1024×768 native viewport
at backing scale two, private profiles and HTTP caches, direct HTTPS and
automatic scripting. The audits checked the title, readiness, loaded
fonts, 133 patch images and the established normalized digest of 15,620
UTF-8 bytes of patch text. Process-tree physical footprint was sampled
every 50 ms from launch. The settled value is the median of the final
three seconds of the 12-second window following the first passing audit.

| Trial | First full audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Vox control 1 | 23.01 s | 653,315,960 B | 1,110,250,056 B | 55 |
| Vox control 2 | 23.05 s | 636,325,704 B | 1,086,624,256 B | 56 |
| Brave | 23.00 s | 342,008,112 B | 875,471,104 B | 55 |

All browser, driver and 3 GiB guard exits were 0. Peak guard RSS was
962,854,912 B, 943,030,272 B and 918,290,432 B. One-minute host load was
4.00→4.05, 4.45→5.48 and 6.45→6.83. Brave 158.1.100.59 reported Chromium
158.0.8127.92. Its executable and framework matched the pinned hashes
in the prior controls. CDP sized the actual window before navigation and
confirmed the visible complete page at both observation endpoints.

### Native scrolling diagnostic

On the Vox control, a 35 ms slow-frame sampler filled its 1,024-sample
buffer and dropped 70 samples. The browser exited 0, and the diagnostic
driver and guard exited 1 with peak guard RSS of 1,251,409,920 B. A
separate 65 ms configuration captured 132 stacks from 56 slow frames
with zero drops or snapshot failures. The latter run passed the full
patch audit. Its main-thread samples included
`native_end_css_filter_layer` in 95 stacks,
`native_render_css_filter_image` in 48, and Core Image in 59.
Browser, driver and 3 GiB guard exited 0 at 1,268,989,952 B peak guard
RSS. The samples describe the selected slow frames.

### Published browser

Single-unit C `-prod` receipt `20261126-002902-8ebd329a` sealed
`8ba6d0e6d`. Executable SHA-256 was
`68d9c5dd1474bdd62c697e89ce40ed7296535f26cfd1995755e191e0424caed3`.
The build includes both stylesheet changes and a separate display-list
projection change. All pinned native helpers and resources matched the
control. The production and smoke guards exited 0, with sampled peak
RSS of 7,757,840,384 B and 262,144 B. Two preceding build attempts
rejected changing source inputs before C preprocessing.

| Trial | First full audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Vox candidate 1 | 23.01 s | 637,620,064 B | 1,095,471,640 B | 53 |
| Vox candidate 2 | 23.05 s | 633,573,144 B | 1,090,572,608 B | 51 |

Both browser, driver and 3 GiB guard runs exited 0. Peak guard RSS was
966,688,768 B and 940,081,152 B. One-minute host load was 3.86→3.92 and
3.53→3.34. The settled and peak ranges overlapped the Vox controls.
Vox used 1.85–1.86 times the fresh Brave result. The observed
whole-browser footprints cover a live workload and the shared build's
additional engine change.

### Native input and reference pixels

The unprofiled launches used `tools/measure_precise_scroll.py` with a
23-second settle after the title matched. They delivered 720 precise
wheel events at nominal 60 Hz and delta 16, reversing at event 360.
All four passed the full patch audit. The endpoint was completed native
frame installation. Throughput covers the full input window.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 18.59 | 55.55 / 84.14 / 139.44 ms | 223/246 | 720 / 280 | 54.32 Hz | 67.27 / 2.81 ms |
| Control 2 | 15.01 | 68.64 / 102.04 / 140.11 ms | 186/205 | 720 / 230 | 52.66 Hz | 79.39 / 174.66 ms |
| Candidate 1 | 21.13 | 48.75 / 72.85 / 123.48 ms | 256/274 | 720 / 311 | 55.45 Hz | 60.53 / 7.05 ms |
| Candidate 2 | 22.92 | 43.97 / 66.87 / 123.83 ms | 283/301 | 720 / 337 | 54.74 Hz | 84.74 / 4.28 ms |

The input windows lasted 13.236, 13.653, 12.967 and 13.135 seconds.
Maximum scroll positions were 12,038, 12,036, 12,031 and 12,094.5 CSS
pixels. Final positions were 2, 1.5, 0 and 0. All browser, driver and
3 GiB guard exits were 0. Peak guard RSS was 1,257,357,312 B,
1,278,656,512 B, 1,215,725,568 B and 1,270,349,824 B.
One-minute host load was 5.48→6.61, 6.61→7.35, 3.92→3.53 and 3.47→2.70.
The trials ran in build order, with more host contention during the
controls and a shared rendering change in the candidate. Most frames in
each trial exceeded the 60 Hz budget.

The four 800×600 captures for `nth-child-of-class`, `nth-child-of-has`,
`scope-shadow-sharing` and `css-local-link-selector` matched their
upstream references and matched byte for byte across both Vox builds.
Both comparison drivers and guards exited 0. Peak guard RSS was
194,347,008 B and 190,332,928 B.

A separate candidate startup trace observed the same four author-cache
extensions, including the one for the 11,363-rule stylesheet. The
published C routes that extension through the batched builder and bounds
stylesheet URL parsing with its temporary scope. This instrumented
launch passed the audit at 23.01 seconds, settled at 619,974,400 B,
and peaked at 1,074,270,504 B. Browser, driver and guard exited 0 with
932,970,496 B peak guard RSS and one-minute host load 4.85→4.86.

Two separate launches with a 250 ms audit first confirmed the full
patch at 13.41 and 3.15 seconds. A separate timing-log launch confirmed
it at 3.14 seconds and recorded 407 ms for the main response fetch.
All three browser, driver and guard exits were 0, with peak guard RSS
of 908,738,560 B, 700,710,912 B and 722,862,080 B. These live launch
observations show substantial readiness variation.

## Retiring font-face conversion workspaces

`ec99a61ca` parses each transient `@font-face` rule in a short-lived
arena. Converted fonts keep their typed descriptors, source URLs and
modifiers, Unicode ranges, and CSSOM spelling in the document owner.
Raw component trees and discarded descriptors retire after conversion.
Descriptors with an unsupported value graph are reparsed with owned input.

A fresh control with CSS conversion logging observed a deferred conversion
of Valve's 1,648,921-byte `dota_react/main.css`. The captured stylesheet
SHA-256 was
`f86324bf8ffa19d8af396df2ac7bee29796aff93ccd50deee4fda952ebd79545`.
All 736 font rules in those bytes were converted once through each path
in a focused C-backend fixture. Copying each rule's syntax before
conversion grew the caller arena by 15,231,478 B. Publishing the parsed
descriptors grew it by 4,306,303 B, a reduction of 10,925,175 B. The fixture
compared all 736 serialized rules, family names and Unicode ranges after
retiring the source and conversion workspaces. Poisoning both workspaces
preserved the results and byte counts.

Sixteen focused CSS tests covered font connections, descriptor validation,
CSSOM serialization, typed face selection and ownership. Preallocation,
poisoned preallocation, and Boehm runs exited 0. The compile guards
sampled peak RSS of 2,190,540,800 B and 2,191,409,152 B. The guarded fixture
runs exited 0 with peaks of 171,458,560 B and 168,476,672 B. The reported
caller bytes measure scoped allocation in the fixture.

The CSS-logging control passed the full document audit at 23.05 seconds,
settled at 671,338,336 B and reached a sampled peak of 1,113,805,336 B.
Browser PID 31851, driver and 3 GiB guard exited 0. Peak guard RSS was
981,565,440 B, and one-minute host load was 5.32→5.75 on 18 CPUs.

### Production build and live RAM

Single-unit C `-prod` receipt `20261126-004309-1373c9eb` sealed
`e44b088fd` with the font-face changes already in its source inputs.
The completed generated C calls the scoped descriptor publisher and the
receipt records compiler exit 0. The executable SHA-256 was
`d8ef4fdacf3ad11e2ef6cd6a002dbfe7321743594b99c5cd95bf1184484af65e`.
The native helpers and runtime resources matched the preceding control.
The production and startup smoke guards exited 0 at 7,750,090,752 B
and 87,015,424 B peak RSS. This build includes the separate change to
consume paint geometry by worker range.

Both browsers used fresh visible processes, private profiles and HTTP
caches, retained OS caches, direct HTTPS, and a 1024×768 document viewport
at scale two. The complete live patch audit checked title, readiness,
fonts, 133 images and the established normalized text digest. Brave's
window was sized through CDP before navigation. Simultaneous process-tree
physical footprint was sampled every 50 ms from launch. The settled
value was the median during the final three seconds of a 12-second
observation after the 23-second audit.

| Trial | PID | First full audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Brave | 42351 | 23.02 s | 333,717,376 B | 897,965,952 B | 52 |
| Vox 1 | 43426 | 23.05 s | 632,016,784 B | 1,089,032,872 B | 51 |
| Vox 2 | 44675 | 23.04 s | 631,213,848 B | 1,096,700,248 B | 51 |

All browser, driver and 3 GiB guard exits were 0. Guard RSS peaks were
906,756,096 B, 950,648,832 B and 960,020,480 B. One-minute host load was
4.33→5.08, 5.47→4.73 and 4.05→4.88. Brave 158.1.100.59 reported Chromium
158.0.8127.92. The installed executable SHA-256 was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`.
The framework SHA-256 was
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Executable, framework and helper hashes were unchanged at the final audit.
Both Vox caches contained the same captured stylesheet SHA-256.
The new Vox launch samples are 1.6–6.4 MB below the preceding build's
two unprofiled samples. The bundled painting change and live-run
variation limit attribution. Vox used about 1.89 times Brave's settled
physical footprint on this comparison.

### Live precise wheel input

The native driver used `tools/measure_precise_scroll.py` and
`VOX_TEST_WINDOW=1` under the 3 GiB guard. It used the same viewport,
network and profile policy as the memory runs, with a 23-second settle
after the title matched, 720 precise wheel inputs at nominal 60 Hz,
delta 16 and reversal at event 360. Both runs passed the complete
patch audit. The endpoint was completed native frame installation.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox 1 | 22.11 | 46.25 / 69.90 / 123.17 ms | 266/290 | 720 / 328 | 54.81 Hz | 64.93 / 6.08 ms |
| Vox 2 | 21.82 | 47.31 / 72.14 / 126.97 ms | 261/284 | 720 / 321 | 55.24 Hz | 64.26 / 5.29 ms |

The rates cover 13.118 and 13.017 seconds from first to last input.
Scroll positions reached 12,065 and 12,063.5 CSS pixels and ended at
0.5 and 0. Browser PIDs were 44080 and 45934. Browser, driver and
guard exits were 0, with peak guard RSS of 1,308,409,856 B and
1,232,961,536 B. One-minute load was 4.73→4.23 and 4.88→4.10.
The prior build published 21.13 and 22.92 scroll-changing frames per
second. Both new runs exceeded the 60 Hz budget on about 92% of scroll
intervals.

### First complete page and reference pixels

Two fresh launches audited the document every 250 ms and first confirmed
the complete patch at 5.67 and 5.40 seconds. Browser PIDs were 47745 and
47974. Browser, driver and 3 GiB guard exits were 0, with peak guard
RSS of 705,806,336 B and 737,411,072 B. Live readiness on the earlier
build ranged from 3.15 to 13.41 seconds.

All four 800×600 actual and reference PNGs matched byte for byte across
builds. The `font-weight-range` and `svg-image-source-switch-same-size`
captures matched their references pixel-exactly. `svg-text-font-fallback`
had eight one-channel differences under its existing tolerance.
`unicode-range` retained its 4,883-pixel mismatch against the upstream
reference, so both comparison drivers and guards exited 1. Peak guard
RSS was 190,889,984 B and 193,150,976 B. Two preceding control invocations
exited 1 during fixture path resolution. The complete run used the
absolute upstream `css/font-weight-range.html` path.

### Resident memory categories

A separate fresh launch passed the complete patch audit at 23.03 seconds.
Its settled process-tree footprint was 606,834,456 B over 52 samples.
The sampled peak was 1,059,426,672 B. At 35 seconds, `vmmap -summary`
reported 314.0 MiB of dirty untagged mappings, 110.9 MiB of dirty WebKit
Malloc, 41.3 MiB of dirty IOSurface and 34.6 MiB of dirty IOAccelerator
graphics memory. These categories describe the main process's mappings.
Browser PID 48198, vmmap, driver and guard exited 0. Peak guard RSS
was 930,054,144 B and one-minute host load was 6.47→4.97.

### Scroll filter stage timings

A separate native-input run enabled CSS conversion and filter stage
logging with the same viewport and input schedule. It passed the full
page audit and observed the same deferred stylesheet conversion.
Between the native input start marker and the batch of input event
records emitted at completion, it recorded 555 direct bitmap filters.
All were 2048×1760 single drop shadows. No bitmap filter stages
were logged before the input start marker. The median filter completion
took 7.20 ms, including 1.44 ms for source preparation, 3.63 ms for
filtering and 1.49 ms for destination drawing. Core Image's median
render took 3.54 ms within the filter stage. The interval includes the
input tail and the timings include logging overhead. Browser PID 48840,
driver and guard exited 0, with 1,269,465,088 B peak guard RSS and
one-minute host load 4.97→5.74.

## Sharing completed stylesheet response text

A fresh control on the `d8ef4fda` executable pinned the same bundle and
used a private profile and HTTP cache at 1024×768 and backing scale two.
An allocator probe checked the running Mach-O UUID, the header record
layout in sealed C, and the exact header allocation return address.
It tracked main-thread creations and all observed header retirements,
then sampled live mapped blocks on the main queue with `mincore`.

| Seconds after executable startup | Live blocks | Allocation cursor bytes | Resident bytes |
| ---: | ---: | ---: | ---: |
| 8.17 | 297 | 293,930,192 B | 313,393,152 B |
| 27.30 | 290 | 304,446,287 B | 324,435,968 B |
| 36.75 | 290 | 304,461,359 B | 324,452,352 B |

The last snapshot followed 111,609 header creations and 111,319
retirements, with zero invalid or dropped entries. The largest arena
was the main navigation document, with 208,306,176 resident bytes across
193 blocks. Unscoped blocks accounted for 75,415,552 resident bytes.
Allocation stacks show where each block first grew. Subsequent allocations
also occupy those pages. A block holding 3,309,568 resident bytes grew
while completing a script-inserted link stylesheet with `bytestr()`.

The fresh document passed the full content audit at 23.06 seconds. Its
settled process-tree footprint was 621,268,784 B and its sampled peak
was 1,073,697,328 B. The diagnostic `vmmap -summary` identified 330.3 MiB
of dirty untagged mappings, 110.1 MiB of dirty WebKit Malloc and 75.9 MiB
across IOSurface and graphics accelerator mappings. Browser PID 54817,
vmmap, driver and 3 GiB guard exited 0. Peak guard RSS was 945,111,040 B.
One-minute host load was 4.57→6.80 on 18 CPUs.

`12b1e926e` gives the link model and CSS parser the same
immutable response text. The script-stylesheet response map can share
an already retained fetch result. Other responses acquire one owned
copy. The HTML byte-response API converts its mutable input once and
shares that text with parsing. MIME and redirect handling continue
through the existing link completion path.

The control's main stylesheet was 1,648,921 B, with the same SHA-256 as
the font-rule fixture above. On a connected script-inserted link, the
earlier path cloned the script response, converted it to a byte array
and constructed two strings. Sharing removes four payload-sized
allocations for a retained response or three for a temporary response.
For these bytes that is 6,595,684 B or 4,946,763 B of payload copying
respectively. These counts describe the exercised ownership paths.

Eleven focused cases passed in the C-backend preallocated browser test
executable, both normally and with the temporary stylesheet source poisoned
at retirement. They checked byte-input ownership, browser-cache and temporary
responses, pointer identity between the script response and link, CSSOM
behavior, load events, and rejected replacements. The compile and two
runtime guards exited 0 with peak RSS of 6,461,472,768 B, 97,550,336 B and
95,371,264 B. The first standalone browser-test invocation lacked the
bundled adblock snapshot path and exited 1. It passed with the canonical
assets selected. The direct HTML module test compiles reached the aggregate
12 GiB guard in Boehm and preallocation configurations. The browser runner
exercised the mutable byte-response API along with the normal link path.

The preceding production browser matched four 800×600 references
pixel-exactly. The fixtures cover paths relative to linked and imported
sheets, case-insensitive stylesheet MIME handling and same-size SVG image
replacement. Its comparison driver and 3 GiB guard exited 0 at 200,622,080 B
peak RSS.

### Published browser

Single-unit C `-prod` receipt `20261126-010909-fb10a9dd` sealed
`12b1e926e` and includes the separate change for compositor raster chunk
bounds from `7e952cef9`. The executable SHA-256 was
`08f9c5c9d9171d72ab10184f76d497df2cf8916bf135c331cbdfd1d879f99c45`.
The frozen compiler inputs exercised the retained-text completion path.
The executable build and startup smoke guards exited 0 at 7,766,147,072 B
and 133,447,680 B peak RSS. Earlier production attempts failed with
no space left on the device during compiler object or linker output.
The shared worker retried through its coalesced requests.

### Live memory

Two fresh `Vox --window-width 1024 --window-height 880` processes opened
the live patch with `VOX_TEST_WINDOW=1`, private profiles and HTTP caches,
direct HTTPS and retained OS caches. The audit used
`VOX_NATIVE_OBSERVATION_DELAY_MS=22000` and confirmed the visible,
complete 1024×768 page at scale two with loaded fonts, 133 images, and
the same digest of 15,620 UTF-8 text bytes. Both caches contained the
previously identified 1,648,921-byte stylesheet. The native helper
and runtime resource hashes matched the control.

| Trial | PID | Full audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Vox 1 | 81675 | 23.03 s | 618,418,016 B | 1,075,434,008 B | 52 |
| Vox 2 | 84186 | 23.04 s | 608,669,488 B | 1,070,567,936 B | 52 |

The process tree was sampled every 50 ms from launch. Settled footprint
is the median of the last three seconds of a 12-second observation
after the successful audit. Browser, driver and 3 GiB guard exits were
0, with sampled guard RSS peaks of 925,794,304 B and 910,508,032 B.
One-minute host load was 3.17→4.12 and 3.76→4.59 on 18 CPUs.

These observations are 12.8–23.3 MB below the preceding production
browser's two memory readings. The executable includes the compositor
change and the live trials have run-to-run variation. The installed
Brave executable and framework matched the identities pinned above.
Vox used 1.82–1.85 times its earlier 333,717,376 B settled measurement.

### Native input

The 3 GiB guard ran `tools/measure_precise_scroll.py` with
`--width 1024 --height 768 --chrome-height 112 --script-policy automatic`,
`--inputs 720 --delta 16 --input-hz 60 --target-hz 60 --reverse-every 360`,
and `--settle-seconds 23 --timeout 66 --require-title 'Dota Patch Notes - 7.42a'`.
Both fresh launches used the same live URL, viewport, profiles and cache
policy as the memory trials and passed the complete patch audit. The
endpoint was completed native frame installation.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox 1 | 21.77 | 46.77 / 69.63 / 122.57 ms | 262/283 | 720 / 320 | 55.31 Hz | 85.75 / 9.06 ms |
| Vox 2 | 20.07 | 49.99 / 77.00 / 128.45 ms | 247/267 | 720 / 304 | 54.05 Hz | 67.46 / 7.80 ms |

The input windows lasted 13.000 and 13.302 seconds. Maximum scroll
positions were 12,064.5 and 12,066.5 CSS pixels, with final positions
of 0 and 2.5. Browser PIDs were 83027 and 84901. Both browser, driver
and guard exits were 0. Peak guard RSS was 1,241,219,072 B and
1,233,715,200 B, with one-minute host load of 4.19→3.76 and 4.59→5.57.
The prior production browser measured 22.11 and 21.82 scroll-changing
publications per second. The two new trials were slower, and roughly
93% of intervals exceeded the 60 Hz frame budget.

### Readiness and pixels

Two fresh launches using `VOX_NATIVE_OBSERVATION_INTERVAL_MS=250`
first confirmed the full patch at 3.98 and 7.17 seconds. Browser PIDs
were 87032 and 87145. Both browser, driver and guard exits were 0, at
728,416,256 B and 915,931,136 B peak guard RSS. The previous two
launches confirmed it at 5.67 and 5.40 seconds.

All four candidate reference comparisons were pixel-exact. The actual
PNGs also matched their respective control PNGs byte for byte. Both
comparison drivers and guards exited 0. The candidate comparison
sampled 212,533,248 B peak guard RSS.

### Candidate allocation trace

A separate instrumented launch passed the complete audit at 23.01 s.
Its settled footprint was 659,443,504 B and its sampled peak was
1,111,593,520 B. At 36.01 seconds the probe accounted for 318 live blocks
with 337,677,394 allocation cursor bytes and 359,219,200 resident bytes.
It observed 123,120 header creations and 122,802 retirements, with zero
invalid or dropped records. The largest document owner accounted for
234,897,408 resident bytes and unscoped storage accounted for 77,922,304 B.

The largest document growth stacks included restoring flex measurement
geometry, recording display commands and converting deferred style rules.
Unscoped growth stacks included native JPEG decoding, UTF-16 conversion
for script strictness metadata, and a streamed Fetch result map insertion.
The first allocation of a block identifies its growth stack. Its final
resident bytes can include later allocations by other callers.

The `vmmap -summary` snapshot reported 363.5 MiB of dirty untagged
mappings and 109.7 MiB of dirty WebKit Malloc. Browser PID 87338, vmmap,
driver and guard exited 0, with peak guard RSS of 989,118,464 B and
one-minute host load 4.87→5.00. This diagnostic and the instrumented control
had different retained arena sizes and settled footprints.

## Script prefix ownership and shared deferred CSS context

`fde7c5620` retires the UTF-16 prefixes and lexer state used to detect
strict mode for external Script Records. The ASCII early exit and token
recognition remain the same. The script record keeps its existing source
and the strict-mode flag.

A fresh control on executable `08f9c5c9` captured 22 scripts from the
live patch. The captured script set totaled 5,740,554 B and included
the 3,694,313-byte `main.js` with SHA-256
`f912b9d309f0a3c22cdb3e7bd70553e064fab00d98db902f20a557f07346cf8f`.
The ordered compact JSON list of URL, length and SHA-256 triples in
cache-key order hashed to
`a5fa816b234a0db183907ebba69438aa729ea40e83ae24d5441a6d2832b47784`.
The C-backend fixture ran the preceding prologue scan and the scoped
scan on those exact bytes. Both identified 18 strict scripts and agreed
on every decision. The old scan left 238,991 B in the caller arena.
The new scan left 0 B, including with the lexer workspace poisoned.
The fixture isolates the lexer allocations within the larger growth
stack seen in the previous allocation trace.

Nine focused metadata and external Script Record cases passed with
preallocation, Boehm and `-gc none`. All three compile guards exited 0,
with sampled peak RSS of 880,705,536 B, 850,919,424 B and 871,088,128 B.
Both captured-script fixture runs exited 0, at 3,571,712 B and
3,932,160 B peak guard RSS.

`e383d7e0c` shares an immutable parsing-parameter snapshot for lazy
style declarations with an empty grammar context. Namespaced and
otherwise context-sensitive rules retain their own snapshots.
The captured 1,648,921-byte stylesheet kept 10,526 deferred declarations
among 11,363 root rules. Whole-sheet conversion in the C-backend fixture
grew the caller arena by 46,660,257 B with per-rule snapshots and
43,797,493 B with the shared snapshot. The complete CSSOM serialization
hashed to the same value, `6543411409047156056`, in both conversions.
Poisoning the retired workspaces preserved the rule counts and hash
with 43,797,492 B of caller growth.

Seventeen focused stylesheet, parameter ownership, and resource URL
cases passed in preallocation and Boehm. The test also checked that
namespaced declarations have independent contexts and that all tested
rules can be realized. The baseline, candidate and Boehm compile guards
exited 0 at 2,242,740,224 B, 2,220,015,616 B and 2,239,479,808 B peak RSS.
The baseline stylesheet fixture exited 0 at 376,635,392 B peak guard RSS.
Candidate fixture peak guard RSS was 371,228,672 B normally and
245,301,248 B with poisoning, with exit 0 on both. An initial fixture
used an incorrect count assertion and exited 1 at 195,887,104 B peak
guard RSS. The corrected test requires the captured count of 10,526.

The fresh control, which logged startup timing, passed the established
full patch audit at 23.05 seconds. Browser PID 93257 settled at
589,860,632 B over 56 samples and peaked at 1,036,947,800 B. Browser,
driver and guard exited 0 at 908,951,552 B peak guard RSS. One-minute
host load was 5.57→6.87 on 18 CPUs.

A fresh Brave 158.1.100.59 launch used Chromium 158.0.8127.92, the
pinned executable and framework above, and a new profile and HTTP cache.
CDP set its actual native window to a 1024×768 viewport at scale two
before direct HTTPS navigation. The full visible audit passed at
23.03 seconds. Process PID 13145 settled at 345,825,176 B over
51 samples and peaked at 869,097,344 B. The metric is simultaneous
process-tree physical footprint sampled every 50 ms from launch.
Settled memory is the median across the last three seconds of the
12-second observation after the audit. The browser, driver and 3 GiB
guard exited 0, with 1,160,986,624 B peak guard RSS. One-minute host
load was 4.65→4.42.

### Published browser

Single-unit C `-prod` receipt `20261126-013053-7d38fb40` sealed
`e383d7e0c`. The executable SHA-256 was
`e9ba606bb96ab23620aa3e1ee0cbcf7a8e48de80abdb4124e4fd2379ce53ebac`.
Its generated C contains both the scoped lexer and the shared CSS
parsing context. The build also includes the raster-extent projection
change from `8d60de35a`.

Three earlier build attempts ran out of disk space. A fourth rejected
changed source inputs before preprocessing. The completed build used
the documented low-space workflow with compiler scratch on a separate
volume and compressed sealed inputs. The production and startup
smoke guards exited 0 at 7,723,450,368 B and 118,849,536 B peak RSS.

### Live memory

Two fresh `Vox --window-width 1024 --window-height 880` processes opened
the live patch with `VOX_TEST_WINDOW=1`, private profiles and HTTP caches,
direct HTTPS, and retained OS caches. The complete content audit and
memory sampling used the same endpoints as the preceding runs.
Both caches contained the same 1,648,921-byte stylesheet. The native
helper and resource hashes matched the preceding production build.

| Trial | PID | Full audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Vox 1 | 17367 | 23.04 s | 616,320,816 B | 1,070,485,992 B | 52 |
| Vox 2 | 19169 | 23.01 s | 618,254,104 B | 1,069,404,624 B | 51 |

Both browser, driver and 3 GiB guard exits were 0. Peak guard RSS was
927,137,792 B and 922,746,880 B. One-minute host load was 3.64→3.46
and 3.82→3.90. The Vox observations overlap the previous unprofiled
608,669,488–618,418,016 B range. Vox used about 1.78–1.79 times the
fresh Brave footprint, a difference of 270.5–272.4 MB. The new build's
additional compositor change and live variation limit attribution.

### Native input and reference pixels

The 3 GiB guard ran `tools/measure_precise_scroll.py` with
`--width 1024 --height 768 --chrome-height 112 --script-policy automatic`,
`--inputs 720 --delta 16 --input-hz 60 --target-hz 60 --reverse-every 360`,
and `--settle-seconds 23 --timeout 66 --require-title 'Dota Patch Notes - 7.42a'`.
The two fresh processes used the same live URL, viewport and cache
policy as the memory runs. Both passed the full patch audit. The
endpoint was completed native frame installation.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox 1 | 22.06 | 46.41 / 69.09 / 122.22 ms | 264/286 | 720 / 323 | 55.45 Hz | 60.81 / 6.10 ms |
| Vox 2 | 22.41 | 45.55 / 68.33 / 124.77 ms | 266/291 | 720 / 329 | 55.37 Hz | 60.42 / 3.26 ms |

The rates cover 12.967 and 12.986 seconds of input. Scroll positions
reached 12,063.5 and 12,062.5 CSS pixels and ended at zero. Browser PIDs
were 18040 and 19723. Both browser, driver and guard exits were 0.
Peak guard RSS was 1,232,781,312 B and 1,244,102,656 B. One-minute load
was 3.26→3.82 and 3.99→3.93. The preceding browser measured 21.77 and
20.07 publications per second. About 91–92% of the new intervals
exceeded the 60 Hz budget.

Both production builds matched the upstream `svg-image-source-switch-same-size`,
`selection-focus-between-text-controls`, and `selection-moves-between-subtrees`
references pixel-exactly. All three actual and reference PNG pairs agreed
byte for byte across builds. Both drivers and 3 GiB guards exited 0
with peak guard RSS of 208,338,944 B and 206,733,312 B.

### First complete page and early shutdown

Two launches with `VOX_NATIVE_OBSERVATION_INTERVAL_MS=250` first matched
the full page audit at 3.19 seconds. Sending AppKit a quit request as
soon as the audit completed triggered a panic because the browser tried
to release the native command replay arena while it was entered. The
stack included `dispose_browser_tab` invoked by `applicationWillTerminate:`
inside a cooperative event pump during `BrowserApp.draw`. Both quit
requests returned 0. Browser PIDs 21803 and 21976, the drivers and the
guards exited 1 at 761,757,696 B and 797,376,512 B peak guard RSS.

Two further fresh launches kept the same audit interval and stayed open
for 12 seconds after the first full audit. They matched that audit at
5.42 and 8.67 seconds and quit cleanly. Browser PIDs were 23009 and
23612. Browser, driver and guard exits were 0 at 931,233,792 B and
945,733,632 B peak guard RSS. The readiness results varied across launches.

## Quitting during a paint checkpoint

`57f27c8d5` defers AppKit termination while cooperative browser work is
active. The request returns to the event pump, and the draw can leave its
native replay arena. When the last work scope ends, the main queue delivers
the original termination call with its sender. A later nested pump waits
for its own work scope to finish before delivering a queued request.

All six `browserwindow` test files passed under the 3 GiB guard at
271,400,960 B peak RSS. The new test uses a fake AppKit receiver to verify
idle delivery, nested work scopes, duplicate requests, and sender lifetime.
The production-allocator test runner executed 17 navigation and native
replay test entries and exited 0. Its compile and runtime guards exited 0
at 6,474,743,808 B and 188,792,832 B peak RSS.

Two managed build attempts hit local disk exhaustion. Single-unit C
`-prod` receipt `20261126-015740-597770fb` used the low-space build workflow
and published the fix along with `c76812e93`'s canvas ink bounds change.
It sealed `57f27c8d5` and produced executable SHA-256
`a3717126c6efe558bf46fd431d017b2acaff5f0f4dc181f713fa9c00f8a73fe9`.
Production and startup smoke guards exited 0 at 7,751,991,296 B and
98,631,680 B peak RSS. Both bundles used AVIF library SHA-256
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The checks also pinned the adblock helper and runtime resource hashes.

An injected regression probe sent `terminate:nil` from the published
browser's `CFRunLoopRunInMode` call during command replay. For each
executable, disassembly identified the call to the cooperative checkpoint
after the replay scratch entry. The probe checked the actual `MH_EXECUTE`
image and return address. Control PID 37569 reached offset `0x1623c4` and
exited 1 with the arena panic. Candidate PID 48635 reached `0x161d58`,
returned to the draw after requesting quit, and exited 0. Both drivers
and 3 GiB guards exited 0 because each observed its expected browser exit.
Their guard RSS peaks were 575,422,464 B and 590,462,976 B. These are
instrumented regression runs, separate from live readiness measurements.

Two ordinary live launches of the earlier executable passed the first
complete audit at 6.43 and 5.42 seconds. They exited 0 after AppKit quit
requests. The prior failures and these clean exits show that early quit
depends on timing. The patched executable passed the first complete audit
at 3.15 and 7.66 seconds, then quit cleanly in both cases. The native
audits ran every 250 ms and checked the 1024×768 viewport at scale two,
a visible complete patch with loaded fonts, 133 images, and the
established digest of the 15,620-byte patch text. The audits saw an
initialized JavaScriptCore runtime. Control PIDs were 34904 and 35122.
Patched PIDs were 48735 and 48825. All quit requests, browsers, drivers
and guards exited 0. Peak guard RSS was 842,694,656 B for the control
pair and 1,029,439,488 B for the patched pair.

### Settled footprint

Fresh native processes opened the live patch over direct HTTPS with
empty private profiles and HTTP caches and retained OS caches. Vox used
`--window-width 1024 --window-height 880` and `VOX_TEST_WINDOW=1`.
Brave set the actual window's content size through CDP before navigation.
Both audited the visible 1024×768 viewport at scale two with the same
complete patch text and image counts. The scheduled audit started at
22 seconds using `VOX_NATIVE_OBSERVATION_DELAY_MS=22000` in Vox. Each
audit was followed by 12 seconds of observation. The median of 50 ms
process-tree physical-footprint samples in the last three seconds of
that observation is the settled value.

| Trial | PID | Scheduled audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Earlier Vox 1 | 41327 | 22.22 s | 601,902,920 B | 1,060,294,496 B | 51 |
| Earlier Vox 2 | 42216 | 22.17 s | 597,053,184 B | 1,050,988,984 B | 50 |
| Brave | 47767 | 22.04 s | 373,841,840 B | 844,292,016 B | 51 |
| Patched Vox 1 | 49108 | 22.18 s | 625,037,128 B | 1,072,500,432 B | 52 |
| Patched Vox 2 | 49895 | 22.17 s | 604,737,328 B | 1,061,573,144 B | 51 |

Browser, driver and 3 GiB guard exits were 0 throughout. Peak guard RSS
was 994,541,568 B for the earlier Vox pair, 1,190,576,128 B for Brave,
and 1,012,973,568 B for patched Vox. One-minute host load across the
18 CPUs was 4.39→3.87, 3.29→3.55 and 3.44→2.50 respectively. All Vox
caches contained the same 1,648,921-byte stylesheet with SHA-256
`f86324bf8ffa19d8af396df2ac7bee29796aff93ccd50deee4fda952ebd79545`.
Brave 158.1.100.59 reported Chromium 158.0.8127.92 and matched the
executable and framework hashes in the preceding comparisons.

The patched production bundle used 231–251 MB more than the fresh Brave
process tree. It also measured above the earlier Vox controls in this
cohort. The two production bundles include different renderer code and
the live measurements vary across launches, which limits attribution.

### Native wheel input

The 3 GiB guard ran two trials with `tools/measure_precise_scroll.py`
on the live page. Both passed the complete patch audit. The settings
were `--width 1024 --height 768 --chrome-height 112 --script-policy automatic`,
`--inputs 720 --delta 16 --input-hz 60 --target-hz 60 --reverse-every 360`,
and `--settle-seconds 23 --timeout 66 --require-title 'Dota Patch Notes - 7.42a'`.
Both used the same viewport, network and cache policy as the memory
runs. The endpoint was completed native frame installation.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox 1 | 21.37 | 47.22 / 75.83 / 131.61 ms | 250/275 | 720 / 311 | 55.88 Hz | 64.53 / 9.59 ms |
| Vox 2 | 21.69 | 47.08 / 71.82 / 124.69 ms | 260/282 | 720 / 318 | 55.31 Hz | 61.20 / 10.42 ms |

The rates use the full 12.867- and 13.000-second input windows. The
scroll positions reached 12,028.5 and 12,095.5 CSS pixels and returned
to zero. Browser PIDs were 50333 and 51248. Both browsers, both drivers
and the guard exited 0 at 1,266,401,280 B peak guard RSS. One-minute
host load was 2.54→3.23 and 3.21→4.45. The previous build measured
22.06 and 22.41 scroll-changing publications/s. About 91–92% of the
updated build's scroll intervals exceeded the 60 Hz budget.

`compare_screenshots.sh` passed `svg-image-source-switch-same-size`,
`selection-focus-between-text-controls` and `selection-moves-between-subtrees`
on both bundles with zero pixel differences. The actual and reference
PNGs agreed byte for byte across builds. Both comparison drivers and
their 3 GiB guards exited 0 at 240,680,960 B and 241,057,792 B peak RSS.

## Sharing scalar geometry in relayout records

`0ae507a89` shares the scalar rare geometry of committed boxes with
their before and after layout records. The source and record detach on
writes. SVG and grid records continue to take independent copies, and
incremental and text-control relayout use the existing copy-on-write
restore path for committed geometry. The snapshot returns by value so
its construction avoids a heap temporary.

A C-backend fixture stored 1,024 scalar snapshots in the same inline
record field as the production caller. The copy path used 344,064 B of
arena storage. The sharing path used 0 B. The fixture checked mutation
from each owner, and the SVG and grid inputs retained their previous
values after the source changed. Disassembly showed the clone call only
in the copy branch of the snapshot function.

The focused runner executed 16 entries covering rare snapshots,
measurement storage, relayout records, incremental replay, and collapsed
table layout. It exited 0 in preallocation, with reuse disabled for
`document geometry` and `relayout records`, and in Boehm. The preallocation
and Boehm compile guards sampled 2,935,668,736 B and 2,992,160,768 B peak
RSS. The optional generic instance checker exceeded the compiler or
process-tree budget in the earlier focused compiles. The successful
focused runs kept the original budgets and used C compilation for that
check. `57f8abf8a` fixed an existing unconditional layout type reference
whose import was gated on preallocation, allowing the same suite to run
under Boehm.

### Signed staging build and live allocation path

Single-unit C `-prod` receipt `20261126-021936-36822c66` sealed
`0ae507a89`. Its compiler and startup smoke guards exited 0 with
7,726,530,560 B and 112,263,168 B peak RSS. The worker stopped before
creating its publication receipt during local disk exhaustion. Live
checks used the signed staged bundle at its original path, with executable
SHA-256 `9b64cf6b89f734a3d934690acd63d18a948d5100e4214e19bc0c0f42ed31d0eb`.
The AVIF library and packaged runtime resources matched the published
control. The staged build also includes the glyph replay geometry change
in `318e180c7`.

An earlier instrumented launch passed the full patch audit and reported
29 layout passes and one bounded incremental relayout. PID 57572,
the driver and the guard exited 0 at 980,303,872 B peak guard RSS.
The staged diagnostic passed the same visible patch audit at 22.18 s
and counted 3,723 shared scalar snapshots. These captures skipped
1,250,928 B of eager record copies before any later detach allocations.
The count describes the record path. PID 83766, the driver and the guard
exited 0 at 971,390,976 B peak guard RSS.

### Live settled footprint

Fresh native browsers used direct HTTPS, the visible 1024×768 document
viewport at scale two, empty private HTTP caches and profiles, and
retained OS caches. The staged and Brave rerun profiles lived on temporary
storage to avoid the local disk limit. At 22 seconds the patch audit
checked the title, complete readiness, fonts, 133 images and the normalized
digest of 15,620 UTF-8 bytes. Settled memory is the median over the last
three seconds of 12 seconds after that audit, sampled at 50 ms intervals.

| Trial | PID | Audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Published control 1 | 61987 | 22.24 s | 598,298,344 B | 1,051,480,432 B | 56 |
| Published control 2 | 63350 | 22.21 s | 594,923,264 B | 1,048,170,960 B | 55 |
| Brave 1 | 79484 | 22.04 s | 339,927,104 B | 861,445,992 B | 52 |
| Brave 2 | 80090 | 22.04 s | 334,291,032 B | 862,756,880 B | 52 |
| Staged Vox 1 | 81563 | 22.15 s | 601,362,248 B | 1,047,335,256 B | 51 |
| Staged Vox 2 | 82674 | 22.18 s | 606,703,360 B | 1,066,340,648 B | 52 |

All browsers, drivers and 3 GiB guards exited 0 for these pairs. Peak guard
RSS was 1,010,499,584 B for the controls, 1,201,438,720 B for Brave,
and 1,007,370,240 B for staged Vox. On the 18-CPU host, one-minute load
was 7.57→7.23, 6.45→5.28 and 5.28→5.31 for the three pairs. Brave's
executable and framework matched the preceding 158.1.100.59 measurements.
An earlier Brave pair retained a first observation of 387,440,656 B at
22.04 seconds plus the same settle interval, with browser exit 0. Local
disk exhaustion interrupted the second audit and sample write, so that
driver and guard exited 1 at 1,258,192,896 B peak guard RSS.

The staged build used 261–272 MB more than the complete Brave pair.
It also measured above the earlier Vox controls. This comparison covers
two production configurations, and execution and host load varied between
launches. The fixture measures the allocation change in isolation.

### Native wheel input and pixels

Two staged-bundle `tools/measure_precise_scroll.py` runs used
`VOX_TEST_WINDOW=1`, the 1024×768 viewport at scale two, 112 pixels of chrome,
and automatic script policy. The tool used direct live HTTPS, empty
private profiles and HTTP caches, retained OS caches, and a 23-second
settle after the patch title appeared. It sent 720 precise wheel inputs
at a nominal 60 Hz with delta 16 and reversed at 360, with a 66-second
timeout. The complete live patch audit passed. The endpoint was completed
native frame installation.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Staged Vox 1 | 21.71 | 46.75 / 69.89 / 121.87 ms | 259/283 | 720 / 321 | 55.16 Hz | 64.14 / 11.34 ms |
| Staged Vox 2 | 20.72 | 48.25 / 76.84 / 137.73 ms | 247/270 | 720 / 307 | 55.16 Hz | 67.50 / 6.12 ms |

The rates use the complete 13.034-second input windows. Scroll position
reached 12,065 and 12,029.5 CSS pixels and finished at 1.5 and 0 pixels.
Browser PIDs were 84329 and 85044. Both browsers, drivers and the 3 GiB
guard exited 0 at 1,301,512,192 B peak guard RSS. One-minute load was
5.15→4.47 and 4.47→5.41. The preceding build measured 21.37 and 21.69
publications/s. About 92% of the staged intervals exceeded the 60 Hz budget.

Both bundles passed `svg-image-source-switch-same-size`,
`selection-focus-between-text-controls`, and `selection-moves-between-subtrees`
pixel-exactly. The fourth case, `column-shrink-to-fit-width-from-item-aspect-ratio`,
differed from its reference by 10,000 pixels on each bundle. All actual,
reference and diff PNGs agreed byte for byte across builds. The flex
mismatch made both comparison drivers and 3 GiB guards exit 1. Their
sampled peak RSS was 251,609,088 B and 261,259,264 B.

### Published production bundle

The resumed managed worker published single-unit C `-prod` receipt
`20261126-022701-0b2e9807`, sealed at `9cdb87bd0` with both layout commits.
The installed executable SHA-256 was
`c484fe2dae9eab8c9ad35782aa142a34a71f96ae2a69b57bbf4f29dbc18ff8ad`.
The production and startup smoke guards exited 0 at 7,735,394,304 B
and 117,358,592 B peak RSS.

Both fresh launches of the installed app passed the same complete
live audit at 22.18 seconds.

| Trial | PID | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: |
| Published Vox 1 | 88570 | 590,925,592 B | 1,039,371,912 B | 51 |
| Published Vox 2 | 89587 | 587,304,800 B | 1,037,225,944 B | 51 |

Both browsers, the driver and the 3 GiB guard exited 0. The guard
observed 961,511,424 B peak RSS, with one-minute host load of 4.81→6.72.
The published readings were 4–11 MB below this turn's earlier Vox
controls and 247–257 MB above the complete Brave pair. The production
bundles, host load and allocation timings varied across the launches.

Two installed-bundle wheel trials used the same native input protocol
and passed the complete patch audit.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Published Vox 1 | 21.40 | 47.19 / 72.78 / 133.35 ms | 261/284 | 720 / 321 | 54.19 Hz | 58.47 / 8.98 ms |
| Published Vox 2 | 21.07 | 48.30 / 75.06 / 122.11 ms | 253/275 | 720 / 311 | 55.10 Hz | 63.40 / 7.42 ms |

The input windows were 13.269 and 13.050 seconds. Scroll positions
reached 12,097 and 12,064 CSS pixels and ended at 1 and 0 pixels.
Browser PIDs were 90827 and 92034. Both browsers, both drivers and the
guard exited 0 at 1,281,327,104 B peak guard RSS. One-minute load was
6.50→7.10 and 7.10→5.80. About 92% of the intervals exceeded the
60 Hz budget.

With reuse disabled for `document geometry` and `relayout records`,
installed PID 93494 passed the complete audit at 22.16 seconds and
recorded 3,198 shared snapshots. The browser, driver and guard exited 0
at 948,633,600 B peak guard RSS. The installed bundle produced the same
12 reference, actual and diff PNG hashes as the control and staged
builds. Its comparison driver and guard exited 1 for the same flex case,
at 251,150,336 B peak guard RSS.

## Releasing native layout slots between passes

`512fd034a` gives each native layout pass its own paged UsedValues
directory, slot chunks and relayout-record maps. Replacement and
deactivation release the entire pass. Rejected relayout and verification
passes use the same release path. Cached documents keep their current
pass while inactive. A copied record rebinds its containing block on
replay. Retired text projections keep references to their original
document-owned line buffers in a smaller lookup.

The focused runner compiled 32 test entry points, covering repeated
native passes, rejected incremental relayout, inactive documents,
retained paint readers, escaped general layout geometry, and copied lazy
text projections. The tests passed in preallocation, with arena reuse
disabled for `native layout pass` and `document geometry`, and in Boehm.
Compile guards exited 0 at 3,020,374,016 B and 2,980,823,040 B peak RSS.
The three 3 GiB runtime guards exited 0 at 82,231,296 B, 43,794,432 B and
64,208,896 B. Focused builds used the C compiler for the generic instance
check within the same build and process-tree budgets.

### Live settled footprint

The control was the single-unit C `-prod` bundle from receipt
`20261126-022701-0b2e9807`, verified at `9cdb87bd0`, with executable
SHA-256 `c484fe2dae9eab8c9ad35782aa142a34a71f96ae2a69b57bbf4f29dbc18ff8ad`.
Fresh launches used direct HTTPS, an empty private profile and HTTP cache,
retained OS caches, native JavaScript and a visible 1024×768 viewport
at scale two. The observation began at 22 seconds and checked the complete
patch, 133 images, 15,620 UTF-8 bytes and the existing normalized digest.
The document font set was loaded with four loaded faces and 732 unloaded
declarations. The settled value is the median for the final three seconds
of a 12-second settle after the audit. Sampling used 50 ms intervals.

| Trial | PID | Audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control A | 8017 | 22.14 s | 616,288,072 B | 1,077,924,256 B | 52 |
| Control B | 9404 | 22.17 s | 577,244,928 B | 1,035,080,048 B | 52 |

Both control browsers and 3 GiB guards exited 0. The guards sampled
996,392,960 B and 937,492,480 B peak RSS. One-minute host load on 18 CPUs
was 4.47→5.94 and 5.94→6.52. Two earlier audit attempts incorrectly
required every declared face to load, including unused faces. They
stopped before the settle window. Browser PIDs 4370 and 5269 exited 0.
The drivers and guards exited 1 at 973,193,216 B and 965,771,264 B
peak RSS. A separate diagnostic launch passed the corrected audit at
22.15 seconds and recorded 41 retirement events over its lifetime.
Browser 15482, the driver and guard exited 0 at 957,005,824 B peak RSS.

Three pinned control reftests passed with zero differing pixels at
800×600 for same-size SVG source switching and live selection between
text controls and between subtrees. The driver and 3 GiB guard exited 0
at 240,926,720 B peak RSS.


### Scrolling control

Two fresh launches of the published control used
`tools/measure_precise_scroll.py` with the same live page audit, viewport,
scale, cache and network policy. The 23-second settle began after the
patch title matched. Each trial delivered 720 native precise wheel
events, nominally at 60 Hz with a delta of 16 and reversal at event 360.
The throughput denominator includes the entire first-to-last input
window. The endpoint is completed native frame installation.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 21.52 | 47.46 / 73.05 / 131.69 ms | 254/278 | 720 / 316 | 55.66 Hz | 62.89 / 11.13 ms |
| Control B | 21.53 | 46.55 / 71.78 / 144.01 ms | 264/287 | 720 / 325 | 53.93 Hz | 59.87 / 5.40 ms |

Browser PIDs 20180 and 21356, drivers and 3 GiB guards exited 0.
Peak guard RSS was 1,240,678,400 B and 1,172,488,192 B. One-minute
load on 18 CPUs was 6.08→5.74 and 5.68→6.72. The page scrolled on both
runs and passed the full patch audit.

### Production build recovery

The managed low-space worker reached frozen input staging in receipt
`20261126-025608-f9bfc4c2`. The receipt did not fit on the local disk.
The 12 GiB compile guard exited 1 at 7,764,918,272 B peak RSS. The
existing request's next attempt, `20261126-025947-d898c2d2`, exhausted
disk space during native module preparation. That attempt left an empty
memory report, and the supervisor could not write its result receipt.

The separate single-unit C `-prod` validation build used temporary
storage for the bundle and receipt. It sealed `05a45d80d`, which includes
the slot change, before its 600-second guard timeout during Clang. The
child exited 137 with 7,695,810,560 B peak guard RSS. It produced no
signed validation executable. The published executable remained the
control for all live observations in this section.

A second focused runner exercised SVG documents through host workspace
retirement and checked incremental layout against full layout. Both
normal and poisoned runs exited 0 under their 3 GiB guards. With
incremental verification enabled, it checked 86 boxes in each of four
comparisons and reported zero geometry mismatches.

Brave's earlier matched live measurements were 334,291,032 B and
339,927,104 B settled. The published Vox control is above both values.
The live memory and scrolling changes for the new layout code still
need a completed browser build.


### Published layout-slot build

The managed worker published single-unit C `-prod` receipt
`20261126-031702-c5d3fabd`, sealed at `97a6416bf` with the layout-slot
change. Executable SHA-256 was
`af7de5b17a896b9ff6a430ad4123ac3bca6ef2d0e8c973e7b1566c755af940dd`.
The compiler and startup smoke guards exited 0 at 8,507,539,456 B and
138,969,088 B peak RSS. The new build also contains the weighted glyph
stripe and initial bitmap clear changes. The AVIF library and runtime
resources matched the preceding control. The compiled adblock worker
changed, and no worker was live in any Vox settled endpoint below.

Fresh live launches used the same complete patch audit, viewport,
backing scale, private profiles and caches, and settle window documented
above. The Vox audit confirmed an initialized JavaScriptCore context.
Brave 158.1.100.59 used Chromium 158.0.8127.92 and a CDP device-metrics
override in a visible window. The Brave launch executable and its
framework were identical in both trials. Their SHA-256 values were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3` and
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.

| Trial in launch order | PID | Audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Brave A | 89563 | 22.00 s | 383,590,392 B | 871,210,976 B | 56 |
| Fresh preceding Vox | 25533 | 22.28 s | 601,427,712 B | 1,039,323,624 B | 56 |
| Published Vox A | 30287 | 22.26 s | 599,215,968 B | 1,062,130,248 B | 56 |
| Brave B | 31468 | 22.00 s | 385,212,360 B | 883,400,672 B | 56 |
| Published Vox B | 32520 | 22.22 s | 589,631,232 B | 1,037,586,752 B | 55 |

All five browsers, drivers and 3 GiB guards exited 0. Peak guard RSS in
order was 933,478,400 B, 897,024,000 B, 908,394,496 B, 926,334,976 B and
897,728,512 B. One-minute host load on 18 CPUs was 36.67→34.76,
26.32→30.87, 22.32→17.01, 16.53→11.66 and 11.66→10.11. The published
Vox readings overlap the preceding cohort and are 204–216 MB above the
fresh Brave observations. Build inputs and host load changed between
the Vox cohorts.

A separate launch with `VOX_INCREMENTAL_LAYOUT_DIAGNOSTICS=1` and arena
reuse disabled for `native layout pass` and `document geometry` finished
the patch audit at 22.17 seconds. Before shutdown it recorded 23 arena
retirements containing 3,997,296 B of geometry slot chunks and
14,379,334 B of combined slot and relayout storage cursor use. These
totals describe released allocations across passes. PID 33450, the
memory-map sampler, driver and guard exited 0 at 906,543,104 B peak
guard RSS.

The three applicable reftests passed pixel-exactly at 800×600. All
nine actual, reference and difference PNGs matched the preceding
build byte for byte. Both drivers and guards exited 0 with 212,107,264 B
and 209,485,824 B peak RSS.

### Memory diagnostics on the preceding build

The fully audited early and lazy filter-context runs used
`VOX_CSS_FILTER_PREPARATION_DIAGNOSTICS=1` and
`VOX_CSS_FILTER_STAGE_TIMES=1`. The lazy run also set
`VOX_DISABLE_EARLY_CSS_FILTER_CONTEXT=1`. The early run prepared one
context in 22.32 ms, and both recorded zero filter renders before the
memory endpoint. Each showed 34.6 MiB resident in graphics accelerator
mappings and 27.5 MiB resident in IOSurface mappings. Settled process-tree
footprints were 570,502,936 B and 576,147,152 B. Both browsers, memory-map
samplers, drivers and guards exited 0. Peak guard RSS was 907,378,688 B
and 879,804,416 B. One-minute host load was 47.55→44.35 and 42.32→37.69.

An injected diagnostic retained the last JavaScriptCore context created
on the main thread through a scheduled callback. Both launches observed
two such contexts, then released the retained reference at 28.45 seconds.
The second launch also called `JSGarbageCollect`. Its process-tree median
fell by 458,752 B from seconds 24–27 to seconds 31–34. The diagnostic
control fell by 16,384 B over the same windows. WebKit Malloc dirty pages
at the endpoint were 106.8 MiB for the control and 110.2 MiB for the
collection trial. The browser PIDs were 10389 and 13129. Both full audits,
browsers, memory-map samplers, drivers and 3 GiB guards succeeded. Peak
guard RSS was 900,595,712 B and 878,477,312 B. These sampled observations
describe the explicit collection and filter preparation experiments.

### Native input and complete patch timing

Four unprofiled application launches used the published bundle and the
same 720-event native wheel schedule and full patch audit as the
preceding control. Each used a separate 3 GiB process-tree guard. The
document scrolled in both directions. The endpoint was completed native
frame installation.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Published A | 11.13 | 92.43 / 146.95 / 209.81 ms | 150/161 | 720 / 181 | 49.71 Hz | 105.82 / 184.09 ms |
| Published B | 15.97 | 64.24 / 99.02 / 170.54 ms | 200/220 | 720 / 246 | 52.18 Hz | 83.46 / 0.25 ms |
| Published repeat A | 16.80 | 61.07 / 96.99 / 142.49 ms | 204/226 | 720 / 259 | 53.45 Hz | 70.44 / 3.93 ms |
| Published repeat B | 16.82 | 63.90 / 94.42 / 163.65 ms | 205/226 | 720 / 259 | 53.50 Hz | 62.55 / 0.25 ms |

The first-to-last input windows were 14.464, 13.778, 13.452 and
13.440 seconds. PIDs 35211, 36307, 39868 and 41306, all drivers and
guards exited 0. Peak guard RSS was 1,203,077,120 B, 1,182,760,960 B,
1,209,942,016 B and 1,229,897,728 B. One-minute host load was
8.21→9.05, 9.05→8.60, 5.82→7.94 and 7.87→7.68. All four unprofiled
runs were slower than the preceding 21.52 and 21.53. Build inputs and
live runtime conditions changed, leaving the cause of that difference
unresolved.

A separate instrumented run with 35 ms stall sampling and filter
stage timings reached 21.56 scroll publications/s over its 12.984 s
input window. It delivered 720 inputs at 55.37 Hz and completed 317
publications. Median, p95 and maximum scroll interval were 47.14,
72.51 and 133.29 ms, with 254 of 280 intervals over budget. Leading
and trailing gaps were 60.05 and 4.49 ms. PID 38329, its driver and
guard exited 0 at 1,181,663,232 B peak guard RSS, with one-minute
load 6.94→6.42. The executable hash and sampled addresses matched
the published Mach-O text symbols. Of 774 samples across 209 slow
frames, 621 included finishing a CSS filter layer, 297 included
rendering the filtered image, and 127 included preparing the source
bitmap. The 584 direct inputs during the wheel run were all 2048×1760
drop shadows. Median source preparation, filtering, and drawing took
1.48, 3.51 and 1.69 ms respectively, with 7.30 ms median total per
completion. These counts describe the instrumented run.

Separate 250 ms audit launches first observed the complete patch at
5.19 and 3.86 seconds on the preceding build, and at 4.41 and 8.41
seconds on the published build. PIDs 14565, 15328, 37163 and 37321,
the drivers and guards exited 0. Peak guard RSS was 795,377,664 B,
779,403,264 B, 777,617,408 B and 935,362,560 B. The timing reports
the first matching audit rather than the exact instant the page became
ready. The earlier runs started under substantially higher CPU load.

### Confirmation on the next production build

The next worker published single-unit C `-prod` receipt
`20261126-033338-20264002`, sealed at `b03fb126e`. The new executable
SHA-256 was
`e0735f1b119bcaec907e0f027d377cc66effa3822939708107d7ee4ca6ae6f65`.
The repository build-input digest matched the previous build at
`b5707ad46b1cf5c827e06c9963a0f698eab508f6695703f47a8c02e7325dfe98`.
This receipt and the earlier `c484fe2d` control used the
`1c4b5a2b` preallocation compiler stage. The `af7de5b1` build used
`6c908c49`. Compile and smoke guards for the new bundle exited 0 at
7,721,418,752 B and 79,724,544 B peak RSS. The previous executable
pin rejected one follow-up filter diagnostic before it launched
a browser. Its driver and guard exited 1 at 31,195,136 B peak RSS.

| Latest Vox | PID | Audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| A | 44722 | 22.24 s | 612,519,728 B | 1,076,630,016 B | 56 |
| B | 45483 | 22.14 s | 592,629,552 B | 1,040,420,728 B | 55 |

Both audited browsers, drivers and 3 GiB guards exited 0. Peak guard
RSS was 932,970,496 B and 905,265,152 B. One-minute load was 6.44→5.97
and 5.97→5.99. These readings were 207–229 MB above the fresh Brave
observations. Both fall within the preceding `c484fe2d` control range.

| Latest Vox | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 19.10 | 53.31 / 83.56 / 146.66 ms | 232/254 | 720 / 290 | 54.06 Hz | 60.22 / 9.74 ms |
| B | 19.87 | 52.00 / 79.84 / 134.27 ms | 240/261 | 720 / 295 | 54.74 Hz | 60.70 / 6.70 ms |

The input windows were 13.300 and 13.134 seconds. Both runs passed
the full patch audit, scrolled, and finished at the native frame
installation endpoint. PIDs 46145 and 47254, drivers and guards
exited 0. Peak guard RSS was 1,219,215,360 B and 1,211,809,792 B.
One-minute load was 5.99→7.05 and 6.89→6.92. About 91–92% of
intervals exceeded the 60 Hz budget. The three reftests produced the
same nine PNG hashes as both preceding builds. The pixel driver and
guard exited 0 at 204,652,544 B peak RSS.

The first complete patch audits arrived at 3.72 and 3.30 seconds.
PIDs 49356 and 49453, drivers and guards exited 0 with 849,494,016 B
and 849,068,032 B peak guard RSS. One-minute load was 6.89→6.50 and
6.50→6.54. Those load observations overlap prior live readiness
results and use the same 250 ms observation schedule.


## Sharing spatial filter input surfaces with Core Image

`840af1338` paints eligible isolated CSS blur and drop-shadow layers
into an RGBA IOSurface. Quartz finishes drawing and unlocks the
surface before Core Image reads it. The image retains the surface if
the filter outlives the bitmap context. Core Image applies the filter over its full extent. If surface creation
fails, Quartz draws into the ordinary bitmap. If the import fails,
Core Image reads the bitmap through its existing data path.

A prototype that omitted the alpha projection differed by one channel
value in 52 of 1,008 comparisons, so the committed path keeps the
projection. The IOSurface prototype matched all 1,008 comparisons
across P3 and sRGB, padded RGBA and BGRA, fractional offsets and
antialiased alpha. Its 3 GiB guard exited 0 at 191,938,560 B peak RSS.
The alpha projection prototype exited 2 at 187,875,328 B.

The native entry-point fixture checked context and IOSurface ownership
after Quartz release and verified shared, ordinary bitmap and copied
input pixel equality at two viewport widths. It included clipped and
empty blur and drop-shadow layers and ran 200 filtered Retina frames
per SVG and CSS repetition. The focused guard exited 0 at
778,125,312 B peak RSS. An initial ownership fixture lacked a
destination context and hit the direct path's guard. The corrected
fixture supplies a destination and exercises the shared input.

All 20 optimized and sanitized native canvas checks passed in a
source-pinned rerun. An earlier run passed its 20 executables and
rejected its receipt after concurrent edits elsewhere in the native
translation unit. The final driver and its 3 GiB guard exited 0 at
880,918,528 B peak RSS. The drop-shadow color fixture passed its
3,072 comparisons at 150,519,808 B peak guard RSS. A focused
sanitizer run reached the fixture's existing 1 GiB RSS assertion
during its SVG repetition with default ASan quarantine settings.
Running with a 16 MiB sanitizer quarantine retained that assertion
and passed the same checks at 935,215,104 B peak guard RSS.

### Native fixture timing

Fresh optimized fixture processes ran the production begin and end
entry points with 128 measured 2048×1760 drop-shadow frames after
eight warmup frames. Timing runs cover frame raster, including
bitmap allocation, drawing, filtering and publishing the fixture's
frame image. Each process used the same compiled code and differed
only in the shared-input switch.

| Input in launch order | Mean per frame | Sampled peak guard RSS | One-minute host load |
| --- | ---: | ---: | ---: |
| Ordinary A | 10.261 ms | 486,457,344 B | 5.80 |
| Shared A | 8.830 ms | 490,094,592 B | 5.80 |
| Shared B | 8.909 ms | 493,518,848 B | 5.98 |
| Ordinary B | 10.020 ms | 496,058,368 B | 5.98 |
| Ordinary C | 10.373 ms | 495,927,296 B | 6.38 |
| Shared C | 8.960 ms | 491,126,784 B | 6.38 |

All six fixtures and 3 GiB guards exited 0. A separate direct
input prototype measured 1.796–2.369 ms for ordinary bitmap import
and 0.056–0.067 ms with shared storage. Both native fixtures use
synthetic content and exclude native wheel delivery.

### Published renderer

The shared worker published single-unit C `-prod` receipt
`20261126-035920-519ffcaf`, verified at `840af1338`.
The executable SHA-256 was
`150e18a517ec1fea4c8a0fbf3ffce2e073fce8e047ffe0fc6867ee19efc25682`.
The compile and startup smoke guards exited 0 at 7,711,604,736 B
and 93,175,808 B peak RSS.
The bundled AVIF library SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The adblock worker SHA-256 was
`73e204046e221207eece84456bc7a27a1c31f61a3982710e4a77b4617684b416`.

Separate live diagnostics used the complete 7.42a patch audit and
the 720-event schedule with a visible 1024×768 document at backing
scale two, automatic scripting, direct HTTPS, empty profiles and
HTTP caches, and retained OS caches. They enabled
`VOX_CSS_FILTER_STAGE_TIMES=1` and sampled macOS process-tree footprint
at 50 ms intervals. The control switched off shared spatial input
with `VOX_DISABLE_SHARED_SPATIAL_FILTER_INPUT=1`. The wheel memory
window starts and ends at observation of the corresponding native
log markers.

| Diagnostic input | Live PID | Direct drop shadows | Median source | Median total filter completion | Wheel peak footprint |
| --- | ---: | ---: | ---: | ---: | ---: |
| Preceding bundle | 66560 | 575 | 1.484 ms | 7.226 ms | 1,306,644,440 B |
| Published shared | 69098 | 672 | 0.068 ms | 5.262 ms | 1,255,247,856 B |
| Published ordinary | 69948 | 608 | 1.389 ms | 6.881 ms | 1,251,643,328 B |

Every direct source was 2048×1760. The shared trial recorded shared
input for all 672 and the ordinary trial recorded ordinary input for
all 608. No direct input was logged before wheel setup in any trial.
The final three seconds before setup had median footprints of
625,823,536 B, 602,197,832 B and 599,756,544 B. The same-binary wheel
peaks were within 4 MB. This change addresses wheel rendering.
The earlier settled target against Brave remains open.

All three browsers, diagnostic drivers and 3 GiB guards exited 0.
Peak guard RSS was 1,270,136,832 B, 1,171,111,936 B and 1,213,087,744 B.
Host one-minute load on 18 CPUs was 5.46→6.13, 5.75→6.58 and
6.86→5.75. The preceding app was verified at `baaede74a` with SHA-256
`efc26952135c94d06b5639f07a6e48d67f5eebb8044b930ea27ac5125cc67de3`.

### Unprofiled native wheel input

Four fresh processes ran the published executable with filter stage
timing disabled. Each used `tools/measure_precise_scroll.py` under
`run_memory_bounded --limit-gib 3` with `VOX_TEST_WINDOW=1`, the live
patch URL, and the following arguments.

```sh
--width 1024 --height 768 --chrome-height 112 --script-policy automatic \
--inputs 720 --delta 16 --reverse-every 360 --input-hz 60 --target-hz 60 \
--settle-seconds 23 --timeout 85 --require-title 'Dota Patch Notes - 7.42a'
```

The driver checked the audit at the configured 22-second observation.
Each audit had all 133 images and the expected 15,620 bytes of patch
text. After normalizing 39 UUIDs, the text SHA-256 was
`a17a1ac87c46cd03abde2d0ae3f58d1a1ff600dd72c10e5ef7187f675ce922fe`
in all four. The driver verified executable, library, resources and
probe inputs throughout each trial. Only the ordinary input trials set
`VOX_DISABLE_SHARED_SPATIAL_FILTER_INPUT=1`.

| Trial in launch order | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Ordinary A | 22.48 | 45.35 / 69.85 / 120.20 ms | 269/293 | 720 / 329 | 55.16 Hz | 61.35 / 6.15 ms |
| Shared A | 23.50 | 42.54 / 64.06 / 132.99 ms | 283/304 | 720 / 342 | 55.58 Hz | 60.65 / 2.16 ms |
| Shared B | 23.81 | 42.38 / 63.00 / 125.48 ms | 287/306 | 720 / 343 | 55.95 Hz | 61.41 / 6.61 ms |
| Ordinary B | 22.05 | 45.39 / 71.30 / 135.61 ms | 269/290 | 720 / 326 | 54.68 Hz | 58.19 / 8.27 ms |

The throughput denominator is the first-to-last input interval.
Those windows were 13.0342, 12.9357, 12.8509 and 13.1503 seconds.
The scroll position reached 12,095.5, 12,055.5, 12,092.5 and 12,059
CSS pixels and returned to zero in all four. Mean scroll-changing
native publications rose 4.5% in pair A and 8.0% in pair B. The
endpoint is completed native layer installation. Shared input missed
the 16.67 ms interval budget in 93–94% of intervals, and its worst
interval was longer in pair A. The live scrolling target remains open.

PIDs 70609, 71372, 72412 and 73302, drivers and guards all exited 0.
Peak guard RSS in launch order was 1,232,453,632 B, 1,201,209,344 B,
1,191,444,480 B and 1,236,860,928 B. Starts were 04:06:25, 04:07:06,
04:07:49 and 04:08:31 MSK on 26 November. One-minute host load on 18
CPUs was 5.75→5.82, 5.75→6.59, 6.59→5.23 and 5.23→5.52. These are
scrolling samples. The settled RAM comparison above used a separate
no-input workload.

Under both input modes, `compare_screenshots.sh` passed
`svg-image-source-switch-same-size`, `selection-focus-between-text-controls`
and `selection-moves-between-subtrees` at 800×600. All nine actual,
reference and diff PNGs agreed byte for byte across input modes.
Both drivers and 3 GiB guards exited 0 at 210,157,568 B and
191,463,424 B peak RSS.

### Settled memory on the shared input build

The no-wheel comparison launched fresh visible windows using direct
live HTTPS, empty private profiles and HTTP caches, and retained OS
caches. Vox used the executable and helper pins above, with
`--window-width 1024 --window-height 880` and `VOX_TEST_WINDOW=1`.
Brave 158.1.100.59 used Chromium 158.0.8127.92. CDP resized its native
window before navigation. Both visible document viewports measured
1024×768 at scale two. The Brave executable and framework SHA-256
matched the preceding 158.1.100.59 cohort. The driver checked binary
and library identity throughout each launch.

At 22 seconds a native Vox audit and a Brave CDP audit checked the
complete document, loaded fonts, 133 images and the normalized
15,620-byte text. The Vox audit confirmed initialized JavaScriptCore.
The observer sampled simultaneous physical footprint for each
browser and its observed descendants every 50 ms. The settled value
is the median of the final three seconds of the 12-second observation
after audit. The peak covers launch through that endpoint.

| Completed trial in launch order | PID | Audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Brave A | 80760 | 22.01 s | 329,588,776 B | 842,244,160 B | 55 |
| Brave B | 81839 | 22.00 s | 323,968,968 B | 823,893,864 B | 55 |
| Vox B | 82760 | 22.16 s | 595,037,976 B | 1,050,791,632 B | 55 |
| Vox repeat | 83459 | 22.16 s | 587,534,152 B | 1,041,879,552 B | 55 |

All four browsers, drivers and 3 GiB guards exited 0. Their peak
guard RSS values were 904,019,968 B, 895,893,504 B, 918,880,256 B and
915,619,840 B in launch order. One-minute host load on 18 CPUs was
5.84→7.17, 7.08→6.35, 6.35→5.03 and 5.03→5.83. An initial Vox launch
ended at the audit after the driver used the wrong key for the
JavaScriptCore initialization check. PID 80198 ended with deliberate
SIGTERM. Its driver and guard exited 1 at 931,119,104 B peak guard RSS.
The two completed Vox launches used the corrected field.

Vox settled 258–271 MB above this Brave pair. After the last endpoint,
`vmmap -summary` exited 0 and reported 299.3 MiB of dirty untagged
memory, 108.9 MiB of dirty WebKit Malloc memory, 41.3 MiB of dirty
IOSurface memory, and 34.6 MiB of dirty graphics accelerator memory
in the Vox process. These mappings identify memory categories.

## Reusing document URL records and returning oversized arena pages

The control was single-unit C `-prod` receipt `20261126-041234-a3ba947b`
at `37600e7cb`. Its executable SHA-256 was
`1857de39258ee5a344ceb711e9a15cbcf292d699dcd7901094acc863ce24913d`.
Fresh Vox windows opened the live URL over direct HTTPS with empty private
profiles and HTTP caches, retained OS caches, and a visible 1024×768
viewport at scale two. The 22-second document audit checked complete
readiness, initialized JavaScriptCore, loaded fonts, 133 images and the
same normalized 15,620-byte text used above. Footprint observations ran
from launch to 12 seconds after audit. The settled value is the median
of 50 ms process-tree samples from the final three seconds.

| Control | PID | Audit | Settled footprint | Sampled peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Arena inventory | 86846 | 22.29 s | 607,555,304 B | 1,063,571,344 B | 55 |
| Standard A | 89485 | 22.17 s | 592,924,440 B | 1,053,970,920 B | 55 |
| Standard B | 90351 | 22.17 s | 601,296,664 B | 1,061,360,008 B | 55 |

Each browser, driver and 3 GiB guard exited 0. Peak guard RSS was
933,429,248 B, 901,955,584 B and 921,337,856 B. One-minute host load
on 18 CPUs was 5.37→6.42, 5.98→4.86 and 4.79→4.64.

### Resident allocator blocks

The diagnostic verified the matching Mach-O UUID, executable code
range for `vmemory_block_new_sized` and the compiler-emitted 80-byte
block header. It counted main-thread block headers in `calloc` and
retired them in `free`. At 35 seconds, `mincore` checked every live
block's mapped pages and counted complete resident pages beyond its
cursor. There were 112,908 creations, 112,619 retirements, and no
dropped or invalid records. The probe compile and 3 GiB guard exited
0 at 2,719,744 B peak RSS.

| Arena owner | Live blocks | Cursor bytes | Observed resident bytes | Resident complete suffix pages |
| --- | ---: | ---: | ---: | ---: |
| Main document | 181 | 199,707,865 B | 197,165,056 B | 1,097,728 B |
| Main thread base | 6 | 74,902,595 B | 74,186,752 B | 0 B |
| All observed blocks | 289 | 292,525,908 B | 317,784,064 B | 29,376,512 B |

`vmmap -summary` exited 0 and showed 324.0 MiB of dirty untagged
mappings and 109.1 MiB of dirty WebKit Malloc. The allocator counts
describe resident pages in tracked main-thread blocks.

Blocks opened by `platform.new_arena` with capacity of at least
1 MiB and cursor use of at most 256 KiB had 23,773,184 B resident
on complete pages beyond their cursors. One SVG background's
initial display-list arena held 4,702,208 B of resident suffix with
2,928 B of cursor use. Other examples included the layout box index,
paint tree projection and computed property page index. A main-thread
base block with 12,337,152 resident bytes opened while parsing the
document URL during a cosmetic-filter refresh. The opening call
classifies the entire block, whose later allocations can have other
owners.

### Focused fixes

`5f2fed87a` keeps the normal warm prefix when a newly created arena
acquires an oversized mapping. It discards complete unused pages
beyond that prefix while the detached first block is still empty.
The test seeded a dirty 2 MiB mapping through the real allocator
pool and forced a new arena to reuse that address. It checked zero
resident suffix pages, preserved capacity and successful later
allocation into the same block. With
`VOX_KEEP_OVERSIZED_ARENA_PAGES=1`, the fixture found more than
1 MiB still resident. The focused tests for empty arenas, live
tails and the shared block pool passed. The tail suite also passed
under arena poisoning. Compile guards exited 0 with 331,628,544 B,
329,613,312 B and 336,379,904 B peak RSS. The three short runtime
guards exited 0, and the control and poison guards peaked at
4,915,200 B and 4,587,520 B.

`55c5c1115` reads the scheme and host from the document's existing
URL record for the GitHub eligibility checks. The ChatGPT cosmetic
check consults the full serialized URL only for its matching host.
The eight focused browser cases passed. They covered GitHub
host normalization and synchronous layout, cosmetic token changes,
URL changes on a live document, ChatGPT authority boundaries, and
zero additional thread-arena cursor bytes for 1,024 repeated Dota
cosmetic-token checks. Both C-backend preallocation compiler guards
exited 0 at 6,500,433,920 B and 6,464,028,672 B peak RSS, and both
3 GiB test guards exited 0. An earlier compile encountered an
in-progress change in the native gradient caller and exited 1 at
1,577,140,224 B guard RSS. Both test binaries were built after that
caller was corrected.

Two attempted readiness controls against the arena-inventory bundle
were rejected at the executable pin before launch after shared
publication. Their drivers and 3 GiB guards exited 1 at 393,216 B
and 770,048 B peak RSS. Fresh controls used the next single-unit C
`-prod` build at `dab58498a` with executable SHA-256
`6bcb5ae36d7c882923a94522315d37b9a1618f19c9bd1200db514526c0b0539a`.
The 250 ms audit schedule first observed the complete patch at
3.59 s and 3.80 s. PIDs 3255 and 3402, drivers and 3 GiB guards
exited 0 with 838,139,904 B and 729,137,152 B peak guard RSS. The
one-minute host loads were 7.40→7.69 and 7.69→7.64.

### Published build

The first production receipt, `20261126-042750-bdec00ed`, ran out
of disk space during Clang. Its compile guard exited 1 at
7,743,504,384 B peak RSS. The managed retry, single-unit C `-prod`
receipt `20261126-043220-919da5d8`, published both fixes at
`55c5c1115`. Its executable SHA-256 was
`94f46582046d4e678e034864bfaf91c731490a38a8cb6d7f24b912c7a2879832`.
The production and startup smoke guards exited 0 at 7,720,910,848 B
and 134,971,392 B peak RSS. This build also includes the native
gradient preparation change in `26b442628`.
The AVIF library SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The bundled adblock worker SHA-256 was
`ab958692215c0dfb1fc44009b54a827bb6e4bef4801d859cfafa9ff25e346582`.

### Page retirement on the live patch

In the same published executable, the warm control set
`VOX_KEEP_OVERSIZED_ARENA_PAGES=1`. Both diagnostic runs pinned the
browser UUID and the address ranges of the allocator and arena
initialization functions. The probe counted successful fixed remaps
whose main-thread stack reached an arena initialization range. Its
compile and guard exited 0 at 2,818,048 B peak RSS.

| Diagnostic | PID | Header creations / retirements | Observed live-block residency | Resident suffix | Fixed remaps / mapped bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| Keep warm | 11812 | 109,994 / 109,722 | 318,226,432 B | 33,259,520 B | 0 / 0 B |
| Retire suffixes | 12847 | 109,540 / 109,265 | 294,633,472 B | 10,846,208 B | 106 / 91,996,160 B |

No probe records were dropped or invalid. All remaps succeeded. The
mapped-byte count is cumulative across reuse. At the snapshot, suffix
residency was 22,413,312 B lower with retirement. Dirty untagged
memory in `vmmap` was 324.5 MiB with warm pages and 302.0 MiB with
retirement. The matched diagnostic physical-footprint medians were
623,251,248 B and 602,181,352 B. Their sampled peaks were 1,087,820,360 B
and 1,068,732,880 B. The complete patch audit passed at 22.34 and
22.16 seconds, with 55 samples in each settled window. Both browsers,
`vmmap`, drivers and 3 GiB guards exited 0 at 960,020,480 B and
928,808,960 B peak guard RSS. Host one-minute load was 6.04→5.55
and 5.51→5.17.

### Uninstrumented settled memory

The same executable ran four fresh private-profile launches in the
order below, with the same viewport, network and audit conditions as
the controls above. Only the warm launches set the page-retirement
override. Each browser, driver and 3 GiB guard exited 0.

| Trial | PID | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Warm A | 13288 | 22.15 s | 616,533,736 B | 1,080,267,144 B | 56 | 933,085,184 B |
| Retire A | 13861 | 22.16 s | 590,155,616 B | 1,041,158,656 B | 56 | 906,297,344 B |
| Retire B | 15312 | 22.18 s | 590,483,248 B | 1,038,503,704 B | 55 | 907,083,776 B |
| Warm B | 16480 | 22.18 s | 608,931,656 B | 1,078,186,472 B | 55 | 925,171,712 B |

Page retirement lowered settled footprint by 26,378,120 B in pair A
and 18,448,408 B in pair B. One-minute host load on 18 CPUs was
5.17→6.54, 6.58→6.78, 7.12→7.08 and 7.08→6.60. The published
retirement measurements were also 2–11 MB below this turn's
preceding-bundle controls. The bundles included different renderer
and URL code, so the same-executable pairs isolate page retirement.
The two preceding native-viewport Brave runs settled at 324–330 MB.
The published Vox build still exceeds that RAM target.

### Patch readiness and reference pixels

The four fresh readiness runs used the 250 ms audit schedule and the
same published executable. The endpoint is the first host observation
of a passing patch audit. This includes browser startup and sampling
delay.

| Trial | PID | First complete audit | Peak guard RSS | One-minute host load |
| --- | ---: | ---: | ---: | ---: |
| Warm A | 20565 | 3.72 s | 786,087,936 B | 9.03→9.19 |
| Retire A | 20735 | 3.58 s | 785,039,360 B | 9.19→9.33 |
| Retire B | 20901 | 3.56 s | 785,842,176 B | 9.71→9.71 |
| Warm B | 21188 | 4.12 s | 864,763,904 B | 10.37→10.74 |

All browsers, drivers and 3 GiB guards exited 0. The retirement
observations overlap the preceding build's load-time observations.
Host load also varied within the published-build comparison.

`compare_screenshots.sh` passed `svg-image-source-switch-same-size`,
`selection-focus-between-text-controls` and
`selection-moves-between-subtrees` with zero pixel differences at
800×600. Its driver and 3 GiB guard exited 0 at 190,873,600 B peak RSS.

### Native scrolling on the published build

`tools/measure_precise_scroll.py` used fresh visible windows, the
same live patch audit, `VOX_TEST_WINDOW=1`, automatic scripts, and
`--width 1024 --height 768 --chrome-height 112 --settle-seconds 23`.
The input schedule was `--inputs 720 --delta 16 --reverse-every 360
--input-hz 60 --target-hz 60`, and the required title was
`Dota Patch Notes - 7.42a`. The driver pinned the executable, bundled
libraries, resources and probe inputs. The warm controls used the
same oversized-page override as the memory comparison.

| Launch order | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Retire A | 14.81 | 69.68 / 111.79 / 137.08 ms | 183/199 | 720 / 212 | 53.52 Hz | 68.86 / 233.72 ms |
| Retire B | 13.80 | 74.32 / 116.87 / 172.95 ms | 176/190 | 720 / 214 | 52.23 Hz | 85.16 / 173.88 ms |
| Warm A | 11.26 | 92.21 / 141.35 / 207.44 ms | 148/159 | 720 / 166 | 50.92 Hz | 109.21 / 203.56 ms |
| Retire C | 11.69 | 86.28 / 168.15 / 215.70 ms | 151/169 | 720 / 196 | 49.72 Hz | 79.30 / 179.18 ms |
| Warm B | 12.36 | 86.50 / 129.36 / 177.00 ms | 160/173 | 720 / 195 | 51.36 Hz | 87.46 / 183.67 ms |

Rates use the complete first-to-last input windows of 13.4341,
13.7669, 14.1199, 14.4617 and 13.9992 seconds. The page reached
12,034, 12,099, 12,060.5, 12,060 and 12,063.5 CSS pixels.
Final positions were 4, 1.5, 0, 1 and 1 CSS pixels. The endpoint
was completed native frame installation. All five browsers, drivers
and 3 GiB guards exited 0 and each passed the document audit.

| Trial | PID | Start MSK | Peak guard RSS | One-minute host load |
| --- | ---: | ---: | ---: | ---: |
| Retire A | 17367 | 04:41:40 | 1,183,875,072 B | 6.60→7.53 |
| Retire B | 18572 | 04:42:25 | 1,174,814,720 B | 7.80→9.49 |
| Warm A | 21491 | 04:43:59 | 1,163,329,536 B | 10.76→14.25 |
| Retire C | 22977 | 04:44:45 | 1,139,654,656 B | 13.99→11.63 |
| Warm B | 24277 | 04:45:32 | 1,165,066,240 B | 11.63→12.95 |

Both warm controls also measured well below the preceding
23.50–23.81 publications/s. The runs had substantially different
host load and overlapping rates at the later higher load. These
measurements leave the source of the scrolling slowdown unresolved.

The first stall diagnostic added `--sample-stalls-ms 5` and
`VOX_CSS_FILTER_STAGE_TIMES=1` to the 720-input workload. It hit
the 1,024-sample capacity and dropped 1,564 samples. Browser PID
25811 exited 0, and the driver and guard exited 1 at 1,160,953,856 B
peak RSS. One-minute host load was 12.95→13.17. Its partial
filter timing log included 379 shared-input drop shadows with a
9.16 ms median filter completion.

A separate diagnostic shortened the schedule to 200 inputs, with
reversal after 100. It passed the patch audit and completed 109
publications over the short input workload. It recorded 635 validated
stacks across 88 slow frames, with zero dropped samples or snapshot
failures. Main-executable addresses used the loaded image base and
Mach-O UUID `BB17BB53-E34D-36F9-B3A1-BB4B2D93EF81`.
Portable shadow drawing appeared in 250 samples, CSS spatial filters
in 139, and gradient drawing in 81. These stack counts can overlap.
Arena creation did not appear in the sampled stacks. All 97 direct
drop-shadow inputs used shared surfaces at 2048×1760. Median filter
completion was 7.17 ms, including 0.105 ms source import, 4.32 ms
filter rendering and 2.08 ms drawing. This diagnostic covers a
shorter wheel path with instrumentation. PID 27805, driver and
guard exited 0 at 1,103,872,000 B peak guard RSS. One-minute
host load was 11.28→16.50.

## Passing finished shape raster storage to Quartz

The preceding shared single-unit C `-prod` build used receipt
`20261126-043959-f3ffda7f` at `ce7f0f945`, with executable SHA-256
`3ec951a1dab52502a1f3b2522ebe43a549bdd4f7bcf860a2006997b74828a0d5`.
The native AVIF library SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.

Fresh Vox processes opened the live patch over direct HTTPS with
private empty profiles and caches and retained OS caches. The document
was 1024×768 at backing scale two with 112 pixels of browser chrome.
Each complete patch audit at the configured 22-second observation
checked loaded fonts, the initialized JavaScriptCore context, 133 images
and the existing normalized text digest of 15,620 bytes. The wheel runs
used `tools/measure_precise_scroll.py` under 3 GiB guards with
`VOX_TEST_WINDOW=1`, the required patch title, 23 seconds of title settle,
720 precise wheel inputs of delta 16 at nominal 60 Hz, and reversal after
360. Throughput covers the full first-to-last input interval. The endpoint
is completed native frame installation.

| Preceding build | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 18.51 | 55.60 / 82.21 / 156.45 ms | 226/246 | 720 / 275 | 54.11 Hz | 65.70 / 0.24 ms |
| B | 17.68 | 58.91 / 86.76 / 122.95 ms | 214/236 | 720 / 271 | 53.86 Hz | 59.83 / 169.68 ms |

The input windows were 13.2867 and 13.3501 seconds. The page moved
12,035.5 and 12,067.5 CSS pixels and returned to zero. The browser
PIDs were 31157 and 32577. Browser, driver and guard exits were 0
throughout. Peak guard RSS was 1,131,167,744 B and 1,138,573,312 B.
Runs started at 04:49:45 and 04:50:27 MSK with one-minute host load
of 7.65→6.94 and 7.43→7.64 on 18 CPUs.

### Shadow publication diagnostics

A separate short profile used 200 inputs with reversal after 100
and a 5 ms stall threshold. PID 33699 recorded 518 valid stacks
across 112 slow frames with zero dropped samples or snapshot
failures. The Mach-O UUID was `CCE88D66-2246-3990-84BA-68BD17122D51`.
Portable shadow replay appeared in 221 sampled stacks,
`draw_shape_on_surface` in 116 and GPU surface readback in 62.
The audit, browser, driver and guard passed at 1,068,515,328 B
peak guard RSS and host load 7.64→8.07.

A second short run enabled `VOX_GG_DIAGNOSTICS=1` and
`VOX_LEAF_RASTER_CACHE_DIAGNOSTICS=1`. It recorded 428 shape geometry
entries during wheel input, including 41 successful full-surface
outer shadow draws of 2048×1760 pixels. Those 41 draws alone supplied
591,134,720 B of shape raster output to its repeated Quartz finish.
PID 34628, driver and guard exited 0 at 1,074,266,112 B peak guard
RSS with host load 7.67→6.67. Both short profiles passed the complete
patch audit.

### Finished raster ownership

`3aef090ab` hands the malloc-backed output of single, grouped and
cropped shape callbacks to the immutable CFData held by the Quartz
provider. That owner keeps the bytes available for deferred drawing
and releases them when Quartz is done. Shape failures before transfer
still free their pending allocation. `VOX_COPY_DOCUMENT_SHAPE_RASTERS=1`
selects the existing copied finish for same-executable comparisons.

The optimized and ASan/UBSan canvas suite passed all 20 checks. The
shape cases compared eight small and large clipped, layered and
backdrop rasters pixel for pixel and exercised missing-context cleanup.
The ownership diagnostic reported the same backing pointer in every
owned test case. The driver used a 16 MiB sanitizer quarantine and
exited 0 with its guard at 602,259,456 B peak RSS. The native CSS and
SVG filter-source fixture also passed, with its driver and guard
exiting 0 at 778,682,368 B peak RSS.

The focused timing fixture ran the two production finish functions
on a 2048×1760 premultiplied bitmap. Each fresh process measured
96 finish-and-flush operations after eight warmups. Source
allocation and initialization preceded the timer.

| Mode in launch order | Mean finish and flush |
| --- | ---: |
| Copy A | 0.424 ms |
| Owned A | 0.213 ms |
| Owned B | 0.212 ms |
| Copy B | 0.434 ms |
| Copy C | 0.424 ms |
| Owned C | 0.211 ms |

The compile, fixture processes and 3 GiB guards exited 0. The
fixture timings isolate bitmap publication on synthetic data.

Two fresh launches of the preceding production bundle with no
wheel input used the same live audit and waited another 12 seconds.
The settled statistic is the median sampled process-tree physical
footprint over the final three seconds.

| Preceding build | PID | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 45337 | 22.16 s | 599,346,920 B | 1,040,191,904 B | 51 | 912,670,720 B | 5.60→5.65 |
| B | 46400 | 22.17 s | 572,985,136 B | 1,025,675,776 B | 51 | 887,537,664 B | 5.52→5.54 |

Both browsers, drivers and guards exited 0.

### Production validation

The first full compile that picked up the shape change, receipt
`20261126-045718-eb5590e3`, caught a private SVG batch caller missing
the new ownership argument. `585ee9b50` restored copied publication
for that caller. A guarded syntax check compiled the actual batch
function and updated signature with exit 0 at 94,158,848 B peak RSS.
The intervening build `20261126-050015-a7c71006` detected the source
change during its input freeze and kept the preceding bundle.
Those compile guards exited 1 at 7,694,581,760 B and
1,018,396,672 B peak RSS.

The managed single-unit C `-prod` receipt
`20261126-050146-23dbe30c` published `585ee9b50`, with complete
frozen input verification and executable SHA-256
`fb49d064e5ea9b54753ae87a171cf63567f6f8ac941e7a5086c5e7069f4fdc08`.
Its compile and startup smoke guards exited 0 at 7,669,170,176 B
and 100,745,216 B peak RSS. The verified source inventory records
concurrent work in the shared checkout. The comparison below uses
one executable for both modes.

The short owned-path diagnostic verified that Quartz retained the
supplied storage in 160 transfers before wheel input and 614 during
wheel input. During input those transfers accounted for 2,103,975,552 B
of cumulative raster data, including 45 full 2048×1760 rasters.
This sum measures bytes repeatedly processed during input.
The complete audit, browser PID 51941, driver and guard passed at
1,079,738,368 B peak guard RSS and one-minute load 4.91→5.87.

### Native wheel input on the published bundle

Four fresh launches used the live patch conditions above and
alternated Copy A, Owned A, Owned B, Copy B. The copy trials set
`VOX_COPY_DOCUMENT_SHAPE_RASTERS=1`; the owned trials used the default.
The AVIF library SHA-256 was the same as in the preceding bundle.
All four passed the complete patch audit with pinned executable,
bundled helpers and runtime resource identities.

| Mode | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Copy A | 24.50 | 40.35 / 62.45 / 120.33 ms | 289/314 | 720 / 353 | 56.09 Hz | 73.46 / 10.20 ms |
| Owned A | 26.53 | 37.80 / 57.50 / 119.03 ms | 319/340 | 720 / 379 | 56.10 Hz | 60.07 / 8.37 ms |
| Owned B | 26.63 | 37.23 / 56.11 / 119.69 ms | 317/340 | 720 / 380 | 56.31 Hz | 55.58 / 3.85 ms |
| Copy B | 23.20 | 43.43 / 64.89 / 128.76 ms | 276/299 | 720 / 337 | 55.80 Hz | 54.91 / 8.26 ms |

The first-to-last input windows were 12.8182, 12.8172, 12.7686
and 12.8853 seconds. The document reached 12,023.5, 12,051,
12,049 and 12,060.5 CSS pixels, and ended at 0.5, 0, 0 and 0.
All browsers, drivers and 3 GiB guards exited 0.

| Trial | PID | Start MSK | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| Copy A | 52796 | 05:07:38 | 1,127,841,792 B | 5.72→5.43 |
| Owned A | 53561 | 05:08:20 | 1,145,405,440 B | 5.43→5.60 |
| Owned B | 54470 | 05:09:00 | 1,141,587,968 B | 5.60→6.02 |
| Copy B | 55645 | 05:09:41 | 1,148,289,024 B | 6.02→6.23 |

Ownership improved observed native publication throughput by
8.3% and 14.8% in the alternating pairs, with lower median and p95
intervals in both. Host load rose during the run order. The default
path still took longer than 16.67 ms between 93–94% of its
scroll-changing publications. The published build contains other
changes since the preceding 17.68–18.51 publications/s controls.

### Complete-patch readiness and reference pixels

Four separate launches used the same live viewport, bundle and
fresh-profile conditions with `VOX_NATIVE_OBSERVATION_INTERVAL_MS=250`.
The endpoint was the first host observation of a passing full
patch audit, including launch and observation delay. Each browser,
driver and 3 GiB guard exited 0.

| Mode | PID | First complete audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| Copy A | 58248 | 4.25 s | 719,781,888 B | 7.07→6.99 |
| Owned A | 58488 | 2.77 s | 831,569,920 B | 6.83→6.83 |
| Owned B | 58632 | 3.17 s | 765,820,928 B | 6.83→6.76 |
| Copy B | 58840 | 3.52 s | 841,957,376 B | 6.76→6.78 |

The audit completed sooner in both owned trials. The two copied
launches differed by 0.73 s. Startup and live network variation
limit the timing attribution.

The production `compare_screenshots.sh` runs passed
`svg-image-source-switch-same-size`,
`selection-focus-between-text-controls` and
`selection-moves-between-subtrees` with zero differing pixels at
800×600 in both modes. The corresponding nine PNG files were
byte-identical across modes. The copy and owned drivers and guards
exited 0 at 176,111,616 B and 161,284,096 B peak RSS.

### Settled process-tree footprint

The initial no-wheel driver invocations failed before launch after a
syntax error in the temporary readiness-driver edit. Their guards
exited 1 at 229,376 B and 393,216 B peak RSS. After correcting the
driver, four fresh no-wheel launches ran in alternating order with
the same bundle, viewport and patch audit. Each browser, driver and
3 GiB guard exited 0. The process trees were sampled every 50 ms
through 12 seconds after audit, with the last three seconds used
for the settled median.

| Mode | PID | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Copy A | 59082 | 22.13 s | 615,108,376 B | 1,069,896,048 B | 51 | 924,073,984 B | 6.88→6.72 |
| Owned A | 60253 | 22.17 s | 580,144,944 B | 1,025,461,944 B | 50 | 880,607,232 B | 6.72→5.57 |
| Owned B | 61340 | 22.12 s | 590,515,920 B | 1,053,151,552 B | 51 | 912,261,120 B | 5.57→4.87 |
| Copy B | 62056 | 22.16 s | 591,318,784 B | 1,052,135,864 B | 52 | 904,658,944 B | 4.87→4.84 |

Settled footprint was lower by 34,963,432 B in pair A and by
802,864 B in pair B. The peak improved in pair A and rose
1,015,688 B in pair B. The copy launches themselves differed by
23,789,592 B after settling. The observed memory differences vary
substantially across pairs. The deployed path still used
250–267 MB more settled memory than the earlier same-viewport
Brave observations of 323,968,968 B and 329,588,776 B.

## Allocations in committed layout and SVG resource lookups

The available production executable came from single-unit C `-prod`
receipt `20261126-072907-7c4fe8a1` at `3747c189c`, with SHA-256
`867f2a36e3add42e9ff0b683b1129e9b179fb1b96e9ccf86850f9e0c99ee56e8`.
Fresh live launches used direct HTTPS, private empty profiles and HTTP
caches, retained OS caches, and a 1024×768 native viewport at scale two.
The accepted launches completed the audit of 133 images, loaded fonts, initialized
JavaScriptCore and the established 15,620-byte normalized patch text.
Footprint used 50 ms process-tree samples, with the settled median
taken from the last three seconds of the 12 seconds following the audit.

| Launch | PID | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| VM mappings | 1080 | 22.16 s | 603,918,080 B | 1,061,015,992 B | 55 | 919,289,856 B | 3.74→4.40 |
| Live blocks | 1908 | 22.33 s | 617,500,536 B | 1,030,213,304 B | 55 | 923,566,080 B | 4.40→5.52 |
| Second uninstrumented control | 12816 | 22.25 s | 588,697,440 B | 1,050,858,056 B | 56 | 898,711,552 B | 25.07→25.47 |

The browsers, drivers and 3 GiB guards exited 0. Both `vmmap`
invocations on each diagnostic launch exited 0. The first exploratory launch used an incorrect
selector and was terminated. Its driver and guard exited 1 at
915,587,072 B peak RSS. The pin check stopped the next attempt before
launch after the shared bundle changed. Its driver and guard exited 1
at 29,556,736 B peak RSS. The table uses the established selector and
the new verified bundle.

The live-block probe selected the main Mach-O image by UUID
`C86673A1-89BC-3C5C-9581-EA0E7808A42E` and matched the allocation caller
to the compiled `vmemory_block_new_sized` range. It checked the 80-byte
block ABI against the receipt's generated C. At 32 seconds it used
`mincore` to count resident pages in each live main-thread block.
The guarded probe compile exited 0 at 3,112,960 B peak RSS.
It recorded 120,804 block creations and 120,497 deletions, with zero
dropped records, invalid blocks or failed mappings.

| Storage | Live blocks | Cursor bytes | Observed resident bytes | Resident complete suffix pages |
| --- | ---: | ---: | ---: | ---: |
| Main document | 203 | 225,307,516 B | 220,446,720 B | 835,584 B |
| Main-thread base | 7 | 77,073,049 B | 76,283,904 B | 0 B |
| All observed blocks | 307 | 318,584,461 B | 319,913,984 B | 7,880,704 B |

The instrumented `vmmap -summary` showed 327.0 MiB of dirty untagged
memory, 109.6 MiB of dirty WebKit Malloc memory, 41.3 MiB of dirty
IOSurface memory and 34.6 MiB of dirty graphics accelerator mappings.
For eight blocks totaling 11,993,088 B of residency, the growth stack
led through `committed_values_lookup`. The C emitted a heap-backed
array on each two-index lookup. Another main-thread base block with
5,292,032 B resident grew while the SVG dependency walk was resolving a
source URL. These figures attribute a block's growth point. Other
call paths can use bytes in those same blocks.

### Focused changes

`769bd0e5b` keeps a parsed URL and the `srcset` candidate list in a
short-lived workspace during SVG dependency checks. The comparison
still resolves URLs against the document base, keeps the query and
ignores the fragment for resource identity. The workspace ends on
both matching and nonmatching paths. The new test covers relative
sources with path normalization, query and fragment handling,
invalid URLs and later `srcset` candidates while checking that the
caller's arena cursor stays fixed.

Four browser-module SVG resource fixtures passed with C-backend
preallocation and the prepared module search path both normally and with `SVG resource URL matching`
scratch retirement poisoned. They include completed background
updates, preservation of existing geometry and intrinsic image
invalidation. The compile guard exited 0 at 6,424,592,384 B peak RSS.
Both runtime guards exited 0 at 114,114,560 B and 127,729,664 B peak RSS.

The current production bundle passed
`svg-image-source-switch-same-size`,
`repeated-svg-background-scale-change` and
`selection-moves-between-subtrees` pixel-exact at 800×600 before
either change. Its driver and 3 GiB guard exited 0 at
165,609,472 B peak RSS.

`dcf8a3554` uses a fixed two-element array and the paged store's
nullable-pointer lookup for committed geometry. The generated C
uses two stack slots. Resolution still prefers the current index,
falls back to the previous index and checks that a slot belongs
to the same node before returning it.

The first two layout-package compiles hit an unrelated untracked
review source with a missing `painting` import. The wildcard
exclusion bypassed that source. The direct package check then hit
the 12 GiB compile guard, which returned 125 after terminating the
child with exit 137 at 12,900,106,240 B sampled RSS. The same two
test bodies compiled through a temporary browser-module adapter
with exit 0 at 5,931,171,840 B peak RSS. They covered index
precedence, prior-index fallback, occupied-slot conflicts, an
absent slot and 1,024 lookups with zero arena cursor growth.
The normal and poisoned runtime guards exited 0. The adapter was
removed after validation.

### Published browser and live patch

The managed single-unit C `-prod` receipt
`20261126-180725-20fb9332` published `dcf8a3554` and both changes with
complete frozen C input verification. Executable SHA-256 was
`1f884656af161fa82db7f8243964f3718816b09213eefcf5c2c3a2ef78b5060d`.
The production compile and startup smoke guards exited 0 at
7,754,498,048 B and 120,864,768 B peak RSS. The sealed C contains the
stack array and the SVG URL and source-set workspace boundaries.

Two fresh default launches used the same complete live patch audit
and 12-second settled window as the controls. All browsers, drivers
and 3 GiB guards exited 0.

| Launch | PID | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Published A | 50971 | 22.27 s | 568,086,392 B | 1,033,359,944 B | 55 | 881,950,720 B | 35.24→24.28 |
| Published B | 52002 | 22.23 s | 599,625,568 B | 1,023,430,472 B | 55 | 843,071,488 B | 24.28→16.54 |

The published cohort's median was 12,451,780 B below the earlier
bundle's two uninstrumented controls. The cohorts ran in build
order, with different host load and overlapping settled ranges.
Vox still exceeded Brave's earlier 324–330 MB settled readings.

The control and published runs pinned the same native AVIF
(`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`)
and adblock worker
(`ab958692215c0dfb1fc44009b54a827bb6e4bef4801d859cfafa9ff25e346582`)
hashes. The two uninstrumented control launches started at
17:40:16 and 18:07:55 MSK. The published launches started at
18:19:21 and 18:19:58 MSK.

The repeated live-block diagnostic pinned UUID
`D32843E8-1503-319D-B7C4-4BFF8D68FAEF` and the compiled allocation
range. It recorded 116,751 creations and 116,463 deletions, with
zero dropped records, invalid blocks or failed mappings. Its
compile guard exited 0 at 2,408,448 B peak RSS. PID 53059 passed
the audit at 22.37 s, settled at 614,338,376 B across 55 samples,
and peaked at 1,073,238,480 B. The browser, both mapping commands,
driver and 3 GiB guard exited 0 at 934,756,352 B peak guard RSS.
Host load was 16.10→11.32.

| Storage | Live blocks | Cursor bytes | Observed resident bytes | Resident complete suffix pages |
| --- | ---: | ---: | ---: | ---: |
| Main document | 196 | 219,569,649 B | 217,792,512 B | 1,097,728 B |
| Main-thread base | 6 | 79,293,220 B | 78,495,744 B | 0 B |
| All observed blocks | 288 | 314,905,191 B | 317,456,384 B | 6,275,072 B |

No live-block growth stacks included the committed lookup or
the SVG URL and source-set comparisons. The fixed-size lookup
and scratch lifetime were independently checked by the fixtures.
Dirty untagged memory was 324.8 MiB, compared with 327.0 MiB in the
preceding diagnostic.

All three reference comparisons passed pixel-exact on the published
build. The nine output PNGs were byte-identical across the two builds.
The published screenshot driver and guard exited 0 at 163,315,712 B
peak RSS.

### Native wheel observations

Three fresh launches of the published build used
`tools/measure_precise_scroll.py` with 720 precise wheel events at
nominal 60 Hz, delta 16 and reversal at 360. The full live patch
audit passed before the 23-second title settle finished. The
viewport, native frame endpoint, input scope and private profile
conditions matched the preceding wheel report. Building the
command for the first attempt hit a reserved shell variable before
it launched a browser. The table retains all three actual launches.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 15.56 | 58.38 / 142.52 / 238.39 ms | 195/215 | 720 / 246 | 52.03 Hz | 64.15 / 0.34 ms |
| B, bottom at first publication | 8.82 | 58.83 / 86.90 / 6,024.79 ms | 112/112 | 720 / 830 | 56.62 Hz | 6,063.52 / 38.24 ms |
| C | 18.00 | 56.60 / 84.70 / 133.43 ms | 219/237 | 720 / 268 | 54.60 Hz | 67.09 / 177.22 ms |

The input windows were 13.8178, 12.6978 and 13.1692 seconds.
In A and C the first publication was at 33.5 CSS pixels. The page
reached 11,963 and 12,064.5 CSS pixels and returned to zero.
B was already at 13,791.5 CSS pixels in the first publication.
It stayed there through the first wheel direction and moved after
reversal, ending at 1,689.5 CSS pixels. B exercised a different
initial scroll position and remains in the record.

| Trial | PID | Start MSK | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| A | 56179 | 18:22:21 | 1,125,171,200 B | 10.46→11.18 |
| B | 57307 | 18:23:04 | 1,096,794,112 B | 11.18→8.08 |
| C | 60154 | 18:24:56 | 1,159,725,056 B | 7.96→8.00 |

All browsers, drivers and 3 GiB guards exited 0. The two launches
that started near the top were slower than the earlier
26.53–26.63 publications/s cohort and missed most 60 Hz deadlines.
The shared build and host load differ across cohorts. These runs
leave the cause of the slower scrolling unresolved.

## Simplifying CSS sums in place

`efaa9981f` merges specified and computed `calc()` sum terms directly
into the result array. It preserves the visit order and flattening rules.
Computed style also borrows the single root of an existing calculation
during simplification. A focused length-percentage test verifies a
nested sum resolves to 74px with the original expression intact.
The first fixture compile failed on a V sum-type assertion. After
correcting the assertion, the compile and test guards exited 0 at
2,217,328,640 B and 32,768 B sampled peak RSS. The short test can exit
between guard samples.

The control used single-unit C `-prod` receipt `20261126-182653-3e91f6b9`
with executable SHA-256
`2281c6de818cd9b5b7e83499fb329dbb6ed778f362a8f8f5f4b133fa17f7a370`.
The candidate used `20261126-183326-69fe0a83`, also single-unit C `-prod`,
with SHA-256
`64c6fd9a5382b37877a5a164293bc9f27f05c1d7052efa1aaee9b2bb1a212c61`.
The candidate started from a dirty checkout before the commit. Its frozen
compile verified the new simplifier and its callers. Both production compiles
and startup smoke checks exited 0. Peak guard RSS was 7,686,701,056 B and
98,385,920 B for the control, and 7,707,574,272 B and 99,516,416 B for
the candidate. The AVIF library and adblock worker hashes matched the
preceding section.

### Live footprint

Each fresh process used JavaScriptCore and a private empty profile and
HTTP cache, direct HTTPS, retained OS caches, and a 1024×768 viewport
at backing scale 2. A fixed 22-second audit checked document identity,
readiness, 133 images, loaded fonts, and the established normalized
15,620-byte patch text. The observation continued for 12 seconds after
the audit. Settled physical footprint is the median of 50 ms process-tree
samples over the final three seconds. Peak footprint is the highest
simultaneous sample, a polling lower bound. All browsers, drivers and
3 GiB guards exited 0.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak footprint | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 74780 | 18:34:09 | 22.20 s | 583,454,512 B | 1,037,930,840 B | 56 | 893,140,992 B | 6.31→6.30 |
| Control B | 76219 | 18:34:46 | 22.23 s | 618,532,656 B | 1,073,877,432 B | 54 | 925,302,784 B | 6.30→6.80 |
| Candidate A | 83667 | 18:39:45 | 22.21 s | 584,257,304 B | 1,039,782,328 B | 55 | 895,254,528 B | 5.33→5.36 |
| Candidate B | 84386 | 18:40:21 | 22.14 s | 590,942,000 B | 1,049,956,816 B | 55 | 901,627,904 B | 5.36→4.19 |

The settled median fell from 600,993,584 B to 587,599,652 B.
The ranges overlapped and the runs were grouped by build under different
host load. Both candidate readings remained above Brave’s earlier
324–330 MB. The fixed audit establishes readiness by its endpoint.

### Reference pixels and native wheel trials

`background-size-calc`, `transform-calc-length-percentage` and
`svg-image-source-switch-same-size` passed at 800×600 in both builds.
All nine PNGs matched byte for byte. The screenshot drivers and guards
exited 0 at 178,405,376 B and 190,840,832 B peak RSS.

The native wheel runs checked the same document and viewport after a
23-second title settle. `tools/measure_precise_scroll.py` sent
720 precise wheel events through the native view at nominal 60 Hz with
delta 16 and reversal after 360. Rates use the first-to-last input
window and count scroll-changing publications completed by the view.
All browsers, drivers and 3 GiB guards exited 0.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 24.81 | 39.84 / 62.05 / 151.48 ms | 298/325 | 720 / 362 | 54.88 Hz | 55.58 / 8.20 ms |
| Control B | 23.95 | 41.95 / 63.29 / 145.73 ms | 282/305 | 720 / 340 | 56.46 Hz | 55.52 / 8.69 ms |
| Candidate A | 21.35 | 46.92 / 76.56 / 153.93 ms | 255/279 | 720 / 309 | 55.02 Hz | 65.53 / 10.56 ms |
| Candidate B | 25.38 | 39.07 / 58.88 / 129.01 ms | 306/327 | 720 / 365 | 55.80 Hz | 54.44 / 9.87 ms |

| Trial | PID | Start MSK | Input window | First / greatest / final scroll | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 77807 | 18:35:35 | 13.1008 s | 33.5 / 12,050.5 / 0 | 1,128,136,704 B | 6.78→6.20 |
| Control B | 78700 | 18:36:18 | 12.7338 s | 33.5 / 12,088 / 0 | 1,191,919,616 B | 6.27→5.13 |
| Candidate A | 84939 | 18:40:57 | 13.0676 s | 33.5 / 12,034.5 / 7.5 | 1,149,616,128 B | 4.09→4.67 |
| Candidate B | 86335 | 18:41:39 | 12.8843 s | 33.5 / 12,052 / 0 | 1,127,202,816 B | 4.67→5.13 |

The candidate runs straddled the control rates, and more than 90% of
scroll intervals exceeded one 60 Hz frame budget in every launch.

### SVG tile preparation eligibility

A separate control run enabled `VOX_PARALLEL_SVG_BACKGROUND_TILES=1` and
`VOX_SVG_BACKGROUND_TILES_DIAGNOSTICS=1`, with 200 inputs and reversal at
100. All 14 preparation batches reported zero tiles and zero worker tiles.
The site used no prepared SVG tiles. The full audit passed in PID 73308.
Browser, driver and guard exited 0 at 1,053,687,808 B peak guard RSS.

### JavaScriptCore collection diagnostic

An interposer recorded main-thread JavaScriptCore context creation and
release on the same candidate executable. The first launch found two
realms and selected the one without a document at 26.5 seconds. It
skipped collection and still passed the audit. The corrected probe
checked the live realms and selected the one with a document. Both
realms belonged to the same JavaScriptCore context group.

The second launch called public `JSGarbageCollect` outside page script.
Main-process physical footprint was 601,853,840 B both immediately
before and after the call and 603,656,080 B 3.5 seconds later. A
subsequent scheduled audit confirmed the complete patch. Browser
PIDs 96419 and 98015 passed their initial audits at 22.29 and 22.31
seconds. Their drivers, browsers and guards exited 0. The compile
guards peaked at 72,450,048 B and 89,669,632 B. Peak guard RSS for the
browser launches was 883,818,496 B and 849,772,544 B. This probe
found no physical footprint reduction from an explicit collection.

## Skipping clipped rectangular outer shadows

A separate baseline diagnostic enabled `VOX_GG_DIAGNOSTICS=1`
and used 200 wheel inputs with reversal at 100. During wheel input
it recorded 316 successful outer-shadow draws. The recorded device
clip fell wholly inside the integral rectangular cutout for 47 of
those draws. All 41 draws at 2048×1760 fell in this group, with
14,417,920 B of output each. These are summed raster output sizes
across draws. The complete patch audit passed in PID 79606. Browser,
driver and guard exited 0 at 1,096,400,896 B peak guard RSS.

`b4904e4e9` returns before allocation and rasterization when the
active device clip lies entirely inside the outer shadow’s cutout.
The path requires integral rectangular edges and a device-aligned
transform. The focused GPU fixture checked every pixel inside the
clip with and without a patterned backdrop, in both sample modes.
It also verified that the original draw produced pixels outside the
cutout. The existing Brave reference and rectangular blur tests
passed. Compile and test guards exited 0 at 638,222,336 B and
81,444,864 B peak RSS. The Cocoa caller’s standalone syntax check
exited 0 at 133,595,136 B.

Managed receipt `20261126-184146-bc1a7a00` started before the shadow
commit and failed frozen input verification when repository inputs
changed before preprocessing. Its build and guard exited 1 at
7,753,072,640 B peak RSS. The hook request from the shadow commit
started the next build. Its preprocessed C input includes the
native cull check.

Receipt `20261126-184458-307d67b0` published the shadow commit as
single-unit C `-prod` with executable SHA-256
`ad9298b79440e30124b8b8ffa92f64e7d264f73ce8ecdb5bf823626b42a0632c`.
The frozen C compile and headless smoke exited 0 under their guards
at 7,710,097,408 B and 101,892,096 B peak RSS respectively.

### Live cull eligibility and native input

The short live diagnostic on that bundle found 96 skipped rasters
during 200 wheel inputs, including 61 rasters at 2048×1760. The total
skipped output area times four bytes was 1,088,405,504 B over the
whole run. PID 2115 passed the patch audit. Its browser, driver and
guard exited 0 at 1,076,084,736 B peak guard RSS. The diagnostic
does not supply performance timing for the cull.

Four uninstrumented launches alternated disabled and default modes
in the same executable. `VOX_DISABLE_RECT_SHADOW_CLIP_CULL=1` selected
the original path. The full live audit, private profile and cache,
scale, viewport, native input schedule, and measurement window
matched the earlier 720-input series. The browser SHA and native
helper hashes stayed fixed. All browsers, drivers and 3 GiB guards
exited 0. The first publication in each trial was at 33.5 CSS
pixels, and all returned to zero.

| Mode | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input rate | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Disabled A | 24.41 | 40.23 / 63.35 / 141.43 ms | 299/315 | 720 / 352 | 55.71 Hz | 62.36 / 17.00 ms |
| Default A | 24.18 | 40.71 / 66.43 / 143.41 ms | 293/316 | 720 / 354 | 55.02 Hz | 61.61 / 5.40 ms |
| Disabled B | 22.96 | 42.91 / 70.48 / 136.64 ms | 276/300 | 720 / 334 | 55.02 Hz | 60.28 / 5.89 ms |
| Default B | 25.03 | 38.05 / 68.53 / 165.04 ms | 302/324 | 720 / 358 | 55.55 Hz | 64.98 / 0.24 ms |

| Mode | PID | Start MSK | Input window | Greatest scroll | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Disabled A | 2965 | 18:51:51 | 12.9052 s | 12,055 CSS px | 1,131,560,960 B | 4.45→4.84 |
| Default A | 4748 | 18:52:34 | 13.0676 s | 12,056 CSS px | 1,132,232,704 B | 5.01→5.43 |
| Disabled B | 5949 | 18:53:17 | 13.0676 s | 12,058 CSS px | 1,148,354,560 B | 5.43→6.52 |
| Default B | 7245 | 18:53:59 | 12.9434 s | 12,083.5 CSS px | 1,118,240,768 B | 6.32→8.08 |

Default A published 0.9% fewer scroll-changing frames per second than
its control. Default B published 9.0% more and had a 165 ms maximum
interval. The paired results show mixed timing and most scroll
intervals still exceeded the 60 Hz budget.

### First complete patch

Four fresh ordinary windows polled the full audit every 250 ms.
The first passing sample includes browser startup and observation delay.
All browsers, drivers and 3 GiB guards exited 0.

| Build | PID | Start MSK | First complete audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Preceding A | 722 | 18:50:01 | 3.47 s | 853,262,336 B | 5.93→5.70 |
| Preceding B | 1024 | 18:50:07 | 3.00 s | 782,860,288 B | 5.48→5.48 |
| Shadow A | 8792 | 18:55:05 | 8.71 s | 967,786,496 B | 7.82→7.78 |
| Shadow B | 9280 | 18:55:16 | 3.18 s | 792,346,624 B | 7.78→7.87 |

One shadow-build launch took longer. The other fell in the earlier
range. Host load increased and the resources were fetched live.

### Live scrolled capture

The first disabled capture used the normal window height and arrived
with a 796px document viewport because screenshot mode has 84px of
chrome. The browser and guard exited 0 at 907,149,312 B peak RSS.
The viewport audit rejected that attempt. Both subsequent launches
used an 852px window, a 1024×768 document viewport at scale 2,
and the requested 1,800 CSS-pixel capture offset. Both passed the
complete patch audit. The default launch logged one skipped
2048×1704 shadow raster. The browser and guard exits were 0 in both
modes, at 917,831,680 B and 886,964,224 B peak RSS.

The cached pixel comparator exited 134 at startup because its
`libgc.dylib` path no longer exists. Both 2048×1536 PNGs had
SHA-256 `5002fd81c41e17b68b3e68e5ba67efb73fc8eb007c5cd8b030d1ca6e79f9fb34`.
A guarded byte comparison confirmed exact equality with exit 0
and 2,424,832 B peak RSS.

### Settled RAM against the installed Brave

Two new Vox launches and two Brave launches used the live URL,
fresh profiles and HTTP caches, retained OS caches, scripts enabled
and a native 1024×768 viewport at scale 2. Both engines completed
the same title, visibility, document readiness, fonts, image count
and normalized patch text audit about 22 seconds after launch.
As above, the memory window ended 12 seconds after audit, with
50 ms simultaneous process-tree samples and the median from the
final three seconds. The successful launches ran Vox twice, then Brave twice.

Brave’s first driver exited 1 before launch because the sleeping
display produced an empty active-screen list. It used 33,341,440 B
peak guard RSS. One successful launch placed the window on the
single online display while it still slept. The other used the same
display after it became active. CDP confirmed visibility and scale
for both. Vox used its existing test-window placement. Brave reported
Chromium `158.0.8127.92`, with executable SHA-256
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and framework SHA-256
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
The probes checked 317 Brave executable, framework, helper and
resource hashes. The Vox inputs matched the earlier pinned AVIF
and adblock hashes.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak footprint | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 9688 | 18:55:24 | 22.20 s | 575,196,952 B | 1,035,129,320 B | 54 | 890,945,536 B | 7.72→7.42 |
| Vox B | 11370 | 18:56:00 | 22.18 s | 574,050,048 B | 1,033,933,216 B | 54 | 891,600,896 B | 7.42→6.79 |
| Brave B | 12471 | 18:56:37 | 22.04 s | 328,785,960 B | 819,781,672 B | 52 | 885,391,360 B | 6.79→6.27 |
| Brave A retry | 14219 | 18:57:51 | 22.02 s | 326,492,416 B | 828,448,928 B | 56 | 997,883,904 B | 5.61→7.46 |

All four successful launches had browser, driver and guard exit 0.
Vox’s settled median was 574,623,500 B and Brave’s was 327,639,188 B.
Vox used 246,984,312 B more settled physical footprint in this cohort.

## Removing copies from Fetch and script delivery

The control reused single-unit C `-prod` receipt
`20261126-184458-307d67b0`, SHA-256
`ad9298b79440e30124b8b8ffa92f64e7d264f73ce8ecdb5bf823626b42a0632c`.
The process-tree measurements used fresh visible processes, direct HTTPS,
empty private profiles and HTTP caches, retained OS caches, JavaScriptCore
and a 1024×768 viewport at scale 2. The complete patch audit at 22 seconds
required the same 133 images and normalized 15,620-byte text as above.
Sampling ran every 50 ms through 12 seconds after that audit. Settled
physical footprint is the median of the final three seconds, and peak
footprint is the highest simultaneous sample.

### Allocation probe

A new live launch checked the allocator's compiled 80-byte block header,
matched the executing Mach-O UUID `9CF83EDA-8635-3DFF-B455-8FA2E2FF3B38`
and filtered allocation callers to its `vmemory_block_new_sized` range.
The main-thread probe recorded 108,243 block acquisitions and 107,990
retirements, with 253 live records, zero drops and complete residency
checks. At 32 seconds the tracked blocks held 285,507,584 resident bytes.
The document accounted for 188,907,520 B in 175 blocks, and the main-thread
base held 76,333,056 B in six blocks. `vmmap -summary` counted 110.5 MiB
of dirty WebKit Malloc, 27.5 MiB of IOSurface and 34.6 MiB of graphics
accelerator mappings.

| Base arena growth path | Resident bytes in the block |
| --- | ---: |
| Byte stream pipe creates a WebIDL read result | 16,433,152 B |
| Fetch receiver clones the pending byte batch | 14,794,752 B |
| External script loader rebuilds its request array | 11,698,176 B |
| JPEG decode allocates background pixel rows | 16,777,216 B |

The stacks identify the calls that opened these blocks. Later allocations
in the same blocks can have other owners. The diagnostic PID 21235 passed
the audit at 22.36 seconds and settled at 569,839,360 B with 55 samples.
Its peak footprint was 1,025,577,304 B. The probe compile, browser, driver,
`vmmap` and guards exited 0. Peak guard RSS was 2,768,896 B for compilation
and 890,830,848 B for the browser. Host load was 5.93→6.50.

### Changes and focused checks

`7a068c0a4` makes the pipe operation its own typed read request. It keeps
pending requests in the existing source queue, preserves close, error and
cancellation handling, and avoids building a public reader Promise and
copying every byte chunk into its WebIDL result. Public reader calls still
use the original Promise path. The 1 MiB test checks that the sink receives
the original storage with less than 128 KiB of arena growth during handoff.
The first test read through a history accessor that intentionally clones
its output. The check passed after it examined the sink’s retained storage.
The three preallocation binaries passed 30 pipe and reader tests with
compile guard peaks of 1,328,824,320 B, 1,348,911,104 B and 1,393,065,984 B.

`5f7ee2586` transfers the receiver's owned accumulator to the byte
stream when a delivery batch completes. It clears the receiver's slot
before invoking callbacks. The borrowed transport buffer still gets
copied while valid. The focused test combines two deliveries from a
reused transport buffer, checks the original owned address in the stream,
and checks that the next delivery leaves the earlier batch intact.
All 25 response-handover and Fetch runtime tests passed. Compile guard
peaks were 1,410,138,112 B and 1,442,054,144 B. The short Fetch and Streams
runtime guards exited 0 and sampled 32,768 B before those processes
finished between guard polls.

`bce0c7c14` compacts the current script request list in place, including
requests synchronously appended by completion callbacks. Removing the
completed tail clears its slots. The 12 browser-module tests passed,
including idle polls and out-of-order script arrival with stable backing
storage, ordering, cancellation and parser callbacks. Compile and runtime
guards exited 0 at 6,506,151,936 B and 148,701,184 B peak RSS.

### Live controls

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 35558 | 19:08:56 | 22.24 s | 569,200,384 B | 1,027,805,672 B | 55 | 871,251,968 B | 10.96→9.20 |
| Control B | 37255 | 19:09:32 | 22.14 s | 625,626,880 B | 1,082,855,912 B | 55 | 919,060,480 B | 9.20→6.79 |

Both browsers, drivers and guards exited 0. The two settled control
readings differed by 56,426,496 B. They ran while unrelated host jobs
and the shared build worker were active.

The initial screenshot driver passed the two top-level SVG cases and
failed to resolve a nested case name. Its guard exited 1 at 163,545,088 B.
Using absolute upstream paths, both top-level cases and both paint-server
ID collision cases matched their 800×600 references with zero differing
pixels. The corrected guard exited 0 at 175,030,272 B.

### Additional stream validation

The pipe and response-handover fixtures also passed with `-gc none`
without preallocation. Their compile guards exited 0 at 1,270,857,728 B
and 1,472,299,008 B. The 3 GiB test guards exited 0. Two direct builds
of the HTML package’s text-stream fixture exceeded the 12 GiB compile
guard at 12,901,646,336 B and 12,886,196,224 B sampled peak RSS. The
guard returned 125 and terminated both compiler children with exit 137.

A loopback browser fixture checked all 524,288 bytes of each of two
streamed responses in sequence. It used the browser's native
`Response.textStream()` path for one request and ordinary
`body.getReader()` for the other. Its initial two variations used an
author-provided writable sink. Both timed out after the existing bundle
reported `Value requires its actual writable JavaScript wrapper`.
Their browsers were terminated and the drivers and guards exited 1 at
234,668,032 B and 235,569,152 B peak RSS. The text-stream variation ran
both reads to completion with browser, driver and guard exits 0 on the
control at 250,658,816 B peak guard RSS.

### Managed build recovery

Several build attempts rejected worktree changes before preprocessing.
Receipts `20261126-190402-853e3131` and
`20261126-191409-dbc4c008` identified the untracked
`tools/libjs_ast_corpus.c` generated by the corpus driver. Commit
`e346d4ae0` ignores that exact generated file. The browser has no
reference to it. The compiler input verification remains in place.
The in-flight receipt `20261126-191533-50089a67` rejected the
membership change and the next managed attempt began with the updated
inventory. All failed attempts kept the preceding verified bundle.

The worker published receipt `20261126-191653-b18bf307` as
single-unit C `-prod`, with executable SHA-256
`ec11b713026d9f6dc5218403a4d9f3c11cee03042d367eb93ec3b3de1418d6b6`.
The sealed code uses the typed request, transfers the pending batch
without cloning and compacts the script request list in place.
Its compile and headless smoke guards exited 0 at 7,691,616,256 B and
101,023,744 B peak RSS. The bundle includes intervening LibJS changes.
The pinned AVIF library and adblock worker hashes match the control.

### Live footprint on the published build

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Candidate A | 63670 | 19:22:43 | 22.19 s | 575,295,232 B | 1,025,692,112 B | 57 | 885,604,352 B | 5.19→5.71 |
| Candidate B | 65165 | 19:23:19 | 22.18 s | 576,933,680 B | 1,037,144,576 B | 56 | 881,229,824 B | 5.71→4.85 |

Both browsers, drivers and guards exited 0 after complete patch audits.
The candidate median of 576,114,456 B was 21,299,176 B below this turn’s
control median. The control spread was wider than the change and the
cohorts ran under different host load. The preceding build’s earlier
paired median was 574,623,500 B. The newly published build used about
248 MB more than the installed Brave’s earlier 327,639,188 B median.

### Reference captures and first complete patch

The four SVG reftests passed pixel-exact on the published bundle.
All twelve actual, reference and difference PNGs agreed byte for
byte across the builds. The candidate screenshot driver and
3 GiB guard exited 0 at 161,366,016 B peak RSS.

A separate first-complete audit polled at 250 ms from startup.

| Launch | PID | Start MSK | First passing audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control A | 44606 | 19:12:57 | 3.39 s | 782,598,144 B | 4.87→4.64 |
| Control B | 44750 | 19:13:02 | 6.66 s | 905,199,616 B | 4.64→4.50 |
| Candidate A | 67122 | 19:24:19 | 8.40 s | 882,327,552 B | 4.13→4.19 |
| Candidate B | 67392 | 19:24:29 | 7.65 s | 905,822,208 B | 4.19→4.55 |

All browsers, drivers and guards exited 0. Both published-build
launches reached the complete patch later in this cohort. These
endpoints include live fetch time and startup; the builds include
other changes.

### Native wheel input

Four uninstrumented live launches used fresh profiles and caches, a
1024×768 document at scale 2, and 720 native precise wheel events with
nominal 60 Hz cadence, delta 16 and reversal at event 360. The full patch
audit passed before the end of the 23-second title settle. The endpoint
was completed native frame installation. Throughput counts scroll-changing
publications across the first-to-last input interval.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input cadence | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 28.73 | 34.42 / 53.65 / 134.34 ms | 338/361 | 720 / 400 | 57.21 Hz | 55.07 / 9.51 ms |
| Control B | 22.21 | 45.66 / 70.00 / 159.72 ms | 270/291 | 720 / 325 | 54.88 Hz | 61.01 / 9.54 ms |
| Candidate A | 27.96 | 34.65 / 54.38 / 124.11 ms | 342/364 | 720 / 397 | 55.23 Hz | 58.41 / 3.85 ms |
| Candidate B | 30.43 | 32.24 / 50.08 / 118.50 ms | 364/391 | 720 / 430 | 55.95 Hz | 67.14 / 8.59 ms |

| Trial | PID | Start MSK | Input window | First / greatest / final scroll in CSS pixels | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 44929 | 19:13:11 | 12.5671 s | 33.5 / 12,081.5 / 0 | 1,151,860,736 B | 4.38→4.36 |
| Control B | 46136 | 19:13:53 | 13.1004 s | 33.5 / 12,056.5 / 0 | 1,142,095,872 B | 4.36→4.87 |
| Candidate A | 67611 | 19:24:39 | 13.0172 s | 33.5 / 12,083 / 6 | 1,135,116,288 B | 4.55→5.14 |
| Candidate B | 69528 | 19:25:21 | 12.8509 s | 33.5 / 12,074.5 / 0 | 1,180,794,880 B | 5.29→4.27 |

All browsers, drivers and 3 GiB guards exited 0. The rates overlap and
the controls differed by 6.52 publications per second. The published
build still exceeded a 60 Hz frame budget between 93–94% of its
scroll-changing publications.

### Published stream and allocation diagnostics

PID 70867 passed the loopback text-stream and public byte-reader
check. The two streams consumed every byte of their respective
524,288-byte responses in sequence. The browser, test and guard
exited 0 at 249,970,688 B peak guard RSS.

A separate timing-enabled launch, PID 70900, reached its first
passing patch audit at 3.16 seconds. It logged 341 ms for the main
resource and 552 ms to the first document paint. The browser,
driver and guard exited 0 at 776,011,776 B peak RSS, with host load
3.95→3.63. This diagnostic timing stays separate from the
uninstrumented readiness cohort.

The published live-block probe checked Mach-O UUID
`9EA2EE2E-DAE3-39B2-842A-45A39628FBAF` and the new compiled symbol
range. At 32 seconds it found 276 live blocks from 110,473 acquisitions
and 110,197 retirements, with zero drops or failed residency checks.
Tracked resident bytes totaled 288,964,608 B. The main document
accounted for 190,939,136 B in 178 blocks. The main-thread base contained
71,663,616 B in seven blocks. None of its block growth stacks included
the earlier stream-to-WebIDL conversion, Fetch batch clone, or script
request-list rebuild. Other callers filled new base blocks, including
the browser chrome and JavaScript event binding. The allocator totals
grew by 3,457,024 B between these two instrumented launches.

PID 70451 passed the live audit at 22.15 seconds and settled at
571,117,336 B with 55 samples. Its simultaneous footprint peaked at
1,039,208,960 B. Browser, driver, `vmmap` and guard exited 0.
Peak guard RSS was 912,146,432 B and host load was 4.27→4.12.

## Style invalidation lifetime and toolbar allocation

Commit `efecb1bd5` puts per-node invalidation arrays in the arena
that owns their plans. The invalidator keeps the node map’s buckets
and clears its entries before retiring the batch. The focused test
passed repeated descendant and sibling updates with normal arena reuse
and with `VOX_ARENA_NO_REUSE='pending style invalidations'`. Its compile
and both runtime guards exited 0 at 2,184,904,704 B, 24,576,000 B and
327,680 B peak RSS respectively.

Commit `8560f90c2` builds the UI2 toolbar children in their final
order in one vector. The address-bar and bookmark suites passed under
AppKit with `VOX_TEST_WINDOW=1` and `VOX_DEFER_INITIAL_NAVIGATION_FETCH=1`.
The first address-bar run exited 1 because the Enter test expects a
pending navigation. The existing deferred-fetch mode supplied that
condition. The guarded compiles exited 0 at 6,543,015,936 B and
6,520,946,688 B peak RSS. The passing runtime guards exited 0 at
110,559,232 B and 210,436,096 B.

The single-unit C `-prod` control was receipt `20261126-191653-b18bf307`
with executable SHA-256
`ec11b713026d9f6dc5218403a4d9f3c11cee03042d367eb93ec3b3de1418d6b6`.
The candidate was receipt `20261126-193308-a373fb90` with SHA-256
`9c8be0208fa53d6f7649cd0b2a2d66a04f0743d4b63a12cbaf6e9c042466883f`.
The candidate sealed its source after the invalidation commit and
before the toolbar commit. Its generated C contains both changes.
It enters and leaves the plan arena around the per-node array updates,
and the toolbar builder receives the tab strip and bookmarks directly.
It also includes intervening LibJS changes. The build and headless
smoke guards exited 0 at 7,699,464,192 B and 79,757,312 B peak RSS.
All pinned runtime inputs other than the Vox executable matched,
including AVIF library SHA-256
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`
and adblock worker SHA-256
`ab958692215c0dfb1fc44009b54a827bb6e4bef4801d859cfafa9ff25e346582`.

### Live settled RAM

Fresh directly spawned processes used `VOX_TEST_WINDOW=1`, direct
HTTPS, empty private profiles and HTTP caches, retained OS caches,
JavaScriptCore, and a 1024×768 document at scale 2. At 22 seconds the
audit required the entire patch with 133 images and the normalized
15,620-byte patch text. The simultaneous process tree was sampled
every 50 ms until 12 seconds after the audit. Settled footprint is
the median of the final three seconds. One-minute loads are shown
for the 18-CPU host.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 81613 | 19:34:05 | 22.17 s | 567,463,608 B | 1,026,543,840 B | 55 | 887,504,896 B | 4.32→3.57 |
| Control B | 82295 | 19:34:41 | 22.14 s | 593,366,832 B | 1,040,879,960 B | 55 | 890,535,936 B | 3.57→7.22 |
| Candidate A | 90137 | 19:38:44 | 22.14 s | 572,657,432 B | 1,022,971,624 B | 57 | 879,230,976 B | 5.22→4.17 |
| Candidate B | 91132 | 19:39:19 | Navigation error | — | — | — | 276,348,928 B | 4.17→3.88 |
| Candidate C | 96258 | 19:42:16 | 22.17 s | 565,382,960 B | 1,018,024,424 B | 55 | 865,402,880 B | 4.44→3.88 |

The driver stopped candidate B with SIGTERM after the audit found the
error page. Its driver and 3 GiB guard exited 1. Candidate C was a
supplementary launch. All successful browsers, drivers and guards
exited 0. The two successful candidate launches have a settled
median of 569,020,196 B, 11,395,024 B below the control median.
The controls varied by 25,903,224 B, and the shared bundle was
measured in succession under varying host load. This cohort leaves
the size of the allocation savings unresolved. The successful
candidate median is 241,381,008 B above the earlier live Brave
median of 327,639,188 B.

### Complete patch and reference captures

A separate first-complete audit polled every 250 ms from startup.
All browsers, drivers and guards exited 0.

| Launch | PID | Start MSK | First passing audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control A | 84738 | 19:35:39 | 2.93 s | 701,022,208 B | 8.74→8.36 |
| Control B | 84902 | 19:35:43 | 6.92 s | 905,871,360 B | 8.36→8.25 |
| Candidate A | 92491 | 19:40:05 | 2.90 s | 778,829,824 B | 4.78→4.80 |
| Candidate B | 92634 | 19:40:09 | 2.92 s | 676,904,960 B | 4.80→10.34 |

Both builds passed `svg-image-source-switch-same-size`,
`svg-paint-server-hidden-inherited-style-update`,
`selection-focus-between-text-controls` and
`selection-moves-between-subtrees` pixel-exact. The source and
reference file hashes held throughout. All twelve actual, reference
and difference PNGs matched byte for byte across builds. Screenshot
drivers and guards exited 0 at 176,046,080 B and 164,134,912 B peak RSS.

### Native wheel input

Four fresh live launches used `tools/measure_precise_scroll.py` with
`--width 1024 --height 768 --chrome-height 112 --script-policy automatic`,
`--inputs 720 --delta 16 --reverse-every 360 --input-hz 60 --target-hz 60`,
`--settle-seconds 23 --require-title 'Dota Patch Notes - 7.42a'` and
`--timeout 85`. The complete patch audit passed on each scale-2 viewport.
Throughput counts scroll-changing native frame installations over the
first-to-last input period. The tool records render and input timestamps.

| Trial | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input cadence | Leading / trailing scroll gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 28.15 | 34.59 / 55.10 / 125.83 ms | 334/359 | 720 / 378 | 56.38 Hz | 57.19 / 8.39 ms |
| Control B | 23.17 | 42.34 / 65.91 / 184.57 ms | 291/307 | 720 / 343 | 54.27 Hz | 57.89 / 18.31 ms |
| Candidate A | 29.31 | 32.89 / 52.75 / 123.33 ms | 358/382 | 720 / 422 | 55.16 Hz | 92.48 / 2.61 ms |
| Candidate B | 29.22 | 33.65 / 53.59 / 121.53 ms | 346/373 | 720 / 413 | 56.32 Hz | 53.84 / 10.71 ms |

| Trial | PID | Start MSK | Input window | First / greatest / final scroll in CSS pixels | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 85254 | 19:35:53 | 12.7519 s | 33.5 / 12,046.5 / 0 | 1,190,428,672 B | 8.71→6.25 |
| Control B | 86309 | 19:36:43 | 13.2485 s | 33.5 / 12,088 / 0 | 1,136,574,464 B | 6.31→8.09 |
| Candidate A | 92833 | 19:40:14 | 13.0346 s | 33.5 / 12,075.5 / 0.5 | 1,137,065,984 B | 10.34→7.43 |
| Candidate B | 93903 | 19:40:57 | 12.7671 s | 33.5 / 12,076 / 0 | 1,141,440,512 B | 7.43→6.13 |

All browsers, drivers and guards exited 0. Candidate throughput
was near 29 scroll publications per second and 93–94% of counted
intervals exceeded the 60 Hz budget. Control variation and host
contention leave the small throughput difference inconclusive.

### Allocation diagnostics

Separate 32-second snapshots validated the control Mach-O UUID
`9EA2EE2E-DAE3-39B2-842A-45A39628FBAF` and candidate UUID
`2589CF81-B5E8-38EB-842B-0ED9A28AAD9F`. They filtered main-thread
block acquisitions at the verified allocator symbol range. There
were zero dropped blocks and zero failed residency checks.

| Diagnostic | Opened | Retired | Live | Resident bytes | Largest scoped arena | Main-thread base |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control | 111,391 | 111,113 | 278 | 289,292,288 | 191,299,584 | 71,860,224 |
| Candidate | 122,126 | 121,828 | 298 | 310,722,560 | 217,153,536 | 71,548,928 |

Neither snapshot opened a surviving block from the invalidation enqueue
or toolbar builder call stacks. These traces identify the first
allocation in each block and cannot quantify the two changes by
themselves. The candidate’s largest scoped arena included blocks with
11,010,048 B resident opened by border command recording and
5,931,008 B opened by viewport display-list recording. Its base
included blocks opened by PNG and JPEG decoding with 16,498,688 B
and 15,646,720 B resident. `vmmap` and `heap` captured separately
showed 101,326 KB allocated in the candidate’s WebKit malloc zone.

Both diagnostics passed the patch audit and exited 0 with their
drivers, `vmmap` and guards. The candidate also completed `heap`
with exit 0. Control PID 87627 settled at 572,804,912 B and the
candidate PID 95209 settled at 609,570,704 B. Both used 55 settled
samples. Their peak guard RSS values were 912,326,656 B and
1,166,966,784 B. One-minute load was 8.08→6.61 and 5.88→4.44.

## XHR event serialization storage

Commit `d6503c955` retires the event dispatch JSON map and generated
callback source after evaluation. The event lookup and allocations
made by author callbacks remain in their owning storage. This matters
when a callback retains its event or synchronously triggers more events.

The focused XHR suite reached the 12 GiB process-tree guard on four
compile attempts. Peak sampled RSS was 12,898,336,768 B, 12,962,463,744 B,
13,563,789,312 B and 12,968,738,816 B. Its compiler processes exited
137 and the guards exited 125. One separate compiler-process attempt
hit V’s 10 GiB limit at 10,404 MiB physical footprint with 12,047,237,120 B
peak guard RSS. The compiler and guard exited 1. The test executable
was unavailable under those limits.

The normal browser entry point supplied the focused check. A loopback
server sent a two-chunk response. A callback retained events, queried
native `defaultPrevented` later and issued a second request whose
`loadstart` handler called `abort()`. The test audited all four results
in the document, including the reentrant `loadstart abort loadend`
sequence. The first attempt stopped before launching because the
shared bundle had published a newer executable. The driver and guard
exited 1. The completed control was receipt `20261126-194113-e13a0757`,
SHA-256 `476422320be57f4478b33e09e44cf1e0b353448b0bc039f67b2aaba9115d6167`.
PID 6487 passed at 300,367,872 B peak guard RSS.

The candidate was single-unit C `-prod` receipt
`20261126-194655-9b74b28c`, executable SHA-256
`ba55ca4e81b72074803039f89974a8cfa6ff6672ed1b4ddd11ef625c811fdfda`.
The generated C shows the callback allocating its JSON in the workspace,
leaving before evaluation, then retiring it. The compile and smoke guards
exited 0 at 7,730,970,624 B and 124,452,864 B. The candidate’s normal and
`VOX_ARENA_NO_REUSE='XHR event dispatch source'` loopback launches passed
as PIDs 8687 and 8726 at 300,351,488 B and 319,635,456 B peak guard RSS.
All three successful loopback browsers, drivers and guards exited 0.

### Live load, memory and reference checks

The live Dota checks reused the previous section’s audit, process-tree
sampling, private cache and scale-2 viewport. Only the Vox executable
changed among pinned Vox runtime assets. The first two new Brave launches
reported a hidden page during concurrent Vox checks. Their complete
patch loads were unusable for the visible-page footprint comparison.
Brave exited 0 after termination, and both drivers and guards exited 1.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 8760 | 19:52:26 | 22.16 s | 565,972,808 B | 1,018,778,064 B | 52 | 872,792,064 B | 3.04→2.86 |
| Vox B | 9462 | 19:53:01 | 22.14 s | 562,614,040 B | 1,022,775,760 B | 51 | 880,066,560 B | 2.86→3.37 |
| Brave A | 8846 | 19:52:32 | Hidden | — | — | — | 791,674,880 B | 3.43→2.93 |
| Brave B | 9346 | 19:52:56 | Hidden | — | — | — | 841,662,464 B | 2.93→2.97 |
| Brave C | 15022 | 19:56:19 | Hidden | — | — | — | 800,571,392 B | 4.67→4.43 |
| Brave D | 15606 | 19:56:43 | Hidden | — | — | — | 797,261,824 B | 4.43→3.65 |

The last two Brave launches ran after the Vox checks. AppKit activation
of each private process returned inactive, and both documents remained
hidden at the audit. Each browser exited 0 after termination. Both
drivers and guards exited 1. The four launches saw Chromium
`158.0.8127.92` and the same executable and framework hashes as the
last successful visible-page Brave measurement. The comparison therefore
uses that earlier 327,639,188 B median. Vox’s latest successful median
is 236,654,236 B higher.

Vox’s settled median was 564,293,424 B. Its earlier measured build
settled at 569,020,196 B. Cohorts ran successively with different host
load, and the 4,726,772 B difference is smaller than the earlier
candidate’s spread. Both live runs and their drivers and guards exited 0.

The first passing complete-page audits were 4.89 seconds for PID 11307
at 19:53:59 and 8.43 seconds for PID 11595 at 19:54:06. Both browsers,
drivers and guards exited 0. Peak guard RSS was 794,148,864 B and
901,431,296 B, with one-minute load at 4.01→4.00 and 4.00→3.85. Both
launches took longer than the previous cohort’s 2.90–2.92 seconds.
The variation includes live network fetches and browser startup.

All four reference comparisons passed pixel-exact, and the twelve PNGs
agreed byte for byte with the previous bundle. The driver and guard
exited 0 at 182,026,240 B peak guard RSS.

### Native wheel input

The same tool, viewport, title settle and 720-event input schedule ran
on both launches. Each passed the live content audit. All browsers,
drivers and 3 GiB guards exited 0.

| PID | Start MSK | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input cadence | Leading / trailing scroll gap |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 11957 | 19:54:16 | 27.44 | 35.67 / 57.62 / 129.54 ms | 338/360 | 720 / 383 | 54.81 Hz | 53.51 / 9.48 ms |
| 12852 | 19:54:58 | 27.86 | 35.15 / 56.69 / 126.58 ms | 327/352 | 720 / 390 | 56.91 Hz | 63.18 / 10.15 ms |

| PID | Input window | First / greatest / final scroll in CSS pixels | Peak guard RSS | One-minute load |
| ---: | ---: | ---: | ---: | ---: |
| 11957 | 13.1176 s | 33.5 / 12,047 / 0 | 1,114,652,672 B | 3.85→4.42 |
| 12852 | 12.6337 s | 33.5 / 12,012.5 / 0 | 1,134,919,680 B | 4.42→4.66 |

The latest cohort ran slower than the earlier 29.22–29.31 publications
per second. Its p95 intervals were 56.69–57.62 ms and 93–94% of its
intervals exceeded 16.67 ms. The native publication endpoint records
frame installation. Physical presentation remains unmeasured.

### Live allocation diagnostic

The separate live probe checked Mach-O UUID
`CDFB0039-BEE5-332C-ACE4-07CC0BFB722E` and watched the generated
XHR callback at `0x1005f9b3c` through `0x1005fa60c` before applying
the executable slide. At 32 seconds all ten observed allocator
blocks whose acquisition stack included that callback had retired.
Across the main thread the probe saw 109,527 acquisitions, 109,251
retirements and 276 live blocks with no drops or failed residency
checks. Their resident total was 282,869,760 B. The largest scoped
arena held 188,547,072 B, and the main-thread base held 70,533,120 B.
The probe validates the callback’s presence and storage lifetime.
The two live snapshots alone cannot attribute the footprint difference.

PID 14101 passed its audit after 22.32 seconds and settled at
564,662,040 B from 56 samples. Its simultaneous footprint peaked at
1,022,530,096 B. The browser, driver, `vmmap`, `heap` and guard exited 0.
Peak guard RSS was 1,152,958,464 B and host load was 4.61→4.73.

## Reusing the paint phase recording workspace

Commit `af7a1ee91` reuses the phase recorder’s staging command vector,
selection mask and bucket counters across native display-list recordings.
The workspace follows the private recording state across relayout. The
published display lists keep separate command records and the buckets
keep their nested-scene leases. After recording, the renderer clears the
used prefix of the staging vector once so it retains no payload roots.

Two initial focused compiles exceeded the V compiler’s 10 GiB limit.
Their guards logged 12,302,024,704 B and 12,437,880,832 B peak RSS.
Both compilers and guards exited 1. The serial builds used `-no-parallel`,
`VJOBS=1` and `V_CHECK_INSTANCES_IN_BUILD=0`. V emitted the concrete
instances for Clang to compile. The 10 GiB compiler and 12 GiB guard
limits were kept. All three builds and their 3 GiB runtime guards
exited 0.

| Focused file | Peak compile guard RSS | Peak run guard RSS |
| --- | ---: | ---: |
| `layout/phase_command_storage_test.v` | 3,850,502,144 B | 32,768 B |
| `layout/paint_phase_allocation_test.v` | 3,812,392,960 B | 32,768 B |
| `layout/viewport_paint_entries_test.v` | 3,814,850,560 B | 114,311,168 B |

The tests checked buffer reuse after relayout and incremental phase
refresh, old scene contents and selected command order. The phase
storage executable also passed with
`VOX_ARENA_NO_REUSE='display list scene,paint tree projections'`.
Its guard exited 0 at 229,376 B peak RSS.

The same serial configuration compiled the standalone XHR suite
blocked in the previous section. Its build guard exited 0 at
4,943,413,248 B. The four XHR tests passed with normal storage and with
`VOX_ARENA_NO_REUSE='XHR event dispatch source'`. Both runtime guards
exited 0 at 82,968,576 B and 78,987,264 B peak RSS.

The control was single-unit C `-prod` receipt `20261126-195312-a690c250`,
with executable SHA-256
`49fb4267cc238e11c65910bac644fc1449da5148ae52e9e2ee27d77b5df801dc`.
It includes the XHR allocation change.
The workspace candidate was receipt `20261126-200841-354c3dcd`,
SHA-256 `1f0d162fe8b3c851549a7aa8ee304aed5b920883d03f4fc81a0268974dd379d8`.
Its compiler and headless smoke guards exited 0 at 7,785,578,496 B
and 83,050,496 B peak RSS.

### Live Dota checks

Fresh private-profile launches used the live URL, direct HTTPS,
retained OS caches, a 1024×768 document at scale 2, and the same full
133-image and normalized 15,620-byte text audit as above. Physical
footprint samples cover the discovered process tree every 50 ms.
Settled memory is the median of the final three seconds of the
12 seconds after the fixed audit near second 22. Host loads use the
one-minute average on the 18-CPU host.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 21815 | 20:03:24 | 22.18 s | 579,030,832 B | 1,041,502,672 B | 55 | 886,964,224 B | 3.36→3.45 |
| Control B | 22622 | 20:04:00 | 22.17 s | 583,077,632 B | 1,022,267,616 B | 56 | 884,948,992 B | 3.45→4.68 |
| Workspace A | 39696 | 20:14:35 | 22.31 s | 562,941,768 B | 1,013,699,072 B | 56 | 860,061,696 B | 6.48→6.92 |
| Workspace B | 40507 | 20:15:11 | 22.20 s | 560,189,160 B | 1,012,191,648 B | 55 | 868,220,928 B | 7.25→7.02 |

All four browsers, drivers and guards exited 0. All pinned runtime
inputs other than the executable matched. The workspace build’s
561,565,464 B median was 19,488,768 B below the immediate control
median of 581,054,232 B and 2,727,960 B below the previous XHR
cohort’s 564,293,424 B. Launches ran successively under different
host load. The medians describe these cohorts.

The four marked reftests were `svg-image-source-switch-same-size`,
`svg-paint-server-hidden-inherited-style-update`,
`selection-focus-between-text-controls` and
`selection-moves-between-subtrees`. Both builds matched their upstream
references exactly. The twelve actual, reference and difference PNGs
also matched byte for byte across builds. The two screenshot guards
exited 0 at 165,265,408 B and 164,036,608 B. The hosted scene and retained
display list suites separately passed with compile peaks of
3,814,817,792 B and 3,812,589,568 B. Both runtime guards exited 0 at
32,768 B sampled peak RSS.

| Launch | PID | Start MSK | First complete audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control A | 24211 | 20:04:58 | 3.90 s | 722,436,096 B | 4.60→4.71 |
| Control B | 24422 | 20:05:04 | 4.16 s | 754,204,672 B | 4.71→4.65 |
| Workspace A | 42990 | 20:16:12 | 3.71 s | 831,963,136 B | 7.10→6.85 |
| Workspace B | 43137 | 20:16:18 | 3.19 s | 842,547,200 B | 6.85→6.78 |

The readiness runs polled the complete audit every 250 ms. All
browsers, drivers and guards exited 0. Their timings include the
live network fetch and browser startup.

### Native wheel input

The matched input settings were `tools/measure_precise_scroll.py`
with `--width 1024 --height 768 --chrome-height 112 --script-policy automatic`,
`--inputs 720 --delta 16 --reverse-every 360 --input-hz 60 --target-hz 60`,
`--settle-seconds 23 --require-title 'Dota Patch Notes - 7.42a'` and
`--timeout 85`. All four uninstrumented launches passed the full live
audit with browser, driver and 3 GiB guard exit 0. Throughput spans
the complete first-to-last input window and counts scroll-changing
native frame installations.

| Launch | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input cadence | Leading / trailing gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 27.82 | 35.28 / 55.29 / 124.51 ms | 331/352 | 720 / 388 | 56.83 Hz | 62.76 / 3.52 ms |
| Control B | 26.63 | 36.71 / 58.48 / 124.30 ms | 323/344 | 720 / 381 | 55.66 Hz | 64.74 / 2.72 ms |
| Workspace A | 27.18 | 35.94 / 56.56 / 154.55 ms | 329/348 | 720 / 383 | 56.16 Hz | 62.63 / 0.23 ms |
| Workspace B | 20.29 | 48.85 / 79.55 / 147.08 ms | 247/265 | 720 / 299 | 55.06 Hz | 65.80 / 19.35 ms |

| Launch | PID | Start MSK | Input window | First / greatest / final scroll in CSS pixels | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 24698 | 20:05:10 | 12.6520 s | 33.5 / 12,048 / 0.5 | 1,114,505,216 B | 4.92→4.27 |
| Control B | 25698 | 20:05:52 | 12.9186 s | 33.5 / 12,085 / 2.5 | 1,137,688,576 B | 4.27→4.85 |
| Workspace A | 43347 | 20:16:25 | 12.8021 s | 33.5 / 12,047.5 / 0 | 1,119,338,496 B | 6.78→4.66 |
| Workspace B | 44564 | 20:17:08 | 13.0591 s | 33.5 / 12,095.5 / 0 | 1,091,829,760 B | 5.17→7.05 |

The second workspace trial was slower than both controls. Variation in
host load and the wide workspace spread leave the throughput effect
unresolved. Both workspace trials exceeded the 60 Hz budget on over
93% of their scroll-changing intervals.

### Paint workspace diagnostic

The separate phase diagnostic used `VOX_PAINT_PHASE_REFRESH_DIAGNOSTICS=1`
with the same wheel schedule and full page audit. The control attempt
(PID 32375) timed out at 85 seconds with an incomplete patch and no
matching title. The driver killed the browser (exit -9), and the driver
and guard exited 1 at 587,399,168 B peak RSS. Host load was 3.84→4.15.

Workspace PID 45832 completed the audit and all 720 inputs. The trace
logged 32 phase recordings before `SCROLL_START`, with count storage
reused 25 times and staging commands reused four times. During the
input window it logged 170 phase recordings. The count buffer was
reused 169 times and the command buffer 97 times. The largest observed
buffers had 7,002 count slots and two command slots. Browser, driver
and guard exited 0 at 1,132,494,848 B peak RSS and host load 7.05→6.34.
These instrumented results establish workspace reuse during scrolling.

## Sharing scalar geometry during committed subtree replay

Commit `5a8f54d14` reuses the document-owned scalar geometry in a
committed layout record when the record already marks it copy-on-write.
The replayed node detaches when geometry changes. Grid and SVG records
retain their independent copies. The focused tests include mutation
from the replayed node and the saved snapshot, and verify grid column
storage independence. Scalar rare records in this build are 336 B.

The rare geometry and measurement subtree suites passed with serial
compiler guard peaks of 3,670,753,280 B and 3,811,655,680 B. Their runtime
guards exited 0 at 32,768 B and 76,627,968 B. The rare geometry test also
passed with `VOX_ARENA_NO_REUSE='document geometry,relayout records'`,
with guard exit 0 at 114,688 B peak RSS.

Managed receipt `20261126-201515-1307457b` compiled both changes in
single-unit C `-prod`. The executable SHA-256 was
`7b0fd661d621fd223951d0070a42a7b93b0e99b02a71cdadc5a69c7671654a44`.
Its compile and headless smoke guards exited 0 at 7,721,517,056 B
and 118,882,304 B peak RSS.

The automatic-height input and first-call answer suites also passed.
Their serial compile guards peaked at 3,814,162,432 B and 3,810,148,352 B.
Both runtime guards exited 0 at 32,768 B sampled peak RSS. The first-call
fixture passed again with the two retired arenas protected at 409,600 B
peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Replay A | 50140 | 20:21:23 | 22.19 s | 580,210,432 B | 1,044,418,904 B | 55 | 905,805,824 B | 3.48→3.08 |
| Replay B | 50665 | 20:21:59 | 22.14 s | 566,365,952 B | 1,022,365,416 B | 55 | 874,217,472 B | 3.08→2.93 |

These runs kept the above viewport, live network and audit settings.
Both browsers, drivers and guards exited 0. Only the executable changed
among pinned Vox runtime inputs. The latest median, 573,288,192 B,
was 7,766,040 B below the turn’s control and 11,722,728 B above the
workspace-only build. The two latest readings span 13,844,480 B.
The comparison target remains the earlier visible Brave median
of 327,639,188 B. The current gap is 245,649,004 B.

All four references passed pixel-exact and all twelve PNGs matched the
control. The capture guard exited 0 at 192,348,160 B peak RSS.

| Launch | PID | Start MSK | First complete audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Replay A | 52600 | 20:22:57 | 2.72 s | 695,369,728 B | 3.90→3.90 |
| Replay B | 52690 | 20:23:01 | 8.40 s | 930,054,144 B | 3.67→3.61 |

The readiness drivers, browsers and guards exited 0. The two launch
times bracket the control timings and leave the load-time effect unresolved.

### Native wheel and scalar replay diagnostics

The two uninstrumented launches used the same native wheel schedule,
23-second title settle, private state and full patch audit described
above. The browsers, drivers and 3 GiB guards exited 0.

| PID | Start MSK | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / completed publications | Actual input cadence | Leading / trailing gap |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 52911 | 20:23:11 | 29.22 | 33.33 / 52.96 / 117.83 ms | 352/373 | 720 / 412 | 56.32 Hz | 63.36 / 9.72 ms |
| 54013 | 20:23:52 | 29.36 | 33.61 / 53.92 / 120.15 ms | 341/368 | 720 / 404 | 57.36 Hz | 62.97 / 10.75 ms |

| PID | Input window | First / greatest / final scroll in CSS pixels | Peak guard RSS | One-minute load |
| ---: | ---: | ---: | ---: | ---: |
| 52911 | 12.7671 s | 33.5 / 12,078.5 / 0.5 | 1,133,330,432 B | 3.56→3.47 |
| 54013 | 12.5338 s | 33.5 / 12,078 / 0 | 1,137,803,264 B | 3.19→2.63 |

These two runs had lower host load than the preceding workspace
cohort. The latest p95 intervals were about 53–54 ms and both trials
missed the 16.67 ms budget on over 92% of scroll-changing intervals.
The count ends at native frame installation.

A separate native wheel run with `VOX_INCREMENTAL_LAYOUT_DIAGNOSTICS=1`
passed the complete patch audit under PID 54835. It started at 20:24:35,
completed 720 inputs over 12.8684 seconds and exited 0 with its driver
and guard. Peak guard RSS was 1,135,869,952 B and host load was 2.63→2.89.
The trace counted 11,446 scalar record replays over 23 layout passes
before wheel input. That bypassed 3,845,856 B of eager clone requests.
Later writes can still allocate private records. The only reported
layout pass during input left the replay count unchanged, so this
trace places the scalar replay work in startup and settle.

## Removing unused native image decode hints

Commit `c49947664` removes the native frame scan and per-image key
preparation for empty decoding-hint callbacks. The sampled PNG cache
still uses its compositor scope. Retained image commands still carry
the HTML node identity used by raster invalidation.

| Focused suite | Compile peak guard RSS | Test peak guard RSS |
| --- | ---: | ---: |
| `image_command_identity_test.v` | 6,539,083,776 B | 7,634,944 B |
| `scroll_storage_test.v` | 6,537,936,896 B | 32,768 B |
| `png_sampling_test.v` | 6,537,953,280 B | 49,692,672 B |

All three serial C preallocation fixture compiles and runtime guards
exited 0. The PNG tests checked retained upload ownership, exact pixel
bytes, and distinct resource and compositor scopes.

The control used single-unit C `-prod` receipt
`20261126-201515-1307457b`, sealed at `5a8f54d14`.
Its executable SHA-256 was
`7b0fd661d621fd223951d0070a42a7b93b0e99b02a71cdadc5a69c7671654a44`.

The candidate used single-unit C `-prod` receipt
`20261126-203739-9cf2fe49`, sealed at `c49947664`.
Its executable SHA-256 was
`eced8ae255b8780ea12094e029a6452e70605f833bbcc15df22d033cb2f591be`.
Its compiler and headless smoke guards exited 0 at 7,724,122,112 B
and 101,302,272 B peak RSS. Both receipts recorded a dirty shared
checkout. The sealed candidate had no calls to the removed bridge.

### Live memory, load and native wheel input

Fresh Vox processes used private HTTP caches and profiles, direct
live HTTPS, automatic author scripting and retained OS caches.
The visible document was 1024×768 at backing scale two, with matching
15,620-byte patch text with normalized generated IDs, 133 images,
loaded fonts and initialized
JavaScriptCore. An audit was scheduled at 22 seconds for each memory
launch. The footprint observer sampled each process and observed
descendants every 50 ms. The settled statistic is the median of the
final three seconds of the ensuing 12-second observation.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 61228 | 20:30:47 | 22.18 s | 614,338,376 B | 1,069,011,432 B | 55 | 910,721,024 B | 3.43→3.53 |
| Control B | 61958 | 20:31:23 | 22.20 s | 583,339,848 B | 1,043,354,064 B | 55 | 891,764,736 B | 3.53→2.48 |
| Candidate A | 75544 | 20:43:28 | 22.20 s | 582,815,488 B | 1,043,812,816 B | 55 | 886,898,688 B | 3.11→3.08 |
| Candidate B | 76050 | 20:44:04 | 22.18 s | 614,616,832 B | 1,066,570,168 B | 55 | 924,729,344 B | 3.08→2.26 |

All four memory browsers, drivers and 3 GiB guards exited 0. The
Vox AVIF library and the other pinned runtime inputs matched.
Vox medians were 598,839,112 B and 598,716,160 B.
The candidate was 122,952 B below the control median.
The four readings span 31,801,344 B. The cohorts ran in build order
and host load varied. The 0.02% median difference falls within that variation.
The last visible Brave 158.1.100.59 cohort had a median of
327,639,188 B. The new Vox median is 271,076,972 B higher.

| Launch | PID | Start MSK | First complete audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control A | 62981 | 20:32:21 | 8.73 s | 904,609,792 B | 4.14→6.96 |
| Control B | 63153 | 20:32:31 | 3.48 s | 686,424,064 B | 6.96→6.72 |
| Candidate A | 77253 | 20:45:02 | 4.13 s | 741,277,696 B | 2.43→2.48 |
| Candidate B | 77411 | 20:45:07 | 7.68 s | 941,867,008 B | 2.48→3.15 |

The readiness launches requested a 250 ms audit interval. All browsers,
drivers and guards exited 0. Their timings overlap between builds.

The same-size SVG source swap, inherited SVG paint-server update and
two selection reftests passed pixel-exact. All twelve PNGs matched.
The control and candidate capture guards exited 0 at 162,463,744 B
and 161,349,632 B peak RSS.

Each fresh wheel launch delivered 720 delta-16 events at a nominal
60 Hz after a 23-second matching-title settle, reversing at event 360.
Throughput covers the full input window and counts changed completed
native layer publications. All browsers, drivers and guards exited 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max interval (ms) | Over 16.67 ms | Inputs / completed publications | Actual input cadence | Leading / trailing gap |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 63224 | 20:32:36 | 28.14 | 34.97 / 54.83 / 123.52 | 340/364 | 720 / 403 | 55.58 Hz | 60.76 / 3.53 ms |
| Control B | 64196 | 20:33:18 | 27.88 | 35.09 / 56.08 / 122.26 | 334/356 | 720 / 394 | 56.31 Hz | 60.42 / 6.24 ms |
| Candidate A | 77567 | 20:45:17 | 27.92 | 35.25 / 56.44 / 124.28 | 338/362 | 720 / 396 | 55.45 Hz | 61.27 / 10.48 ms |
| Candidate B | 78520 | 20:45:58 | 28.57 | 34.75 / 53.49 / 123.99 | 346/370 | 720 / 409 | 55.52 Hz | 59.29 / 7.90 ms |

| PID | Input window | First / greatest / final scroll in CSS pixels | Peak guard RSS | One-minute load |
| ---: | ---: | ---: | ---: | ---: |
| 63224 | 12.9353 s | 33.5 / 12,081.0 / 0.0 | 1,090,174,976 B | 6.72→5.04 |
| 64196 | 12.7675 s | 33.5 / 12,082.5 / 0.5 | 1,130,758,144 B | 5.03→4.61 |
| 77567 | 12.9671 s | 33.5 / 12,048.0 / 0.5 | 1,158,889,472 B | 3.15→4.57 |
| 78520 | 12.9509 s | 33.5 / 12,044.5 / 0.5 | 1,145,454,592 B | 4.61→3.72 |

The two candidate runs completed 27.92 and 28.57 scroll-changing
publications/s. The runs exceeded 16.67 ms on over 93% of their
scroll-changing intervals. This endpoint is native frame installation.

### Image path diagnostics

Both separate diagnostics used control receipt
`20261126-202606-af030ddb`, executable SHA-256
`d06651d779ba5cb5e49446525a3fbd49ead0e206581634dcbbc22d1ca489e31c`.
The browsers, drivers and guards exited 0 and passed the complete audit.
PID 71889 started at 20:40:36 MSK. It completed 720 inputs and
394 publications at 1,103,478,784 B peak guard RSS.
Logging recorded zero successful sampled PNG draws in this run.

PID 74938 started at 20:42:47 MSK. It completed 720 inputs and
400 publications at 1,139,015,680 B peak guard RSS.
The control emitted raster tile setup records before and during input.
The removed frame scan previously ran in that setup function.
The diagnostic rows before and during input numbered 210 and 4,400.

### Extended wheel memory observation

Candidate PID 79271 started at 20:46:40 MSK. It used the same live
document, viewport and title settle, with 2,160 delta-16 events and a
direction change every 540 events. It hit both scroll boundaries twice,
reaching 13,791.5 CSS pixels and returning to zero. The browser
completed 2,160 inputs and 1,862 publications. The input window ran
for 38.15 seconds at an actual 56.59 Hz input cadence. The first changed scroll publication
used for interval counting arrived at 64.75 ms. The last change
preceded the final input by 2.14 s while the position stayed at zero.
The full-window rate was 20.52 scroll-changing publications/s,
including time at the boundaries. Median, p95 and maximum
scroll-changing intervals were 36.53, 58.55 and 2,198.98 ms.
738 of 783 intervals exceeded 16.67 ms.

The 50 ms process-tree observer recorded 1,198 samples, from 0.53 to
65.63 seconds after the driver launch. Its sampled peak was
1,285,099,600 B of physical footprint at 52.46 seconds. This observation
includes scrolling. The browser, driver and 3 GiB memory guard exited 0.
The guard sampled 1,230,798,848 B peak RSS. One-minute host load was
3.72→3.57. This was one longer observation on the candidate.

## Deferring empty CSSOM child-rule lists

Commit `782e6c514` creates a leaf style rule’s child list on first CSSOM
access or mutation when the rule has native retained storage. Engine
traversals read published children directly. The list has stable identity
and belongs to the rule’s arena even when a temporary caller requests it.
Insertion and deletion propagate ownership and invalidate styles as before.

An allocation fixture used the cached 1,648,921-byte Valve `main.css`
body with SHA-256
`f86324bf8ffa19d8af396df2ac7bee29796aff93ccd50deee4fda952ebd79545`.
The ordinary owner-sheet parse yielded 11,363 top-level rules and
12,525 rules including descendants. It deferred 10,524 child lists.
Forcing their creation grew the document arena from 42,721,358 B to
44,573,588 B. The 8-byte owner field costs 100,200 B across all
12,525 rules. The resulting estimated reduction is 1,752,030 B in
the cold stylesheet fixture before CSSOM accesses those lists.

| Focused check | Compile peak guard RSS | Runtime peak guard RSS |
| --- | ---: | ---: |
| `style_rule_list_lifetime_test` | 2,215,510,016 B | 32,768 B |
| `media_evaluation_candidates_test` | 2,211,577,856 B | 32,768 B |
| `container_rule_test` | 2,205,302,784 B | 29,442,048 B |
| `css_rule_list_parentage_test` | 2,197,471,232 B | 32,768 B |
| `stylesheet_conversion_workspace_test` | 2,207,072,256 B | 4,718,592 B |
| `css_rule_interfaces_test` | 6,538,739,712 B | 11,747,328 B |
| `style-rule-list-without-prealloc` | 2,200,961,024 B | 32,768 B |
| `rule_list_allocation` | 2,206,646,272 B | 92,356,608 B |

All focused checks exited 0. The list lifetime test also passed with its
temporary request scope poisoned at 737,280 B peak guard RSS.

The before browser used single-unit C `-prod` receipt
`20261126-204909-8fac3fa2`, sealed at `e4f82292e`.
Executable SHA-256 was
`55fa0d66020e48d2be20e2cef09e5a97d899545c7039ac4575a0ceac631d4520`.

The after browser used single-unit C `-prod` receipt
`20261126-211416-33fa1f3b`, sealed at `782e6c514`.
Executable SHA-256 was
`a2627fff2dac6ac17f9f6c4840b459a6e469250d2b849d2008c87a309a5d1262`.
The candidate build and headless smoke guards exited 0 at
7,687,438,336 B and 145,883,136 B peak RSS.
Both receipts recorded a dirty shared checkout. An earlier managed
attempt exited 1 at 7,653,834,752 B peak guard RSS when Clang could
not write its temporary object on the full data volume. macOS denied
standard pruning of one idle legacy app bundle. The first retry moved
compiler temporaries, then exited 1 at 7,684,472,832 B peak RSS when
the preprocessed source filled the main data volume. The successful retry
used the existing compressed-receipt mode and private temporary storage
on the mounted Vox Dota scratch volume.

### Live patch

Each fresh window used a 1024×768 document at backing scale two,
automatic JavaScriptCore execution, live direct HTTPS, an empty private
profile and HTTP cache, and retained OS caches. The audit required the
complete 15,620-byte patch with a normalized digest, 133 images, a visible
document and loaded fonts. Runtime assets and reference inputs were pinned.
The settled value is the median of the last three seconds of a twelve-second
observation following the scheduled 22-second audit. The process-tree
observer sampled footprint every 50 ms and reports a sampled peak.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| before A | 93448 | 21:02:33 | 22.19 s | 580,783,944 B | 1,029,624,296 B | 56 | 890,945,536 B | 3.21→4.35 |
| before B | 94173 | 21:03:09 | 22.16 s | 578,309,888 B | 1,035,653,416 B | 55 | 887,144,448 B | 4.48→3.96 |
| after A | 12714 | 21:19:36 | 22.20 s | 633,802,568 B | 1,081,889,232 B | 55 | 924,106,752 B | 3.92→3.62 |
| after B | 13070 | 21:20:11 | 22.13 s | 592,482,072 B | 1,053,348,328 B | 55 | 898,908,160 B | 3.49→3.41 |

All complete patch browsers, drivers and guards exited 0. The native
libraries, adblock helper and other pinned runtime assets matched.
The settled medians were 579,546,916 B and 613,142,320 B.
The candidate was 33,595,404 B above the control median.
The live launches ran in build order with varying host load.
The candidate was 285,503,132 B above Brave’s earlier visible
median of 327,639,188 B.

Separate mapping diagnostics after the same settled observation passed the
complete audit and browser, driver, vmmap and guard exited 0. The maps
describe dirty regions in the main task.

| Launch | PID | Settled footprint | Untagged | WebKit Malloc | IOSurface | Graphics accelerator | Peak guard RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control map | 6040 | 579,489,656 B | 292.8 MiB | 109.0 MiB | 41.3 MiB | 34.6 MiB | 909,950,976 B |
| Candidate map | 16427 | 572,444,440 B | 287.0 MiB | 109.5 MiB | 41.3 MiB | 34.6 MiB | 894,648,320 B |

One-minute load was 3.77→3.98 and 3.33→2.78. The candidate diagnostic
fell below the control, unlike the two standard candidate launches.
The live results leave the change in settled footprint unresolved.
The cold stylesheet allocation measurement isolates the list storage.

| Launch | PID | Start MSK | First complete audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| before A | 95020 | 21:03:44 | 4.47 s | 719,437,824 B | 4.45→4.65 |
| before B | 95168 | 21:03:50 | 3.40 s | 776,765,440 B | 4.65→4.92 |
| after A | 13653 | 21:20:47 | 5.58 s | 844,103,680 B | 3.41→3.37 |
| after B | 13849 | 21:20:54 | 3.15 s | 672,301,056 B | 3.37→3.34 |

The first-load audit requested a 250 ms interval. Both builds passed
`css-nesting`, `conditional-rules`, `nth-child-of-class` and
`scope-shadow-sharing` pixel-exact. The twelve PNG hashes matched.
Capture guards peaked at 161,546,240 B and 162,398,208 B.

The initial local JavaScript fixture exercised a direct style-rule
insertRule method absent from the control’s compact interface.
Browser PID 1900 exited 0 and the driver and guard exited 1
at 303,939,584 B peak RSS.
The corrected private-profile fixture used the existing grouping-rule
methods and checked the same CSSRuleList object, nested-rule ownership
and updates after deletion. Both live browsers passed and exited 0.
PIDs were 3099 and 16350. Both fixture guards exited 0
at 306,364,416 B and 305,283,072 B peak RSS.

### Native scrolling

Each wheel launch supplied 720 delta-16 events at nominal 60 Hz with
reversal at event 360 after a 23-second settle from the matching title.
All four complete patch audits passed. Every browser, driver and guard
exited 0. Rates count changed completed native layer publications over the
entire first-to-last input interval.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max (ms) | Over 16.67 ms | Inputs / completed publications | Actual input Hz | Leading / trailing gap (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| before A | 95989 | 21:04:18 | 28.12 | 34.86 / 55.82 / 120.97 | 340/359 | 720 / 396 | 56.32 | 61.12 / 10.85 |
| before B | 96884 | 21:05:00 | 26.28 | 37.90 / 60.98 / 131.23 | 322/346 | 720 / 383 | 54.60 | 54.63 / 8.55 |
| after A | 14678 | 21:21:21 | 28.89 | 34.00 / 53.03 / 121.21 | 356/379 | 720 / 416 | 54.81 | 61.89 / 6.80 |
| after B | 15525 | 21:22:04 | 29.01 | 33.85 / 52.71 / 126.07 | 347/370 | 720 / 409 | 56.38 | 60.98 / 4.02 |

| PID | Input window | First / highest / final CSS scroll | Peak guard RSS | One-minute load |
| ---: | ---: | ---: | ---: | ---: |
| 95989 | 12.7671 s | 33.5 / 12,079.5 / 0.0 | 1,192,919,040 B | 5.03→4.72 |
| 96884 | 13.1676 s | 33.5 / 12,082.5 / 0.0 | 1,135,886,336 B | 4.50→3.88 |
| 14678 | 13.1176 s | 33.5 / 12,045.0 / 0.0 | 1,155,301,376 B | 3.27→3.16 |
| 15525 | 12.7521 s | 33.5 / 12,044.5 / 0.0 | 1,154,482,176 B | 3.16→3.19 |

Candidate wheel process-tree footprint peaked at 1,213,550,624 B
and 1,221,087,240 B in the two runs. Candidate host load was lower.
Both candidate runs exceeded 16.67 ms on more than 93% of their
scroll-changing intervals. This endpoint is native frame installation.

### Core Image cache diagnostics

A separate instrumented experiment on receipt `20261126-203739-9cf2fe49`
intercepted the filter context constructor in the executing Mach-O range.
Only the temporary diagnostic supplied `kCIContextCacheIntermediates`
as false. All four runs passed the same live audit and delivered the
same wheel schedule. Every direct source in the table was a 2048×1760
drop shadow recorded during or after the input window. The before-input
median covers seconds 19–22 after the driver launched.

| Context in launch order | PID | Before input median | Sampled peak | Direct sources | Observed publications/s | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| ci-default-a | 83747 | 575,524,608 B | 1,228,459,968 B | 635 | 22.80 | 1,168,965,632 B | 4.70→4.51 |
| ci-off-a | 84715 | 581,685,040 B | 1,200,656,392 B | 505 | 17.73 | 1,156,104,192 B | 4.51→5.71 |
| ci-off-b | 85714 | 576,425,824 B | 1,200,115,744 B | 613 | 22.77 | 1,154,400,256 B | 5.81→5.60 |
| ci-default-b | 86680 | 581,947,160 B | 1,206,964,208 B | 750 | 27.68 | 1,200,685,056 B | 5.60→4.44 |

The cache-off trials observed lower peaks and slower publications with
stage logging enabled. The timing trade-off ruled out disabling the cache.

A second probe measured the main task during a 900 ms pause after scroll
completion. The first reclaim used both Core Image resource cleanup and
malloc pressure relief and observed a 413,302,784 B fall. On the repeat,
the matched pause control fell 86,163,456 B and the reclaim run fell
86,458,368 B. The larger initial drop did not repeat. The final pressure
relief calls returned zero bytes. These pauses occur after the wheel
endpoint while exiting.

| Post-input diagnostic | PID | Start MSK | At pause start | At pause end | Peak guard RSS |
| --- | ---: | ---: | ---: | ---: | ---: |
| ci-reclaim | 88081 | 20:55:18 | 1,173,491,552 B | 760,188,768 B | 1,181,122,560 B |
| exit-reclaim-control | 89204 | 20:56:28 | 1,226,313,568 B | 1,140,150,112 B | 1,203,535,872 B |
| exit-reclaim | 90112 | 20:57:23 | 1,166,643,016 B | 1,080,184,648 B | 1,149,075,456 B |

## Retiring inline style query replies

`1f80acb55` allocates the inline-style attribute reply in the compact
host's temporary workspace. The host copies the reply before retiring
the workspace. The style declaration and custom-element reactions use
the existing DOM allocation owner. The focused preallocation fixture
checks byte-for-byte reply equality, the live declaration and the
unchanged attribute after retirement. A reply with a long attribute
uses less than one quarter of the control's retained arena growth.
All five inline-style cases passed with the reply workspace protected
after retirement. The compile and runtime guards exited 0 at
6,508,724,224 B and 720,896 B sampled peak RSS. An earlier compile
exited 1 at 1,966,800,896 B because the fixture's arena owner needed
to be mutable.

### Build identity and live checks

The published control was single-unit C `-prod` receipt
`20261126-212428-84ea3523` at `dbd2b6947`, executable SHA-256
`ee7bc24c90ab33bf3359011c111bae9a5a9c942885a7ec2a4492779fbf22a20d`.
The candidate was the signed staged executable of single-unit C
`-prod` receipt `20261126-213520-63ce1725` at `1f80acb55`, SHA-256
`edbad6b691a50efb721bc4e686c56b97e80df50a5e4c74360ea288edb08589d5`.
The candidate's compile and startup smoke guards exited 0 at
7,673,528,320 B and 101,482,496 B peak RSS. The worker ran out of
space writing the publication receipt after smoke. Validation used
the staged executable in place under its artifact lease. The shared
bundle continued to serve the control. The AVIF library, adblock
worker and runtime resource hashes matched. Seven large cached page
resources matched across the first successful memory pair.

Fresh launches used a visible native 1024×768 viewport at backing
scale two, private empty profiles and HTTP caches, automatic
scripting, direct live HTTPS and retained OS caches. The audit
required loaded fonts, 133 images and 15,620 bytes of patch text
matching the established digest after replacement of 39 UUIDs.
The 50 ms simultaneous process-tree footprint sample ended 12 seconds
after the scheduled audit. The last three seconds supply the settled
median. The sampled peak is a polling lower bound.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| control A | 23747 | 21:30:49 | 22.20 s | 579,997,464 B | 1,039,470,360 B | 56 | 896,974,848 B | 2.40→3.49 |
| control B | 26591 | 21:34:40 | 22.14 s | 610,357,064 B | 1,025,118,000 B | 55 | 887,898,112 B | 3.73→3.55 |
| candidate A | 36985 | 21:42:53 | 22.15 s | 599,388,024 B | 1,030,147,936 B | 56 | 866,304,000 B | 2.80→2.83 |
| Brave | 37788 | 21:43:32 | 22.77 s | 330,112,944 B | 843,079,528 B | 55 | 887,095,296 B | 3.16→3.26 |
| candidate C | 43513 | 21:50:02 | 22.17 s | 571,658,104 B | 1,031,148,080 B | 55 | 894,746,624 B | 4.83→6.48 |

All five rows completed with browser, driver and guard exit 0.
The Vox medians were 595,177,264 B for the control and 585,523,064 B
for the candidate. Their ranges overlapped across different host
loads. The candidate median was 255,410,120 B above Brave.

Brave used Chromium `158.0.8127.92` and matched the preceding Brave
executable and framework hashes. Trials before the successful Brave
launch failed because the scratch driver imported an unused dependency,
the page returned a different patch digest, the driver compared the
normalized text against the raw byte count, and a direct navigation
returned a reset. The three failed browsers that started exited 0.
The four started guards exited 1 at 2,310,144 B, 884,523,008 B,
886,243,328 B and 596,508,672 B. One attempted guard could not create
its scratch directory on the full volume. The valid audit checked
14,450 bytes after normalization. The candidate remained above Brave.

An early candidate memory run in PID 38371 observed an incomplete
audit file. The browser ended with SIGTERM and the driver and guard
exited 1 at 879,607,808 B. Subsequent checks wrote to mounted scratch
storage and waited for a readable audit. PID 39801 still landed on a
navigation error. Its browser ended with SIGTERM and its guard and
driver exited 1 at 275,775,488 B.

The first complete audits on the two control readiness launches
took 3.24 s and 2.92 s. The staged launches took 4.16 s and 3.14 s.
PIDs were 27256, 27342, 38720 and 38818, respectively. Browsers,
drivers and guards exited 0. Peak guard RSS was 680,263,680 B,
669,286,400 B, 813,629,440 B and 754,384,896 B. The first-audit
interval was 250 ms. All four reference cases were pixel-exact
in both builds, and all 12 resulting PNG hashes matched.
The cases were same-size SVG image replacement, hidden SVG paint
server style update, selection between controls and selection moved
between subtrees. Capture guards exited 0 at 175,128,576 B and
163,708,928 B peak RSS. Two additional SVG paint-server ID collision
reftests were pixel-exact on the candidate, with guard exit 0 at
160,808,960 B. The three focused bridge-identity cases passed with
reply protection enabled, including SVG construction, removal and
reordering. Their compile and runtime guards exited 0 at
6,542,704,640 B and 9,338,880 B peak RSS.

### Native wheel input

`tools/measure_precise_scroll.py` used `VOX_TEST_WINDOW=1`, a
23-second settle from the matching title, 720 delta-16 inputs at
nominal 60 Hz and direction reversal after input 360. Each recorded
wheel trial passed the full audit and moved the document about 12,000
CSS pixels before returning to within half a pixel of the start.
Rates cover the first-to-last input window and count changed
completed native layer publications. Browser, driver and guard exits
were 0 for each row.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max (ms) | Over 16.67 ms | Inputs / completed publications | Actual input Hz | Leading / trailing gap (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| control A | 27494 | 21:35:25 | 28.74 | 33.81 / 53.11 / 121.26 | 343/365 | 720 / 403 | 56.61 | 55.21 / 11.43 |
| control B | 28771 | 21:36:07 | 27.96 | 35.02 / 56.18 / 121.84 | 334/356 | 720 / 395 | 56.46 | 56.50 / 10.01 |
| candidate A | 40147 | 21:47:12 | 28.51 | 33.94 / 53.77 / 121.06 | 340/363 | 720 / 402 | 56.46 | 75.31 / 10.70 |
| candidate B | 40686 | 21:47:54 | 28.75 | 34.13 / 53.84 / 124.41 | 344/368 | 720 / 407 | 56.16 | 70.82 / 4.33 |

Input windows were 12.7009, 12.7343, 12.7343 and 12.8018 seconds.
Peak guard RSS was 1,120,632,832 B, 1,106,804,736 B, 1,124,466,688 B
and 1,100,562,432 B in order. One-minute loads were 3.92→4.30,
4.30→3.84, 2.02→2.38 and 2.27→4.00. A preceding candidate wheel
attempt in PID 38933 ran into a full disk creating its tab session.
Its driver exited 120 with an empty guard receipt. The next launch
was blocked before starting by a failed log write. The completed runs
are grouped by build and have overlapping throughput. The rate and
frame intervals leave the scrolling target open.

### Allocator diagnostic

The allocator interposer checked the executable's Mach-O UUID and
the compiled `vmemory_block_new_sized` range, then counted resident
pages in the live blocks at 31 seconds with `mincore`. Both diagnostic
launches passed the patch audit. Browser, driver and guard exits were 0.
The preceding executable had SHA-256
`a2627fff2dac6ac17f9f6c4840b459a6e469250d2b849d2008c87a309a5d1262`
and Mach-O UUID `3206ef84-8d03-3779-acca-b00d3031ee86`.
The candidate UUID was `5ede1dd7-4394-3b2a-a98d-7e556bee2dfc`.

| Diagnostic | PID | Live blocks | All resident block bytes | Largest document arena resident | Main base resident | Other threads resident | Peak guard RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| preceding | 21240 | 435 | 294,256,640 B | 184,893,440 B | 69,877,760 B | 15,400,960 B | 906,313,728 B |
| candidate | 41845 | 414 | 288,718,848 B | 184,238,080 B | 68,567,040 B | 15,417,344 B | 897,122,304 B |

The preceding sample recorded 112,061 block acquisitions and 111,626
releases. The candidate recorded 112,601 acquisitions and 112,187
releases. Both reported zero dropped or invalid entries. The largest
preceding document block held 4,947,968 resident bytes and grew during
inline-style JSON encoding. The candidate's equally sized block grew
during an attribute change. These stacks identify block growth
points. Individual block bytes cover allocations from multiple paths.
The instrumented settled footprints were 575,688,448 B and
568,889,112 B, with one-minute load of 3.15→2.94 and 3.16→5.75.

## Transferring completed Fetch bodies

`0815efb2b` hands the accumulated stream buffer to Fetch's consume-body
callback at EOF. Synchronous XHR takes that owned buffer when its
received-byte list is empty. Buffered response sources still supply an
independent copy to the callback. A focused test checks the accumulator's
buffer identity and reuse after handoff. The synchronous Fetch fixture
also reopens the same request and checks response text and progress.
The generated C assigns the array directly to the empty XHR buffer.

All 18 Fetch handoff and synchronous and asynchronous XHR cases passed
with C-backend preallocation. The compile guards sampled peaks of
1,289,879,552 B, 3,163,734,016 B and 3,138,125,824 B. Their runtime
guards peaked at 32,768 B, 75,022,336 B and 9,191,424 B. The first
compile rejected a mutable closure capture at 492,306,432 B peak RSS.
A later focused compiler tried to stage C on the full system volume
and exited 1 at 2,615,934,976 B. The successful retry put V's temporary
files on the mounted scratch volume.

### Signed candidate

Receipt `20261126-215221-71c36cc1` failed before sealing its inputs
on the full disk. The next single-unit C `-prod` compile at
`20261126-220410-a447572b` sealed `0815efb2b` and exited 0 at
7,692,189,696 B peak guard RSS. The signed executable SHA-256 was
`3a01db41036678df401c0a071941b151252e3408460e02348cd554a2d68d3187`.
The worker reached the staged app and stopped before recording the
startup result. A fresh staged `--headless-smoke` passed at
100,974,592 B peak guard RSS. These checks used the original staged
bundle under its reader lease. The current installed control still
used `dbd2b6947`. The AVIF library and adblock helper hashes matched.

A loopback fixture reused one synchronous XHR for 524,288 B,
786,432 B and an empty 204 response. The staged browser passed
after document installation in PID 64329. The audit appeared at
4.16 s and browser, guard and driver exited 0 at 340,393,984 B
peak guard RSS. Running the fixture from the parser stalled on
both the installed control and staged candidate. Their driver
timeouts ended PIDs 64147 and 60461 with SIGTERM and guard exit 1
at 230,932,480 B and 231,014,400 B. A main-thread sample of the
staged parser launch reached the synchronous event-loop wait.

The same live direct HTTPS, private profile and cache, native 1024×768
scale-two viewport and full patch digest were used. Each observation
continued 12 seconds after the 22-second audit. The settled footprint
uses the final three seconds of 50 ms process-tree samples. Both
browsers, drivers and 3 GiB guards exited 0.

| Candidate | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 61270 | 22:13:33 | 22.15 s | 559,402,800 B | 1,012,453,888 B | 53 | 879,427,584 B | 2.70→2.48 |
| B | 61692 | 22:14:08 | 22.13 s | 559,632,152 B | 1,007,619,624 B | 52 | 864,583,680 B | 2.92→2.36 |

The candidate median was 559,517,476 B. The preceding signed staging
cohort measured 585,523,064 B. Its range and host load differ from
this pair. The change in whole-browser footprint has no isolated
attribution. The candidate median remained 229,404,532 B above the
earlier audited Brave launch.

The first complete audits took 3.42 s and 7.67 s in PIDs 64455
and 64507. The readiness probe requested a 250 ms audit interval.
Browsers, drivers and guards exited 0 at 674,693,120 B and
887,521,280 B peak guard RSS. Host loads were 2.06→2.21 and
2.21→2.33.

Two staged native wheel runs used 720 inputs at nominal 60 Hz,
delta 16, a reversal after input 360 and a 23-second title settle.
The full patch audits passed. The throughput interval runs from
the first input through the last and counts completed native layer
publications that moved the document.

| PID | Start MSK | Scroll publications/s | Median / p95 / max (ms) | Over 16.67 ms | Inputs / completed publications | Delivery Hz | Leading / trailing gap (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 62606 | 22:14:44 | 29.29 | 33.97 / 53.47 / 122.44 | 352/374 | 720 / 378 | 56.31 | 53.31 / 8.59 |
| 63451 | 22:15:26 | 30.59 | 31.68 / 50.59 / 125.59 | 364/389 | 720 / 429 | 56.53 | 75.80 / 2.60 |

The 12.7686 s and 12.7182 s input windows moved to 12,044.5 and
12,040.5 CSS pixels and returned to 1.0 and 0.0 CSS pixels.
Browsers, drivers and guards exited 0. Peak guard RSS was
1,108,770,816 B and 1,127,202,816 B. One-minute load was 2.33→2.62
and 2.62→2.63. Most intervals still missed the 60 Hz frame budget.

### Native path diagnostics

The control probes used the published `ee7bc24c90ab33bf3359011c111bae9a5a9c942885a7ec2a4492779fbf22a20d`
executable and verified Mach-O UUID `F9DEE698-E074-3B4F-8740-67D130128160`,
the function ranges, and two native stack locations for the copy
probe. Both successful launches audited the entire live patch and
used 240 native wheel inputs at nominal 60 Hz, delta 16 and reversal
at 120 after the 23-second title settle. Browser, driver and
guard exits were 0 for PID 52141 and PID 55274, with peak guard RSS
of 1,118,666,752 B and 1,104,117,760 B. Host loads were 4.26→3.78
and 4.68→5.07.

Compiled C identifies the previously observed XHR block-growth stack
as the asynchronous receive task. The corresponding copy probe saw
63 deliveries totaling 946,640 B before wheel input. The synchronous
probe's separate launch hit the tab-session disk-space error and
exited 139 before readiness in PID 58873. Its driver and guard
exited 1 at 2,502,246,400 B sampled peak RSS. These traces establish
the asynchronous path on this workload. Synchronous execution on
the live patch remains unverified.

The drop-shadow geometry probe observed 211 aligned 2048×1760
render requests after wheel input began. The matching clip at full
document height would reduce the requested output to 2048×1540
including the device-pixel fringe. Across the observed clips the
proposed output areas were 32.18% smaller in aggregate. The
instrumented geometry covers the scrolling phase and its completion
tail.

The native fixture compared that proposed output crop while supplying
Core Image the full input. Both the tight and zero-origin blur crops
differed by one value across 12,497 channels. A separate drop-shadow
crop differed by one value across 2,218 channels. All three
restricted-output variants failed the existing exact pixel comparisons.
The full-output control matched the copied input reference. The
renderer keeps the full-output path and exact references. After
restoring it, the native filter suite passed its input ownership,
pixel and repeated frame checks. The driver and guard exited 0
at 774,340,608 B peak RSS.

## Reading live child elements directly

`24334244d` routes `Element.children.length` and indexed reads
through the native tree. Counts traverse the immediate children and
indexed reads serialize a single element. Full child lists still support
named lookup and enumeration. The existing query boundary flushes
pending writes before each read. It also serves the child element list
for native document fragments.

Eight focused cases passed in the C-backend preallocation fixtures.
They cover DOM navigation, live element and fragment collections,
text and comment siblings, reordering, wrapper identity and pending
markup replacement. Reply memory was protected after retirement.
The compile guards sampled 7,279,067,136 B, 6,541,393,920 B and
6,466,797,568 B peak RSS. Their runtime guards sampled 12,451,840 B,
1,179,648 B and 32,768 B. All six guards exited 0.

### Published control and Brave

The managed worker published the prior changes from single-unit C
`-prod` receipt `20261126-221910-84edd6df` at `a1aa15552`.
Its executable SHA-256 was
`065b1b193cb8ed260019d484790742bbbf085f62fd5a356b1c0c8d50f2011793`.
Two standalone diagnostics passed the complete live patch audit. The
first observed 3,332 `:scope > *` replies in 3,428 selector calls
on the preceding `ee7bc24c` executable. PID 68417 and its driver and
guard exited 0 at 880,574,464 B peak guard RSS. The published control
issued 3,332 such replies out of 3,429 selector calls. PID 78528,
its driver and its guard exited 0 at 892,715,008 B peak guard RSS.
These diagnostic traces motivated using the direct child list.

Fresh processes opened the live patch over HTTPS using private empty
profiles and HTTP caches, retained OS caches and automatic scripts.
The audits checked the visible 1024×768 scale-two viewport, loaded
fonts, 133 images and the exact patch digest after normalizing UUIDs.
The footprint observations sampled the process tree every 50 ms.
The settled medians use the last three seconds of a twelve-second
observation after the fixed audit. Peak footprint is the highest
simultaneous sample. Browsers, drivers and guards exited 0.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox control A | 71840 | 22:25:20 | 22.18 s | 564,645,608 B | 1,022,398,712 B | 51 | 887,898,112 B | 2.02→1.88 |
| Vox control B | 72480 | 22:25:56 | 22.18 s | 565,071,640 B | 1,026,216,424 B | 53 | 877,936,640 B | 1.97→1.90 |
| Brave A | 78876 | 22:29:43 | 22.01 s | 378,445,864 B | 822,140,872 B | 55 | 891,944,960 B | 2.98→2.76 |
| Brave B | 79579 | 22:30:19 | 22.01 s | 324,411,408 B | 829,382,672 B | 56 | 896,679,936 B | 2.76→3.24 |

Brave identified Chromium `158.0.8127.92`. Its executable and
framework hashes matched the preceding verified installation.
The settled medians were 564,858,624 B for the published Vox control
and 351,428,636 B for Brave. The Vox control measurements overlapped
focused test compilation. The full comparison also records the
native input pace and host load.

A separate control mapping run audited the complete patch in PID
83284 at 22.18 seconds and settled at 582,487,832 B. The main task's
`vmmap -summary` showed 294.3 MiB of dirty untagged mappings, 110.4 MiB
of dirty WebKit Malloc, 41.3 MiB of dirty IOSurface and 34.6 MiB of
dirty graphics accelerator memory. Browser, driver, `vmmap` and guard
exited 0. Peak guard RSS was 898,875,392 B with one-minute load
3.75→3.38.

### Published child collection build

The single-unit C `-prod` receipt `20261126-223005-69f7562a`
published `24334244d` as
`775693c537ef94009b36b45c61c5945a492ee67f4819a098ab41dc7c3a85ab5f`.
The compile and startup guards exited 0 at 7,663,403,008 B and
101,695,488 B peak RSS. The corresponding control guards exited 0
at 7,711,408,128 B and 72,531,968 B. Both executables used their
pinned runtime libraries and assets.

| Candidate | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 85234 | 22:35:30 | 22.17 s | 554,241,768 B | 1,010,012,480 B | 50 | 862,732,288 B | 1.78→2.17 |
| B | 85927 | 22:36:05 | 22.15 s | 591,204,072 B | 1,039,175,856 B | 51 | 902,774,784 B | 2.17→2.33 |

Browser, driver and guard exits were 0. Both controls and both
candidates showed all 133 image models complete at the fixed audit.
The candidate median was 572,722,920 B, 7,864,296 B above the
published control median. The ranges overlapped. The candidate
median remained 221,294,284 B above Brave, and the memory goal
remains open.

First complete audits on the control took 3.16 s and 2.89 s in
PIDs 84085 and 84183. The candidate took 4.40 s and 3.18 s in
PIDs 86453 and 86558. All four readiness runs used a 250 ms audit
interval and exited 0 with their drivers and guards. Their guards
peaked at 709,771,264 B, 735,019,008 B, 759,840,768 B and
692,731,904 B. Host loads were 3.38→3.67, 3.67→3.70, 2.33→2.46
and 2.91→2.91.

### Native scrolling and reference pixels

The native wheel driver settled for 23 seconds after the matching
title. Each trial delivered 720 precise events at nominal 60 Hz
with delta 16 and reversal after input 360. All four full-patch
audits passed. Throughput counts completed native publications
that moved the document over the first-to-last input interval.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max (ms) | Over 16.67 ms | Inputs / completed publications | Actual input Hz | Leading / trailing gap (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| control A | 74350 | 22:27:05 | 27.68 | 35.44 / 56.29 / 121.29 | 334/358 | 720 / 397 | 55.59 | 52.69 / 7.90 |
| control B | 75700 | 22:27:47 | 28.22 | 34.51 / 55.18 / 121.47 | 336/357 | 720 / 395 | 56.83 | 55.99 / 7.23 |
| candidate A | 86622 | 22:36:52 | 29.91 | 32.06 / 52.27 / 130.55 | 363/385 | 720 / 408 | 55.86 | 54.62 / 0.09 |
| candidate B | 87146 | 22:37:35 | 29.80 | 32.72 / 51.53 / 125.30 | 358/382 | 720 / 422 | 56.09 | 56.07 / 3.31 |

The input windows were 12.9343, 12.6509, 12.8708 and 12.8177
seconds. Each moved beyond 12,000 CSS pixels and returned within
one pixel of the start. All browser, driver and guard exits were 0.
Peak guard RSS was 1,145,880,576 B, 1,155,645,440 B,
1,108,738,048 B and 1,125,777,408 B in order. One-minute loads were
3.49→4.28, 4.26→4.69, 2.99→3.94 and 3.94→3.24. These runs
were grouped by build with differing host activity. Over 93% of
the candidate scroll intervals missed the 60 Hz budget.

Both builds passed pixel-exact same-size SVG image replacement,
inherited SVG paint-server style mutation, two SVG paint-server ID
collision cases, and two selection cases. The 18 capture PNGs
matched across the builds with pinned reference source hashes.
The capture guards exited 0 at 179,437,568 B and 181,354,496 B
peak RSS. Seven large downloaded patch resources matched across
the published control and both candidate memory launches.

### Live operation check

The published candidate trace in PID 89526 passed the full patch
audit at 22.13 seconds. It issued 2,277 child count queries and
1,055 single-child index queries. The two direct paths accounted
for the same 3,332 calls that used `:scope > *` on the control.
The candidate logged 92 other selector calls and zero
`:scope > *` calls. Browser, driver and guard exited 0 at
872,759,296 B peak guard RSS. One-minute load was 2.70→2.79.

The first instrumented candidate launch in PID 88567 captured
five images at the scheduled audit. Its driver ended the browser
with SIGTERM and the guard exited 1 at 558,776,320 B. The recorded
operation replacement uses the complete-page repeat. The timing
and memory rows above come from separate launches.

## Releasing idle macOS frame buffers

Commit `c04d3f058` releases spare frame storage after one second without a
new frame. The idle timer waits for native paint and document work to
unwind. An atomic slot reservation protects a live producer or image
provider, and the IOSurface use count protects an ongoing compositor
read. The next frame can allocate a spare when it resumes.

The frame-pool suite passed in ARC and manual retain modes. It checked
held images, a read-fenced IOSurface, reclaiming idle bitmap and IOSurface
slots, and pixel-exact repaint after reclaim. The native idle dispatcher
also passed, including a second frame arriving before the first cleanup
deadline. These checks ran through a 3 GiB guard that exited 0 at
196,853,760 B peak RSS. Native publication, capture-idle and layer surface
checks passed as well, including optimized and sanitized builds of the
publication and layer surface fixtures. Their guard exited 0 at
299,089,920 B peak RSS.

The managed worker published single-unit C `-prod` receipt
`20261126-224919-34b74783` from the shared checkout with executable
SHA-256 `c6c17be7e23b7f5bdf26381c6e6b44a661332ab382ce3439c0a80c685d06bdc2`.
The compile and headless smoke guards exited 0 at 7,739,621,376 B and
101,040,128 B peak RSS. The preceding documentation build had receipt
`20261126-224117-75c56be9` and executable SHA-256
`e52c730356e9e8bf1376a70f07758ecfb63d285090464669f3efe2b9eb23f60f`.

### Frame pool diagnostics

A read-only main-queue probe matched each production executable's
Mach-O UUID and frame pool symbol and sampled its six slots every five
seconds up to 35 seconds. The prior executable had three 2048×1760
IOSurfaces totaling 43,253,760 B. All three were available to the pool
from the 10-second sample onward and still mapped at 35 seconds.
The new executable held two slots at five seconds, including one
in use. All six slots were empty from 10 through 35 seconds.

| Diagnostic | UUID | PID | Full audit | Settled footprint | Peak guard RSS |
| --- | --- | ---: | ---: | ---: | ---: |
| Prior build | `E6778A90-8AFF-33A9-BEBA-DF008F730AD2` | 96017 | 22.35 s | 563,040,072 B | 921,862,144 B |
| Frame cleanup | `08BC235C-5EA1-38CF-ADC6-EBDEDA1BFBED` | 4397 | 22.17 s | 529,583,872 B | 934,182,912 B |

Both browsers, drivers and guards exited 0. The probe compiler and its
guard exited 0 at 2,637,824 B peak RSS. The frame cleanup diagnostic also
ran `vmmap -summary` after the footprint observation and exited 0. It
reported 16 KiB of dirty IOSurface memory, 285.6 MiB untagged,
107.8 MiB WebKit Malloc and 34.6 MiB graphics accelerator.
The earlier independent control map above reported 41.3 MiB of dirty
IOSurface memory. Both diagnostic browsers used the same native AVIF
library and adblock worker hashes.

### Live RAM

Four fresh launches of the new executable alternated retaining and
releasing idle frame buffers. `VOX_KEEP_IDLE_FRAME_BUFFERS=1` retained
the buffers with the same idle timer and other cache policy. All runs
used fresh empty profiles and HTTP caches, direct HTTPS, retained OS
caches and a 1024×768 viewport at backing scale two. The audit at
22 seconds checked a visible complete document, an initialized
JavaScriptCore context, loaded fonts, all 133 complete images and the
same normalized digest of 15,620 bytes of patch text. The seven
response bodies larger than 100 KiB had matching hashes across the
diagnostic and ordinary launches.

The driver polled process-tree physical footprint every 50 ms from
launch through twelve seconds after audit. The settled statistic is
the median of the last three seconds. Peak footprint is the largest
simultaneous sample. All browsers, drivers and 3 GiB guards exited 0.
The load column shows one-minute host load on 18 CPUs.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | Load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Retained A | 4874 | 22:55:12 | 22.14 s | 569,380,632 B | 1,027,609,064 B | 55 | 936,361,984 B | 2.71→2.57 |
| Released A | 5325 | 22:55:48 | 22.17 s | 530,894,544 B | 1,013,403,368 B | 55 | 921,042,944 B | 2.57→2.31 |
| Retained B | 5729 | 22:56:24 | 22.12 s | 558,501,584 B | 1,013,289,208 B | 55 | 920,698,880 B | 2.31→2.47 |
| Released B | 6327 | 22:56:59 | 22.13 s | 549,113,624 B | 1,035,096,552 B | 55 | 939,933,696 B | 2.47→3.30 |

Settled footprint fell by 38,486,088 B and 9,387,960 B in the two pairs.
The medians were 563,941,108 B with retention and 540,004,084 B with
release, a reduction of 23,937,024 B. Startup peaks varied across both
modes. The earlier live Brave median of 351,428,636 B is still
188,575,448 B below the Vox median. The currently installed Brave
executable and framework still match that cohort's hashes. The
less-RAM-than-Brave goal remains open.

### Native wheel input

Four additional fresh launches on the same executable alternated retention
and release. The guarded `tools/measure_precise_scroll.py` driver delivered
720 delta-16 precise wheel inputs at nominal 60 Hz with a reversal after
360 events. A 23-second settle began at the matching document title. The
driver used the same direct live URL, private profiles and HTTP caches,
1024×768 document viewport, 112 px of browser chrome and backing scale two.
All four patch audits passed. Browser, driver and guard exits were 0.

The endpoint was a completed native frame installation after outer view
paint. Throughput counts publications that move the document, divided
by the entire first-to-last input window. The interval statistics use
gaps between those scroll-changing publications.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max (ms) | Over 16.67 ms | Inputs / completed publications | Actual input Hz | Leading / trailing gap (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Retained A | 7268 | 22:57:35 | 30.04 | 32.76 / 52.55 / 119.69 | 353/379 | 720 / 382 | 56.98 | 56.31 / 10.13 |
| Released A | 7869 | 22:58:17 | 29.84 | 32.69 / 51.50 / 120.20 | 356/383 | 720 / 387 | 56.02 | 53.71 / 10.34 |
| Retained B | 8451 | 22:58:59 | 26.76 | 37.10 / 57.83 / 128.06 | 327/351 | 720 / 373 | 54.81 | 58.64 / 10.00 |
| Released B | 9096 | 22:59:42 | 29.23 | 33.27 / 53.04 / 124.56 | 338/360 | 720 / 384 | 58.37 | 54.65 / 9.26 |

| Launch | Input window | First / greatest / final CSS scroll | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| Retained A | 12.6174 s | 33.5 / 12,043.5 / 0 | 1,142,030,336 B | 3.30→2.87 |
| Released A | 12.8352 s | 33.5 / 12,040.5 / 0 | 1,148,026,880 B | 2.80→2.93 |
| Retained B | 13.1176 s | 33.5 / 12,085.5 / 3 | 1,132,363,776 B | 2.93→3.38 |
| Released B | 12.3176 s | 33.5 / 12,046 / 0 | 1,166,213,120 B | 3.59→3.27 |

The release trials fell within the control throughput range. More than
92% of scroll-changing publication intervals missed the 60 Hz budget
in each launch. The observations leave a scrolling speed gain unresolved.

### Reference pixels

Both production builds matched the same-size SVG image replacement,
inherited SVG paint-server mutation, two selection cases and
`box-shadow-with-overflow-hidden` pixel-exactly. The
`css-mask-clips-blurred-content` capture differed from its reference
by the same 25,224 pixels on both builds. The 18 actual, reference
and difference PNGs matched byte for byte across builds. The reference
inputs and native libraries stayed fixed. Both comparison drivers and
guards exited 1 for the existing clipped-blur mismatch at 261,832,704 B
and 261,341,184 B peak guard RSS.

### Time to complete patch audit

Four more fresh launches alternated the same two modes and polled the
complete audit every 250 ms. The measurement includes process launch,
live requests and the observation delay. All browsers, drivers and
3 GiB guards exited 0.

| Launch | PID | Start MSK | First passing audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Retained A | 10630 | 23:00:57 | 7.65 s | 953,909,248 B | 3.13→3.44 |
| Released A | 10850 | 23:01:06 | 22.93 s | 958,939,136 B | 3.44→2.80 |
| Retained B | 11367 | 23:01:30 | 6.66 s | 935,280,640 B | 2.80→2.76 |
| Released B | 11539 | 23:01:38 | 6.39 s | 941,490,176 B | 2.76→2.94 |

The first release launch finished substantially later than its control.
The second finished 0.27 seconds before its paired control.
These live observations leave the loading-time effect unresolved.

## Sharing stationary snapshots with the native layer

Commit `44ec37dd9` lets the stationary raster cache retain the completed
native frame. The frame owns its pixel provider, so the cache and the
native layer can use the same immutable image. A skipped frame leaves
the cache empty. A nested draw that replaces the cache keeps its own
image when the outer frame completes. Ordinary bitmaps outside a
native frame still use the existing snapshot and byte-copy paths.

The stationary raster tests passed in both snapshot and byte-copy modes.
The ARC and manual-retain frame-pool tests passed, including skipped-frame
handling, IOSurface ownership and exact pixels after idle pool cleanup.
The final frame-pool, publication, capture-idle and surface checks used a
3 GiB guard that exited 0 at 432,521,216 B peak RSS. The additional
ASan/UBSan pool test passed with a 195,674,112 B guard peak. The guard
for the stationary fixture and initial pool run exited 0 at 186,646,528 B.

The managed worker published single-unit C `-prod` receipt
`20261126-230938-fb1e9389`, verified at `44ec37dd9`, as executable
SHA-256 `b4e9fb88e925a499e01b859a6038019ad07dcb822910ee56b0c1c166ca259526`.
The compile and startup smoke guards exited 0 at 7,702,495,232 B and
91,570,176 B peak RSS. The receipt records the preceding documentation
request and verified the new source tree before publication.

### Live snapshot allocation check

The first broad copy probe aborted before navigation with browser exit
−6 and driver and guard exit 1. Its guard peaked at 78,741,504 B. The
narrow probe intercepted only Quartz bitmap snapshots. It checked the
executing Mach-O UUID and text range, and attributed calls of at least
32 KiB by their executable-relative return addresses. On the previously
installed frame-cleanup executable, it counted 38 views of 14,417,920 B
at the stationary snapshot call in the browser draw callback. That
launch completed the patch audit in 22.38 s, logged 31 stationary frame
reuses and settled at 547,524,424 B. Browser, driver and guard exited 0
at 947,535,872 B peak guard RSS. The probe compiler and its guard
exited 0 at 2,113,536 B.

The new executable alternated the copied path
(`VOX_KEEP_STATIONARY_IMAGE_COPY=1`) and the default shared path.
The probe matched UUID `5B8388DF-BA2E-3708-A687-645EF7068D4B` in
both fresh launches. The two visible 1024×768 scale-two documents
passed the audit with an initialized JavaScriptCore context, loaded
fonts, 133 complete images and matching 15,620-byte patch text after
UUID normalization.

| Mode | PID | Start MSK | Audit | Quartz snapshots ≥32 KiB | Completed frame adoptions | Stationary reuses | Settled footprint | Sampled peak | Peak guard RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Copied | 25046 | 23:14:51 | 22.18 s | 39 | 0 | 28 | 534,400,768 B | 1,027,379,568 B | 934,658,048 B |
| Shared | 26078 | 23:15:28 | 22.15 s | 0 | 33 | 30 | 540,757,640 B | 1,010,110,688 B | 911,048,704 B |

Each of the 39 copied snapshots covered 14,417,920 B. The 562,298,880 B
sum describes image extents across the diagnostic launch. Both browsers, drivers,
`vmmap` processes and guards exited 0. One-minute load on 18 CPUs
was 2.52→4.91 and 4.91→4.00.

The settled mapping snapshot showed 292.2 MiB of dirty untagged
memory and 16 KiB of dirty IOSurface memory in the copied mode.
It showed 281.6 MiB untagged and 13.8 MiB IOSurface in the shared mode.
Both kept 34.6 MiB of graphics accelerator mappings. The cache now
holds the published surface in the same slot that owns the displayed
frame. These diagnostics establish the eliminated snapshot calls.

### Live RAM with a retained IOSurface

Fresh ordinary launches of the same executable kept the full audit,
viewport, direct HTTPS policy, private profile and HTTP cache, and
retained OS caches. No copy probe or frame diagnostics were enabled.
The driver polled process-tree physical footprint every 50 ms
from launch until twelve seconds after the audit. The median of its
last three seconds supplies the settled statistic. The peak is the
largest simultaneous polling sample. All browsers, drivers and
3 GiB guards exited 0.

| Mode | PID | Start MSK | Audit | Settled footprint | Peak footprint | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Copied A | 26668 | 23:16:04 | 22.12 s | 533,810,968 B | 1,011,879,680 B | 55 | 929,726,464 B | 3.92→3.66 |
| Shared A | 27285 | 23:16:40 | 22.14 s | 556,125,976 B | 1,026,904,576 B | 51 | 939,048,960 B | 3.66→2.57 |
| Copied B | 27843 | 23:17:15 | 22.18 s | 525,307,576 B | 1,004,933,392 B | 51 | 914,833,408 B | 2.57→2.87 |
| Shared B | 28419 | 23:17:51 | 22.15 s | 555,536,152 B | 1,038,291,432 B | 52 | 943,702,016 B | 2.87→2.53 |

The copied path's median was 529,559,272 B. The IOSurface-sharing path
increased it to 555,831,064 B. The two pairs rose by 22,315,008 B and
30,228,576 B. The live measurements motivated keeping a single Quartz
snapshot that can outlive retirement of the corresponding pool slot.

### Scrolling with a retained IOSurface

Four fresh runs alternated the same modes. The guarded
`tools/measure_precise_scroll.py` driver sent 720 precise delta-16
inputs at nominal 60 Hz with direction reversal at input 360.
The matching title started the 23-second settle. All full-patch
audits passed. Browser, driver and guard exits were 0.

The endpoint was completed native layer installation after outer view
paint. Throughput covers the full first-to-last input interval and
counts publications that change the scroll position.

| Mode | PID | Start MSK | Scroll publications/s | Median / p95 / max (ms) | Over 16.67 ms | Inputs / completed publications | Actual input Hz | Leading / trailing gap (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Copied A | 28848 | 23:18:27 | 29.57 | 33.21 / 53.30 / 119.64 | 358/382 | 720 / 421 | 55.66 | 52.19 / 5.63 |
| Shared A | 29783 | 23:19:10 | 30.00 | 32.75 / 52.15 / 118.17 | 356/380 | 720 / 419 | 56.76 | 65.83 / 3.82 |
| Copied B | 30596 | 23:19:52 | 30.66 | 31.69 / 50.57 / 119.83 | 367/391 | 720 / 430 | 56.38 | 60.38 / 3.21 |
| Shared B | 31202 | 23:20:34 | 30.31 | 32.31 / 50.29 / 126.32 | 359/384 | 720 / 423 | 56.76 | 82.45 / 7.19 |

| Mode | Input window | First / greatest / final CSS scroll | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| Copied A | 12.9172 s | 33.5 / 12,077.5 / 0 | 1,142,161,408 B | 2.53→2.46 |
| Shared A | 12.6676 s | 33.5 / 12,078 / 0 | 1,172,045,824 B | 2.42→2.39 |
| Copied B | 12.7517 s | 33.5 / 12,077 / 1 | 1,151,598,592 B | 2.39→2.33 |
| Shared B | 12.6675 s | 33.5 / 12,040.5 / 0 | 1,156,890,624 B | 2.54→2.54 |

The native rates stayed near 30 scroll publications per second with
both modes. All 18 PNGs from the six prior reference cases matched
byte for byte across the two modes. Five cases matched their exact
references. The existing clipped-blur case differed by 25,224 pixels.
Both reference drivers and guards exited 1 at 254,246,912 B and
249,528,320 B peak RSS for that mismatch.

Separate 250 ms full-patch audits passed at 8.92 and 6.68 s in copied
PIDs 34161 and 34618, and at 6.15 and 7.63 s in shared PIDs 34389
and 34822. They ran in alternating order at 23:22:22, 23:22:33,
23:22:40 and 23:22:48 MSK. The browser, driver and guard exits were
0. Guard peaks were 934,871,040 B, 948,174,848 B, 944,685,056 B and
940,539,904 B. The worker was starting the Quartz build during
these launches. The paired load times moved in different directions.

### Sharing one Quartz snapshot and releasing the surface

Commit `e2ebf34f3` publishes one immutable Quartz image for the layer
and the stationary cache. The pool can release its scratch IOSurface
at the idle boundary while the layer and the cache retain the picture.
If Quartz cannot create the snapshot, the frame can still use the
pooled provider.

The updated stationary raster fixture counts one snapshot per completed
frame. It also verifies the newer cached image survives an older nested
frame's completion. The frame-pool fixture confirms that all pool slots
can be discarded while the shared stationary image stays pixel-exact.
ARC and manual-retain pool, stationary, native publication and
capture-idle checks passed at 301,006,848 B peak guard RSS. The guarded
ASan/UBSan frame-pool run passed at 195,706,880 B peak RSS.

The managed single-unit C `-prod` build published the Quartz revision
as receipt `20261126-232151-a71085f4` with executable SHA-256
`a13f533469dc8e1a49bbb07335a69f8a9c9a06190d667440ade934c18c85519d`.
The compile and startup smoke guards exited 0 at 7,747,911,680 B and
89,522,176 B peak RSS.

The expanded narrow probe counts both Quartz snapshots and direct bitmap
providers of at least 32 KiB. It matched UUID
`E740FD75-3756-30C0-93A1-D1F897350884` and the executable-relative call
sites. Both launches audited the complete live patch. In the copied
mode the browser draw callback took a snapshot and the native layer
created a pooled provider. In the shared mode the native layer made
one snapshot for the two owners and released the scratch slot.
The two counts describe their respective observed launches.

| Mode | PID | Start MSK | Audit | Quartz snapshots | Additional frame pool providers | Shared images adopted | Settled footprint | Sampled peak | Peak guard RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Copied | 38854 | 23:27:09 | 22.37 s | 52 | 52 | 0 | 557,125,472 B | 1,019,481,712 B | 899,956,736 B |
| Shared Quartz | 39378 | 23:27:45 | 22.12 s | 45 | 0 | 45 | 551,243,592 B | 989,433,480 B | 875,741,184 B |

Each frame snapshot and pooled provider above covers 14,417,920 B.
Both settled maps had 16 KiB of dirty IOSurface memory. The
instrumented browser, driver, `vmmap` and guard exits were 0.
The probe compiler and guard exited 0 at 1,622,016 B peak RSS.

The same probe identified another native paint path. One reused
decoded pixel address supplied a 15,641,600 B image to
`native_copy_cg_image` 129 times in the copied launch and 121 times
in the shared launch. Each call made another Quartz data provider
over those same bytes. These are counts of wrappers over an
existing pixel array.

### Live RAM with one shared Quartz snapshot

Four fresh ordinary launches of the Quartz revision repeated the
50 ms process-tree sampling and the same live full-page audit.
Only the copied launches set `VOX_KEEP_STATIONARY_IMAGE_COPY=1`.
The bundle and native libraries stayed fixed across the cohort.
The seven responses larger than 100 KiB had matching hashes across
the diagnostic and ordinary memory launches.
All browsers, drivers and 3 GiB guards exited 0.

| Mode | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Copied A | 39802 | 23:28:22 | 22.16 s | 562,712,344 B | 1,017,171,736 B | 51 | 900,464,640 B | 2.49→2.51 |
| Shared A | 40365 | 23:28:57 | 22.14 s | 554,307,328 B | 995,249,872 B | 55 | 879,099,904 B | 2.51→2.58 |
| Copied B | 41288 | 23:29:33 | 22.17 s | 559,419,208 B | 1,021,398,856 B | 55 | 911,032,320 B | 2.58→2.60 |
| Shared B | 41962 | 23:30:08 | 22.14 s | 581,865,192 B | 1,010,568,936 B | 56 | 903,987,200 B | 2.60→2.61 |

Sampled peak footprint fell by 21,921,864 B and 10,829,920 B.
The peak median fell from 1,019,285,296 B to 1,002,909,404 B.
Settled footprint fell by 8,405,016 B in pair A and rose by
22,445,984 B in pair B. The settled medians were 561,065,776 B
and 568,086,260 B. The observed reduction applies to startup peaks,
and the settled comparison is mixed. The shared median remains
216,657,624 B above the recent live Brave median of 351,428,636 B.

### Scrolling with one shared Quartz snapshot

Four fresh launches repeated the native wheel protocol above, with the same
copy switch, viewport and scale. The driver delivered all 720 precise
events in each run and all four live patch audits passed. Browser, driver
and guard exits were 0.

| Mode | PID | Start MSK | Scroll publications/s | Median / p95 / max (ms) | Over 16.67 ms | Inputs / completed publications | Actual input Hz | Leading / trailing gap (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Copied A | 42752 | 23:30:44 | 29.68 | 32.72 / 52.10 / 120.59 | 354/378 | 720 / 418 | 56.46 | 54.79 / 4.00 |
| Shared A | 43522 | 23:31:27 | 29.41 | 33.19 / 51.14 / 119.47 | 352/375 | 720 / 415 | 56.39 | 55.27 / 6.63 |
| Copied B | 44365 | 23:32:09 | 28.63 | 34.16 / 54.05 / 123.68 | 330/355 | 720 / 393 | 57.98 | 55.82 / 9.37 |
| Shared B | 45159 | 23:32:51 | 29.07 | 33.22 / 54.14 / 119.18 | 354/376 | 720 / 417 | 55.59 | 59.33 / 3.93 |

| Mode | Input window | First / greatest / final CSS scroll | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| Copied A | 12.7343 s | 33.5 / 12,079 / 1.5 | 1,160,560,640 B | 2.61→2.90 |
| Shared A | 12.7510 s | 33.5 / 12,075.5 / 0 | 1,196,064,768 B | 2.91→3.26 |
| Copied B | 12.4000 s | 33.5 / 12,046.5 / 0 | 1,163,231,232 B | 3.26→2.90 |
| Shared B | 12.9351 s | 33.5 / 12,043 / 0 | 1,172,897,792 B | 2.90→3.17 |

Scroll-changing publications stayed near 29 per second. More than 92%
of their intervals exceeded the 60 Hz budget in every run. The change
is exercised while preparing stationary images.

Both Quartz modes matched the same 18 PNG hashes across all six
reference captures. Five cases matched their exact references. The
existing `css-mask-clips-blurred-content` case differed by 25,224
pixels in both modes. Both reference drivers and guards exited 1
for that mismatch. Peak guard RSS was 240,287,744 B and
250,609,664 B.

### Full patch readiness on the Quartz revision

Four additional fresh launches alternated the same two modes.
The complete patch audit was polled every 250 ms from process
launch. All browsers, drivers and 3 GiB guards exited 0.

| Mode | PID | Start MSK | First passing audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Copied A | 48048 | 23:34:38 | 12.16 s | 920,076,288 B | 3.78→3.43 |
| Shared A | 48264 | 23:34:51 | 12.15 s | 897,712,128 B | 3.48→3.25 |
| Copied B | 48490 | 23:35:05 | 11.91 s | 927,334,400 B | 3.25→2.98 |
| Shared B | 48696 | 23:35:18 | 12.18 s | 898,285,568 B | 2.98→3.29 |

All four first passing audits landed within 0.3 seconds of each other.

### Provider creation during native wheel input

A first diagnostic launch recorded the provider events and passed the
full audit in PID 49004 at 23:35:35 MSK. It delivered 720 inputs and
400 completed native publications. The wheel driver prints its
buffered input records after the run, so line order could only
supply totals. Browser, driver and 3 GiB guard exited 0 at
1,165,328,384 B peak guard RSS. Its probe compiler and guard
exited 0 at 1,376,256 B peak RSS.

The repeat tagged each call with the wheel driver's input timebase.
It matched the same Quartz executable and UUID and confirmed the full
patch audit in PID 49897 at 23:37:28 MSK. The driver delivered 720
inputs and observed 391 completed publications. The first-to-last
input window was 12.8237 s.

| Operation | Before input | Within input window | After last input |
| --- | ---: | ---: | ---: |
| Quartz stationary snapshots | 47 | 3 | 1 |
| Provider creation over the 15,641,600 B decoded image | 127 | 2,702 | 7 |

All 2,702 input-window providers used the same decoded pixel address at
the `native_copy_cg_image` call site. A provider wrapper references
those bytes directly. The counts describe paint-path activity during
precise wheel input. Browser, driver and 3 GiB guard exited 0 at
1,157,955,584 B peak RSS. The timestamped probe compiler and guard
exited 0 at 2,867,200 B peak RSS. One-minute host load was 4.71→3.58.

## Reusing Quartz sources and skipping clipped background tiles

A live trace on the stationary-snapshot build located the source of
the repeated 15,641,600-byte image wrappers. Every matched call went
through `native_copy_cg_image`, `native_draw_image_part_in_context` and
`native_draw_image_tiles_transformed`. PID 53078 completed the full
patch audit and 720 wheel inputs at 23:41:06 MSK. The trace counted
134 providers before input, 2,695 from the first to the last input
timestamp, and seven afterward. The browser, driver and 3 GiB guard
exited 0 at 1,152,843,776 B peak guard RSS. One-minute host load was
3.75→3.92 on 18 CPUs.

A separately instrumented launch of `8c4a1330f` used executable
SHA-256 `e4106cbdcb2a6abdc33e65ee31ae2be0c4b717167bbcfd680de6c5f551961345`
and UUID `8A5805A7-BBD2-3C09-A467-6AF806B67985`. It traced each
crop and draw through Quartz. In the input window, 2,077 of 2,520
draws lay outside the device clip even with a two-pixel margin.
All the crops used partial source rectangles. PID 60137 audited the
complete patch and delivered 720 inputs at 23:48:23 MSK. Browser,
driver, probe compiler and guards exited 0. Browser and probe compiler
guard peaks were 1,164,115,968 B and 1,982,464 B. Host load was 3.16→4.80.

Commit `fba0fa9ab` wraps the decoded source lazily at the first Quartz
draw in a batch and releases it when the batch ends. Each tile still
crops its own source rectangle. Path-backed images continue resolving
their native image independently for each tile. Commit `e350ba82b`
uses the active Quartz clip to skip offscreen tiles for large decoded
images with translation-only CSS transforms. It retains a two-device-pixel
margin for antialiasing and keeps the small-image rasterizer's own clip test.

The focused ARC checks ran the actual native entry points against a
bitmap context. Rounded clips, transformed destinations, all three
interpolation modes, and a second draw after mutating the same source
buffer passed. The cull case retained a tile in the clip margin and
observed five source creations with culling disabled and four with it
enabled. It also tested a rotated transform and a path-backed image.
Both normal checks and the culling ASan/UBSan check exited 0.
The 3 GiB guard peaks were 155,959,296 B, 153,518,080 B and
128,581,632 B.

### Live provider reuse

The shared worker published single-unit C `-prod` receipt
`20261126-234509-07c64881` at `fba0fa9ab`. The executable SHA-256
was `ba1c197adb1cd396f79890b87edd3b0bd0940c2e6737a0a09a7a17b92936fa64`
with Mach-O UUID `1E59C28C-4C45-35C8-9BB8-E88C4B30990F`.
The build and startup smoke guards exited 0. The build guard peak
was 7,695,138,816 B.

Live Vox checks opened fresh visible 1024×768 viewports at backing
scale two. They used direct HTTPS, automatic JavaScriptCore, empty
private profiles and HTTP caches, and retained OS caches. Audits
checked the complete patch digest, loaded fonts and all 133 images.
Wheel launches ran `tools/measure_precise_scroll.py` through the 3 GiB
guard after a 23-second title-matched settle. The tool delivered 720
delta-16 precise events at nominal 60 Hz with reversal at event 360.
Counts use the actual first-to-last input timestamps and the
completed Cocoa layer publication boundary.

Both instrumented launches matched the executable UUID, checked
the call stack and saw just one decoded address for the measured
source. The control set `VOX_DISABLE_QUARTZ_SOURCE_REUSE=1`.
All browser, driver and guard exits were 0.

| Mode | PID | Start MSK | Before | During input | After | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate sources | 62963 | 23:50:29 | 121 | 2,688 | 7 | 1,177,862,144 B | 3.85→3.99 |
| Shared source | 63937 | 23:51:11 | 17 | 369 | 1 | 1,149,255,680 B | 3.99→3.27 |

The probe counted 86.3% fewer providers during input. A provider
references the decoded pixel array. Those counts measure wrapper
activity. The process-tree samples below measure physical footprint.

The uninstrumented footprint launch sampled the process tree every
50 ms. It took the median of the final three seconds of a 12-second
observation after the complete 22-second audit. Peak is the
largest simultaneous sample.

| Mode | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate A | 64933 | 23:51:59 | Incomplete | | | | 958,136,320 B | 3.07→2.74 |
| Shared A | 65918 | 23:53:01 | 22.15 s | 546,737,920 B | 987,319,848 B | 54 | 883,523,584 B | 2.74→3.59 |
| Separate B | 66970 | 23:53:37 | 22.15 s | 562,859,848 B | 994,512,688 B | 50 | 890,535,936 B | 3.59→3.20 |
| Shared B | 67669 | 23:54:12 | 22.15 s | 566,267,576 B | 1,028,231,536 B | 52 | 939,671,552 B | 3.20→3.48 |

The first control audit saw five images and 1,743 bytes of patch
text. Its driver timed out and the guard exited 1 after the browser
quit normally. All successful browsers, drivers and guards exited 0.
The seven cached responses larger than 100 KiB matched in all three
complete runs. In the one complete pair, settled footprint rose by
3,407,728 B and the sampled peak rose by 33,718,848 B. A preceding
baseline launch of `8c4a1330f` passed the audit at 22.16 s in PID
57980 at 23:46:37 MSK and measured 560,091,000 B settled and
993,316,560 B sampled peak. Its browser, driver and guard exited 0,
at 907,411,456 B peak guard RSS and load 3.86→4.37.

| Mode | PID | Start MSK | Scroll publications/s | Median / p95 / max (ms) | Over 16.67 ms | Inputs / completed publications | Actual input Hz | Leading / trailing gap (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate A | 68598 | 23:54:49 | 27.58 | 36.15 / 55.58 / 121.85 | 337/359 | 720 / 396 | 55.23 | 63.12 / 7.65 |
| Shared A | 69802 | 23:55:32 | 27.34 | 35.99 / 57.92 / 126.89 | 327/349 | 720 / 387 | 56.32 | 56.58 / 9.31 |
| Separate B | 71043 | 23:56:15 | 27.40 | 35.84 / 55.95 / 125.62 | 332/353 | 720 / 391 | 55.80 | 63.08 / 3.36 |
| Shared B | 72244 | 23:56:57 | 28.75 | 34.08 / 54.06 / 120.73 | 334/357 | 720 / 394 | 57.91 | 55.26 / 4.70 |

| Mode | Input window | First / greatest / final CSS scroll | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| Separate A | 13.0172 s | 33.5 / 12,049 / 1.5 | 1,165,787,136 B | 3.48→7.20 |
| Shared A | 12.7671 s | 33.5 / 12,050 / 0 | 1,161,773,056 B | 7.20→5.56 |
| Separate B | 12.8852 s | 33.5 / 12,049 / 2 | 1,196,834,816 B | 5.56→4.95 |
| Shared B | 12.4167 s | 33.5 / 12,082 / 0 | 1,158,561,792 B | 4.95→5.77 |

All wheel audits passed and browser, driver and guard exits were 0.
The clipping build compiled during these trials. The two pairs
moved in different directions and more than 93% of their intervals
missed the 60 Hz frame budget. The results establish a reduction in
wrapper creation. They leave scrolling and settled RAM unresolved.

The four bitmap reference inputs had zero pixel differences between
modes. `background-pixel-snapping` matched its Brave reference.
`overlapping-background-tile`, `whole-tile-image-filtering`, and
`repeating-sprite-boundaries` differed by 708,386, 720,673 and
13,068 pixels against their existing references. The preceding
`8c4a1330f` build had the same results. All browsers exited 0.
The reference drivers and guards exited 1 at 231,473,152 B and
260,407,296 B peak RSS for the existing mismatches.

An initial reference run discovered the shared diff tool's missing
`libgc.dylib` and exited 1 at 164,003,840 B guard peak. The default
compiler backend also rejected a generic in the math module
(guard exit 1, 3,080,192 B). Rebuilding the same diff tool with
the C backend and `-gc none` passed at 161,824,768 B guard peak.

Separate 250 ms content audits recorded first complete-patch times of
12.63 and 11.91 s in controls 73283 and 73866, and 11.88 and 12.64 s
with reuse in PIDs 73662 and 74052. They launched in alternating
order at 23:57:38, 23:57:52, 23:58:06 and 23:58:19 MSK. All
browsers, drivers and guards exited 0. Guard peaks were 916,242,432 B,
902,316,032 B, 909,393,920 B and 917,520,384 B in launch order.
The pairs moved in opposite directions.

### Live clip culling

Single-unit C `-prod` receipt `20261126-235247-3c4d35ae` published the
clip change at `e350ba82b`. Its executable SHA-256 was
`d3fea983dd97f631f2a19f91d8b2dd14e1d05fadba15f640cdcb98f90b4a845e`
and its Mach-O UUID was `C4D63009-3D37-3F54-9CF4-40491BFD2EBE`.
The build and startup smoke guards exited 0 at 7,771,537,408 B and
99,893,248 B peak RSS. Both production builds used AVIF library
SHA-256 `ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.

The control used `VOX_DISABLE_QUARTZ_TILE_CLIP_CULL=1` in the same
published browser. Both modes used batch source reuse and the
same live browser, audit, memory and input protocols described above.

| Mode | PID | Start MSK | Input providers | Input crops / draws | Draws outside device clip with margin | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Culling disabled | 74251 | Nov 26 23:58:36 | 382 | 2,674 | 2,203 | 1,160,232,960 B | 4.44→3.60 |
| Translation-only culling | 74864 | Nov 26 23:59:18 | 386 | 2,702 | 2,224 | 1,167,982,592 B | 3.60→4.68 |

Both browsers, drivers and guards exited 0 after 720 inputs and the
complete patch audit. The translation-only eligibility check left this
page on the full batch path. A separate interposer observed the
exact matrix handed to `CGContextConcatCTM`. All 959 target draws used
a diagonal of `(0.5, -0.5)`, including Quartz's CSS y flip. PID 78184
started on Nov 27 at 00:01:51 MSK, completed 180 precise inputs with
reversal at 90, and passed the full audit. Browser, driver and guards
exited 0. The trace and compile guard peaks were 1,084,538,880 B and
1,851,392 B. One-minute load was 3.42→2.51. This identified the
scale-two layout conversion that excluded the live tiles.

| Mode | PID | Start MSK (Nov 27) | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Disabled A | 76835 | 00:00:39 | 22.14 s | 565,071,640 B | 993,660,696 B | 50 | 896,401,408 B | 3.59→3.52 |
| Enabled A | 77562 | 00:01:14 | 22.14 s | 549,899,984 B | 976,244,408 B | 55 | 881,147,904 B | 3.52→3.38 |
| Disabled B | 78936 | 00:02:48 | 22.14 s | 551,046,960 B | 985,763,608 B | 51 | 872,529,920 B | 2.88→2.99 |
| Enabled B | 79635 | 00:03:23 | 22.16 s | 551,423,840 B | 997,461,856 B | 52 | 881,115,136 B | 2.99→3.05 |

All four Vox memory audits passed and browser, driver and guard exits
were 0. The second pair followed the matrix probe and the first Brave
attempt. These mode differences occurred on a workload that remained
ineligible for clipping.

Two fresh Brave windows reached 133 decoded images, loaded fonts
and the same normalized 14,450-byte patch digest. Chromium reported
`158.0.8127.92` and the executable and framework matched the stored
hashes. Both windows were hidden on the sleeping display. PID 78613
started at 00:02:24 and PID 80486 at 00:03:59 MSK. The latter also
had an empty document title at 22 seconds. The browsers exited 0.
Both failed audits exited 1 at 1,106,477,056 B and 1,120,796,672 B
peak guard RSS. The viewport was 1024×768 at scale two in both
attempts. The window server reported loginwindow in front and the
only display asleep. The recent visible Brave median of 351,428,636 B
remains the comparison point.

All four bitmap fixture pairs had zero differing pixels. The same
three pre-existing Brave reference mismatches led to driver and guard
exit 1 at 260,816,896 B peak guard RSS. Both modes matched upstream
`svg-image-source-switch-same-size`,
`svg-paint-server-hidden-inherited-style-update` and
`background-repeat-gradient` exactly. The reference driver and 3 GiB
guard exits were 0 at 262,569,984 B and 262,799,360 B peak RSS.

The ordinary wheel runs for the translation-only build delivered all
720 inputs and passed their complete live audits. The browser, driver
and guard exited 0 in each case. Its scaled tile path remained unchanged
across these controls.

| Mode | PID | Start MSK (Nov 27) | Scroll publications/s | Median / p95 / max (ms) | Over 16.67 ms | Inputs / publications | Actual Hz | Leading / trailing gap (ms) | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Disabled A | 81159 | 00:04:24 | 27.89 | 34.95 / 54.81 / 137.23 | 341/364 | 720 / 371 | 55.09 | 55.85 / 1.88 | 1,171,603,456 B | 9.76→9.87 |
| Enabled A | 82070 | 00:05:06 | 26.96 | 36.79 / 58.11 / 124.05 | 319/342 | 720 / 345 | 56.69 | 57.39 / 7.42 | 1,140,998,144 B | 9.80→12.92 |
| Disabled B | 83104 | 00:05:49 | 26.89 | 36.77 / 58.13 / 126.37 | 330/351 | 720 / 355 | 55.09 | 57.97 / 4.16 | 1,155,170,304 B | 12.92→11.41 |
| Enabled B | 83834 | 00:06:31 | 29.36 | 33.35 / 53.68 / 114.87 | 351/375 | 720 / 381 | 56.30 | 54.08 / 0.14 | 1,164,034,048 B | 11.41→7.21 |

The input windows were 13.0520, 12.6840, 13.0519 and 12.7705 seconds.
Each began at 33.5 CSS pixels and returned to zero after reaching
12,043, 12,052.5, 12,050 and 12,078.5 CSS pixels respectively.
The scaled-build preparation overlapped these observations.
First complete-patch audits took 12.62, 12.12, 12.38 and 12.37 s.
Their browser PIDs were 84490, 84820, 85217 and 85686 starting at
00:07:13, 00:07:27, 00:07:40 and 00:07:54 MSK. All exits were 0
and the guard peaks were 918,142,976 B, 935,428,096 B, 905,986,048 B
and 936,837,120 B.

### Validating scaled tiles

Commit `666c03f9c` maps the destination through its actual
axis-aligned transform before testing against the active device clip.
The focused test compared the half-scale path to the original draw and
observed one fully clipped tile skipped with pixel-exact output.
Its test and guard exited 0 at 156,729,344 B peak guard RSS.

The shared worker's `20261127-000306-0ad6ce68` attempt ran out of
space retaining generated C on the data volume. Its guard exited 1
at 7,743,340,544 B peak RSS. The preceding bundle remained installed.
The first private validation attempt selected the manifest's FastC
backend and failed the compressed C input configuration check.
Its guard exited 1 at 281,542,656 B peak RSS. The retry explicitly
selected the C backend and kept its signed app and sealed inputs on
the mounted scratch volume.

The private single-unit C `-prod` build sealed `666c03f9c`.
Its executable SHA-256 was
`aa3d969a3e5118e9364f8b04a84b21304c7b0315b062b4f4ef997b3aeef1b8da`
and its Mach-O UUID was `6CE1D5CA-0862-33DB-872D-583A61B231BD`.
Build, signature verification and headless startup passed.
Build and startup guards exited 0 at 7,707,721,728 B and
103,383,040 B peak RSS. The scaled fixture also passed ASan and
UBSan at 132,661,248 B peak guard RSS.

The first instrumented control logged 418 tab-directory ENOSPC
errors. PID 95094 stopped before wheel input when the 3 GiB guard
sampled 3,237,134,336 B RSS. The guard exited 125 and terminated its
child with exit 137. The enabled diagnostic in PID 95281 at
00:16:37 completed 720 inputs and the full patch audit. It logged
1,197 tab-directory ENOSPC errors and its guard peaked at
1,803,943,936 B. Browser, driver and guard exited 0. One-minute
load was 5.58→3.42.

The enabled trace counted 467 large-background crops and draws during
input. Every draw intersected the device clip with the two-pixel
margin. It counted 383 providers on one decoded address in the input
window, with 21 providers and 26 crops before it and one each
afterward. The translation-only build's disabled trace recorded 2,674
crops and draws during input, including 2,203 outside the clip.
These traces establish clipping activity on the live patch. Their
startup failures and different builds limit timing comparisons.

### Footprint on the scaled build and Brave

Each ordinary run passed the full audit and recorded
22 seconds to the scheduled content check, then 12 seconds
of idle observations. Both new Brave windows were visible after
the display became active. Their audits matched the same URL,
1024×768 viewport, scale, fonts, 133 images and normalized digest.
Brave used Chromium `158.0.8127.92` and the same installed executable
and framework hashes as its earlier visible cohort. The Vox cache
inventories matched for all seven retained responses above 100 KiB.
All six browsers, drivers and guards exited 0. These launches
logged zero tab-directory ENOSPC errors.

| Mode | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Culling disabled A | 96956 | 00:18:02 | 22.13 s | 557,813,624 B | 992,874,360 B | 52 | 889,094,144 B | 2.72→2.32 |
| Culling enabled A | 97271 | 00:18:38 | 22.13 s | 558,960,456 B | 985,878,296 B | 53 | 894,025,728 B | 2.13→2.19 |
| Brave A | 97710 | 00:19:14 | 22.05 s | 326,590,264 B | 721,313,544 B | 54 | 1,213,071,360 B | 2.18→2.49 |
| Culling disabled B | 98327 | 00:19:50 | 22.12 s | 554,487,696 B | 990,334,864 B | 54 | 888,602,624 B | 2.37→2.38 |
| Culling enabled B | 98870 | 00:20:26 | 22.13 s | 565,128,984 B | 998,117,144 B | 54 | 881,704,960 B | 2.38→2.40 |
| Brave B | 109 | 00:21:02 | 22.02 s | 367,615,920 B | 856,530,864 B | 55 | 1,233,911,808 B | 2.40→4.04 |

The enabled Vox median was 562,044,720 B and the fresh Brave median
was 347,103,092 B. Vox remained 214,941,628 B above Brave. Culling
raised settled footprint by 1,146,832 B and 10,641,288 B in the two
Vox pairs. Its sampled peak moved in opposite directions.

### Scaled culling and native wheel input

All four ordinary wheel runs completed the patch audit and
720 inputs. Browser, driver and guard exits were 0.

| Mode | PID | Start MSK | Scroll publications/s | Median / p95 / max (ms) | Over 16.67 ms | Inputs / publications | Actual Hz | Leading / trailing gap (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Culling disabled A | 1207 | 00:21:38 | 27.36 | 35.57 / 56.05 / 133.61 | 341/363 | 720 / 397 | 54.20 | 61.78 / 4.27 |
| Culling enabled A | 2081 | 00:22:21 | 28.54 | 35.02 / 54.23 / 123.54 | 351/371 | 720 / 409 | 55.31 | 59.67 / 10.54 |
| Culling disabled B | 2898 | 00:23:04 | 28.44 | 34.60 / 54.68 / 118.94 | 343/365 | 720 / 403 | 56.02 | 59.55 / 3.85 |
| Culling enabled B | 3632 | 00:23:45 | 28.57 | 34.55 / 53.48 / 124.42 | 346/370 | 720 / 405 | 55.52 | 65.01 / 9.60 |

| Mode | Input window | First / greatest / final CSS scroll | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| Culling disabled A | 13.2666 s | 33.5 / 12,047 / 1.5 | 1,131,610,112 B | 4.04→4.13 |
| Culling enabled A | 13.0003 s | 33.5 / 12,047 / 3.5 | 1,147,682,816 B | 4.13→5.38 |
| Culling disabled B | 12.8355 s | 33.5 / 12,048.5 / 0 | 1,189,068,800 B | 5.27→5.96 |
| Culling enabled B | 12.9500 s | 33.5 / 12,046 / 0 | 1,163,198,464 B | 9.41→10.67 |

Throughput rose by roughly 1.2 and 0.1 scroll-changing
publications/s. Host load varied as the tab fix built. Four trials
remained near 28 publications/s with more than 93% of intervals
missing the 60 Hz budget.

The three upstream reftests matched exactly in both modes. The
reference driver and guard exits were 0 at 239,812,608 B and
251,871,232 B peak RSS. All four bitmap pairs matched pixel for pixel
between the two modes. The same three existing Brave reference
mismatches produced a driver and guard exit 1 at 262,029,312 B.

The first readiness control quit normally after two tab-directory
ENOSPC errors in PID 4277 at 00:24:26 MSK. Its audit and 3 GiB guard
exited 1 at 199,475,200 B peak RSS. PID 4326 with culling enabled
started at 00:24:28, logged 298 ENOSPC errors and first passed the
audit after 35.14 s. Its guard peaked at 3,135,455,232 B.
The second pair completed at 12.16 s with culling disabled and
12.64 s enabled. PIDs 5279 and 5726 started at 00:25:05 and
00:25:19 MSK and their guard peaks were 907,821,056 B and
898,826,240 B. Browser, driver and guard exits were 0 in the three
complete observations. The tab-directory failures
leave the load-time comparison unresolved.

### Tab startup when temporary storage runs out

`c95eed275` uses the configured existing absolute `TMPDIR` for
macOS tab sessions and calls the existing process-tab quit path
when session creation or joining fails. The closing flag blocks
subsequent frames from retrying session initialization. It preserves
the process boundary and the atomically reserved private directory.

The session-directory tests passed under the C backend with and
without preallocation at 362,545,152 B and 369,344,512 B peak guard
RSS. The test verified a new isolated directory under the configured
root with owner-only permissions. All five native process lifecycle
checks passed at 26,017,792 B peak guard RSS.

The managed attempt `20261127-002020-b82424fc` exhausted scratch
space while V was writing generated C and exited 1 at
7,717,158,912 B peak guard RSS. Completed test caches were retired
after checking their response hashes, and the validation retry used
the scratch volume for its entire build output.

The signed private build sealed `c95eed275` in single-unit C
`-prod` mode. Its executable SHA-256 was
`fe09423fe5939abca51c93a1cc4db6835266bf75bc01202899136446608208dc`
and UUID was `B28E988F-B55D-32C0-9928-9FDED077F627`. Build and
headless startup guards exited 0 at 7,713,341,440 B and 245,760 B
peak sampled RSS. The startup check completed between guard polls.

A separate macOS probe failed only `mkdtemp` requests with the
tab-session name. It injected one ENOSPC and the browser logged one
tab-directory error. PID 11684 exited 0 after 0.77 s, at
197,935,104 B peak guard RSS. The probe compile, driver and guards
exited 0.

A fresh normal launch in PID 11782 verified the private tab state
under its configured `TMPDIR`. The full live audit passed at
22.14 s with 133 decoded images. The settled footprint was
544,411,440 B across 55 samples, and sampled peak footprint was
971,804,464 B. Browser, driver and guard exited 0 at 863,649,792 B
peak guard RSS. Host load was 5.21→3.92. This single normal launch
verifies directory selection and page readiness. The earlier
347,103,092 B Brave median remains well below the observed Vox
footprint.

## Deferred declaration source reuse trial

On the preceding production bundle `8fd81f94a`, a guarded
main-thread allocator trace validated Mach-O UUID
`81D72240-E69B-3287-9A15-1F6C9BE820C3`, the compiled 80-byte
block ABI and the `vmemory_block_new_sized` symbol range. It tracked
94,561 block acquisitions and 94,294 retirements with zero dropped
records, invalid headers or failed residency queries. At 32 seconds,
the largest scope held 181,272,576 B resident, out of 278,118,400 B
across all observed blocks. The main-thread base held 70,205,440 B.
The snapshot's `vmmap` summary measured 287.4 MiB of dirty untagged
memory, 107.5 MiB of dirty WebKit Malloc, 34.6 MiB of graphics
accelerator and 16 KiB of dirty IOSurface memory.

Nine live blocks opened through deferred style-rule declaration
construction held 9,240,576 B resident. Growth stacks record the
call that opens a block. Other calls may allocate in the same block.
The diagnostic PID 17682 started at 00:40:26 MSK, passed the full
audit at 22.29 s, and settled at 529,731,352 B. The browser, driver,
`vmmap` and guard exited 0 at 907,853,824 B peak guard RSS.
One-minute host load was 3.06→2.37 on 18 CPUs. The probe compiler
guard exited 0 at 2,457,600 B peak RSS.

A separate stylesheet log counted one deferred conversion of the
1,648,921-byte Dota React stylesheet. PID 18183 started at 00:42:00
MSK, passed the audit at 22.14 s and settled at 542,428,904 B.
Browser, driver and guard exited 0 at 919,683,072 B peak guard RSS.
Host load was 2.93→2.57.

Commit `51d282974` shares the immutable source array for exactly
equal deferred declaration lists within large sheets. A temporary
lookup arena retires after conversion. Each rule keeps its own
CSSOM object, parsing context, base URL and resource owner.
Equality includes property order, original spelling and importance.

Focused tests exercised independent CSSOM mutation, importance,
source order and comment-preserving custom properties. The
preallocation build, the run with the source memo and tokenizer
workspace poisoned, the same-binary control and the C-backend
`-gc none` fallback all passed. Compiler guards exited 0 at
2,191,900,672 B and 2,167,013,376 B peak RSS. Focused runtime
guards exited 0 at 4,669,440 B, 9,797,632 B, 409,600 B and
32,768 B.

### Published trial and activity checks

Single-unit C `-prod` receipt `20261127-004648-9f29a71a` published
`51d282974`, executable SHA-256
`317f7212c34696c972d821339cc4b3affd54a9b46757da40e8f871318144336e`
and UUID `6D7D7674-73F7-33D9-B2A1-52C32527EB1E`.
Production and startup smoke guards exited 0 at 7,683,391,488 B
and 98,697,216 B peak RSS. The AVIF library hash was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The control set `VOX_DISABLE_DEFERRED_SOURCE_REUSE=1`.

Each live trial used a fresh process, private empty profile and HTTP
cache, direct HTTPS, retained OS caches, automatic JavaScriptCore
and the visible 1024×768 viewport at scale two. The full patch
audit checked the complete title, fonts, 133 images and the
normalized patch text digest. For memory, the driver polled
process-tree physical footprint every 50 ms and reported the median
of the last three seconds in the 12 seconds following the fixed
22-second audit. Peak footprint is the largest simultaneous sample.

The instrumented enabled launch logged 6,821 reused source lists and
3,705 misses for the main stylesheet. Two other sheets logged
17/151 and 69/170 reuse/miss counts. The paired allocator probes
checked the same published UUID and its compiled symbol range.

| Probe | PID | Start MSK | Opened / retired blocks | Largest scope cursor | Largest scope resident | All tracked resident | Settled footprint | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate | 23390 | 00:52:07 | 94,316 / 94,058 | 186,047,331 B | 183,140,352 B | 276,021,248 B | 529,420,032 B | 908,492,800 B | 2.36→2.10 |
| Shared | 23734 | 00:52:43 | 94,904 / 94,638 | 184,604,628 B | 182,222,848 B | 280,494,080 B | 534,269,672 B | 896,434,176 B | 2.10→1.85 |

Both probes had zero dropped records, invalid headers and failed
residency queries. The full audits passed at 22.33 and 22.16 s.
Browsers, drivers, `vmmap` and guards exited 0. In this diagnostic
pair the largest scope used 1,442,703 B less at its cursors.
Process-wide footprint was higher with reuse enabled.

### Ordinary live measurements

The browser, audit driver and 3 GiB guard exited 0 in all eight
launches. The seven response bodies of at least 100 KiB kept the
same names and hashes across the eight launches. C and D also ran
`vmmap -summary` after their memory endpoints. Those four commands
exited 0.

| Mode | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate A | 24785 | 00:53:54 | 22.16 s | 530,271,952 B | 999,068,064 B | 52 | 915,881,984 B | 1.97→2.14 |
| Shared A | 25089 | 00:54:30 | 22.14 s | 531,304,168 B | 1,014,567,352 B | 51 | 891,928,576 B | 2.14→2.10 |
| Separate B | 25401 | 00:55:05 | 22.16 s | 528,846,592 B | 1,009,799,632 B | 50 | 913,080,320 B | 2.10→2.06 |
| Shared B | 25730 | 00:55:41 | 22.15 s | 581,750,480 B | 1,019,088,592 B | 51 | 918,077,440 B | 2.06→2.25 |
| Separate C | 28158 | 01:00:17 | 22.13 s | 528,568,016 B | 999,149,936 B | 51 | 896,368,640 B | 2.13→2.14 |
| Shared C | 28468 | 01:00:54 | 22.15 s | 530,255,616 B | 996,708,792 B | 52 | 904,347,648 B | 2.14→2.29 |
| Separate D | 28800 | 01:01:30 | 22.13 s | 530,108,184 B | 1,005,294,056 B | 51 | 911,081,472 B | 2.29→2.06 |
| Shared D | 29105 | 01:02:06 | 22.17 s | 529,092,352 B | 994,103,736 B | 51 | 911,179,776 B | 2.06→1.48 |

Settled footprint rose in three pairs and fell by 1,015,832 B in D.
The median rose from 529,477,388 B to 530,779,892 B. B had a
52,903,888 B increase. The other changes ranged from −1.0 to
+1.7 MB. Dirty untagged
storage rose from 284.6 to 288.6 MiB in C and fell from 288.8 to
284.5 MiB in D. The paired measurements leave the source of B's
larger increase unresolved. `7d913ef8d` restored separate sources.
The restored conversion tests passed at 2,191,015,936 B peak compile
RSS and 8,716,288 B peak runtime RSS. The earlier Brave median for the
same live page was 347,103,092 B.

The first complete audit was observed with a 250 ms readiness poll.
All four browser, driver and guard exits were 0. The observed audit
was earlier in both sharing launches amid variation in the controls.

| Mode | PID | Start MSK | Complete audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate A | 26050 | 00:56:17 | 8.18 s | 937,803,776 B | 2.23→2.37 |
| Shared A | 26143 | 00:56:27 | 6.65 s | 911,884,288 B | 2.34→2.47 |
| Separate B | 26222 | 00:56:35 | 7.64 s | 936,247,296 B | 2.47→2.48 |
| Shared B | 26322 | 00:56:44 | 6.66 s | 910,376,960 B | 2.48→2.36 |

All three upstream reference tests were pixel-exact in both modes
(`css-nesting`, `css-vars-custom-property-inheritance` and
`svg-image-source-switch-same-size`). All nine PNG hashes matched
across modes. Reference drivers and guards exited 0 at 246,218,752 B
and 253,804,544 B peak RSS.

Four fresh launches used `tools/measure_precise_scroll.py` on the live
patch with matching screen conditions, 23 seconds of title settle and
720 precise wheel events at a nominal 60 Hz with delta 16 and reversal
at event 360. The complete content audit passed before input in each
launch. Scroll-changing native publications use the full first-to-last
input window as denominator.

| Mode | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Delivery | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate A | 26405 | 00:56:52 | 29.57 | 32.86 / 51.68 / 117.76 ms | 354/380 | 720 / 419 | 55.95 Hz | 73.26 / 4.32 ms | 12.8517 s | 1,158,709,248 B | 2.33→2.55 |
| Shared A | 26769 | 00:57:34 | 29.92 | 32.75 / 51.04 / 121.41 ms | 361/384 | 720 / 421 | 56.02 Hz | 71.78 / 11.35 ms | 12.8338 s | 1,158,742,016 B | 2.55→2.67 |
| Separate B | 27132 | 00:58:15 | 29.77 | 32.71 / 52.27 / 121.05 ms | 360/383 | 720 / 422 | 55.88 Hz | 74.98 / 11.90 ms | 12.8671 s | 1,119,469,568 B | 2.67→2.24 |
| Shared B | 27495 | 00:58:58 | 29.88 | 32.84 / 51.85 / 118.48 ms | 370/392 | 720 / 430 | 54.81 Hz | 77.09 / 8.99 ms | 13.1185 s | 1,137,246,208 B | 2.14→2.26 |

All four launches moved from 33.5 to more than 12,041 CSS pixels
and returned to zero. Browser, driver and guard exits were all 0.
Most intervals remained over 16.67 ms in both modes.

## Lazy JavaScript font-set enumeration

On the declaration-sharing trial bundle, a UUID-verified probe
tracked public JavaScriptCore value protection calls from the Vox
main thread. At 32 seconds it had observed 4,191 protections and 246
releases with zero unmatched calls or dropped records. There were
3,768 distinct live context/value pairs and 3,945 outstanding
protection references. Stack decoding identified 736 live references
from `FontFaceHost.wrap_face` during stylesheet font registration,
plus 1,296 on one `Runtime.bind_event_target` path and 1,541 across
all observed target-binding paths. The probe counts protection
references and leaves object sizes and their transitive JavaScript
graphs unmeasured.

PID 27851 started at 00:59:40 MSK, passed the complete patch audit
at 22.31 s and settled at 527,994,504 B. Its peak sampled physical
footprint was 1,000,313,176 B. Browser, driver and guard exited 0
at 905,232,384 B peak guard RSS. Host load was 2.26→2.05.

`8ba2d6a77` builds the JavaScript set on the first enumeration.
The native set still supplies membership, status and size, and the
JavaScript set follows mutation order once created. A focused test
checks lazy CSS-connected wrappers, object identity and live
iteration after insertion, removal and stylesheet reordering. It
also verifies that an invalid callback leaves the mirror deferred.

Four compiler attempts exceeded the 12 GiB process-tree RSS guard
while the generic-instance checker ran in a forked process. With
`V_CHECK_INSTANCES_IN_BUILD=0`, the regular C backend left those
checks to Clang and built the host and event tests. The two compiler
guards exited 0 at 3,805,478,912 B and 3,091,382,272 B peak RSS.
The six host tests passed with the lazy default and with
`VOX_EAGER_FONT_FACE_SET_CACHE=1`. The three font-load event tests
passed at 55,623,680 B peak runtime RSS. All runtime guards exited 0.

### Published build and protected values

Single-unit C `-prod` receipt `20261127-011055-8a238325` published
`8ba2d6a77`, including the rollback. The executable SHA-256 was
`958c29bd6925c7fee483ae30be7005f61c8b4983ef1bfbd4834168c712680ca3`
and the Mach-O UUID was `6CA482D5-E7D4-309B-A672-916683FB56D6`.
AVIF and the adblock worker kept their previous hashes. Production
and startup smoke guards exited 0, peaking at 7,663,140,864 B and
77,889,536 B RSS. The published receipt sealed the shared working
checkout with unrelated edits present. The eager and lazy modes
used the exact same executable and runtime assets.

Two separate probe launches verified the published UUID and
filtered call sites to the running Vox executable. Both produced
the full patch audit, zero unmatched releases and zero dropped
records. The eager control set `VOX_EAGER_FONT_FACE_SET_CACHE=1`.

| Mode | PID | Start MSK | Audit | Protect / release calls | Live values / refs | CSS font wrapper refs | Settled footprint | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Eager | 36059 | 01:16:12 | 22.18 s | 4,191 / 246 | 3,768 / 3,945 | 736 | 526,634,656 B | 906,788,864 B | 2.16→2.10 |
| Lazy | 36402 | 01:16:48 | 22.15 s | 3,456 / 247 | 3,032 / 3,209 | 0 | 536,268,544 B | 896,827,392 B | 2.10→2.08 |

Both browsers, drivers and guards exited 0. Other target and event
binding reference counts matched. This establishes that the live
page avoided constructing those 736 wrappers. Overall footprint in
these instrumented launches was higher in the lazy mode.

### Live settled memory against Brave

Each set of launches ran Vox with eager wrappers, Vox with lazy
wrappers and then Brave. The live HTTPS page, private profiles and
caches, 1024×768 visible document viewport, backing scale two, and
operating-system cache policy matched the declaration study. The
full visible audit required the page title, complete 133-image set,
loaded fonts and identical normalized 15,620-byte patch text.
Sampling began at process launch. Brave used a native window and CDP
for the audit. The driver rechecked that document after its memory
endpoint. Vox used its native audit and loaded author scripts via
JavaScriptCore. Seven retained Vox response bodies of at least
100 KiB matched by hash in all four launches.

The Brave executable SHA-256 was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and the active framework SHA-256 was
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Both runs reported Chromium `158.0.8127.92`. The six browsers,
drivers and 3 GiB guards exited 0. The first scheduled audit was
22 seconds after launch. Brave B first passed at 25.88 seconds.
Each memory window extended 12 seconds after the passing audit.

| Mode | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Eager A | 36728 | 01:17:23 | 22.13 s | 531,205,888 B | 1,001,754,464 B | 50 | 909,459,456 B | 2.07→2.07 |
| Lazy A | 37049 | 01:17:59 | 22.17 s | 531,959,528 B | 1,008,684,632 B | 52 | 908,705,792 B | 2.55→2.06 |
| Brave A | 37369 | 01:18:35 | 22.00 s | 364,093,288 B | 829,595,424 B | 50 | 1,214,005,248 B | 2.05→1.89 |
| Eager B | 37723 | 01:19:11 | 22.15 s | 530,624,232 B | 1,005,965,632 B | 50 | 923,779,072 B | 1.89→1.73 |
| Lazy B | 38032 | 01:19:47 | 22.13 s | 528,568,064 B | 1,006,850,488 B | 51 | 904,265,728 B | 1.73→2.75 |
| Brave B | 38334 | 01:20:23 | 25.88 s | 358,096,720 B | 809,836,368 B | 51 | 1,295,187,968 B | 2.75→1.97 |

Settled memory moved in opposite directions by 753,640 B and
2,056,168 B across the pairs. The eager median was 530,915,060 B,
and the lazy median was 530,263,796 B. The small median change
falls within the observed variation. The lazy Vox median exceeded
Brave's 361,095,004 B by 169,168,792 B. Vox also had a higher sampled
peak in both comparisons.

### Readiness and reference pixels

All four 250 ms readiness audit launches eventually loaded the
complete patch. In the slower eager launch, the observer initially
reported that there was no document to audit. The variation
leaves the effect of font wrapper creation on readiness unresolved.

| Mode | PID | Start MSK | Complete audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Eager A | 38723 | 01:21:03 | 7.40 s | 939,769,856 B | 1.97→1.89 |
| Lazy A | 38822 | 01:21:12 | 7.13 s | 923,484,160 B | 1.89→1.83 |
| Eager B | 38911 | 01:21:20 | 39.89 s | 956,334,080 B | 1.83→2.39 |
| Lazy B | 39284 | 01:22:02 | 6.14 s | 921,829,376 B | 2.39→2.52 |

Browser, driver and guard exits were all 0. The same three upstream
reference comparisons were pixel-exact in both modes. All nine PNGs
were byte-identical across modes. The reference drivers and guards
exited 0 at 270,008,320 B and 266,862,592 B peak RSS.

### Native wheel input

Four new launches used the same live page, source identities and
native 720-event schedule as the declaration-sharing trials. The
full pre-input patch audit and all browser, driver and guard exits
passed. The endpoint measures completed native scroll-changing
publications over the full first-to-last input interval.

| Mode | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Delivery | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Eager A | 40105 | 01:22:44 | 29.81 | 32.81 / 51.96 / 118.36 ms | 377/399 | 720 / 437 | 53.71 Hz | 59.68 / 4.89 ms | 13.3855 s | 1,151,877,120 B | 2.76→3.27 |
| Lazy A | 40496 | 01:23:26 | 30.07 | 32.49 / 50.88 / 119.25 ms | 355/381 | 720 / 419 | 56.75 Hz | 74.50 / 8.16 ms | 12.6686 s | 1,150,124,032 B | 3.27→3.43 |
| Eager B | 40890 | 01:24:07 | 29.92 | 32.86 / 52.30 / 121.94 ms | 356/380 | 720 / 415 | 56.61 Hz | 79.23 / 9.32 ms | 12.7019 s | 1,124,990,976 B | 3.43→3.01 |
| Lazy B | 41293 | 01:24:48 | 29.77 | 32.69 / 51.24 / 121.08 ms | 363/384 | 720 / 423 | 55.73 Hz | 59.47 / 9.81 ms | 12.9008 s | 1,142,652,928 B | 3.01→2.65 |

All runs started at 33.5 CSS pixels on the first scrolling
publication, reached at least 12,040 CSS pixels and returned to zero.
Throughput moved in opposite directions across the pairs. Over 93%
of scrolling intervals exceeded the 60 Hz budget in every launch.
This measures native publication timing.

A separate main-thread diagnostic sampled callbacks exceeding
18 ms, using the same pinned build and audit. The 720-event launch
(PID 41648 at 01:25:32 MSK) filled its 1,024-sample buffer and
reported 136 dropped samples. It passed the content audit and exited
0. The driver and guard rejected the trace and exited 1 at
1,188,118,528 B peak guard RSS. Host load was 2.60→2.14.

The shorter diagnostic sent 360 events with reversal at 180. PID
42057 started at 01:26:36 MSK, passed the complete page audit and
recorded all 360 inputs over 6.334 seconds. It observed 532 stacks
in 159 slow callbacks with zero dropped samples or capture failures.
All sample timestamps fell inside the input window. Browser,
driver and guard exited 0, peaking at 1,100,595,200 B guard RSS.
Host load was 2.22→2.30.

Of the 532 stack snapshots, 321 were inside
`native_end_css_filter_layer` and 221 were inside
`native_render_css_filter_image`. `_platform_memmove` appeared at
the top of 113 stacks. These counts describe sampled main-thread
states, including time spent waiting inside those calls.

## Loading LibJS locale tables on demand

A fresh control confirmed the complete live 7.42a patch at
22.18 seconds and settled at 533,696,256 B. Its sampled peak was
1,005,228,496 B. `vmmap` reported 290.2 MiB of dirty untagged
mappings, 108.1 MiB of dirty WebKit Malloc, 32.5 MiB of dirty
large malloc mappings and 34.6 MiB of graphics accelerator memory.
The build was the preceding `8ba2d6a77` single-unit C bundle listed
above. PID 44165 launched at 01:30:32 MSK. Browser, mapping
command, driver and guard exited 0 at 895,926,272 B peak guard RSS.
One-minute load was 3.96→3.13 on 18 CPUs.

A guarded allocator interposer on the same executable checked
the running Mach-O UUID. At 32 seconds it held six live records
of at least 512 KiB, out of 169 acquisitions and 163 releases.
It dropped zero records. Two allocations of 21,477,685 B and
1,529,016 B matched the generated startup joins for LibJS
`intl_data/locales.dat` and `intl_collation_data/root.dat`.
The main document executed on JavaScriptCore. A third allocation
of 12,582,912 B matched the CPU scroll raster's 2048×1536 RGBA
buffer. This interposer observes the malloc calls linked through
its patched symbols. Arena allocations and other allocators
remain outside its coverage.

PID 46422 launched at 01:33:28 MSK. The full audit passed at
22.32 s. It settled at 529,223,400 B and reached 1,002,951,096 B
sampled peak. Browser, driver, mapping command and guard exited 0.
The 3 GiB guard peaked at 905,723,904 B for the launch and
1,687,552 B for the diagnostic compiler. Host load was 3.38→2.52.

`4cc0aa7dd` packages the two tables as signed macOS bundle
resources. LibJS opens a read-only mapping on the first lookup
and shares its bytes across realms. Date and number formats read
their selected locale slice. Standalone builds retain embedded
tables. The first production compile rejected the deprecated V
`usize` spelling. `9e57a9015` uses the current `uint` type.

The six native collation cases and the mapping ownership case
passed with the packaged path and its first caller's scratch
arena poisoned. Six collation cases also passed with the embedded
path and GC disabled. The identical date-format assertion at
`intl_date_time_format_test.v:17` failed in the original checkout
and in both candidate modes. The 83 memory and scrolling driver
tests passed, including the new complete bundle asset pin check.

The uninstrumented controls below used the published
`a84e4f678` single-unit C `-prod` executable. Its SHA-256 was
`0ae4e9b72c6ae67b5162fad2f16907d798ce5f845baf49cee5709f3d76b76bcc`
and its UUID was `EA46072C-2DC3-3003-B0BD-698790FBC6F3`.

Each process used direct live HTTPS, an empty private profile and
HTTP cache, retained OS caches and a visible 1024×768 viewport at
scale two. The audit verified the complete patch title, font
readiness, 133 images, and the normalized 15,620-byte text hash.
Process-tree physical footprint samples were collected every 50 ms.
The median uses the last three seconds of the 12-second observation
after the scheduled 22-second audit.

The guarded single-unit C `-prod` receipt
`20261127-014647-ad2d45ad` published `9e57a9015`. Executable
SHA-256 was
`b570fa76e5f3b6a1a164fc69bf51c2704d53043be7cf070022e09710b79df25d`
and its UUID was `54512E94-A2C1-30BD-A5F0-47277F85C6E6`.
Production and smoke guards exited 0 with 7,642,333,184 B and
43,155,456 B peak RSS. Both signed resource files matched the
repository payloads byte for byte.

The first explicit LibJS smoke attempt used literal HTML. It hit
the existing `about:srcdoc` source-origin assertion and its driver
and guard exited 1 at 1,097,728 B sampled RSS. A new local-file
fixture passed with the exact console output
`packaged-intl Jan 1, 1970 -1` using the installed browser's
LibJS DateTimeFormat and Collator. That browser, driver, signing
check and guard exited 0, with 1,572,864 B peak guard RSS.

### Settled footprint

Brave reported Chromium `158.0.8127.92`; the framework and
executable hashes matched the preceding comparison. Both Brave
windows passed the complete visible-page audit before and after
the settle window. All six browsers, drivers and guards exited 0.
The same seven large Vox response bodies matched across the
control and candidate memory launches.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Control A | 49291 | 01:40:01 | 22.18 s | 530,730,728 B | 998,183,352 B | 53 | 908,099,584 B | 2.77→2.80 |
| Control B | 49916 | 01:40:37 | 22.14 s | 528,617,168 B | 999,805,104 B | 52 | 908,345,344 B | 3.22→4.06 |
| Packaged A | 58959 | 01:52:00 | 22.19 s | 502,271,720 B | 970,576,264 B | 51 | 859,881,472 B | 4.41→3.61 |
| Brave A | 59396 | 01:52:37 | 22.00 s | 325,853,032 B | 846,520,144 B | 52 | 1,221,967,872 B | 3.56→3.70 |
| Packaged B | 60257 | 01:53:13 | 22.14 s | 497,307,344 B | 968,397,216 B | 52 | 856,883,200 B | 3.65→4.80 |
| Brave B | 61114 | 01:53:49 | 22.01 s | 321,331,120 B | 840,408,912 B | 51 | 1,216,593,920 B | 4.80→4.78 |

The control median was 529,673,948 B. The packaged build median
was 499,789,532 B, a 29,884,416 B reduction across the cohorts.
The controls and packaged build ran in build order. A later
production job added host load during the candidate launches.
The fresh Brave median was 323,592,076 B.

The matched allocator diagnostic on the packaged build recorded
167 acquisitions, 163 releases and zero drops. Neither table's
startup allocation appeared. The 12,582,912 B scroll-raster
allocation remained. Large dirty malloc mappings measured 12.0 MiB.
PID 62008 launched at 01:54:25 MSK, reached the complete audit
at 22.15 s and settled at 508,301,056 B. Browser, driver, mapping
command and guard exited 0 at 854,704,128 B peak guard RSS.
Host load was 4.78→5.27.

The three upstream comparisons were pixel-exact and all nine
output PNGs matched byte for byte. The control and packaged
reference guards exited 0 at 255,754,240 B and 248,332,288 B
peak RSS.

The two wheel launches used the earlier native delta-16,
720-event, nominal 60 Hz schedule with reversal at event 360
and 23 seconds of title settling. Both passed the pre-input audit
and logged moving native frame publications.

| PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 63510 | 01:55:19 | 26.05 | 37.71 / 59.31 / 146.81 ms | 320/340 | 720 / 373 | 55.08 Hz | 64.88 / 3.00 ms | 13.0526 s | 1,072,857,088 B | 5.02→4.33 |
| 64458 | 01:56:01 | 27.54 | 35.23 / 56.78 / 122.01 ms | 334/358 | 720 / 396 | 55.31 Hz | 65.51 / 10.96 ms | 13.0004 s | 1,070,415,872 B | 4.33→4.29 |

Both trials moved more than 12,000 CSS pixels and returned to
zero. Browser, driver and guard exits were 0. Throughput was
below the preceding cohort while another production build was
running. This pair records native publication timing for the
packaged bundle under those conditions.

## Reclaimable idle scroll rasters

`cc5f9237b` allocates the macOS CPU scroll backing from the
purgeable malloc zone when possible. The existing idle graphics
timer allows macOS to reclaim it. On resumption, available cached
pixels are reused and evicted contents force a full repaint.
GPU tile publication retains its existing lifetime. [Apple malloc API](https://github.com/apple-oss-distributions/libmalloc/blob/main/include/malloc/malloc.h#L441-L451)

A separate 2048×1536 raster-storage probe wrote all 12,582,912 B.
Physical footprint rose from 1,311,080 B to 14,172,520 B.
Marking the pixels purgeable reduced footprint to 1,589,608 B
while RSS stayed at 14,680,064 B. The first reactivation read
every original byte. Forcing an eviction reduced RSS to
2,097,152 B, and the next acquisition reported discarded data
and accepted a complete overwrite. Compile, driver and guards
exited 0. This isolates the cache's reclaimability from page
memory and frame timing.

The native scroll-raster suite passed row coverage, visible-copy,
ordinary, parallel and sanitizer checks. The new case passed
exact comparisons when an idle buffer survived, after a simulated
kernel purge, and on the first reuse after repaint. The entire
guarded suite exited 0 at 1,147,879,424 B peak RSS. After moving
old buffer release before a resize allocation, the focused native
test reran successfully at 154,583,040 B peak runtime RSS.

### Production build and live memory

Single-unit C `-prod` receipt `20261127-015229-4cf73a8c`
published `cc5f9237b`, with executable SHA-256
`914e5a1288a9e08299649cb36ef53721330906c6c2596e5215815014ba14b892`
and UUID `49DC49C3-6525-3B2D-9105-6F9C39A75232`. The sealed
shared build included unrelated working-tree edits. The build and
startup smoke guards exited 0, at 7,626,211,328 B and 26,001,408 B
peak RSS. All rows below used this exact bundle with unchanged
library, adblock and Intl resource pins.

The same-binary control set `VOX_KEEP_IDLE_SCROLL_RASTER_RESIDENT=1`.
The live URL, 1024×768 document viewport at scale two, private
profiles and caches, retained OS caches, content audit and memory
sampling matched the packaged Intl study. The seven large cached
responses matched by SHA-256 across all four launches. The table
keeps launch order. All four browsers, drivers and 3 GiB guards
exited 0.

| Mode | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | Endpoint RSS | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Resident A | 65872 | 01:57:47 | 22.16 s | 505,663,184 B | 974,819,720 B | 51 | 649,478,144 B | 884,129,792 B | 4.46→4.16 |
| Default A | 66241 | 01:58:23 | 22.14 s | 497,553,104 B | 971,640,744 B | 52 | 655,785,984 B | 872,120,320 B | 3.90→3.84 |
| Default B | 66676 | 01:58:59 | 22.14 s | 485,510,816 B | 967,659,696 B | 51 | 640,040,960 B | 858,308,608 B | 3.84→2.92 |
| Resident B | 67025 | 01:59:34 | 22.15 s | 528,961,304 B | 963,809,048 B | 51 | 675,020,800 B | 844,972,032 B | 2.92→3.16 |

Settled physical footprint fell by 8,110,080 B in the first pair
and 43,450,488 B in the reversed pair. The resident median was
517,312,244 B and the default median was 491,531,960 B. The live
variation is larger than the 12,582,912 B cache. Endpoint RSS
moved in opposite directions between pairs, consistent with the
kernel retaining reclaimable pages until it needs the space.
The final Vox median exceeded the 323,592,076 B median of the two
Brave runs earlier in this session by 167,939,884 B. The RAM target
remains open.

A separate page launch logged `VOX_IDLE_SCROLL_RASTER bytes=12582912`
after settling. PID 67555 started at 02:00:10 MSK, passed the audit
at 22.15 s, settled at 490,114,792 B and peaked at 981,275,064 B.
The endpoint RSS was 646,709,248 B. Its browser, `vmmap`, driver
and guard exited 0 at 867,418,112 B peak guard RSS. Host load
was 3.16→3.29. The memory map showed zero dirty large malloc
bytes, 283.2 MiB of dirty untagged mappings and 107.8 MiB of dirty
WebKit Malloc mappings. It categorized 112 KiB of dirty allocator
metadata and pages in the default purgeable malloc zone.

### Pixel and wheel checks

The three upstream comparisons were pixel-exact again, with all
nine PNGs byte-identical to the previous controls. The screenshot
driver and guard exited 0 at 247,988,224 B peak RSS. The native
wheel trials used the following schedule and audited the live
document before sending input. Run the resident control by appending
`--env VOX_KEEP_IDLE_SCROLL_RASTER_RESIDENT=1`.

```sh
VOX_TEST_WINDOW=1 sh tools/run_v_tool.sh run_memory_bounded \
  --limit-gib 3 --lock "$job/wheel.lock" --report "$job/wheel-guard.json" -- \
  python3 tools/measure_precise_scroll.py \
  --url https://www.dota2.com/patches/7.42a --output "$job/wheel" \
  --width 1024 --height 768 --chrome-height 112 --script-policy automatic \
  --inputs 720 --delta 16 --reverse-every 360 --input-hz 60 --target-hz 60 \
  --settle-seconds 23 --timeout 85 --require-title 'Dota Patch Notes - 7.42a' \
  --network-policy 'Direct live HTTPS, fresh private profile and cache, retained OS caches' \
  --env "VOX_CAPTURE_AUDIT_PATH=$job/audit.json" \
  --env "VOX_CAPTURE_AUDIT_CONFIG=$job/audit-config.json" \
  --env VOX_NATIVE_OBSERVATION_DELAY_MS=22000
```

The audit config selected `#dota_react_root` and all 133 images under it.
The rates count scroll changes after native layer publication over the
entire first-to-last input window. The completed-publication count also
includes frames whose scroll position stayed fixed. The leading gap
ends at the first counted scroll change and the trailing gap starts at
the last such change.

| Mode | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Resident A | 68578 | 02:01:04 | 27.80 | 35.10 / 55.64 / 124.76 ms | 339/361 | 720 / 398 | 55.37 Hz | 58.50 / 4.11 ms | 12.9854 s | 1,098,809,344 B | 4.00→3.93 |
| Default A | 69351 | 02:01:47 | 27.88 | 35.35 / 55.28 / 125.83 ms | 339/362 | 720 / 399 | 55.37 Hz | 64.30 / 12.32 ms | 12.9849 s | 1,093,435,392 B | 3.93→3.71 |
| Default B | 70142 | 02:02:27 | 28.45 | 34.66 / 55.03 / 123.64 ms | 344/368 | 720 / 405 | 55.59 Hz | 60.13 / 12.34 ms | 12.9346 s | 1,113,260,032 B | 3.57→2.97 |
| Resident B | 70611 | 02:03:08 | 28.87 | 34.12 / 53.89 / 120.00 ms | 347/371 | 720 / 409 | 55.95 Hz | 75.08 / 6.62 ms | 12.8505 s | 1,106,771,968 B | 2.89→2.36 |

All four runs passed the pre-input audit and completed all events.
Scroll positions started at 33.5 CSS pixels, exceeded 12,044 and
returned to zero. Browser, driver and guard exits were 0. The
throughput and leading-gap differences moved in opposite directions
across the pairs. In default mode, both p95 gaps were above 55 ms
and more than 93% of intervals exceeded the 60 Hz budget. This is
completed layer publication timing. The focused native fixture
separately verifies forced eviction and repaint.

### Live load observation

Two further fresh default-mode windows used the identical pinned
bundle, private profiles and caches, and 250 ms content audits. The
endpoint is the first full title, text, font and image audit after
process launch. These runs measure the current user-visible load
under the recorded conditions.

| PID | Start MSK | First complete audit | Peak guard RSS | One-minute load |
| ---: | ---: | ---: | ---: | ---: |
| 71004 | 02:03:51 | 9.64 s | 882,704,384 B | 2.36→2.53 |
| 71131 | 02:04:02 | 6.16 s | 877,084,672 B | 2.53→2.59 |

Both browsers, drivers and guards exited 0. The load audit is a
separate observation from the fixed-delay memory cohort.

## Reusing cascade keys and retiring font cache lookup storage

A 32-second main-thread arena inventory used the published
`cc5f9237b` executable, SHA-256
`914e5a1288a9e08299649cb36ef53721330906c6c2596e5215815014ba14b892`.
The probe verified executing Mach-O UUID
`49DC49C3-6525-3B2D-9105-6F9C39A75232`, the generated 80-byte
block record and the compiled `vmemory_block_new_sized` range.
An early trace filtered releases by caller range, missed the compiler's
tail calls to `free`, and dropped records. The corrected probe matched
releases by the addresses of previously observed headers. It counted
95,510 acquisitions and 95,263 releases, with zero drops, invalid
records or failed residency queries.

The 247 retained blocks held 273,498,112 resident bytes. The largest
scope accounted for 185,942,016 B across 170 blocks, and six unscoped
blocks held 67,731,456 B. Two of the larger unscoped blocks began
growing in JPEG background decoding and Fetch network-body collection.
Their residency was 16,777,216 B and 16,498,688 B respectively.
A document block opened while expanding a transient cascade lookup
key held 4,947,968 B. Another 1,048,576 B block opened while
rebuilding the font cache map on family invalidation. Growth sites
identify the first allocation in a block. Subsequent allocations can
share its space.

PID 75153 started at 02:08:47 MSK and passed the complete patch
audit at 22.36 s. It settled at 492,457,632 B and reached a
985,698,624 B sampled peak. The browser, driver, `vmmap` and
guard exited 0 at 886,046,720 B peak guard RSS. One-minute host
load was 3.12→3.28. The mapping summary showed 282.8 MiB of
dirty untagged memory and 108.4 MiB of dirty WebKit Malloc.
The corrected compiler guard exited 0 at 1,310,720 B peak RSS.
The initial compile's guarded format-type rejection exited 1.
The first trace loaded the same full page at 22.39 s and settled at
496,193,256 B. Its browser, driver and guard exited 0 with
889,159,680 B peak guard RSS. Its ownership counts were invalid.

`580cef9e9` reuses a key buffer inside each active cascade's
bookkeeping lease. The batch cache copies the key before it takes
ownership and nested work has its own buffer. Font-family invalidation
deletes matching entries in place. Family parsing and expired keys use
a short-lived scope, while unchanged entries keep their map and identity.

The three cascade tests verified equal replay, custom-property
dependencies, separate nested lookup storage, repeated use of the same
buffer and independent snapshots. The allocated-key control passed
the two applicable replay tests. The eight font cases passed with
`VOX_ARENA_NO_REUSE='font cache family invalidation'`, including
128 unrelated invalidations with no caller arena growth, followed
by case-insensitive invalidation of the affected family. Preallocation
compiler guards exited 0 at 1,790,705,664 B and 1,763,770,368 B.
The 3 GiB cascade, font and allocated-key guards exited 0 at
32,768 B, 9,797,632 B and 229,376 B peak RSS.

### Live comparison protocol

Vox used direct live HTTPS, automatic JavaScriptCore, private profiles
and cold HTTP caches, 1024×768 visible document viewports at backing
scale two, and retained OS caches. A full audit near 22 seconds checked
the title, ready document, loaded fonts, 133 images and normalized
15,620-byte patch text. Brave ran in its native window and passed the
matching CDP audit. The sampler polled aggregate task physical footprint
every 50 ms from launch. The settled value is the median of the last
three seconds in a 12-second observation after the passing audit.

The uninstrumented preceding control used the published `91f26287d`
single-unit C `-prod` build, SHA-256
`165b5ca6e2c2bb2b19f9d257cd3326daec7786e7e76eb9521c34288d8474e57b`,
UUID `21DF62B3-F5C6-3FEC-BED6-B005F6C4D8ED`. Both browsers, drivers
and guards exited 0. The two runs settled at 497,651,432 B and
491,654,840 B, a 494,653,136 B median. The three focused references
matched pixel for pixel on this control, with a 239,288,320 B peak
comparison guard RSS.

Both focused suites also passed with the C backend and `-gc none`
without preallocation. Their compile guards exited 0 at 1,731,985,408 B
and 1,728,626,688 B peak RSS. Both runtime guards exited 0 with
32,768 B sampled RSS.

### Published CSS storage change

Single-unit C `-prod` receipt `20261127-021550-6b908f79` published
`580cef9e9`, executable SHA-256
`5f26f02f83f16ac7565c87e3ca877028876eb37ab0e32cec963e9fdd3c643c85`
and Mach-O UUID `A801E652-7894-3612-AF72-8D081126BF7C`.
The shared checkout included unrelated working-tree edits. The
production and startup guards exited 0 at 7,642,611,712 B and
245,760 B sampled peak RSS. AVIF, the adblock worker and the signed
Intl resources kept their previous executable or resource pins.

The allocated-key control used the same build and set
`VOX_ALLOCATE_CASCADE_REUSE_KEYS=1`. Both modes use the in-place
font invalidation. Brave reported Chromium `158.0.8127.92`.
Its application SHA-256 was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and its active framework SHA-256 was
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.

| Mode | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load | Browser / driver and guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Previous A | 77283 | 02:12:28 | 22.16 s | 497,651,432 B | 980,898,232 B | 55 | 868,646,912 B | 2.71→3.32 | 0 / 0 |
| Previous B | 77803 | 02:13:04 | 22.12 s | 491,654,840 B | 979,865,896 B | 55 | 865,206,272 B | 3.22→2.67 | 0 / 0 |
| Brave verification | 82628 | 02:18:29 | 22.03 s | 356,950,008 B | 816,553,784 B | 56 | 1,239,433,216 B | 3.40→3.03 | 0 / 0 |
| Allocated keys A | 85669 | 02:21:08 | 22.20 s | 488,984,224 B | 977,490,264 B | 55 | 868,450,304 B | 5.26→4.89 | 0 / 0 |
| Reused keys A | 86286 | 02:21:44 | 22.13 s | 486,624,976 B | 971,460,184 B | 52 | 869,007,360 B | 5.06→4.10 | 0 / 0 |
| Brave A | 86910 | 02:22:21 | 22.02 s | 326,377,392 B | 849,059,544 B | 51 | 1,323,352,064 B | 4.25→3.06 | 0 / 0 |
| Reused keys B | 87535 | 02:22:57 | 22.14 s | 485,084,880 B | 968,019,808 B | 52 | 863,010,816 B | 3.06→2.52 | 0 / 0 |
| Allocated keys B | 87937 | 02:23:33 | 22.14 s | 490,147,512 B | 974,999,848 B | 51 | 859,602,944 B | 2.52→2.96 | 0 / 0 |
| Brave B | 88318 | 02:24:09 | 22.03 s | 328,408,888 B | 861,773,672 B | 54 | 1,397,571,584 B | 2.96→3.86 | 0 / 0 |
| Diagnostic | 88732 | 02:24:45 | 22.16 s | 487,640,736 B | 974,279,048 B | 52 | 879,362,048 B | 3.79→3.16 | 0 / 0 |

The seven Vox response bodies of at least 100 KiB matched by hash
across both builds and both allocation probes. One was a 447,030 B
JPEG at 1600×2444, which corresponds to 15,641,600 B of RGBA pixels
when decoded at its full size.

The default-mode median was 485,854,928 B, down 8,798,208 B from the
preceding bundle. In the same-binary comparison, key reuse reduced
settled footprint in both pairs by 2,359,248 B and 5,062,632 B.
The allocated-key median was 489,565,868 B. The two paired Brave
launches had a 327,393,140 B median. The separate Brave verification
launch was outside the paired median. The current Vox result still
exceeds the paired Brave result by 158,461,788 B.

### Allocation and pixel verification

The candidate diagnostic validated the published executable's UUID
and block symbol range in the running browser. It observed 96,017
block creations and 95,774 releases. The 243 remaining blocks held
269,287,424 resident bytes, including 181,829,632 B in the largest
scope. It recorded zero dropped or invalid records and zero failed
residency queries. No live block opened from the prior cascade-key
growth or computed-font-cache rebuild call sites. The JPEG paint
and Fetch network-body growth paths still appeared. The separate
browser, `vmmap`, driver and guard exited 0.

The three reference comparisons were pixel-exact. All nine output
PNG hashes matched the previous bundle, with the same reference
inputs. The comparison driver and guard exited 0 at 267,976,704 B
peak RSS.

The allocated-key diagnostic on the same executable showed the
cascade-key growth stack again. It counted 94,341 acquisitions and
94,092 releases, with zero dropped, invalid or failed residency
records. The 249 live blocks held 267,157,504 B. This total was below
the reused-key diagnostic, despite recovering the selected growth
stack. Launch 93178 started at 02:28:48 MSK, passed its full audit
at 22.14 s, settled at 485,445,280 B and peaked at 964,431,664 B.
Browser, mapping command, driver and guard exited 0 at
865,091,584 B peak guard RSS and one-minute load of 2.60→2.37.

### Native scrolling and readiness

The wheel trials used the earlier `tools/measure_precise_scroll.py`
command with 720 native events, delta 16, reversal at 360 and 23
seconds of title settling. The control adds
`--env VOX_ALLOCATE_CASCADE_REUSE_KEYS=1`. All four launches had
the complete pre-input audit. Scroll moved more than 12,000 CSS
pixels. The endpoint counts completed layer publications whose
scroll position changed over the entire first-to-last input window.

| Mode | PID | Start MSK | Publications/s | Median / p95 / max | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver and guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Allocated keys A | 89780 | 02:25:39 | 26.33 | 36.97 / 59.91 / 134.79 ms | 323/345 | 720 / 381 | 54.88 Hz | 64.06 / 4.15 ms | 13.1023 s | 1,075,003,392 B | 3.71→4.38 | 0 / 0 |
| Reused keys A | 90866 | 02:26:21 | 28.56 | 33.87 / 54.71 / 123.59 ms | 347/368 | 720 / 408 | 55.81 Hz | 69.77 / 9.11 ms | 12.8834 s | 1,106,870,272 B | 4.42→3.94 | 0 / 0 |
| Reused keys B | 91424 | 02:27:03 | 27.96 | 35.37 / 55.67 / 126.73 ms | 340/363 | 720 / 399 | 55.37 Hz | 67.03 / 8.26 ms | 12.9848 s | 1,087,373,312 B | 3.94→2.95 | 0 / 0 |
| Allocated keys B | 92195 | 02:27:44 | 28.18 | 34.68 / 55.83 / 122.12 ms | 340/364 | 720 / 403 | 55.66 Hz | 62.04 / 12.20 ms | 12.9181 s | 1,095,516,160 B | 2.95→2.55 | 0 / 0 |

Throughput moved in opposite directions across the two pairs and
host load varied. Default-mode p95 gaps were near 55 ms, and both
trials missed the 16.67 ms budget on over 93% of intervals.

Two additional default launches polled the complete live patch
audit at 250 ms. The endpoint includes browser startup and the
auditor's detection delay. Both browsers, drivers and guards
exited 0.

| Variant | PID | Start MSK | First full audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| A | 92866 | 02:28:26 | 12.39 s | 862,617,600 B | 2.55→2.62 |
| B | 93065 | 02:28:40 | 6.65 s | 900,857,856 B | 2.57→2.60 |

## Releasing temporary JavaScript UTF-8 buffers

The original arena trace also found a 1,736,704 B live block opened
by `Runtime.binding_dom_string` while converting a JavaScript value.
The document retained the UTF-8 result and allocated the engine's
maximum write buffer on the same V arena. The maximum can exceed the
actual result size by nearly three times for ASCII. The block can
contain other allocations.

`aae71b7d8` shares one UTF-8 copy routine across the generic JSC,
DOM and WebIDL readers. It copies short text from a fixed stack
buffer. Long conversions use a native temporary buffer that is
freed after the exact result is copied into the caller's storage.
The underlying JavaScript ToString calls and original exception
objects are preserved.

The four string-buffer cases checked exact output for every UTF-16
unit, lone surrogates, embedded NULs, allocation boundaries and
results read after the JavaScript context closed. Two large DOM and
WebIDL strings retained only their result text and alignment bytes
in their owning arena. The heap-buffer control passed the equivalent
checks with its larger measured owner usage. Three WebIDL runtime
cases passed, including thrown-value identity and stream callbacks.
Preallocation compiler guards exited 0 at 3,760,652,288 B and
3,016,704,000 B peak RSS. The three runtime guards exited 0 at
32,768 B, 32,768 B and 212,992 B sampled peak RSS.

An independent diagnostic intercepted the JSC UTF-8 writer on the
preceding CSS bundle. It filtered to main-thread call sites in the
verified Mach-O executable and counted capacities above 256 bytes
without reading string contents. The browser passed the complete
audit at 22.31 s. PID 96798 started at 02:32:29 MSK, settled at
488,885,968 B, peaked at 974,475,680 B and exited 0 with the driver
and guard. The guard peaked at 879,902,720 B, with host load
4.96→5.39 while the next build compiled.

There were 2,798 observed calls above the threshold, with
2,196,303 B of cumulative requested capacity and 730,801 B of
output text. The previous direct DOM conversion accounted for
21 calls, 230,259 B of requested capacity and 76,746 B of output.
The largest request was 23,671 B. The trace recorded zero
conversion failures or dropped sites. These cumulative counts
describe conversion work before the 32-second snapshot.

The four string-buffer tests also passed with the C backend and
`-gc none` without preallocation. The compile and runtime guards
exited 0 at 2,974,416,896 B and 32,768 B peak RSS.

The same-binary comparison uses `VOX_RETAIN_HEAP_JSC_STRING_BUFFER=1`
to allocate the write buffer on the V heap for all three readers.
The preceding build already used the stack for short generic
conversions, so the comparison with that build captures the larger
scratch change and the short DOM and WebIDL conversions.

### Published string-buffer change

Single-unit C `-prod` receipt `20261127-023147-d2e57230` published
`aae71b7d8`, executable SHA-256
`7d1b274d118d2dd6e4b1c33fe03c52486611ec5c5e35deb2e1fed589e35507a1`
and Mach-O UUID `E82B4177-C54C-346F-A185-692B64239F22`.
The sealed checkout included unrelated working-tree edits. Build and
startup smoke guards exited 0 at 7,650,885,632 B and 36,962,304 B
peak RSS. The Brave, native library and runtime asset pins from the
CSS comparison still matched. The memory trials repeated the same
live page protocol, with the heap-buffer control switch above.

| Mode | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load | Browser / driver and guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Previous diagnostic | 96798 | 02:32:29 | 22.31 s | 488,885,968 B | 974,475,680 B | 52 | 879,902,720 B | 4.96→5.39 | 0 / 0 |
| Heap buffers A | 1261 | 02:37:11 | 22.17 s | 486,903,504 B | 971,477,408 B | 55 | 844,693,504 B | 3.23→2.94 | 0 / 0 |
| Temporary buffers A | 1908 | 02:37:47 | 22.16 s | 493,620,968 B | 967,691,960 B | 55 | 870,744,064 B | 3.26→3.34 | 0 / 0 |
| Brave A | 3350 | 02:38:23 | 22.01 s | 330,981,368 B | 862,298,080 B | 51 | 1,218,854,912 B | 3.34→3.32 | 0 / 0 |
| Temporary buffers B | 3913 | 02:38:59 | 22.16 s | 489,361,128 B | 971,674,040 B | 53 | 860,045,312 B | 3.32→4.38 | 0 / 0 |
| Heap buffers B | 4536 | 02:39:35 | 22.15 s | 487,427,816 B | 972,738,832 B | 53 | 861,356,032 B | 4.38→4.36 | 0 / 0 |
| Brave B | 5147 | 02:40:11 | 22.03 s | 321,773,392 B | 823,992,144 B | 52 | 1,215,528,960 B | 4.49→4.82 | 0 / 0 |
| Heap buffer diagnostic | 5741 | 02:40:48 | 22.16 s | 517,230,192 B | 991,497,792 B | 51 | 896,598,016 B | 4.82→4.87 | 0 / 0 |
| Temporary buffer diagnostic | 6207 | 02:41:24 | 22.16 s | 517,558,040 B | 971,706,880 B | 53 | 887,635,968 B | 4.87→4.11 | 0 / 0 |

The heap-buffer median was 487,165,660 B. Switching to native
temporary buffers raised settled footprint by 6,717,464 B and
1,933,312 B in the two pairs, giving a 491,491,048 B default
median. The default had lower sampled startup peaks in both
pairs, with a 969,683,000 B median versus 972,108,120 B. The
paired Brave median was 326,377,380 B. The temporary-buffer mode
exceeded it by 165,113,668 B and exceeded the CSS-only median
by 5,636,120 B.

The separate probes recorded 2,777 long writes from the shared
helper's heap-buffer branch, requesting 2,182,970 B in total.
The native buffer branch recorded 2,801 long writes and
2,200,424 B of cumulative capacity. The call sites were
`copy_jsc_string_utf8+0x6c` and `+0x168` on the running,
UUID-verified executable. The corresponding C and instructions
show the latter calls follow native allocation and precede the
copy and free. Counts include repeated use of temporary storage.
Both traces reported zero dropped sites and conversion failures.

The three reference comparisons were pixel-exact and all nine
output PNGs matched the prior controls. The comparison driver
and guard exited 0 at 240,648,192 B peak RSS. The complete patch
audit passed before each matching 720-event native wheel run.

| Mode | PID | Start MSK | Publications/s | Median / p95 / max | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver and guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 7123 | 02:42:18 | 28.25 | 34.97 / 54.93 / 117.73 ms | 347/372 | 720 / 409 | 54.60 Hz | 59.28 / 4.00 ms | 13.1686 s | 1,107,378,176 B | 3.94→2.91 | 0 / 0 |
| B | 8770 | 02:43:01 | 28.05 | 34.99 / 55.42 / 122.47 ms | 344/368 | 720 / 405 | 54.81 Hz | 64.48 / 11.40 ms | 13.1185 s | 1,103,118,336 B | 2.76→3.15 | 0 / 0 |

The viewport moved through more than 12,000 CSS pixels in these
trials. Their measured publication rate and frame budget misses
were close to the earlier CSS run. Two more launches used the
250 ms full-patch load audit.

| Variant | PID | Start MSK | First full audit | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| A | 10227 | 02:43:42 | 8.27 s | 890,404,864 B | 3.15→3.64 |
| B | 10733 | 02:43:52 | 12.92 s | 902,103,040 B | 3.64→3.62 |

### Restoring the lower settled footprint

`f6d3e18a0` restored the preceding CSS-only source after both
temporary-buffer trials came out higher on settled memory.
All tracked sources at this revision matched `580cef9e9`.

Five additional font-cache sharing cases passed in the restored
source with poisoned invalidation scratch. The compile and runtime
guards exited 0 at 1,754,284,032 B and 32,768 B peak RSS. A direct
compile of the companion font refresh test lacked its fixture
helpers. The primary fixture suite compiled and hit the
`before.has_animated_properties()` assertion at
`font_input_refresh_test.v:240`, both normally and with poisoned
scratch. The earlier CSS source reproduced the same assertion before
the font invalidation step. Its compiler exited 0 and runtime
guard exited 1. All tested CSS files were restored before the
installed-bundle checks.

Receipt `20261127-024443-a33cffd2` installed the restored
single-unit C `-prod` executable with SHA-256
`b015cfbf4a97448915edabdd48e368dfb4f930b5d0959bebf81cdb752fb3d3ca`
and UUID `38A99B81-2408-30BB-9BC8-A5EE900033BE`. The compiler
and startup guards exited 0 at 7,662,436,352 B and 28,770,304 B
peak RSS. Both fresh live windows reproduced the full patch
audit, and all seven large resource bodies matched earlier runs.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load | Browser / driver and guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Restored A | 19304 | 02:50:12 | 22.17 s | 493,997,776 B | 977,588,448 B | 55 | 873,103,360 B | 3.83→3.08 | 0 / 0 |
| Restored B | 19892 | 02:50:48 | 22.14 s | 485,633,672 B | 962,400,600 B | 56 | 855,064,576 B | 2.99→3.30 | 0 / 0 |

The restored build settled at a 489,815,724 B median. The last two
Brave runs earlier in the session measured a 326,377,380 B median.
The 163,438,344 B gap leaves the RAM target open. All three reference
comparisons again passed pixel-exactly, with nine byte-identical
PNGs. The comparison driver and guard exited 0 at 269,549,568 B
peak RSS.

## Reclaimable JPEG paint pixels

The live page loads a 447,030 B JPEG at 1600×2444. Its native RGBA
paint rows occupy 15,641,600 B. The old path decoded into a native
buffer and copied the rows into the V arena retained by the image
cache.

`84576cd13` decodes eligible native-paint JPEGs directly into
purgeable macOS VM. The image cache keeps a stable pixel address and
the compressed source. The existing idle graphics timer marks the
pixels volatile after drawing stops and all Quartz providers release
their references. The next paint reuses surviving rows or decodes
the same JPEG into the same address after eviction. Eligibility is
limited to images with 4–64 MiB of RGBA rows. The cache admits up to
16 mappings and 8 MiB of compressed source per process. Other images
keep the existing decoder and allocation paths.
[Apple VM allocation flags](https://github.com/apple-oss-distributions/xnu/blob/main/osfmk/mach/vm_statistics.h#L227-L261)
[Apple purgeable states](https://github.com/apple-oss-distributions/xnu/blob/main/osfmk/mach/vm_purgable.h#L134-L151)

The guarded native fixture compared every decoded byte against the
ordinary TurboJPEG path. It verified that a cropped Quartz image
pins the rows, that the original compressed input can be released,
and that both paint access paths restore exact pixels after a forced
kernel purge. The optimized native fixture and its ASan/UBSan variant
both passed. Their compile guards peaked at 2,310,144 B and
81,543,168 B. Both 3 GiB runtime guards exited 0 at 32,768 B sampled
RSS. An initial purgeable malloc-zone prototype failed the explicit
kernel eviction test. The fixture passed with an explicitly purgeable
VM mapping. All three V JPEG tests passed with C-backend preallocation,
including ordinary RGBA output, format fallbacks and YUV planes.
Their compile and 3 GiB runtime guards exited 0 at 7,285,096,448 B
and 32,768 B peak RSS.

### Live footprint

Single-unit C `-prod` receipt `20261127-032632-ffb8b67a` sealed
`84576cd13` including other working-tree edits. It installed Vox with
SHA-256 `a46eff37f9b9d9173fe05485117619f56d9a53268585bfdaa269d89946d547b9`
and Mach-O UUID `A03E40E0-6C6D-347F-A9AD-0BEF263DA424`. Build and
startup smoke guards exited 0 at 7,635,009,536 B and 4,325,376 B peak
RSS. The executable, AVIF library, adblock helper and runtime assets
were pinned throughout. Brave reported Chromium `158.0.8127.92` and
matched the application and framework hashes in the preceding
comparison.

The resident control set `VOX_DISABLE_RECLAIMABLE_JPEG=1` on the same
binary. All launches used direct live HTTPS, fresh private profiles
and HTTP caches, retained OS caches and a visible 1024×768 document
viewport at backing scale two. The audit checked the exact patch URL
and title, the ready document with loaded fonts, 133 images, and the
normalized 15,620-byte patch text. Vox initialized its JavaScriptCore
context. The process-tree sampler started at launch and polled
physical footprint every 50 ms. The settled statistic is the median
over the final three seconds in a 12-second window after the full
audit. Peak footprint is the highest simultaneous polling sample.
The 3 GiB guard independently sampled process-tree RSS. All browser
PIDs were launched directly. The host had 18 logical CPUs with
concurrent builds and an Android emulator active in part of the cohort.

| Mode | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Resident A | 44393 | 03:31:55 | 22.22 s | 489,819,832 B | 972,804,344 B | 55 | 875,151,360 B | 5.46→5.22 | 0 / 0 / 0 |
| Reclaimable A | 45192 | 03:32:31 | 22.22 s | 474,648,296 B | 974,918,096 B | 57 | 875,888,640 B | 5.22→7.73 | 0 / 0 / 0 |
| Brave A | 46622 | 03:33:08 | 22.02 s | 385,392,512 B | 843,964,288 B | 56 | 1,237,008,384 B | 7.83→8.15 | 0 / 0 / 0 |
| Reclaimable B | 47998 | 03:33:45 | 22.24 s | 472,010,472 B | 975,507,920 B | 55 | 862,289,920 B | 8.15→7.68 | 0 / 0 / 0 |
| Resident B | 50211 | 03:34:22 | 22.22 s | 490,639,104 B | 971,985,384 B | 55 | 869,154,816 B | 7.95→13.66 | 0 / 0 / 0 |
| Brave B | 51839 | 03:35:02 | 22.02 s | 322,428,680 B | 839,999,264 B | 56 | 1,341,308,928 B | 15.85→21.64 | 0 / 0 / 0 |

Both pairs reduced settled footprint, by 15,171,536 B and
18,628,632 B. The median fell from 490,229,468 B to 473,329,384 B.
The default still exceeded Brave's 353,910,596 B median by
119,418,788 B and was above both Brave samples. Sampled startup
peaks were slightly higher in both same-binary pairs. The seven
Vox resource bodies of at least 100 KiB matched across the cohort.
The large JPEG's SHA-256 was
`5181ba806c10ed2c27395b1431785e5ce9033e9f1d70511607110b13b3506aba`.

A separate launch with `VOX_RECLAIMABLE_JPEG_DIAGNOSTICS=1`
logged `idle bytes=15641600 encoded=447030`. This confirms the
production page executed the idle transition on the expected
image. Kernel-forced restoration was checked in the native fixture.
The diagnostic in PID 54002 started at 03:35:40 MSK, passed the
full audit at 22.30 s, and settled at 467,422,928 B with a
964,907,352 B sampled peak. It used 55 settled samples and a
guard peak of 856,752,128 B. Browser, `vmmap`, driver and guard
exited 0 with one-minute host load 21.02→24.02. The mapping summary
classified 260.1 MiB of dirty untagged memory and 107.1 MiB of
dirty WebKit Malloc mappings.

### Native scrolling and pixels

The same pinned executable ran the existing native precise-wheel
driver twice in each mode. The schedule sent 720 delta-16 events
at nominal 60 Hz, reversed at event 360, and began after 23
seconds of matching-title settle time. The full patch audit ran
before input. Throughput counts scroll-changing completed native
layer publications over the entire first-to-last input interval.

| Mode | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Resident A | 56456 | 03:36:25 | 9.76 | 106.87 / 160.32 / 252.73 ms | 135/144 | 720 / 154 | 48.73 Hz | 109.13 / 216.54 ms | 14.7549 s | 1,066,598,400 B | 26.66→21.55 | 0 / 0 / 0 |
| Reclaimable A | 58999 | 03:37:12 | 7.18 | 135.80 / 200.77 / 362.01 ms | 115/115 | 720 / 119 | 44.86 Hz | 259.90 / 249.62 ms | 16.0261 s | 1,084,375,040 B | 22.14→34.31 | 0 / 0 / 0 |
| Reclaimable B | 60839 | 03:38:03 | 8.74 | 115.83 / 198.77 / 256.87 ms | 125/134 | 720 / 148 | 46.92 Hz | 216.19 / 191.40 ms | 15.3251 s | 1,066,057,728 B | 33.96→34.32 | 0 / 0 / 0 |
| Resident B | 63325 | 03:38:51 | 13.78 | 74.33 / 111.71 / 193.42 ms | 178/191 | 720 / 205 | 51.86 Hz | 91.10 / 215.97 ms | 13.8654 s | 1,068,613,632 B | 33.58→31.68 | 0 / 0 / 0 |

All four trials passed the pre-input audit and identical large
response checks. The document traveled roughly 12,000 CSS pixels
and returned within 3 pixels of the top. Both default runs had
lower publication rates and later inputs than their controls.
The host was heavily loaded throughout and even the two controls
ranged from 9.76 to 13.78 updates per second, below the previous
bundle's 27.96–28.56 in the earlier lower-load cohort. The results
leave a scrolling regression unresolved. A frame is counted after
native layer publication. Display scanout requires a separate
measurement.

A second set reversed the mode order on the same pinned executable.
It used the same input schedule, with four further passing full
audits and matching resource hashes.

| Mode | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Reclaimable A | 73419 | 03:41:20 | 11.99 | 76.55 / 133.23 / 288.71 ms | 159/169 | 720 / 188 | 51.03 Hz | 166.83 / 196.64 ms | 14.0904 s | 1,075,986,432 B | 30.83→25.58 | 0 / 0 / 0 |
| Resident A | 75933 | 03:42:06 | 9.40 | 106.03 / 169.88 / 269.49 ms | 135/142 | 720 / 147 | 47.62 Hz | 142.68 / 206.69 ms | 15.0997 s | 1,066,336,256 B | 25.58→25.78 | 0 / 0 / 0 |
| Resident B | 79004 | 03:42:54 | 13.69 | 73.19 / 115.10 / 210.20 ms | 175/189 | 720 / 211 | 52.10 Hz | 113.38 / 186.23 ms | 13.8013 s | 1,048,166,400 B | 26.04→22.09 | 0 / 0 / 0 |
| Reclaimable B | 81372 | 03:43:40 | 8.15 | 125.00 / 204.18 / 314.14 ms | 121/127 | 720 / 137 | 46.15 Hz | 199.07 / 210.33 ms | 15.5801 s | 1,048,608,768 B | 21.28→31.45 | 0 / 0 / 0 |

The first pair in the repeated set showed higher throughput in
the default mode. The second pair showed lower throughput as
host load rose from 21.28 to 31.45. The contrasting pair results
and timing variation leave the cache's effect on scrolling
inconclusive. All four default runs missed the 16.67 ms budget
on more than 93% of scroll intervals.

The CSS nesting, same-size SVG image source change, and CSS
custom-property inheritance comparisons all reported zero
differing pixels in both modes. All nine generated PNGs matched
between modes. The two drivers and guards exited 0 at 170,000,384 B
and 159,039,488 B peak RSS. A separate 800×600 fixture rendered
the same JPEG bytes as a CSS background. Both modes produced an
identical PNG with SHA-256
`179ab3a6bead21a2b5514a7ee459f8d6e5d330213a45328b65dd405778129368`.
The default fixture also logged the idle transition for the image.
Its control and default capture guards exited 0 at 128,499,712 B
and 128,761,856 B peak RSS.

### Live readiness

Two further fresh default launches requested the full audit every
250 ms. Their first passing audit measures process startup, live
page loading and detection delay.

| Launch | PID | Start MSK | First full audit | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Reclaimable A | 66275 | 03:39:38 | 9.79 s | 826,818,560 B | 31.94→32.17 | 0 / 0 / 0 |
| Reclaimable B | 67001 | 03:39:51 | 8.78 s | 808,615,936 B | 32.17→32.11 | 0 / 0 / 0 |

A guarded preflight using the prior published bundle and the same
audit passed at 6.41 s. PID 40389, its driver and guard exited 0 at
818,593,792 B peak guard RSS. This observed the previous executable
while the managed build was running. The three launches used the
same viewport and passed the seven large response hash checks.
These readiness runs have different host conditions and supply
load observations for each build.

## Reusing parsed stylesheet media queries

A fresh control used the completed single-unit C `-prod` bundle from
receipt `20261127-033224-cae00696`, SHA-256
`2dbf88c15ead1d9d6b28dec7dd9efab30490e0f22b162c75da5e66eca25d5641`
and Mach-O UUID `4812BA95-94E7-3E1E-A2F7-A6AC0C57E82D`. PID 93123
started at 03:47:31 MSK and passed the full patch audit at 22.25 s.
It settled at 468,618,984 B from 55 samples and peaked at
964,743,584 B. The browser, driver, `vmmap`, `footprint` and
3 GiB guard exited 0. Peak guard RSS was 857,128,960 B with one-minute
load 15.96→15.02 on 18 CPUs. `vmmap` classified 262.3 MiB of dirty
anonymous mappings, 107.3 MiB of dirty WebKit Malloc and 34.6 MiB
of dirty graphics accelerator memory.

A separate 30-second allocator trace matched the same loaded UUID,
the compiled 80-byte block header and the `vmemory_block_new_sized`
range. It observed 93,499 main-thread block acquisitions, 93,261
releases and 238 live blocks with zero drops, invalid records or
failed residency queries. Their resident pages totaled 244,269,056 B.
The largest retained scope held 176,177,152 B, and the thread base
held 48,922,624 B. Three blocks totaling 3,145,728 B first grew while
`MediaList.set_media_text` converted `@media` rules. These blocks
can also contain allocations from other paths. PID 97917 started at
03:49:18 MSK, passed the audit at 22.46 s, settled at 458,641,104 B
and peaked at 957,436,368 B. All diagnostic exits were 0. The launch
and probe compile guards peaked at 878,886,912 B and 15,630,336 B.
One-minute load was 14.00→18.85.

`99a3762a7` reuses read-only parse graphs for exactly equal media
query text within a stylesheet conversion. Each rule has independent
CSSOM entries, mutable evaluation state and child rules. The memo is
bounded to 128 distinct inputs of up to 1,024 B each. New inputs
outside that budget use ordinary parsing. Transient source
serialization retires after lookup. A single query serialization
supplies both stored text fields. Single-rule parsing keeps its
existing path.

The instrumented parser fixture read the captured 1,648,921 B
stylesheet with SHA-256
`f86324bf8ffa19d8af396df2ac7bee29796aff93ccd50deee4fda952ebd79545`.
All runs produced 11,363 top-level rules and 802 media lists, with
the same serialized-query digest
`799c8a0c67a0eb06934bb58d6622a71b55d91804a7b5d7c8784b7352dad095be`.
The default reused 755 parses across 47 distinct texts. The control
set `VOX_DISABLE_STYLESHEET_MEDIA_QUERY_REUSE=1` on the same binary.

| Fixture in launch order | Arena cursor growth | Measured conversion |
| --- | ---: | ---: |
| Control A | 42,580,409 B | 280.49 ms |
| Shared A | 36,301,915 B | 243.25 ms |
| Shared B | 36,301,915 B | 285.92 ms |
| Control B | 42,580,459 B | 272.27 ms |

Cursor growth fell by 6.28 MB. Conversion durations varied in
opposite directions between pairs. The fixture and focused
preallocation test compiler guards exited 0 at 2,237,415,424 B
and 2,227,863,552 B peak RSS. The focused tests checked nested
queries, per-rule match state after resizing, CSSOM replacement
and serialization of empty, compound and unknown conditions.
They passed normally, with poisoned input and serialization
workspaces, and with reuse disabled. All four fixture runs and
both separate poisoned fixture runs exited 0 under the 3 GiB guard.

The new tests, media evaluation memo tests and media parse-retention
tests also passed with `-gc none` and preallocation disabled. Their
compiler guards sampled peaks of 2,189,377,536 B, 2,190,262,272 B
and 2,193,424,384 B. All three runtime guards exited 0 at 32,768 B
sampled peak RSS.

### Separate baseline scroll diagnostic

The preceding bundle passed the complete patch audit and handled
360 delta-16 native wheel inputs with reversal at 180. The guarded
driver used `--sample-stalls-ms 12`. PID 30532 began at 04:02:43
MSK. The probe recorded 986 validated samples inside 110 slow
display callbacks with zero dropped samples or snapshot failures.
CSS filters appeared in 372 stacks, shadows in 288, rounded
geometry in 252 and Metal waits or flushes in 225. These categories
can overlap. Background-image paths appeared in 27 stacks.

The diagnostic recorded 167 completed publications, 20.23 changes/s
over 6.7224 s, and 53.40 Hz actual input delivery. Scroll-changing
intervals had a 45.70 ms median, 87.34 ms p95 and 158.75 ms maximum.
114 of 136 intervals exceeded the 16.67 ms budget. The browser,
driver and guard exited 0 with 1,116,340,224 B peak guard RSS and
host load 8.02→8.98. Instrumentation and the shorter scroll schedule
make this a stall profile.

### Published build and settled memory

Single-unit C `-prod` receipt `20261127-040100-adb89feb` sealed
`1eddb9460` with the query reuse change and other shared changes.
Vox SHA-256 was
`feed0b5652ee1ea1d5e330a51a8a182e1430368eb2218520f0b3d448c716797d`
and Mach-O UUID was `8C5850E0-CC8B-33D8-B1F0-3F702E696889`.
Build and smoke guards exited 0 at 7,676,821,504 B and
52,166,656 B peak RSS. An earlier shared build's CSP startup smoke
exited 139. Another build was rejected when shared inputs changed
before C preprocessing. The original comparison controller expired
while the successful bundle was linking and ran no browser trials.
Its replacement pinned the published build and the installed Brave
application, its native helpers, and Vox's runtime libraries
and assets.

The ordinary runs alternated the same-binary disable switch and
default query sharing. Brave reported Chromium `158.0.8127.92`.
Fresh processes used private profiles and HTTP caches, direct HTTPS
and retained OS caches. Both browsers used real 1024×768 visible
viewports at backing scale two. The 22-second audit checked 133 images,
loaded fonts and the full normalized patch text with 15,620 bytes.
Vox used automatic JavaScriptCore. Physical footprint was polled
every 50 ms from launch, with final-three-second medians from the
12-second window following the audit. The 3 GiB process-tree RSS
guard ran separately. All successful Vox trials retained the same
seven response bodies of at least 100 KiB.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate A | 82257 | 04:14:06 | Failed | — | — | — | 812,875,776 B | 23.88→21.24 | 0 / 1 / 1 |
| Shared A | 87656 | 04:15:14 | 22.34 s | 432,377,552 B | 915,755,472 B | 56 | 843,251,712 B | 20.98→19.75 | 0 / 0 / 0 |
| Brave A | 90300 | 04:15:53 | 22.02 s | 328,212,472 B | 855,154,656 B | 56 | 1,261,486,080 B | 22.66→21.97 | 0 / 0 / 0 |
| Shared B | 92191 | 04:16:31 | 22.33 s | 432,328,448 B | 914,412,032 B | 57 | 847,069,184 B | 21.98→25.04 | 0 / 0 / 0 |
| Separate B | 94605 | 04:17:09 | 22.29 s | 439,455,464 B | 918,442,448 B | 56 | 854,900,736 B | 25.52→26.27 | 0 / 0 / 0 |
| Brave B | 96760 | 04:17:48 | 22.02 s | 320,364,416 B | 819,470,112 B | 56 | 1,247,264,768 B | 25.21→21.50 | 0 / 0 / 0 |

The first control recorded an SSL connection timeout for
`aos.js` during navigation. Its audit was interactive and showed
an empty patch root. The driver stopped at 65 seconds, so the first
pair supplies no complete paired result. The second pair showed
a 7,127,016 B reduction in settled footprint. The two audited
default runs had a 432,353,000 B median, 108,064,556 B above the
324,288,444 B Brave median. The preceding bundle's 468,618,984 B
result used other shared source inputs.

A separate launch logged `VOX_CSS_MEDIA_QUERIES distinct=47 reused=755`
for the live 1,648,921 B stylesheet. PID 98584 started at 04:18:27 MSK,
passed the audit at 22.30 s, settled at 472,715,032 B over 55 samples
and peaked at 928,387,224 B. Browser, driver, map samplers and guard
exited 0. The guard peak was 857,620,480 B and host load was 22.98→30.69.

### Native scrolling and full-load readiness

Four guarded runs drove 720 delta-16 precise native wheel events,
nominally at 60 Hz with a reversal at event 360. Input started
after 23 seconds of matching-title settle time. Each launch passed
the full pre-input audit and all seven large-body hash checks.
The endpoint is completed native layer installation. Throughput
counts changes across the full first-to-last input interval.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate A | 2871 | 04:19:07 | 12.51 | 82.13 / 124.50 / 207.05 ms | 164/178 | 720 / 201 | 50.55 Hz | 106.31 / 194.66 ms | 14.2243 s | 1,064,026,112 B | 30.69→24.40 | 0 / 0 / 0 |
| Shared A | 6778 | 04:19:53 | 11.58 | 91.90 / 125.97 / 227.57 ms | 156/166 | 720 / 183 | 50.15 Hz | 121.00 / 206.36 ms | 14.3365 s | 1,065,828,352 B | 23.89→39.17 | 0 / 0 / 0 |
| Shared B | 12534 | 04:20:41 | 12.51 | 81.01 / 116.86 / 205.44 ms | 163/175 | 720 / 192 | 51.41 Hz | 106.16 / 216.79 ms | 13.9845 s | 1,045,463,040 B | 39.95→38.55 | 0 / 0 / 0 |
| Separate B | 15862 | 04:21:26 | 13.26 | 77.64 / 113.07 / 207.29 ms | 172/187 | 720 / 207 | 50.98 Hz | 105.03 / 207.60 ms | 14.1043 s | 1,066,582,016 B | 36.90→27.04 | 0 / 0 / 0 |

All four trials moved roughly 12,000 CSS pixels and returned within
2.5 pixels of the top. Default throughput was lower in both pairs.
One-minute host load changed substantially during the comparisons
and peaked near 40 on 18 logical CPUs. Most intervals in both modes
missed 16.67 ms. The timing remains inconclusive for the cache's
scrolling effect.

Two additional default processes polled the complete patch audit
every 250 ms. The endpoint includes process startup, live transfer,
and audit detection delay.

| PID | Start MSK | First full audit | Peak guard RSS | One-minute load | Browser / driver / guard |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 19886 | 04:22:10 | 13.82 s | 773,423,104 B | 27.92→26.68 | 0 / 0 / 0 |
| 22189 | 04:22:27 | 13.42 s | 766,328,832 B | 26.68→26.95 | 0 / 0 / 0 |

The CSS nesting, SVG image source replacement and custom-property
inheritance reference comparisons were pixel-exact in both modes.
All nine PNGs matched across modes with the same reference inputs.
Drivers and guards exited 0 at 182,681,600 B and 155,385,856 B
peak RSS. The original live test controller returned 1 to retain
the failed first control.

A further alternating pair used the same pinned bundle and live
protocol. Both launches passed the full patch audit and large-body
hash checks.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate extra | 27593 | 04:23:29 | 22.29 s | 443,174,704 B | 904,843,320 B | 53 | 826,802,176 B | 22.45→22.30 | 0 / 0 / 0 |
| Shared extra | 31104 | 04:24:07 | 22.33 s | 439,127,808 B | 907,939,728 B | 53 | 808,386,560 B | 22.30→23.51 | 0 / 0 / 0 |

The extra pair showed a 4,046,896 B reduction. The three audited
default launches had a 432,377,552 B median, which exceeded both
Brave launches and their median by 108,089,108 B. The published
Vox build still exceeds Brave's settled footprint on the patch.

## Removing empty pull work from Fetch byte streams

`74dccda24` leaves pending readers on native Fetch bodies until
the transport delivers bytes, closes the body, or errors it.
The previous empty pull callback made the byte-stream controller
allocate a resolved Promise and a reaction Promise even though
the networking task pushes the data independently. Cancellation
still aborts the transfer. The same executable supplies the previous
behavior with `VOX_KEEP_NETWORK_NO_OP_PULL=1`.

The 27 focused Fetch handover and runtime cases passed in both
modes with C-backend preallocation. The handover suite also passed
both modes with `-gc none` and preallocation disabled. The new
case checks pending reads, queued Promise job counts, exact byte
delivery and EOF. Seven native transport cases passed in both
modes with `VOX_DISABLE_CURL_PIPEWAIT=1`. With ordinary pipe
waiting the local burst case observed peak concurrency 1 in both
modes and failed its `peak > 1` assertion. The two failing guards
returned 1 at 86,261,760 B and 82,296,832 B peak RSS. The successful
transport runs returned 0 at 81,264,640 B and 81,494,016 B.
All compilation guards returned 0, peaking at 1,314,062,336 B
for preallocated handover, 1,325,056,000 B for runtime,
1,271,808,000 B for the handover fallback and 3,229,286,400 B
for native transport.

A separate fixture delivered 2,048 ordered 64-byte reads and
verified EOF. The preallocation cursor grew by 21,740,049 B with
the old callback and 16,166,769 B with native push, a reduction
of 5,573,280 B. Its compiler and runtime guards exited 0.
Cursor growth measures fixture allocations within the arena.

### Live protocol and preceding bundle

Fresh processes used private profiles and HTTP caches, direct
HTTPS, retained OS caches, and real 1024×768 document viewports at
backing scale two. A full audit required the exact patch title,
complete and visible document, loaded fonts and all 133 patch images.
Vox also reported an initialized native JavaScriptCore context.
Replacing each of 39 UUIDs in the 15,620-byte React-root text with
`00000000-0000-0000-0000-000000000000` gave SHA-256
`5b790567359f9f742315cdd21fbc04d0664b98200d334edf4ccc86bab0023685`.
This explicit normalization was used for both browsers. The
baseline wheel driver initially used the earlier report's digest
with this replacement and rejected both audits. Checking the
retained audits with the documented replacement recovered both
runs. Their seven large response bodies also matched the other
Vox launches.

The preceding bundle was single-unit C `-prod` receipt
`20261127-042138-5b0c97d7` with SHA-256
`84d7ddd873b1239f544143b9ea778d05eab5be96f43aa2b72d9c6ca1c83735bf`
and UUID `5F1CFF87-EA83-385E-93B6-E437F9E790B3`. Its fresh
live process (47054, 04:35:07 MSK) reached the 22-second audit at
22.16 s. Settled footprint was 464,359,144 B over 52 samples,
with a 914,067,248 B peak. Its guard sampled 759,726,080 B
peak RSS at load 4.31→4.75. A second launch (48025, 04:35:42)
polled the audit every 250 ms and first passed at 12.39 s.
Its guard peaked at 790,052,864 B at load 4.75→4.72.
Both browsers, drivers and guards exited 0.

The Brave preflight (48579, 04:36:20) passed the audit at
22.01 s and settled at 329,850,776 B over 53 samples.
It reached 842,981,200 B sampled physical footprint and
1,055,719,424 B guard RSS at host load 4.46→4.22.
Browser, driver and guard exited 0.

### Published trial and footprint

Single-unit C `-prod` receipt `20261127-043507-544d2e93`
verified `5cbc399fc` with the Fetch trial. Its SHA-256 was
`9454ec3489dbc6d050a9fae7e3ccd4bf279d94d9967f9551c4f720b9043f729a`
and its UUID was `A738C2CE-6894-3517-8B21-E4E9C913693A`.
Build and startup smoke guards exited 0 at 7,648,428,032 B and
32,768 B sampled peak RSS. The Vox native libraries and runtime
assets kept the preceding checksums. Brave 158.1.100.59 reported
Chromium 158.0.8127.92. Its launch executable and active framework
hashes remained
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.

The comparison polled process-tree physical footprint every 50 ms
from launch. The settled estimate is the median of the final three
seconds in the 12 seconds after the full audit. The sampled peak
uses the same browser-process scope through that endpoint.
Independent 3 GiB RSS guards also observed the driver and sampled
resident pages separately. The host had 18 logical CPUs.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Settled samples | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Old callback A | 52700 | 04:40:25 | 22.17 s | 461,016,856 B | 905,531,160 B | 52 | 772,784,128 B | 4.74→5.13 | 0 / 0 / 0 |
| Native push A | 53086 | 04:41:01 | 22.13 s | 463,474,480 B | 912,609,072 B | 53 | 787,152,896 B | 5.13→4.11 | 0 / 0 / 0 |
| Brave A | 53412 | 04:41:36 | 22.01 s | 333,045,872 B | 850,010,176 B | 52 | 894,009,344 B | 4.11→3.66 | 0 / 0 / 0 |
| Native push B | 53787 | 04:42:12 | 22.13 s | 468,864,768 B | 909,725,392 B | 56 | 786,956,288 B | 3.66→3.72 | 0 / 0 / 0 |
| Old callback B | 54159 | 04:42:47 | 22.13 s | 466,013,952 B | 917,933,824 B | 56 | 771,145,728 B | 3.72→4.11 | 0 / 0 / 0 |
| Brave B | 54509 | 04:43:23 | 22.01 s | 345,235,472 B | 827,842,504 B | 56 | 919,814,144 B | 4.11→7.50 | 0 / 0 / 0 |
| Old callback C | 63023 | 04:49:32 | Failed | — | — | — | 230,686,720 B | 5.61→5.27 | 0 / 1 / 1 |
| Native push C | 64694 | 04:50:39 | 22.13 s | 488,427,264 B | 956,600,760 B | 54 | 850,722,816 B | 5.27→6.32 | 0 / 0 / 0 |
| Native push D | 65392 | 04:51:14 | 22.14 s | 460,656,384 B | 909,594,368 B | 52 | 767,557,632 B | 6.32→6.04 | 0 / 0 / 0 |
| Old callback D | 66145 | 04:51:50 | 22.16 s | 465,538,840 B | 920,457,104 B | 52 | 762,462,208 B | 6.28→6.23 | 0 / 0 / 0 |

Old callback C reached a navigation-error document and supplied no
complete pair. Its title and empty patch selection were retained.
The other seven Vox trials passed the audit and agreed on the
seven large resource hashes. Native push used 2,457,624 B and
2,850,816 B more in pairs A and B and used 4,882,456 B less in D.
The initial two ordinary native-push runs had a 466,169,624 B
median, 127,028,952 B above the two Brave runs. The paired results
gave mixed settled measurements.

A separate accepted diagnostic selected native push in nine
receiver constructions and logged nine completed native Fetch
transfers. PID 55165 started at 04:43:58 MSK, passed the audit at
22.14 s, and settled at 452,857,576 B over 55 samples. Its sampled
peak was 912,363,360 B. Browser, mapping sampler, driver and guard
exited 0 at 790,855,680 B peak guard RSS and load 7.50→6.85.
The mapping summary reported 264.5 MiB of dirty untagged pages,
109.0 MiB of dirty WebKit Malloc and 36.7 MiB of dirty graphics
accelerator pages.

### Scrolling and full-load readiness

Ordinary wheel tests used the pinned native input tool with 720
delta-16 events and a reversal at 360, a nominal 60 Hz input rate,
and 23 seconds of settle time after the matching title. The
pre-input audit passed and the document moved through roughly
12,000 CSS pixels. Rates use the full first-to-last input interval
and count scroll-changing native layer publications. Physical display scanout remains
unmeasured.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual delivery | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Preceding A | 45462 | 04:33:42 | 24.69 | 41.09 / 61.05 / 130.18 ms | 310/330 | 720 / 368 | 53.79 Hz | 65.30 / 7.90 ms | 13.3676 s | 1,073,725,440 B | 4.29→4.32 | 0 / 0 / 0 |
| Preceding B | 46412 | 04:34:25 | 25.54 | 39.94 / 58.71 / 129.43 ms | 313/335 | 720 / 371 | 54.82 Hz | 61.10 / 7.96 ms | 13.1168 s | 1,072,857,088 B | 4.37→4.31 | 0 / 0 / 0 |
| Old callback A | 55841 | 04:44:35 | 24.18 | 41.36 / 63.18 / 131.06 ms | 296/316 | 720 / 353 | 55.02 Hz | 60.84 / 11.39 ms | 13.0671 s | 1,100,103,680 B | 7.83→7.76 | 0 / 0 / 0 |
| Native push A | 56859 | 04:45:16 | 24.72 | 40.75 / 59.88 / 135.21 ms | 299/323 | 720 / 357 | 55.03 Hz | 62.81 / 10.78 ms | 13.0666 s | 1,083,277,312 B | 7.62→7.64 | 0 / 0 / 0 |
| Native push B | 57590 | 04:45:57 | 24.89 | 40.70 / 60.25 / 127.80 ms | 301/324 | 720 / 361 | 55.24 Hz | 64.22 / 7.14 ms | 13.0166 s | 1,082,097,664 B | 7.64→7.37 | 0 / 0 / 0 |
| Old callback B | 58331 | 04:46:40 | 24.09 | 41.80 / 62.67 / 129.30 ms | 296/318 | 720 / 354 | 54.47 Hz | 76.57 / 11.94 ms | 13.2004 s | 1,084,391,424 B | 6.94→5.77 | 0 / 0 / 0 |

More than 92% of the scroll-changing intervals exceeded 16.67 ms
in each ordinary run. The Fetch selection trace verified its
path during loading. These wheel trials leave smooth scrolling
unresolved.

The separate 360-input stall diagnostic reached a matching title
with only five patch images. PID 62187 started at 04:48:52 MSK.
Its inputs left scroll position stationary. The browser exited
0 and its driver and guard exited 1 at 545,636,352 B peak RSS.
The three sample stacks
provide no representative scrolling profile.

Four separate processes polled for the first passing full audit
every 250 ms. All had matching large resources.

| Launch | PID | Start MSK | First full audit | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Old callback A | 58882 | 04:47:21 | 12.62 s | 794,198,016 B | 5.77→5.66 | 0 / 0 / 0 |
| Native push A | 59158 | 04:47:35 | 12.65 s | 809,336,832 B | 5.52→5.44 | 0 / 0 / 0 |
| Native push B | 59952 | 04:47:49 | 12.39 s | 825,606,144 B | 5.44→6.58 | 0 / 0 / 0 |
| Old callback B | 60580 | 04:48:03 | 12.38 s | 777,355,264 B | 6.58→6.08 | 0 / 0 / 0 |

The CSS nesting, SVG image source replacement and custom-property
inheritance reference comparisons were pixel-exact in both
modes. All nine PNGs matched byte for byte. Drivers and guards
exited 0 at 161,693,696 B and 160,481,280 B peak RSS.

The same-binary trials gave no consistent live RAM reduction.
`aadda240c` restored the two Fetch files to their exact preceding
contents. The restored preallocation handover tests passed at
1,292,353,536 B peak compile RSS and 32,768 B sampled runtime RSS.
A first compile overlapped edits to the LibJS regex module and
failed with a missing workspace method. Its compile guard exited 1
at 495,173,632 B. The retry compiled the restored Fetch files after
the shared module's references agreed again.

## Recovering an initial TLS timeout

An earlier live load stalled on the TLS connection for `aos.js`.
The retry already used for a timed-out HTTP/2 response requires
a negotiated request protocol. That path could leave the patch
empty when the first HTTPS handshake timed out.

`6a2fdc9f9` extends the bounded retry for direct resource GETs.
When the TCP connection completed and TLS timed out before the
outbound HTTP request, Vox opens a second connection with HTTP/1.1.
The request still uses the original certificate policy and
cancellation scope. The fixture accepts the first TCP connection
without answering its TLS handshake and forwards the second to
the trusted HTTP/2-capable origin. It checks exactly two accepted
connections and one HTTP/1.1 request with intact Cookie and
response bytes. [libcurl connection timing](https://curl.se/libcurl/c/CURLINFO_CONNECT_TIME_T.html)
and [TLS timing](https://curl.se/libcurl/c/CURLINFO_APPCONNECT_TIME_T.html).

All six preallocated cancellable HTTPS and transport tests passed.
This includes the previous HTTP/2 timeout, progress, trust,
proxy, redirect and cancellation cases. Compiler guards exited 0 at
2,159,575,040 B and 1,424,277,504 B. Runtime guards exited 0 at
80,084,992 B and 17,514,496 B.

Single-unit C `-prod` receipt `20261127-044931-af26ee6b`
published `6a2fdc9f9` before the Fetch restoration. SHA-256 was
`f3bcf00718db2fad5420e12d46a0222608542c7720ca4a59d4cd16a522c296b3`
and Mach-O UUID was `17E4FFB0-E84D-3546-ABFD-2CEF7568ED7A`.
Build and smoke guards exited 0 at 7,642,202,112 B and
41,959,424 B peak RSS. An independent normal browser launch,
PID 70061, navigated through a local TLS gate to a trusted HTML
fixture. Complete document audit took 10.23 seconds from launch.
The gate associated the navigation's single HTTP/1.1 GET with the
second connection. Browser, driver and guard exited 0 at
275,415,040 B peak guard RSS. The two test servers were terminated
after the check. The first driver had counted the later favicon
connection as part of navigation and exited 1. That run still
recorded the complete HTML audit at 10.22 seconds and one
HTTP/1.1 GET for the document. Its guard peaked at 258,048,000 B.

While the restored bundle was rebuilding, the pinned TLS build
used `VOX_KEEP_NETWORK_NO_OP_PULL=1` to exercise the previous
Fetch behavior in live navigation. The document, runtime, fonts,
133 images and all seven large resource hashes passed again.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Memory A | 73448 | 04:58:25 | 22.13 s | 459,886,360 B | 909,348,632 B | 771,997,696 B | 7.36→6.10 | 0 / 0 / 0 |
| Readiness A | 74574 | 04:59:01 | 12.16 s | — | — | 794,689,536 B | 5.93→5.88 | 0 / 0 / 0 |
| Memory B | 74913 | 04:59:14 | 22.15 s | 454,545,176 B | 910,036,856 B | 759,660,544 B | 5.88→10.21 | 0 / 0 / 0 |
| Readiness B | 76085 | 04:59:51 | 13.98 s | — | — | 786,350,080 B | 10.52→10.26 | 0 / 0 / 0 |

The 457,215,768 B Vox median exceeded the earlier 339,140,672 B
Brave median. The live readiness samples include normal transfer
variation. Only the loopback fixture deliberately exercised the
TLS recovery path.

The first managed restoration attempt,
`20261127-045520-6e040463`, detected changed shared checkout
inputs before C preprocessing. It exited 1 at 7,671,185,408 B
peak build guard RSS. The worker kept the preceding bundle
available and automatically retried.
Two automatic retries, `20261127-045811-c9f3c744` and
`20261127-050056-dc6d61ee`, hit the same shared-source check before
C preprocessing. Both exited 1 at 7,665,614,848 B and
7,676,739,584 B peak build guard RSS. The published TLS build
remained available. The build containing the Fetch restoration
awaits a completed pass through the shared worker.

### Wheel input on the published TLS build

The wheel runs selected the previous Fetch behavior with the same
switch. The first ordinary launch reached a navigation-error
document before the test could start native input. The next
ordinary launch and the longer run matched the full patch audit
and all hashes for the seven large resource bodies.

PID 77746 timed out at 85 seconds. Browser, driver and
guard exited −9, 1 and 1 at 295,174,144 B peak guard RSS.
One-minute host load was 7.56→6.69.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual delivery | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Ordinary B | 81609 | 05:02:29 | 18.22 | 57.24 / 85.97 / 164.48 ms | 224/243 | 720 / 275 | 53.90 Hz | 68.22 / 0.23 ms | 13.3389 s | 1,065,648,128 B | 6.69→8.49 | 0 / 0 / 0 |
| Long | 83658 | 05:03:11 | 15.34 | 50.53 / 82.81 / 2205.23 ms | 554/594 | 2160 / 1661 | 55.74 Hz | 69.16 / 2143.97 ms | 38.7333 s | 1,117,519,872 B | 8.45→8.56 | 0 / 0 / 0 |

The long run reversed every 540 events. It hit both scroll
boundaries and returned to the top. Its full input window includes
time spent at the boundaries. An independent observer took 1,192
process-tree physical-footprint samples every 50 ms from process
discovery. Peak sampled footprint was 1,181,831,248 B, 49.67
seconds after discovery. Its last live sample was at 66.71 seconds.
The observer and its 3 GiB guard exited 0. This run supplies a
fresh single-tab check against the reported 5 GB case. The ordinary
input run still missed most 16.67 ms frame deadlines.

## Reusing scalar geometry from a previous layout pass

The shared worker published the Fetch restoration in single-unit
C `-prod` receipt `20261127-050359-4b25b157`. Fresh direct HTTPS
launches used empty private profiles and HTTP caches, retained OS
caches and a 1024×768 document viewport at backing scale two.
Audits required the full normalized 15,620-byte patch text, 133
loaded images, loaded fonts and an active JavaScriptCore context.
The two ordinary restored launches and two native wheel launches
passed the complete audit. A separate 250 ms readiness poll
first passed at 12.90 seconds.

A separate main-thread allocator trace verified the executing
Mach-O UUID, the compiled 80-byte block header and the
`vmemory_block_new_sized` caller range. At about 30 seconds it
held 260 live blocks after 107,496 acquisitions and 107,236
retires, with zero dropped records, invalid headers or failed
page queries. The matched payload pages had 265,338,880 B dirty,
of which 7,094,272 B were on complete pages past allocation
cursors. The main document scope held 196,509,696 B dirty and
966,656 B of those pages were past the cursors. The browser's
mapping summary reported 275.2 MiB dirty untagged memory,
108.5 MiB dirty WebKit Malloc and 36.7 MiB dirty graphics memory.

Several 1.76 MB blocks in the document scope first grew in
`UsedValuesRareData.clone` during flex measurement replay.
Other strong growth sites included compact DOM queries, source
sizes parsing, and resolved-height dependencies. A block can
contain allocations from multiple paths.

`3099d8499` shares an equal scalar rare record when a
measurement is published for the same box and the previous
pass's record lives in the document arena. Both record holders
detach before writing rare geometry. SVG and grid copies keep
their existing ownership. `VOX_COPY_SCALAR_MEASUREMENT_GEOMETRY=1`
supplies the existing copy path in the same executable.

The focused flex/grid measurement, retained restore and rare
record suites passed with C-backend preallocation in both modes
and with reusable measurement and geometry arenas protected
after retirement. The new fixture releases the measurement
cache, verifies equality and identity for the restored scalar
record, and mutates both record holders independently. It also
passed without preallocation. The four successful compiler
guards peaked at 3,703,635,968 B, 3,658,776,576 B,
3,634,921,472 B and 3,601,891,328 B. The earlier focused
compiles caught a test identifier and unwrapped optional baseline
values. A further compile overlapped incomplete shared LibJS
changes. All three guards exited 1 before their reruns passed.

The restored executable SHA-256 was
`f90195a1b4e50a73c6db3111aa3c2d05d8fbec1dad0800acd5ff4516c9e19e74`
and its UUID was `F968BA8E-5F58-3C24-A884-295C2F67281A`. Its
build and smoke guards exited 0 at 7,675,101,184 B and
99,631,104 B. The preceding launch used the TLS build and
`VOX_KEEP_NETWORK_NO_OP_PULL=1`.

### Published candidate and live RAM

Single-unit C `-prod` receipt `20261127-051811-2f741e7c` verified
`a53f3bdc8` with the layout change. The executable SHA-256 was
`7223095eb0de76f894ccf331aff1454cb9df87f53cc659e4198f7ed265419ba3`
and its UUID was `4856B565-8708-31C0-9088-8387D8330FCA`. Build
and smoke guards exited 0 at 7,651,508,224 B and 28,655,616 B.
The candidate contains the independent Metal uniform-buffer
change from `302e9c3e0`. Each copy/share pair used the same
candidate with only the layout switch changed.

Process-tree physical footprint was polled every 50 ms
from launch in both engines. Settled values are medians in the
last three seconds of a 12-second window after the 22-second
full-patch observation. Brave 158.1.100.59 used a native
1024×768 viewport at scale two and Chromium 158.0.8127.92.
The executable and active framework identities were checked
alongside the Vox executable, libraries and runtime assets.

All successful Vox memory launches had the same seven response
bodies of at least 100 KiB. The native libraries and packaged
assets matched the preceding Vox build. The copy and sharing
trials also used identical page contents and script policy.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Samples | Peak guard RSS | One-minute load | Browser | Driver | Guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Prior Fetch control | 91121 | 05:08:42 | 22.14 s | 468,520,728 B | 921,931,520 B | 55 | 822,673,408 B | 5.25→5.50 | 0 | 0 | 0 |
| Restored A | 93971 | 05:14:10 | 22.14 s | 470,945,584 B | 924,618,544 B | 53 | 811,679,744 B | 6.51→5.94 | 0 | 0 | 0 |
| Restored B | 95835 | 05:14:45 | 22.14 s | 464,867,120 B | 905,957,312 B | 53 | 819,560,448 B | 5.94→5.24 | 0 | 0 | 0 |
| Allocator trace | 92934 | 05:10:13 | 22.28 s | 471,043,744 B | 912,281,392 B | 55 | 852,115,456 B | 5.05→5.49 | 0 | 0 | 0 |
| Brave preflight | 5297 | 05:19:42 | 22.01 s | 346,611,848 B | 838,738,080 B | 53 | 968,278,016 B | 5.74→7.00 | 0 | 0 | 0 |
| Copy A | 10646 | 05:23:56 | 22.21 s | 431,378,176 B | 883,101,536 B | 56 | 759,824,384 B | 7.06→7.22 | 0 | 0 | 0 |
| Share A | 11588 | 05:24:32 | 22.17 s | 420,269,824 B | 879,644,464 B | 56 | 760,348,672 B | 7.29→7.88 | 0 | 0 | 0 |
| Brave A | 12919 | 05:25:08 | 22.01 s | 329,408,576 B | 845,848,592 B | 56 | 915,734,528 B | 7.81→7.40 | 0 | 0 | 0 |
| Share B | 14013 | 05:25:43 | 22.15 s | 416,534,200 B | 874,778,320 B | 56 | 746,405,888 B | 7.52→7.26 | 0 | 0 | 0 |
| Copy B | 14831 | 05:26:20 | 22.23 s | 426,004,176 B | 875,859,760 B | 56 | 757,661,696 B | 7.26→12.13 | 0 | 0 | 0 |
| Brave B | 16157 | 05:26:57 | 22.01 s | 323,936,440 B | 809,623,640 B | 56 | 894,009,344 B | 12.13→16.89 | 0 | 0 | 0 |
| Sharing trace | 17574 | 05:27:33 | 22.22 s | 406,933,200 B | 871,550,768 B | 57 | 762,937,344 B | 16.34→12.52 | 0 | 0 | 0 |

Sharing reduced settled footprint by 11,108,352 B in pair A
and 9,469,976 B in pair B. The control median was 428,691,176 B.
The default median was 418,402,012 B, which was 91,729,504 B
above the Brave median of 326,672,508 B. The default also
had a lower observed startup peak in both pairs. The restored
build's 467,906,352 B median used different source inputs.

A separate launch logged 5,958 reused 336-byte records and
passed the full patch audit. These hits avoided 2,001,888 B
of eager record-copy requests before later mutations. Arena
block reuse affects the resulting physical footprint.

### Native wheel input and first full audit

Ordinary input trials delivered 720 delta-16 precise native
wheel events at a nominal 60 Hz with reversal at event 360.
Launches used a 23-second matching-title settle and passed
the complete pre-input audit. All six large-body hash sets
agreed across the wheel runs. The endpoint was completed
native layer installation, with throughput measured over
the full first-to-last input interval.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual delivery | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Restored A | 98093 | 05:15:36 | 22.18 | 45.91 / 69.64 / 142.20 ms | 273/295 | 720 / 329 | 54.06 Hz | 64.84 / 11.34 ms | 13.3006 s | 1,089,732,608 B | 5.77→6.56 | 0 / 0 / 0 |
| Restored B | 99611 | 05:16:19 | 19.24 | 51.59 / 83.87 / 145.45 ms | 234/256 | 720 / 286 | 54.04 Hz | 66.24 / 0.19 ms | 13.3048 s | 1,072,234,496 B | 6.56→6.70 | 0 / 0 / 0 |
| Copy A | 18678 | 05:28:10 | 11.36 | 79.38 / 172.48 / 221.00 ms | 153/166 | 720 / 186 | 49.19 Hz | 90.03 / 198.69 ms | 14.6155 s | 1,048,854,528 B | 12.52→20.69 | 0 / 0 / 0 |
| Share A | 20455 | 05:28:55 | 16.06 | 64.52 / 97.94 / 157.24 ms | 200/217 | 720 / 243 | 53.21 Hz | 72.90 / 180.23 ms | 13.5129 s | 1,065,943,040 B | 20.69→17.61 | 0 / 0 / 0 |
| Share B | 22073 | 05:29:39 | 12.03 | 85.43 / 126.56 / 269.36 ms | 156/168 | 720 / 186 | 51.50 Hz | 110.12 / 197.05 ms | 13.9610 s | 1,066,762,240 B | 17.65→14.11 | 0 / 0 / 0 |
| Copy B | 24288 | 05:30:24 | 14.37 | 71.37 / 109.10 / 180.58 ms | 185/200 | 720 / 223 | 51.65 Hz | 90.23 / 174.59 ms | 13.9195 s | 1,039,122,432 B | 16.03→17.85 | 0 / 0 / 0 |

The candidate defaults delivered 12.03–16.06 scroll-changing
publications per second. They moved about 12,000 CSS pixels and
returned within a few pixels of the top. Most intervals
exceeded 16.67 ms. The control comparisons varied in both
directions, while the 18-CPU host's one-minute load reached
20.69. The trials leave the effect of scalar sharing on scroll
timing unresolved.

First-complete-audit launches separately polled the full
patch every 250 ms. All three passed with identical large
response bodies.

| Launch | PID | Start MSK | First full audit | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Restored | 97217 | 05:15:21 | 12.90 s | 807,682,048 B | 5.24→5.77 | 0 / 0 / 0 |
| Share A | 28264 | 05:31:47 | 13.56 s | 799,244,288 B | 14.64→16.62 | 0 / 0 / 0 |
| Share B | 28833 | 05:32:02 | 13.46 s | 793,772,032 B | 15.85→14.85 | 0 / 0 / 0 |

All three reference cases were pixel-exact in each run.
They covered same-size SVG replacement and live selection
between text controls and between subtrees. The nine PNGs
matched across the restored build and both candidate modes.
Drivers and guards exited 0 at 156,516,352 B, 185,729,024 B,
and 150,519,808 B peak RSS, respectively.

### Stalls during native scrolling

The 12 ms stall probe's first 360-input run reached the full
patch but filled its 1,024-sample buffer and dropped three
samples. PID 29561 started at 05:32:22 MSK. Browser, driver and
guard exited 0, 1 and 1, with 1,040,842,752 B peak guard RSS
and one-minute load 13.41→10.85. The driver rejected its timing.

The shorter schedule used 240 events and reversal at 120.
PID 31767 started at 05:33:25 MSK and passed the full audit.
The probe recorded 668 samples in 75 slow display callbacks,
with zero drops and snapshot failures. The categories overlap.
Shadows appeared in 323 stacks, Metal waits or readback in 300,
CSS filters in 154, rounded geometry in 48 and SVG paint in 20.
The sharing diagnostics recorded 5,977 hits before input and
zero during it. The longer launch likewise logged all 5,802
hits before input.

The shorter diagnostic completed 240 inputs and 118 native
publications at 51.79 Hz actual input cadence. Scroll changes
published at 20.37/s across 4.6147 s. Their median, p95 and
maximum intervals were 48.77, 80.22 and 169.23 ms, with
76 of 94 intervals over budget and leading and trailing gaps
of 77.40 and 170.46 ms. Browser, driver and guard exited 0 at
988,839,936 B peak guard RSS and one-minute load 12.80→11.37.
The shorter instrumented schedule supplies a stall diagnosis.

## Releasing the resolved-height memo with its layout pass

`d7382a50e` allocates the flex height-dependency memo in the native
layout-pass arena. Layout probes keep their own allocation scope.
Replacing the committed pass clears its memo before releasing its arena.
The lifetime test grows the memo across four separate geometry workspaces,
checks all 512 answers including cached false, and verifies that the
released pass has no remaining answers. The same binary can exercise the
previous document allocation path with
`VOX_RETAIN_DOCUMENT_HEIGHT_DEPENDENCIES=1`.

The lazy index and native pass retirement suites passed with the C
backend and preallocation, both normally and with the pass, measurement
and document geometry arenas protected after release. The prior storage
mode passed the lazy index suite. The C build without preallocation also
passed the lazy index suite. The three compiler guards exited 0 at
3,847,602,176 B, 3,807,526,912 B and 3,747,168,256 B peak RSS.
All six focused runtime guards and test processes exited 0.

### Prior production bundle and Brave preflight

The earlier production bundle used single-unit C `-prod` receipt
`20261127-051811-2f741e7c` with SHA-256
`7223095eb0de76f894ccf331aff1454cb9df87f53cc659e4198f7ed265419ba3`
and UUID `4856B565-8708-31C0-9088-8387D8330FCA`. Trials used fresh
processes, empty private profiles and HTTP caches, direct live HTTPS
and retained OS caches. The visible viewport was 1024×768 at device
scale two. The content audit required 133 complete images, loaded
fonts, initialized JavaScriptCore in Vox and the normalized
15,620-byte patch text. The seven retained large response bodies in
Vox matched the earlier live runs. Footprint uses process-tree
samples every 50 ms and the settled median uses the last three
seconds of the 12 seconds after the audit.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Published control | 53003 | 05:40:22 | 22.22 s | 428,756,688 B | 879,464,096 B | 56 | 12.35→12.91 | 0 |
| Brave preflight | 54261 | 05:40:57 | 5 images at 22 s | — | — | — | 12.91→11.73 | 0 |
| Brave later preflight | 55544 | 05:42:00 | 5 images at 30 s | — | — | — | 10.12→10.17 | 0 |
| Brave CDP network trace | 58240 | 05:43:26 | 30.02 s | 334,160,008 B | 856,105,048 B | 54 | 6.93→9.41 | 0 |

The first preflight pair and the 30-second Brave preflight failed
the full audit. Their drivers and guards exited 1 at 1,235,861,504 B
and 1,208,598,528 B peak guard RSS. The separate Brave trace enabled
CDP network and log events. It saw successful HTTP/3 responses for
all five Dota data feeds and passed the complete content audit.
The trace driver and guard exited 0 at 1,284,833,280 B peak RSS.
Brave's executable SHA-256 was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`,
with Chromium `158.0.8127.92`. Its helper and active framework
hashes were checked throughout.

The older Vox bundle was pixel-exact against four references
covering flex percentage heights, a same-size SVG source change,
and live selection between controls and between subtrees.
Its driver and guard exited 0 at 256,638,976 B peak RSS.

### Published build and paired live RAM

Single-unit C `-prod` receipt `20261127-054146-24ee0b6e` compiled
`d7382a50e` and verified the shared inputs at `7442f7db5`.
The executable SHA-256 was
`e3e1552a81e03e23d4ed6cb2b22eb87fb7534e4b5466c2caa430752d94af0bc2`,
and its UUID was `67D568FB-B6B6-3868-8B29-611572780B9A`.
The build and headless smoke guards exited 0 at 7,671,332,864 B and
48,578,560 B peak RSS. The frozen compilation contains the cache
mode selector. Both Vox modes use this executable. The bundled
AVIF library matched the preceding build.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Document arena A | 65480 | 05:47:43 | 22.21 s | 435,081,008 B | 884,526,944 B | 53 | 7.94→7.22 | 0 |
| Pass arena A | 66233 | 05:48:17 | 22.16 s | 427,151,104 B | 879,677,280 B | 54 | 7.22→7.39 | 0 |
| Brave A | 67000 | 05:48:52 | 22.01 s | 318,840,752 B | 820,846,512 B | 53 | 7.39→6.78 | 0 |
| Pass arena B | 67691 | 05:49:27 | 22.17 s | 437,931,728 B | 888,557,264 B | 52 | 6.78→5.60 | 0 |
| Document arena B | 68320 | 05:50:02 | 22.17 s | 423,972,632 B | 873,025,424 B | 53 | 5.60→4.88 | 0 |
| Brave B | 69384 | 05:50:36 | 22.01 s | 322,264,960 B | 821,993,416 B | 52 | 4.88→4.90 | 0 |

All six launches passed the complete content audit at the scheduled
22-second observation. The four Vox runs had identical hashes for
all seven large response bodies. The cohort driver and 3 GiB guard
exited 0 at 1,292,566,528 B peak RSS. The 18-CPU host's one-minute
load ranged from 4.88 to 7.94.

The new lifetime reduced the settled reading by 7,929,904 B in
pair A and increased it by 13,959,096 B in pair B. The median was
432,541,416 B, compared with 429,526,820 B in the document-arena
mode and 320,552,856 B in Brave. Vox's settled median exceeded
Brave's by 111,988,560 B. Sampled startup peaks also moved in
opposite directions between pairs. The process-level effect of
moving this memo remains unresolved.

In a separate instrumented launch, 27 of 35 retired passes held
height-dependency answers. Vox released 4,182 entries in total, with
up to 931 in one pass. PID 70618 started at 05:51:13 MSK and passed
the audit at 22.18 seconds. It settled at 423,038,672 B from 52
samples and peaked at 862,277,328 B. The browser, driver and guard
exited 0 at 1,130,070,016 B peak guard RSS. One-minute host load
was 4.90→5.30. This instrumented launch establishes that the
live page exercised the retired memo.

### Native wheel input

Native wheel launches used the same full audit and direct network
conditions. The native probe sent 720 delta-16 events at a nominal
60 Hz, reversing after 360. Input began after a 23-second
matching-title settle. The endpoint was completed native layer
installation after the outer paint. Throughput counts scroll
changes over the full first-to-last input window.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Document arena A | 72080 | 05:51:49 | 24.74 | 40.23 / 62.36 / 126.84 ms | 303/325 | 720 / 362 | 54.74 Hz | 60.72 / 5.53 ms | 13.1352 s | 1,083,555,840 B | 5.28→6.38 |
| Pass arena A | 73165 | 05:52:36 | 25.25 | 39.87 / 60.36 / 132.95 ms | 309/330 | 720 / 367 | 55.02 Hz | 55.04 / 4.56 ms | 13.0686 s | 1,095,057,408 B | 6.38→5.12 |
| Pass arena B | 74296 | 05:53:19 | 24.70 | 41.07 / 61.23 / 126.72 ms | 300/324 | 720 / 359 | 54.81 Hz | 62.80 / 12.37 ms | 13.1171 s | 1,067,483,136 B | 5.27→5.09 |
| Document arena B | 75568 | 05:54:01 | 22.17 | 45.16 / 69.30 / 146.21 ms | 278/296 | 720 / 331 | 53.85 Hz | 59.50 / 13.04 ms | 13.3515 s | 1,069,809,664 B | 5.09→6.37 |

All four browsers, drivers and guards exited 0. Their pre-input
audits and large-body inventories matched. Each moved over 12,000 CSS
pixels and returned to zero. The two default trials delivered
24.70–25.25 scroll-changing publications per second. More than 92%
of their intervals exceeded 16.67 ms. The measured p95 differences
leave the effect of cache ownership on scrolling unresolved. The
cache serves layout, while the preceding wheel stall trace found
shadow, filter and Metal readback work during scrolling.

### Reference pixels and earliest full audit

Both modes matched all four pixel references. The 12 screenshot
files in each mode matched the older bundle byte for byte. The
default and control comparison drivers and guards exited 0 at
266,682,368 B and 268,533,760 B peak RSS.

Two fresh default launches checked complete readiness every 250 ms.
The first passing audits took 12.91 s and 12.14 s. The seven large
Vox body hashes matched the main cohort. The guard and driver both
exited 0 at 807,600,128 B peak RSS.

| Launch | PID | Start MSK | First full audit | Sampled startup footprint peak | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Pass arena A | 79201 | 05:55:33 | 12.91 s | 908,300,008 B | 6.96→6.68 | 0 |
| Pass arena B | 79484 | 05:55:46 | 12.14 s | 896,159,584 B | 6.68→6.58 | 0 |

The wheel command used the same audit selectors for the patch root
and its images.

```sh
VOX_TEST_WINDOW=1 sh tools/run_v_tool.sh run_memory_bounded \
  --lock "$job/wheel.lock" --report "$job/wheel-guard.json" --limit-gib 3 -- \
  python3 tools/measure_precise_scroll.py \
  --output "$job/wheel" --url https://www.dota2.com/patches/7.42a \
  --width 1024 --height 768 --chrome-height 112 --script-policy automatic \
  --require-title 'Dota Patch Notes - 7.42a' --settle-seconds 23 --timeout 85 \
  --inputs 720 --delta 16 --reverse-every 360 --input-hz 60 --target-hz 60 \
  --network-policy 'Direct HTTPS, empty private profile and HTTP cache, retained OS caches' \
  --env VOX_NATIVE_OBSERVATION_DELAY_MS=22000 \
  --env VOX_CAPTURE_AUDIT_CONFIG="$job/patch-config.json" \
  --env VOX_CAPTURE_AUDIT_PATH="$job/audit.json"
```

The guarded memory launch used
`Build/v/Vox.app/Contents/MacOS/Vox --window-width 1024 --window-height 880 https://www.dota2.com/patches/7.42a`
with an empty `VOX_PROFILE_DIR` and `LADYBIRD_CACHE_DIR`.
Brave used a private `--user-data-dir`, `--no-proxy-server` and the
native CDP window path from `tools/capture_brave_reference.py`.
The guard bounded total sampled process-tree RSS to 3 GiB in
both engines. The documented native wheel RSS and settled
physical footprint are different measurements.

### Large relayout roots during load

The default trace logged 20 large-root rejections. The browser
then used full layout with committed-subtree reuse. A diagnostic
on the same executable set `VOX_RETAIN_LARGE_RELAYOUT_ROOTS=1`
in addition to `VOX_INCREMENTAL_LAYOUT_DIAGNOSTICS=1`.
Nine attempts accepted re-layout of a 1,159-node root. Fourteen
other attempts found that the root's automatic size changed and
fell back to full layout after failing to find a larger root.
The trace recorded retirement of 51 passes, compared with 35
in the earlier default trace.

The diagnostic PID 79837 launched at 05:56:01 MSK, passed the
full audit at 22.15 seconds, settled at 430,624,440 B and peaked
at 877,678,288 B. The browser, driver and guard exited 0 at
1,121,353,728 B peak guard RSS, with one-minute load of
6.61→10.50. The new run establishes eligibility and the reason
for failed attempts. Both runs include instrumentation and live
network variation. The production threshold remains in effect.

## Reusing equal box models when attaching layout to the DOM

`cdd4440c3` carries the previous immutable box-model record through
the temporary attachment workspace. Layout preparation still
publishes a geometry-less mirror. Commit reuses the old record
when every used edge and the percentage basis compare equal.
Changing the record publishes a replacement, leaving copied
mirrors readable. The prepare and commit traversals share a
workspace and clear its mirror lookup between traversals.
`VOX_REBUILD_DOM_BOX_MODELS=1` restores fresh box-model allocation
in the same executable.

The prepared attachment, attachment index, pseudo-element bridge
and DOM layout storage suites passed with C preallocation and with
retired attachment, inline pieces, document geometry and layout pass
arenas protected. The prepared attachment suite also passed in the
control mode and with C without preallocation. The regression test
checks the geometry-less interval, record identity after an equal
commit and independent snapshots after an edge changes. The native
test verifies that the lookup entries belong to the workspace and
that clearing mirror associations preserves the previous-model
lookup. All compiler and runtime guards exited 0. The five compile
guards peaked at 3,849,863,168 B, 3,778,707,456 B, 3,772,694,528 B,
3,788,095,488 B and 3,753,066,496 B.

A separate C preallocation fixture laid out 320 padded and bordered
paragraphs, then invalidated and committed the same typed tree
24 more times. It verified that each commit replaced the state
and that the visible edges matched. The same executable alternated
fresh-record and reuse modes twice each. Each pair started with
6,618,334 B of document-arena cursor usage. Fresh records increased
usage by 8,424,187 B and reuse increased it by 7,318,268 B.
Both pairs gave the same 1,105,919 B difference, close to the
7,680 avoided 144-byte allocations. The compile guard exited 0 at
3,873,423,360 B peak RSS. All four runtime guards and tests
exited 0 at up to 41,271,296 B peak RSS. This fixture measures
document-arena allocation, separate from process footprint.

The first two attempts to publish the change, receipts
`20261127-060654-945a5c33` and `20261127-060916-8f81f8dd`,
detected changed repository inputs before C preprocessing.
Both builds and guards exited 1 at 7,640,121,344 B and
7,647,723,520 B peak RSS. The managed worker kept the previous
bundle available and started another retry.

### Preceding production bundle

Single-unit C `-prod` receipt `20261127-055241-a4c191ff`
published `c1aeefae6` with SHA-256
`e078565e910137d314525223e1d317521a98167d4cd05980eff353c963ac649d`
and Mach-O UUID `F2461CCE-8DDE-37BA-A862-DDBCA42C79E9`.
It includes the separate Fetch buffer lifetime change.

Trials used fresh processes, private empty profiles and HTTP
caches, direct HTTPS, retained OS caches, and a 1024×768 native
document viewport at device scale two. The 22-second observation
required the full normalized 15,620-byte patch text, 133 loaded
images, loaded fonts, and initialized JavaScriptCore in Vox.
Physical footprint was sampled every 50 ms across each running
process tree. The settled median uses the last three seconds of
the 12-second window following the audit.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Previous Vox A | 97481 | 06:02:40 | 22.19 s | 424,070,840 B | 874,335,904 B | 53 | 12.71→13.06 | 0 |
| Brave preflight | 152 | 06:03:15 | 22.01 s | 325,361,728 B | 827,318,288 B | 54 | 12.82→12.34 | 0 |
| Previous Vox B | 2653 | 06:03:50 | 22.22 s | 424,873,728 B | 884,084,624 B | 53 | 12.47→11.33 | 0 |

Both Vox launches matched the established seven large response
body hashes. The 3 GiB driver and guard exited 0 at 1,344,733,184 B
peak RSS. Focused compiler work overlapped this cohort on the
18-CPU host. Brave 158.1.100.59 reported Chromium 158.0.8127.92.
The executable and active helper and framework hashes were pinned
for each trial.

All four pixel reference comparisons on the preceding bundle were
exact. They covered percentage heights in flex layout, same-size
SVG source changes and live selection between controls and between
subtrees. The comparison driver and guard exited 0 at
167,198,720 B peak RSS.

### Native input and allocation diagnostics on the preceding bundle

The ordinary wheel trials used the native command above with 720
delta-16 events at nominal 60 Hz, reversal after 360 and a 23-second
matching-title settle. Their full audits and seven large response-body
hashes passed. Each moved over 12,000 CSS pixels and returned to zero.
The endpoint was completed native layer installation. Throughput uses
the entire first-to-last input window.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Previous A | 10945 | 06:08:20 | 18.30 | 56.47 / 84.91 / 175.01 ms | 223/241 | 720 / 276 | 54.60 Hz | 65.06 / 0.27 ms | 13.1696 s | 1,056,653,312 B | 6.84→8.29 |
| Previous B | 12329 | 06:09:04 | 13.14 | 81.31 / 130.79 / 170.96 ms | 168/187 | 720 / 213 | 50.51 Hz | 70.30 / 203.04 ms | 14.2337 s | 1,068,285,952 B | 8.29→9.14 |

The browser, driver and guard exited 0 for both trials. An exploratory
launcher stopped before starting a browser because a Zsh special variable
name was used. The ordinary trials use the corrected launcher.

A separate 240-input stall probe, with reversal at 120 and a 12 ms
threshold, recorded 621 samples in 76 slow display callbacks with
zero drops and snapshot failures. Shadow replay appeared in 284
sampled stacks and Metal waits or readbacks in 239. Full-surface
shape drawing appeared in 222 and CSS filters in 154. The categories
overlap. Of the shadow samples, 195 also had a Metal wait or
readback and 106 included `getBytes` on the Metal texture. The
sampled stacks had no document geometry pass. PID
13860 started at 06:09:49 MSK, passed the full audit, and exited 0
with the driver and guard. Peak guard RSS was 1,000,472,576 B with
one-minute load 9.14→9.76.

A separate 240-input trace set `VOX_GG_DIAGNOSTICS=1` and
`VOX_SCROLL_SHAPE_REGION_DIAGNOSTICS=1`. During input it recorded
129 blurred shadows drawn through the cropped native region path
and 257 successful ordinary blur shape draws. The cropped shadows
published 97,853,648 B of raster output across those draws. Their
uncropped dimensions cover 379,978,064 B at four bytes per pixel.
These totals count cumulative raster output. PID 15822 started
at 06:10:34 MSK, passed the audit and exited 0 with the driver and
guard at 994,394,112 B peak RSS and load 9.76→9.98.

At about 31 seconds in a fresh audited launch, `vmmap -summary`
listed 251.7 MiB of dirty untagged memory and 106.3 MiB of dirty
WebKit Malloc in the main process. PID 16873 started at 06:11:13 MSK
and passed the audit at 22.22 seconds. Its separately sampled
process-tree footprint settled at 402,640,568 B and peaked at
887,394,096 B. The browser, mapping command, driver and guard
exited 0. Peak guard RSS was 843,661,312 B and load was 9.74→8.75.

### Published trial and paired live RAM

Single-unit C `-prod` receipt `20261127-061224-6d7fe3a7`
compiled and verified `476dd0835`, containing the box-model change.
Executable SHA-256 was
`2592bc83c90906750af3e447044b4fe175774835077908f88db8fef17db7acfa`
and Mach-O UUID was `5E116F61-F556-3C6E-8390-94F62A6495E7`.
Build and headless smoke guards exited 0 at 7,647,182,848 B and
64,897,024 B peak RSS. This build also had CSS font-handle and Fetch
URL changes. The two Vox modes used the same executable and shared
the same workspace lifetime. The control rebuilt the model records.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh models A | 24898 | 06:17:55 | 22.17 s | 402,378,544 B | 884,724,152 B | 53 | 6.66→6.00 | 0 |
| Reused models A | 25647 | 06:18:30 | 22.20 s | 444,468,944 B | 911,757,704 B | 54 | 6.00→6.25 | 0 |
| Brave A | 26340 | 06:19:04 | 22.01 s | 321,740,888 B | 850,534,536 B | 52 | 6.25→5.72 | 0 |
| Reused models B | 27061 | 06:19:39 | 22.13 s | 420,646,632 B | 869,224,288 B | 53 | 5.72→5.36 | 0 |
| Fresh models B | 27607 | 06:20:14 | 22.16 s | 400,576,160 B | 880,692,872 B | 55 | 5.36→4.69 | 0 |
| Brave B | 28072 | 06:20:48 | 22.01 s | 327,409,536 B | 859,447,120 B | 53 | 4.69→4.77 | 0 |

All six launches passed the scheduled complete audit. All four Vox
launches retained the same seven large response-body hashes. The
driver and 3 GiB guard exited 0 at 1,407,582,208 B peak RSS. The
Brave executable SHA-256 was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`.

Reuse increased observed settled footprint by 42,090,400 B
in pair A and 20,070,472 B in pair B. Its median was
432,557,788 B. The fresh-record median was 401,477,352 B
and the Brave median was 324,575,212 B. The first reuse trial
also had a later startup footprint rise. Startup peak moved
in opposite directions across pairs, and the cause of the
settled difference remains unresolved. The observed increase
in both settled pairs prompted restoration of the previous
allocation path.

A separate launch logged 13,933 reused records across 33
nonempty comparisons, avoiding 2,006,352 B of record-copy
requests. Peak reuse in one comparison was 572 records.
PID 28549 started at 06:21:25 MSK, passed the full audit at
22.16 s, settled at 426,020,584 B and peaked at 874,499,816 B.
Browser, driver and guard exited 0 at 821,116,928 B peak RSS
and one-minute load 4.77→5.83.

### Trial wheel input, reference pixels and readiness

All four ordinary runs used the same previous native wheel schedule
and passed the complete pre-input audit. Each moved over 12,000 CSS
pixels and returned to zero. The large response-body hashes matched.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Fresh models A | 29135 | 06:22:01 | 23.88 | 42.54 / 66.23 / 128.54 ms | 291/314 | 720 / 351 | 54.67 Hz | 61.48 / 11.82 ms | 13.1504 s | 1,059,700,736 B | 5.83→6.31 |
| Reused models A | 30034 | 06:22:42 | 21.46 | 46.60 / 71.84 / 144.63 ms | 265/284 | 720 / 320 | 54.32 Hz | 58.42 / 9.05 ms | 13.2353 s | 1,052,000,256 B | 9.56→11.41 |
| Reused models B | 31469 | 06:23:26 | 16.92 | 60.97 / 94.98 / 178.81 ms | 207/226 | 720 / 255 | 53.83 Hz | 63.25 / 0.28 ms | 13.3574 s | 1,018,413,056 B | 11.41→10.81 |
| Fresh models B | 32694 | 06:24:09 | 18.77 | 54.78 / 83.86 / 148.11 ms | 229/250 | 720 / 283 | 53.99 Hz | 63.28 / 7.46 ms | 13.3172 s | 1,036,812,288 B | 11.14→11.97 |

Browser, driver and guard exits were 0 for all four runs. More than
91% of the scroll-changing intervals in each launch exceeded the
16.67 ms budget. Host load varied. The code acts during layout
attachment, and the stack diagnosis found no document geometry
pass during the sampled wheel stalls.

Both modes passed all four pixel references. The 12 PNGs from each
mode matched each other and the preceding browser byte for byte.
The reuse and fresh-record comparison drivers and guards exited 0
at 155,992,064 B and 161,906,688 B peak RSS.

The first full audits in two additional default launches took
8.48 s and 7.63 s with a 250 ms observation interval. Both
browsers, the driver and the guard exited 0 at 833,142,784 B
peak guard RSS. The shorter readiness runs include the
other source changes and normal live network variation.

| Launch | PID | Start MSK | Full audit | Sampled startup peak | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Reused models A | 35862 | 06:25:38 | 8.48 s | 912,740,768 B | 9.33→8.67 |
| Reused models B | 36054 | 06:25:47 | 7.63 s | 892,243,832 B | 8.67→8.30 |

### Longer native scroll and restoration

A separate fresh launch of the trial executable sent 2,160
delta-16 wheel events, reversing every 540 events at nominal 60 Hz.
It passed the full pre-input audit, touched both scroll boundaries,
and returned to the top. PID 39790 started at 06:28:28 MSK.
A process-tree observer sampled every 50 ms after discovering this
browser under the guard. The 1,195 live samples peaked at
1,144,688,600 B of physical footprint, 55.55 seconds after the
launcher started. The last live sample was at 69.00 s.

The input window was 39.0340 s with 55.31 Hz observed input and
1,633 completed native publications. Scroll changes published at
14.65/s. Their median, p95 and maximum intervals were 53.82,
92.16 and 2,208.41 ms. Of 572 intervals, 532 exceeded 16.67 ms.
The leading and trailing gaps were 65.71 and 2,148.46 ms. The
schedule includes time at document boundaries. Browser, driver
and guard exited 0 at 1,129,480,192 B peak guard RSS. One-minute
host load was 7.39→7.03.

`61b940f66` restores the six changed layout files byte for byte
to their preceding revision. The prepared attachment and attachment
index suites passed normally and with retired arenas protected
after restoration. The C preallocation compiler guards exited
0 at 3,779,117,056 B and 3,773,792,256 B peak RSS. All four focused
runtime guards and tests exited 0.

Single-unit C `-prod` receipt `20261127-062913-f606e236` published
`61b940f66` with SHA-256
`4fa5ec4f9a3ca161193feea4d2525911a12500cc3e56639a5877636bed3a19df`
and UUID `35DFC479-3A47-35DF-AF36-5FCB65D6DE10`. Build and
headless smoke guards exited 0 at 7,684,112,384 B and 99,762,176 B
peak RSS. The bundle also includes the separate Fetch cache
staging change from `f288882e1`.

The restored bundle repeated the four-launch memory comparison.
All launches passed the complete content audit. Both Vox launches
matched the seven large response-body hashes.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Restored Vox A | 48629 | 06:35:24 | 22.21 s | 402,886,376 B | 879,923,640 B | 54 | 8.33→7.07 | 0 |
| Brave A | 49401 | 06:35:59 | 22.01 s | 320,380,800 B | 820,911,808 B | 53 | 7.07→6.05 | 0 |
| Brave B | 50173 | 06:36:34 | 22.01 s | 325,427,192 B | 848,191,504 B | 53 | 6.05→4.84 | 0 |
| Restored Vox B | 50794 | 06:37:08 | 22.15 s | 396,791,480 B | 872,730,200 B | 53 | 4.84→4.25 | 0 |

Vox's settled median of 399,838,928 B was 76,934,932 B above
Brave's 322,903,996 B. The cohort driver and 3 GiB guard exited
0 at 1,284,521,984 B peak RSS.

The restored browser passed all four pixel references, with
12 byte-identical PNGs across the preceding, trial and restored
bundles. The driver and guard exited 0 at 155,353,088 B peak RSS.

The restored executable's two ordinary wheel trials used the 720-event
schedule and matching viewport, input and audit requirements above.
Both passed the full audit and retained matching large response-body
hashes. Each moved more than 12,000 CSS pixels and returned to zero.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Restored A | 51875 | 06:38:07 | 25.71 | 38.93 / 58.53 / 124.55 ms | 310/330 | 720 / 366 | 56.02 Hz | 123.17 / 6.87 ms | 12.8349 s | 1,026,473,984 B | 4.22→4.07 |
| Restored B | 52347 | 06:38:49 | 24.10 | 41.35 / 62.92 / 125.39 ms | 297/317 | 720 / 356 | 54.67 Hz | 57.05 / 5.07 ms | 13.1519 s | 1,020,379,136 B | 4.38→6.92 |

Both browsers, drivers and guards exited 0. More than 93% of
scroll intervals exceeded the 16.67 ms budget. The restored
launches ran at lower host load than several trial launches.

Two fresh launches of the restored bundle polled the full audit
every 250 ms. Both matched the seven large response-body hashes.
Browsers, driver and guard exited 0 at 798,916,608 B peak guard RSS.

| Launch | PID | Start MSK | First full audit | Sampled startup peak | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: |
| Restored A | 53184 | 06:39:35 | 12.88 s | 914,820,888 B | 6.76→6.69 |
| Restored B | 53675 | 06:39:48 | 6.40 s | 879,907,136 B | 6.69→6.48 |

## Cropping large clipped shadow transfers

The restored production executable in receipt
`20261127-062913-f606e236` was traced with 240 precise wheel
events, reversal at event 120, and a 23-second matching-title
settle. During input it logged 139 blurred shadow region draws
and 103 existing rectangular shadow culls. Comparing the clip
with the ordinary shape geometry identified 206 rectangular
shadow draws whose intersection was smaller than the surface
and still covered more than half of it. At four bytes per
pixel, the difference between those rectangles covered
236,108,720 B across the 206 draws. This was a geometry estimate
before testing eligibility for the expanded route.

Commit `7e8e8876b` extends the existing region path for blurred
outer shadows. The active bitmap context must supply its
backdrop directly. The shadow and Quartz transforms must
preserve the device grid. The new branch requires at least
16,384 omitted pixels, or 64 KiB of RGBA rows. The GPU pass keeps
the original surface coordinates and tile boundaries, while
the backdrop copy, channel conversion, and bitmap returned to
Quartz use the clipped rectangle. `VOX_RETAIN_HALF_AREA_SHADOW_CROPS=1`
selects the previous limit on the same executable.

The C preallocation geometry suite compared whole and cropped
draws for rectangular and rounded shadows on untiled and tiled
targets. It checked narrow and majority-area crops, mixed
backdrop pixels, and unchanged row padding. The rectangular
blur suite also passed, including the existing Brave card
reference at its existing channel tolerance. Compiler guards
exited 0 at 7,205,847,040 B and 788,168,704 B peak RSS. Both
test binaries and 3 GiB runtime guards exited 0 at 75,137,024 B
and 111,738,880 B peak RSS.

The managed single-unit C `-prod` build from receipt
`20261127-064524-4d0f17b0` used the exact committed
`native_capture_darwin.m` bytes. Its source inventory recorded
SHA-256 `78bebe5f1dffcc4af14e5d0daaba6203a44ec04bb2c332fbf0dfcd7c5ebfbb3b`.
Compilation started before the commit. The source and build
input digests matched at verification and after the build,
when the repository head was `7e8e8876b`. The executable
SHA-256 was
`b4153ced420934acdbfdce1ce3c843ad21641e1ae72d24665578494f2e2d871f`
and its UUID was `E2D355EB-6A45-38CF-A557-4520E0CECAAB`.
Build and headless smoke guards exited 0 at 7,663,566,848 B
and 32,079,872 B peak RSS. Comparison launches pinned the
browser and runtime file hashes and used fresh processes.

### Live input diagnostic

The separate 240-event diagnostic enabled
`VOX_GG_DIAGNOSTICS`, `VOX_SCROLL_SHAPE_REGION_DIAGNOSTICS`,
and `VOX_RECT_SHADOW_CLIP_DIAGNOSTICS`. The default used the
expanded crop on 215 draws during input, all on reused frames.
The difference in four-byte backdrop or output bitmap area
was 253,304,608 B summed across those draws. Varying input times
can change which draws occur. The prior-limit control emitted
no expanded crops and neither launch emitted any before input.
This diagnostic counts avoided raster area across draws.
Settled process footprint and publication timing are measured
separately.

| Launch | PID | Start MSK | Inputs / publications | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Restored geometry trace | 58220 | 06:42:45 | 240 / 160 | 1,011,204,096 B | 6.07→6.35 | 0 / 0 / 0 |
| Expanded crop trace | 69314 | 06:51:52 | 240 / 172 | 1,089,536,000 B | 6.94→6.49 | 0 / 0 / 0 |
| Prior-limit trace | 70174 | 06:52:26 | 240 / 178 | 1,037,156,352 B | 6.49→5.52 | 0 / 0 / 0 |

### Native wheel input and reference pixels

All launches used the live 7.42a URL, direct HTTPS, private
empty profiles and HTTP caches, retained OS caches, and a
1024×768 document viewport at scale two with 112 CSS pixels
of browser chrome. The required title was
`Dota Patch Notes - 7.42a`. Each audit checked the normalized
15,620-byte patch text, 133 loaded images, loaded fonts,
document readiness and visibility, and the initialized
JavaScriptCore context. The seven large response body hashes
matched across the audited Vox launches.

The unprofiled tests used `tools/measure_precise_scroll.py`
with 720 native delta-16 wheel events at nominal 60 Hz after
the matching title settled for 23 seconds. The direction
reversed at event 360. Throughput uses the entire first-to-last
input interval. Scroll-changing publications are counted
after native frame installation, independently of animation
and physical display scanout.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Prior limit A | 71080 | 06:53:10 | 26.24 | 38.33 / 57.18 / 125.45 ms | 326/349 | 720 / 387 | 54.06 Hz | 80.74 / 12.82 ms | 13.3012 s | 1,078,771,712 B | 5.48→5.34 | 0 / 0 / 0 |
| Expanded A | 71658 | 06:53:52 | 25.55 | 40.01 / 59.02 / 128.94 ms | 317/339 | 720 / 378 | 54.19 Hz | 53.57 / 11.93 ms | 13.2671 s | 1,158,086,656 B | 5.34→4.54 | 0 / 0 / 0 |
| Expanded B | 72341 | 06:54:34 | 25.74 | 38.64 / 57.50 / 128.16 ms | 320/342 | 720 / 378 | 54.12 Hz | 81.07 / 7.23 ms | 13.2851 s | 1,141,374,976 B | 4.50→4.24 | 0 / 0 / 0 |
| Prior limit B | 72784 | 06:55:16 | 25.84 | 38.57 / 57.48 / 133.43 ms | 304/323 | 720 / 359 | 57.51 Hz | 93.28 / 11.54 ms | 12.5014 s | 1,043,300,352 B | 4.24→4.29 | 0 / 0 / 0 |

All four launches moved over 12,000 CSS pixels and returned
to zero. The expanded crop delivered 25.55–25.74 scroll-changing
publications per second. The prior-limit control delivered
25.84–26.24. More than 93% of scroll intervals exceeded 16.67 ms
in both modes. Peak process-tree RSS under the guard rose by
79,314,944 B in pair A and 98,074,624 B in pair B. The 18-CPU
host had similar or lower one-minute load during the expanded
launches.

The two modes passed the overflow-hidden shadow, flex percentage
height, same-size SVG image source, and two live selection
reference cases. All 15 generated PNGs matched between modes.
Drivers and guards exited 0 at 167,526,400 B for the expanded
mode and 156,205,056 B for the prior limit.

### Settled memory and first complete load

The paired RAM experiment used fresh launches at the same
viewport, with script execution enabled on the live page.
It sampled running process-tree physical footprint every
50 ms. The settled statistic is the median of the last
three seconds of the 12-second window after the full audit.
Brave used a native window and the same viewport at scale two.
The audit required the matching URL, text, fonts, images,
and document state. System caches were retained across launches.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Prior limit A | 74389 | 06:56:52 | 22.17 s | 397,840,128 B | 884,167,120 B | 51 | 5.35→6.04 | 0 |
| Expanded A | 75168 | 06:57:26 | 22.16 s | 422,088,496 B | 876,924,864 B | 52 | 6.04→7.36 | 0 |
| Brave A | 76203 | 06:58:01 | 22.01 s | 380,591,952 B | 864,935,616 B | 55 | 7.36→9.36 | 0 |
| Expanded B | 77815 | 06:58:36 | 22.17 s | 400,035,536 B | 874,598,864 B | 52 | 9.36→8.61 | 0 |
| Prior limit B | 79063 | 06:59:11 | 22.16 s | 400,494,336 B | 883,380,088 B | 53 | 8.61→7.18 | 0 |
| Brave B | 80698 | 06:59:45 | 22.01 s | 325,165,024 B | 849,764,296 B | 51 | 7.18→6.99 | 0 |

Settled medians were 411,062,016 B for the expanded crop,
399,167,232 B for the prior limit, and 352,878,488 B for
Brave. Vox with the expanded crop exceeded Brave by 58,183,528 B.
Brave 158.1.100.59 reported Chromium 158.0.8127.92. Its executable
SHA-256 was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`.
The driver and 3 GiB guard exited 0 at 1,320,042,496 B peak RSS.
One focused compile and the start of the managed cache-key
build overlapped the cohort.

Two fresh default launches requested the whole audit every
250 ms. Both passed with all seven large response hashes.
An earlier driver attempt exited 1 before launch because its
receipt check expected individual hashes for V files in the
native source inventory. The retry used the original native
source hash check.

| Launch | PID | Start MSK | First full audit | Sampled startup peak | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Expanded A | 82435 | 07:01:12 | 8.67 s | 904,155,528 B | 9.83→9.77 | 0 |
| Expanded B | 82716 | 07:01:20 | 6.38 s | 889,131,208 B | 9.77→9.47 | 0 |

The readiness driver and guard exited 0 at 812,974,080 B peak RSS.

## Skipping leaf raster keys that exceed the cache budget

Commit `dab3d70de` skips leaf cache lookup and storage when
the input key and result rows cannot fit in a 512 KiB entry.
The early check includes the backdrop bytes when the draw
uses them, plus the result and fixed key fields. Additional
descriptor bytes are checked before being added. These draws
still use the same render target and shape operations.
`VOX_RETAIN_UNCACHEABLE_LEAF_KEYS=1` runs the old lookup
behavior on the same executable.

The focused C preallocation leaf-region test verified that a
256×256 RGBA result fits without an identical-size backdrop,
that the corresponding backdrop draw builds no key, and that
extra descriptor bytes can make an initially eligible entry too
large. It also exercised the existing exact region, row padding,
and cache hit cases. Compiler guard exit was 0 at 791,117,824 B
peak RSS. Both runtime guards and test processes exited 0,
at peaks of 31,588,352 B in the default mode and 3,047,424 B
with the prior key behavior. The sample rates miss brief
allocation peaks on these short tests.

The managed single-unit C `-prod` build from receipt
`20261127-065807-25ee3712` published `dab3d70de` as SHA-256
`9cec6cd261b153b13a3562c76330d3b0e2e4febcb5411f7beda49cd5bb82f8a9`
and UUID `AA27F0C6-161C-3A4B-BD5D-5B3FEE9E4214`. Build and
headless smoke guards exited 0 at 7,646,216,192 B and
51,281,920 B peak RSS. The trials pinned runtime files and
reused the live document and viewport checks above.

A separate 240-event trace enabled
`VOX_LEAF_RASTER_KEY_DIAGNOSTICS=1` and kept the prior shadow
crop limit. The 280 skipped keys before input would have
included 210,490,688 B of cumulative backdrop data. The 190
skipped keys during input would have included 154,761,672 B.
Each figure sums the per-draw backdrop bytes that would have
been copied into temporary cache keys. Browser PID 86463
started at 07:03:30 MSK, passed the full audit and exited 0
with the driver and guard. Peak guard RSS was 969,949,184 B
and one-minute load was 6.71→6.11.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Prior keys A | 86994 | 07:04:03 | 26.15 | 38.57 / 56.71 / 126.74 ms | 323/343 | 720 / 380 | 54.81 Hz | 55.71 / 12.47 ms | 13.1171 s | 1,055,031,296 B | 6.11→7.76 | 0 / 0 / 0 |
| Bounded keys A | 88013 | 07:04:45 | 25.60 | 39.30 / 59.63 / 140.40 ms | 311/332 | 720 / 369 | 55.44 Hz | 51.87 / 11.55 ms | 12.9681 s | 1,033,666,560 B | 7.76→7.02 | 0 / 0 / 0 |
| Bounded keys with wider crop A | 88862 | 07:05:27 | 26.90 | 37.41 / 56.16 / 130.98 ms | 328/351 | 720 / 389 | 55.09 Hz | 41.97 / 12.23 ms | 13.0504 s | 1,041,334,272 B | 7.02→7.60 | 0 / 0 / 0 |
| Bounded keys with wider crop B | 89809 | 07:06:10 | 23.02 | 42.81 / 68.65 / 139.27 ms | 284/302 | 720 / 339 | 54.81 Hz | 46.39 / 11.45 ms | 13.1183 s | 1,058,422,784 B | 7.63→7.06 | 0 / 0 / 0 |
| Bounded keys B | 91220 | 07:06:53 | 18.26 | 54.84 / 83.37 / 218.96 ms | 234/248 | 720 / 274 | 52.93 Hz | 94.18 / 10.89 ms | 13.5851 s | 1,033,748,480 B | 7.06→8.74 | 0 / 0 / 0 |
| Prior keys B | 92654 | 07:07:35 | 24.56 | 40.69 / 62.25 / 138.18 ms | 301/323 | 720 / 359 | 54.67 Hz | 56.28 / 10.30 ms | 13.1504 s | 1,036,713,984 B | 8.68→7.82 | 0 / 0 / 0 |

All six trials passed the full audit with matching large body
hashes. With the same smaller crop limit, the cache-key change
reduced peak guard RSS by 21,364,736 B in pair A and 2,965,504 B
in pair B. The two expanded-crop runs used 7,667,712 B and
24,674,304 B more peak guard RSS than their smaller-crop
counterparts. The throughput and interval measurements varied
across both modes. A separate production build overlapped part
of the cohort. The results leave a scrolling speed improvement
unverified and both modes above the 16.67 ms budget on more than
93% of intervals.

### Settled footprint with bounded keys

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Prior keys A | 93732 | 07:08:19 | 22.16 s | 430,821,072 B | 869,928,512 B | 57 | 7.82→10.99 | 0 |
| Bounded keys A | 95478 | 07:08:54 | 22.25 s | 395,103,880 B | 860,049,008 B | 58 | 10.99→25.13 | 0 |
| Brave A | 96565 | 07:09:29 | 22.01 s | 324,132,976 B | 862,003,240 B | 59 | 25.13→26.35 | 0 |
| Bounded keys B | 97976 | 07:10:04 | 22.20 s | 480,546,512 B | 916,164,304 B | 54 | 26.35→18.03 | 0 |
| Prior keys B | 99228 | 07:10:38 | 22.20 s | 470,765,216 B | 910,249,632 B | 54 | 18.03→13.48 | 0 |
| Brave B | 972 | 07:11:13 | 22.01 s | 319,348,584 B | 845,488,000 B | 53 | 13.48→10.18 | 0 |

The bounded-key and prior-key medians were 437,825,196 B and
450,793,144 B. The bounded-key run in pair A was 35,717,192 B
lower. In pair B it was 9,781,296 B higher. Both bounded-key
launches exceeded the Brave settled median of 321,740,780 B.
This cohort overlapped focused and managed compilation and
the one-minute load reached 26.35 on 18 CPUs. The sampled RSS
guard and driver exited 0 at a peak of 1,284,440,064 B.

### Restoring the prior crop limit

Commit `36281047a` restored the previous shadow selection code
and its focused geometry tests byte for byte. The cache-key guard
remains active. The restored C preallocation geometry suite ran
successfully. Its compiler and 3 GiB runtime guards exited 0 at
6,554,664,960 B and 42,893,312 B peak RSS.

The smaller crop with bounded keys also passed the five
windowed references on `dab3d70de`. Its 15 generated PNGs
matched those from the prior-limit run on `7e8e8876b`. Its
driver and 3 GiB guard exited 0 at 179,404,800 B peak RSS.

The managed worker rejected receipts
`20261127-070356-1a262029`, `20261127-070643-d661bddd`, and
`20261127-071027-23cb3f6f` after source changes during build
preparation. Their build and guard exits were 1. Peak guard
RSS was 7,658,782,720 B, 7,638,564,864 B, and 7,672,184,832 B
respectively. The prior executable remained available.

Receipt `20261127-071302-06d6d598` published `36281047a` as
single-unit C `-prod` with SHA-256
`523d372d96022509b694513aa9eddf1ed4709c8eb2b0754430c8ae270e3e266a`
and UUID `E048EA18-AD4B-351C-AA2E-3A6FBB2AB84A`. The build
and headless smoke guards exited 0 at 7,677,165,568 B and
32,178,176 B peak RSS. Two default launches drove the same
720-event wheel sequence after the full content audit.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Restored A | 16152 | 07:18:52 | 25.17 | 40.50 / 59.93 / 139.31 ms | 317/336 | 720 / 374 | 53.86 Hz | 60.09 / 11.12 ms | 13.3500 s | 1,037,139,968 B | 6.16→5.94 | 0 / 0 / 0 |
| Restored B | 17434 | 07:19:35 | 25.04 | 40.05 / 59.84 / 124.23 ms | 304/326 | 720 / 363 | 55.24 Hz | 59.76 / 7.11 ms | 13.0166 s | 1,052,442,624 B | 5.94→5.39 | 0 / 0 / 0 |

The default runs moved over 12,000 CSS pixels and returned to
zero. They delivered about 25 scroll-changing native publications
per second, with 93–94% of the intervals over the frame budget.

The rebuilt default passed the same five pixel references.
All 15 PNGs matched the earlier smaller-crop captures. Its
driver and 3 GiB guard exited 0 at 192,659,456 B peak RSS.

The bundled default repeated the settled physical footprint
comparison in Vox, Brave, Brave, Vox order with the same
direct network and fresh-profile policy. All four full audits
passed. Both Vox launches matched the seven large response
hashes. A separate managed build overlapped this cohort.

| Launch | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Restored Vox A | 19892 | 07:20:46 | 22.18 s | 402,935,384 B | 870,076,064 B | 55 | 5.71→5.54 | 0 |
| Brave A | 20864 | 07:21:21 | 22.01 s | 325,295,880 B | 847,339,248 B | 57 | 5.54→5.89 | 0 |
| Brave B | 22240 | 07:21:55 | 22.01 s | 321,904,512 B | 827,596,648 B | 57 | 5.89→5.94 | 0 |
| Restored Vox B | 23316 | 07:22:30 | 22.19 s | 419,614,440 B | 853,692,136 B | 58 | 5.94→6.22 | 0 |

The settled median was 411,274,912 B in Vox and 323,600,196 B
in Brave. Vox used 87,674,716 B more under these conditions.
The comparison driver and guard exited 0 at 1,285,734,400 B
peak RSS. This build still exceeds the Brave memory target.

Two fresh default launches polled the full content audit every
250 ms and matched the same response hashes. The first passing
audit included startup, network loading, and document readiness.

| Launch | PID | Start MSK | First full audit | Sampled startup peak | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Restored A | 24783 | 07:23:07 | 8.20 s | 873,910,688 B | 6.20→6.67 | 0 |
| Restored B | 25006 | 07:23:15 | 6.41 s | 885,428,640 B | 6.67→7.18 | 0 |

The readiness driver and guard exited 0 at 800,129,024 B peak RSS.

## Direct selection for plain image sources

A fresh launch of the installed `36281047a` bundle inspected
the live patch before the recent CSS and Fetch changes were
published. Its full audit passed at 22.21 seconds. All 133
patch images loaded, and none had a `srcset`, `sizes`, or
`loading` attribute. PID 32737 started at 07:26:47 MSK and
settled at 389,729,904 B, with 855,150,720 B sampled peak
physical footprint. The separate main-process map reported
238.1 MiB of dirty untagged mappings and 107.4 MiB of dirty
WebKit Malloc. Browser, mapping tool, driver and guard exited
0, with 833,667,072 B peak guard RSS and one-minute load
8.89→8.19 on 18 CPUs.

Commit `2dbd8e3d4` constructs a plain source set directly when
`srcset` and `sizes` are empty. The returned set still has the
default 100vw size and a 1x candidate if there is a `src`.
A one-candidate set returns the candidate without allocating
a deduplication array or sorting. The responsive path keeps
the normal sizes parser and density normalization.
`VOX_PARSE_ALL_IMAGE_SOURCE_SIZES=1` selects the previous
behavior on the same executable.

The C preallocation source-set suite passed in both modes,
including size calculations, viewport-relative density,
multiple candidates, and absent or ordinary sources. The
compile guard exited 0 at 3,082,452,992 B peak RSS. Both test
and runtime guards exited 0 at 32,768 B and 229,376 B peak
sampled RSS. Sampling can miss peaks in these brief runs.

A separate C preallocation fixture built and selected 2,048
ordinary image sources in a fresh arena. It checked the URL
and density each time. The direct launches grew the arena
cursor by 163,831 B in each run. The two former-path launches
used 3,047,415 B each, a difference of 2,883,584 B. The launch
order was direct, former, former, direct. All four fixtures and
guards exited 0. An initial compile encountered simultaneous
`ReadableStreamDefaultReader.read_all_bytes` definitions in
the shared checkout and exited 1 at 1,118,633,984 B peak guard
RSS. The declarations became distinct before the retry,
which exited 0 at 3,061,612,544 B. These are fixture cursor
bytes within the allocator's blocks.

The worker published single-unit C `-prod` receipt
`20261127-073305-ffe55efe` at `7ba7a03da`. The executable
SHA-256 was
`5c07bbc5d640119e9f45e852d6fd5fe41b986a772acac2f97bda661dc13e94be`
and UUID `C2A7F512-1760-310C-AB4B-3076C251839A`. The build
and headless smoke guards exited 0 at 7,638,745,088 B and
25,935,872 B peak RSS. This bundle also contains the separately
committed CSS lookup and syntax lifetime changes and Fetch
storage changes. The environment-variable comparison holds
those changes constant in both modes.

The focused CSS parsed-value lifetime suite also passed on the
current source, including with `VOX_ARENA_NO_REUSE='CSS parsed value lookup'`.
It checked cached reuse, retirement of lookup storage and continued
use of the returned style value. The compile guard exited 0 at
2,228,600,832 B peak RSS. The runtime guards exited 0 at 32,768 B
normally and 360,448 B with retired pages protected.

A separate diagnostic ran 240 precise events with a reversal
at 120. It logged 271 nonempty direct source-set creations
before the input window and zero during input. The full audit
passed and the browser, driver and guard exited 0. PID 56437
started at 07:38:50 MSK, with 965,885,952 B peak guard RSS and
one-minute load 8.29→7.47. The optimization is exercised
during loading on this page.

The two native wheel pairs used the prior 720-event schedule,
delta 16, reversal at 360, and 23 seconds of matching-title
settle. Launches used the live URL, automatic JavaScriptCore,
a 1024×768 document at scale two, direct HTTPS, empty private
profiles and HTTP caches, and retained OS caches. All four
full audits passed. They required the existing 15,620-byte
normalized text digest, 133 loaded images, fonts and a visible
and fully active document. The seven large response-body
hashes matched the earlier runs. Timing counts completed native
layer installations with scroll changes over the full input
window. Display scanout has a separate measurement boundary.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| control-wheel-a | 57756 | 07:39:24 | 24.87 | 41.37 / 60.83 / 125.16 ms | 305/325 | 720 / 360 | 55.02 Hz | 61.80 / 8.46 ms | 13.0676 s | 1,017,921,536 B | 7.11→6.47 | 0 / 0 / 0 |
| direct-wheel-a | 59497 | 07:40:06 | 23.61 | 42.97 / 62.87 / 125.10 ms | 294/316 | 720 / 354 | 53.72 Hz | 56.65 / 11.27 ms | 13.3840 s | 1,030,914,048 B | 6.47→6.10 | 0 / 0 / 0 |
| direct-wheel-b | 60569 | 07:40:49 | 23.59 | 40.71 / 74.78 / 135.00 ms | 292/313 | 720 / 353 | 54.19 Hz | 58.64 / 4.82 ms | 13.2686 s | 1,058,340,864 B | 6.10→6.98 | 0 / 0 / 0 |
| control-wheel-b | 62229 | 07:41:32 | 16.29 | 64.48 / 96.83 / 159.45 ms | 202/218 | 720 / 243 | 53.74 Hz | 78.62 / 164.81 ms | 13.3801 s | 1,031,061,504 B | 6.98→7.91 | 0 / 0 / 0 |

Publication rates moved in opposite directions across pairs.
The logged responsive-selection work occurred before input.
The two modes matched all four references covering viewport
and font-relative sizes, same-size SVG source changes, and live
selection between subtrees. All 12 generated PNGs matched.
The screenshot drivers and guards exited 0 at 178,061,312 B
and 178,847,744 B peak RSS.

### Settled footprint and first complete load

The six fresh launches sampled process-tree physical footprint
every 50 ms. The settled statistic is the median of the final
three seconds of the 12-second window following the fixed
22-second content audit. Brave used a native window at the
same viewport and scale and passed the same document, text,
font and image checks. Browser and runtime hashes were pinned
throughout. The 18-CPU host also ran a managed build.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| control-a | 66908 | 07:43:04 | 22.20 s | 382,062,240 B | 857,837,336 B | 56 | 9.34→9.05 | 0 |
| direct-a | 68375 | 07:43:39 | 22.19 s | 393,678,496 B | 860,426,608 B | 53 | 9.05→8.56 | 0 |
| brave-a | 70076 | 07:44:14 | 22.01 s | 328,720,328 B | 844,734,408 B | 52 | 8.56→8.68 | 0 |
| direct-b | 71650 | 07:44:49 | 22.20 s | 391,483,040 B | 847,761,080 B | 52 | 8.68→7.54 | 0 |
| control-b | 72709 | 07:45:23 | 22.17 s | 402,083,464 B | 875,204,280 B | 52 | 7.54→6.16 | 0 |
| brave-b | 73474 | 07:45:58 | 22.01 s | 323,609,000 B | 830,890,384 B | 53 | 6.16→5.22 | 0 |

The direct-path median was 392,580,768 B. The previous
path's median was 392,072,852 B. The direct run was 11,616,256 B
higher in the first pair and 10,600,424 B lower in the second.
Both direct runs exceeded the contemporary Brave median of
326,164,664 B. The driver and guard exited 0 at 1,416,396,800 B
peak RSS. The fixture and live route counters establish the
temporary work removed. The settled comparisons varied across pairs.

Two more fresh direct-path launches requested the full audit
every 250 ms. They passed the same content and response checks.

| Launch | PID | Start MSK | First full audit | Sampled startup peak | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| ready-a | 74324 | 07:46:34 | 7.42 s | 889,901,448 B | 5.22→5.21 | 0 |
| ready-b | 74481 | 07:46:42 | 6.70 s | 874,844,528 B | 5.21→5.25 | 0 |

The readiness driver and guard exited 0 at 826,720,256 B peak RSS.

## Reclaimable idle leaf raster cache

Two map diagnostics ran the installed `36281047a` bundle
before the plain-source publication. Both passed the full audit.
The normal launch reported 12,580,706 B of leaf-cache contents
at the 512th lookup. Disabling the cache reduced dirty small
malloc mappings from 33.8 MiB to 20.5 MiB. Dirty untagged
mappings grew from 248.9 MiB to 261.8 MiB, and observed
settled footprint rose from 399,052,472 B to 413,175,408 B.
The normal and disabled launches were PIDs 43321 and 45264,
at 07:31:42 and 07:32:17 MSK, with sampled startup peaks
of 873,090,624 B and 849,579,632 B. One-minute loads were
8.27→8.33 and 8.33→7.35. Both browser and mapping exits
were 0. The driver and 3 GiB guard exited 0 at 839,925,760 B
peak RSS.

A separate library verified the executing Mach-O UUID, writable
symbol ranges, and compiled 24-byte cache-entry layout. It
ran once on the main queue after 26 seconds. The control
observed 21,615,840 B in 120 entries and unchanged main-process
footprint of 402,230,896 B. The release run observed
14,334,002 B in 79 entries and freed them. The default malloc
zone reported zero bytes relieved, and footprint changed
from 399,986,336 B to 399,855,264 B during the call.
PIDs 52811 and 53878 started at 07:36:45 and 07:37:20 MSK.
Both audits, browsers, mapping commands, driver and guard
exited 0 at 867,057,664 B peak guard RSS. Both diagnostic
launches retained JavaScriptCore, the full patch and matched
resource hashes. Ordinary heap frees left most pages charged.

Commit `026a325e0` uses one lazily allocated purgeable
mapping for the cache's key and pixel payloads. The existing
32 MiB ceiling includes overwritten slots until the cache is
cleared at capacity. The native idle graphics callback can
mark the payload volatile. The next lookup restores its
previous state and either reads the retained result or clears
the slots and redraws if the system reclaimed the pages. A
mapping allocation failure falls back to the ordinary heap.
`VOX_KEEP_IDLE_LEAF_RASTERS_RESIDENT=1` selects that previous
heap cache for matched checks.

A C fixture stored 12,648,448 B of key and result payload.
The mapped mode reached 14,188,904 B physical footprint
and fell to 1,540,456 B when parked. Resuming preserved every
tested pixel and restored the active footprint. The heap
fixture had 15,253,888 B before and after idle. The compiler,
fixtures and guards exited 0. The C preallocation Metal
suite also checked exact pixels across an idle cache hit and
a redraw after forced eviction, with row padding preserved.
Its compile guard exited 0 at 791,707,648 B peak RSS.
Both native modes and guards exited 0 at 31,637,504 B and
1,425,408 B peak sampled RSS.

The managed single-unit C `-prod` build from receipt
`20261127-074224-a655e15c` published `5e2cebe81`, which includes
both changes above. Its executable SHA-256 was
`998837f39507efdb8c06cfb4397210b8f6462891e5eb945d3375f706632a562c`
and UUID `B515C711-A802-354C-9A96-2D1AFE21E264`. Build and
headless smoke guards exited 0 at 7,660,355,584 B and
41,713,664 B peak RSS.

During a separate audited 240-event trace, the native idle
callback parked 14,334,002 B of live cache payload before input.
PID 76106 started at 07:48:21 MSK, used the verified title,
viewport, complete patch and resource checks, and exited 0
with the driver and guard. The guard peaked at 969,752,576 B
RSS and one-minute load was 5.72→7.16.

The unprofiled pairs used the established 720-event native
wheel protocol and matching-title settle interval. The heap
control used the same executable and kept the direct image
source path active. The endpoints and content checks match
the plain-source trials.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| heap-wheel-a | 77288 | 07:48:53 | 24.60 | 41.61 / 61.37 / 125.19 ms | 301/321 | 720 / 358 | 55.09 Hz | 57.66 / 8.28 ms | 13.0509 s | 1,047,560,192 B | 6.98→6.48 | 0 / 0 / 0 |
| cache-wheel-a | 78733 | 07:49:33 | 24.29 | 41.26 / 61.68 / 137.85 ms | 294/315 | 720 / 353 | 55.45 Hz | 58.48 / 6.82 ms | 12.9671 s | 1,035,649,024 B | 6.36→6.44 | 0 / 0 / 0 |
| cache-wheel-b | 80370 | 07:50:15 | 21.04 | 46.10 / 79.27 / 135.16 ms | 254/277 | 720 / 313 | 54.61 Hz | 63.62 / 8.92 ms | 13.1671 s | 1,035,911,168 B | 6.44→7.14 | 0 / 0 / 0 |
| heap-wheel-b | 81552 | 07:50:58 | 24.20 | 41.63 / 63.08 / 129.13 ms | 291/313 | 720 / 350 | 55.59 Hz | 61.10 / 11.67 ms | 12.9337 s | 1,035,911,168 B | 6.89→5.97 | 0 / 0 / 0 |

The mapped run peaked at 11,911,168 B less guard RSS in pair
A and tied the heap run in pair B. Its scroll publication rate
was lower in both pairs. Both modes passed the four windowed
references. All 12 generated PNGs matched. The drivers and
guards exited 0 at 155,189,248 B peak RSS for the mapped cache
and 155,140,096 B for the heap.

### Settled memory and first complete load

The six fresh launches repeated the earlier scope. Both
Vox modes kept the direct image source path active. All
six complete audits passed. The driver and 3 GiB guard
exited 0 at 1,283,473,408 B peak RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| heap-a | 83865 | 07:52:24 | 22.17 s | 393,940,616 B | 863,588,696 B | 55 | 5.24→5.47 | 0 |
| cache-a | 84546 | 07:52:59 | 22.17 s | 394,645,152 B | 889,213,296 B | 52 | 5.47→4.87 | 0 |
| brave-cache-a | 85183 | 07:53:34 | 22.01 s | 323,477,616 B | 846,209,040 B | 52 | 4.87→5.01 | 0 |
| cache-b | 85911 | 07:54:09 | 22.20 s | 397,954,744 B | 902,468,000 B | 53 | 5.01→5.21 | 0 |
| heap-b | 86650 | 07:54:43 | 22.15 s | 398,905,016 B | 862,408,232 B | 53 | 5.35→5.64 | 0 |
| brave-cache-b | 87692 | 07:55:18 | 22.00 s | 326,607,056 B | 848,797,880 B | 53 | 5.67→5.41 | 0 |

Settled medians were 396,299,948 B for the mapping,
396,422,816 B for the heap, and 325,042,336 B for Brave.
The mapped cache was 704,536 B higher in pair A and
950,272 B lower in pair B. Its sampled launch peak exceeded
the heap by 25,624,600 B and 40,059,768 B, respectively.

The default mode repeated the 250 ms readiness poll. The
driver and guard exited 0 at 811,188,224 B peak RSS.

| Launch | PID | Start MSK | First full audit | Sampled startup peak | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| ready-cache-a | 88530 | 07:55:54 | 7.38 s | 922,931,640 B | 5.38→5.58 | 0 |
| ready-cache-b | 88694 | 07:56:02 | 6.40 s | 909,709,680 B | 5.58→5.41 | 0 |

A separate interposer sampled the main process immediately
before and after the real kernel transition. It verified the
same Mach-O UUID and writable cache symbol ranges. The
14,334,002 B live payload had previously filled the mapped
capacity. Physical footprint fell from 462,098,128 B to
428,592,848 B during the volatile transition, a difference
of 33,505,280 B. PID 89059 started at 07:56:13 MSK, passed
the complete audit, and exited 0 with the mapping tool,
driver and guard. Peak guard RSS was 853,278,720 B and
one-minute load was 5.41→4.94. This diagnostic isolates
what the mapping releases at idle. The uninstrumented
launch cohort had higher startup peaks with effectively
equal settled footprint.

### Restoring heap storage

Commit `5d8096907` restored the six cache and native files
to their prior contents. The restored C preallocation
leaf-region suite passed. Its build and runtime guards
exited 0 at 772,636,672 B and 34,521,088 B peak RSS.

The successful single-unit C `-prod` receipt
`20261127-080012-6067562f` published `39dc207d8`, including
the restoration and the direct image-source change. This
bundle also contains the shared CSS and Fetch storage work.
Its executable SHA-256 was
`56c7b0010e01a38373d536a484002f60d053f2104dbea0028c7ed3e14e080005`
and UUID `96A163D0-1EDD-3BDC-8A6B-945FB075D9A2`. The compile
and headless smoke guards exited 0 at 7,631,192,064 B
and 32,096,256 B peak RSS.

The restored defaults repeated the full audit and native
wheel schedule in two fresh launches. Both moved over
12,000 CSS pixels before returning to the top.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| final-wheel-a | 98688 | 08:05:22 | 24.31 | 41.50 / 61.42 / 127.60 ms | 293/314 | 720 / 352 | 55.66 Hz | 60.39 / 11.74 ms | 12.9171 s | 1,059,094,528 B | 4.96→4.72 | 0 / 0 / 0 |
| final-wheel-b | 99671 | 08:06:05 | 25.13 | 39.86 / 59.35 / 132.93 ms | 298/320 | 720 / 355 | 56.46 Hz | 73.30 / 5.02 ms | 12.7353 s | 1,038,139,392 B | 4.75→4.91 | 0 / 0 / 0 |

The restored build passed all four references. Its 12 PNGs
matched the earlier captures byte for byte. The driver and
3 GiB guard exited 0 at 155,140,096 B peak RSS.

The final comparison repeated the paired process-tree physical
footprint protocol in Vox, Brave, Brave, Vox order. Both
executables, runtime assets and native libraries were pinned.
Brave 158.1.100.59 reported Chromium 158.0.8127.92. All
four launches passed the complete patch audit.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| final-a | 1179 | 08:07:09 | 22.13 s | 393,834,144 B | 862,375,752 B | 56 | 4.81→4.58 | 0 |
| brave-final-a | 2046 | 08:07:43 | 22.01 s | 319,086,560 B | 823,320,448 B | 56 | 4.58→4.44 | 0 |
| brave-final-b | 2523 | 08:08:18 | 22.01 s | 321,675,280 B | 839,131,104 B | 56 | 4.44→4.64 | 0 |
| final-b | 3041 | 08:08:53 | 22.15 s | 396,906,168 B | 871,550,552 B | 56 | 4.64→4.57 | 0 |

The restored Vox settled median was 395,370,156 B and
Brave's was 320,380,920 B. Vox was 74,989,236 B above Brave.
The driver and guard exited 0 at 1,355,120,640 B peak RSS.
The highest sampled Vox startup footprint in this cohort was
871,550,552 B, and both Vox runs exceeded both Brave runs
in settled footprint and sampled launch peak.

Two more fresh default launches polled the complete audit
every 250 ms with the same content and response-body checks.

| Launch | PID | Start MSK | First full audit | Sampled startup peak | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| ready-final-a | 3832 | 08:09:29 | 7.93 s | 883,462,560 B | 4.57→4.77 | 0 |
| ready-final-b | 4186 | 08:09:37 | 6.43 s | 880,529,128 B | 4.77→4.79 | 0 |

The readiness driver and guard exited 0 at 802,537,472 B peak RSS.

## Custom element names and wrapper index storage

A separate live diagnostic sampled the main-thread V preallocation
blocks at 30 seconds on the restored `39dc207d8` executable above.
The probe checked the Mach-O UUID, the allocator symbol range and the
sealed 80-byte block ABI. It recorded block creation and retirement
by pointer and sampled resident pages with `mincore`. Of 94,623
created blocks, 94,366 had been retired and 257 remained. The probe
recorded zero dropped records, invalid blocks and residency errors.

| Scope | Used cursor bytes | Reserved bytes | Resident bytes | Resident full pages beyond cursor |
| --- | ---: | ---: | ---: | ---: |
| Main document | 172,042,548 | 174,195,914 | 169,836,544 | 786,432 |
| Main-thread base | 43,869,687 | 67,108,864 | 43,122,688 | 0 |

A 4,947,968 B resident document block opened during rune-array name
validation from a compact script binding. A 10,108,928 B resident
base block opened while growing a wrapper reverse index. An opening
stack identifies the request that crossed the capacity boundary.
Later allocations can fill the same block. The diagnostic measured
398,577,288 B settled process-tree footprint and 873,221,912 B
sampled peak. PID 8039 started at 08:13:25 MSK and passed the complete
live audit at 22.31 s. One-minute load was 5.64→5.19 on the 18-CPU
host. The browser, mapping command, driver and guard exited 0.
Peak guard RSS was 1,153,056,768 B.

Commit `db59e0ca2` checks printable ASCII custom element names
byte by byte and uses the rune path for non-ASCII input. The focused
C preallocation test passed in both modes, including Unicode,
reserved name and allocation-bound assertions. The compile and
both runtime guards exited 0. Compile peak RSS was 1,141,964,800 B.
In a separate C preallocation fixture, 4,096 validations covering
`div`, `button`, `span` and `x-item` added 0 B of used arena
storage on each of two byte-path runs and 229,376 B on each of two
rune-path runs. The fixture compile and all four runtime guards
exited 0.

Commit `91686d9bf` gives each native canvas, WebGL, wheel, image
and media wrapper reverse index storage that retires on rebuild and
runtime close. Returned key arrays and strings follow the caller's
allocation scope. The focused merge and identity suites passed in
default, process-storage control and protected-retirement modes.
These checks cover alias order, stale bindings, index removal and
key lifetime after index rebuild and runtime close. The two C
preallocation compile guards peaked at 4,904,828,928 B and
4,065,673,216 B RSS. Both compile guards and all six 3 GiB runtime
guards exited 0.

### Production bundle and live path checks

The single-unit C `-prod` receipt `20261127-082114-34d950a7`
published `91686d9bf`. The sealed inputs include both changes
and the intervening data URL storage change. Executable SHA-256
was `e0364c604cfd020550edd7d8f76246d3618fe54fd845c103b6680705eae2f1ba`,
Mach-O UUID was `8949EBBC-0DD0-3D85-8A11-D85CAA2AAE17`, and
`libVoxAVIF.dylib` SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The production compile and headless smoke guards exited 0 at
7,665,582,080 B and 53,346,304 B peak RSS.

A separate traced run used 240 native precise wheel events,
16 CSS-pixel steps, reversal after 120 events and the established
23-second match-title settle protocol. PID 92198 started at
08:40:02 MSK and passed the complete content and resource checks.
Before the input window it recorded 1,427 ASCII name validations
and five reverse index initializations. Each index was empty at
its first reset. No ASCII checks ran during input. Browser, driver
and 3 GiB guard exited 0 at 935,329,792 B peak guard RSS.
One-minute load was 56.26→46.91 on 18 CPUs. The trace establishes
that the changed paths run on the live page during loading.

### Settled footprint against Brave

Six fresh launches used the same live HTTPS URL, 1024×768 document
viewport at 2× backing scale, fresh private profiles and HTTP caches,
and retained OS filesystem and shader caches. The same-binary control
enabled `VOX_RETAIN_CUSTOM_ELEMENT_NAME_RUNES=1` and
`VOX_RETAIN_PROCESS_ELEMENT_KEY_INDEXES=1`. The current launches used
the new defaults. Brave 158.1.100.59 reported Chromium 158.0.8127.92.
The pinned Brave executable SHA-256 was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and the active framework SHA-256 was
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.

All launches verified the full patch text digest, 133 loaded images,
fonts and visible browsing state. Vox also checked an initialized
JavaScriptCore context and all seven large response-body hashes.
Physical footprint was sampled every 50 ms from process spawn,
including browser-owned descendants. After the audit and a further
12 seconds, the median of the last three seconds supplied the settled
figure. The driver and 3 GiB guard exited 0 at 1,157,169,152 B peak RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| legacy-a | 94486 | 08:40:43 | 22.38 s | 386,551,408 B | 860,393,840 B | 57 | 47.80→44.40 | 0 |
| current-a | 97115 | 08:41:19 | 22.57 s | 383,749,840 B | 848,645,960 B | 57 | 44.40→50.16 | 0 |
| brave-a | 98841 | 08:41:55 | 22.01 s | 373,203,008 B | 826,482,656 B | 57 | 48.46→45.43 | 0 |
| current-b | 537 | 08:42:31 | 22.33 s | 388,796,088 B | 864,391,608 B | 57 | 44.36→37.07 | 0 |
| legacy-b | 3633 | 08:43:07 | 22.34 s | 385,011,360 B | 866,226,568 B | 57 | 37.07→38.96 | 0 |
| brave-b | 6259 | 08:43:46 | 22.01 s | 376,938,464 B | 834,789,248 B | 57 | 39.77→46.19 | 0 |

The current Vox median was 386,272,964 B, versus 385,781,384 B
for the same-binary control and 375,070,736 B for Brave. Vox exceeded
Brave by 11,202,228 B in settled median and both current startup
peaks exceeded both Brave peaks. The changes reduced the observed
launch peak by 11,747,880 B in pair A and 1,834,960 B in pair B.
Settled memory fell by 2,801,568 B in pair A and rose by 3,784,728 B
in pair B. One-minute host load ranged from 37 to 50 on the 18-CPU
host. The higher Brave footprint in this cohort accounts for much
of the smaller gap compared with the earlier lower-contention
measurements. The same-binary pairs leave settled RAM savings
unestablished.

### Native scrolling and first complete load

The four unprofiled launches repeated the same-binary control
and current modes on the live page. Each used 720 native precise
wheel events, 16 CSS-pixel steps, a reversal after 360 events and
23 seconds with the matching title. All four completed the input,
full content audit and seven response hashes. Scroll position moved
roughly 12,000 CSS pixels before returning within 0.5 px of the top.
Throughput counts scroll changes in completed native layer
installations over the full first-to-last input interval. Display
scanout has a separate measurement boundary.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| legacy-wheel-a | 9476 | 08:44:36 | 6.26 | 154.60 / 231.80 / 336.07 ms | 103/103 | 720 / 107 | 43.70 Hz | 167.95 / 248.02 ms | 16.4524 s | 1,024,704,512 B | 48.97→50.21 | 0 / 0 / 0 |
| current-wheel-a | 12161 | 08:45:27 | 7.49 | 135.27 / 203.77 / 328.95 ms | 114/117 | 720 / 121 | 46.01 Hz | 143.92 / 254.19 ms | 15.6255 s | 1,003,372,544 B | 48.51→46.46 | 0 / 0 / 0 |
| current-wheel-b | 14969 | 08:46:18 | 13.80 | 74.49 / 106.62 / 230.20 ms | 182/190 | 720 / 210 | 52.22 Hz | 155.89 / 170.73 ms | 13.7696 s | 1,028,620,288 B | 46.50→38.62 | 0 / 0 / 0 |
| legacy-wheel-b | 17127 | 08:47:02 | 12.63 | 74.07 / 168.77 / 187.07 ms | 166/180 | 720 / 202 | 50.45 Hz | 82.80 / 189.39 ms | 14.2504 s | 1,024,114,688 B | 36.32→25.71 | 0 / 0 / 0 |

Both control rates varied with host contention. More than 92%
of the measured intervals missed 16.67 ms in every launch.
The trace exercised the changed paths during loading. These
wheel pairs leave a causal scrolling gain unresolved.

Two fresh current launches polled the complete content audit
at 250 ms intervals. Both verified the same patch text, image,
font, runtime and response-body checks. The driver and guard
exited 0 at 806,977,536 B peak RSS.

| Launch | PID | Start MSK | First full audit | Sampled startup peak | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| ready-a | 18824 | 08:47:46 | 9.51 s | 879,661,544 B | 24.78→23.87 | 0 |
| ready-b | 19382 | 08:47:56 | 6.82 s | 881,709,496 B | 23.87→23.00 | 0 |

### Reference pixels

The current and control modes passed six 800×600 upstream
references with zero differing pixels. They covered same-size
SVG image source replacement, inherited style changes for hidden
paint servers, fallback for non-paint-server URLs, SVG and HTML ID
collisions, and live selection across subtrees. All 18 generated
PNG hashes matched across modes. Both screenshot drivers and guards
exited 0 at 168,951,808 B and 162,906,112 B peak RSS, respectively.

### Runtime retirement and resident blocks

A separate fresh launch exercised ordinary application close.
It released five wrapper reverse indexes with 1,311 B, 1,311 B,
44,068 B, 1,311 B and 377,188 B of used arena storage. PID 27344
started at 08:49:47 MSK, passed the full audit at 22.35 s,
settled at 394,612,384 B and had an observed peak of
868,585,840 B. The browser, driver and guard exited 0 at
859,799,552 B peak guard RSS. Host load was 42.37→46.46.

The published bundle also repeated the 30-second allocator
diagnostic with a fresh launch and matching Mach-O UUID and
allocator ABI. It recorded 91,841 creations, 91,614 retirements
and 227 live blocks with zero rejected records, invalid headers
or failed residency checks. Across those blocks, 226,377,728 B
were resident. The main document held 166,903,808 B resident and
the main-thread base held 41,418,752 B. The preceding diagnostic
had 236,912,640 B across all blocks. These app launches used
different builds and host loads. The same-binary memory pairs
above provide the comparison for the two changes.

PID 31232 started at 08:50:31 MSK and passed the audit at
22.47 s. It settled at 391,925,432 B and had an observed peak
of 865,653,224 B. The browser, mapping command, driver and
guard exited 0 at 1,143,406,592 B peak guard RSS. One-minute
load was 45.41→55.34. The mapping reported 106.1 MiB of dirty
WebKit Malloc.

## Reusing unchanged backdrop pixels in the leaf cache

A read-only probe sampled the active leaf cache on the main queue at
25 and 32 seconds. It matched the loaded `91686d9bf` Mach-O UUID
and checked the writable symbol addresses and sealed 24-byte entry
layout. The first launch observed 78 entries holding 7,074,004 B
of keys and 7,042,192 B of pixels at both snapshots. Their sum
matched the cache byte counter. The seven large response hashes and
complete 1024×768, 2× patch audit matched the earlier measurements.

The probe estimated lossless LZ4 sizes with each key and result
compressed independently. It left parts below 4,096 B or with less
than one-eighth savings raw. This reduced the estimated payload
from 14,116,196 B to 5,448,655 B. Commit `4ef6c44f4` exercised
this format in the actual cache. The focused C preallocation leaf
suite passed in both modes at 32,079,872 B and 3,588,096 B peak
guard RSS. The successful compile peaked at 749,731,840 B.
An earlier compile lacked the staged font runtime and exited 1.

A separate fixture replayed the observed entries into an isolated
cache using the canonical storage functions. Each snapshot ran
raw, candidate, candidate, raw. It checked every key and output
byte before the timing loop, then timed 16 scans of every entry
using thread CPU time. Every lookup succeeded. This comparison
measures storage operations, with page loading and native frame
publication outside the timing window.

| Cache format | Entries | Raw / stored payload | Store CPU time | Lookups | Lookup CPU time | Paired raw store / lookup CPU time |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| LZ4 keys and results | 78 | 14,116,196 / 5,448,655 B | 26.20–29.52 ms | 1,248 | 153.36–178.39 ms | 1.35–1.56 / 8.31–8.59 ms |
| Uniform 64-byte blocks | 78 | 14,116,196 / 13,838,522 B | 2.62–2.77 ms | 1,248 | 8.69–8.75 ms | 1.40–1.49 / 8.54–8.71 ms |
| Repeated 32-byte blocks | 78 | 14,116,196 / 12,802,263 B | 3.72–3.93 ms | 1,248 | 12.38–13.15 ms | 1.28–1.45 / 7.49–7.68 ms |
| Changed 64-byte blocks against backdrop | 79 | 14,334,002 / 10,583,153 B | 0.75–0.88 ms | 1,264 | 5.22–5.28 ms | 0.68–0.99 / 4.37–4.51 ms |

The LZ4 CPU cost was substantially higher. The two repeated-block
experiments saved less storage. Commit `575561c2e` keeps exact
keys and stores only the changed blocks of an eligible result.
An unchanged block is reconstructed from the matching backdrop
in that key. A partial last block is stored verbatim. Results
under 4,096 B, without a backdrop, or with insufficient savings
stay raw. Cache eligibility and eviction still use the original
32 MiB logical byte budget. `VOX_RETAIN_RAW_LEAF_RASTER_CACHE=1`
selects raw storage in the same executable.

The final fixture saved 3,750,849 B of retained payload. It uses
a shared 512 KiB work area whose pages are touched as needed.
The figure measures stored allocation sizes. Whole-process
footprint also includes cache metadata and allocator behavior.
The focused leaf suite passed in final candidate and raw modes,
including equal-hash key collisions, a partial final block, raw
fallback, replacement, cache accounting and exact rendered pixels.
The compile and runtime guards exited 0 at 715,685,888 B,
28,934,144 B and 3,555,328 B peak RSS.

| Diagnostic | PID | Start MSK | Full audit | Settled footprint | Sampled peak | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Cache inventory | 61597 | 08:57:50 | 22.50 s | 387,944,096 B | 857,919,760 B | 1,137,246,208 B | 89.77→87.30 |
| LZ4 replay | 79479 | 09:02:51 | 22.50 s | 390,024,864 B | 859,787,104 B | 1,107,804,160 B | 77.06→77.06 |
| Uniform blocks replay | 91938 | 09:05:42 | 22.47 s | 398,724,792 B | 875,859,808 B | 1,145,700,352 B | 65.55→57.39 |
| Repeated blocks replay | 97544 | 09:07:18 | 22.50 s | 387,911,328 B | 859,279,800 B | 1,131,839,488 B | 48.82→38.14 |
| Backdrop inventory | 2016 | 09:08:48 | 22.36 s | 390,680,248 B | 858,034,016 B | 1,130,463,232 B | 25.85→19.85 |
| Changed blocks replay | 8117 | 09:11:33 | 22.33 s | 398,659,256 B | 872,075,656 B | 1,144,504,320 B | 8.47→7.10 |

All six diagnostic browser, driver and 3 GiB guard exits were 0.
The preceding bundle supplied every sampled cache payload. The
isolated replays add allocations to that process. Their footprint
columns document the diagnostic launches.

### Fresh observations of the installed browser

The installed `91686d9bf` bundle repeated the process-tree
comparison after host load fell. The browser inputs, viewport,
direct HTTPS route, cache policy, audit and sampling window
match the preceding comparison. Its executable SHA-256
was `e0364c604cfd020550edd7d8f76246d3618fe54fd845c103b6680705eae2f1ba`.
Brave 158.1.100.59 used the same executable and framework
hashes listed above. All four complete page audits passed.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| vox-low-a | 10259 | 09:13:03 | 22.17 s | 394,317,496 B | 867,635,016 B | 56 | 7.62→6.87 | 0 |
| brave-low-a | 11069 | 09:13:38 | 22.01 s | 374,251,368 B | 848,715,528 B | 56 | 6.87→5.86 | 0 |
| brave-low-b | 11821 | 09:14:13 | 22.01 s | 361,570,080 B | 856,760,048 B | 56 | 5.86→7.98 | 0 |
| vox-low-b | 12485 | 09:14:47 | 22.18 s | 400,019,080 B | 861,130,976 B | 55 | 7.98→8.25 | 0 |

The median settled footprint was 397,168,288 B for Vox
and 367,910,724 B for Brave, a gap of 29,257,564 B.
Both Vox launch peaks also exceeded both Brave peaks.
The driver and 3 GiB guard exited 0 at 1,392,558,080 B peak RSS.

Two fresh launches of the installed bundle repeated 720 native
precise wheel events, delta 16, reversal at 360 and 23 seconds
of matching-title settle. Both passed the full document and
seven response-body audits and moved over 12,000 CSS pixels.
Rates count completed native layer installations with a scroll
change over the first-to-last input interval.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| baseline-wheel-a | 14390 | 09:15:59 | 21.37 | 48.37 / 70.47 / 159.23 ms | 266/286 | 720 / 319 | 53.71 Hz | 62.68 / 4.70 ms | 13.3856 s | 1,054,015,488 B | 6.58→5.73 | 0 / 0 / 0 |
| baseline-wheel-b | 15311 | 09:16:43 | 16.73 | 61.31 / 95.43 / 150.44 ms | 201/222 | 720 / 249 | 54.20 Hz | 77.69 / 172.09 ms | 13.2659 s | 1,019,740,160 B | 6.00→6.69 | 0 / 0 / 0 |

An earlier diagnostic wheel run on the same executable logged
cache hits and stores every 256 lookups. The log before input
reported 101 hits and 922 stores. The next sample, during input,
reported 106 hits and 1,173 stores. The counter interval included
some loading and settle work. PID 86667 started at 09:04:32 MSK,
completed 240 inputs and 73 publications, and passed the content
audit. Browser, driver and guard exited 0 at 1,004,191,744 B
peak guard RSS. Host load was 73.03→75.89.

Two production attempts exhausted space on the
production volume while sealing their inputs. Receipt
`20261127-091200-6e50a9fe` could not write a frozen HarfBuzz
archive and receipt `20261127-091502-e204ce0d` exhausted
disk space while opening preprocessed C. Both exited 1.
The installed bundle supplied the baseline and diagnostic data.

### Compressed production staging and additional checks

With compressed staging, the managed single-unit C `-prod`
build sealed the inputs and published `911780419` from
receipt `20261127-091906-4d3af7af`. The sealed C contains the
changed-block implementation from `575561c2e`. Executable
SHA-256 was
`e36d6c3bb8bcd6ff8835ecaa074e6e61a09d4780c4ebac2dc9719f7c7acfd38d`
and UUID was `3FF0E47C-2EEF-3257-966D-AA183FF90C70`. The
`libVoxAVIF.dylib` hash matched the earlier bundle. The
production build and headless smoke guards exited 0 at
7,652,999,168 B and 102,187,008 B peak RSS.

An additional focused C check ran 384 cases with address and
undefined behavior sanitizers. It varied pixel length and backdrop
offset across the minimum-size boundary and up to the entry budget,
including invalid offsets and forced hash collisions. Each result
matched its original bytes and preserved surrounding guards. Both
commands and the 3 GiB guard exited 0 at 2,605,056 B sampled peak RSS.

The preceding bundle also provided a read-only Metal leaf target
inventory. At 32 seconds the four retained color targets had
dimensions 216×14, 196×14, 144×14 and 34×32, with 35,488 B of
nominal BGRA8 pixel data. The pool recorded 704 reuses and 94
creations. This calculation covers the color data. Native storage
alignment, depth targets and driver overhead have separate costs.
PID 18928 started at 09:20:13 MSK and passed the full audit at
22.36 s, settled at 393,793,208 B and peaked at 858,263,872 B.
The browser, driver and guard exited 0 at 1,122,467,840 B peak
guard RSS. One-minute load was 7.51→9.19.

### Published cache activity

A separate normal window with leaf-cache counters enabled
validated the full live patch and all seven response-body hashes.
The trace reported logical and stored payload pairs of
33,074,834 / 24,437,894 B and 9,659,538 / 6,886,353 B.
Those observations show 8,636,940 B and 2,773,185 B less
payload, respectively. PID 26595 started at 09:25:41 MSK,
passed the audit at 22.24 s, settled at 394,153,632 B and
peaked at 864,670,064 B. Browser, driver and 3 GiB guard
exited 0 at 810,041,344 B peak RSS, with one-minute host
load 7.41→7.87.

### Paired settled footprint and startup peaks

The six fresh launches used the same live page, viewport, direct
HTTPS, private profile, cache policy, complete audits and
process-tree sampling window. Vox's raw control set
`VOX_RETAIN_RAW_LEAF_RASTER_CACHE=1` on the published executable.
Brave used the same pinned 158.1.100.59 build. All content audits,
Vox resource hashes, and browser, driver and guard exits passed.
Peak guard RSS was 1,364,623,360 B.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| raw-a | 27128 | 09:26:17 | 22.18 s | 391,155,408 B | 863,915,584 B | 55 | 7.56→5.77 | 0 |
| packed-a | 27550 | 09:26:52 | 22.13 s | 390,270,600 B | 865,816,272 B | 54 | 5.77→5.13 | 0 |
| brave-new-a | 28176 | 09:27:27 | 22.01 s | 323,755,808 B | 849,485,600 B | 56 | 5.20→4.67 | 0 |
| packed-b | 28630 | 09:28:02 | 22.18 s | 398,085,720 B | 862,720,248 B | 55 | 4.67→4.88 | 0 |
| raw-b | 29205 | 09:28:36 | 22.16 s | 393,793,256 B | 862,703,480 B | 55 | 4.88→4.73 | 0 |
| brave-new-b | 29875 | 09:29:11 | 22.01 s | 355,377,264 B | 824,402,008 B | 55 | 4.73→4.48 | 0 |

Settled medians were 394,178,160 B for packed Vox, 392,474,332 B
for its raw control and 339,566,536 B for Brave. The current
Vox median exceeded Brave's by 54,611,624 B. Both packed peaks
exceeded both Brave peaks. Within the matched Vox pairs, the
settled differences were −884,808 B and +4,292,464 B. Sampled
peaks rose by 1,900,688 B and 16,768 B. The live cache retains
fewer payload bytes. These pairs leave a whole-process footprint
improvement unestablished.

### Paired native scrolling and reference pixels

The published executable ran both storage modes with 720
native precise wheel events, delta 16, reversal at 360 and
23 seconds of matching-title settle. Full patch and resource
audits passed in all four launches. The document moved over
12,000 CSS pixels and returned to the top in every run.
The measured endpoint was completed native layer installation.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser / driver / guard |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| raw-wheel-a | 30526 | 09:29:48 | 19.55 | 53.65 / 75.98 / 147.32 ms | 237/260 | 720 / 292 | 54.06 Hz | 72.22 / 7.92 ms | 13.3006 s | 1,045,233,664 B | 4.52→5.75 | 0 / 0 / 0 |
| packed-wheel-a | 31065 | 09:30:30 | 23.41 | 42.01 / 66.19 / 143.49 ms | 291/313 | 720 / 353 | 53.78 Hz | 60.70 / 8.46 ms | 13.3686 s | 1,034,469,376 B | 5.75→5.58 | 0 / 0 / 0 |
| packed-wheel-b | 31599 | 09:31:12 | 19.09 | 53.39 / 81.58 / 147.58 ms | 232/253 | 720 / 283 | 54.25 Hz | 68.03 / 0.22 ms | 13.2543 s | 1,030,799,360 B | 5.54→6.18 | 0 / 0 / 0 |
| raw-wheel-b | 32163 | 09:31:56 | 23.79 | 42.68 / 64.04 / 134.05 ms | 294/316 | 720 / 352 | 54.13 Hz | 62.18 / 10.81 ms | 13.2838 s | 1,056,309,248 B | 6.18→5.01 | 0 / 0 / 0 |

The packed runs used 10,764,288 B and 25,509,888 B less
peak guard RSS. That metric covers the browser and its launch
harness over the wheel trial. The publication rate improved
in pair A and fell in pair B. About 91–93% of scroll intervals
missed the 16.67 ms budget in both modes. The paired measurements
leave a scrolling speed improvement unresolved.

Both storage modes passed the six 800×600 SVG and selection
references listed above with zero differing pixels. All 18
PNG hashes matched across modes. The packed and raw screenshot
drivers and guards exited 0 at 179,519,488 B and 153,714,688 B
peak RSS.

### First complete load

Two fresh packed launches polled the complete content audit
every 250 ms. Both verified the same patch text, runtime,
images, fonts and seven response hashes. The driver and guard
exited 0 at 787,709,952 B peak RSS.

| Launch | PID | Start MSK | First full audit | Sampled startup peak | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| ready-a | 34918 | 09:33:46 | 7.16 s | 872,911,216 B | 6.73→6.24 | 0 |
| ready-b | 35009 | 09:33:53 | 6.42 s | 863,818,096 B | 6.24→6.14 | 0 |

### Memory mapping after readiness

A separate raw launch at 09:34:02 MSK, PID 35112, audited
at 22.15 s and settled at 380,374,664 B with an 851,988,824 B
sampled peak. Its browser and mapping command exited 0.
The packed launch at 09:34:37 MSK, PID 35605, still reported
fonts loading at the 22-second audit. Its browser exited 0,
and the driver and guard exited 1 at 2,442,674,176 B peak
RSS. That diagnostic pair was incomplete.

The repeat used a 26-second audit delay and observed a further
12 seconds before mapping. Both launches passed the full audit
and the seven response hashes. The browsers, mapping commands,
driver and guard exited 0 at 852,164,608 B peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Dirty small malloc | Dirty WebKit Malloc | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| packed-r2-map | 36222 | 09:35:49 | 26.16 s | 393,989,864 B | 865,669,536 B | 31.5 MiB | 107.5 MiB | 4.97→4.47 |
| raw-r2-map | 36847 | 09:36:28 | 26.13 s | 397,627,088 B | 858,558,664 B | 41.4 MiB | 107.8 MiB | 4.47→5.82 |

The packed snapshot had 9.9 MiB less dirty small malloc and
3,637,224 B less settled process-tree footprint. The paired
unprofiled launches above varied in both directions. The
mapping and wheel observations support retaining the packed
representation, while the goal of lower page RAM than Brave
remains open.

## Direct cache row copies and reload retention

`2d8da6a14` moves padded-row copies into the native leaf raster
cache. A miss leaves the caller's buffer untouched without
allocating a packed image in the V arena. A hit writes only
pixel bytes, and stores use the existing bounded compression
workspace. `VOX_RETAIN_PADDED_LEAF_PACKING=1` selects the old
staging path on the same executable.

The focused `ggshape/leaf_region_darwin_test.v` checks ran in
the C preallocation build with the default, legacy staging
and raw cache settings. They covered exact decoded pixels,
untouched padding and miss buffers, and reuse between tight
and padded rows. The 128 fetch-and-store cycles allocated
less than 4,096 B in the direct-row arena and at least
1,520,640 B with legacy staging. Compiler, tests and guards
exited 0. Peak guard RSS was 731,217,920 B for compilation
and 28,868,608 B, 360,448 B and 1,130,496 B for the three
test executions.

The shared single-unit C `-prod` build containing the change
was published as receipt `20261127-094600-2b4f9204`, Mach-O
UUID `32149C5C-E877-3EFD-AAAF-09DFA26A0080`, executable SHA-256
`3c2c228509b4b04d1ee55766ed434b4c41c2faa372b9858b4d5ca463532ed71f`.
The wheel runs pinned `libVoxAVIF.dylib` at SHA-256
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`
and `VoxAdblockWorker` at
`9a52066dc188c539e4ad62fd1eb64167bac82cd24bb58b514d9bfd4597f30799`.
The first build attempt ran out of space staging compressed
compiler input. The managed retry completed with exit 0.

### Main-thread stalls on the previous build

The previous receipt `20261127-091906-4d3af7af` ran a separate
12 ms stall diagnostic with 240 native wheel inputs and reversal
after 120. It verified the patch audit, moved the document and
recorded 720 stack samples across 61 slow frames with zero
dropped samples or thread snapshot failures. Metal transfer
or wait functions appeared in 292 samples across 57 frames.
Shadow or blur functions appeared in 291 samples across 56
frames. The categories overlap. One first-frame sample was in
the native JPEG upload or decode path. Leaf cache functions
were absent from these sampled stacks. PID 45384, the driver
and the guard exited 0 at 1,022,427,136 B peak guard RSS.

### Memory across reloads of the same page

Both diagnostics loaded the live page in a fresh private
profile and cache, then called `location.reload()` twice in
the same process. Each phase verified a newly initialized
JavaScriptCore realm and the full 1024×768 scale-2 patch,
including 133 images, loaded fonts and the normalized text
digest. Each observation lasted 12 seconds after the audit,
with the settled sample taken as the median over its last
three seconds. These instrumented reload runs have their own
measurement scope, independent of the fresh-launch Brave
comparison.

| Build and PID | Reloads | First complete audit since launch | Settled footprint | Sampled cumulative peak | Settled samples |
| --- | ---: | ---: | ---: | ---: | ---: |
| Previous, 48434 | 0 | 8.50 s | 448,106,240 B | 874,729,936 B | 57 |
| Previous, 48434 | 1 | 40.12 s | 609,900,112 B | 1,069,177,144 B | 57 |
| Previous, 48434 | 2 | 71.29 s | 706,125,096 B | 1,151,377,136 B | 57 |
| Direct rows, 58683 | 0 | 9.44 s | 454,840,016 B | 880,038,328 B | 58 |
| Direct rows, 58683 | 1 | 40.73 s | 630,969,912 B | 1,053,710,576 B | 58 |
| Direct rows, 58683 | 2 | 71.48 s | 704,634,128 B | 1,152,867,792 B | 57 |

The native wrapper diagnostics reported releasing the outgoing
wrapper indexes at both replacements. The second launch also
tracked allocator blocks on the main thread. The probe matched
the executable UUID, allocator symbol range and sealed C record
layouts. Every phase reconciled creations, frees and live
blocks with zero dropped records or residency errors.

| Reloads | Live blocks | Live resident | Main base arena resident | Largest document scope resident | Free block pool resident |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 0 | 266 | 295,157,760 B | 97,730,560 B | 169,590,784 B | 5,701,632 B |
| 1 | 264 | 400,883,712 B | 206,962,688 B | 174,686,208 B | 5,718,016 B |
| 2 | 294 | 521,453,568 B | 316,997,632 B | 171,655,168 B | 5,603,328 B |

Each replacement released the previous large document scope.
The base arena held 219,267,072 B more resident memory after
two reloads. Separate `vmmap` snapshots found WebKit Malloc
dirty memory increased from 107.0 to 142.8 MiB after two
reloads. Resident pages and physical footprint use different
accounting. Both browsers, mapping commands, drivers and guards
exited 0. The guards sampled peaks of 1,165,492,224 B and
1,205,813,248 B. The new trace started at 09:54:47 MSK on an
18-CPU host with one-minute load 6.64.

A repeat recorded the allocation that triggered each base block
growth. It checked the sealed C layout, exact allocator call
site, arm64 register assignments and executable UUID. Of 20
base growth stacks, 17 originated in capture audit collection.
The other three came from event-target binding, fetch cache
publication and XHR body delivery. The capture origins included
element snapshots, other audit records and text digests.
This identifies a measurement cost in the repeated audit runs.
The instruments observed growth boundaries for the base arena,
which also contains allocations from other call paths.
The repeat's base resident values were 92,405,760 B,
203,177,984 B and 318,865,408 B. PID 68845, both mapping
commands, the driver and guard exited 0. Peak guard RSS was
1,318,551,552 B.

The on-demand control left the audit path unset between phases.
It requested an audit for each completed realm and switched it
off once the report was written. The first attempt reached a
partial page with eight images and could not satisfy the full
audit. Its browser exited 0 and its driver and guard exited 1
at 685,735,936 B peak RSS.

The next launch, PID 77375 at 10:06:44 MSK, passed all three
full audits and matched all seven known large patch response
hashes. Its browser, driver, two mapping commands and guard
exited 0. The guard sampled 987,889,664 B peak RSS. One-minute
host load was 7.18→13.09. Focused compilation overlapped this
diagnostic.

| Reloads | Complete audit since launch | Settled footprint | Sampled cumulative peak | Settled samples | Base arena resident | Largest document scope resident |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0 | 12.79 s | 395,054,848 B | 867,226,088 B | 56 | 40,910,848 B | 167,608,320 B |
| 1 | 39.82 s | 455,054,832 B | 954,046,680 B | 57 | 67,141,632 B | 169,803,776 B |
| 2 | 72.03 s | 514,956,440 B | 971,661,232 B | 58 | 85,442,560 B | 199,229,440 B |

The on-demand run retained 119,901,592 B more process-tree
footprint after two reloads, with 44,531,712 B more resident
in the base arena. The mapping snapshots found dirty WebKit
Malloc increased from 106.0 to 141.8 MiB. This lighter
diagnostic confirms residual memory growth with the continuous
audit overhead removed.

PID 80992 repeated the on-demand protocol with base growth
stacks. Settled footprint was 397,823,696 B, 529,028,640 B
and 431,774,872 B. Main base arena residency rose from
43,204,608 B to 68,386,816 B and then 93,143,040 B. Its five
base-block growth stacks included the GPU startup, an event
binding, one audit, an XHR body append and a 1,648,922 B copy
from the disk cache while installing a script-inserted sheet.
The browser, driver, mappings and guard exited 0. Peak guard
RSS was 1,067,335,680 B. The two on-demand runs retained
different amounts of memory after the second reload.

`6c523a5d6` collects ordinary capture snapshots in scratch
storage after resolving matches, which can populate retained
selector caches. Native error descriptions preserve their
allocation context because coercion can invoke author code.
The focused C preallocation suite exercised cold encoding,
write errors and eight consecutive read-only audits. Those
audits preserved identical text and added less than two
payload lengths to base storage. The second compile and both
runtime checks exited 0, including protected retirement of
snapshot and encoding storage. Their peak RSS values were
7,276,560,384 B, 29,982,720 B and 262,144 B. The first run
could not create test output under `/tmp` on the full root
volume. The successful run used temporary storage selected
through `VTMP`. Automatic production receipt
`20261127-100926-d3d48a1e` ran out of disk space compiling
the helper and left the earlier bundle published.

`2f0e5ec5d` scopes the temporary disk-cache response for a
script-inserted stylesheet through installation. The install
continues to own its stylesheet text and headers. The new
focused case serves a cached 1 MiB stylesheet, verifies the
retained body belongs to the document after the lookup scope
retires, and checks the installed rule applies. The guarded
suite passed normally and with both lookup workspaces protected
after retirement. Compile and runtime peak RSS values were
7,248,478,208 B, 111,673,344 B and 111,017,984 B, with all
three exits 0. An initial build ran out of space while preparing
the shared modules. An earlier test budget covered the complete
stylesheet install and measured unrelated allocations. The
passing case verifies the lookup's ownership boundary.

### Live wheel measurements and reference pixels

The diagnostic and four trials used the direct HTTPS page,
fresh profiles and caches, retained OS caches, a 1024×768
document at scale 2 and a 23-second matching-title settle.
Each trial delivered 720 native precise wheel events, delta 16
with reversal at 360. The endpoint was completed native layer
installation. The cache counters in the diagnostic were zero
for padded-row copies before input. During input they recorded
2,501,104 B each of padded fetch and store staging avoided.

```sh
VOX_TEST_WINDOW=1 sh tools/run_v_tool.sh run_memory_bounded --limit-gib 3 \
  --lock "$job/$trial.lock" --report "$job/$trial-guard.json" -- \
  python3 tools/measure_precise_scroll.py \
  --binary "$PWD/Build/v/Vox.app/Contents/MacOS/Vox" --output "$job/$trial" \
  --url https://www.dota2.com/patches/7.42a --require-title 'Dota Patch Notes - 7.42a' \
  --width 1024 --height 768 --chrome-height 112 --script-policy automatic \
  --settle-seconds 23 --timeout 100 --inputs 720 --input-hz 60 --target-hz 60 \
  --delta 16 --reverse-every 360 \
  --network-policy 'Direct HTTPS, blank private profiles and caches, retained OS caches' \
  --env VOX_NATIVE_OBSERVATION_DELAY_MS=22000 \
  --env "VOX_CAPTURE_AUDIT_CONFIG=$job/config.json" \
  --env "VOX_CAPTURE_AUDIT_PATH=$job/$trial-audit.json"
```

The legacy trials appended `--env VOX_RETAIN_PADDED_LEAF_PACKING=1`.
The diagnostic appended `--env VOX_LEAF_RASTER_CACHE_DIAGNOSTICS=1`.

| Trial | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Actual rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Diagnostic | 60776 | 09:56:34 | 17.55 | 54.30 / 113.24 / 217.75 ms | 218/240 | 720 / 271 | 52.59 Hz | 64.01 / 0.19 ms | 13.6727 s | 1,078,706,176 B | 6.18→7.21 |
| Legacy A | 62238 | 09:57:22 | 18.94 | 53.11 / 82.73 / 139.58 ms | 232/251 | 720 / 284 | 54.25 Hz | 66.29 / 170.92 ms | 13.2524 s | 1,038,090,240 B | 7.21→7.59 |
| Direct A | 63890 | 09:58:07 | 17.43 | 58.10 / 89.75 / 156.74 ms | 212/230 | 720 / 258 | 54.48 Hz | 78.53 / 171.46 ms | 13.1984 s | 1,025,245,184 B | 7.59→7.74 |
| Direct B | 65591 | 09:58:53 | 17.96 | 55.82 / 89.57 / 157.45 ms | 224/243 | 720 / 268 | 53.13 Hz | 77.57 / 10.69 ms | 13.5338 s | 1,033,453,568 B | 7.74→7.78 |
| Legacy B | 67194 | 09:59:39 | 20.47 | 51.43 / 77.04 / 171.43 ms | 241/265 | 720 / 300 | 55.53 Hz | 59.64 / 0.23 ms | 12.9476 s | 1,059,356,672 B | 7.48→6.12 |

Every browser, wheel driver and memory guard exited 0 and
every document audit passed. A separate cache check expected
seven large bodies across the whole cache. The bookmark
request to Engadget added an eighth response. The later three
trials captured and verified all seven known patch hashes
alongside the unrelated response. The diagnostic and first
legacy run retained their document audits and wheel receipts,
with incomplete resource hash evidence. The direct trials
had lower sampled peak guard RSS and fewer scroll publications
per second. Resource verification and host-load differences
leave the effect on publication rate unresolved.

Both row modes passed the same six SVG and selection reference
cases as the previous build. All 18 PNGs matched across modes.
Screenshot drivers and guards exited 0 at 179,666,944 B and
187,383,808 B peak RSS.

### Published stylesheet and capture changes

Receipt `20261127-101536-fef78e18` published the single-unit
C `-prod` build with both changes. The sealed input record
names `4de20bf5f`, which includes `6c523a5d6` and `2f0e5ec5d`.
The executable SHA-256 was
`384750030fdcd11ed4204c9cf7e694d712053ef45fd31b1846f055ae55b040fe`
and the Mach-O UUID was `D393BB37-5903-3C4C-ACA0-C86D5970C799`.
The compile guard exited 0 at 7,655,473,152 B peak RSS.
The production smoke passed DOM mutation, click and wheel routing.

The pair order was Vox, Brave, Brave, Vox. Both browsers
used the live HTTPS page, 1024×768 native viewport at scale 2,
fresh profiles and caches, and retained OS caches. Vox launched
directly with the URL and a native audit at 22 s. Brave opened
a real blank window on the test display, resized the native
viewport, then navigated via CDP. At 22 s it validated the visible
patch in the committed target. All document audits matched the
patch text, 133 complete images and loaded fonts. Vox also
verified JavaScriptCore initialization and the seven known large
patch response hashes. Brave 158.1.100.59 reported Chromium
158.0.8127.92 and retained the executable and framework hashes
reported above.

Physical footprint sampling included the browser and its owned
descendants every 50 ms from process launch. The endpoint was
12 seconds after the complete audit. The settled value uses the
last three seconds. All four browsers, the driver and the 3 GiB
guard exited 0. Peak guard RSS was 1,118,519,296 B.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 119 | 10:21:29 | 22.17 s | 387,305,144 B | 860,786,504 B | 57 | 5.95→6.36 |
| Brave A | 1078 | 10:22:04 | 22.01 s | 371,891,976 B | 850,878,192 B | 57 | 6.36→6.10 |
| Brave B | 2522 | 10:22:38 | 22.01 s | 364,142,872 B | 841,457,896 B | 57 | 6.10→6.78 |
| Vox B | 3812 | 10:23:13 | 22.17 s | 412,782,312 B | 857,263,848 B | 57 | 6.78→7.16 |

The Vox median of 400,043,728 B exceeded Brave's 368,017,424 B
by 32,026,304 B. Both Vox sampled peaks exceeded both measured
Brave peaks. The lower-RAM requirement remains open.

The published build also ran the continuous 250 ms reload
audit. PID 4920 started at 10:23:52 MSK and matched the
complete document, replacement realms and all seven known
large patch responses. The browser, driver, mappings and
guard exited 0 at 994,820,096 B peak guard RSS. One-minute
load was 6.99→7.46.

| Reloads | Complete audit since launch | Settled footprint | Sampled cumulative peak | Base arena resident | Largest document scope resident |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 0 | 7.87 s | 395,595,472 B | 864,866,768 B | 38,240,256 B | 168,312,832 B |
| 1 | 39.58 s | 510,924,272 B | 969,660,656 B | 62,095,360 B | 173,260,800 B |
| 2 | 71.54 s | 497,474,712 B | 980,311,360 B | 84,066,304 B | 199,983,104 B |

The old continuous diagnostic reached 316,997,632 B resident
in the base arena after two reloads. The published result is
close to the earlier on-demand diagnostics. The active
document and WebKit heap still grow across reloads. Dirty
WebKit Malloc rose from 107.6 to 148.0 MiB. The measured
difference covers all changes between the two production
receipts.

### Remaining document allocation sites

PID 8032 recorded block growth stacks on a separate published
launch at 10:25:23 MSK. It used a single audit, verified all
133 images and seven patch body hashes, and settled at
388,517,560 B with an 857,166,288 B sampled peak. The audited
endpoint was at 22.50 s plus the 12-second observation.
The browser, mapping command, driver and guard exited 0 at
1,068,138,496 B peak guard RSS. The probe reported zero dropped
records or residency errors. Of 255 live main-thread blocks,
159 belonged to the largest document scope and represented
170,000,384 resident bytes.

Fifteen of the document blocks representing 16,334,848 resident
bytes opened during device-coordinate style projection. Ten of
these blocks, representing 11,091,968 resident bytes, opened at
the same `array.clone` instruction for pending font faces. The
requests were 8,223 B including allocator overhead. The call
site and field offset were checked against the published
Mach-O and sealed C. Selector parsing and retained declarations
also opened several large groups. A growth stack names the
request that crossed a block's capacity boundary. Other
allocations can occupy the same block.

## Sharing device font projections with pending author faces

`210bdd0cd` shares the physical font projection of a current
FontComputer cascade with its styles. The comparison includes
pending face identities, order and Unicode ranges. Shaping
still consults the live face for loading and fallback visibility.
The existing arena checks keep projections within their source
owner. An invisible fallback created during temporary shaping
now uses the projection's retained storage when that document
owns it. `VOX_RETAIN_UNSHARED_PENDING_LAYOUT_FONTS=1` selects
per-style projections for pending faces in the same executable.

The focused C preallocation tests checked 256 repeated
projections, zoom, fallback visibility, author face expiry,
selected character ranges, mutable font inputs and retired
workspaces. Repeated reuse added less than 4,096 B to the
arena cursor. Compile, default, protected-retirement and legacy
guards exited 0 at 2,451,292,160 B, 4,767,744 B, 229,376 B and
229,376 B sampled peak RSS. The retained-layout fixture initially
expected a separate projection for each style. `227753cab`
checks identity for both modes and preserves the changed-face
invalidation checks. Its rerun compilation and two runtime
guards exited 0 at 2,441,625,600 B, 5,750,784 B and 720,896 B.

The preflight used the earlier published `38475003…` build.
It verified the complete patch and seven large response hashes.
PID 24006 settled at 404,934,352 B. The browser, driver and
guard exited 0 at 776,404,992 B peak guard RSS. Production
work overlapped that check. It verifies the live audit setup.

The inherited shared worker ran out of root-volume space
while generating C in receipts `20261127-103525-d47da376`
and `20261127-103801-34c6065b`. The retry used external scratch
and compact compiler inputs.

### Published build and live memory

Single-unit C `-prod` receipt `20261127-104124-e7e88687`
sealed `227753cab` and published executable SHA-256
`363d4d8196a28ad5d48a05864d869493db2c5c743521840e7365b03b0380fc01`,
UUID `72838EEE-BCEB-379E-B52A-3737A5EEDF32`. The production
compile and headless smoke exited 0 at 7,661,305,856 B and
23,592,960 B peak guard RSS. The Dota and Brave trials pinned
the existing native helper and comparison browser hashes.

The six fresh launches used the same viewport, fresh private
profiles and caches, direct HTTPS, and retained OS caches.
Complete audits at about 22 s verified the text, 133 images,
fonts and normal visible browsing. Vox also verified native
JavaScriptCore and the same seven large patch response hashes.
Process-tree physical footprint was sampled every 50 ms from
launch. The endpoint was 12 seconds after the audit and the
settled result uses the final three seconds. All browsers,
driver and guard exited 0 at 1,092,206,592 B peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Legacy A | 39039 | 10:47:36 | 22.16 s | 387,305,144 B | 855,019,912 B | 57 | 5.91→8.91 |
| Reuse A | 39992 | 10:48:10 | 22.16 s | 375,869,136 B | 852,070,768 B | 57 | 8.75→7.57 |
| Brave A | 41335 | 10:48:45 | 22.01 s | 338,517,912 B | 843,128,704 B | 57 | 7.57→7.26 |
| Reuse B | 42763 | 10:49:19 | 22.16 s | 380,030,672 B | 854,741,312 B | 56 | 7.26→6.69 |
| Legacy B | 44145 | 10:49:54 | 22.15 s | 383,929,992 B | 865,456,496 B | 57 | 6.69→7.23 |
| Brave B | 45488 | 10:50:28 | 22.01 s | 318,955,344 B | 844,144,392 B | 57 | 7.23→7.03 |

Reuse lowered the legacy settled median by 7,667,664 B, from
385,617,568 B to 377,949,904 B. It lowered observed peaks in
both matched Vox pairs. The current Vox median exceeded the
Brave median of 328,736,628 B by 49,213,276 B.

Separate wheel diagnostics verified both modes on the live
page. Before input, the reuse mode shared 1,392 pending
projections and avoided 10,924,032 B of pending-array copies.
It built 26 projections with 188,416 B of copies. Legacy built
1,382 projections with 10,817,536 B of copies. Neither mode
recorded pending projection activity during 240 precise wheel
events. Browser, driver and guard exited 0 in both cases, with
984,170,496 B and 1,033,830,400 B peak guard RSS. The enabled
path affects page preparation on this workload.

### Native wheel trials and reference pixels

The four unprofiled trials used the 720-event command above
with the same 23-second matching-title settle and a reversal
after 360 events. Legacy set `VOX_RETAIN_UNSHARED_PENDING_LAYOUT_FONTS=1`.
All four verified the complete document and the same seven
patch resources. Each browser, driver and guard exited 0.
The endpoint was completed native layer installation.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Legacy A | 50059 | 10:52:25 | 20.15 | 50.64 / 79.24 / 141.58 ms | 248/271 | 720 / 307 | 53.45 Hz | 64.19 / 7.18 ms | 13.4506 s | 1,023,164,416 B | 6.55→7.25 |
| Reuse A | 51471 | 10:53:10 | 20.38 | 49.39 / 77.92 / 136.31 ms | 245/266 | 720 / 300 | 55.09 Hz | 59.62 / 5.57 ms | 13.0509 s | 1,011,613,696 B | 7.39→6.86 |
| Reuse B | 52752 | 10:53:55 | 22.65 | 45.56 / 67.55 / 135.12 ms | 276/299 | 720 / 336 | 54.47 Hz | 55.69 / 12.26 ms | 13.2004 s | 1,057,423,360 B | 6.86→6.31 |
| Legacy B | 53660 | 10:54:41 | 21.36 | 45.27 / 80.34 / 165.40 ms | 263/280 | 720 / 314 | 54.85 Hz | 59.79 / 0.27 ms | 13.1081 s | 1,035,288,576 B | 6.60→6.12 |

About 92% of scroll intervals in both reuse runs missed the
frame budget. The font path stayed idle during the instrumented
input windows, leaving the cause of the wheel-rate variation
unresolved. Both font modes passed six SVG and selection pixel
references with zero differences, and all 18 PNGs matched. The
screenshot drivers and guards exited 0 at 183,058,432 B and
155,877,376 B peak RSS.

### First complete patch audit

Separate fresh launches polled the native audit every 250 ms.
All four verified the same complete document, decoded images,
fonts and patch response hashes. The browser, driver and guard
exits were 0, with 780,189,696 B peak guard RSS.

| Launch | PID | Start MSK | First full audit | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| Legacy A | 56432 | 10:56:32 | 6.65 s | 4.57→4.77 |
| Reuse A | 56650 | 10:56:39 | 9.15 s | 4.77→4.88 |
| Reuse B | 56874 | 10:56:49 | 7.14 s | 4.88→5.49 |
| Legacy B | 57052 | 10:56:56 | 7.49 s | 5.49→5.85 |

The first complete audit took longer in the first reuse pair
and completed sooner in the second. The observed durations
leave a startup speed improvement unestablished.

## Font matching without a full font source record

`ddda32200` resolves family, weight, slope and width for the
font matching key. Full font loading uses the same conversions
and still resolves sources, Unicode ranges and rendering
descriptors. Font registration, removal, completion and display
invalidation use the smaller record. `VOX_RETAIN_FULL_FONT_FACE_KEYS=1`
selects the previous full parse for same-binary comparisons.

The focused C preallocation suite checked CSS-connected and
script-created faces, CSSOM weight changes and invalidation
after a selected face completes. Computing 128 keys consumed
less than half the arena bytes of 128 full descriptor reads
on its CSS fixture. Compilation, default and full-parse tests
exited 0 at 2,438,709,248 B, 19,005,440 B and 409,600 B
peak guard RSS.

The managed retry `20261127-110155-cae00696` sealed
`5c3dc8646`, including this change and other retained-layout
and Fetch changes on master. The single-unit C `-prod`
executable had SHA-256
`7fcab0b759da91658230cb56fe71ca21ec6af9929e7e32eaaa682e318951840d`
and UUID `340EB4AA-CA9C-3314-B6AC-A45B25C3A8E1`. Compilation
and headless smoke exited 0 at 7,655,587,840 B and 23,625,728 B
peak guard RSS. Receipt `20261127-105817-ffb8b67a` had stopped
after the repository inputs changed before C preprocessing.

The live comparison repeated the six-launch memory protocol
above with `VOX_RETAIN_FULL_FONT_FACE_KEYS=1` on the legacy
launches. This paired comparison isolates the matching key
change within the newer executable.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Legacy A | 71009 | 11:07:48 | 22.17 s | 370,052,792 B | 833,474,040 B | 55 | 6.56→7.00 |
| Direct A | 71587 | 11:08:22 | 22.18 s | 366,546,592 B | 833,212,736 B | 56 | 7.00→6.88 |
| Brave A | 72962 | 11:08:56 | 22.01 s | 344,399,744 B | 846,143,408 B | 55 | 6.88→7.53 |
| Direct B | 74156 | 11:09:31 | 22.17 s | 369,807,056 B | 830,378,352 B | 54 | 7.53→7.40 |
| Legacy B | 75159 | 11:10:05 | 22.19 s | 377,327,264 B | 845,189,488 B | 54 | 7.40→7.65 |
| Brave B | 76085 | 11:10:40 | 22.01 s | 372,662,480 B | 852,173,008 B | 53 | 7.65→9.45 |

Vox's settled median fell from 373,690,028 B to 368,176,824 B,
a 5,513,204 B reduction. Both direct-matching peaks were below
both Brave peaks. Brave's settled median was 358,531,112 B,
9,645,712 B below Vox, so the settled memory goal remains open.
All six browsers, driver and guard exited 0. Guard peak RSS
was 988,889,088 B. All document and resource checks passed.

A separate live diagnostic enabled `VOX_FONT_FACE_KEY_DIAGNOSTICS=1`.
It recorded 740 direct keys for CSS-connected faces before input
and zero during 240 precise wheel events. The document and
seven resource hashes matched. Browser PID 77613 started at
11:11:17 MSK. Browser, driver and guard exited 0, with
971,653,120 B peak guard RSS. All six pixel references passed
with zero differences and all 18 PNG hashes matched the prior
build. The comparison and guard exited 0 at 161,972,224 B peak RSS.

### Latest published browser check

The next completed production receipt, `20261127-110821-45ba5065`,
also sealed `5c3dc8646` with single-unit C `-prod`. Its executable
SHA-256 was
`210fa22c8748203c143be3fe8da4c489d1d7ed7ca471abad8aa396c3bdd9e136`
and its UUID was `AC7E301E-9515-373A-A6A9-663D74DC39F6`.
The build and headless smoke guards exited 0 at 7,666,106,368 B
and 32,227,328 B peak RSS. The native Vox files other than the
executable matched the preceding cohort. The driver pinned Brave's
executable, framework and helper binaries across both pairs.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 84817 | 11:15:53 | 22.15 s | 369,626,832 B | 833,555,888 B | 55 | 5.36→4.75 |
| Brave A | 85473 | 11:16:28 | 22.01 s | 326,983,936 B | 831,561,936 B | 56 | 4.75→4.90 |
| Vox B | 86145 | 11:17:02 | 22.14 s | 363,351,736 B | 837,554,568 B | 55 | 4.90→4.78 |
| Brave B | 86893 | 11:17:36 | 22.01 s | 329,686,888 B | 863,756,064 B | 54 | 5.04→5.16 |

These fresh launches used the same audit, viewport, network and
cache conditions. Each Vox launch matched the seven earlier
patch resource hashes. All browsers, the driver and guard exited
0, with peak guard RSS of 1,134,428,160 B. The settled medians
were 366,489,284 B for Vox and 328,335,412 B for Brave. The
38,153,872 B gap leaves the settled memory goal open. The sampled
peak was higher for Vox in pair A and lower in pair B. These four
launches measure the default browsers under current live conditions.

Two further launches used the 720-event native wheel command on
the same pinned Vox executable. Both matched the complete audit
and seven resource hashes. Scroll positions reached 12,057.5 and
12,064.5 CSS pixels and returned within one CSS pixel of the top.

| Launch | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 88046 | 11:18:14 | 22.72 | 44.70 / 65.72 / 148.49 ms | 284/306 | 720 / 342 | 53.38 Hz | 63.13 / 8.60 ms | 13.4686 s | 1,053,900,800 B | 5.39→5.87 |
| B | 89366 | 11:19:00 | 20.72 | 48.43 / 72.39 / 148.58 ms | 258/277 | 720 / 307 | 53.78 Hz | 68.31 / 3.08 ms | 13.3689 s | 1,014,890,496 B | 5.87→6.30 |

Both browsers, drivers and guards exited 0. About 93% of
scroll-changing publication intervals exceeded 16.67 ms in both
trials. The endpoint was completed native layer installation.

## Reusing decoded ranges when connecting font faces

Two separate live diagnostics launched the published
`20261127-110821-45ba5065` executable and sampled main-thread
allocation blocks at about 30 seconds. Both matched the complete
document and seven large patch resource hashes. The probe used
the executing Mach-O's slide, the sealed 80-byte block layout,
and the checked `vmemory_block_new_sized` call site. It reconciled
every allocation and release with zero dropped records and zero
residency failures.

| Probe | PID | Start MSK | Opened / retired / live blocks | All resident | Largest document resident | Base resident | Settled footprint | Peak guard RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Block owners | 97955 | 11:24:07 | 93,856 / 93,616 / 240 | 204,849,152 B | 144,359,424 B | 36,077,568 B | 366,841,528 B | 801,570,816 B |
| Request sizes | 7175 | 11:29:47 | 96,508 / 96,274 / 234 | 210,255,872 B | 146,423,808 B | 36,536,320 B | 374,361,760 B | 798,277,632 B |

The second probe checked the register holding the allocation
request. In both launches, opening stacks in the largest
document scope included repeated CSS-connected font descriptor
parses during script-inserted stylesheet installation. In the
second run, three 112 B component-list allocation requests
opened blocks with 1,048,576 B resident each. Another stack
included font width parsing. Opening stacks identify the
request that grew the block. Other allocations can occupy the
same block. Browsers, mapping commands, drivers and guards exited
0, and one-minute load was 6.34→5.88 and 6.40→6.99.

`c21e50d2d` copies the already decoded numeric ranges when a
CSS-connected face is created or updated. Publication keeps its
own range snapshot. Manually supplied text descriptors still use
the existing parser, and absent descriptors use the whole Unicode
range. Full font loading uses the same range reader, avoiding a
second copy. `VOX_REPARSE_CSS_FONT_FACE_RANGES=1` restores the
previous connection path for the live comparison.

Focused tests covered wildcard ranges, CSSOM range changes and
removal, independent load snapshots, and text-only descriptors.
Refreshing the face 128 times added less than half the retained
arena bytes of parsing just its range text 128 times. Default,
protected, and reparse tests exited 0 with guarded peaks of
32,768 B, 622,592 B, and 114,688 B. The successful C preallocation
compile guard exited 0 at 2,213,511,168 B. The initial command
selected the sparse-TTF define without the production font shim
and exited 1. The two additional protected font-cache and stylesheet
parsing suites passed at 21,200,896 B and 18,907,136 B peak runtime
RSS, with compile peaks of 2,221,752,320 B and 2,214,428,672 B.

### Live process-tree footprint

Single-unit C `-prod` receipt `20261127-112802-7642af50`
published SHA-256
`edc7d5099bbcd13bf33d2f9272c56668801ae1066e41f02642b2c2f3930cf960`
and UUID `6EBC5DC9-02C1-33F3-A5B1-3396F432BB5B`. Its sealed
inputs contain the range change and were verified at `0a93ca48c`.
Build and headless smoke guards exited 0 at 7,669,579,776 B and
23,691,264 B peak RSS. The previous attempt had stopped after
inputs changed before C preprocessing.

The six fresh launches used the same complete patch audit,
viewport, caches and process-tree measurement window as the
comparison above. The same executable ran both Vox modes.
All four Vox resource inventories matched the seven previously
verified response hashes. All browsers, the driver and guard
exited 0. Guard peak RSS was 984,055,808 B.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Reparse A | 13588 | 11:34:12 | 22.19 s | 367,472,264 B | 838,537,560 B | 54 | 7.69→6.82 |
| Reuse A | 14282 | 11:34:47 | 22.19 s | 367,742,696 B | 828,935,864 B | 54 | 6.82→7.06 |
| Brave A | 15467 | 11:35:21 | 22.00 s | 317,595,520 B | 825,057,104 B | 55 | 7.06→7.30 |
| Brave B | 16471 | 11:35:56 | 22.00 s | 321,806,280 B | 850,485,120 B | 56 | 7.30→7.69 |
| Reuse B | 18106 | 11:36:30 | 22.18 s | 365,497,992 B | 832,180,376 B | 54 | 7.69→7.63 |
| Reparse B | 19511 | 11:37:05 | 22.16 s | 362,532,488 B | 832,131,440 B | 54 | 7.63→7.76 |

The reuse median of 366,620,344 B was 1,617,968 B above the
reparse median of 365,002,376 B. The arena result has no confirmed
process-level saving in this cohort. Reuse lowered the sampled
peak in the first pair, while the second peaks were within
48,936 B. Brave's settled median was 319,700,900 B, leaving
Vox 46,919,444 B above the user's settled memory goal.

### Native wheel and range-path verification

The unprofiled trials used 720 precise wheel events at nominal
60 Hz with delta 16 and reversal after 360. Input began after
a 23-second matching-title settle. Both verified the complete
document and previously pinned response hashes. The endpoint
was completed native layer installation.

| Trial | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 20917 | 11:37:42 | 19.05 | 52.61 / 83.84 / 150.10 ms | 232/250 | 720 / 279 | 54.79 Hz | 67.00 / 0.20 ms | 13.1237 s | 1,052,344,320 B | 7.76→8.41 |
| B | 23039 | 11:38:29 | 18.89 | 54.24 / 78.74 / 165.51 ms | 231/250 | 720 / 278 | 54.32 Hz | 70.42 / 6.44 ms | 13.2353 s | 1,016,774,656 B | 8.62→8.61 |

Both browsers, drivers and guards exited 0. The trials moved
12,066 and 12,036 CSS pixels and returned to 0 and 4.5 CSS pixels.

The separate 240-input diagnostic in PID 25422 started at
11:39:14 MSK and matched the same complete audit and resources.
It recorded 740 reads of the default whole-Unicode range before
input and zero range reads during input. The wrapper initially
expected an explicit decoded range on this workload and failed
its assertion after the browser and guarded driver had passed.
Recounting all range sources in the same pinned trace confirmed
the default path. The guard observed 994,967,552 B peak RSS.

Both range modes passed six SVG and selection pixel references,
and all 18 PNGs matched byte for byte. The resumed screenshot
drivers and guards exited 0 at 177,487,872 B and 191,545,344 B
peak RSS. The mode selector remains available for comparison.

## Releasing idle selector lookup storage

`22558ebdf` gives the native document's selector memo its own
arena. Parsed selector graphs stay in the document arena as
before. After normal idle memory maintenance retires the lookup,
existing stylesheets can still use their graphs, and a later parse
can create a new memo. Navigation retirement uses the same release.
`VOX_RETAIN_DOCUMENT_SELECTOR_MEMO=1` selects the previous
document-owned lookup for same-binary checks.

The focused suite checked sharing during parsing, namespace and
browser-policy separation, and storage retirement. It populated
512 distinct entries, released the memo twice, verified old rule
serialization and declarations, then parsed and shared new rules.
The compile, default, protected and document-owned control guards
exited 0 at 2,213,543,936 B, 32,768 B, 327,680 B, and 131,072 B peak
RSS, respectively.

`97daabef6` keeps a fragment or inert document's lookup in its
borrowed owner, so it needs no independent retirement callback.
The follow-up suite confirmed both its lookup and selector graph
use the borrowed arena. The C preallocation compile, protected
test and document-owned control exited 0 with guarded peaks of
2,223,407,104 B, 19,234,816 B, and 737,280 B.

### Published selector memo trial

Single-unit C `-prod` receipt `20261127-113749-1e1ee0f0`
sealed `22558ebdf` and published SHA-256
`fb8bcdeec4ae155d045bda888d471d4773b2d300533899ed55a36c121adc4225`,
UUID `52B5DC9A-1214-3A24-9B39-1D5E78543624`. The compile and
headless smoke guards exited 0 at 7,658,979,328 B and 33,554,432 B
peak RSS. This executable predates the borrowed-owner follow-up.
Both Vox modes use the same executable. The cohort repeated the
same viewport, full patch audit, private caches, and sampling
window. All four Vox launches matched the seven prior response
hashes. All browsers, the driver and guard exited 0 at
995,360,768 B peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Retain A | 35283 | 11:44:27 | 22.18 s | 359,583,440 B | 828,854,496 B | 55 | 6.67→7.31 |
| Retire A | 36854 | 11:45:02 | 22.18 s | 366,317,240 B | 841,798,024 B | 55 | 7.31→7.73 |
| Brave A | 39256 | 11:45:36 | 22.01 s | 323,444,584 B | 834,903,864 B | 54 | 7.73→7.92 |
| Brave B | 41596 | 11:46:11 | 22.01 s | 332,341,600 B | 855,220,552 B | 55 | 7.92→8.00 |
| Retire B | 43046 | 11:46:45 | 22.14 s | 397,659,760 B | 836,522,112 B | 56 | 8.00→8.20 |
| Retain B | 44083 | 11:47:20 | 22.16 s | 363,335,328 B | 831,033,136 B | 55 | 8.20→9.23 |

The settled candidate median was 381,988,500 B. It exceeded the
361,459,384 B control median by 20,529,116 B and Brave's
327,893,092 B median by 54,095,408 B. Both candidate launches also
had higher sampled peaks than their same-binary controls.

Two native wheel launches used the same 720-input schedule on the
candidate default. Both verified the full document and all response
hashes. Scroll moved 12,028.5 and 12,059.5 CSS pixels and returned to
zero in both runs. The browsers, drivers and guards exited 0.

| Trial | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 45184 | 11:47:56 | 21.46 | 47.71 / 72.32 / 150.29 ms | 262/284 | 720 / 318 | 54.32 Hz | 63.96 / 5.00 ms | 13.2359 s | 1,055,440,896 B | 9.23→9.37 |
| B | 46719 | 11:48:44 | 20.86 | 48.11 / 75.08 / 155.40 ms | 251/275 | 720 / 305 | 54.53 Hz | 64.73 / 8.46 ms | 13.1852 s | 1,056,423,936 B | 9.50→11.32 |

The diagnostic in PID 48118 started at 11:49:30 MSK and
released 6,451 entries with 1,466,921 B of used arena storage
before the 240 precise wheel inputs. No release occurred during
input. The document, body hashes and exits all passed at
974,454,784 B peak guard RSS. Both modes passed six pixel
references and all 18 PNG files matched. The screenshot drivers
and guards exited 0 at 155,467,776 B and 182,435,840 B peak RSS.

A separate local fixture inserted another stylesheet three
seconds after load. Both modes preserved the earlier rule and
computed the new color. The candidate released 514 entries
using 136,692 B before the edit and one entry using 886 B
after the edit. The browsers, driver and guard exited 0 at
291,733,504 B peak guard RSS.

Two further live mapping diagnostics used the same pinned
executable and recorded `vmmap -summary` after the normal
memory endpoint. Both passed the audit and resource checks.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Dirty small malloc | Dirty WebKit Malloc | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Retain | 53519 | 11:51:37 | 22.23 s | 361,483,960 B | 838,177,184 B | 29.7 MiB | 106.8 MiB | 11.26→9.27 |
| Retire | 54613 | 11:52:12 | 22.16 s | 362,385,056 B | 831,443,288 B | 36.7 MiB | 106.8 MiB | 9.27→8.22 |

The retire launch again released 6,451 entries using 1,466,921 B.
The origin of the whole-process difference remained unresolved in
the mapping snapshots. Browsers, mappings, driver and guard exited 0 at
796,884,992 B peak guard RSS.

`d4a2f33db` restored the document-owned memo after both matched
settled measurements were higher with retirement. The affected
files matched their contents before the trial. The restored C
preallocation compile and protected selector suite exited 0 at
2,219,409,408 B and 19,103,744 B peak guard RSS.

### Restored production browser

Single-unit C `-prod` receipt `20261127-115230-ec6e8de6`
sealed and verified `d4a2f33db`. The executable SHA-256 was
`b5e984aa962a83dc8d06899e20ffe7fa92ab140dc37375a6276f5d5e9f0697dc`
and the Mach-O UUID was `63B442AC-667D-36EB-90CF-5275D5D3F405`.
Vox's other runtime hashes and Brave's executable, framework,
and helper hashes matched the earlier range cohort. Build and
headless smoke guards exited 0 at 7,670,808,576 B and
23,642,112 B peak RSS.

The final comparison launched Vox with `--window-width 1024
--window-height 880` and the live patch URL. Brave created and
resized its native target before direct navigation. Both used
fresh private profiles and HTTP caches with retained OS caches.
The 1024×768 document viewport at backing scale two, full
content audit at about 22 seconds, and 50 ms sampling schedule
matched the preceding comparisons. The settled statistic uses
the last three of 12 seconds after the audit. These launches
evaluate the installed browsers with all current build changes.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 65130 | 11:58:48 | 22.24 s | 367,054,520 B | 839,750,048 B | 55 | 9.60→9.82 |
| Brave A | 66664 | 11:59:22 | 22.01 s | 328,900,480 B | 857,775,952 B | 55 | 9.82→8.40 |
| Brave B | 67801 | 11:59:57 | 22.00 s | 338,665,368 B | 790,765,464 B | 55 | 8.40→7.49 |
| Vox B | 69199 | 12:00:31 | 22.16 s | 362,909,344 B | 840,503,688 B | 55 | 7.49→6.70 |

All four browsers, the driver and guard exited 0 with
970,063,872 B peak guard RSS. Both Vox resource inventories
matched all seven prior hashes. Vox's 364,981,932 B settled
median exceeded Brave's 333,782,924 B median by 31,199,008 B.
The lower-RAM goal remains open. The sampled peak was lower
for Vox in pair A and higher in pair B.

Two more fresh launches used the same guarded native wheel
command, 23-second title settle, and 720-event schedule. Both
passed the complete audit and resource checks. Scroll positions
reached 12,030.5 and 12,102 CSS pixels and returned to 0 and 1 CSS
pixel. The browsers, drivers and guards exited 0.

| Trial | PID | Start MSK | Publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 70155 | 12:01:08 | 20.02 | 51.06 / 80.65 / 155.76 ms | 238/262 | 720 / 295 | 54.95 Hz | 67.06 / 4.42 ms | 13.0857 s | 1,098,203,136 B | 6.89→8.09 |
| B | 72277 | 12:01:55 | 17.86 | 57.51 / 86.26 / 171.30 ms | 220/239 | 720 / 269 | 53.73 Hz | 73.65 / 0.19 ms | 13.3812 s | 1,019,887,616 B | 8.00→7.99 |

The restored bundle completed about 18–20 scroll-changing
publications per second. Between 91% and 92% of intervals
exceeded 16.67 ms. The measured endpoint was completed native
layer installation.

Two separate launches polled the full patch audit every 250 ms.
PID 74373 started at 12:02:39 MSK and first passed at 9.19 s
with one-minute load 8.31→9.24. PID 74832 started at 12:02:48
and first passed at 7.46 s with load 9.24→13.15. Both matched
the document and seven resource hashes. Browsers, driver and
guard exited 0 with 748,208,128 B peak guard RSS. These timings
describe readiness on the restored bundle.

## Copying disk-cache responses after reuse is accepted

`985ccc590` keeps the integrity-verified response in temporary
lookup storage through redirect, response-filter, `Vary: Accept`,
and cache-policy checks. Accepted entries publish an owned response
before that storage retires. The previous path copied the body
into the caller's arena before these checks.

The focused preallocation fixture tried eight rejected requests
for a 753,668 B response with a binary NUL. The eager-copy mode
allocated at least 6,029,344 B in the caller's arena. The default
allocated less than 376,834 B. The fixture also read the accepted
body and headers after disk deletion and lookup retirement. All
four resource-storage cases passed in default, protected-lookup
and eager-copy modes. Their 3 GiB guards exited 0 with peaks of
73,924,608 B, 73,875,456 B and 75,743,232 B. The native-module
compile guard exited 0 at 6,984,810,496 B. An earlier compile
exited 1 with an incomplete macOS module path. All three
cache-policy test files passed under a compile and runtime guard
that exited 0 at 1,194,622,976 B.

A separate diagnostic of the previous production bundle observed
413,839 B of raster-plan array capacity after readiness. It
checked the Mach-O symbol address and sealed C layouts. The
paint-chunk staging arrays had zero capacity on this page.
PID 82194 passed the full audit and seven resource hashes. The
browser, driver, memory mapping and guard exited 0, with
1,069,170,688 B peak guard RSS.

### Fresh launches on the preceding bundle

Single-unit C `-prod` receipt `20261127-120356-6824cc1d`
published executable SHA-256
`83e6a99c6f3a8b92c72b34c2e95d916ae4b7d9eca1f6ab416b8c68d696ce46c1`
and Mach-O UUID `9A1AE02D-051A-31E9-9662-EF6D4098DD52`.
Brave reported Chromium `158.0.8127.92`. These launches used
direct live HTTPS, fresh private browser profiles and HTTP
caches, retained OS caches, and a visible 1024×768 document
viewport at backing scale two. The audit at about 22 seconds
verified the patch URL and title, the complete document with
loaded fonts, the normalized 15,620-byte patch text and 133
complete images. Vox ran JavaScriptCore and both Vox launches
matched the seven large-resource hashes.

Physical footprint is the summed observed process tree, sampled
every 50 ms through the settled endpoint. The settled statistic
uses the last three seconds of the 12-second period after the
audit. The simultaneous peak is a polling lower bound. The
18-CPU host was busy with concurrent compiles.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 20365 | 12:25:59 | 22.37 s | 349,949,576 B | 827,691,232 B | 55 | 31.27→28.99 |
| Brave A | 21563 | 12:26:34 | 22.01 s | 323,985,376 B | 836,902,832 B | 52 | 27.55→22.52 |
| Brave B | 22840 | 12:27:08 | 22.01 s | 330,145,664 B | 872,521,528 B | 54 | 22.52→30.38 |
| Vox B | 24039 | 12:27:43 | 22.46 s | 366,284,400 B | 840,257,880 B | 55 | 30.38→32.45 |

All four browsers, the driver and the 3 GiB guard exited 0.
Peak guard RSS was 1,051,279,360 B. Vox's 358,116,988 B
settled median exceeded Brave's 327,065,520 B by 31,051,468 B.
Vox's sampled startup peak was lower in both pairs.

PID 1195 on the same bundle provided the warm-cache seed. Its
complete audit passed at 22.46 s with the same seven resource
hashes. The cache contained 136 verified body records totaling
12,080,306 B, including a 3,694,313 B script without
`immutable`. Browser, driver and guard exited 0 at
770,326,528 B peak guard RSS. The seed contains the response
files for the previous visit.

### Published cache change and repeat visits

The managed build in receipt `20261127-123014-ea123906`
sealed single-unit C `-prod` inputs at `b8d28fc3e`, including
`985ccc590` and other shared changes. Its executable SHA-256 was
`3285002afde543e43608599a1f4bbb58a9c16c836d0f1d18e2ec4d8549c372fe`
and the Mach-O UUID was `B91E252C-2C14-358F-B242-AA2685B71843`.
Build and startup smoke guards exited 0 at 7,667,761,152 B
and 74,219,520 B peak RSS. Three preceding production attempts
stopped after repository inputs changed before C preprocessing.

A diagnostic launch of the published bundle used the verified
seed and `VOX_CACHED_RESOURCE_COPY_DIAGNOSTICS=1`. It observed
229 rejected candidates totaling 14,347,407 B, including 206
image candidates with 8,578,087 B, 22 script candidates with
5,740,554 B, and one stylesheet candidate with 28,766 B. Five
accepted candidates totaled 3,299,967 B. The rejected total
counts body copies avoided across lookup attempts. It includes
repeated probes and worker-local work. PID 43051 completed the
patch audit at 22.54 s and matched all seven body hashes. The
browser, driver and guard exited 0, with 766,328,832 B peak guard
RSS.

Both modes used the same pinned executable, native components
and seed. The four warm-cache launches used new private profiles
and separate copies of only the 136 stored response records.
The eager-copy control set `VOX_RETAIN_REJECTED_CACHE_BODIES=1`.
The full audit and measurement endpoints matched the fresh-launch
comparison.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Eager A | 43965 | 12:42:57 | 22.34 s | 357,084,832 B | 836,587,912 B | 54 | 29.23→29.05 |
| Default A | 44695 | 12:43:32 | 22.29 s | 357,338,832 B | 808,488,608 B | 55 | 29.05→29.91 |
| Default B | 45672 | 12:44:07 | 22.37 s | 352,866,000 B | 824,644,000 B | 56 | 29.91→28.86 |
| Eager B | 46676 | 12:44:42 | 22.43 s | 352,440,064 B | 822,710,616 B | 56 | 28.86→30.80 |

The browsers, driver and guard exited 0 at 819,560,448 B
peak guard RSS. All document and large-resource hashes matched.
The default settled median was 355,102,416 B, an increase of
339,968 B over the eager median. The sampled peak fell by
28,099,304 B in pair A and rose by 1,933,384 B in pair B.
Settled and peak footprint reductions remain unconfirmed.

### Fresh-launch comparison after publication

The same executable ran two alternating pairs against Brave
using empty private browser caches and the preceding audit and
sampling protocol. Both Vox launches matched the same seven
large bodies.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 47660 | 12:45:21 | 22.45 s | 346,148,512 B | 807,276,432 B | 54 | 31.37→36.17 |
| Brave A | 48675 | 12:45:56 | 22.02 s | 344,399,888 B | 860,200,952 B | 53 | 36.17→41.73 |
| Brave B | 49598 | 12:46:31 | 22.02 s | 327,982,928 B | 831,184,744 B | 53 | 41.73→33.65 |
| Vox B | 50728 | 12:47:06 | 22.38 s | 365,596,320 B | 832,524,536 B | 55 | 33.65→27.40 |

The browsers, driver and guard exited 0 at 1,018,953,728 B
peak guard RSS. Vox's 355,872,416 B settled median exceeded
Brave's 336,191,408 B by 19,681,008 B. Vox's sampled peak was
lower in pair A and higher in pair B. The lower-RAM target
remains open. The two production receipts contain different
shared changes and ran under variable host load.

### Native wheel input

Two fresh direct-HTTPS trials under `VOX_TEST_WINDOW=1` used
`tools/measure_precise_scroll.py` with automatic script policy,
a 1024×768 viewport at scale two, 112 pixels of chrome, and
23 seconds of settling after the patch title. The native input
view received 720 unmodified precise 16-unit wheel events
scheduled at 60 Hz, reversing after 360. Both launches passed
the complete audit and the seven resource-body checks. The
browsers, drivers and guards exited 0.

| Trial | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / publications | Input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 51961 | 12:47:46 | 9.76 | 108.65 / 165.89 / 230.40 ms | 133/144 | 720 / 162 | 48.73 Hz | 111.32 / 188.97 ms | 14.7549 s | 1,019,985,920 B | 26.65→29.64 |
| B | 53249 | 12:48:38 | 9.93 | 100.96 / 165.99 / 284.50 ms | 138/147 | 720 / 157 | 48.57 Hz | 152.75 / 222.31 ms | 14.8045 s | 965,181,440 B | 30.23→26.60 |

Scroll reached 11,992.5 and 12,097 CSS pixels and returned to
0.5 and 3.5 pixels. The endpoint is completed native frame
installation after the outer view paint. The busy 18-CPU host
delivered the events at about 49 Hz. These trials establish
slow publication on this build under those conditions. Host
load differed substantially from the preceding wheel trials.

The same pinned executable ran the identical unprofiled command
twice more after host load returned to about eight. Both trials
passed the patch and resource audits. The browsers, drivers and
guards exited 0.

| Trial | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / publications | Input rate | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| C | 60839 | 12:52:48 | 12.76 | 78.83 / 137.32 / 192.10 ms | 166/179 | 720 / 203 | 51.27 Hz | 86.35 / 173.98 ms | 14.0231 s | 1,026,555,904 B | 8.47→8.38 |
| D | 62670 | 12:53:38 | 15.01 | 69.07 / 106.34 / 168.78 ms | 187/204 | 720 / 231 | 52.90 Hz | 77.17 / 183.28 ms | 13.5927 s | 957,120,512 B | 8.35→8.27 |

Scroll reached 11,964 and 12,065 CSS pixels and returned to
zero in both trials. Even under lighter load, more than nine
in ten scroll intervals exceeded the 16.67 ms frame budget.

The separate stall diagnostic used 240 events, reversal after
120, and a 12 ms sampling threshold. PID 58728 started at
12:51:32 MSK on the same pinned bundle and matched the page
audit and all seven body hashes. The probe recorded 67 slow
frame records, with 687 stacks sampled across 60 callbacks and
zero dropped samples or snapshot failures. Shadow or blur
functions appeared in 279 stacks across 57 callbacks. Metal
texture transfers or command-buffer waits appeared in 259
stacks across 55 callbacks. The categories overlap. The
browser, driver and guard exited 0, at 935,804,928 B peak guard
RSS and one-minute load 10.47→9.19.

The pinned `libVoxAVIF.dylib` SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The adblock worker SHA-256 was
`9a52066dc188c539e4ad62fd1eb64167bac82cd24bb58b514d9bfd4597f30799`.
Brave's executable and framework SHA-256 hashes were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Helper and runtime hashes were checked throughout.

### Pixels and first complete audit

Six existing 800×600 SVG and selection reftests were pixel-exact
in both modes, including the same-size image source switch,
paint URL fallback, and two paint-server ID collision cases.
All 18 corresponding PNG hashes matched. Both comparison
drivers and guards exited 0 at 193,822,720 B and 163,840,000 B
peak guard RSS.

A separate seeded-cache comparison requested a full patch audit
every 250 ms starting with a fresh window. All launches matched
the seven resource hashes and exited 0.

| Launch | PID | Start MSK | First complete audit | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| Eager A | 57357 | 12:50:44 | 10.75 s | 12.94→12.48 |
| Default A | 57672 | 12:50:55 | 7.51 s | 12.48→12.12 |
| Default B | 57911 | 12:51:03 | 14.26 s | 12.12→10.62 |
| Eager B | 58313 | 12:51:18 | 7.76 s | 10.62→10.68 |

The runner and guard exited 0 at 741,851,136 B peak guard RSS.
The two pairs varied in opposite directions. A repeat-visit
readiness improvement remains unconfirmed.

## Submitting rectangular shadow coverage with paint

Receipt `20261127-124324-ec69bbbf` was the latest completed
single-unit C `-prod` build at the start of these checks. Its
executable SHA-256 was
`3a9793f9d0c696e10185f60e34595a9f8006724ff0a23ec35a39e3ac12407aeb`,
with Mach-O UUID `C7B547CE-28A3-3E76-A192-86735EED4D98`.
A 240-event diagnostic under that executable passed the full
patch audit and all seven resource hashes. During input, it
logged 232 successful whole-surface blurred shadow draws and
88 successful cropped blurred shadow draws. The stack probe
recorded 701 samples across 65 callbacks with samples, with no
drops or snapshot failures. Shadow replay appeared across 63
callbacks. Metal command waits appeared across 48, and texture
readbacks across 56. PID 67048 started at 12:57:41 MSK. Browser,
driver and guard exited 0 at 900,399,104 B peak guard RSS, with
one-minute host load 6.82→7.02.

In `05f75788d`, the rectangular shadow's Metal coverage encoder
appends to the frame command buffer used for painting. The
coverage texture and its input stay alive until command completion.
The existing readback waits for the coverage and paint passes and
checks their shared status. Whole and cropped draws keep their
original coverage calculation. The separate queue is created
when the old path is selected or a prepass encoder is unavailable.
`VOX_GG_WAIT_FOR_RECT_BLUR=1` selects the synchronous control.

The focused V preallocation suite passed with the joined path,
the synchronous control, and private Metal targets. It compared
the two modes byte for byte on a group containing both fast and
narrow blur geometry, maintained the established Brave card
reference tolerance, and checked coverage, clipped output, and
fallback eligibility. The compile guard exited 0 at 793,821,184 B
peak RSS. The initial compile stopped at a missing sparse-font
module. All three runtime guards exited 0, at peaks of
111,509,504 B, 112,885,760 B, and 111,984,640 B. The optimized and
sanitized native Metal transfer suites also passed with their
failure and shader checks. Their enclosing guard exited 0 at
458,883,072 B peak RSS.

### Fresh-launch memory on the preceding bundle

The first four launches used direct live HTTPS, empty private
profiles and HTTP caches, retained OS caches, and a visible
1024×768 document viewport at backing scale two. The audit
verified the patch URL and title, loaded fonts, 133 complete
images and the normalized 15,620-byte patch text. Vox ran
JavaScriptCore and matched seven known large-response hashes.
Brave reported Chromium `158.0.8127.92`.

The process tree was sampled every 50 ms from launch. The
settled statistic uses the last three of twelve seconds after
the audit. The simultaneous peak is the highest polling sample.
The 3 GiB guard independently sampled total process-tree RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 67896 | 12:58:20 | 22.23 s | 357,879,480 B | 826,625,840 B | 55 | 6.94→7.37 |
| Brave A | 68554 | 12:58:55 | 22.01 s | 325,181,360 B | 857,087,848 B | 55 | 7.37→7.80 |
| Brave B | 69147 | 12:59:29 | 22.00 s | 351,969,056 B | 891,821,856 B | 55 | 7.80→8.75 |
| Vox B | 70057 | 13:00:04 | 22.17 s | 379,915,984 B | 819,629,800 B | 54 | 8.75→7.00 |

The browsers, driver and guard exited 0 at 1,070,235,648 B peak
guard RSS. Vox's 368,897,732 B settled median was 30,322,524 B
above Brave's 338,575,208 B.

### Idle leaf render targets

Four more launches on the same pinned executable compared
normal reuse with `VOX_GG_FRESH_LEAF_SURFACES=1`, which creates
fresh targets throughout the launch. Content, responses and
the memory endpoint matched the preceding comparison.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Pooled A | 81259 | 13:07:01 | 22.26 s | 370,396,880 B | 822,923,056 B | 55 | 9.14→8.28 |
| Fresh A | 82271 | 13:07:36 | 22.24 s | 351,653,536 B | 828,887,432 B | 55 | 8.28→7.97 |
| Fresh B | 82986 | 13:08:11 | 22.19 s | 361,910,016 B | 813,764,352 B | 55 | 7.97→8.25 |
| Pooled B | 83903 | 13:08:45 | 22.31 s | 358,895,216 B | 834,179,272 B | 55 | 8.25→8.48 |

The browser, driver and guard exits were 0 with 821,100,544 B
peak guard RSS. Fresh targets reduced settled footprint by
18,743,344 B in pair A and increased it by 3,014,800 B in pair B.

A diagnostic on PID 85864 checked the pool records against
the sealed C layouts, Mach-O UUID and mapped data address.
At 29 seconds the pool held four color targets with dimensions
216×14, 196×14, 144×14 and 34×32. Their unpadded color rows
totaled 35,488 B. All four were single-sampled and one owned
additional multisample attachments. The pool reused targets
724 times and created 90. The size counts color rows and
excludes driver padding and other attachments. The browser,
driver and guard exited 0 at 722,501,632 B peak guard RSS.

### Published shadow prepass

Single-unit C `-prod` receipt `20261127-130316-0870fce1` sealed
`05f75788d` and published executable SHA-256
`5d1371c8402a5e1e040fd330bc3c92c11298747c03dcdd0cc9e74ff91d841426`,
with Mach-O UUID `7B1F8EED-23DB-3851-B896-9B7E3D439D9B`.
The compile and startup smoke guards exited 0 at
7,600,504,832 B and 36,356,096 B peak RSS. The pinned native
library SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The Vox worker and Brave executable, framework, helpers, and
runtime files matched their established hashes.

Focused V tests also passed under Metal API validation at
99,942,400 B peak guard RSS. A separate sanitized native check
shut down with an encoded prepass and no render pass. The buffer
completed and returned its frame slot in both retained and
unretained command-reference modes. The check exited 0 with
276,905,984 B peak guard RSS.

Two separate 240-event diagnostic launches audited the complete
document and the seven large responses. The default encoded 817
joined passes before input and 347 during input. The synchronous
control encoded 667 and 325 separate passes. The joined trace
logged 881,505,632 B of four-byte texture area across the input
window, and the control logged 865,970,416 B. These are cumulative
coverage dimensions. Both browsers, drivers and guards exited 0.

| Diagnostic | PID | Start MSK | Slow-frame stacks | Frame records | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Joined | 89414 | 13:12:45 | 791 | 53 | 947,224,576 B | 11.47→12.04 |
| Separate | 90780 | 13:13:25 | 795 | 48 | 901,971,968 B | 11.64→13.11 |

### Same-binary native wheel comparison

Four unprofiled launches ran `tools/measure_precise_scroll.py`
in order separate, joined, joined, separate. The native
command used the live patch URL, automatic scripting, a
1024×768 viewport at scale two, 112 pixels of chrome,
`--require-title 'Dota Patch Notes - 7.42a' --settle-seconds 23`,
and `--inputs 720 --input-hz 60 --target-hz 60 --delta 16
--reverse-every 360`. It used `VOX_TEST_WINDOW=1`,
direct HTTPS, fresh private profiles and HTTP caches, retained
OS caches and a 22-second native audit. The complete audits
and all seven resource hashes matched. The browsers, drivers
and guards exited 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Separate A | 92128 | 13:14:06 | 10.50 | 98.39 / 175.62 / 226.75 ms | 138/151 | 720 / 170 | 49.98 | 111.06 / 191.43 ms | 14.3862 s | 988,528,640 B | 12.86→11.23 |
| Joined A | 94091 | 13:14:54 | 11.86 | 84.03 / 139.33 / 202.15 ms | 159/173 | 720 / 187 | 49.29 | 84.24 / 234.67 ms | 14.5882 s | 1,008,484,352 B | 11.23→9.71 |
| Joined B | 95426 | 13:15:43 | 13.91 | 74.34 / 109.20 / 196.32 ms | 176/193 | 720 / 218 | 51.84 | 82.72 / 175.36 ms | 13.8707 s | 1,011,728,384 B | 9.73→9.42 |
| Separate B | 96805 | 13:16:32 | 12.71 | 83.81 / 118.62 / 221.08 ms | 169/183 | 720 / 205 | 49.96 | 91.18 / 177.39 ms | 14.3929 s | 1,010,696,192 B | 9.15→9.27 |

The four trials reached 11,994, 12,030, 12,032.5 and 12,066
CSS pixels and returned to 0.5, 0, 0 and 0. The endpoint is
completed native layer installation after the outer paint.
Joined throughput rose in both pairs by about 13% and 9%.
Load fell substantially across pair A. Pair B had slightly
higher host load on the joined run. The joined mode still
missed 16.67 ms on over 91% of intervals, so the smooth
scrolling target remains open.

### Fresh-launch memory with the shadow change

Six fresh windows used the same memory and audit protocol.
The four Vox launches used the same production executable in
the default and separate-submit modes. The two Brave launches
used the pinned signed application. Both app builds kept a
private empty profile and HTTP cache in each trial.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Joined A | 98365 | 13:17:20 | 22.26 s | 352,112,264 B | 811,552,824 B | 54 | 9.09→8.80 |
| Brave A | 99533 | 13:17:55 | 22.01 s | 325,459,912 B | 824,877,000 B | 55 | 8.89→8.36 |
| Separate A | 868 | 13:18:30 | 22.24 s | 352,161,440 B | 816,091,360 B | 55 | 8.36→9.37 |
| Separate B | 1918 | 13:19:05 | 22.23 s | 356,290,256 B | 820,629,296 B | 55 | 9.37→9.56 |
| Brave B | 3077 | 13:19:39 | 22.01 s | 347,480,344 B | 839,229,600 B | 55 | 9.56→9.05 |
| Joined B | 4147 | 13:20:14 | 22.39 s | 363,056,896 B | 817,533,320 B | 54 | 9.05→9.05 |

The browsers, driver and guard exited 0 at 941,309,952 B peak
guard RSS. The settled median was 357,584,580 B for joined
submissions and 354,225,848 B for separate submissions. The
joined mode's sampled peak was 4,538,536 B lower in pair A and
3,095,976 B lower in pair B. Its settled median was
21,114,452 B above Brave's 336,470,128 B. The lower settled
RAM requirement remains open.

### Pixel and readiness checks

The waited and joined native captures matched for all six
1024×768 shadow fixtures, including the rectangular card,
device-pixel shadows, and overlapping shadow boxes. The
capture driver and guard exited 0 at 150,765,568 B peak RSS.
The focused Brave card test retained its original tolerance.

Four fresh windows observed the first complete patch audit
at a 250 ms observation cadence. All matched the seven large
resource bodies and exited 0.

| Launch | PID | Start MSK | First complete audit | One-minute load |
| --- | ---: | ---: | ---: | ---: |
| Separate A | 6377 | 13:21:26 | 14.27 s | 9.42→9.25 |
| Joined A | 6665 | 13:21:40 | 13.40 s | 9.25→9.66 |
| Joined B | 6986 | 13:21:54 | 9.60 s | 9.66→9.31 |
| Separate B | 7157 | 13:22:04 | 9.46 s | 9.31→10.65 |

The readiness driver and guard exited 0 at 743,129,088 B
peak guard RSS. Load time moved in opposite directions across
the pairs.

## Packing deferred CSS source and reusing hit-test storage

The baseline used the live Dota 7.42a page, a visible 1024×768
document viewport at scale two, direct HTTPS, and fresh private
profiles and HTTP caches. Operating-system caches persisted across
launches. The audit required the correct URL and title, completed
fonts, 133 loaded images, and a 15,620-byte patch text digest after
normalizing 39 generated identifiers. Vox ran JavaScriptCore and
matched the same seven large response-body hashes. The memory driver
sampled simultaneous macOS process-tree physical footprint every
50 ms and took the median of the last three seconds in the
12-second period following the 22-second audit.

The baseline Vox binary was single-unit C `-prod`, receipt
`20261127-131346-94fa9f85`, SHA-256
`1022468e91696b4ee415402675306bc1d7c0973074f288aface4ff005048f94f`,
UUID `0B7C78AC-4A4D-3863-B0B7-5DEA07D51E36`. Brave 158.1.100.59
reported Chromium 158.0.8127.92. Its executable and framework
SHA-256 hashes were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
The driver pinned runtime assets and individual Brave helpers for
each cohort.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 15191 | 13:27:29 | 22.35 s | 355,782,328 B | 820,072,864 B | 55 | 10.33→10.36 |
| Brave A | 16243 | 13:28:03 | 22.01 s | 327,884,768 B | 832,839,552 B | 55 | 10.36→9.81 |
| Brave B | 17349 | 13:28:38 | 22.01 s | 328,343,376 B | 870,817,544 B | 55 | 9.81→11.32 |
| Vox B | 18701 | 13:29:12 | 22.44 s | 346,197,688 B | 811,159,800 B | 55 | 11.32→10.30 |

Vox settled at a median of 350,990,008 B versus Brave's
328,114,072 B, a 22,875,936 B gap. The browsers, driver and memory
guard exited 0 at 942,358,528 B peak guard RSS. The host had 18 CPUs.

A separate instrumented run verified the Mach-O UUID, compiled
80-byte block header and `vmemory_block_new_sized` address range
before tracing `calloc` and retirement. It reconciled 94,433 block
allocations and 94,065 retirements, leaving 368 live blocks. All
residency queries succeeded and the probe dropped zero records.
The largest document scope held 131,563,520 B resident. The
main-thread and worker unscoped blocks held 34,717,696 B and
14,286,848 B respectively. Eight live blocks that opened while
allocating deferred property arrays held 8,339,456 B resident.
Two blocks opened while building the viewport hit-test plan held
2,097,152 B resident. These counts include other allocations that
used the same arena blocks.

The probe launched PID 13790 at 13:26:51 MSK, audited at 22.60 s
and settled at 351,112,840 B. The browser, driver and guard exited 0
at 1,462,009,856 B peak guard RSS. One-minute load went from 10.87
to 10.33. An initial ABI check compared the wrong pointer type name
and exited 1 before launching a browser. The recorded probe used
the corrected check against sealed C.

Commit `e97562792` stores each deferred declaration's name and
original value spelling in one terminated buffer. Its retained
record drops from 56 to 32 bytes with the current compiler. The
standard serializer writes the exact value spelling into that
allocation. The fallback serializes into temporary storage and
retires it after packing. The protected tests exercised original
CSSOM spellings, custom property names, importance, embedded NULs,
pseudo content, shared source arrays and URL resolution. All three
focused tests passed with preallocation in both serialization modes.
The conversion workspace test passed with Boehm GC as well. A
focused test originally accessed the old field spelling and failed
to compile. Updating it to the accessor restored the shared-source
test in both modes.

### Baseline native wheel input

Both fresh launches used `tools/measure_precise_scroll.py` with
`VOX_TEST_WINDOW=1`, the same live URL and cache policy, 112 pixels
of browser chrome and 23 seconds of settle after the title
`Dota Patch Notes - 7.42a`. The driver used 720 precise wheel
events of 16 at nominal 60 Hz and reversed after input 360.
The 22-second audits and seven resource hashes matched. The
endpoint was completed native layer installation. The browsers,
drivers and guards exited 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 35581 | 13:39:17 | 8.52 | 121.92 / 169.03 / 292.97 ms | 117/126 | 720 / 133 | 48.59 | 149.89 / 231.09 ms | 14.7970 s | 996,737,024 B | 9.93→14.58 |
| Vox B | 37613 | 13:40:09 | 8.17 | 127.63 / 186.35 / 314.23 ms | 111/120 | 720 / 139 | 48.93 | 168.93 / 179.23 ms | 14.6944 s | 965,099,520 B | 14.46→14.33 |

The trials reached 12,026.5 and 11,993.5 CSS pixels and returned to
2 and 1 pixels. Both ran while the shared production compiler and
focused tests were active. The host-load change limits performance
comparisons with earlier cohorts.

### Published deferred CSS change

Single-unit C `-prod` receipt `20261127-133215-970c232e` published
the packed representation, verified in the sealed C struct.
The executable SHA-256 was
`514aa949025639b9acc3925eedfca1a4d9053f37692fad0608317154e25f8f05`
and UUID `1B33AD54-F926-3F52-99FA-5FDB533822F8`. The AVIF
library and adblock worker kept their previous hashes. The production
and startup smoke guards exited 0 at 7,658,307,584 B and
53,362,688 B peak RSS. The shared build also included other changes.
Commit `b08cb66e1` subsequently removed the builder's extra copy
in the fallback. Its focused test checks the retained arena usage
against one allocation, including alignment and block overhead.
Both protected serialization modes passed after accounting for that
overhead.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 44008 | 13:44:15 | 22.36 s | 349,408,976 B | 830,738,896 B | 54 | 8.79→9.87 |
| Brave A | 45167 | 13:44:50 | 22.01 s | 311,107,504 B | 843,096,008 B | 55 | 9.87→12.84 |
| Brave B | 46364 | 13:45:24 | 22.01 s | 334,159,936 B | 869,200,976 B | 55 | 12.84→10.17 |
| Vox B | 47484 | 13:45:59 | 22.27 s | 348,474,968 B | 820,531,424 B | 56 | 10.17→9.33 |

The same audited memory protocol measured a median of
348,941,972 B for Vox and 322,633,720 B for Brave. Both browsers,
the driver and guard exited 0 at 932,511,744 B peak guard RSS.
The Vox median was 2,048,036 B lower than the preceding build, and
26,308,252 B above contemporaneous Brave. These build comparisons
include the other shared changes and observed host-load variation.

The candidate allocator diagnostic reconciled 98,000
allocations and 97,620 retirements with zero drops or failed
residency queries. The largest document arena held 135,708,672 B
resident. Blocks opened by deferred property arrays held
6,160,384 B, down 2,179,072 B from the preceding probe. The full
document scope grew by 4,145,152 B. The diagnostic PID 49035
launched at 13:46:42 MSK, passed the audit at 22.33 s, and settled
at 357,977,784 B. The browser, driver and guard exited 0 at
1,460,142,080 B peak RSS. One-minute load was 9.34→9.84.

The fresh readiness trials matched the complete page and response
hashes with native observations every 250 ms. PID 55033 was ready
at 9.62 s with load 11.75→11.33. PID 55549 was ready at 9.29 s with
load 11.46→11.08. Their guards exited 0 at 733,904,896 B and
722,763,776 B peak RSS. Line clamp, same-size SVG image source
changes, inherited SVG styles and paint-server ID order all matched
their reference pixels. The screenshot guard exited 0 at
156,237,824 B peak RSS.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A, incomplete audit | 50708 | 13:47:21 | 8.93 | 113.36 / 182.83 / 326.04 ms | 124/134 | 720 / 145 | 47.91 | 148.43 / 220.72 ms | 15.0060 s | 1,038,352,384 B | 10.09→13.14 |
| Vox B | 53076 | 13:48:15 | 10.54 | 93.94 / 156.15 / 246.19 ms | 143/155 | 720 / 174 | 48.87 | 138.03 / 185.75 ms | 14.7128 s | 1,032,306,688 B | 12.72→11.75 |

Both wheel windows used the baseline input schedule. The browsers,
tool and guards exited 0. Trial A failed the independent audit with
five incomplete images, though it matched all seven response hashes.
Trial B passed the complete audit. The trials reached 11,991 and
12,028.5 CSS pixels and returned to 0 and 0.5 pixels.

A third unprofiled wheel launch preserved the incomplete attempt
and supplied a second audited candidate observation.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox C | 66535 | 13:55:12 | 12.09 | 85.31 / 126.81 / 219.12 ms | 163/174 | 720 / 184 | 49.96 | 93.57 / 230.90 ms | 14.3925 s | 1,005,191,168 B | 11.75→10.75 |

It reached 12,028 pixels and returned to 0. The browser, tool
and guard exited 0. The controls and candidate runs were taken
at different host loads and on different production snapshots.
The native layer observations still show stalls above 16.67 ms
on more than 90% of intervals in both audited candidate launches.

A separate diagnostic sampled the main thread only after a 110 ms
callback or input stall. PID 68319 launched at 13:56:00 MSK,
passed the full audit and matched the seven resource hashes.
The browser, tool and guard exited 0 at 951,812,096 B peak RSS.
One-minute load was 11.81→11.61. It collected 134 stacks across
28 slow frames with zero dropped samples or snapshot failures.
CSS filter-layer completion appeared in 53 stacks and its
opacity row ink scan in 45. Portable shadow drawing appeared
in 15 stacks. An earlier 20 ms diagnostic overflowed the
1,024-sample buffer, dropped 1,423 stacks and exited 1.
These samples identify native work during wheel input without
participating in throughput comparisons.

A separate full-audit launch, PID 72671, measured
352,767,672 B settled. Its mapping summary showed 204.6 MiB
of dirty untagged memory, 106.0 MiB of dirty WebKit Malloc,
5,296 KiB of graphics accelerator pages and 16 KiB of IOSurface
pages. The browser, mapping tool, driver and guard exited 0 at
794,361,856 B peak RSS. One-minute load was 8.19→8.60.

An injected diagnostic found two live main-thread JavaScriptCore
contexts and zero dropped records in both trials. At 27 seconds,
the public `JSGarbageCollect` request left physical footprint
at 368,922,272 B across the call. The no-collection process
held 363,581,112 B across the same timer. Both passed the
complete page audit, with settled footprints of 368,938,656 B
and 362,532,536 B respectively. Both browsers, driver and guard
exited 0 at 821,673,984 B peak guard RSS.

### Hit-test plan reuse and XHR response storage

Commit `51affa655` removes the duplicate box-order vector and
moves the private hit-test step buffer to the new layout result
across relayout. Invalidation clears old box references before
the renderer tree retires. The new test verifies that a width
change moves the hit target, the old plan is emptied, and
in-place invalidation rebuilds the plan. It passed with reuse,
with the rebuild control and with paint-tree retirement
protection. Paint-plan storage and retention, the directly
affected typed adapter tests, video facts and idle paint cache
checks also passed. The full typed adapter run exited 1
with the same eight failed assertions in both modes.

Commit `a163727d1` stages large native XHR response accumulation
in a request workspace. Progress reads the accumulated bytes.
Completion copies the used prefix and releases old capacities.
Abort, reopening and document retirement also release the
workspace. The focused Fetch test validates partial and final
bytes, exact final capacity, cancellation, reopen and document
retirement. It passed with released workspace protection and
with `VOX_RETAIN_XHR_BODY_GROWTH=1`. Progress throttling,
request state and parsed document response tests passed.
The focused Fetch test also passed with Boehm GC.
The JavaScriptCore host binding tests passed with preallocation.

Two subsequent single-unit production attempts
`20261127-134523-070a263f` and `20261127-135042-ec768564`
exited 1 after repository inputs changed before C preprocessing.
The managed worker preserved the latest completed bundle and
coalesced newer requests.

### Combined production build

Receipt `20261127-135546-934169cb` published the single-unit C
`-prod` executable with SHA-256
`6bd253b0e85f5917bb7c5f4f4d09b63bcea0914ad5ea0378ce33252d2c67d1bb`
and UUID `EC7BF9F0-1CDD-3BD2-879B-A19DD7DA41B9`. The sealed C
contains the packed CSS representation, the hit-test workspace,
and the XHR allocation and copy of the used response prefix.
The production and startup smoke guards exited 0 at
7,675,756,544 B and 52,002,816 B peak RSS. The AVIF library
and adblock worker kept their previous hashes.

The live comparison used the same fresh-launch memory protocol.
The default and XHR growth control used the identical executable
and runtime assets. The control set `VOX_RETAIN_XHR_BODY_GROWTH=1`.
All six launches passed the page audit. The browsers, driver and
guard exited 0 at 894,959,616 B peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Sampled peak | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 84488 | 14:05:24 | 22.29 s | 353,521,288 B | 830,378,328 B | 55 | 9.74→8.45 |
| Brave A | 85216 | 14:05:59 | 22.01 s | 329,047,960 B | 842,309,480 B | 54 | 8.45→7.17 |
| XHR control A | 86079 | 14:06:33 | 22.19 s | 367,431,352 B | 816,221,856 B | 55 | 7.17→7.17 |
| XHR control B | 87194 | 14:07:08 | 22.22 s | 350,310,024 B | 820,219,576 B | 56 | 7.17→7.37 |
| Brave B | 88181 | 14:07:42 | 22.00 s | 319,086,680 B | 789,733,176 B | 54 | 7.37→6.87 |
| Vox B | 89320 | 14:08:16 | 22.26 s | 370,085,536 B | 809,356,840 B | 55 | 6.87→8.16 |

Default Vox settled at a median of 361,803,412 B, the
XHR control at 358,870,688 B, and Brave at 324,067,320 B.
Default Vox was 13,910,064 B lower than its XHR control in
pair A and 19,775,512 B higher in pair B. Its settled
footprint exceeded Brave's in both pairs. The median gap
was 37,736,092 B, leaving the settled memory target open.

Separate diagnostics on PID 90514 verified 16 hit-test
buffer reuses out of 23 plan builds. Three XHR workspaces
retired after delivering 16,425 B, 141,674 B, and 767,488 B.
Their allocation cursors together accounted for 2,638,268 B
and the retained payloads used 925,587 B. The page audit
passed at 22.29 s. The browser, mapping tool, driver and
guard exited 0 at 701,939,712 B peak guard RSS. This run
settled at 345,722,480 B outside the paired measurements.

Both unprofiled native wheel trials passed the complete live
audit and matched the seven response hashes. They used the
same input schedule and 23-second settle after title as the
baseline. The browsers, drivers and guards exited 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 91737 | 14:09:32 | 13.16 | 77.30 / 124.00 / 179.55 ms | 172/186 | 720 / 210 | 50.86 | 82.73 / 188.49 ms | 14.1370 s | 1,005,387,776 B | 9.27→9.53 |
| Vox B | 93265 | 14:10:22 | 10.93 | 88.46 / 189.20 / 229.16 ms | 144/158 | 720 / 179 | 49.72 | 86.85 / 178.39 ms | 14.4597 s | 970,440,704 B | 9.41→9.62 |

The trials reached 12,066 and 11,997 CSS pixels and returned to
2 and 1. The published native frames still miss the 16.67 ms
budget on over 91% of intervals. Fresh readiness observations
at 250 ms cadence passed at 14.54 s and 8.26 s. PIDs 94830 and
95315 and their guards exited 0, peaking at 684,310,528 B and
717,996,032 B guard RSS.

The four combined-build reference captures were pixel-exact
for line clamp, same-size SVG source replacement, inherited
SVG style changes, and paint-server ID collisions. The
screenshot driver and guard exited 0 at 171,786,240 B peak RSS.

### Empty spatial filter scan

Four additional unprofiled launches used the combined executable
and the same wheel protocol. The bypass set
`VOX_DISABLE_EMPTY_SPATIAL_FILTERS=1` to skip checking whether
blur and drop-shadow layers have empty inputs. Each complete
audit and seven-response verification passed. Browsers, drivers
and guards exited 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Scan A | 96683 | 14:12:08 | 13.73 | 75.63 / 112.02 / 183.36 ms | 175/189 | 720 / 213 | 52.22 | 78.91 / 191.24 ms | 13.7683 s | 1,009,614,848 B | 9.42→8.69 |
| Bypass A | 98124 | 14:12:56 | 8.80 | 66.65 / 542.71 / 589.67 ms | 109/123 | 720 / 145 | 51.42 | 83.96 / 187.89 ms | 13.9842 s | 1,282,080,768 B | 8.69→8.55 |
| Bypass B | 99445 | 14:13:44 | 8.00 | 76.04 / 569.76 / 640.54 ms | 104/116 | 720 / 140 | 49.56 | 79.68 / 214.08 ms | 14.5067 s | 1,246,740,480 B | 8.42→9.25 |
| Scan B | 1546 | 14:14:34 | 15.65 | 65.73 / 103.38 / 161.77 ms | 197/215 | 720 / 244 | 52.33 | 67.53 / 190.74 ms | 13.7393 s | 1,017,856,000 B | 9.47→8.29 |

Maximum scroll offsets were 12,064, 11,927, 11,792.5, and 12,099
pixels. All four trials returned to 0. Bypassing the empty-input
check cut publication throughput and increased p95 intervals in
both pairs. The stack samples show the work of the scan, while
the whole-window comparison includes the filter rendering it
allows Vox to skip.

## Idle arenas, DOM insertion requests, and stream chunks

The fresh-launch cohort used receipt `20261127-140612-d0fa5007`,
single-unit C `-prod`, SHA-256
`298d12d9a696b771b03b7b025a17ba82f575369e16d987aef0ad94630cb6c826`,
and UUID `38FC3E25-7FE2-31A6-AD5D-828A4D09F57B`. Brave Browser
158.1.100.59 reported Chromium 158.0.8127.92. Its launcher, framework,
and helper hashes and Vox's runtime assets matched before and after the
cohort. The AVIF library and adblock worker hashes matched the preceding
cohort.

Both browsers launched with fresh private profiles at 1024×768 document
pixels and 2× backing scale, with direct HTTPS and retained OS caches.
Vox used automatic JavaScriptCore and the audit verified that the native
context initialized. The browsers completed the 22-second audit with
loaded fonts, 133 completed images, and matching 15,620-byte patch text
after normalizing 39 generated UUIDs. All seven large Vox HTTP response
hashes matched. Sampled process-tree physical footprint used a 50 ms
poll interval, with a three-second median ending 12 seconds after the
audit. The reported load peak is the highest simultaneous observation.
The browsers, driver and 3 GiB guard exited 0. The guard recorded
896,303,104 B peak process-tree RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 6547 | 14:18:55 | 22.28 s | 348,884,664 B | 799,198,904 B | 54 | 9.45→8.75 |
| Brave A | 7588 | 14:19:29 | 22.01 s | 326,770,440 B | 823,172,968 B | 54 | 8.75→9.17 |
| Brave B | 8747 | 14:20:04 | 22.01 s | 326,066,024 B | 821,878,560 B | 56 | 9.17→9.47 |
| Vox B | 10021 | 14:20:38 | 22.28 s | 351,997,600 B | 803,343,960 B | 54 | 9.47→9.76 |

Vox's observed peak footprint was lower in both pairs. Its settled median
was 350,441,132 B versus Brave's 326,418,232 B, a 24,022,900 B gap.

A separate diagnostic requested text-shaping cache cleanup on the main
thread at 28 seconds. The probe validated the symbol against the running
executable UUID. PID 13158 dropped from 363,826,920 B to 361,729,768 B
across the call. The timer-only PID 12142 held 354,078,392 B across the
same timer. Their settled readings were 358,584,040 B and 354,111,160 B
respectively. Both audits and browser exits passed, and the guard
exited 0 at 801,964,032 B peak RSS. The direct call returned 2,097,152 B
on that launch.

A separate allocator diagnostic on PID 14546 validated the compiled
80-byte preallocation header, the executable UUID and the sampled caller
addresses. At 28 seconds it observed 104,409 blocks created, 104,023
retired, and 386 live, with zero dropped events or residency query
errors. Main and worker thread base blocks held 34,668,544 B and
14,270,464 B resident. Fetch and script fetch accounted for 8,126,464 B
and 6,012,928 B of the worker total. Scoped blocks held 166,133,760 B
resident, of which 11,616,256 B were whole pages beyond allocation
cursors. Document blocks accounted for 140,787,712 B resident, including
868,352 B of such suffix pages. The document total includes many types
of allocation. The 16,596,992 B base block opened in the successful
writable stream reaction subsequently served other allocations as well.
A document block also opened in the DOM insertion JSON decoder. The
22.42-second audit passed, settled footprint was 365,268,688 B, and the
browser, driver and guard exited 0 at 902,463,488 B peak guard RSS.

`240a256d1` extends idle page retirement to document owners, paint box
indexes, the current layout-pass arena, active property page indexes,
and cached fallback SVG layout. It discards only whole unused pages in
arenas while their owners are idle, preserving live bytes and virtual
capacity. The CSS computation and layout paint fixtures passed with
retirement and with `VOX_KEEP_IDLE_LAYOUT_ARENA_TAILS=1`. They exercised
resident suffix removal, live bytes, and reuse. Initial guard runs
hit a generated C error in concurrently edited stylesheet declaration
code. All focused checks were started again after that declaration input
was corrected.

`d6b402de6` reads the compact bridge's ordinary two-key insertion
request directly from its input. A request with extra state or escapes
still uses the general decoder. Its temporary containers now retire
once insertion completes, and strings that leave the decoder are owned
by the document. The request-parser and native child-state tests passed,
including the generic-decoder control, the retained-state control, and
protected scratch retirement.

`de6410cd6` removes completed-chunk history from transform writables
and JavaScript-constructed writable streams. Their write fulfillment
closure captures the stream without capturing the chunk. The existing
V in-memory sink history remains available. Writer, delayed callbacks,
transform, pipe/tee/transfer and HTML body text-stream checks passed
with the default and `VOX_KEEP_COMPLETED_STREAM_WRITES=1`. The first
new synchronous assertion used a copied slice in the test callback;
the corrected coverage uses the shared delayed-callback fixture and
checks both delivered chunks, queued size and close settlement.

### Baseline wheel observations

The same installed baseline completed the live content audit in both
wheel launches. Each used 720 precise wheel events, delta 16, a reversal
after 360 events, a nominal 60 Hz input timer, and a 23-second settle
after title. The viewport and cache policy match the memory cohort.
The endpoint is changed native frame installation after the outer view
paint, and throughput uses the full first-to-last input window. The
browsers, driver, full content audit and guards all exited 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 43465 | 14:39:12 | 8.05 | 123.83 / 195.43 / 287.22 ms | 114/120 | 720 / 124 | 48.22 | 141.75 / 225.05 ms | 14.9104 s | 967,589,888 B | 15.08→17.67 |
| Vox B | 46097 | 14:40:02 | 8.34 | 120.99 / 172.22 / 312.34 ms | 118/124 | 720 / 133 | 48.36 | 159.35 / 216.44 ms | 14.8671 s | 938,606,592 B | 17.29→15.86 |

The browsers reached 11,993.5 and 12,059 CSS pixels and returned
to 1 and 0 pixels. The host had 18 CPUs and concurrent work. The
wheel trials show missed frame budgets on this baseline under
those conditions.

The 250 ms readiness observer found complete content at 12.33 s
and 9.55 s on PIDs 52555 and 53168. Both matched the seven HTTP
response hashes. The guard and browser exits were 0 at 734,396,416 B
peak RSS. A separate timing trace, PID 55857, recorded a 361 ms main
response fetch and a 620 ms navigation-to-first-document-paint
checkpoint. Its full audit took 10.51 s. The page was painted before
the patch content finished loading. The trace, browser and guard
exited 0 at 721,780,736 B peak guard RSS.

Managed attempts `20261127-142735-e917cb0f` and
`20261127-143322-9893ebe7` exited 1 because source inputs changed
before C preprocessing. The worker kept the completed production
bundle while coalescing the later commit requests.

### Published production comparison

Receipt `20261127-143856-d2ea1783` published the single-unit C
`-prod` executable with SHA-256
`a372414b59734156296eed3f15df836d44b805e73d8822ea94efae5c614fc759`
and UUID `65661E8E-8E5C-3CE1-8404-B9F20CF6E557`. The sealed input
contains all three changes. The build and native startup smoke guards
exited 0 at 7,665,909,760 B and 100,777,984 B peak RSS.

Six fresh launches repeated the live audit and footprint protocol.
The same-binary control set `VOX_KEEP_COMPACT_NODE_INSERTION_JSON=1`,
`VOX_KEEP_IDLE_LAYOUT_ARENA_TAILS=1` and `VOX_KEEP_COMPLETED_STREAM_WRITES=1`.
All six complete content audits, pinned input checks and normal browser
exits passed. The driver and guard exited 0 at 902,053,888 B peak RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 64519 | 14:49:59 | 22.57 s | 348,917,360 B | 816,664,200 B | 55 | 9.09→8.99 |
| Brave A | 65803 | 14:50:34 | 22.01 s | 314,597,440 B | 851,468,304 B | 55 | 8.99→8.97 |
| Control A | 67111 | 14:51:08 | 22.25 s | 361,205,480 B | 808,455,984 B | 54 | 8.97→7.51 |
| Control B | 67792 | 14:51:42 | 22.20 s | 343,903,928 B | 815,452,528 B | 55 | 7.51→7.17 |
| Brave B | 68438 | 14:52:17 | 22.01 s | 330,850,440 B | 863,133,856 B | 54 | 7.17→6.71 |
| Vox B | 69157 | 14:52:51 | 22.22 s | 344,739,488 B | 819,155,192 B | 53 | 6.71→7.22 |

The settled medians were 346,828,424 B for default Vox, 352,554,704 B
for the same-binary control and 322,723,940 B for Brave. Default Vox
was 12,288,120 B lower than its control in pair A and 835,560 B higher
in pair B. Both settled Vox launches exceeded their Brave launches,
with a median gap of 24,104,484 B. The observed startup peaks were
lower than Brave's in both pairs, with medians of 817,909,696 B and
857,301,080 B. The settled memory target remains open.

A separate live diagnostic on PID 69842 logged direct insertion-key
parsing and 150 completed transform writes that discarded their history.
It passed the full page audit at 22.30 s and settled at 350,490,344 B.
The browser, driver and guard exited 0 at 752,369,664 B peak guard RSS.
Two 250 ms readiness observations on PIDs 71227 and 71449 passed at
8.06 and 8.55 s. Both verified the seven resource hashes and exited 0,
with 723,484,672 B peak guard RSS. These runs had different host load
from the baseline readiness observations.

Both production wheel launches passed the same full page audit and
input schedule as the baseline. The browser, driver and guard exits
were 0 for each trial.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 71806 | 14:54:30 | 12.25 | 85.47 / 130.56 / 219.23 ms | 159/172 | 720 / 187 | 51.21 | 83.40 / 221.57 ms | 14.0410 s | 972,619,776 B | 9.53→9.42 |
| Vox B | 73382 | 14:55:16 | 11.93 | 88.38 / 132.79 / 194.50 ms | 158/172 | 720 / 199 | 49.89 | 89.01 / 180.90 ms | 14.4129 s | 960,151,552 B | 9.30→10.03 |

The trials reached 12,097.5 and 11,996 CSS pixels and returned to
2 and 0 pixels. Both missed the 16.67 ms budget on more than 91%
of scroll intervals. The higher baseline host load prevents attributing
the throughput difference to these code changes.

Line clamp, same-size SVG image replacement, inherited SVG style
changes, and paint-server ID collision captures were pixel-exact.
The comparison driver and guard exited 0 at 172,130,304 B peak RSS.

The follow-up allocator diagnostic used the published identity and
validated the same block ABI at 28 seconds. PID 76701 passed the
full audit at 22.31 s and settled at 346,050,184 B. It recorded 96,307
created blocks, 95,932 retired, and 375 live. There were zero dropped
events or residency errors. Scoped blocks held 144,687,104 B resident,
including 6,471,680 B beyond their cursors. The largest scope, the main
document, held 124,764,160 B resident and 32,768 B in unused suffixes.
The main and worker base blocks held 34,635,776 B and 14,188,544 B.
The executable also includes the shared deferred CSSOM changes. The
browser, driver and guard exited 0 at 917,143,552 B peak guard RSS.

## DOM tag history and dynamic script discovery

`6542e8540` folds an inserted element's tag once, records its attribute
flags together, and skips redundant history writes. Unicode and
case-sensitive XML lookup retain the previous selector behavior. The
focused DOM fixture recorded no arena growth for 512 repeated updates,
while `VOX_RETAIN_REPEATED_TAG_HISTORY_UPDATES=1` used at least 7,168 B.
DOM folding and CSS tag and attribute absence tests passed in both modes.

`3a1641fb2` keys dynamic script discovery to changes in connected HTML
script membership and order. Attribute changes still reach unprepared
candidates. The external-script tests passed in both the default and
`VOX_KEEP_FULL_DOM_SCRIPT_DISCOVERY=1` modes. The new fixture verifies
that an unrelated append reuses the scan, that moving a script-bearing
subtree changes the order, and that both resulting loads execute in that
order when their sources are set. The module build and runtime guards
exited 0.

### Fresh baseline and JavaScriptCore collection

The installed baseline remained receipt `20261127-143856-d2ea1783`,
SHA-256 `a372414b59734156296eed3f15df836d44b805e73d8822ea94efae5c614fc759`.
Four fresh launches repeated the 1024×768 scale-two audit with direct
HTTPS, private profiles and fresh HTTP caches. All verified the same
patch text and 133 images. Vox also verified seven resource hashes.
The browsers, driver and 3 GiB guard exited 0, with 1,027,538,944 B
peak guard RSS. The settled endpoint and sampling matched the previous
cohort.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 92823 | 15:05:51 | 22.21 s | 337,465,064 B | 804,900,488 B | 56 | 8.97→8.52 |
| Brave A | 93733 | 15:06:26 | 22.01 s | 343,965,736 B | 840,605,664 B | 54 | 8.52→8.92 |
| Brave B | 94522 | 15:07:00 | 22.04 s | 324,165,480 B | 849,796,944 B | 55 | 8.92→10.11 |
| Vox B | 95392 | 15:07:34 | 22.27 s | 341,872,264 B | 806,965,424 B | 56 | 10.11→10.73 |

The settled medians were 339,668,664 B for Vox and 334,065,608 B for
Brave. Vox was below Brave in pair A and above in pair B. Its observed
launch peak was lower in both pairs. Full-content observations at
250 ms cadence took 9.03 and 10.56 s on PIDs 99893 and 441. Both
browsers and the readiness driver exited 0.

A separate 28-second main-thread JavaScriptCore probe verified the
same executable UUID, observed two live contexts in one VM group and
reported zero dropped records. The timer-only PID 7152 held
344,526,448 B across the call. The full-collection PID 8034 moved
from 341,642,888 B to 341,593,736 B in 7.41 ms. Both passed the
full content audit, with settled footprints of 344,411,760 B and
341,085,832 B. The driver, browser and guard exits were 0 at
752,189,440 B peak guard RSS. Two initial attempts with the probe
exited 138 because its interposed entry point called itself. Direct
native call-through corrected the probe. A standalone allocation
fixture measured 801,304 B for one companion LibJS VM and realm,
including 91,176 B for the VM setup. These diagnostics leave the
collection and realm policy unchanged.

The JavaScriptCore entry point performs synchronous full collection.
[WebKit implementation](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/API/JSBase.cpp)

A further diagnostic on PID 13656
counted 3,032 live explicitly protected values, including 2,985 objects
and 3,209 protection references. All but one protection originated via
Vox's `Runtime.retain_javascript_value`. The probe recorded zero dropped
or unmatched releases. The 22.49-second audit and seven response hashes
passed. Settled footprint was 341,347,952 B. The browser, driver and
guard exited 0 at 758,317,056 B peak guard RSS.

### Baseline native wheel observations

Two fresh baseline launches used 720 precise wheel events at nominal
60 Hz with delta 16, reversing after 360 events. The settle began at
verified title and lasted 23 seconds. Both passed complete content and
response checks. All browsers, drivers and guards exited 0. The endpoint
was completed native frame installation after outer view paint.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| base-wheel-a | 9343 | 15:14:04 | 14.18 | 72.67 / 111.88 / 200.51 ms | 184/199 | 720 / 223 | 51.23 | 84.14 / 184.79 ms | 14.0339 s | 983,597,056 B | 7.86→8.18 |
| base-wheel-b | 10649 | 15:14:49 | 12.39 | 77.79 / 155.90 / 195.00 ms | 165/179 | 720 / 203 | 49.76 | 89.98 / 182.45 ms | 14.4489 s | 999,866,368 B | 8.49→10.34 |

The trials reached 12,065.5 and 12,098.5 CSS pixels before returning to
0 and 1.5 pixels. The throughput denominator covers the full input
window. The measured intervals describe native frame installation.

### Follow-up probes and build receipts

With scan logging enabled, the focused external-script suite logged 17
scans in default mode and 18 with the full-DOM control. This verifies
scan reuse in the test scenario.

A deeper JavaScriptCore root probe on PID 22235 counted 3,033 roots,
2,986 objects and 3,210 references. It mapped caller addresses into the
verified executable. `Runtime.bind_event_target` originated the three
largest groups of 1,296, 133 and 104 roots. Event listener conversion
originated another 443 in the largest `event_callback_with_settings`
path. The probe reported zero dropped records and unmatched releases.
Its full audit passed at 22.49 s, with 348,343,944 B settled footprint.
The browser, driver and guard exited 0 at 771,850,240 B peak guard RSS.
These are explicit live root counts.

Managed attempts `20261127-145546-a18147c0`,
`20261127-150007-b77bba1c` and `20261127-150515-70042a91` exited 1
when the checkout changed before C preprocessing. Receipt
`20261127-150939-af5e55ee` compiled and passed smoke with both changes.
Its staged executable had SHA-256
`11505c884f9cf2d0d0441d56c09e1049386c01a4d40f5fe38cde9d1ba7084031`.
Build and smoke guards exited 0 at 7,659,225,088 B and 85,704,704 B
peak RSS. A reader lease blocked canonical publication and the worker
retired the staged executable after a newer request arrived.

`94e5f23c3` makes listener removal look up the incoming callback identity
and capture phase directly. This avoids allocating a callback record,
protecting the incoming value, or cloning the listener list for lookup.
The native EventTarget and DOM callback-identity suites passed. The new
fixture verified 128 removal misses, throwing and successful options
getters, and preservation of the registered listener until the matching
capture phase is removed. The only additional callback in the fixture's
native table was the registered listener. The managed rebuild for this
change started in receipt `20261127-153038-7c46ee7a`.

### Published production comparison

Receipt `20261127-151947-be855e39` published a single-unit C `-prod`
executable with SHA-256
`1dbe8e6ee6cce4078e034b9a9726d604b29153d8a1d1835f95d603c62dc7fe79`
and UUID `0EC1D9C4-33EC-3955-A899-CB9B2271A452`. It includes both
DOM history and script discovery changes plus the shared block-layout
snapshot change. The listener-removal change followed this seal.
Production build and smoke guards exited 0 at 7,673,888,768 B and
58,933,248 B peak RSS.

The six-launch comparison repeated the baseline ready-and-settle
protocol. The control set `VOX_RETAIN_REPEATED_TAG_HISTORY_UPDATES=1`
and `VOX_KEEP_FULL_DOM_SCRIPT_DISCOVERY=1` in the published Vox build.
All six complete audits and identity checks passed, and the browsers,
driver and guard exited 0.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 34352 | 15:29:35 | 22.35 s | 336,170,704 B | 817,156,488 B | 55 | 8.10→7.99 |
| Brave A | 35605 | 15:30:10 | 22.01 s | 328,048,608 B | 866,033,560 B | 53 | 7.99→8.67 |
| Control A | 36823 | 15:30:44 | 22.30 s | 343,576,248 B | 812,618,144 B | 55 | 8.67→8.83 |
| Control B | 38292 | 15:31:18 | 22.31 s | 351,981,288 B | 803,606,272 B | 54 | 8.83→9.39 |
| Brave B | 39756 | 15:31:53 | 22.01 s | 321,069,144 B | 844,505,128 B | 55 | 9.39→8.30 |
| Vox B | 40814 | 15:32:27 | 22.23 s | 355,176,192 B | 795,709,160 B | 54 | 8.30→8.17 |

The settled median was 345,673,448 B for default Vox, 347,778,768 B
for the same-executable control and 324,558,876 B for Brave. Default
Vox was 7,405,544 B lower than the control in pair A and 3,194,904 B
higher in pair B. Its settled footprint exceeded Brave's in both
pairs, leaving a median gap of 21,114,572 B. Sampled launch peaks
were lower for Vox in both pairs, with a median of 806,432,824 B
versus 855,269,344 B.

The comparison guard sampled 996,163,584 B peak process-tree RSS.
Separate readiness trials passed at 13.88 and 14.68 s on PIDs 41473
and 41789, with 688,881,664 B peak guard RSS. Both were slower than
the preceding baseline readiness observations. The builds and live
request timings differed.

Separate logging on PIDs 42105 and 42888 found 20 default scans and
23 full-DOM control scans. Their workloads encountered 218 and 200
candidate records across those scans respectively. Both completed the
audit and matched all seven body hashes. Settled footprint was
343,822,032 B and 351,440,616 B. The browsers, driver and guard
exited 0, with 740,835,328 B peak guard RSS. These two instrumented
launches verify that the discovery path runs on the live page.

Both candidate wheel launches passed the full live audit and used the
same native input schedule. All browser, driver and guard exits were 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| candidate-wheel-a | 44328 | 15:34:52 | 10.35 | 97.01 / 156.20 / 244.09 ms | 139/148 | 720 / 162 | 50.26 | 90.54 / 223.52 ms | 14.3060 s | 980,025,344 B | 11.65→10.77 |
| candidate-wheel-b | 45932 | 15:35:38 | 8.08 | 128.68 / 188.30 / 327.37 ms | 113/120 | 720 / 129 | 48.43 | 165.22 / 211.61 ms | 14.8465 s | 982,515,712 B | 10.62→12.35 |

They reached 12,028.5 and 12,025 CSS pixels, then returned to 2.5 and
0 pixels. The candidate missed the frame budget on over 93% of scroll
intervals in both trials. Its trials had higher host load than the
baseline. Line clamp, same-size SVG image replacement, inherited SVG
style changes, and paint-server ID collision matched pixel-exactly.
The reference comparison driver and guard exited 0 at 161,660,928 B
peak guard RSS.

The same-executable readiness follow-up used separate fresh launches
in default A, control A, control B, default B order. The first complete
audits on PIDs 52912, 53464, 53969 and 54458 landed at 14.27, 13.70,
13.68 and 14.59 s. All content and resource hash checks passed.
The browsers, driver and guard exited 0 at 692,633,600 B peak guard
RSS. Both default trials were slower than the matching controls.

An instrumented native wheel launch on PID 49458 counted 3,032 explicit
JavaScriptCore roots, 2,985 objects and 3,209 protection references at
20 s before input. At 35 s during input it counted 3,086 roots, 3,039
objects and 3,263 references. Both samples had zero dropped or
unmatched records. The main-task footprint at those instants was
384,437,968 B and 968,707,984 B. The probe measured the task footprint and
counted protection entries. The live audit passed and the browser, driver and guard
exited 0 at 958,038,016 B peak guard RSS.

A separate context probe on PID 51483 identified two active main-thread
JavaScriptCore contexts in one group. The document runtime created one
and the native function source registry created its dedicated context
in the same group. The page passed its complete audit at 22.67 s,
settled at 344,166,120 B and had zero dropped context events. The
browser, driver and guard exited 0 at 752,992,256 B peak guard RSS.

### Published listener removal

Receipt `20261127-153038-7c46ee7a` published a single-unit C `-prod`
executable at 15:42 MSK. Its SHA-256 was
`40e6e13bd710e1b82a6e0dfd0ff355789d44f83ee269bd6211854245ffbfbe9f`
and its UUID was `D292A83A-6895-365A-B375-708CB03CBDBA`. Sealed C
contains the callback-identity removal call. Build and smoke guards
exited 0 at 7,667,220,480 B and 97,255,424 B peak RSS. The production
smoke exercised DOM mutations, JavaScript click events and native wheel
routing, including ordinary element wheel listeners.

The initial four-launch cohort used the same protocol. Both Vox
launches passed full content and response hash checks. Their settled
footprints were 351,489,816 B and 346,722,000 B on PIDs 57354 and
58961. Brave PID 58120 failed an assertion and PID 58567 timed out
during verification. Both Brave attempts were terminated with exit
-9. The guard and driver exited 1 at 906,657,792 B peak guard RSS.
The temporary driver was updated for failure detail while the final
attempt was closing. This cohort has incomplete paired evidence.

A second four-launch cohort kept the same window, audit timing,
profiles, inputs, and process-footprint sampling. It saved Brave's
observed state before asserting audit results and captured the
failure location on exceptions. The browser identities matched the
first attempt. All four audits and Vox response hash checks passed.
The browsers, driver and guard exited 0 at 1,056,047,104 B peak
guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 61186 | 15:44:08 | 22.43 s | 335,154,824 B | 798,494,344 B | 55 | 13.31→12.74 |
| Brave A | 63032 | 15:44:42 | 22.01 s | 321,511,416 B | 831,446,936 B | 54 | 12.74→11.00 |
| Brave B | 64304 | 15:45:17 | 22.01 s | 329,277,528 B | 815,128,616 B | 55 | 11.00→10.58 |
| Vox B | 66045 | 15:45:51 | 22.31 s | 344,018,592 B | 803,458,840 B | 56 | 10.58→9.63 |

Vox settled at a median of 339,586,708 B and Brave at 325,394,472 B.
The two Vox trials exceeded their paired Brave trials by 13,643,408 B
and 14,741,064 B, leaving a 14,192,236 B median gap. Observed launch
peaks favored Vox in both pairs, with medians of 800,976,592 B and
823,287,776 B. The difference from the preceding production cohort
also includes live request, build, and host-load variation.

Two separate 250 ms readiness checks on PIDs 67969 and 68579
passed all content and resource checks at 15.18 and 14.59 s.
The browsers, driver and guard exited 0 at 684,867,584 B peak
guard RSS.

The two native wheel launches used the same input and audit protocol.
Both passed all content and resource checks. Browsers, drivers and
guards exited 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| event-wheel-a | 69481 | 15:47:08 | 9.96 | 102.74 / 172.72 / 224.90 ms | 134/149 | 720 / 162 | 48.06 | 93.21 / 205.12 ms | 14.9590 s | 964,804,608 B | 9.94→10.98 |
| event-wheel-b | 71440 | 15:47:55 | 12.97 | 76.76 / 129.36 / 199.92 ms | 169/185 | 720 / 207 | 50.41 | 81.31 / 180.35 ms | 14.2628 s | 964,935,680 B | 10.82→10.71 |

The document reached 11,992.5 and 12,031 CSS pixels and returned
to 0 in both trials. More than 89% of scroll intervals exceeded the
16.67 ms budget in each trial. These are native layer publication
measurements. The timing spread, host load, and differences between
production builds leave the effect of the listener change on scroll
throughput unresolved.

All four reference comparisons passed with zero differing pixels.
The comparison driver and guard exited 0 at 182,321,152 B peak RSS.

## Reusing script candidates and stacking plans

The first four trials repeated the two-pair footprint measurement on
single-unit C `-prod` receipt `20261127-153038-7c46ee7a`. Its verified
SHA-256 was
`40e6e13bd710e1b82a6e0dfd0ff355789d44f83ee269bd6211854245ffbfbe9f`
and its UUID was `D292A83A-6895-365A-B375-708CB03CBDBA`. The live page
ran on JavaScriptCore at a 1024×768 document viewport and backing
scale two. Both browsers used fresh private profiles and HTTP caches,
direct HTTPS, and retained OS caches. Audits at about 22 seconds
checked the correct page, 133 completed images, loaded fonts, and the
normalized 15,620-byte patch text. Vox also verified seven large
response hashes. The browser fingerprints and native assets matched
throughout the runs.

Process-tree physical footprint was sampled every 50 ms. The settled
number is a three-second median at the end of the twelve-second
observation after the first audit. Reported peaks are the maximum
simultaneous samples. The browsers, driver and 3 GiB guard exited 0
at 916,897,792 B peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 77723 | 15:52:14 | 22.30 s | 339,971,792 B | 798,297,904 B | 55 | 9.77→9.99 |
| Brave A | 79354 | 15:52:49 | 22.01 s | 327,524,272 B | 846,782,312 B | 55 | 9.99→11.17 |
| Brave B | 81147 | 15:53:23 | 22.01 s | 328,212,400 B | 829,628,288 B | 55 | 11.17→12.19 |
| Vox B | 82916 | 15:53:58 | 22.39 s | 364,367,568 B | 809,979,576 B | 54 | 12.19→10.87 |

Vox's settled median was 352,169,680 B against Brave's 327,868,336 B,
a 24,301,344 B gap. The observed peak medians were 804,138,740 B
and 838,205,300 B.

### Selector-index build and retained allocations

Receipt `20261127-154309-62aeef8c` published build
`8273ab499e9f4437ae7c619a29e047b4d892323189fb7d03991068509833bbe4`,
UUID `CA411556-71E2-3965-89B4-AC4F131BA377`, in the same C mode.
It included `f38b5d239`. A separate diagnostic checked the 80-byte
allocator block layout against its sealed C and matched the live UUID
and `vmemory_block_new_sized` range. PID 87027 passed the live audit at
22.48 s and settled at 354,127,592 B. At 29 s the probe observed
103,729 allocations and 103,327 retirements, leaving 402 live blocks
with zero dropped or invalid headers and zero residency errors.
The browsers, mapping command, driver and guard exited 0, with
987,365,376 B peak guard RSS.

The largest document scope held 134,316,032 B resident. Blocks that
opened during stacking-context plan construction held 9,437,184 B
across all allocations they served. Selector validation and graph
copying opened several other blocks. Main-thread base blocks held
34,930,688 B. A cache-body buffer growth call opened one of those
blocks. The growth call sites identify where an allocation triggered
a new block. The block totals include later allocations. The mapping
reported 106.8 MiB of dirty WebKit Malloc and 16 KiB of IOSurface.

Fresh uninstrumented pairs on this executable completed the same
content, body-hash and footprint protocol. All browsers, the driver
and guard exited 0 at 900,890,624 B peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 94058 | 16:00:49 | 22.31 s | 350,441,120 B | 799,329,928 B | 55 | 8.37→9.99 |
| Brave A | 94734 | 16:01:23 | 22.01 s | 314,302,360 B | 814,735,208 B | 55 | 9.99→9.78 |
| Brave B | 95472 | 16:01:58 | 22.00 s | 305,536,776 B | 840,015,696 B | 53 | 9.78→8.92 |
| Vox B | 96337 | 16:02:32 | 22.29 s | 356,110,056 B | 805,146,344 B | 56 | 8.92→9.48 |

The settled medians were 353,275,588 B for Vox and 309,919,568 B
for Brave, a 43,356,020 B gap. The observed peak medians were
802,238,136 B and 827,375,452 B. Vox's peak was lower in both pairs.
These launches ran after the preceding cohort. Live request timing,
host conditions and the available build all changed between cohorts.
The selector-index change was later reverted in `a454cd248`.

Two separate complete-content observations succeeded at 14.41 and
13.69 s on PIDs 3636 and 4556. Both browsers, driver and guard exited
0. Native wheel trials used 720 precise inputs, delta 16, one reversal
after 360 inputs, a nominal 60 Hz timer and 23 seconds after the title
matched. Both passed the full patch audit and resource checks.
The endpoint was completed native layer installation across the whole
input window.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| vox-a | 98411 | 16:03:42 | 11.76 | 83.24 / 166.34 / 211.56 ms | 156/171 | 720 / 195 | 49.46 | 70.08 / 190.77 ms | 14.5371 s | 969,375,744 B | 10.54→9.81 |
| vox-b | 120 | 16:04:29 | 11.27 | 88.62 / 157.52 / 206.61 ms | 154/165 | 720 / 177 | 49.09 | 87.79 / 225.98 ms | 14.6453 s | 981,024,768 B | 10.07→10.85 |

Maximum scroll offsets were 12,031 and 12,029.5 CSS pixels, with final
offsets of 6 and 2 pixels. The browsers, drivers and guards exited 0.

`e4046b59a` keeps the same candidate array across dynamic script
discovery polls. It compacts unprepared entries in order and reads
the source attribute once before preparation. The regression test
verified reuse across 128 polls and sequential late `src` and `type`
changes. Default and full-tree discovery test runs passed under the
3 GiB guard.

A separate load trace on PID 19264 completed the patch audit in
14.04 s. Its 22 successful logged script fetches finished by 2.58 s,
and both stylesheet fetches finished by 0.64 s. Successful image
requests continued in waves across the interval, with a median
worker duration of 0.26 s and the final logged completion at
14.29 s. The resource log includes requests outside the patch
audit. Browser, driver and guard exited 0 at 711,032,832 B peak
guard RSS.

A 240-input precision-wheel diagnostic on PID 13473 used a
90 ms stall threshold. It passed the full audit and response
checks. The browser, driver and guard exited 0 at 945,651,712 B
peak guard RSS. It recorded 17 stack samples across two long
callbacks, with zero drops or snapshot failures. Three stacks
contained filter-layer and IOSurface work, including two
filter-context releases. The stall sample is diagnostic.

`64377a85c` reuses the two stacking-plan arrays within one layout
and transfers their capacity when a new layout replaces it. Rebuilds
compare the old ordering to the temporary new plan before publishing.
Discarded array entries clear their borrowed box references. Recorded
raster bounds identify the stacking context generation, and viewport
candidate indices rebuild when the ordering is republished.

The paint-plan suite passed with default reuse, freshly allocated
buffers and arena poisoning. It verified storage reuse across a
stacking invalidation and a full relayout, retained display-list
stability and hit testing at the updated coordinates. The first
compile needed explicit V array types in a multi-value return.
Later attempts reached the 12 GiB guard in generic instance
checking. Emitting C separately with that extra compiler pass
disabled produced the complete test runner under the default
limit. Clang initially rejected combined framework flag strings.
Parsing those flags and compiling the same C passed at
5,255,921,664 B peak guard RSS. All three focused runtime guards
exited 0.

The 55 ms stall probe on PID 24355 repeated the 240-event input.
It recorded 120 samples across 32 callbacks, with zero drops and
snapshot failures. Filter code appeared in 58 stacks, Metal in 49,
and IOSurface in 33. The filter context release appeared in five
stacks. Categories overlap. The complete-content audit and response
checks passed. Browser, driver and guard exited 0 with 927,318,016 B
peak guard RSS.

### Production stacking-plan comparison

Receipt `20261127-160629-d47f2ac3` published single-unit C `-prod`
SHA-256 `9a044c1be29c746e1ae31ced00688d0880ed33646794f8f16fe1ba45b2950c3a`
and UUID `6350B8E3-C87B-37C1-B26A-650453F96C24`. The source seal
included the working paint-plan changes before the matching commit.
Its C contained array compaction for script discovery, publication
into reused stacking-plan buffers, and transfer on relayout. This
build also includes the selector-index restoration and shared
selector indexing changes. The build and smoke guards exited 0 at
7,674,658,816 B and 63,946,752 B peak RSS.

A separate 240-input diagnostic on PID 28953 verified the full audit
and all seven response hashes. Before input it logged 28 rebuilds
and reuse of both arrays in 21. Those reused vectors held 21,024
order entries and 104,163 steps in total. Their compiled element
sizes of 16 and 24 bytes represent 2,836,296 B of fresh vector
capacity the old path would have allocated over those rebuilds.
During the wheel window there was one non-reused rebuild of two
entries and eleven steps. The browser, driver and guard exited 0,
with 914,751,488 B peak guard RSS.

The unprofiled wheel comparison used the same production identity and
the 720-input protocol above. Fresh-buffer controls set
`VOX_REBUILD_STACKING_PLAN_BUFFERS=1`. All four launches passed the
complete content and seven response hashes. All browser, driver and
guard exits were 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| vox-a | 30520 | 16:16:23 | 15.03 | 69.69 / 104.31 / 166.98 ms | 184/203 | 720 / 229 | 53.23 | 75.89 / 180.13 ms | 13.5082 s | 977,584,128 B | 10.20→8.76 |
| control-a | 31654 | 16:17:07 | 16.93 | 60.56 / 92.28 / 169.42 ms | 206/228 | 720 / 257 | 53.39 | 64.23 / 0.32 ms | 13.4668 s | 994,934,784 B | 8.38→7.05 |
| control-b | 32604 | 16:17:52 | 18.24 | 56.98 / 84.35 / 164.50 ms | 227/247 | 720 / 279 | 53.08 | 63.12 / 0.26 ms | 13.5448 s | 967,606,272 B | 7.05→6.39 |
| vox-b | 33300 | 16:18:35 | 14.45 | 71.29 / 107.60 / 181.32 ms | 184/198 | 720 / 225 | 52.48 | 71.14 / 203.09 ms | 13.7010 s | 1,002,897,408 B | 6.39→7.29 |

Maximum scroll offsets fell between 12,034 and 12,066.5 CSS pixels.
All four returned to zero. Both fresh-buffer controls published
more scroll-changing frames per second than their default pairs.
The default and control trials saw different host load, especially
in pair A. The results leave scrolling performance open.

The first complete audits took 13.60 and 13.68 s on PIDs 33967 and
34215 in separate 250 ms readiness trials. Both passed the complete
content and resource checks, and the browser, driver and guard
exited 0 at 687,964,160 B peak guard RSS. The line-clamp, same-size SVG
image change, inherited SVG style and SVG ID collision comparisons
matched their references pixel for pixel. The driver and guard
exited 0 at 173,588,480 B peak RSS.

The six fresh footprint launches used the same published executable
for both Vox modes. The fresh-buffer control set
`VOX_REBUILD_STACKING_PLAN_BUFFERS=1`. Both Brave launches repeated the
same native-window setup, caches and audit. All six content checks
passed, along with the Vox response hashes. Browsers, driver and guard
exited 0 at 1,075,331,072 B peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 35554 | 16:20:14 | 22.23 s | 356,470,480 B | 812,093,112 B | 54 | 7.26→6.99 |
| Brave A | 36310 | 16:20:49 | 22.01 s | 308,715,248 B | 821,206,816 B | 54 | 6.99→7.14 |
| Control A | 36975 | 16:21:23 | 22.25 s | 353,799,840 B | 802,213,488 B | 55 | 7.14→7.10 |
| Control B | 37932 | 16:21:57 | 22.22 s | 359,108,328 B | 801,590,992 B | 55 | 7.10→6.57 |
| Brave B | 38648 | 16:22:32 | 22.01 s | 335,045,128 B | 845,242,816 B | 55 | 6.57→6.82 |
| Vox B | 39295 | 16:23:06 | 22.19 s | 352,390,840 B | 800,542,368 B | 55 | 6.82→7.12 |

Default Vox settled at a median of 354,430,660 B. Brave settled
at 321,880,188 B, leaving a median gap of 32,550,472 B.
The fresh-buffer control settled at 356,454,084 B. Default Vox was
2,670,640 B higher in pair A and 6,717,488 B lower in pair B
than the fresh-buffer control. A whole-process reduction remains
unconfirmed. Observed peak medians were 806,317,740 B for Vox,
801,902,240 B for the control and 833,224,816 B for Brave.
Vox's default startup peak was lower than Brave's in both pairs.

The separate 720-input instruction diagnostic on the same build
logged one two-entry rebuild per wheel window in each mode. Neither
wheel rebuild reused a vector. Before input, the fresh-buffer PID
40031 logged 34 rebuilds and the default PID 41337 logged 29, with
20 reusing both arrays. Both completed the audits, and all browser,
tool and guard exits were 0. Their peak guard RSS was 947,863,552 B
and 986,775,552 B. The respective main-process hardware counts were
118,111,372,626 and 120,980,852,447 instructions from first dispatch
through completion of the final dispatch and its native publication.
These instrumented launches completed 210 and 212 publications.
They establish the workload's plan-rebuild activity. The
uninstrumented wheel trials provide the observed throughput comparison.

The wheel runs used `VOX_TEST_WINDOW=1` and the 3 GiB
`run_memory_bounded` guard around `tools/measure_precise_scroll.py`
with `--url https://www.dota2.com/patches/7.42a --width 1024 --height 768
--chrome-height 112 --script-policy automatic --settle-seconds 23
--input-hz 60 --target-hz 60 --delta 16 --inputs 720 --reverse-every 360`.
The required title was `Dota Patch Notes - 7.42a`. Native audits used
`VOX_NATIVE_OBSERVATION_DELAY_MS=22000`. Short diagnostics used 240
inputs and a reversal after 120. The hardware-counter diagnostic set
`--instructions` and `VOX_STACKING_PLAN_BUFFER_DIAGNOSTICS=1`.
The reference checks used the pinned bundle through
`compare_screenshots.sh`.

## Image transfer refill and recyclable paint recording storage

The baseline used receipt `20261127-161907-9ba2c762`, single-unit C
`-prod`, with executable SHA-256
`738f6a0eed8791bb64c0af8482b710e955d97ffbafb5b0c04a93422a79486b51`
and UUID `B8C9017A-12C8-37EA-975C-9BF6B8286909`. All launches
used a fresh private profile and HTTP cache, direct live HTTPS,
a 1024×768 document viewport at backing scale 2, and the 3 GiB
guard. Brave 1.100.59 reported Chromium 158.0.8127.92. The process-tree
footprint uses 50 ms samples and the
median over the final three seconds of a 12-second settle after
the 22-second content audit. The reported peak is the highest
observed simultaneous footprint. Operating-system caches remain
warm between trials. The audit checks the live patch title and
normalized text, all 133 images and the seven large cached response
hashes on Vox. Brave's window is resized before navigation and its
document is checked over CDP. Vox's audit verifies the initialized
JavaScriptCore context.

| Cohort and launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Baseline Vox A | 48565 | 16:28:59 | 22.33 s | 349,966,080 B | 802,279,312 B | 53 | 8.72→8.31 | 0 |
| Baseline Brave A | 49141 | 16:29:34 | 22.01 s | 323,428,392 B | 837,541,880 B | 55 | 8.31→8.15 | 0 |
| Baseline Brave B | 50256 | 16:30:08 | failed | — | — | — | 8.15→9.00 | −9 |
| Baseline Vox B | 51125 | 16:30:30 | 22.32 s | 340,184,736 B | 785,452,632 B | 55 | 9.00→9.81 | 0 |
| Repeat Vox A | 74174 | 16:40:37 | 22.28 s | 342,920,888 B | 814,010,232 B | 54 | 10.74→9.94 | 0 |
| Repeat Brave A | 74718 | 16:41:12 | 22.01 s | 341,925,736 B | 814,358,352 B | 54 | 9.94→10.11 | 0 |
| Repeat Brave B | 76423 | 16:41:46 | 22.01 s | 324,198,200 B | 833,740,528 B | 55 | 10.11→12.74 | 0 |
| Repeat Vox B | 78195 | 16:42:21 | 22.42 s | 339,840,648 B | 784,158,320 B | 55 | 12.74→13.49 | 0 |
| Compact heap Vox A | 80983 | 16:43:24 | 22.39 s | 317,083,296 B | 781,520,904 B | 55 | 11.99→11.00 | 0 |
| Compact heap Brave A | 82808 | 16:43:59 | 22.01 s | 333,619,432 B | 847,994,776 B | 56 | 11.00→10.34 | 0 |
| Compact heap Brave B | 84133 | 16:44:33 | 22.01 s | 332,931,232 B | 831,381,640 B | 55 | 10.34→8.70 | 0 |
| Compact heap Vox B | 84955 | 16:45:08 | 22.23 s | 313,642,656 B | 783,093,528 B | 54 | 8.70→8.49 | 0 |

The first cohort failed because Brave B was still interactive with two
incomplete images at the audit. The driver killed that process and the
driver and guard exited 1 at 921,223,168 B peak guard RSS. The repeat
driver and guard exited 0 at 962,330,624 B. Repeat settled medians were
341,380,768 B and 333,061,968 B for Vox and Brave. The independent compact
heap run set `JSC_forceMiniVMMode=true` on the same Vox executable.
The driver and guard exited 0 at 1,019,232,256 B. Both pairs favored Vox,
with settled medians of 315,362,976 B and 333,275,332 B. The compact mode
was an explicit environment setting on this build. Commit `7abae9a6b`
made that policy the macOS default.

A separate allocation probe on the baseline pinned the allocator range
and 80-byte block header against the executable and its sealed C. PID
55867 passed the audit at 22.41 s and settled at 342,642,336 B. The probe
recorded 100,995 blocks opened and 100,616 retired, leaving 379 live with
zero dropped headers, invalid headers or residency errors. At 29 s the
largest document arena held 128,253,952 B resident. Blocks opened by replay
plan allocation in `viewport_record_display_list` held 12,926,976 B.
Disassembly at `0x100dc76d0` identifies the array allocation from its
48-byte elements and its capacity of phase commands plus paint steps.
The block total includes subsequent allocations in those blocks. The probe,
browser and guard exited 0 at 978,059,264 B peak guard RSS.

Commit `c3215d072` refills an ordinary transfer slot before decoding its
completed response and delivering callbacks. It limits each poll to the
batch present at entry and preserves the eight-transfer ceiling and CORS
queue priority. The loopback regression passed along with four existing
tests. The existing shared-thumbnail test counted four callbacks where
it expects two before consuming any response. The assertion reproduced
with both refill orders.

Commit `8f6783df7` keeps the first paint-plan allocation with the document.
When the native plan grows, subsequent allocations use a recyclable
arena. Relayout transfers the private workspace with the other recording
buffers. Published lists hold their own commands. The focused suite
passed in all three modes under the 3 GiB guard, with 135,659,520 B
peak RSS by default, 135,757,824 B with old allocations, and 54,853,632 B
with poisoning of the new arena. The tests cover repeated growth,
transfer across relayout, retirement and published-list validity.
C emission and compilation peaked at 3,817,897,984 B and 5,270,585,344 B.
The C-emission command disabled the compiler's extra generic-instance
pass and the resulting test binary ran all five tests.

### Default production memory versus Brave

Receipt `20261127-164107-e5139ab4` published single-unit C `-prod`
SHA-256 `349d966f111c758176343b65b8ac1582f689ffe7db515e8c531e28687c947db0`
and UUID `6B8FCBAF-3879-3E37-AA24-1E938ABC8563`. The AVIF library
SHA-256 was `ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The adblock helper SHA-256 was
`9a52066dc188c539e4ad62fd1eb64167bac82cd24bb58b514d9bfd4597f30799`.
The source seal
includes the working image and paint changes recorded in the two
commits above, the compact heap default, and the native selector query
storage change from `c7997a810`. The sealed C contains both comparison
switches and the new paths. The build guard exited 0 at 7,660,994,560 B
peak RSS. A fresh headless smoke launch ran the JavaScript DOM bridge
and click handler, and the browser and smoke guard exited 0.

All six memory launches completed the audits, and the driver and guard
exited 0 with 913,932,288 B peak guard RSS. The control uses the same
Vox binary with `VOX_RETAIN_DISPLACED_RECORDING_PLANS=1`.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 96973 | 16:52:02 | 22.51 s | 317,820,576 B | 783,650,800 B | 56 | 8.98→9.29 | 0 |
| Brave A | 98544 | 16:52:37 | 22.00 s | 337,059,568 B | 832,560,880 B | 54 | 9.29→7.86 | 0 |
| Control A | 99235 | 16:53:11 | 22.22 s | 302,534,208 B | 777,916,568 B | 55 | 7.86→6.34 | 0 |
| Control B | 99853 | 16:53:46 | 22.24 s | 312,217,200 B | 790,008,152 B | 53 | 6.34→5.86 | 0 |
| Brave B | 655 | 16:54:20 | 22.01 s | 341,778,256 B | 877,933,840 B | 55 | 5.86→5.94 | 0 |
| Vox B | 1618 | 16:54:54 | 22.22 s | 304,631,384 B | 776,032,384 B | 55 | 5.94→5.93 | 0 |

Default Vox used less settled memory in both pairs. The median was
311,225,980 B for Vox and 339,418,912 B for Brave, an 8.3% difference.
Observed simultaneous peak medians were 779,841,592 B and 855,247,360 B
and favored Vox in both pairs. The plan allocation control settled at
a median of 307,375,704 B. Default Vox used more memory than the
control in pair A and less in pair B. The whole-process savings from
recycling the plan alone remain inconclusive.

### Complete content and native scrolling

Separate readiness launches sampled the complete-content audit every
250 ms. The control uses `VOX_REFILL_IMAGE_QUEUE_AFTER_DECODE=1`.
All four audits and response checks passed. The driver and guard
exited 0 at 686,620,672 B peak guard RSS.

| Launch | PID | Start MSK | Complete content | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: |
| Vox A | 2398 | 16:55:31 | 9.49 s | 5.93→5.63 | 0 |
| Control A | 2554 | 16:55:41 | 13.81 s | 5.63→5.54 | 0 |
| Control B | 2842 | 16:55:55 | 7.60 s | 5.54→5.45 | 0 |
| Vox B | 2975 | 16:56:03 | 8.58 s | 5.45→6.12 | 0 |

Both default launches completed sooner than the earlier 13.60–13.68 s
observations on receipt `20261127-160629-d47f2ac3`. The same-build
refill comparison was mixed, with a faster default in pair A and a
faster control in pair B.

A diagnostic with `VOX_RECORDING_PLAN_GROWTH_DIAGNOSTICS=1` verified
growth on the live workload. PID 3233 passed the audit at 22.25 s.
Sixteen of 21 allocations used the recyclable arena. The previous
capacities across those growths total 63,072 bytes of array elements.
The largest new capacity was 6,134 entries. The earlier allocation
probe's block total includes all allocations in the blocks that opened
at that call site. The browser, driver and guard exited 0 at
669,646,848 B peak guard RSS.

Native wheel trials used the same precise-input protocol as the
previous cohort, with fresh processes and private caches. They used
`VOX_TEST_WINDOW=1` and the 3 GiB guard around
`tools/measure_precise_scroll.py` with
`--url https://www.dota2.com/patches/7.42a --width 1024 --height 768
--chrome-height 112 --script-policy automatic --settle-seconds 23
--require-title 'Dota Patch Notes - 7.42a' --inputs 720 --delta 16 --reverse-every 360 --input-hz 60 --target-hz 60`.
The network-policy argument was `direct live HTTPS; cold private profile and HTTP cache`.
Content audits used `VOX_NATIVE_OBSERVATION_DELAY_MS=22000`.
The control set `VOX_RETAIN_DISPLACED_RECORDING_PLANS=1`.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| vox-a | 3889 | 16:56:52 | 11.52 | 89.86 / 158.50 / 185.78 ms | 150/167 | 720 / 184 | 49.58 | 70.44 / 225.05 ms | 14.5018 s | 928,169,984 B | 6.01→6.86 | 0 |
| control-a | 5167 | 16:57:39 | 11.53 | 89.84 / 157.20 / 193.14 ms | 145/162 | 720 / 185 | 51.18 | 79.09 / 170.24 ms | 14.0478 s | 910,802,944 B | 7.19→8.03 | 0 |
| control-b | 8184 | 16:58:27 | 8.05 | 126.79 / 191.38 / 310.40 ms | 114/121 | 720 / 127 | 47.84 | 176.31 / 225.78 ms | 15.0279 s | 906,100,736 B | 9.46→13.07 | 0 |
| vox-b | 10504 | 16:59:15 | 10.11 | 95.36 / 179.76 / 215.13 ms | 138/148 | 720 / 157 | 49.12 | 95.80 / 218.49 ms | 14.6385 s | 912,441,344 B | 13.70→12.05 | 0 |

All four complete-content audits and cached response hashes passed.
The browsers, drivers and guards exited 0. The endpoint was completed
native frame installation after the outer view paint. Maximum scroll
offsets ranged from 12,025 to 12,097.5 CSS pixels, and final offsets
ranged from 0 to 4.5 pixels. The allocation control and default had
similar publication rates in pair A. Default Vox published more
scroll-changing frames in pair B. Host load rose during the last two
trials. Both default trials exceeded the 16.67 ms frame budget in
nine out of ten measured scroll intervals. The native scrolling
problem remains open.

The line-clamp, same-size SVG source change, inherited SVG style, and
SVG ID collision references matched pixel for pixel with the pinned
production bundle. The comparison driver and guard exited 0 with
169,639,936 B peak guard RSS.

A separate diagnostic on PID 13782 used 240 precise inputs,
`--reverse-every 120 --sample-stalls-ms 55`,
`VOX_SCROLL_RASTER_DAMAGE_DIAGNOSTICS=1` and
`VOX_CSS_FILTER_STAGE_TIMES=1`. It passed the content audit and
seven hashes. Before the input start marker, 5 of 24 raster records
reused pixels and no spatial filter completions were logged. From
the input start through the last measured publication, 84 of 86
raster records reused pixels. The other two exceeded the damage
budget. All 71 CSS spatial filter completions in that interval
used shared drop-shadow input. Median Core Image filter time was
6.64 ms and median filter-layer completion was 11.62 ms.

The stall probe recorded 398 stacks across 40 slow callbacks with
zero dropped samples or snapshot failures. CSS filter completion
appeared in 144 stacks, portable shadow drawing in 104, GPU surface
readback in 77 and Metal in 181. These categories overlap. The
probe recorded 86 publications from 240 inputs. One-minute host load
was 10.79→11.57 on 18 CPUs. The browser, driver and guard exited 0
at 863,027,200 B peak guard RSS.

## Partial tile transfers for rectangular shadows

The live wheel trace on receipt `20261127-164107-e5139ab4` used
single-unit C `-prod` executable SHA-256
`349d966f111c758176343b65b8ac1582f689ffe7db515e8c531e28687c947db0`
and UUID `6B8FCBAF-3879-3E37-AA24-1E938ABC8563`. PID 21689 passed
the full audit and seven cached response hashes. The trace recorded
216 blurred shadow geometry calls with filter clip metadata after
the input start marker. The tile grid covered the full leaf on 25
of those calls. The separate clip-bounded native path handled 78
blurred shadows. Before input, the grid covered 98 blurred shadow
geometry calls with filter metadata. This trace used 240 inputs and
completed 94 publications. Browser, trace driver and guard exited 0
at 849,936,384 B peak guard RSS, with host load 9.61→10.11.

Commit `2701a1b5a` uses the rectangular blur's existing analytic
coverage with partial tile transfers. The GPU still draws on the
same tile grid with the same sample count and coordinates. The
transfer size is the leaf's footprint inside that tile. The partial
transfer handles the axis-aligned rectangular blur with either shape
of cutout. `VOX_FULL_RECTANGULAR_SHADOW_TILES=1` selects the original
whole-tile route for matched comparisons.

The guarded leaf tests compared whole and partial transfers byte
for byte using fractional positioning, single and multiple samples,
a rectangular or rounded cutout, and transparent or mixed-alpha
backdrops. They also checked row padding. Both default and private
Metal transfers passed. A run that also disabled caching hit the
suite's existing assertion expecting cache hits. The private Metal
rerun used the enabled cache and passed. The final source-pinned
geometry suite passed with default, original rectangular shadow,
legacy whole-tile and private Metal modes, including existing
compositor and shadow reference checks. The final compiler guard
exited 0 at 5,646,876,672 B peak RSS. The four final 3 GiB runtime
guards exited 0 with observed peak RSS of 63,029,248 B, 46,874,624 B,
57,376,768 B and 61,964,288 B in that order.

### Memory of the preceding published bundle

Receipt `20261127-165922-641b598f` published single-unit C `-prod`
executable SHA-256
`d1e8a3336ac36db6cb306fa5de95a0d417098b54c68600e496ddd6c617594cf5`
and UUID `C63875CE-CB7A-3923-95CD-E83B8021E92D`. Fresh launches
repeated the 50 ms process-tree sampling, 22-second complete-content
audit and final three seconds of a 12-second settle. They used a
1024×768 document viewport at scale two, direct HTTPS, new private
profiles and HTTP caches, and retained operating-system caches.
Brave used a resized native window and CDP audit. Vox matched the
seven large response hashes. Both used the same 133-image and
normalized patch-text checks.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 31313 | 17:11:41 | 22.26 s | 301,321,792 B | 760,287,504 B | 55 | 7.59→7.88 | 0 |
| Brave A | 32636 | 17:12:16 | 22.01 s | 330,457,104 B | 828,596,144 B | 55 | 7.88→8.56 | 0 |
| Brave B | 33974 | 17:12:51 | 22.00 s | 325,591,176 B | 831,447,272 B | 54 | 8.56→9.02 | 0 |
| Vox B | 35184 | 17:13:26 | 22.16 s | 512,823,160 B | 975,245,872 B | 57 | 9.02→10.00 | 0 |

Driver and guard exited 0 at 1,231,159,296 B peak guard RSS. Vox
settled lower in pair A and higher in pair B. In pair B Vox first
fell to about 307 MB, climbed again around 15 seconds, and retained
about 512 MB through the end of the run. The footprint at the end
belonged to the Vox process. The two Vox audits had matching paint
and selected-element geometry. The median across the two launches
was 407,072,476 B for Vox and 328,024,140 B for Brave.

Two separate mapping diagnostics on the same bundle settled at
304,418,488 B and 303,304,256 B on PIDs 40332 and 41579, starting
at 17:15:42 and 17:16:16 MSK. The browser and guard exited 0 at
708,755,456 B peak guard RSS. All eight mapping commands exited 0.
The 30-second mappings showed 85.3 and 87.0 MiB of dirty WebKit
Malloc. These launches stayed near 304 MB. The cause of the
second rise in the unprofiled run remains unresolved.

An early trigger on PID 50189 recorded 754,208,248 B at 12.04 s
during initial rendering. It sampled CSS filter completion scanning
for opacity and then settled at 315,985,640 B. The mapping tool,
stack sampler, browser, driver and guard exited 0 at 761,004,032 B
peak guard RSS. A stricter trigger watched for more than 430 MB
after at least one second below 375 MB. All four launches finished
without triggering. PIDs 53138, 54762, 56239 and 57044 settled at
301,698,672 B, 300,535,408 B, 306,024,096 B and 318,361,296 B.
The four browsers, driver and guard exited 0 at 672,055,296 B
peak guard RSS.

### Native wheel input

The native wheel runs used `tools/measure_precise_scroll.py` under
the 3 GiB guard with `VOX_TEST_WINDOW=1`. They used 720 delta-16
precise wheel events, nominal 60 Hz, reversal after event 360,
and a 23-second settle measured from the matching title. The
document viewport was 1024×768 at scale two with 112 CSS pixels of
native chrome. All used automatic scripting, direct HTTPS, fresh
private profiles and HTTP caches, and retained OS caches. The native
audit at 22 seconds required the complete patch, initialized
JavaScriptCore, 133 completed images and seven response hashes.

The first two unprofiled launches used the preceding published
bundle. Both audits passed, and the browsers, drivers and guards
exited 0. Maximum positions were 12,098 and 12,031.5 CSS pixels
and final positions were 2.5 and 0.5 CSS pixels.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| published-wheel-a | 60523 | 17:26:30 | 12.28 | 84.79 / 147.91 / 201.40 ms | 160/175 | 720 / 201 | 50.45 | 89.14 / 189.06 ms | 14.2530 s | 939,917,312 B | 8.12→8.90 | 0 |
| published-wheel-b | 63089 | 17:27:15 | 12.79 | 79.46 / 123.63 / 216.28 ms | 167/179 | 720 / 202 | 51.39 | 85.18 / 181.15 ms | 13.9913 s | 907,608,064 B | 8.91→8.52 | 0 |

### Published rectangular shadow transfers

The managed build in `20261127-171031-dbf7b79a` compiled the change
and passed the headless smoke. A reader held the bundle lease and the
worker selected the newer queued revision. Receipt
`20261127-172022-b744fe9e` then published the change in single-unit
C `-prod` with SHA-256
`f679658273de5f0cee5377b8d98b03974fca49323a27bc95923578b5d5f11d14`
and UUID `5CBA4993-6C51-3AC5-B8DD-1B6B049A5254`.
The AVIF library SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.
The adblock helper SHA-256 was
`9a52066dc188c539e4ad62fd1eb64167bac82cd24bb58b514d9bfd4597f30799`.
Build and smoke guards exited 0 at 7,664,893,952 B and 39,550,976 B
observed peak RSS. The smoke checked script events and native wheel
routing.

The separate 240-input diagnostics enabled
`VOX_RECTANGULAR_SHADOW_TILE_DIAGNOSTICS=1`. Default PID 67884
logged 492 partial tile calls before input and 95 during input.
The four-byte pixel area summed across those calls was
720,393,984 B smaller before input and 131,048,448 B smaller during it.
These counts measure the difference from full tile area for the
recorded calls, including calls served by the leaf cache. The
whole-tile control PID 68597 logged zero partial tile calls.
The two launches completed 114 and 102 publications, passed the
full audit and seven hashes, and exited 0 along with their drivers
and guards. Observed peak guard RSS was 830,423,040 B and
852,918,272 B, respectively.

The unprofiled comparison alternated default and whole-tile launches
on the same executable and used the 720-input protocol above.
The endpoint was completed native frame installation after the
outer view paint. Throughput uses the complete input window.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| default-a | 69335 | 17:31:35 | 13.36 | 76.52 / 120.41 / 183.93 ms | 168/186 | 720 / 209 | 51.63 | 69.86 / 182.08 ms | 13.9269 s | 951,369,728 B | 7.64→8.29 | 0 |
| control-a | 70260 | 17:32:20 | 13.20 | 76.77 / 129.91 / 201.63 ms | 172/186 | 720 / 212 | 51.02 | 83.39 / 181.21 ms | 14.0913 s | 759,382,016 B | 8.42→8.64 | 0 |
| control-b | 71385 | 17:33:05 | 9.89 | 100.10 / 171.01 / 285.58 ms | 136/146 | 720 / 167 | 48.70 | 113.49 / 0.29 ms | 14.7625 s | 930,152,448 B | 8.82→10.05 | 0 |
| default-b | 73460 | 17:33:53 | 13.05 | 76.44 / 125.19 / 185.29 ms | 166/183 | 720 / 213 | 51.28 | 72.08 / 173.36 ms | 14.0212 s | 901,300,224 B | 10.04→11.56 | 0 |

All four complete-content and response-hash audits passed. Browser,
driver and guard exits were 0. The maximum offsets ranged from
11,960.5 to 12,099 CSS pixels, and final offsets were 0–0.5.
The default published 13.05–13.36 scroll-changing updates per second.
The whole-tile modes published 9.89–13.20. Default p95 intervals were
120.41 and 125.19 ms, with controls at 129.91 and 171.01 ms.
Host load changed within the pairs, especially during the final
two launches. The test observed shorter p95 intervals in both pairs.
About nine in ten default intervals exceeded the 16.67 ms budget.

The overflow-hidden box shadow, same-size SVG source change,
inherited SVG style and SVG ID collision reference tests matched
pixel for pixel on the published bundle. The comparison driver
and its 3 GiB guard exited 0 at 166,690,816 B observed peak RSS.

### Memory of the published shadow build

The default production run repeated the same two-pair memory
protocol and content audits with fresh browsers and profiles.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 75674 | 17:35:04 | 22.29 s | 306,089,560 B | 746,688,808 B | 57 | 11.36→10.64 | 0 |
| Brave A | 76733 | 17:35:40 | 22.01 s | 332,586,928 B | 829,611,952 B | 57 | 10.64→9.33 | 0 |
| Brave B | 77768 | 17:36:15 | failed | — | — | — | 9.33→8.49 | -9 |
| Vox B | 78354 | 17:36:37 | failed | — | — | — | 8.49→7.84 | -9 |

The first cohort failed its second pair. Brave reported a complete
document with only five patch images at the audit. Vox's second
launch returned an empty title at its audit. The driver killed
both failed launches and exited 1 with the guard at
1,150,484,480 B peak guard RSS. The first pair passed both full
audits, and Vox settled 26,497,368 B below Brave in that pair.

The repeat used the same build, endpoint and audit and kept all
four attempts. All browsers, driver and guard exited 0 at
1,198,735,360 B peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 79042 | 17:37:06 | 22.25 s | 299,929,200 B | 751,603,960 B | 57 | 8.17→8.13 | 0 |
| Brave A | 79869 | 17:37:41 | 22.01 s | 307,306,512 B | 834,527,248 B | 57 | 8.13→8.43 | 0 |
| Brave B | 80747 | 17:38:16 | 22.01 s | 355,901,384 B | 799,121,328 B | 57 | 8.43→8.30 | 0 |
| Vox B | 81540 | 17:38:51 | 22.28 s | 321,507,000 B | 764,219,808 B | 57 | 8.30→8.48 | 0 |

Vox used less settled memory than Brave in both complete pairs.
Median settled footprint was 310,718,100 B for Vox and 331,603,948 B
for Brave, a 6.3% difference. Observed peak medians were
757,911,884 B and 816,824,288 B. The 512,823,160 B settled run on
the preceding build remains unexplained.

## Checking spatial filter input for ink

The baseline trace used production receipt `20261127-172022-b744fe9e`,
single-unit C `-prod`, SHA-256
`f679658273de5f0cee5377b8d98b03974fca49323a27bc95923578b5d5f11d14`
and UUID `5CBA4993-6C51-3AC5-B8DD-1B6B049A5254`. PID 85226
started at 17:42:07 MSK and passed the complete patch audit and
seven response hashes. At 240 precise inputs the browser completed
96 publications. With the existing filter diagnostics, 774 empty
spatial filter inputs appeared before the input start marker and
92 appeared during the wheel trace. The 73 shared nonempty inputs
during the trace took a median 1,065.792 µs in the existing input
preparation stage. Browser, driver and guard exited 0 at
860,241,920 B peak guard RSS and host load 7.88→8.35.

Commit `cb3b72dd1` checks nine distributed pixels before scanning a
large spatial filter's input. Any nonzero word establishes ink.
The fallback checks every pixel, using one continuous span for
packed inputs and the row stride for padded inputs. The existing
empty checks still require proof across the complete source, and
Core Image receives the full source on a nonempty result.
`VOX_SCAN_SPATIAL_FILTER_INPUT_BY_ROW=1` selects the original scan.

All 20 optimized and ASan/UBSan native document canvas tests
passed, including the new scan checks for packed and padded rows,
different ink positions, complete transparency and nonzero bytes
in the padding. The 160-frame empty filter fixture preserved its
pixel results and submission counts. A separate native filter
source suite passed its input ownership, pixel and repeated-frame
checks. The sanitizer runs used a 16 MiB quarantine. An initial
test harness edit added a second declaration of the color-space
helper and failed to compile. Removing that edit restored the
canonical extractor. The corrected canvas guard exited 0 at
599,441,408 B observed peak RSS. The source fixture guard exited 0
at 777,666,560 B.

A separate 2048×1760 CPU bitmap diagnostic ran eight alternating
64-call batches per case with the exact scanner. Median empty
inputs took 271.83 µs with the new path and 274.83 µs with rows.
Center ink took 0.14 µs and 111.56 µs. A single late ink pixel took
267.75 µs and 262.69 µs. The bitmap diagnostic guard exited 0 at
195,330,048 B observed peak RSS.

### Measurements on the preceding published build

Receipt `20261127-173503-65396d57` published single-unit C
`-prod` SHA-256
`d2f5b251aecea5307816d78765e5940b8f2a096bd92a75f04ad4d97693243e1f`,
UUID `129A1AF8-31AB-3811-9DDE-F5FB39F55639`. This bundle includes
the transparent-backdrop blur change from `6d481e870`. The two
unprofiled native wheel launches used 720 delta-16 inputs at
nominal 60 Hz with reversal after 360. The window settled for
23 seconds after the matching patch title. Both used direct HTTPS
with private empty profiles and HTTP caches, the 1024×768 document
viewport at scale two, 112 CSS pixels of chrome and automatic
scripting. Both audits and all seven large response hashes passed.
The browsers, drivers and 3 GiB guards exited 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| published-a | 92171 | 17:48:17 | 8.59 | 123.39 / 177.06 / 292.29 ms | 119/129 | 720 / 136 | 47.86 | 104.69 / 204.70 ms | 15.0222 s | 924,762,112 B | 9.41→11.23 | 0 |
| published-b | 93407 | 17:49:05 | 10.77 | 92.60 / 147.83 / 227.40 ms | 144/155 | 720 / 172 | 49.94 | 88.15 / 183.53 ms | 14.3979 s | 921,092,096 B | 11.37→9.97 | 0 |

Maximal offsets were 12,025.5 and 12,096.5 CSS pixels. Final
offsets were 0 and 2.5 CSS pixels. The endpoint was completed
native frame installation after the outer view paint.

The fresh process-tree memory cohort used 50 ms samples and the
final three seconds of a 12-second settle following the 22-second
audit. All four launches checked the complete patch text and 133
loaded images. Vox also matched all seven large cached response
hashes. The driver and guard exited 0 at 1,213,923,328 B peak RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 94304 | 17:49:53 | 22.28 s | 306,433,672 B | 731,729,568 B | 57 | 9.97→10.10 | 0 |
| Brave A | 95061 | 17:50:28 | 22.01 s | 349,839,184 B | 840,408,888 B | 54 | 9.85→12.98 | 0 |
| Brave B | 96290 | 17:51:04 | 22.01 s | 335,486,920 B | 857,645,096 B | 57 | 13.54→16.57 | 0 |
| Vox B | 97487 | 17:51:39 | 22.24 s | 324,406,896 B | 742,362,736 B | 58 | 16.57→12.74 | 0 |

Vox was below Brave in both pairs. Median settled footprints were
315,420,284 B and 342,663,052 B, respectively, with observed peak
medians of 737,046,152 B and 849,026,992 B.

A separate 240-input stall trace on this bundle sampled PID 13651
using a 55 ms threshold. It recorded 606 stacks in 34 callbacks
with zero drops or snapshot failures. Portable shadow drawing
appeared in 230 stacks, GPU readback in 141, CSS filter completion
in 173 and the opacity row scanner in 59. The categories overlap.
Host load was 51.10→54.19 on 18 CPUs, so the observed 54
publications describe that instrumented launch. It passed the
complete audit and seven hashes. Browser, driver and guard
exited 0 at 829,865,984 B observed peak RSS.

### Managed build and live comparison

The attempts `20261127-174640-e90504b9` and
`20261127-175252-456573bc` both stopped before C preprocessing
because the shared checkout inputs changed after the build started.
Their guards exited 1 at 7,673,659,392 B and 7,663,697,920 B
observed peak RSS. The previous verified bundle remained available.

Receipt `20261127-180102-f9213e2c` published the updated single-unit
C `-prod` bundle at checkout head `304bdcc55`. Its sealed source
contained the committed scanner. The build guard exited 0 at
7,639,695,360 B peak RSS. The headless smoke guard exited 0 at
90,505,216 B, including the native wheel and ordinary wheel
listener checks. The executable SHA-256 was
`c272d824480e91cec102eb497803194c1b37b35e8064470940cfa4a01cd465ae`
and its UUID was `AAEE82FB-678C-3468-AD05-771AB3B32DA0`.
The AVIF library SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`
and the adblock worker SHA-256 was
`9a52066dc188c539e4ad62fd1eb64167bac82cd24bb58b514d9bfd4597f30799`.

Wheel trials used the preceding live protocol. The two scanner
modes shared the same executable, library identities, viewport,
network route and private profile setup. The control used
`VOX_SCAN_SPATIAL_FILTER_INPUT_BY_ROW=1`. Diagnostic launches
also set `VOX_SPATIAL_FILTER_INK_DIAGNOSTICS=1` and
`VOX_CSS_FILTER_STAGE_TIMES=1` and sent 240 inputs.

Both initial diagnostic launches showed the correct title but
only five loaded images at the audit. All 240 inputs reached
the window in each launch and the document remained at offset
zero. Default PID 46306 started at 18:15:16 MSK and recorded 245
publications at load 8.95→9.56. Row control PID 47201 started at
18:15:51 and recorded 317 at load 9.56→8.28. Both browsers exited
0. The drivers and guards exited 1 at 520,044,544 B and
691,847,168 B peak RSS because the document did not scroll.
The default logged no spatial scans. The control logged 437
empty row scans during the input window. These launches cannot
establish the path's costs on the complete page.

The four 720-input runs passed full document, live scrolling
and resource hash checks. The browsers, all four
drivers and their guards exited 0. The host had 18 CPUs.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| default-a | 47827 | 18:17:05 | 14.21 | 74.51 / 128.65 / 154.99 ms | 180/197 | 720 / 229 | 51.85 | 53.06 / 180.48 ms | 13.8667 s | 863,682,560 B | 8.09→11.22 | 0 |
| control-a | 49560 | 18:17:52 | 12.03 | 88.78 / 132.80 / 212.43 ms | 158/173 | 720 / 196 | 50.01 | 81.60 / 183.58 ms | 14.3781 s | 874,446,848 B | 12.96→28.10 | 0 |
| control-b | 53121 | 18:18:51 | 13.72 | 75.05 / 110.72 / 183.77 ms | 171/187 | 720 / 210 | 52.76 | 83.87 / 183.81 ms | 13.6282 s | 898,121,728 B | 29.94→30.25 | 0 |
| default-b | 54762 | 18:19:36 | 15.66 | 66.30 / 101.84 / 200.58 ms | 196/213 | 720 / 239 | 52.88 | 82.15 / 0.26 ms | 13.5975 s | 909,688,832 B | 28.78→19.28 | 0 |

Maximum offsets in launch order were 12,064, 12,062, 12,099.5
and 12,065.5 CSS pixels. The reverse pass returned each run to
zero. Both pairs showed more scroll-changing publications with
the shortcut. Host load rose during the first control and fell
during the second default launch, which limits attribution
to the scan. The default still exceeded its 16.67 ms budget
in 376 of 410 scroll intervals. The endpoint is completed native
frame installation.

`compare_screenshots.sh` used the pinned production executable.
The overflow-hidden box shadow, same-size SVG source change,
inherited SVG style and SVG ID collision reference tests all
had zero differing pixels. Its driver and guard exited 0 at
169,312,256 B peak RSS.

### Live memory versus Brave

The published default repeated the two-pair memory protocol
with fresh private profiles and direct HTTPS. Brave
`158.1.100.59` reported Chromium `158.0.8127.92` and retained
the preceding cohort's executable, framework and helper hashes.
All launches passed their document audits and Vox matched all
seven large resource hashes. The browsers, driver and 3 GiB
guard exited 0 at 1,234,059,264 B peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 56840 | 18:20:46 | 22.18 s | 306,613,872 B | 750,964,240 B | 57 | 15.48→13.54 | 0 |
| Brave A | 57602 | 18:21:20 | 22.00 s | 310,910,824 B | 830,660,408 B | 57 | 13.54→9.54 | 0 |
| Brave B | 58935 | 18:21:55 | 22.00 s | 313,499,520 B | 837,279,592 B | 57 | 9.54→8.01 | 0 |
| Vox B | 59702 | 18:22:30 | 22.18 s | 298,339,928 B | 735,777,040 B | 57 | 8.01→7.50 | 0 |

Vox used less memory at both measured endpoints in each pair.
The settled footprint medians were 302,476,900 B for Vox and
312,205,172 B for Brave, a 3.1% difference. Observed peak
medians were 743,370,640 B and 833,970,000 B, respectively.
The peaks are simultaneous process-tree samples and can miss
brief allocations. The 512,823,160 B settled Vox run on an earlier
bundle remains unexplained. The audit time is a fixed check
and does not measure first complete load.

### Repeat diagnostics

Both repeated 240-input launches passed the full live content
and resource audits. Browser, driver and guard exits were 0.
The path counts below separate preparation before the input start
from the trace between input start and completion.

| Mode | PID | Start MSK | Inputs / completed publications | Scans before input | Scans during input | Nonempty input preparation median / max | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | --- | --- | ---: | ---: | ---: |
| Rows | 61007 | 18:23:08 | 240 / 137 | 516 empty | 93 empty, 127 with ink | 649.583 / 1,451.708 µs | 826,507,264 B | 7.50→6.77 |
| Default | 62237 | 18:23:42 | 240 / 141 | 774 empty packed | 91 empty packed, 127 packed with ink | 678.083 / 1,371.958 µs | 851,820,544 B | 6.77→7.38 |

Every default scan used the packed fallback. The probe hit on the
focused bitmap fixture, and none of the nine sample positions had
ink on the live diagnostic. The timed stage covers input
preparation and its logging overhead. Its median was higher
with the shortcut enabled on this trace. The live trials confirm
the packed scan executes and leave the observed unprofiled
cadence difference unattributed. The user-visible scroll lag
persists on the measured build.

## Culling offscreen single-image spatial filters

The live trace on single-unit C `-prod` receipt
`20261127-180102-f9213e2c` used executable SHA-256
`c272d824480e91cec102eb497803194c1b37b35e8064470940cfa4a01cd465ae`
and UUID `AAEE82FB-678C-3468-AD05-771AB3B32DA0`. Native shape,
scroll damage and CSS filter diagnostics ran with the 55 ms
stall threshold. PID 69436 started at 18:28:24 MSK. It completed
240 inputs and 144 native publications. One-minute host load
on 18 CPUs was 6.44→6.71. Browser, driver and guard exited 0 at
838,369,280 B peak guard RSS. The complete live patch audit and
all seven large response hashes passed after correcting a
transcription in the expected hash. An earlier trace on PID
68216 started at 18:27:37 and completed 240 inputs and 147
publications. Its audit config lacked the required selector object. Its browser and guard also exited 0. Its guard sampled
844,922,880 B peak RSS.

During the verified trace, 138 spatial filter openings in
the reused-frame replay log had precisely one replaced-image
command followed by the filter end. The full filter input was
2048×1760 and the first logged thumbnail was 65×65 CSS pixels.
The scan logged 473 empty inputs before input, then 93 empty
and 131 nonempty inputs during the trace. The nonempty inputs
all used shared surfaces and drop shadows. Median input prep,
Core Image render and Quartz draw times were 574.38, 3,880.21
and 1,673.04 µs. CSS filter completion appeared in 31 of 43
sampled main-thread stacks across 13 stalls. Three included
surface readback. Counts can overlap.

In `39685242c`, a balanced single-image blur or drop-shadow
scope is skipped if the retained image's padded content
rectangle lies beyond the canvas and the filter's halo. The
bounds include the retained paint offset and transform. The
scope falls through for nested filter inputs, unresolved image
bitmaps, SVG filter graphs and zoomed replay. The surrounding
scope remains balanced. The same executable replays those
offscreen scopes with `VOX_REPLAY_OFFSCREEN_IMAGE_FILTERS=1`.

The focused C test compiled and ran in the default and original
replay modes. It covers an offscreen retained image, a shadow
whose halo can reach the viewport, the retained paint offset,
mask nesting and an unresolved bitmap. The first compile rejected two assertions that took the
address of mutable array elements. The corrected compile guard exited 0 at
6,444,892,160 B peak RSS, and both test processes and 3 GiB
guards exited 0. Their sampled peaks were 32,768 B and 245,760 B.

### Preceding published browser

The unprofiled wheel trials reused single-unit C `-prod` receipt
`20261127-182222-e1e98b7e`, executable SHA-256
`ba62480b12cfce36af4de4f53153dd19308edc4778146e49ea1ab18dab9ae408`
and UUID `98E8B63C-3726-3783-8145-7C59413C36C2`. The fixed
protocol used 720 delta-16 wheel events at nominal 60 Hz with
reversal at 360 and a 23-second settle after the title matched.
All runs used direct live HTTPS, new private profiles and caches,
retained OS caches, and a 1024×768 document viewport at scale
two with 112 CSS pixels of chrome. Both trials passed the full
document audit and seven response hashes. Browser, driver and
3 GiB guard exits were 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Published A | 81449 | 18:37:08 | 16.52 | 63.43 / 95.72 / 168.17 ms | 196/220 | 720 / 248 | 53.99 | 62.23 / 3.92 ms | 13.3171 s | 920,109,056 B | 7.18→7.81 |
| Published B | 82434 | 18:37:52 | 16.00 | 66.43 / 96.17 / 143.40 ms | 199/216 | 720 / 247 | 53.26 | 57.32 / 173.14 ms | 13.4998 s | 925,237,248 B | 8.23→8.52 |

The maximum scroll offsets were 12,032.5 and 12,098 CSS
pixels. Both ended at zero. The endpoint is completed native
frame installation after the outer view paint.

The preceding browser also completed two fresh memory pairs
against Brave `158.1.100.59`. As in the previous comparison,
the 50 ms process-tree sampler measured the first 22-second
document check and the final three seconds of a 12-second
settle after that check. All four browsers passed the patch
audit and exited 0. The driver and guard exited 0 at
1,225,768,960 B peak RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 84271 | 18:39:36 | 22.22 s | 306,826,840 B | 761,024,808 B | 56 | 7.41→7.10 |
| Brave A | 84945 | 18:40:11 | 22.01 s | 331,669,544 B | 822,747,152 B | 57 | 7.10→6.98 |
| Brave B | 85655 | 18:40:46 | 22.01 s | 358,703,264 B | 835,068,040 B | 56 | 6.98→7.42 |
| Vox B | 86563 | 18:41:21 | 22.21 s | 309,579,328 B | 755,568,912 B | 57 | 7.42→7.68 |

Vox was below Brave in both pairs. Settled medians were
308,203,084 B and 345,186,404 B, respectively. The observed
peak medians were 758,296,860 B and 828,907,596 B.

### Live cull diagnostic and replay ordering

The interim production receipt `20261127-183614-4d63b503` had
the first culling commit. The single-unit C `-prod` executable
had SHA-256
`d1a0958b02501b0c60c6b9afcc85fc5d650f88689b5948bac31c68b27141bd9d`
and UUID `FF2B1EAA-2F4C-314B-85E9-2241BB3B4167`. Its pinned
diagnostic pair each sent 240 wheel events after the complete
patch audit. Both passed all seven large resource hashes.

| Mode | PID | Start MSK | Inputs / completed publications | Empty scans before input / during input | Nonempty scans during input | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Default | 92032 | 18:44:46 | 240 / 109 | 425 / 60 | 115 | 860,585,984 B | 8.00→8.43 |
| Original replay | 93351 | 18:45:21 | 240 / 113 | 473 / 93 | 132 | 843,595,776 B | 8.47→7.68 |

Browsers, diagnostics and guards exited 0. The default logged 63
geometric culls before input and 1,572 during the trace. This
version counted some scopes already skipped by the damage plan.
The empty bitmap scan counts describe work actually performed.

Commit `434530bfe` consults scroll damage before the geometric
check. Layer scopes that were already skipped retain their
original replay order and pending underlay behavior. The later
cull counters count scopes selected for repaint. The focused
C test compiled again and both modes executed successfully.
The compiler and runtime guards exited 0 at 6,478,544,896 B,
32,768 B and 245,760 B peak observed RSS.

### Published culling with the damage check

Receipt `20261127-184446-d4193800` sealed the updated source
at `434530bfe` and published the single-unit C `-prod`
executable SHA-256
`7c118122894b92830dd6e0bb891e9269b159541146cb5cdd6fc5df151e9f8fc5`
and UUID `69C6C641-AB39-3C1E-8699-68B45FAD03C1`.
AVIF and adblock worker SHA-256 hashes were
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`
and `398a78e9436fbb204d3e7e838153ec3f483cf26f4cda5985f19105849a0d5b39`.
The build guard exited 0 at 7,672,184,832 B peak RSS.
The headless native wheel, ordinary wheel listener and
JavaScript smoke checks passed with guard exit 0 at 80,445,440 B.

The live wheel trials reused the preceding viewport and input
protocol. The two modes shared the executable, libraries and
runtime assets. The diagnostic pair used 240 inputs with
`VOX_OFFSCREEN_IMAGE_FILTER_DIAGNOSTICS`,
`VOX_SPATIAL_FILTER_INK_DIAGNOSTICS` and
`VOX_CSS_FILTER_STAGE_TIMES` enabled.

Both diagnostic launches passed the full content and response
hash checks. Browser, driver and guard exits were 0.

| Mode | PID | Start MSK | Inputs / completed publications | Culls before input / during input | Empty scans before input / during input | Nonempty scans during input | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Default | 98737 | 18:50:50 | 240 / 151 | 61 / 30 | 498 / 65 | 182 | 851,181,568 B | 4.86→4.52 |
| Original replay | 99088 | 18:51:25 | 240 / 144 | 0 / 0 | 516 / 99 | 177 | 864,845,824 B | 4.52→3.94 |

The 30 culls during input removed filter scopes that the damage
plan selected for replay. Total empty scan counts also varied
with the number of frames drawn. The remaining nonempty filters
took medians of 4,751.75 µs in the default trace and 4,961.17 µs
in the control, including input, Core Image and final draw.

The same-build unprofiled cohort alternated culling and original
replay for the four 720-input launches. Each browser, driver
and guard exited 0. All four passed the live content and
resource hash checks. The trial command was

```sh
VOX_TEST_WINDOW=1 sh tools/run_v_tool.sh run_memory_bounded \
  --limit-gib 3 --lock "$job/$mode.lock" --report "$job/$mode-guard.json" -- \
  python3 tools/measure_precise_scroll.py \
    --binary Build/v/Vox.app/Contents/MacOS/Vox \
    --url https://www.dota2.com/patches/7.42a --require-title 'Dota Patch Notes - 7.42a' \
    --width 1024 --height 768 --chrome-height 112 --script-policy automatic \
    --settle-seconds 23 --delta 16 --input-hz 60 --target-hz 60 --inputs 720 \
    --reverse-every 360 --network-policy 'direct live HTTPS; cold private profile and HTTP cache' \
    --env VOX_NATIVE_OBSERVATION_DELAY_MS=22000 \
    --env "VOX_CAPTURE_AUDIT_PATH=$job/$mode-audit.json" \
    --env "VOX_CAPTURE_AUDIT_CONFIG=$job/audit-config.json" --output "$job/$mode"
```

The original replay set `VOX_REPLAY_OFFSCREEN_IMAGE_FILTERS=1`
in the environment. The host and browser probes recorded
actual input timestamps and source asset identities.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| default-a | 99413 | 18:51:59 | 20.53 | 44.99 / 85.94 / 146.44 ms | 247/269 | 720 / 273 | 54.88 | 52.50 / 6.47 ms | 13.1017 s | 898,990,080 B | 3.94→4.55 | 0 |
| control-a | 721 | 18:52:43 | 18.21 | 56.26 / 87.50 / 149.26 ms | 226/245 | 720 / 252 | 53.45 | 52.77 / 8.66 ms | 13.4519 s | 889,159,680 B | 4.82→5.86 | 0 |
| control-b | 2959 | 18:53:27 | 19.41 | 54.93 / 81.33 / 137.73 ms | 229/252 | 720 / 257 | 55.37 | 47.21 / 4.71 ms | 12.9853 s | 929,153,024 B | 5.95→6.26 | 0 |
| default-b | 5014 | 18:54:10 | 18.24 | 57.21 / 86.88 / 128.20 ms | 218/242 | 720 / 248 | 54.19 | 48.46 / 0.19 ms | 13.2685 s | 873,644,032 B | 6.26→7.76 | 0 |

Maximum scroll offsets were 12,086, 12,066, 12,033.5 and
12,098 CSS pixels in launch order. All returned to zero.
The first pair favored culling and the second favored
original replay. Host load increased across the trials.
The default's p95 intervals were about 86 ms, and 465 of
511 intervals missed the 60 Hz budget. The comparison
leaves a consistent cadence improvement unestablished.

The pinned production browser matched the overflow-hidden box
shadow, same-size SVG source replacement, inherited SVG paint
server style and SVG ID collision references pixel for pixel.
The screenshot comparison and guard exited 0 at
156,712,960 B peak RSS.

A separate 800×600 fixture exercised two offscreen culls plus
a visible rounded thumbnail and an image near the viewport edge.
Both modes produced identical PNGs with SHA-256
`4d5a990217f4734d29fcd98c0a35ea50a55b29e01c3851259a086e1b10118ed1`.
The existing pixel tool failed to load its GC dylib after both
captures completed. A fresh `-gc none` compile of the canonical
pixel tool compared the same captures at zero tolerance and
reported zero differing pixels. That guard exited 0 at
280,117,248 B peak RSS.

### Memory against Brave

The final build repeated the fresh-launch process-tree
footprint comparison. Brave kept the same version, executable,
framework and helper hashes as the preceding comparison.
The first cohort's second Brave launch remained interactive
at the 22-second cutoff, with 133 patch images present. The
driver terminated it after the audit failure and finished the
remaining Vox trial. The first complete pair favored Vox.
The driver and 3 GiB guard exited 1 at 1,211,777,024 B
observed peak RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 8215 | 18:55:25 | 22.21 s | 306,728,512 B | 749,784,736 B | 54 | 8.03→8.24 | 0 |
| Brave A | 9356 | 18:56:00 | 22.01 s | 336,322,288 B | 824,975,136 B | 53 | 8.24→7.62 | 0 |
| Brave B | 10920 | 18:56:34 | failed | — | — | — | 7.62→6.99 | -9 |
| Vox B | 11739 | 18:56:57 | 22.17 s | 304,631,360 B | 760,713,512 B | 54 | 6.99→6.71 | 0 |

The full repeat kept the same inputs, sampling windows and
build. All four launches passed their complete audits. The
driver and guard exited 0 at 1,319,272,448 B peak guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 13001 | 18:57:34 | 22.18 s | 306,744,872 B | 752,685,280 B | 54 | 6.71→6.08 | 0 |
| Brave A | 13857 | 18:58:09 | 22.01 s | 357,932,952 B | 789,290,880 B | 54 | 6.08→6.48 | 0 |
| Brave B | 14796 | 18:58:44 | 22.02 s | 306,683,608 B | 843,652,872 B | 55 | 6.48→6.41 | 0 |
| Vox B | 15867 | 18:59:19 | 22.22 s | 308,612,696 B | 758,354,216 B | 54 | 6.41→6.95 | 0 |

Vox's settled median was 307,678,784 B and Brave's was
332,308,280 B, a difference of 7.4%. Pair B's settled Vox
footprint was 1,929,088 B higher. Vox's observed peaks
were lower in both pairs with a median of 755,519,748 B
against 816,471,876 B. The highest observed Vox peak in the
cohort was 758,354,216 B. The sampled launch comparison
leaves the cause of the earlier large peaks unresolved.

### First complete cold-load audit

A separate same-build comparison used fresh profiles and caches.
The native observation timer requested a document audit every
250 ms from launch. The endpoint required the full patch text,
133 loaded images, loaded fonts and the same seven large response
hashes. Its driver and guard exited 0 at
676,397,056 B observed peak RSS.

| Launch | PID | Start MSK | First complete audit | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: |
| Default A | 17138 | 18:59:56 | 7.73 s | 6.95→7.59 | 0 |
| Original replay A | 17397 | 19:00:04 | 13.46 s | 7.59→8.04 | 0 |
| Original replay B | 17882 | 19:00:17 | 19.22 s | 8.04→8.11 | 0 |
| Default B | 18588 | 19:00:37 | 7.69 s | 8.11→8.10 | 0 |

Both culling launches reached the first complete audit sooner
in this small live cohort. Response scheduling and host
activity varied across the cold launches. These observations
leave the amount of time saved by culling during load unresolved.

## Removing redundant isolated drop-shadow operations

Commit `1b5740717` simplifies the Core Image graph for a single
isolated CSS drop shadow. The blur receives the original
premultiplied input. The tint uses the blurred alpha and a
constant color, so extracting an alpha-only input does no
useful work for this graph. A zero offset also omits the affine
node. The renderer uses the full layer bounds and its original coordinates. `VOX_USE_LEGACY_CSS_DROP_SHADOW_GRAPH=1`
selects the original graph in the same executable.

The production-path native fixture compared 192 pairs byte for
byte. It covers shared and copied inputs, padded RGBA and BGRA,
sRGB and Display P3, zero and fractional offsets, eight radii,
partially transparent pixels and content at the image edge.
It also passed the full shared and copied filter publication
and repeated-frame checks. The color fixture passed all 3,072
alpha and tint comparisons. All 20 optimized and ASan/UBSan
document canvas checks passed. The sequential 3 GiB guard
exited 0 at 795,426,816 B observed peak RSS.

A separate native diagnostic on 2048×1760 sources tested 48
cases at each output crop alignment. The reference used the
original full output. The crop gate required exact pixels.

| Device-pixel alignment | Full-input crops with differing pixels | Compact-input crops with differing pixels |
| --- | ---: | ---: |
| 64 | 2 / 48 | 34 / 48 |
| 128 | 1 / 48 | 34 / 48 |
| 256 | 1 / 48 | 34 / 48 |
| 512 | 1 / 48 | 34 / 48 |

A compact source padded back to full extent matched the
unfiltered input in all 48 cases. Its filtered output differed
in all 48. A follow-up verified the source ink bounds directly
from the original raster and reproduced the differences. The
two crop diagnostics exited 0 at 121,208,832 B and
158,236,672 B observed peak guard RSS. The crop variants were
discarded.

Eight alternating 32-render batches at 2048×1760 compared
the simplified graph and original graph. The median batch took
149.18 ms with the shortcut and 149.54 ms with the original.
Both versions also matched the pixels in the separate
192-case probe. That guard exited 0 at 151,224,320 B observed
peak RSS. These timings describe the native fixture.

### Preceding production browser

The fresh unprofiled wheel runs used single-unit C `-prod`
receipt `20261127-185730-da0b8a03`, executable SHA-256
`df5da182c89ad0d362e12c42dd2aec3a8792cb5ed6a5c1190c60b934703e40f8`
and UUID `96ADEA88-8F3C-3CD2-BA0A-89835ABF26C3`.
They repeated the earlier native wheel command and full
live audit. Each run used a 1024×768 document viewport at scale
two, direct HTTPS, a fresh private profile and HTTP cache,
and a 23-second title settle. The probe sent 720 precise
delta-16 inputs at nominal 60 Hz and reversed after 360.
All 133 images and seven large response hashes passed. Both
browsers, drivers and 3 GiB guards exited 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Baseline A | 33251 | 19:08:39 | 22.36 | 46.05 / 67.16 / 110.15 ms | 269/293 | 720 / 299 | 54.88 | 44.68 / 3.87 ms | 13.1019 s | 932,806,656 B | 6.64→6.19 |
| Baseline B | 34821 | 19:09:27 | 19.75 | 50.42 / 85.25 / 110.31 ms | 238/262 | 720 / 267 | 54.19 | 44.18 / 4.16 ms | 13.2676 s | 878,854,144 B | 6.02→6.11 |

Offsets reached 12,096 and 12,065 CSS pixels and returned to
0.5 and 3 CSS pixels, respectively. The endpoint was
completed native frame installation after the outer view paint.

The initial memory cohort on this baseline used the previous
22-second audit and 12-second post-audit settle. Both Brave
launches remained interactive and had 95 and 102 of the 133
images loaded at the cutoff. Their browsers were terminated
after the failed checks. The overall driver and guard exited
1 with 1,217,019,904 B observed peak RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 37586 | 19:10:46 | 22.17 s | 312,299,096 B | 753,225,928 B | 6.09→5.99 | 0 |
| Brave A | 38809 | 19:11:21 | failed | — | — | 5.99→6.23 | -9 |
| Brave B | 39761 | 19:11:43 | failed | — | — | 6.23→8.18 | -9 |
| Vox B | 40576 | 19:12:06 | 22.18 s | 302,517,824 B | 747,835,496 B | 8.18→7.47 | 0 |

The published candidate comparison moved the memory audit to
35 seconds for both browsers. The candidate samples every 50 ms and settles for 12 seconds
after its audit.

### Published graph comparison

Receipt `20261127-190808-81e2260f` sealed the exact committed
native input and published single-unit C `-prod` executable
SHA-256
`841e76e9a61da54866baa8b02333cd42b28ec891c38c1e11c5bc53ae75f71f52`
and UUID `C7D78987-35F1-34B1-A3D3-85270D5702CF`.
The AVIF library SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`
and the adblock worker SHA-256 was
`398a78e9436fbb204d3e7e838153ec3f483cf26f4cda5985f19105849a0d5b39`.
The build guard exited 0 at 7,671,562,240 B peak RSS.
The headless wheel, ordinary wheel listener and JavaScript smoke
checks passed. Their guard exited 0 at 45,121,536 B sampled RSS.

The diagnostic pair used the same native wheel command as
the baseline, supplying `--inputs 240 --reverse-every 120` and
enabling `VOX_CSS_DROP_SHADOW_GRAPH_DIAGNOSTICS` and
`VOX_CSS_FILTER_STAGE_TIMES`. The unprofiled pair of pairs
used 720 inputs per trial. The control enabled
`VOX_USE_LEGACY_CSS_DROP_SHADOW_GRAPH=1` in both cases.
The test used fresh processes and pinned all runtime inputs.

Both 240-input diagnostics passed the full page audit and all
seven resource checks. All browser, driver and guard exits
were 0. No isolated drop shadows were logged before input.
During input the live shadows used a CSS offset of (0, 3)
and a blur radius of 4. The alpha-extraction shortcut was
active in the default mode. The live shadows still used
their affine translation.

| Mode | PID | Start MSK | Inputs / completed publications | Isolated drop shadows during input | Median graph prep / Core Image render / total completion | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Default | 46335 | 19:14:36 | 240 / 118 | 134 | 63.96 / 3,937.69 / 6,339.06 µs | 836,042,752 B | 6.26→6.40 |
| Original | 48018 | 19:15:10 | 240 / 131 | 154 | 57.98 / 3,594.17 / 5,629.56 µs | 856,489,984 B | 6.40→5.43 |

The legacy trace completed more publications and had shorter
median filter stages. The traces included logging and ran
under different host load. They establish which graph was
used during wheel input.

The four 720-input launches passed both page and resource audits.
Browser, driver and guard exits were 0. The unchanged
unprofiled wheel command from the preceding comparison used
the same binary and native library identities for all four runs.
The host had 18 CPUs.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| default-a | 49840 | 19:15:44 | 23.45 | 44.01 / 64.80 / 107.03 ms | 286/310 | 720 / 315 | 54.39 | 44.07 / 0.14 ms | 13.2191 s | 891,912,192 B | 5.64→5.65 | 0 |
| control-a | 51909 | 19:16:26 | 22.96 | 44.31 / 68.50 / 111.23 ms | 282/307 | 720 / 312 | 53.78 | 44.29 / 2.74 ms | 13.3686 s | 954,499,072 B | 5.65→5.21 | 0 |
| control-b | 53497 | 19:17:17 | 23.10 | 44.76 / 65.89 / 103.38 ms | 282/308 | 720 / 314 | 53.92 | 43.11 / 3.22 ms | 13.3339 s | 944,439,296 B | 5.21→4.90 | 0 |
| default-b | 54663 | 19:18:06 | 22.53 | 45.08 / 68.63 / 109.82 ms | 268/294 | 720 / 298 | 55.09 | 47.10 / 8.76 ms | 13.0518 s | 891,338,752 B | 4.90→5.33 | 0 |

Maximum offsets in launch order were 12,059, 12,054.5, 12,056.5
and 12,065 CSS pixels. Final offsets were 0, 0, 0 and 6
CSS pixels. The first pair favored the shorter graph for
throughput and p95 intervals. The second pair favored the
original graph. In the default mode 554 of 604 intervals
exceeded 16.67 ms. The sample establishes continued wheel lag
at the native frame installation endpoint.

The shorter graph's sampled process-tree RSS peak was lower
in both wheel pairs by 62,586,880 B and 53,100,544 B. This is
the memory guard's observed RSS, including the driver and
probe. The physical-footprint comparisons below use a separate
launch, audit and settle protocol.

The overflow-hidden box shadow, SVG source replacement at the
same size, inherited SVG paint-server style and SVG ID collision
browser references each had zero differing pixels.
`compare_screenshots.sh` used the pinned production executable
and exited 0 with its guard, at 154,730,496 B peak RSS.

### Memory against Brave

The fresh-launch cohort used the same executable as the wheel
tests and Brave `158.1.100.59` with Chromium `158.0.8127.92`.
Brave's executable, framework and helper hashes matched the
baseline cohort. Native windows used the same document viewport,
backing scale, direct HTTPS and fresh private profiles. Both
browsers had to pass the 35-second full document audit.
The 50 ms process-tree physical footprint sampler used the
last three seconds of a 12-second settle for the settled metric.

The first cohort had a complete first pair. The second Vox
launch showed a navigation error at its audit. The driver
terminated that launch. Driver and guard exits were 1
at 1,205,501,952 B observed peak RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 56139 | 19:19:12 | 35.15 s | 310,283,840 B | 751,210,576 B | 54 | 5.10→5.97 | 0 |
| Brave A | 57037 | 19:19:59 | 35.01 s | 344,399,816 B | 806,985,600 B | 53 | 5.97→5.94 | 0 |
| Brave B | 58707 | 19:20:47 | 35.02 s | 295,739,144 B | 812,523,368 B | 54 | 5.94→9.43 | 0 |
| Vox B | 59820 | 19:21:35 | failed | — | — | — | 9.43→8.19 | -9 |

The full repeat passed all four audits in fresh processes.
Browser, driver and guard exits were 0. The guard measured
1,275,019,264 B observed peak RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 61314 | 19:22:13 | 35.16 s | 310,103,664 B | 759,058,488 B | 55 | 7.86→6.55 | 0 |
| Brave A | 62610 | 19:23:00 | 35.01 s | 318,938,888 B | 842,669,736 B | 54 | 6.55→6.61 | 0 |
| Brave B | 64523 | 19:23:48 | 35.02 s | 321,102,008 B | 826,253,400 B | 54 | 6.64→6.19 | 0 |
| Vox B | 66408 | 19:24:36 | 35.19 s | 309,595,784 B | 745,214,104 B | 54 | 6.19→5.68 | 0 |

Vox used less memory at both endpoints in both pairs. The settled
medians were 309,849,724 B for Vox and 320,020,448 B for Brave,
a difference of 3.2%. Their observed peak medians were
752,136,296 B and 834,461,568 B, respectively. The guard's sampled
RSS and the browser process-tree physical footprint use different
metrics. The live wheel traces recorded no isolated drop shadows
before input. Their results leave the page's cold-load time
outside this graph comparison.

## Reusing empty spatial-filter surfaces within a frame

Commit `1325f58ef` lets later spatial filters in the same
paint take a single released IOSurface of matching dimensions.
Eligibility requires a full scan proving the source contains
zero pixels. Empty inputs exit before creating a Core Image
source. Quartz's data-release callback checks the frame token
and IOSurface use count. The next filter creates a fresh
CGContext for the bytes. The cache holds at most one surface
of 16 MiB or less and the font compositing pass releases it
at its end. `VOX_DISABLE_EMPTY_CSS_FILTER_SURFACE_REUSE=1`
selects the original allocation and AppKit context lifetime.

The focused fixture checked a retained bitmap context, an empty
source reused after release, a fresh clip on the reused bytes,
a painted source handed to Core Image, and disposal at the frame
boundary. The two output images matched byte for byte. The
initial fixture found AppKit's temporary graphics-context
references kept the empty bitmap alive. Scoped autorelease
pools now bound the lifetime of those temporaries for eligible
sources. With the new fixture run first, two intermediate runs
exceeded the existing repeated-frame RSS allowance. The final
fixture runs after the original repeated-frame checks to keep
their warm-up order. It passed the original RSS limits.
All 20 optimized and ASan/UBSan canvas checks passed. The final
3 GiB guard exited 0 at 805,765,120 B observed peak RSS.

An isolated native fixture ran eight alternating batches of
24 frames at 2048×1760 device pixels with six empty filters
per frame. Each reuse batch recycled 120 surfaces. The median
batch was 57.17 ms with reuse and 180.87 ms with original
allocation. The fixture driver and guard exited 0 at
196,050,944 B observed peak RSS. This endpoint is native
bitmap rasterization for an empty-layer fixture.

### Preceding production browser

The baseline wheel trials used single-unit C `-prod` receipt
`20261127-192649-759b6f71`, executable SHA-256
`1a3e3e916d7ced84912298eec1f0ffad9571401019640df29c0cf5796f2ae4c2`
and UUID `05C80A9B-F20C-3E9B-84AD-F3C2E750258F`.
The command followed the earlier native wheel protocol with
fresh profiles and HTTP caches, direct HTTPS and retained OS
caches. The document viewport was 1024×768 at backing scale
two and the chrome occupied 112 CSS pixels. Both launches
settled for 23 seconds after the title matched and sent 720
delta-16 wheel events with reversal after 360. Both passed the
full patch audit and all seven large response hashes. Browser,
driver and 3 GiB guard exits were 0.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Baseline A | 620 | 19:39:53 | 20.78 | 49.77 / 74.10 / 114.33 ms | 251/273 | 720 / 278 | 54.74 | 42.56 / 4.03 ms | 13.1353 s | 925,614,080 B | 7.77→7.05 |
| Baseline B | 2135 | 19:40:41 | 20.17 | 49.77 / 77.27 / 136.49 ms | 245/270 | 720 / 274 | 53.72 | 45.59 / 1.09 ms | 13.3839 s | 927,367,168 B | 7.29→6.86 |

Maximum scroll offsets were 12,064.5 and 12,058 CSS pixels
and both final offsets were zero. The endpoint was native frame
installation after the outer view paint.

### Published frame-local reuse

The managed single-unit C `-prod` build from receipt
`20261127-193523-cf4985cb` verified native input SHA-256
`d30ec972c8bef76c1f04014e9cf00dfab394aa52c674625bf7fbfeebfef12c46`
against the final committed source. Its executable SHA-256
was
`441ceeffb67db4bf1033e7f9ce898a50f227e1658613c9541eb2dae9bcdb7377`
and its UUID was `7A8A015E-997F-379C-B6E9-E2538F105DDE`.
The AVIF library SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`
and the adblock worker SHA-256 was
`398a78e9436fbb204d3e7e838153ec3f483cf26f4cda5985f19105849a0d5b39`.
The build guard exited 0 at 7,678,492,672 B peak RSS.
The headless wheel, ordinary wheel listener and JavaScript
smoke checks passed at 31,653,888 B sampled guard RSS.

The live pair used the same wheel command as above with
`--inputs 240 --reverse-every 120` and
`VOX_EMPTY_CSS_FILTER_SURFACE_REUSE_DIAGNOSTICS=1` and
`VOX_EMPTY_SPATIAL_FILTER_DIAGNOSTICS=1` in the environment.
The control selected the original allocator and context
lifetime. The trace separates events before the input start
marker from events within the wheel window.

Both traces passed the full page and resource audits. The browser,
driver and guard exits were 0. All counted surfaces were 2048×1760
and all empty inputs were CSS drop shadows.

| Mode | PID | Start MSK | Inputs / completed publications | Empty filters before / during input | Reuses before / during input | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Reuse | 4934 | 19:42:27 | 240 / 127 | 795 / 67 | 774 / 57 | 859,848,704 B | 10.04→8.56 |
| Original | 5937 | 19:43:01 | 240 / 126 | 640 / 67 | 0 / 0 | 863,404,032 B | 8.84→8.39 |

The default reused backing storage in both phases. A reuse
stands for a fresh IOSurface creation avoided on that call.
The before-input window includes load and the matching-title
settle. These instrumented counts describe path eligibility.

The four unprofiled launches used 720 inputs and alternated
reuse and original allocation on the same executable. All
four passed the full patch audit and seven response hashes.
Each browser, driver and 3 GiB guard exited 0. The host had
18 CPUs.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max | Over 16.67 ms | Inputs / completed publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| default-a | 7658 | 19:43:40 | 22.11 | 46.23 / 73.49 / 121.27 ms | 263/289 | 720 / 293 | 55.02 | 51.39 / 10.83 ms | 13.0686 s | 882,950,144 B | 8.68→8.80 | 0 |
| control-a | 9735 | 19:44:23 | 23.09 | 44.49 / 66.77 / 108.78 ms | 278/301 | 720 / 305 | 55.16 | 44.13 / 8.33 ms | 13.0352 s | 906,248,192 B | 8.80→7.97 | 0 |
| control-b | 11180 | 19:45:17 | 19.10 | 55.26 / 84.20 / 147.77 ms | 224/248 | 720 / 252 | 55.37 | 63.62 / 10.36 ms | 12.9852 s | 909,524,992 B | 8.05→7.87 | 0 |
| default-b | 12869 | 19:46:00 | 22.04 | 46.88 / 71.90 / 90.19 ms | 265/291 | 720 / 295 | 54.46 | 43.32 / 6.41 ms | 13.2019 s | 925,663,232 B | 7.87→6.94 | 0 |

Maximum offsets in launch order were 12,030.5, 12,060.5,
12,102 and 12,093 CSS pixels. Final offsets were 2, 0, 0.5
and 0 CSS pixels. The first pair favored the original path
for timing and the second favored reuse. Peak guard RSS was
23,298,048 B lower with reuse in the first pair and
16,138,240 B higher in the second. The default missed the
16.67 ms budget in 528 of 580 scroll intervals. The reused
surface reduces allocation calls. The live comparison leaves
a consistent throughput or RSS improvement unestablished.

The overflow-hidden box shadow, same-size SVG source change,
inherited SVG paint-server style and SVG ID collision matched
their references pixel for pixel. The comparison driver used
the pinned production executable. It and its guard exited 0
at 155,353,088 B peak observed RSS.

### Memory against Brave

The fresh-launch cohort used the same Vox executable and Brave
`158.1.100.59` with Chromium `158.0.8127.92`. Brave's executable,
framework and helper hashes were stable throughout. The Brave
launcher SHA-256 was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and the core framework SHA-256 was
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
Both engines
used the same document viewport and scale, fresh private profiles,
direct HTTPS and retained OS caches. Vox also used private HTTP
caches. At 35 seconds both browsers passed an audit requiring
the requested page, loaded fonts, all 133 images and the same
15,620-byte patch text after normalizing generated UUIDs. All
seven large Vox response hashes matched. The settled measurement
is the median of the final three seconds of the 12-second
post-audit observation. Both engines used the same process-tree
physical footprint sampler at 50 ms intervals. The observed
peaks are the maximum simultaneous samples since launch.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 15180 | 19:47:06 | 35.18 s | 368,332,376 B | 798,019,928 B | 54 | 6.96→5.21 | 0 |
| Brave A | 16107 | 19:47:54 | 35.02 s | 339,304,656 B | 825,893,024 B | 53 | 5.21→4.85 | 0 |
| Brave B | 17170 | 19:48:41 | 35.01 s | 343,187,328 B | 805,379,944 B | 55 | 4.85→4.63 | 0 |
| Vox B | 18277 | 19:49:29 | 35.15 s | 309,644,840 B | 743,248,072 B | 53 | 4.63→4.11 | 0 |

Vox's observed peak was lower in both pairs. The peak medians
were 770,634,000 B for Vox and 815,636,484 B for Brave. Vox
settled 29,027,720 B above Brave in pair A and 33,542,488 B
below in pair B. The settled medians were 338,988,608 B for
Vox and 341,245,992 B for Brave. The result leaves consistent
settled-memory use below Brave unestablished. The memory driver
and 3 GiB guard exited 0. The guard measured 1,251,065,856 B
peak RSS across the guarded process tree.

### First complete cold-load audit

Four additional fresh Vox launches used the same network and
viewport conditions and alternated reuse and original allocation
on the same executable. The driver checked audit output emitted
at 250 ms intervals. The endpoint was the first observed
complete patch audit with all 133 images, loaded fonts, the
normalized patch text and the seven large response hashes.
This measures complete document readiness from process launch.

| Mode | PID | Start MSK | First complete audit | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: |
| Reuse A | 19265 | 19:50:18 | 8.66 s | 4.11→4.40 | 0 |
| Original A | 19421 | 19:50:27 | 8.48 s | 4.40→4.88 | 0 |
| Original B | 19585 | 19:50:36 | 13.98 s | 4.88→5.28 | 0 |
| Reuse B | 19960 | 19:50:50 | 7.43 s | 5.28→4.85 | 0 |

One pair favored each mode. The driver and 3 GiB guard
exited 0 at 713,785,344 B observed peak RSS.

### Settled footprint with the original allocation control

The same Vox executable repeated the memory protocol in
alternating order against its original filter allocation and
AppKit context lifetime. Each fresh launch passed the complete
page and seven-response audits. The browser, driver and 3 GiB
guard exits were 0. The guard measured 693,993,472 B peak RSS.

| Mode | PID | Start MSK | Audit | Settled footprint | Observed peak footprint | Settled samples | One-minute load | Browser exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Reuse A | 20130 | 19:50:59 | 35.16 s | 303,517,272 B | 743,476,680 B | 53 | 4.85→4.02 | 0 |
| Original A | 20851 | 19:51:46 | 35.14 s | 341,282,440 B | 781,275,312 B | 54 | 4.02→4.39 | 0 |
| Original B | 21932 | 19:52:33 | 35.14 s | 338,841,224 B | 776,081,752 B | 54 | 4.39→5.18 | 0 |
| Reuse B | 23195 | 19:53:21 | 35.12 s | 359,337,608 B | 795,103,552 B | 54 | 5.18→5.64 | 0 |

Reuse settled 37,765,168 B lower in pair A and 20,496,384 B
higher in pair B. The sampled peaks moved in the same directions.
The spread across launches leaves the cause of the higher
settled run in the Brave comparison unresolved.

### Shared storage in split C builds

Commit `529c48620` declares the recycler slot and frame token
with `VOX_NATIVE_STATE`. The single-unit preprocessor expands
these declarations to the same static storage used in the
measured executable. A two-unit compile, link and runtime
check confirmed both units see the same values. The focused
native filter test passed again with exact pixels and the
original ownership and repeated-frame RSS checks. The compiler,
test driver and 3 GiB guard exited 0 at 785,252,352 B peak RSS.
The performance measurements above retain their original
published executable identity.

## Document ownership of viewport culling storage

The investigation reused published single-unit C `-prod` receipt
`20261127-193523-cf4985cb`, UUID
`7A8A015E-997F-379C-B6E9-E2538F105DDE`, executable SHA-256
`441ceeffb67db4bf1033e7f9ce898a50f227e1658613c9541eb2dae9bcdb7377`.
The native libraries, filter worker and runtime inputs kept their
hashes. The driver used fresh private profiles and HTTP caches,
direct live HTTPS, a 1024×768 viewport at scale two and retained
OS caches. The full audit at 35 seconds required JavaScriptCore in
Vox, the matching 15,620 bytes of normalized patch text, 133
completed images, loaded fonts and the seven large Vox response
hashes. The 50 ms process-tree footprint sampler used the last
three seconds of a 12-second observation after the audit.

### Memory maps after the settled observation

The driver ran `vmmap -summary` after sampling the footprint to
avoid including the mapping command in the measured interval.
All three mapped launches contained the complete patch. One
attempt showed five `innate_icon.png` elements with zero natural
width or height at the audit. The driver ended that launch with
SIGKILL, and the driver and guard exited 1 at 739,262,464 B
peak sampled RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak | Dirty untagged / WebKit Malloc / IOSurface | Browser / map exit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 29190 | 19:57:15 | 35.14 s | 301,780,592 B | 744,804,648 B | 189.6 MiB / 87.5 MiB / 16 KiB | 0 / 0 |
| B | 30252 | 19:58:04 | 35.16 s | 301,108,824 B | 752,881,960 B | 189.8 MiB / 87.2 MiB / 16 KiB | 0 / 0 |
| C | 32202 | 19:58:52 | failed | — | — | — | −9 / — |
| D | 33401 | 19:59:27 | 35.17 s | 304,107,072 B | 750,325,984 B | 192.1 MiB / 86.5 MiB / 16 KiB | 0 / 0 |

These observations leave the cause of the previous higher settled
launches unresolved. The maps show 16 KiB of dirty IOSurface
pages at the measurement endpoint.

### Alternating memory comparison with Brave

Brave `158.1.100.59` reported Chromium `158.0.8127.92`. Its
executable, framework and helper hashes stayed fixed, with the
launcher and framework matching the preceding live comparison.
The driver resized the CDP target before navigation and verified
the full patch and viewport in both engines. Browser, driver and
guard exits were 0 at 1,337,655,296 B observed guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 35538 | 20:00:36 | 35.15 s | 307,662,400 B | 751,096,080 B | 54 | 6.12→7.10 |
| Brave A | 37356 | 20:01:24 | 35.01 s | 295,984,832 B | 827,187,912 B | 54 | 7.10→6.40 |
| Brave B | 38747 | 20:02:12 | 35.01 s | 287,367,136 B | 823,304,232 B | 55 | 6.40→7.34 |
| Vox B | 40892 | 20:03:00 | 35.16 s | 336,645,720 B | 778,817,856 B | 55 | 7.34→6.42 |

Vox used less observed peak footprint in both pairs and settled
11,677,568 B and 49,278,584 B above Brave. Settled medians were
322,154,060 B for Vox and 291,675,984 B for Brave.

### JavaScriptCore heap growth experiment

The same build alternated explicit growth factors 1.10 and 1.03
with `JSC_forceMiniVMMode=true` in both modes. Mini VM uses the
growth factor to calculate the next heap limit from the measured
live heap size. [JavaScriptCore heap implementation](https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/heap/Heap.cpp)

All audits and resource checks passed. The browsers, mapping
commands, driver and guard exited 0. The guard observed
716,914,688 B peak RSS.

| Factor | PID | Start MSK | Audit | Settled footprint | Observed peak | Dirty untagged / WebKit Malloc | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1.10 A | 43525 | 20:03:50 | 35.18 s | 299,175,464 B | 730,255,224 B | 187.9 MiB / 86.4 MiB | 6.42→5.75 |
| 1.03 A | 45153 | 20:04:40 | 35.19 s | 309,268,080 B | 767,627,560 B | 194.3 MiB / 88.7 MiB | 5.75→7.38 |
| 1.03 B | 47395 | 20:05:28 | 35.16 s | 302,763,584 B | 751,668,920 B | 189.5 MiB / 87.7 MiB | 7.38→7.89 |
| 1.10 B | 49218 | 20:06:17 | 35.18 s | 308,858,456 B | 748,556,536 B | 195.2 MiB / 86.8 MiB | 7.89→7.39 |

The lower growth factor increased both sampled peaks and moved
settled footprint in opposite directions across the pairs. Vox
keeps the existing 1.10 setting.

### Moving the culling cache out of process storage

Commit `6bffe610e` builds viewport ink entries, component
rectangles, background URL copies and block culling indices
in the native document's arena. Relayout still transfers the
private cache and invalidates its geometry. Document retirement
clears the cache with the other recording state. The cache-hit
path checks the same revision, order and visual-context
identities before switching allocation owners.
`VOX_KEEP_VIEWPORT_INK_CACHE_IN_BASE=1` selects the original
base allocation for same-build comparisons.

Two initial test compilation attempts reached the 12 GiB
aggregate guard while the compiler ran its separate generic
instance check. Observed peaks were 12,924,420,096 B and
12,948,455,424 B. Both child exits were 137 and guard exits 125.
The focused C compilation reran with
`V_CHECK_INSTANCES_IN_BUILD=0`, keeping the V 10 GiB compiler
limit, C compilation and all runtime assertions. It exited 0
with its guard at 3,003,400,192 B peak RSS.

All five viewport-ink fixtures ran in the default, base
allocation and poisoned caller modes. They exercised allocation
ownership from a foreign arena, URL deduplication, coverage
and transform parity, scroll reuse and relayout. The runtime
guards exited 0 at 41,385,984 B, 40,026,112 B and 46,956,544 B
peak RSS, respectively. The ownership check proves that a
retired document can return this storage with its arena.
The same focused C fixture without preallocation also passed.
Its compile and runtime guards exited 0 at
2,915,418,112 B and 72,679,424 B peak RSS.

### Native reload diagnostic on the preceding bundle

The available single-unit C `-prod` receipt
`20261127-200423-e2eecd44` preceded the ownership change.
Its UUID was `2AAA6441-5C88-3AB2-BB46-4099C83416E5` and
executable SHA-256 was
`eccda4af92b68490c3e1277a9e0f5bda5ebbe9e106c7c7956b531735ba31b71e`.
A fresh launch used the same viewport, profile and network
conditions and observed audits once a second. The reload
test required changed generated UUIDs as well as the existing
normalized text and resource checks, so a snapshot of the
previous document could not satisfy the second audit.

An initial targeted Core Graphics keyboard event in PID 63115
did not produce a new patch within 45 seconds of the request.
That launch passed its initial audit at 13.21 seconds and
settled at 341,364,312 B. The failed reload was retained, with
browser exit −9 and driver and guard exits 247. The guard
sampled 675,332,096 B RSS.

A native probe then sent Command-R directly to the isolated
window's input view. It recorded one key event for PID 67340,
which launched at 20:16:06 MSK. Its first complete audit was
at 8.35 seconds and the reload was triggered at 20.36 seconds.
The new patch passed at 29.33 seconds from launch. Settled
footprints were 308,022,920 B before reload and 315,397,424 B
after it. The simultaneous peak through both phases was
754,487,352 B. One-minute load was 6.50→6.52. The browser,
driver, and guard exited 0 at 693,354,496 B guard RSS. The
probe compiler guard exited 0 at 136,806,400 B RSS. The probe's
SHA-256 was
`6440c78000865db6f1a0d8d88289700a8fd343efe4c7a1b941326d2bc57e8c77`.
These reload observations use periodic audits and native
test input as part of the diagnostic.

### Published build with document-owned culling

Single-unit C `-prod` receipt `20261127-201311-37dea1ce`
published commit `6bffe610e`, with matching sealed build inputs
and the culling ownership switch in the sealed C. The executable
SHA-256 was
`1e54a4c1a33c6f91d411cec0e78579a1911fd4ea311ef6552bc1e6fcfb7d07c1`
and its UUID was `54A4F3C0-0C9E-3124-96DF-289B09CB0166`. The
native AVIF library and adblock worker hashes matched the
preceding accepted production build. The build guard exited 0
with 7,649,312,768 B peak RSS. The native wheel, ordinary
wheel listeners and JavaScript headless smoke checks passed
at 27,967,488 B peak guard RSS and exit 0.

The overflow-hidden shadow, same-size SVG source change,
inherited SVG paint-server style and SVG ID collision captures
all matched their references pixel for pixel. The comparison
driver and its guard exited 0 at 156,352,512 B peak guard RSS.

The new fresh-launch cohort repeated the 35-second audit and
settled footprint protocol. Brave's runtime hashes matched the
previous cohort. All browsers, the driver and the 3 GiB guard
exited 0 at 1,234,173,952 B peak sampled guard RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Vox A | 74484 | 20:20:46 | 35.14 s | 302,452,288 B | 740,069,480 B | 55 | 5.36→6.39 |
| Brave A | 77146 | 20:21:34 | 35.02 s | 303,767,280 B | 822,157,016 B | 54 | 6.39→5.19 |
| Brave B | 78410 | 20:22:22 | 35.01 s | 358,604,960 B | 886,300,736 B | 55 | 5.19→4.92 |
| Vox B | 79483 | 20:23:09 | 35.15 s | 305,090,136 B | 737,415,464 B | 54 | 4.92→4.35 |

Vox used less memory at both endpoints in both pairs. The
settled margins were 1,314,992 B and 53,514,824 B. Settled
medians were 303,771,212 B for Vox and 331,186,120 B for Brave.
Observed peak medians were 738,742,472 B and 854,228,876 B.
The varying Brave footprint and different available Vox builds
limit attribution across the earlier and later cohorts.

### Same-executable reload comparison

The two fresh Vox processes used the native reload diagnostic
and the same verified probe library. The second process set
`VOX_KEEP_VIEWPORT_INK_CACHE_IN_BASE=1`. Both passed their
initial and replacement audits with each renewed DOM tree.
Browser, driver and 3 GiB guard exits were 0. The guard
observed 703,086,592 B peak RSS.

| Allocation | PID | Start MSK | First audit | Reload trigger / audit from launch | Settled before / after reload | Peak before / through reload | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Document | 80391 | 20:23:58 | 8.17 s | 20.18 / 28.14 s | 312,315,504 B / 309,499,136 B | 750,817,096 B / 750,817,096 B | 54 / 54 | 4.40→4.48 |
| Process base | 80956 | 20:24:39 | 8.16 s | 20.17 / 28.18 s | 307,023,448 B / 312,513,816 B | 743,362,352 B / 753,473,464 B | 54 / 55 | 4.48→6.82 |

The document-owned run settled 3,014,680 B lower after reload.
Within each launch, reload changed the settled footprint by
−2,816,368 B with document ownership and by +5,490,368 B
with base allocation. This is one instrumented observation per
mode. Other allocations and host load can vary between launches.

### Native precise scrolling on the published build

Both fresh launches passed the full patch audit and verified
all seven large response hashes. The tests used the same
viewport, backing scale, fresh profiles and direct HTTPS,
with a 23-second settle after the matching title. They sent
720 delta-16 precise wheel events at a nominal 60 Hz and
reversed after 360 inputs. The driver retained the input and
publication timestamps and pinned the binary and native assets.
The browser, driver and 3 GiB guard exits were 0 in both runs.
The host had 18 CPUs.

| Launch | PID | Start MSK | Scroll publications/s | Median / p95 / max interval | Over 16.67 ms | Inputs / publications | Input Hz | Leading / trailing gap | Input window | Peak guard RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 82346 | 20:25:23 | 19.64 | 51.57 / 85.67 / 106.79 ms | 235/257 | 720 / 261 | 54.95 | 55.98 / 9.40 ms | 13.0838 s | 922,370,048 B | 8.12→8.52 |
| B | 83843 | 20:26:06 | 24.62 | 41.43 / 62.10 / 87.07 ms | 304/330 | 720 / 337 | 53.64 | 44.26 / 0.13 ms | 13.4050 s | 901,857,280 B | 8.52→7.33 |

Viewport offsets reached 12,100 and 12,088 CSS pixels and
finished at 1 and 0 CSS pixels. The endpoint is native frame
installation after the outer view paint. These two observations
characterize the published build. Both miss the 16.67 ms budget
on more than 91% of scroll-changing intervals.

## Clipping sparse drop-shadow publication

The preceding single-unit C `-prod` build was receipt
`20261127-201311-37dea1ce`, executable SHA-256
`1e54a4c1a33c6f91d411cec0e78579a1911fd4ea311ef6552bc1e6fcfb7d07c1`
and UUID `54A4F3C0-0C9E-3124-96DF-289B09CB0166`. Both diagnostic
launches used fresh private profiles and HTTP caches, direct HTTPS,
a 1024×768 document viewport at scale two, and the precise wheel
driver. They settled for 23 seconds after the matching title and
sent 360 vertical delta-16 events with reversal after 180. The
50 ms stall sampler and CSS filter stage logs ran during the
diagnostic. The binary and native asset hashes stayed fixed.

The first diagnostic had one image with zero natural dimensions,
so it failed the full patch audit. Its precise wheel driver,
browser, and guard each exited 0. The outer audit driver exited 1.
The repeat passed the full content audit and all seven large
response hashes with all exits 0.

| Launch | PID | Start MSK | Inputs / completed publications | Offsets maximum / final | Stall stacks / affected frames | Guard peak RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Initial | 87311 | 20:28:59 | 360 / 129 | 5,980 / 0 | 348 / 68 | 908,296,192 B | 5.36→8.47 |
| Repeat | 91613 | 20:30:51 | 360 / 140 | 5,981 / 0.5 | 298 / 67 | 892,387,328 B | 9.03→10.60 |

The valid trace had 216 shared 2048×1760 drop-shadow inputs
during the wheel window. Median input preparation, Core Image
rendering and Quartz draw stages took 705.7, 4,449.7 and
2,395.1 µs. Median filter completion was 7,554.8 µs.
Of 298 main-thread stacks sampled after the stall threshold,
212 included CSS filter completion, 116 included the render
helper and 72 included Quartz image drawing. The counts can
overlap. The sampler recorded zero dropped or failed snapshots.

### Native comparison of output paths

The 24-case isolated fixture drew 2048×1760 results over a
colored background. It used the production filter graph,
shared inputs, radius 4 and CSS offset (0, 3). Source artwork
included fractional positions and surfaces touching the frame
edges. It drew the original full image, requested a deferred
Core Image image, and applied a clip derived by scanning the
already rendered output. All three paths produced exact
destination pixels in the fixture. The deferred option moves
rendering to first image use. [Core Image deferred image API](https://developer.apple.com/documentation/coreimage/cicontext/createcgimage(_:from:format:colorspace:deferred:))

Six alternating batches drew 24 layers per mode. Median
render-and-draw times were 193.08 ms for full drawing,
351.61 ms for deferred rendering and 127.36 ms for clipping
the final draw. The fixture and guard exited 0 at
607,895,552 B observed peak RSS. The batch reuses its immutable
test inputs. It measures the native render and draw operations.

### Restricting the final draw

Commit `8c264d8df` reads the completed premultiplied Core Image
result and bounds every nonzero output pixel. A device-aligned
private document bitmap can draw the original image under
the smaller clip. The filter graph, image extent, interpolation
and destination transform remain the same. The clip includes a
four-device-pixel transparent fringe. The guard excludes
enclosing transparency effects, copy publication, fractional
destination transforms, unsupported image formats, and output
spanning half the image or more. The optimization scans up to
16 MiB of filter output.
`VOX_DRAW_FULL_CSS_DROP_SHADOW_OUTPUT=1` selects full drawing
on the same executable.

The focused test passed six exact comparisons, including
faint separated ink, edge artwork, fractional transforms,
destination-in effects and wide-output fallback. It also passed
the 192 shadow graph comparisons, shared/copied/P3 ownership,
the frame-local empty pool check and both original 200-frame
RSS checks. The focused driver and guard exited 0 at
794,214,400 B peak RSS. All 20 optimized and ASan/UBSan
document canvas checks passed with guard exit 0 at
597,901,312 B. The sanitizer runs used a 16 MiB quarantine.

One separate fresh process per mode ran the 200-frame
Retina sparse-shadow fixture against the committed helper.
The CSS-sized canvas was 1024×880. Every clipped frame
reported a clipped draw and the full mode reported zero.
The fixture's sampled process RSS reached 107,708,416 B with
clipping and 522,534,912 B with full drawing. The sampled peaks were 278,528 B and 229,376 B above
their respective warm measurements. Elapsed times were
1.299 s and 1.721 s. Both processes and guards exited 0.
The guard's broader peak RSS measurements were 135,380,992 B
and 549,289,984 B. This test draws repeated sparse output
into a native document bitmap.

### Live production diagnostics

Single-unit C `-prod` receipt `20261127-203601-5be9995a`
published executable SHA-256
`2ea4c48ae34c16eb7f65894f4f6dbdf15db4fcfbdf3e4d9ee530417922998bd0`
and UUID `1D863826-FDC8-3C4D-B3E9-5D83463CBE96`. Its source
inventory contains the committed native source, SHA-256
`aacfa6846cc38ddab94d258135731d0be541d3d1acc2f9c5853546bbb645361d`.
The build started before the commit and the recorded checkout
was dirty. The native filter file was the only changed early
input in the two build inventories. The AVIF library and adblock worker kept SHA-256
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202` and
`398a78e9436fbb204d3e7e838153ec3f483cf26f4cda5985f19105849a0d5b39`.
Hashes stayed fixed through the runs. The build guard exited 0 at
7,677,837,312 B RSS. The headless smoke check and its guard exited 0
at 23,478,272 B peak RSS.

The two 360-event live diagnostic launches passed both the
patch audit and all seven large response hashes. The trace
printed zero clips before wheel input and 255 during wheel
input. A typical clip was 178×178 device pixels on a
2048×1760 result. Every one of the 255 nonempty spatial
results logged in that window used the path. The full-draw
control completed 297 nonempty results. Median draw stages
were 686.46 µs clipped and 1,563.88 µs full. Median Core Image
render times were 4,155.08 and 3,568.88 µs. The full completion
medians were 5,483.79 and 5,642.21 µs.

| Mode | PID | Start MSK | Inputs / publications | Scroll publications/s | p95 interval | Stall samples / frames | Guard peak RSS | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Clipped | 18178 | 20:42:34 | 360 / 153 | 23.38 | 81.35 ms | 175 / 55 | 750,043,136 B | 7.22→7.08 |
| Full | 19522 | 20:43:11 | 360 / 173 | 26.04 | 67.45 ms | 97 / 47 | 913,506,304 B | 7.47→7.07 |

The guard, precise driver and browser all exited 0 in both
runs. Both scroll offsets exceeded 6,000 CSS px and returned
to zero. There were zero dropped or failed stall samples.
The tracing run with clipping published fewer moving frames
overall. The faster draw stage coincided with slower Core
Image rendering. These traces establish live wheel-path use.

Core Image rendering remained in 101 of the 175 sampled
clipped-path stacks. CSS filter completion appeared in 134,
and Quartz drawing in 14. These counts overlap. The control
had 45 rendering, 71 completion, and 22 Quartz drawing
stacks among its 97 samples.

### Uninstrumented precise scrolling

Two fresh launches per mode alternated clipped, full, full,
clipped. Both modes used the same executable, JavaScriptCore,
viewport and direct HTTPS with fresh private browser storage.
Host system caches were retained. The driver settled for 23
seconds after the matching patch title, sent 720 precise
delta-16 wheel events at a scheduled 60 Hz, and reversed
after 360. Full text, all 133 images, and the seven large
response hashes passed before wheel input in every launch.
The machine reported 18 CPUs.

The endpoint was a changed native frame installation after
the outer view paint. Scroll throughput counts moving frame
publications over the entire first-to-last input interval.
Frame deadlines use a 16.67 ms budget.

| Mode | PID | Start MSK | Inputs / publications | Input Hz | Scroll publications/s | Median / p95 / max interval (ms) | Missed budget | Leading / trailing gap (ms) | Input window (s) | Max / final offset (CSS px) | One-minute load | Browser exit / guard exit / guard peak RSS | Audit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |

| candidate-a | 20812 | 20:43:47 | 720 / 326 | 55.09 | 24.60 | 42.14 / 61.03 / 84.98 | 296/321 (92.2%) | 44.82 / 3.40 | 13.051 | 12059.5 / 3.5 | 6.75→5.59 | 0 / 0 / 827,539,456 B | pass |
| reference-a | 22138 | 20:44:34 | 720 / 308 | 53.37 | 22.42 | 44.95 / 70.27 / 93.12 | 275/302 (91.1%) | 41.47 / 0.18 | 13.472 | 12055.5 / 0 | 5.59→6.03 | 0 / 0 / 929,923,072 B | pass |
| reference-b | 23511 | 20:45:17 | 720 / 258 | 55.51 | 19.61 | 54.54 / 82.85 / 96.15 | 230/254 (90.6%) | 51.57 / 10.47 | 12.952 | 12066.5 / 0 | 6.26→6.71 | 0 / 0 / 873,381,888 B | pass |
| candidate-b | 24748 | 20:46:00 | 720 / 305 | 55.37 | 23.18 | 44.10 / 66.78 / 91.58 | 276/301 (91.7%) | 45.42 / 10.41 | 12.985 | 12095 / 0 | 6.71→6.25 | 0 / 0 / 760,201,216 B | pass |

All four precise wheel drivers and guards exited 0.
The two clipped launches improved scroll publication
throughput by 9.7% and 18.2% against their paired
full-draw measurements. The p95 gaps fell by 9.24 ms and
16.07 ms, and the sampled RSS peaks fell by 102,383,616 B
and 113,180,672 B. Around 92% of clipped intervals
still exceeded the frame budget. Control throughputs differed
by 2.81 publications per second. Together with the slower
instrumented trace, this limits the precision of the gain.
The trace recorded zero clips before the wheel window.
A cold-load speedup remains unverified.

### Fresh-load footprint against Brave

Fresh processes used private profiles and HTTP caches, direct
HTTPS, the same 1024×768 document viewport at scale two and
retained OS caches. The 35-second full-content audit was
followed by a 12-second observation. The settled value is
the median of the final three seconds of 50 ms process-tree
physical footprint samples. The peak is the largest
simultaneous aggregate in that interval and all earlier
samples since launch. The guard records process-tree RSS
separately.

The first attempt and its repeat both failed the Brave
launches. Chromium's ProcessSingleton could not create its
socket directory, and all four Brave processes exited 21.
The first Vox A was still loading fonts at the audit and
was killed. The repeat Vox A passed with a typical footprint,
and both Vox B runs passed with elevated footprint. The
first attempt and repeat each exited 1. Their guards saw
3,065,479,168 B and 2,794,487,808 B peak sampled RSS.

For the third cohort both engines received a private
temporary directory on the scratch volume. The driver also
set `MAC_CHROMIUM_TMPDIR`, which Chromium checks before
choosing its macOS system temporary directory.
[Chromium macOS temporary-directory lookup](https://chromium.googlesource.com/chromium/src/+/refs/heads/main/base/files/file_util_apple.mm)
Brave 158.1.100.59 reported Chromium 158.0.8127.92.
Its launcher SHA-256 was
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`.
The framework SHA-256 was
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.
The launcher, framework and helper hashes stayed fixed. All four launches, the driver and its guard exited 0,
and the guard saw 2,052,177,920 B peak RSS.

| Cohort | Launch | PID | Start MSK | Audit | Settled footprint | Observed peak | Settled samples | One-minute load | Browser exit |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Initial | Vox A | 26030 | 20:46:45 | fonts loading | — | — | — | 6.25→6.23 | −9 |
| Initial | Brave A | 27002 | 20:47:20 | launch error | — | — | — | 6.13→6.13 | 21 |
| Initial | Brave B | 27020 | 20:47:21 | launch error | — | — | — | 6.13→6.13 | 21 |
| Initial | Vox B | 27036 | 20:47:22 | 35.18 s | 1,719,046,704 B | 2,203,292,928 B | 56 | 6.13→7.55 | 0 |
| Repeat | Vox A | 28687 | 20:48:11 | 35.15 s | 307,121,752 B | 743,296,696 B | 55 | 7.50→8.58 | 0 |
| Repeat | Brave A | 30572 | 20:48:59 | launch error | — | — | — | 8.58→8.58 | 21 |
| Repeat | Brave B | 30594 | 20:49:00 | launch error | — | — | — | 8.58→8.58 | 21 |
| Repeat | Vox B | 30615 | 20:49:00 | 35.16 s | 2,091,062,072 B | 2,564,658,672 B | 55 | 8.58→6.10 | 0 |
| Private temp | Vox A | 32239 | 20:49:55 | 35.14 s | 1,403,785,560 B | 1,845,335,056 B | 55 | 5.94→6.38 | 0 |
| Private temp | Brave A | 32991 | 20:50:43 | 35.02 s | 351,068,056 B | 804,003,544 B | 54 | 6.38→5.06 | 0 |
| Private temp | Brave B | 33929 | 20:51:30 | 35.02 s | 332,718,048 B | 821,305,240 B | 55 | 5.06→4.03 | 0 |
| Private temp | Vox B | 34795 | 20:52:18 | 35.15 s | 357,420,728 B | 810,078,600 B | 55 | 4.03→3.64 | 0 |

The private-temp Vox launches used more settled memory than
their Brave counterparts. The settled margins were
1,052,717,504 B and 24,702,680 B above Brave. Vox's
observed peak was 1,041,331,512 B higher in pair A and
11,226,640 B lower in pair B. The requested memory goal
remains open on this production build.

### Native document screenshot references

The first standard screenshot driver exited 1 when its
`/tmp` directory creation ran out of space. Moving that
directory to the scratch volume reached the crop step.
macOS `sips` exited 13 when it could not write its system
temporary file. The first native-document retry captured
the overflow-hidden fixture and reference with matching
PNG hashes. Its prebuilt diff tool aborted with a missing
`libgc.dylib`.

Capturing the native document directly at 1600×1200
device pixels and compiling the canonical diff tool with
`-gc none -memory-limit 10G` completed all four references.
Overflow-hidden shadow, same-size SVG source switch,
inherited SVG paint-server style, and SVG paint-server ID
collision all had zero differing pixels and zero maximum
channel error. All eight capture processes and the driver
and guard exited 0 at 308,232,192 B peak guard RSS. The pinned
executable, fixtures,
references, layout font and comparison tool stayed fixed.

### Fresh-load diagnostics of the elevated Vox footprint

A separate clipped/full switch check used fresh Vox
processes, the same published executable and the same audit
and footprint timing. The instrumented launches enabled
timing logs and counted clipped publications. Both audits
passed. The clipped launch logged zero clipped draws while
loading and settling. Both browser processes, the driver
and the 3 GiB guard exited 0. The guard observed
627,965,952 B peak RSS.

| Mode | PID | Start MSK | Audit | Settled footprint | Observed peak | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Full | 35529 | 20:53:16 | 35.13 s | 314,986,168 B | 746,213,072 B | 56 | 3.78→4.24 |
| Clipped | 37028 | 20:54:03 | 35.14 s | 312,315,552 B | 734,678,880 B | 56 | 4.24→4.38 |

Both results were near the ordinary footprint. The
memory spike remained intermittent in fresh launches.


Three further full-draw launches used a passive RSS threshold
of 950 MiB to trigger a native memory map and a main-thread
sample during an elevated run. All three passed the content
and response audits and exited 0. The threshold did not fire.
The driver and guard exited 0 at 707,706,880 B peak RSS.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Full 1 | 38958 | 20:55:20 | 35.13 s | 366,923,400 B | 809,177,432 B | 56 | 4.21→5.05 |
| Full 2 | 40946 | 20:56:07 | 35.15 s | 304,516,696 B | 747,376,432 B | 57 | 5.05→4.71 |
| Full 3 | 42360 | 20:56:54 | 35.13 s | 311,856,752 B | 751,767,032 B | 55 | 4.71→5.07 |

A second switch check omitted the browser timing logs.
The clipped launch remained near its ordinary footprint.
The full-draw control reached 1,080,185,320 B in observed
peak footprint and settled at 640,487,240 B. The sum of
physical footprints and the RSS trigger are different
metrics. The 950 MiB RSS trigger did not fire. Both audits
passed and both browsers, the driver and guard exited 0.
The guard observed 967,966,720 B peak RSS.

| Mode | PID | Start MSK | Audit | Settled footprint | Observed peak | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Clipped | 43912 | 20:57:47 | 35.15 s | 306,843,224 B | 740,298,544 B | 55 | 5.54→4.92 |
| Full | 45154 | 20:58:34 | 35.14 s | 640,487,240 B | 1,080,185,320 B | 55 | 4.92→4.03 |

The elevated result with clipping disabled shows that sparse
publication is unnecessary for the larger footprint to occur.
The largest spikes remain unexplained.

Two final full-draw launches watched for RSS above 680 MiB
after the first 20 seconds. Both passed the full patch audit
and their settled footprint remained near 304 MB. There was
no trigger in either run. The driver, guard and both
browsers exited 0. Guard peak RSS was 634,535,936 B.

| Launch | PID | Start MSK | Audit | Settled footprint | Observed peak | Settled samples | One-minute load |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Full 1 | 46519 | 20:59:43 | 35.13 s | 304,893,528 B | 753,455,400 B | 56 | 3.97→4.98 |
| Full 2 | 47531 | 21:00:31 | 35.15 s | 303,894,080 B | 737,381,976 B | 56 | 4.98→4.85 |
