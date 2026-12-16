# Hacker News item 50812260 under six billion instructions

**All seven fresh Vox launches came in below six billion retired CPU
instructions** on the frozen 1,392-comment discussion on 14 December
2026. The median was 5,642,428,268 and the highest was 5,689,641,645. The
endpoint is the first ready 1024 × 768 viewport PNG. Full layout
continues on the next frame and can still delay interaction.

The [five-billion follow-up](HACKER_NEWS_FIVE_BILLION.md) records a
parser pilot on a newer snapshot and the remaining verification work.

## Final comparison

Production receipt `20261214-111500-faf06a4c` verified the build inputs
at `a29a18429` with digest
`2cfc1591c23e07768a9da04d483dd6e8e97d00ae31f5e0c3baa34e8bee128bd4`.
A shared bundle lease pinned the app during the frozen comparisons.
The host ran other compiler jobs during measurement. These results
compare instruction counts and do not establish a wall-time speedup.

| Round | Vox control | Vox default | Brave interval |
| --- | ---: | ---: | ---: |
| 1 | 8547669127 | 5689641645 | 12286105666–12305044780 |
| 2 | 8550067468 | 5642428268 | 11881066817–11886235510 |
| 3 | 8551198095 | 5629919727 | 11715701486–11737265870 |
| 4 | 8603765283 | 5610976052 | 11787241339–11794496710 |
| 5 | 8571129260 | 5641113387 | 11738825808–11760325311 |
| 6 | 8576657844 | 5653697332 | 11939536633–11959053253 |
| 7 | 8585778601 | 5650061289 | 11826808684–11836954646 |
| Median | 8571129260 | 5642428268 | 11826808684–11836954646 |

The highest Vox count was **5,689,641,645**. Its ratio to the lowest Brave
bound was 0.485642. The median fell 34.17% from control and was
52.29% below the median Brave lower bound.

From 08:23:21 to 08:25:12 UTC one-minute load ranged from
60.51 to 95.34. Peak guarded RSS was 854,343,680 bytes.
The Vox executable and app digests were
`35d3353ef801b66ea3201f204b2cc6004fcdc4ae664895cf426b9fc1223375ce` and
`f20cb9596921e8c8cfc2a31bbea8dc2fe7d43673decea86f37cfc34504e4da12`.

The conservative 15% comparison passed with
`100 × 5689641645 ≤ 85 × 11715701486`. The absolute gate used every Vox upper
bound. In a separate diagnostic, the default used 7,362,408,744
instructions and the control 11,416,359,554. The diagnostic
confirmed head discovery, lazy names and an initial 13-row layout.
The sampler recorded seven executing `hn.js` frames on the default
and eight on control. All final Vox launches reported an initialized
native JavaScriptCore context and no script diagnostics.

## Later captures and live navigation

After one second of settling, Vox used 42,192,063,431 instructions
versus 45,113,662,803 on control. A jump to 100,000 CSS
pixels used 41,381,714,951. The settled rows matched control and
the deep rows matched the earlier deep reference, including geometry.
Both checks passed the exact PNG comparisons.

The first live control on this build used 9,202,275,406 instructions
and failed the previous live order check. The browser exited zero.
The driver and guard exited one. A new fetch with HTML SHA-256
`4521204f9bf10b45fe5c7bba817cf2c3a93c9013c6f1d97329fdfa013c0afe28`
matched the audit exactly. Two positions had changed since the first
series, with the same set of 1,392 IDs.

A separate live visit used **6,097,587,560** instructions
versus 9,106,901,036 on control. Both matched the
new live order, each other's row text and the frozen Vox PNG.
The live result exceeded six billion. Its process log recorded four
paint command passes before capture, compared with one or two in replay.
This single network pair is separate from the frozen-page gate. The app
digest was checked again before and after each live launch.

## What changed

* The navigation preload step uses the existing tokenizer on the head of
  large HN discussions. It scans for possible later stylesheet, base and
  policy tags and falls back to normal discovery if needed. The complete
  parser still handles scripts and images. A partial token list is never
  passed to cosmetic filtering.
* JavaScriptCore registers numbered comment and vote names using the same
  lazy accessors used for later parser insertions. Their first read resolves
  the native element by its stable key. Author scripts still run.
* At 768 CSS pixels high the first layout starts with 13 visible comments
  instead of 49. The measured last row still has to start at least two
  viewport heights down. Short replies can trigger the former larger
  prefix and then full layout. The next frame completes the document.
* The initial cookie banner check seeds the versioned survey used before
  layout. Within a survey, ordinary divs can share negative results for
  the same class string. IDs, roles, accessible labels, test IDs and
  text-sensitive candidates are checked individually.
* Commit `a29a18429` uses the canvas host's initial element keys for
  WebGL, wheel, media and image bindings on HN discussions. Each host
  gets an independent map. A different document or tree version falls
  back to a fresh scan. Initial script data uses the existing DOM binding
  and its parent keys, avoiding repeated full-document enumeration.

## Measurement

The [previous protocol](HACKER_NEWS_PROGRESSIVE_LAYOUT.md#measurement)
and first viewport PNG hashes were unchanged. The temporary driver used
`tools/page_archive.py capture https://news.ycombinator.com/item?id=50812260`
and its original-origin HTTPS replay server. A new capture yielded HTML
SHA-256 `f238f4a07d11918fe1ae61251e5bddd29868ed89ad75f918ada6b0bb6612051a`.
The [five subresources](HACKER_NEWS_PROGRESSIVE_LAYOUT.md#measurement)
retained their hashes. Temporary archives and logs were removed after verification. A new fetch can have different bytes.

The driver called `tools/hacker_news_browser_instructions.py`’s
`run_browser` in launch scope with endpoint ownership checks. It measured
cumulative retired instructions from exclusive macOS resource coalition
creation through document PNG encoding. Vox used its offscreen host through
`capture_document_encoded`. Brave used the test display away from the
pointer and included blank target setup, resizing, readiness polling
and base64 CDP delivery. The intervals bracket that delivery. Both include
startup, window setup, exited tasks and owned system helpers. Individual
exited task identities are unavailable. GPU execution, outside services,
the replay server, PNG file output, row audits and teardown are excluded.

Fresh processes used private profiles and HTTP caches, OS caches retained,
ambient proxies cleared, scripts enabled, 1024 × 768 CSS pixels at 2× and
zero added settling. Vox used `--js-engine=javascriptcore`,
`MallocSpaceEfficient=1` and `VOX_CAPTURE_READY_SELECTOR=tr.comtr`.
The control set `VOX_RETAIN_DISCUSSION_WORK=1`. Both seven-round series ran
without V profiling, stage tracing or JavaScript sampling.

In each series odd rounds ran control, Vox and Brave, with even rounds in
reverse. The control kept the previous progressive layout and disabled
the new HN paths and banner survey reuse. Changes common to both modes
include skipping non-container banner candidates, recording only true
materialization flags and clearing reverse indexes once per host. The
comparison measures the combined effect of the switched paths.

Both series ran on an 18-CPU macOS 27.2 host. Production used Vox 0.1.8
with V `-prod -parallel-cc` and 33 C units. Brave 158.1.100.62 reported
`Chrome/158.0.8127.108` over CDP. Its executable SHA-256 was
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`
and app digest was
`621546af2c7de87fda6c22b6a2228e1f455d121b0215dec68ee69dd25c5d92e3`.
App digests hash Python JSON serialization of sorted absolute file path
and SHA-256 pairs. Each series checked 1,126 inputs before and after
every launch, including apps, native libraries, tools, replay certificate,
archive and references.

The driver used `hacker_news_launch_pilot.prepare_capture` with a private
PID registry shared with `run_memory_bounded --adopt-pids-from` and
`Build/pixel-tools/pixel_diff`. All 21 roots in each series were adopted.
All browser, driver and guard exits in the tables were zero. Each launch
verified six responses and 1,392 ordered comment IDs in groups of 1,000
and 392. Every row's text matched between Vox modes. Every PNG matched
its own browser's unchanged reference exactly. The two browser references
differ at 3 of 3,145,728 pixels with maximum channel error 3.

The [earlier V profile](HACKER_NEWS_LAUNCH_2026_12_14.md) identified the
layout cost. The new work used instruction checkpoints and separate
JavaScriptCore sampling. No profiling times enter the comparison.

## First sub-six-billion series

Commit `cf6a080d0` first met the threshold with receipt
`20261214-110230-c2ddf76f`. The checkout was at `317c4d8ae` with the
changes applied. The post-commit production receipt
`20261214-110434-ea9d7218` had the same build input digest
`75acbab57732becfbd1191ca4d5bf27e6f9f7c8d6ff9bb6249c4406a6d85e1dc`.
That rebuild ran during this series and the pinned app was stable through
the last post-launch check.

| Round | Vox control | Vox default | Brave interval |
| --- | ---: | ---: | ---: |
| 1 | 8565403747 | 5865472983 | 12453887464–12460480004 |
| 2 | 8606046865 | 5897169340 | 12312186213–12325082458 |
| 3 | 8589294820 | 5882256944 | 12322087494–12338127308 |
| 4 | 8576254609 | 5889104868 | 12535706242–12549369495 |
| 5 | 8593480256 | 5909571522 | 12530712455–12546514079 |
| 6 | 8600009341 | 5886716200 | 12402314135–12424793007 |
| 7 | 8554477194 | 5864707584 | 12449378747–12470505881 |
| Median | 8589294820 | 5886716200 | 12449378747–12460480004 |

The highest Vox count was **5,909,571,522**. Its ratio to the lowest Brave
bound was 0.479977. The median fell 31.46% from control and was
52.71% below the median Brave lower bound.

From 08:04:41 to 08:06:02 UTC one-minute load ranged from
9.72 to 19.41. Peak guarded RSS was 857,931,776 bytes.
The Vox executable and app digests were
`e055c0e18141a5cd36e4d3342ee7129998837b4741e496d5369b2a48a138d19c` and
`a6684cf3dba91bcea03927e61b9752308a75cb23d0a0a4f3a386b5d96ae96b08`.

Vox process checkpoints help locate the changes. These are median
differences between checkpoints, separate from the coalition totals.

| Process interval | Control | Default |
| --- | ---: | ---: |
| Main resource cached through document preparation | 1126863930 | 224419125 |
| Parser host through HTML parsing | 2468369852 | 2480243331 |
| Script checkpoint through initial cookie check | 332805513 | 260936926 |
| Install through JavaScript scriptlet setup | 1636553189 | 1007487370 |
| Scriptlet setup through layout tree | 2057642148 | 949159774 |

In the final series the median from installation through scriptlet
setup was 757,924,614 instructions on default and 1,601,639,134 on
control. The compiler and checkout also changed between series, so the
difference between series cannot isolate the effect of index reuse.

The first series post-commit executable
`f3091bed3df7c2bbbfbd05e6db05e7248cbb76e0343eeed2ff9365c2dac6645d`
gave 42,288,687,504 instructions after a one-second settle versus
44,946,234,012 for the control. All 1,392 settled row records matched.
A jump to 100,000 CSS pixels used 41,645,910,947 and matched all row
records and the reference PNG from the first pilot (41,862,916,386).
These single checks include the deferred work.

The first live attempt used 6,348,019,920 instructions and failed the
frozen order check. The browser exited zero, the driver and guard exited
one. A fresh fetch had HTML SHA-256
`8fad3bd44537d7f5f0e522b2d18d86bb4e9dd282c807f392985d243fe9ae38c7`.
It matched the live order exactly, with 14 positions changed from replay.
The next live check against that order passed with 9,122,842,036 for the
control and 6,353,290,203 for Vox. A separate instrumented launch used
8,050,879,634. These live observations prompted a second optimization.

## Checks and earlier attempts

V 0.5.3 `f61b770` built the tests with
`VOX_CHROME_TEST_FILE=site_optimizations/discussion_layout_test.v sh tools/test_address_bar.sh -b c -memory-limit 10G -cc clang -gc none -w -o "$job/check3"`
and likewise for `blocking/cookie_blocker_test.v`. The binaries ran
separately under 3 GiB guards. All eight discussion tests and 14 cookie
tests passed. The 137 focused and 322 broader Python benchmark tests
passed. The first compile failed on an unqualified `min` call in the head
scanner. The corrected build and all test and guard exits were zero.

The unprofiled pilot before banner survey reuse missed the limit. The
following launch observations are separate from the seven measured rounds.
The diagnostic pairs enabled stage tracing and JavaScriptCore sampling
and are excluded from the target check.

| Observation | Control | Candidate | Brave |
| --- | ---: | ---: | ---: |
| Earlier reference | 8542428593 | — | 11992163696–12016395549 |
| Earlier reference with diagnostics | 11432967774 | — | — |
| First pilot | 8540856393 | 6050736853 | — |
| First pilot with diagnostics | 11431158526 | 7737919470 | — |
| First-series pilot | 8554958035 | 5860375867 | — |
| First-series pilot with diagnostics | 11444430869 | 7605628335 | — |

The earlier reference executable had SHA-256
`27b6f08d0b8314d4b30625f6ad0d53ed1162d012756d8272f92e58e4d4b92969`.
The first pilot used
`2fda0ae236b2ab43c4d23787a26ed7fec19f60e409827b3aafe0bbedaf75fb50`.
Both used the same production C mode. The first-series pilot diagnostics
confirmed head discovery, lazy names and a 13-row first layout.
JavaScriptCore samples included seven executing `hn.js` frames on the
candidate and eight on the control. Both reported an initialized native
JavaScriptCore context with no script diagnostics.

For the second change, V 0.5.3 `4f0af06` built the discussion suite again
and `v -memory-limit 10G -enable-globals -cc clang -gc none -w -o "$job/canvascheck" browserjs/canvas_host_test.v`.
The first new serialization test tried to install mutation observers
without a window and failed. The corrected test exercises production
index construction and compares the exact serialized bytes. A separate
JavaScriptCore test reads and edits numbered elements. All nine discussion
and nine canvas tests passed. The 137 focused and 322 broader benchmark
checks passed again. Final test and guard exits were zero.
