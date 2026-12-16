# Hacker News item 50812260, 14 December 2026

The [follow-up measurement](HACKER_NEWS_SIX_BILLION.md) reduced the
median to 5,642,428,268 instructions at the same capture boundary.

**Vox used 31.16% fewer retired CPU instructions than Brave at the median**
from launch through the first ready document PNG on the frozen 1,392-row
discussion. Against eager layout on the same Vox executable the reduction
was 80.27%. All seven rounds passed. The gain applies to the first viewport.
The remaining layout still takes work on the next frame, and the separate
later captures below were slightly more expensive than eager layout.

## Seven fresh launches per mode

Odd rounds ran eager Vox, progressive Vox and Brave. Even rounds reversed
that order. All attempts are included. The highest Vox count divided by
the lowest Brave bound was 0.698261. The launch gate passed even at 15%
below Brave, with `100 × 8615000551 ≤ 85 × 12337786359`.

| Round | Eager Vox | Progressive Vox | Brave interval |
| --- | ---: | ---: | ---: |
| 1 | 43393301685 | 8569325551 | 12439583363–12460979198 |
| 2 | 43409727031 | 8552480877 | 12337786359–12349291618 |
| 3 | 43503931201 | 8565866815 | 12559578963–12584937281 |
| 4 | 43419539551 | 8601980831 | 12434317619–12438650672 |
| 5 | 43437272516 | 8615000551 | 12631496615–12654595015 |
| 6 | 43491530718 | 8553160400 | 12444025839–12463953045 |
| 7 | 43375307969 | 8554152228 | 12454675735–12460991397 |
| Median | 43419539551 | 8565866815 | 12444025839–12460991397 |

All 21 captures matched the original per-browser pixels and ordered IDs.
Text matched for every row between Vox modes in every round. The initial
progressive capture checks the deferred rows by DOM identity and text.
It does not establish their geometry. The settled and deep-scroll checks
below cover that separately.

The 18-CPU macOS 27.2 host had one-minute load averages of 11.54–14.63
from 07:43:56 through 07:45:39 UTC. The guard adopted all 21 roots with
a sampled peak of 1,294,680,064 bytes. All browser, driver and guard exits
were zero. The driver checked 1,126 pinned inputs including both bundles,
native dependencies, tools, archive, replay certificate and references.

Production receipt `20261214-104042-549349f8` used V `-prod -parallel-cc`
with 33 C units at `64f5d25d1`. The input digest
`803dc954bb06569ca29414af02f578497a8ef7e8bcbc273e61f4dc0eb4e8601b`
was unchanged when verified at `eb6a321a6` in the shared checkout. The
earlier reference executable was
`f3717702d3ac31decdc3a6b9bbe064f9be621658da1da3c0ec0d137a6bb562e1`
in the same C mode. App digests below hash the Python JSON serialization
of sorted absolute path and SHA-256 pairs within each app.

| Browser | Executable SHA-256 | App digest |
| --- | --- | --- |
| Vox 0.1.8 | `9e515ab57d2affe751188f83283a9f36cd39e6ed4878f0b40728a57d04e07300` | `faebeed524b298b864810248ac21b09b6592f70a4d2ea0418617bc6c1bb4ee23` |
| Brave 158.1.100.62 | `a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3` | `621546af2c7de87fda6c22b6a2228e1f455d121b0215dec68ee69dd25c5d92e3` |

## What changed

The [earlier profile and launch series](HACKER_NEWS_LAUNCH_2026_12_14.md)
showed why optimizing line measurement alone left a large gap. Formatting
contexts still consumed over 22 billion instructions on this discussion.
Brave spent about 12.5 billion on the whole launch.

Commit `64f5d25d1` keeps the complete DOM and starts style and table layout
with a prefix of the comment rows. At 768 CSS pixels high it counts 49 rows,
skipping hidden replies in that count. The last included row must start at
least two viewport heights down. If that check fails, Vox lays out everything
immediately. The optimization is limited to long desktop HN discussions
opened at the top without a fragment or pending scroll restoration.

After the first document paint, Vox requests another frame to lay out
the whole table. Geometry reads, full display lists, changes to the DOM
and direct scroll jumps can force this work sooner. A first capture can
therefore precede layout of the last comment. Completing that work can
still block interaction and repeats the initial rows.

## Measurement

The fresh-launch boundary includes window and target setup, HTTPS replay,
readiness and document PNG encoding. Vox uses its offscreen host through
`capture_document_encoded`. Brave uses the test display away from the
pointer and includes readiness polling and base64 delivery through CDP.
Both row audits occur after the counters, as do PNG file output and
teardown. The current native callback runs after saving the PNG.

Counts are cumulative retired CPU instructions from creation of each
exclusive macOS resource coalition. They include exited helpers and owned
system services. Individual exited identities are unavailable. GPU work,
the replay server and services outside each coalition are excluded.
Brave's bounds bracket PNG delivery. The comparison uses its lower bound.

Each launch used a fresh private profile and HTTP cache, retained OS file
and shader caches, author scripts enabled, 1024 × 768 CSS pixels at 2× and
zero additional settling time. Replay used the original HTTPS origin and
a private local CA. The driver verified six resources and all 1,392 ordered
comment IDs, splitting the audit at 1,000. Each browser had its own frozen
reference from a separate pre-change launch. The two references differ on
3 of 3,145,728 pixels with maximum channel error 3. No tolerance was applied
to the per-browser checks.

| Reference | SHA-256 |
| --- | --- |
| Vox | `1fa57f3d53d8cd3128ef9bf8ee6015b5808a5d0c414867635902cc9e9421bb59` |
| Brave | `16ce638237b6f401c4de81931c2961be5cd4619259f3c79ab1a8f1bff7e14989` |

| Archived response | SHA-256 |
| --- | --- |
| item?id=50812260 | `9956b4628fa356284e22160ef18cf6eb4dd20af483a3a5a86f301a11c6e09476` |
| hn.js?nWNYcQ7X3845HJabfmRR | `bc97efaa63fee03505e94d28f4aef65bf7beb1e3459ff204f4cbea7e99a2af68` |
| news.css?nWNYcQ7X3845HJabfmRR | `fa01f2b42a4054110da8eb2bee11f5c07388ffc617c6f894af19d965af731755` |
| s.gif | `2dfe28cbdb83f01c940de6a88ab86200154fd772d568035ac568664e52068363` |
| triangle.svg | `3e155f895282e786a1a3c540eba727b4f04865eccbdad5dac17b3c2e184a5bd8` |
| y18.svg | `e1b6622b6ea15f1f48dfda6e720265cd426981d2a7ae1f9d7ddeb8409897c6ff` |

## Reproduction and checks

The local driver called `tools/page_archive.py capture` for
`https://news.ycombinator.com/item?id=50812260`, used its `Replay` server
and called `tools/hacker_news_browser_instructions.py`’s `run_browser` with
`--instruction-scope launch`, `audit_vox_capture_ownership=True` and the
two selectors `tr.comtr` and `tr.comtr:nth-child(n+1001)`. It pinned file
hashes before and after every launch and passed the same PID registry to
the browser driver and `run_memory_bounded --adopt-pids-from`. Proxy
overrides were cleared before setting up replay. Vox used
`--enable-javascript --js-engine=javascriptcore`, `MallocSpaceEfficient=1`
and `VOX_CAPTURE_READY_SELECTOR=tr.comtr`. Only the eager control set
`VOX_EAGER_DISCUSSION_LAYOUT=1`. The temporary archive and raw logs were
removed after verification. A new fetch may yield different bytes.

Separate JavaScriptCore sampling runs found 7 frames from the archived
`hn.js` with progressive layout and 6 with eager layout. Both reported
initialized JavaScriptCore contexts without script diagnostics. The
progressive trace shows the prefix being painted before the encoded PNG.
Neither JavaScript sampling nor V profiling was enabled in the seven rounds.

| Separate checks, excluded from medians | Eager Vox | Progressive Vox | Brave |
| --- | ---: | ---: | ---: |
| Reference launch on earlier Vox build | 43309343697 | — | 12258986489–12289111380 |
| JavaScript sampling | 43615939293 | 8660795635 | — |
| JavaScript sampling with one second of settling | 44982329895 | 45227737852 | — |
| Immediate jump to 100,000 CSS pixels | 43332163728 | 43469147117 | — |

With one second of requested settling the next frame completed layout.
All 1,392 audited row records matched eager layout, including text and
geometry. The last visible row, 50819632, began at 183,099.828125 CSS
pixels. Its final reply, 50820373, was hidden by HN in both modes.
The jump used `--screenshot-scroll-y 100000` and matched the eager PNG
`872a8b4798177874b0532cf76ae892c98316e7af7cb0be0d1d749c4eda92f14b`.
Both checks cost more with progressive layout. They give single observations
of the tradeoff, without establishing a full-document speedup.

A separate live Vox launch used the new path, reached complete readiness
and matched the same 1,392 IDs and first viewport PNG. It recorded
9,156,454,826 instructions with diagnostics enabled. There was no paired
live Brave measurement. The comparison above applies to frozen replay.

A subsequent shared production build at `a6b529283` used the same 33-unit C
mode with executable SHA-256
`ad3f95eed1be4a698969cd9eaf43546b7b0d0b99fb8a0d73b84804aeb6e9d3ff`.
A separate single replay pair at 07:48 UTC passed both references and ID
checks with 8,559,132,541 for Vox and 12,787,285,632–12,814,303,380 for
Brave. Both roots were adopted. Browser, driver and guard exits were zero.
This pair is excluded from the seven-round comparison.

## Focused checks and profiling

V 0.5.3 `f61b770` built the four discussion tests using the following
command under the memory guard. The test binary ran separately under
the 3 GiB guard. Both exited zero. An initial compile with the optional
`vox_sparse_ttf` define failed because the test toolchain lacked
`TTF_File.init_for_glyph_indices`. The production builder supplies this
dependency. The 137 focused and 322 broader Python benchmark tests passed.

```sh
VOX_CHROME_TEST_FILE=site_optimizations/discussion_layout_test.v \
  sh tools/test_address_bar.sh -b c -memory-limit 10G -cc clang -gc none -w -o "$job/check3"
```

The instrumented browser test build failed in generated C for fixed-array
returns in the canvas module. This was separate from the successful
unprofiled browser tests and production builds.

An isolated layout probe compiled with the same V revision and
`-memory-limit 10G -enable-globals -gc none -cc clang -w -profile FILE -profile-no-inline -profile-fns layout__LineBuilder__measure_independent_overflow_prefix`.
It used the archived HTML with the stylesheet inlined, Chromium font
policies and 2× coordinates at 1024 × 768, without network or scripts.
It called `layout.run_document_layout` once per fresh process with either
all rows or the boundary after 49 visible rows. Both runs and their 3 GiB
guards exited zero.

| Initial layout probe | Eager | Progressive |
| --- | ---: | ---: |
| Comment rows with boxes | 1,373 | 49 |
| Independent overflow prefix measurements | 106,200 | 4,492 |
| Cached safe break width calls within those measurements | 323,528 | 12,812 |

These counts explain the reduction in initial work. The subsequent full
layout is outside the prefix probe.
