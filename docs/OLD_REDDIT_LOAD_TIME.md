# Old Reddit load and render measurements

The target is `https://old.reddit.com/r/UkraineRussiaReport/` with scripting
and normal request filtering enabled. Live Brave parity remains unverified.

## December 9 pseudo-element rule-cache lookups

Commit `b3d94d2b9` selects the rule caches for a batch of pseudo-element
checks once per element. The scope-built indexes record which
pseudo-element types exist. The lookup skips missing types and avoids
querying an origin's cache when only another origin has the type.
Deleting the last rule clears the existing pseudo-element style. Layered scopes without a combined index and parts use the
ordinary lookup. The plan refreshes after computing a pseudo style,
which can yield to the browser. The same-executable control
`VOX_RETAIN_PSEUDO_CANDIDATE_TYPE_QUERIES=1` restores per-type cache
selection.

The pseudo-subject suite passed in both modes with default GC,
`-gc none` and `-prealloc -gc none`. It covers a layered first-line
rule appearing and then being deleted, including clearing its old
computed style. Sparse indexing and the per-layer fallback also passed
under preallocation. The generated-content suite passed with both
policies and exercises a manually added layer. All preallocated
runs enabled arena poisoning. The compilers were V `7ffce10`,
SHA-256 `ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69`,
and the prepared production compiler. Compiles used clang,
`-enable-globals` and `-memory-limit 10G`. The focused compile and
runtime guards all exited zero at peaks of 2,105,098,240 and
26,099,712 sampled bytes.

The 148-response archive kept the patched listing SHA-256
`13cce7942f063bdad065cdf595d10bd22a0e455b02dea84b1937f758cee0a24f`.
The recaptured manifest SHA-256 was
`9afeb9faea39f77d948a75003de005eaad7541a1e108c546e7ca7022da9506a5`.
All responses returned HTTP 200. The archive guard exited zero at
76,021,760 sampled bytes.

Two headless baseline captures used `91cf13a70`, executable SHA-256
`24bf76a639feea1dec975d3f665eee5fa4952c9851bccc0abfd5d90772f016e4`.
Both matched the original Vox RGBA reference, all 25 ordered posts
and all five unmodified author-script responses. LibJS executed and
JavaScriptCore stayed uninitialized. The pseudo recomputation scope
used 101,722,432 and 100,488,277 inclusive main-thread instructions
across 1,552 calls each. The guard exited zero at 405,405,696 sampled
bytes.

An initial implementation bypassed 3,132 lookups per capture but
still selected the origin cache for each remaining lookup. Two pairs
used 60,759,885/61,122,260 and 61,067,777/60,963,528 exclusive
instructions in the pseudo recomputation scope. All four audited
captures passed. That draft ran in a dirty production build verified
at `f9f59a17f`, executable SHA-256
`b680b74c6c0a8c10cee7f21b62585cd659e14f32f8fb4189c0786ca324975446`.
Its guard exited zero at 448,626,688 sampled bytes.

The shared worker superseded receipt `20261209-034257-236a76d8`
after its source inventory changed. Receipt `20261209-034502-65e249c7`
verified `b3d94d2b9` with a dirty source inventory and 33 parallel
C `-prod` units. The prepared compiler SHA-256 was
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`.
The executable used for the comparison had SHA-256
`fa18347ff7440ff2975c0af2975f52b2e21afc9c45f3af0a799a87e0a9c688ac`.
The build and headless smoke guards exited zero at 11,516,362,752
and 76,677,120 sampled bytes.

Both instrumented production pairs skipped 3,132 type lookups per
candidate capture. Exclusive main-thread instructions for pseudo
recomputation were 60,777,722/62,077,608 and 60,831,095/62,118,137
for the prepared lookup and the repeated lookup, respectively.
The first pair recorded 1,564 and 1,552 scope calls. The second
recorded 1,564 in both arms and saved 1,287,042 instructions.
All four headless captures passed the exact pixel, script, runtime
and listing checks. The guard exited zero at 444,956,672 sampled
bytes. Launch loads were 57.95–58.04 on 18 CPUs.

The unprofiled same-executable comparison alternated seven pairs with
fresh headless processes, private profiles and HTTP caches, retained
OS caches, and a 1024×768 viewport at 1×. The launch-to-PNG interval
included a 750 ms settle. Every capture matched Vox's reference pixels
and passed the script, runtime and listing checks.

| Pair | Prepared lookup (ms) | Repeated lookup (ms) |
| ---: | ---: | ---: |
| 1 | 1986.573 | 1758.883 |
| 2 | 1705.364 | 1685.958 |
| 3 | 1795.812 | 1806.997 |
| 4 | 1523.519 | 1762.402 |
| 5 | 1632.422 | 1662.294 |
| 6 | 1574.280 | 1627.362 |
| 7 | 1469.277 | 1524.845 |

The prepared lookup won five pairs and saved 29.871 ms at the paired
median (1.80% less time). Individual timing differences were larger
than the measured saving. Launch loads were 51.64–58.51. The guard
exited zero at 406,929,408 sampled bytes.

The Brave cohorts used the same production Vox executable and archive.
Brave reported Chromium `158.0.8127.108` and kept the executable and
framework hashes from the preceding cohort. It started at a blank target,
applied the 1024×768 viewport settings, navigated and delivered the PNG
through CDP. Both browsers launched headlessly. Fresh processes and private
profiles were used in alternating order. All captures passed their exact
RGBA references, the 25 ordered posts and five unmodified script hashes.
Vox ran LibJS with JavaScriptCore uninitialized. All browser exits were zero.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Zero-settle Vox (ms) | Zero-settle Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1562.173 | 4455.155 | 633.494 | 978.464 |
| 2 | 1712.562 | 1819.498 | 813.251 | 1028.314 |
| 3 | 1681.019 | 1847.326 | 743.104 | 976.671 |
| 4 | 1670.449 | 1806.565 | 931.455 | 954.345 |
| 5 | 1549.134 | 1796.558 | 812.864 | 980.570 |
| 6 | 1467.581 | 1788.691 | 894.892 | 1005.684 |
| 7 | 1397.837 | 1677.580 | 842.252 | 1013.924 |

With the shared 750 ms settle, Vox won seven pairs and took 13.77%
less elapsed time by the paired median. The median lead was 247.424 ms
and the median shortfall against 30% was 291.543 ms. The slowest Vox time
divided by the fastest Brave time was 1.02085. Launch loads were
43.50–50.23. The 4,455.155 ms first Brave capture passed every audit
and remains in the cohort. The guard adopted seven Brave roots and
exited zero at 847,609,856 sampled bytes.

Without an added settle, Vox won all seven pairs and took 17.10% less
elapsed time by the paired median. The median lead was 171.671 ms and
the median shortfall against 30% was 126.465 ms. The slowest Vox time
divided by the fastest Brave time was 0.97602. Launch loads were
41.95–43.48. The guard adopted seven Brave roots and exited zero at
870,203,392 sampled bytes.

The broad headless screenshot suite passed eight of eleven cases against
Ladybird revision `963d46a829f`. The three known upstream differences
in `inline-node`, `ordered-list` and `text-decorations` produced identical
RGBA with both policies. The broad and repeated-lookup guards exited 1
at 217,939,968 and 218,202,112 sampled bytes. The two targeted headless
reftests, `first-letter-trailing-exclusions` and
`modify-nodeValue-of-first-letter-styled-text`, matched their references
pixel for pixel. Their guard exited zero at 215,711,744 sampled bytes.

## December 9 ASCII text chunk slicing

Commit `91cf13a70` takes the rendered text's existing ASCII flag when
constructing a chunk iterator. Slicing a chunk uses the flag captured
with that iterator's text and UTF-16 units. Older iterators keep their
original inputs after the text node is changed. The same-executable
control `VOX_RETAIN_REPEATED_CHUNK_ASCII_CHECKS=1` restores the repeated
full-string checks.

The UTF-16 reuse suite passed in both modes with default GC, `-gc none`,
and `-prealloc -gc none`. It covers old iterators across ASCII and
non-ASCII text edits, surrogate offsets, and generated text ranges.
The inline chunk workspace suite passed in both preallocated modes.
Preallocated tests used arena poisoning. Compilation used V `7ffce10`
or the prepared compiler described below, clang, `-enable-globals`
and `-memory-limit 10G`. All focused guards exited zero. Maximum
sampled compile and runtime RSS were 3,301,031,936 and 37,847,040 bytes.

The 148-response archive was recaptured with manifest SHA-256
`9331c73a52f2ba03eb30452a7d857ef53ed55d5fce1baf6289ca4f1df794bdcc`
and the unchanged patched listing SHA-256
`13cce7942f063bdad065cdf595d10bd22a0e455b02dea84b1937f758cee0a24f`.
All responses returned HTTP 200. The archive guard exited zero at
75,022,336 sampled bytes. Two baseline captures on `9141973f8`,
executable SHA-256
`26355464fdbb9afeeaf5184e2e7e809f97cc509eedf3dbb07fbc8a981e312164`,
matched the exact Vox reference, 25 ordered posts and five unchanged
script responses. LibJS executed with JavaScriptCore uninitialized.
The baseline guard exited zero at 398,082,048 sampled bytes.

Managed receipt `20261209-032504-e407a0c2` used 33 parallel C `-prod`
units and the prepared compiler with SHA-256
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`.
The initial inventory recorded `6e7c4a4ca` with pending source edits,
and the verified inventory recorded `91cf13a70` with the chunk change.
Executable SHA-256 was
`24bf76a639feea1dec975d3f665eee5fa4952c9851bccc0abfd5d90772f016e4`.
The build and headless smoke guards exited zero at 11,512,512,512
and 58,163,200 sampled bytes.

Two instrumented headless pairs measured 84,874,934/87,069,446 and
84,525,778/87,089,996 main-thread instructions in text chunk collection
with the cached flag and the control. The first pair made 627 and 630
collection calls. The second made 627 calls in each arm and returned
1,788 ASCII chunks in each. The second pair saved 2,564,218 instructions
in the measured scope. All four captures passed the exact pixel, content
and runtime checks. The guard exited zero at 460,603,392 sampled bytes.

A separate headless diagnostic used a 29,183-byte ASCII paragraph.
Each of the four captures returned 9,215 chunks and produced identical
1024×768 RGBA. The two candidate/control pairs used 42,868,219/4,891,630,663
and 43,134,937/4,892,237,569 main-thread instructions in chunk collection.
The guard exited zero at 166,985,728 sampled bytes. This isolates the
repeated scans on long text.

The fourteen unprofiled Vox captures alternated both settings on the
same executable, with fresh headless processes, private profiles and
HTTP caches, retained OS caches, and a 1024×768 viewport at 1×. The timer
included the 750 ms settle and stopped at the saved document PNG. All
captures passed the exact pixel, content and runtime checks.

| Pair | Cached ASCII flag (ms) | Repeated ASCII checks (ms) |
| ---: | ---: | ---: |
| 1 | 1685.913 | 1469.864 |
| 2 | 1738.451 | 1561.958 |
| 3 | 1494.002 | 1492.119 |
| 4 | 1610.277 | 1720.142 |
| 5 | 1460.100 | 1759.455 |
| 6 | 1486.476 | 1725.443 |
| 7 | 1489.861 | 1479.173 |

The cached flag won three pairs and took 1.883 ms longer at the paired
median (0.13% more elapsed time). Launch loads were 33.40–48.08 on
18 CPUs. The guard exited zero at 423,903,232 sampled bytes. The
whole-load comparison did not show an elapsed improvement.

The separate Brave cohorts used the same production build and replay.
Brave reported Chromium `158.0.8127.108` and kept the executable and
framework hashes from the preceding cohort. All browser exits were
zero. Every capture verified the 25 ordered posts and the five original
script responses. Vox ran LibJS with JavaScriptCore uninitialized.
Both cohorts alternated browser order and timed launch through the
completed PNG, including CDP delivery in Brave.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Zero-settle Vox (ms) | Zero-settle Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1420.339 | 4709.608 | 993.233 | 1211.523 |
| 2 | 1492.110 | 1656.368 | 1157.122 | 1658.444 |
| 3 | 1576.739 | 1887.801 | 1058.174 | 1348.026 (pixel mismatch) |
| 4 | 2145.230 | 1856.837 | 1028.568 | 1255.296 |
| 5 | 2084.030 | 2054.065 | 1197.646 | 1747.854 |
| 6 | 1699.632 | 1699.745 | 1331.785 | 1609.730 |
| 7 | 1632.017 | 1789.725 | 1294.117 | 1397.372 |

With the shared 750 ms settle, every capture passed the per-engine
exact RGBA check. Vox won five pairs and took 8.81% less time by the
paired median. The median lead was 157.709 ms and the median shortfall
against 30% was 379.209 ms. The slowest Vox time divided by the fastest
Brave time was 1.29514. Launch loads were 28.23–31.45. The guard adopted
seven Brave roots and exited zero at 847,609,856 sampled bytes.

The third zero-settle Brave capture differed by 768 RGBA pixels within
the thumbnail at (69, 672)–(138, 741). Of these, 753 had a maximum
channel error of 1, fourteen had 2 and one had 3. The diagnostic paired
median was 18.06% less elapsed time. The slowest-Vox to fastest-Brave
ratio was 1.09927. The pixel difference invalidates the cohort. Launch
loads were 29.94–39.60. The guard adopted seven Brave roots and exited 2
at 822,804,480 sampled bytes.

The broad headless screenshot suite passed eight of eleven cases on
the same executable against Ladybird revision `963d46a829f`. The three
known upstream differences in `inline-node`, `ordered-list` and
`text-decorations` produced identical RGBA with either setting. The
broad and control guards exited 1 at 220,217,344 and 217,186,304
sampled bytes.

A fresh signed-out headless Vox launch on the same executable reached
Reddit's login page. The browser and guard exited zero, with a guard
peak of 229,556,224 sampled bytes. The listing timings remain limited
to the archived replay.

## December 9 inherited flow for logical CSS properties

Commit `ca8ae5af7` uses an HTML element's inherited writing mode and
direction when logical aliases need a mapping and the matched
declarations leave both properties inherited. The preflight uses the
existing declaration index for those properties and `all`. The full
preliminary cascade still handles local declarations, SVG and other
namespaces, and position-try overrides. The control
`VOX_RETAIN_PRELIMINARY_FLOW_CASCADE=1` restores the preliminary
cascade whenever a logical mapping is needed.

The logical-context suite passed with both settings under default GC,
`-gc none` and `-prealloc -gc none`. It covers inheritance, the
`all:initial` writing-mode reset, and a later cascade origin setting
flow after a logical property in an earlier origin. The flow-declaration
index suite also passed with both settings under preallocation. The
preallocated runs used arena poisoning. Compilation used V
`7ffce10` or the prepared compiler with SHA-256
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`,
clang, `-enable-globals` and `-memory-limit 10G`. Every guard exited
zero. Compile and runtime guards sampled peaks of 2,115,223,552 and
10,485,760 bytes.

The recaptured 148-response archive used patched listing SHA-256
`13cce7942f063bdad065cdf595d10bd22a0e455b02dea84b1937f758cee0a24f`
and manifest SHA-256
`bc6b5012b671ebbfbfa659f08e19397b58cba5a8d74f2bfd79d4553e2a9c57f1`.
All responses returned HTTP 200. The archive guard exited zero at
75,677,696 sampled bytes.

Two baseline headless traces on `0ea717a94` measured 41,998,945 and
42,426,149 main-thread instructions for logical mapping across 1,582
calls each. The spans include instrumentation. Executable SHA-256 was
`fc7e27f440e379d272267c539898d9572e00ccd768d31676a666fbec00504dcb`.
Both captures matched Vox's exact RGBA reference, the 25 ordered posts
and five unchanged script responses. LibJS executed with JavaScriptCore
uninitialized. The trace guard exited zero at 404,979,712 sampled bytes.

Managed receipt `20261209-030556-7aaf056a` built 33 parallel C
`-prod` units. Its initial inventory recorded `3120d7b77` with
pending source edits, and its verified inventory recorded
`5dd0091ba` with the flow change. The executable contained the
control and exercised the new branch. Its SHA-256 was
`4392edb5f4a53dd5b6d0da63170534724654a45d3cc93f944893e1b727c5db40`.
The production build and headless smoke guards exited zero at
11,460,313,088 and 89,030,656 sampled bytes.

Two same-executable diagnostic pairs skipped 133 preliminary cascades
per capture. Across 1,582 logical-mapping calls, the direct inherited
path measured 35,385,696 and 35,654,175 main-thread instructions. The
preliminary-cascade control measured 41,566,145 and 41,754,238. The
savings were 6,180,449 and 6,100,063 instructions in the instrumented
spans. All four captures passed the exact pixel, runtime and content
checks. The guard exited zero at 468,402,176 sampled bytes.

The unprofiled comparison alternated both settings on the same
executable, with fresh headless processes, private profiles and HTTP
caches, retained OS caches, a 1024×768 viewport at 1× and 750 ms of
settling. The timer ran from fresh launch through the saved document
PNG. All trials passed the exact pixel, runtime and content audits.

| Pair | Inherited flow (ms) | Preliminary cascade (ms) |
| ---: | ---: | ---: |
| 1 | 1945.110 | 1948.992 |
| 2 | 1828.369 | 1961.369 |
| 3 | 1824.684 | 1910.954 |
| 4 | 2044.901 | 2037.193 |
| 5 | 1970.165 | 2098.580 |
| 6 | 1880.292 | 2006.558 |
| 7 | 1946.497 | 1975.549 |

Inherited flow won six pairs with a median paired saving of 86.270 ms
(4.51% less elapsed time). The guard exited zero at 421,724,160 sampled
bytes. One-minute launch loads were 54.19–63.39 on 18 CPUs. The
spread across trials and host contention limit attribution of the
whole-load difference.

Brave used Chromium `158.0.8127.108`. Its executable and framework
kept the SHA-256 identities from the Metal comparison below. It
started from a blank target, applied the same viewport metrics,
navigated and delivered the PNG through CDP. Both comparisons
alternated browser order over seven headless pairs. The settled
cohort matched both browsers' exact RGBA references, verified all
25 ordered posts and five unchanged script responses, and exited
cleanly on every trial. Vox executed LibJS with JavaScriptCore
uninitialized. The zero-settle cohort had the same pixel and document
results, including an independent RGBA check on the saved PNG from
the first Brave trial, which failed the shutdown check.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Zero-settle Vox (ms) | Zero-settle Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 2115.501 | 6995.703 | 1315.937 | 2130.963 (exit -9) |
| 2 | 1876.319 | 2734.618 | 1112.473 | 1661.969 |
| 3 | 1839.096 | 2409.232 | 1291.915 | 2648.217 |
| 4 | 2061.963 | 2335.497 | 1035.826 | 1947.419 |
| 5 | 1925.994 | 2287.026 | 1062.364 | 1564.343 |
| 6 | 1996.900 | 2285.926 | 1038.020 | 1299.933 |
| 7 | 2108.939 | 2462.554 | 1067.634 | 1296.314 |

With the shared 750 ms settle Vox won seven pairs and took 15.79%
less elapsed time by the paired median. The median lead was 361.032 ms,
and the median shortfall against 30% was 325.076 ms. The slowest-Vox
to fastest-Brave ratio was 0.92545. The 6,995.703 ms Brave launch
passed all checks and remains in the cohort.

The zero-settle timings had an observed paired median of 33.06% less
elapsed time and a slowest-Vox to fastest-Brave ratio of 1.01514.
The first Brave trial saved the correct PNG and returned to a blank
document, then exceeded the 30-second graceful shutdown timeout.
It was killed after 33.218 seconds and exited -9. Shutdown is outside
the timer, and its failure invalidates the cohort for the 30% target.
Every attempt is included above. Launch loads were 44.97–56.65 in
the settled cohort and 56.86–100.88 in the zero-settle cohort on
18 CPUs. The guards adopted all seven Brave roots in each cohort,
and exited 0 and 2 at 864,894,976 and 866,549,760 sampled bytes.

The broad headless suite passed eight of eleven cases on the same
executable against Ladybird revision `963d46a829f`. `inline-node`,
`ordered-list` and `text-decorations` reproduced the known upstream
differences. Each of those three produced identical RGBA with the
preliminary-cascade control. The broad and control guards exited 1
at 224,706,560 and 219,627,520 sampled bytes.

Four additional headless loads profiled the same production executable
with `/usr/bin/sample` for two seconds at a 1 ms interval. These used a
2.5-second settle to keep the process alive for sampling. All four
samplers and browsers exited zero. All captures matched Vox's exact
pixel reference, the ordered posts and the author-script hashes. The
guard exited zero at 498,794,496 sampled bytes. Launch loads were
33.74–35.64.
Across 2,146 main-thread samples after excluding known wait leaves,
the LibJS interpreter was on 573 stacks, the document layout callback
on 382 and paint-command dispatch on 227. The counts are inclusive
and can overlap. The JavaScript heap arena marker accounted for 63
samples in its own function. These samples identify remaining work
and were collected separately from the elapsed-time cohorts.

## December 9 computed longhand inputs

Commit `a19f208f4` skips a second computed-style cache check when the
current CSS value and the already-validated retained value share the
same wrapper. Restore still checks the retained typed payload,
independent values and declaration importance. An ordered index of
inherited longhands now supplies parent hashing, snapshots and
anonymous block construction. The same-executable control
`VOX_RETAIN_REPEATED_LONGHAND_INPUT_CHECKS=1` restores the second
payload check. Both settings use the ordered index.

The focused longhand suite passed with both settings in default GC,
`-gc none` and `-prealloc -gc none`. It covers in-place mutations,
independent equal values, absent inherited inputs and a shared value
whose declaration importance changes. It also checks the inherited
index against property metadata in order. The anonymous computed
geometry suite passed with both settings under preallocation. The
preallocated runs enabled arena poisoning. Compilation used V
`7ffce10` or the prepared compiler with SHA-256
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`,
clang, `-enable-globals` and `-memory-limit 10G`. Every guard exited
zero. Compile and runtime guards sampled peaks of 2,146,140,160 and
11,436,032 bytes.

The recaptured 148-response archive used the same patched main body as
the Metal comparison, SHA-256
`13cce7942f063bdad065cdf595d10bd22a0e455b02dea84b1937f758cee0a24f`.
The archive manifest SHA-256 was
`13ece0dccfb78413843062e54575ccc96a4c632b6a95d41ec8098b27d592d795`.
All responses returned HTTP 200. The archive guard exited zero at
75,694,080 sampled bytes.

Two headless baseline traces used verified head `bf9c30905`,
executable SHA-256
`b1ababffe9c985d6f2e09653e68243f5292c04a511ad467b09f92d0f8952e5be`.
Style update spans totaled 896,752,513 and 898,849,010 main-thread
instructions over 128 and 136 calls. Computed-property spans totaled
197,591,273 and 197,645,758 over 1,570 calls each. These nested spans
include instrumentation. Both captures matched Vox's exact RGBA
reference, verified all 25 ordered posts and the five unchanged
scripts, and ran LibJS with JavaScriptCore uninitialized. The trace
guard exited zero at 402,620,416 sampled bytes.

Managed receipt `20261209-025334-11b2d585` verified `a19f208f4`
with 33 parallel C `-prod` units and executable SHA-256
`55f5e0197dd9c3facdde7df53f034bf6233eeaebd4c4c4deee4a42620a517502`.
The build and headless smoke guards exited zero at 11,434,622,976
and 86,212,608 sampled bytes.

In two same-executable diagnostic pairs, Vox skipped 129,568 second
checks per capture. The computed-property spans measured
184,626,727/193,184,408 and 185,107,725/192,902,728 main-thread
instructions with the skip and the repeated checks. Every capture
made 1,582 calls to the measured scope. The savings were 8,557,681
and 7,795,003 instructions in the instrumented spans. The four
diagnostic captures passed the exact audits. The guard exited zero
at 450,625,536 sampled bytes.

The unprofiled same-executable comparison alternated fresh headless
launches at 1024×768 and 1×, with private profiles and HTTP caches,
retained OS caches and a 750 ms settle. Every trial passed the exact
pixel, runtime and content audits.

| Pair | Reuse checks (ms) | Repeat checks (ms) |
| ---: | ---: | ---: |
| 1 | 1890.312 | 1995.329 |
| 2 | 1955.421 | 1963.961 |
| 3 | 1818.432 | 2070.224 |
| 4 | 1729.664 | 2000.157 |
| 5 | 1680.536 | 1638.973 |
| 6 | 1762.334 | 1708.433 |
| 7 | 1768.219 | 1782.563 |

The skip won five pairs with a 14.343 ms median paired saving
(0.80% less time). Launch loads were 37.46–44.27 on 18 CPUs.
The spread leaves the whole-load effect uncertain. The guard
exited zero at 419,528,704 sampled bytes.

The two headless Brave comparisons used the same verified Vox
executable. Brave started from a blank target, applied viewport
metrics, navigated and saved the PNG delivered through CDP. One
cohort used the shared 750 ms settle. The other used zero added
settle. Brave reported Chromium `158.0.8127.108`. The executable
and framework kept the hashes from the Metal comparison below.
Each capture matched the exact per-engine RGBA reference, the
25 ordered posts and five unchanged script files. Vox ran LibJS
with JavaScriptCore uninitialized. All browser exits were zero.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1840.709 | 1947.882 | 839.252 | 865.833 |
| 2 | 1789.605 | 1851.544 | 608.999 | 777.934 |
| 3 | 1727.361 | 2139.425 | 829.376 | 1265.005 |
| 4 | 1862.732 | 2069.487 | 834.769 | 1158.836 |
| 5 | 1853.332 | 2209.341 | 800.855 | 1159.285 |
| 6 | 1474.737 | 1733.009 | 858.566 | 1171.418 |
| 7 | 1383.513 | 1560.645 | 870.462 | 1103.604 |

Vox won all 14 pairs. By the paired median it took 11.35% less
time with the shared settle and 26.71% less time without an added
settle. The median shortfalls against 30% were 306.793 and 38.574 ms.
The slowest-Vox to fastest-Brave ratios were 1.19357 and 1.11894.
Launch loads were 41.70–46.05 and 38.59–41.17. Each guard adopted
seven Brave roots and exited zero at 790,478,848 and 867,876,864
sampled bytes.

The broad headless suite on the same executable passed eight of
eleven cases against Ladybird revision `963d46a8`.
`inline-node`, `ordered-list` and `text-decorations` showed the
previously reported upstream differences. All three produced
identical RGBA with the repeated-check control. Both runs used
the inherited index. The broad and control guards exited 1 at
221,675,520 and 212,598,784 sampled bytes.

## December 9 Metal pipeline setup and pixel transfers

The August 23 listing was recovered with original HTML SHA-256
`bb2c53652ab3c0b500490568ba1f2e60824d8eb485954d842bd457bb5fc0c65e`.
The replay uses the fixed guest cookie, clock and random value and disables
scroll anchoring. The 148 responses all returned HTTP 200. The manifest
SHA-256 was
`aff91fd34399b5a8902b34b7941a3084561a703e513c33d4cf849c0e136c5913`
and the patched listing had SHA-256
`13cce7942f063bdad065cdf595d10bd22a0e455b02dea84b1937f758cee0a24f`.
The archive guard exited zero at 75,857,920 sampled bytes.

A headless calibration on verified head `0a4591028` matched Vox's
existing exact RGBA reference, all 25 ordered posts and all five unchanged
author scripts. LibJS executed, with JavaScriptCore uninitialized. The
executable SHA-256 was
`a3745f4fb014a1b39bec4838726bdfecda5cf5b079890cf2c83b41fdcd171b83`.
The guard exited zero at 380,518,400 sampled bytes.

On the same executable, two instrumented pairs used
`VOX_LAZY_GG_METAL_PIPELINES=1`. Each trial dispatched a full paint twice
and recorded six SVG leaves. On-demand total raster replay measured
436,476,644 and 434,895,050 main-thread instructions. Eager replay
measured 456,312,044 and 445,228,113. The six SVG leaves respectively
used 31,900,733/53,408,946 and 31,151,743/42,508,545 instructions.
The spans include instrumentation. All four captures passed the
pixel and content audits, and the guard exited zero at 416,399,360
sampled bytes.

The unprofiled Metal comparison used verified head `2991e86a8`,
executable SHA-256
`423a2d06262f9aa71901224b43537dd1d821cbedc9665e44515f575f6ef0fb2a`.
Each capture used a fresh headless process, empty profile and HTTP
cache, 1024×768 at 1× and a 750 ms settle. OS caches were retained.
The timer ran from browser launch through the saved PNG. Each pair
compared the two policies in that same executable.

| Pair | On demand (ms) | Eager (ms) |
| ---: | ---: | ---: |
| 1 | 1168.048 | 1156.002 |
| 2 | 1153.946 | 1162.268 |
| 3 | 1158.010 | 1173.519 |
| 4 | 1172.402 | 1176.263 |
| 5 | 1183.847 | 1179.157 |
| 6 | 1289.775 | 1254.671 |
| 7 | 1356.838 | 1511.209 |

All fourteen runs passed the exact reference, runtime and content
checks. On-demand setup won four pairs and saved 3.861 ms at the paired
median. Launch loads were 40.12–40.59 on 18 CPUs. The guard exited zero
at 379,994,112 sampled bytes. The whole-load effect remains uncertain
and on-demand setup remains opt-in.

The settled baseline against Brave used that same Vox executable and
the same headless scope. Brave began at a blank target, applied 1024×768
metrics and navigated before capturing through CDP. It reported Chromium
`158.0.8127.108`. All processes exited zero and the document audits
passed. Brave's sixth capture differed from the exact reference in 2,537
thumbnail pixels at (69, 364)–(138, 402), so the whole cohort failed.

| Pair | Baseline Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1587.513 | 4433.093 |
| 2 | 1666.045 | 1788.241 |
| 3 | 1562.019 | 1818.489 |
| 4 | 1582.247 | 1694.021 |
| 5 | 1503.824 | 1668.154 |
| 6 | 1723.990 | 1779.990 |
| 7 | 1461.505 | 1694.340 |

The descriptive paired median was 9.85% less elapsed time. Launch loads
were 28.08–29.81. The guard adopted seven Brave roots and exited 2 at
843,988,992 sampled bytes.

Commit `5e16e349b` sends ordinary shapes and SVG paths directly to
their existing output buffer when one compositor tile owns the whole
leaf. It retains the tile's origin and sample count. The existing
buffered path handles tile seam overlaps, picture-edge padding and
filtered shapes. `VOX_RETAIN_SINGLE_TILE_LEAF_COPIES=1` keeps the
buffered path for comparison.

The focused headless suite preserves the archived SVG pixels at both
sample counts and exercises a translucent shape over a backdrop. It
also checks padded rows and the tile ownership boundaries. Both
policies passed with default GC, `-gc none` and `-prealloc -gc none`.
The preallocated run enabled arena poisoning. The compiler checkouts
were V `7ffce10` and the prepared production compiler with SHA-256
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`.
Compilation used clang, `-enable-globals` and `-memory-limit 10G`.
Every guard exited zero. Compile guards sampled at most 5,954,420,736
bytes. Focused runtime guards sampled at most 27,394,048 bytes.
A separate test trace recorded eight direct SVG draws and one direct
shape draw.

Managed receipt `20261209-024237-1b8291ad` verified `5e16e349b` with
33 parallel C `-prod` units. The executable SHA-256 was
`161b0aed74a8c3b74ddfccffefdf63a0401a06579a6ab4e9f36c135a86ccb8c7`.
Build and headless smoke guards exited zero at 11,479,613,440 and
62,095,360 sampled bytes.

In two diagnostic pairs on that executable, the new path handled 20
shape draws and three SVG draws per capture. The buffered controls
reported zero direct draws. Each capture matched the existing exact
RGBA reference and passed the LibJS and content audits. Instrumented
raster replay measured 310,718,138/310,123,155 and
309,414,191/309,101,131 main-thread instructions with direct/buffered
rows. The direct path wrote a diagnostic line for each use. The guard
exited zero at 454,721,536 sampled bytes.

| Pair | Direct rows (ms) | Buffered rows (ms) |
| ---: | ---: | ---: |
| 1 | 1488.906 | 1411.722 |
| 2 | 1464.777 | 1482.848 |
| 3 | 1480.322 | 1481.817 |
| 4 | 1459.695 | 1482.060 |
| 5 | 1479.253 | 1724.463 |
| 6 | 1638.684 | 1582.849 |
| 7 | 1617.345 | 1480.195 |

The unprofiled same-executable cohort used the 750 ms settle. The
direct path won four pairs with a paired median saving of 1.495 ms.
All captures passed the pixel, content and runtime audits. The guard
exited zero at 411,467,776 sampled bytes. Launch loads were 40.90–48.04.
The whole-load effect remains uncertain.

The two headless Brave comparisons used the same verified Vox
executable. Both followed the launch-to-complete-PNG scope above.
One cohort used a shared 750 ms settle. The other used zero added
settle. Brave's executable and framework SHA-256 values were
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3` and
`356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.
The filtering worker and native libraries remained pinned during
both runs. All browser exits were zero, each capture matched its
existing per-engine reference, and all 25 posts and five unchanged
script files passed the content checks. Vox executed LibJS with
JavaScriptCore uninitialized.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1714.696 | 1881.636 | 1183.200 | 1207.026 |
| 2 | 1716.753 | 2028.762 | 1015.191 | 1326.200 |
| 3 | 1731.376 | 1943.968 | 985.102 | 1146.373 |
| 4 | 1721.438 | 1830.175 | 1037.518 | 1412.946 |
| 5 | 1672.354 | 1763.104 | 1130.928 | 1200.803 |
| 6 | 1919.845 | 2195.198 | 938.416 | 1118.842 |
| 7 | 1907.394 | 2062.405 | 871.231 | 1115.454 |

Vox won every pair. It took 8.87% less time with the shared settle
and 16.13% less time without an added settle at the paired median.
The median shortfalls against 30% were 397.551 and 155.227 ms.
The slowest Vox divided by the fastest Brave yielded 1.08890 and
1.06073. One-minute launch loads were 40.90–45.02 and 47.52–49.24.
Each guard adopted seven Brave roots and exited zero at 860,930,048
and 878,608,384 sampled bytes.

A fresh signed-out live headless visit on `2991e86a8` reached
Reddit's login page. The browser and guard exited zero at 230,555,648
sampled bytes. The frozen replay supplies the listing for measurements.

## December 9 selector inputs during matching

Commit `b9872490d` reuses the matching subject's element, pseudo-element,
shadow roots and slot within each rule collection. Fast selectors reuse
the parent already saved for backtracking and return directly after
matching a single compound. The control
`VOX_RETAIN_SELECTOR_INPUT_LOOKUPS=1` restores the repeated lookups.

The slot reassignment and borrowed fast-selector suites passed with
both policies in default GC, `-gc none`, and `-prealloc -gc none`.
The shadow-part and rule candidate suites also passed with both
policies under preallocation. The reassignment test reused a style
computer and subject across slot insertion and removal. Compilation
used V `7ffce10` or the prepared compiler with SHA-256
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`,
clang, `-enable-globals`, and `-memory-limit 10G`. The preallocated runs
used arena poisoning. All guards exited zero with compile and test
peaks of 2,104,016,896 and 8,077,312 sampled bytes.

The original August 23 HTML had SHA-256
`bb2c53652ab3c0b500490568ba1f2e60824d8eb485954d842bd457bb5fc0c65e`.
The 148-response archive retained the fixed guest cookie, clock,
random value and scroll anchoring policy. Its manifest SHA-256 was
`99dd5f187a2e3c1bc4cccd4c85ae384db0a2363b2cb60317468291646ae37241`,
and the replayed listing's SHA-256 was
`791694f628acbeb08786d24bf16fc1ac28279d067ab7998e1328d529f6e7de7e`.
All archive responses returned HTTP 200. The archive guard exited
zero at 107,003,904 sampled bytes.

Four headless baseline traces on `ef2ebe5e3` measured 95,502,684,
95,078,743, 94,791,571 and 95,063,880 main-thread rule-matching
instructions. The runs made 1,593, 1,605, 1,605 and 1,605 matching
calls. The executable SHA-256 was
`1cbc544d9e5e16461ae0c6b94a700f15b007e0a8643c86a5b725ab153a7868cf`.
The trace guard exited zero at 423,493,632 sampled bytes.

Receipt `20261209-022034-baa1d3f8` verified a 33-unit parallel C
`-prod` build at `4509d456d` with a dirty source inventory. The binary
contained the selector changes, including the control, before the
commit. Its SHA-256 was
`7b71cf202a143685a0e5f675d4b2fcab5d14e45c3971287eb403abb3da9dec43`.
The build and headless smoke guards exited zero at 11,492,507,648
and 64,274,432 sampled bytes. All three cohorts below used this
same executable. The native libraries, filtering worker and Brave
executable and framework kept the hashes from the stylesheet and
font probing comparison. Brave reported Chromium `158.0.8127.108`.

Two diagnostic pairs compared the policies with 1,605 matching calls
in every capture. Reuse measured 94,853,280 and 94,477,758
main-thread instructions, compared with 95,391,666 and 95,247,741 for
the repeated lookups. This is a reduction of 538,386 and 769,983
instructions within an instrumented span. All four diagnostic captures
passed, and the guard exited zero at 446,136,320 sampled bytes. In the
first reuse trace, two full paint dispatches ran for 69.0 and 22.3 ms.
The screenshot code also made two later frame attempts of about 0.1 ms
each. Neither attempt ran a full paint dispatch.

The unprofiled cohorts alternated fresh headless processes at
1024×768 and 1×, with private profiles and HTTP caches and retained
OS caches. Timing ran from launch to the saved document PNG and
included Brave's blank target initialization and CDP delivery.
All browser exits were zero. Document audits verified the 25 posts
in order and the unchanged five script files. Vox ran LibJS with
JavaScriptCore uninitialized. Each capture passed the existing exact
per-engine RGBA check except for Brave in pair 2 without added settle.

| Pair | Reuse (ms) | Repeated (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 2179.540 | 2004.598 | 1963.269 | 2282.587 | 1355.617 | 1838.741 |
| 2 | 1867.712 | 1984.032 | 1760.375 | 2119.868 | 1106.172 | 1829.478 |
| 3 | 2002.766 | 2144.750 | 1699.825 | 2224.758 | 1401.480 | 2430.873 |
| 4 | 2135.051 | 2170.252 | 1954.497 | 2050.949 | 1415.106 | 2353.515 |
| 5 | 1872.812 | 1972.610 | 1864.647 | 2375.628 | 1447.698 | 1897.974 |
| 6 | 2088.596 | 2089.100 | 1918.282 | 2358.640 | 1142.256 | 2024.625 |
| 7 | 2229.070 | 1841.080 | 1955.313 | 2601.656 | 1221.963 | 2002.140 |

With the shared 750 ms settle, reuse won five pairs with a 35.201 ms
median paired saving. The difference between trials leaves the
whole-load effect uncertain. The guard exited zero at 416,088,064
sampled bytes and the one-minute launch loads were 45.36–50.81 on
18 CPUs.

Vox won all seven of the settled Brave pairs and took 18.67% less
time by the paired median. Its median lead was 440.358 ms and its
median shortfall against 30% was 267.234 ms. Slowest Vox divided by
fastest Brave was 0.95725. The guard adopted seven Brave roots and
exited zero at 867,581,952 sampled bytes. Launch loads were 42.16–51.46.

The descriptive median without added settle was 39.54% less time,
with a slowest-Vox to fastest-Brave ratio of 0.79132. Brave in pair 2
differed by 768 thumbnail pixels at (69, 672)–(138, 741). The entire
cohort failed the reference audit. The guard adopted seven Brave
roots and exited 2 at 830,242,816 sampled bytes. Launch loads were
40.40–43.16.

The settled repeat started with Brave on the managed `b9872490d`
build from receipt `20261209-022400-263fd1a0`. The executable kept
33 parallel C `-prod` units and had SHA-256
`5dacc1dbecde3358267a8aa70616b1492f09348ca5663d9671d56b16d1358ef0`.
The build and headless smoke guards exited zero at 11,487,690,752
and 65,798,144 sampled bytes.

| Pair | Repeat Vox (ms) | Repeat Brave (ms) |
| ---: | ---: | ---: |
| 1 | 2168.200 | 2149.109 |
| 2 | 2255.200 | 2304.000 |
| 3 | 1847.050 | 2196.955 |
| 4 | 1858.519 | 2366.955 |
| 5 | 2005.749 | 2184.218 |
| 6 | 1800.873 | 2030.133 |
| 7 | 1981.413 | 2202.554 |

Brave in pair 2 timed out during shutdown after saving its PNG.
Forced cleanup returned `ESRCH` because the temporary replay driver
had launched Brave without a separate process group. The driver's
final cleanup killed the child, recording exit -9. The cohort failed
the exit check. The descriptive median was 10.04% less time. Launch
loads ranged from 31.02 to 95.09. The guard adopted seven Brave roots
and exited 2 at 870,055,936 sampled bytes.

A separate trace on that executable recorded a single full paint
dispatch with 610 commands and 111.3 ms of leaf replay under
instrumentation. The trace matched Vox's exact reference, verified
LibJS and the complete listing, and exited zero. Its guard exited
zero at 381,599,744 sampled bytes. The two full dispatches in the
earlier trace did not recur on that launch.

## December 9 stylesheet link lookup and initial font probing

Commit `009535e53` uses the indexed type selector for fallback stylesheet
link discovery. Synchronization still checks the exact local name, reads
current link attributes, and retains existing CSSOM sheets. Its control is
`VOX_RETAIN_UNIVERSAL_FALLBACK_STYLESHEET_QUERY=1`. Commit `ef2ebe5e3`
preserves initial style and media evaluation, then skips capture's text
walk when the document has no registered author faces. During a walk,
cascades without pending faces skip the code-point probes. Its control
is `VOX_RETAIN_INITIAL_FONT_WALK=1`.

The focused suites covered tree order, namespaced link candidates,
removing links, CSSOM edits across media changes, faces added after a
font-free pass, visible text and collapsed whitespace. Both policies
passed each suite with V `7ffce10` in default GC and `-gc none`, and
with the prepared production compiler in `-prealloc -gc none`.
All runs enabled arena poisoning and the preallocated runs exercised
it. Compilation used clang, `-enable-globals` and `-memory-limit 10G`.
The six compile guards exited zero and peaked at 1,944,305,664,
1,926,955,008, 2,104,885,248, 3,251,257,344, 3,234,332,672, and
3,268,608,000 bytes. The existing local-file stylesheet media test
failed at `insert_rule()` with a cross-origin error in both lookup
modes. The new regression fixture used an in-memory same-origin
HTTPS response and passed in both modes.

The 148 responses were recaptured from the original August 23 HTML
and its resources. All archive responses were HTTP 200. This seal uses
the same fixed guest cookie, clock, random value, and scroll anchoring
policy with a different injection spelling. Its manifest SHA-256 was
`c2bb40d4e5dadaf3d23c8e1471e1078313c57569b14c7eb7aeb54e6484f9f718`,
and its patched main body SHA-256 was
`791694f628acbeb08786d24bf16fc1ac28279d067ab7998e1328d529f6e7de7e`.
The archive guard exited zero at 111,017,984 sampled bytes.

Four headless baseline traces used verified head `d749a71d0` and
executable SHA-256
`6d8c5f8eaf4f4016391bea9ef6f5a7de4a48c05142bb0b8edf97dbbb645021e7`.
The first typed tree build took 14–22 ms, flow and geometry took
33–58 ms, and DOM attachment took 3–7 ms. The ten sheets contained no
`@font-face` declarations. All traces matched the established pixel
reference and verified LibJS execution, the 25 ordered posts, and
five original scripts. The guard exited zero at 375,357,440 sampled
bytes. A separate baseline viewport calibration matched both browsers'
established references and content audits. Its times were
1988.714/2788.501 ms for Vox and Brave, and its guard exited zero at
764,903,424 sampled bytes.

Managed receipt `20261209-020159-53e79bc8` verified a 33-unit parallel
C `-prod` build at `009535e53` with a dirty inventory. It already
contained both changes. The executable included both controls and
exercised them in separate runtime traces. Its SHA-256 was
`0bd84de3a80a0830766ee6ce05a1dca180909227785f3be47223a25f0275a1db`.

The four link lookups per diagnostic capture consumed
869,008/1,093,409 and 851,767/1,109,694 main-thread instructions with
the indexed and universal queries. Initial font probing consumed
61,904/9,826,584 and 61,546/9,939,217 main-thread instructions with
the skip and the full walk. These thread-counter spans include
instrumentation overhead. The two link diagnostic pairs took
2078.788/2061.338 and 2108.699/1858.048 ms to complete their PNGs.
The two font diagnostic pairs took 1946.955/1815.410 and
2035.195/1821.811 ms. Their one-minute launch loads ranged from
47.78 to 56.46 on the 18-CPU host. Both guards exited zero at
380,846,080 and 404,586,496 sampled bytes.

| Pair | Indexed links (ms) | Universal query (ms) | Font walk skipped (ms) | Full font walk (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 2175.327 | 2307.209 | 2108.544 | 2184.085 |
| 2 | 2111.614 | 2203.315 | 1733.340 | 2111.416 |
| 3 | 2329.729 | 2278.334 | 2185.467 | 2127.845 |
| 4 | 2117.340 | 2311.674 | 2269.916 | 2336.280 |
| 5 | 2176.214 | 2074.429 | 2259.656 | 2334.109 |
| 6 | 2214.658 | 2215.209 | 2424.140 | 2170.163 |
| 7 | 2151.991 | 2208.982 | 2223.380 | 1965.687 |

Unprofiled same-executable comparisons used the 750 ms settle.
The indexed query won five pairs with a median paired saving of
56.991 ms. Skipping the font walk won four pairs with a median paired
saving of 66.364 ms. One-minute launch loads of 58.67–82.03 and
83.62–87.58 and the spread between samples leave the elapsed-time
effect of each change unresolved. Guards exited zero with peaks of
418,430,976 and 406,945,792 sampled bytes.

Receipt `20261209-020526-16b7cbc4` verified `ef2ebe5e3` with 33
parallel C `-prod` units and executable SHA-256
`1cbc544d9e5e16461ae0c6b94a700f15b007e0a8643c86a5b725ab153a7868cf`.
The two managed build guards exited zero at 11,497,357,312 and
11,484,004,352 bytes. Headless startup smoke passed in both builds
with guard peaks of 70,418,432 and 65,372,160 bytes.

The first settled cohort used the first executable and the ready cohort
used the second. All trials were headless, with a 1024×768 viewport at
1×, fresh processes, private profiles and HTTP caches, and retained OS
caches. Timing ran from process launch to a complete document PNG.
Brave opened a blank target, applied viewport metrics and navigated
before capturing through CDP. Both cohorts preserved the existing exact
RGBA references, all 25 posts in order, and the five author-script
hashes. Vox ran LibJS with JavaScriptCore uninitialized. The native
libraries, adblock worker and Brave executable and framework matched
the hashes in the preceding lazy collection comparison. Brave reported
Chromium 158.0.8127.108.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1792.576 | 5499.771 | 994.289 | 1158.783 |
| 2 | 1859.129 | 1882.782 | 902.048 | 1151.335 |
| 3 | 1806.372 | 1959.081 | 975.259 | 1203.786 |
| 4 | 2025.264 | 2059.284 | 948.679 | 1230.690 |
| 5 | 1989.904 | 2255.407 | 919.301 | 1308.744 |
| 6 | 1856.606 | 2108.166 | 922.425 | 1336.221 |
| 7 | 1777.568 | 1965.763 | 997.024 | 1186.919 |

Vox finished first in every pair. The 750 ms settle cohort measured
9.57% less time by paired median. The zero-added-settle cohort
measured 21.65% less. Their median shortfalls against 30% were
411.119 and 96.113 ms. The slowest Vox to fastest Brave ratios were
1.07568 and 0.86597. The one-minute loads were 58.75–85.51 and
52.95–57.97. Both guards adopted seven Brave roots and exited zero at
847,822,848 and 857,128,960 sampled bytes. All browser exits were zero.

A second settled cohort used the later executable and started with
Brave. Its pair times are retained below. Brave's sixth capture
differed from its exact reference in 4,371 thumbnail-region pixels.
All browser exits were zero. The cohort failed its pixel check and the
guard exited 2 after adopting seven Brave roots, at 834,977,792 sampled
bytes. One-minute launch loads were 44.79–49.70.

| Pair | Settled Vox, repeat (ms) | Settled Brave, repeat (ms) |
| ---: | ---: | ---: |
| 1 | 2033.569 | 2375.512 |
| 2 | 1854.331 | 2154.436 |
| 3 | 1823.557 | 2148.315 |
| 4 | 1916.719 | 2453.413 |
| 5 | 1841.906 | 2419.649 |
| 6 | 2028.192 | 2286.142 |
| 7 | 1792.692 | 2135.779 |

The broad headless screenshot suite passed eight of eleven cases at
Ladybird revision `963d46a8`. `inline-node`, `ordered-list`, and
`text-decorations` differed from their upstream references and
produced identical RGBA in the repeat with both controls enabled.
The screenshot and control guards exited 1 at 189,546,496 and 192,446,464
sampled bytes. The live signed-out headless Vox launch on `ef2ebe5e3`
again reached Reddit's login page with zero listing posts. It exited
zero, with a guard peak of 224,641,024 bytes.

## December 9 lazy class collections

Commit `80fce3c1a` makes `getElementsByClassName()` create its live
collection without walking the tree. An index-zero read can stop at
the first match in tree order. Length, later indices and named lookups
build the existing cache, which keeps observing tree and attribute
changes. The same-executable control sets
`VOX_RETAIN_EAGER_CLASS_COLLECTIONS=1`.

The focused DOM and LibJS class collection suites passed under both
policies with default GC, `-gc none` and browser `-prealloc -gc none`.
Preallocation also passed with `VOX_ARENA_POISON=1`. The six compile
guards sampled at most 3,082,502,144 bytes and every guard exited zero.
The builds used V `7ffce10` and the prepared production compiler with
clang, `-enable-globals` and `-memory-limit 10G`.

A standalone preallocated production probe made 300 new class queries
per timed batch on a synthetic 1,860-element tree. It checked that each
index-zero read returned the first matching element. Each value is the
median of nine batches in a fresh process.

| Pair | Lazy (ms) | Eager (ms) |
| ---: | ---: | ---: |
| 1 | 0.077 | 6.127 |
| 2 | 0.077 | 5.874 |
| 3 | 0.080 | 7.000 |
| 4 | 0.094 | 8.105 |
| 5 | 0.093 | 6.033 |
| 6 | 0.079 | 5.820 |
| 7 | 0.096 | 6.057 |

The paired median ratio was 0.01312 on this first-match workload. The
compile and runtime guards exited zero at 1,570,570,240 and 34,340,864
sampled bytes.

The preceding startup diagnostic verified the executable at `617692191`,
SHA-256 `c4628b4eb58d2ec1e46fe376162ff94f4c075b4a4d1f9165b5fc82ea46b62e42`.
The original-origin archive contained 148 responses and its manifest
SHA-256 was
`df5786588362e7b8eac5ca1c42ef3d95628feea8a066091b2b314c27942b60d1`.
All four diagnostic captures matched the Vox pixel reference, the 25
ordered posts and the five external script bodies. LibJS executed with
JavaScriptCore uninitialized. The two method traces measured the first
AppKit shared application call at 309.538 and 292.407 ms. Their primary
window initializers took 56.218 and 42.644 ms and the temporary window
initializers took 1.541 and 1.301 ms. The first Metal device call took
about 0.07 ms. All ten stylesheet fetch workers finished before the
first canvas update, with leads of 236.604–433.633 ms across the four
captures. All five scripts were requested during startup and the page
reused three worker-prepared script parses on every run. The two native
stack samples found eager class collection walks in the LibJS DOM
binding. All diagnostic browser and sampler exits were zero. The guard
exited zero at 446,562,304 sampled bytes.

Managed receipt `20261209-014415-eb0cb06d` compiled successfully and
passed headless smoke, then the worker discarded it after the source
inventory changed during compilation. Its automatic retry
`20261209-014618-aff5661e` verified `cfb919140`, which includes
`80fce3c1a`, and published executable SHA-256
`455ea2990c5f57c065dfc2a51dd2087856bffd1b00abf570f690bc8d6e914b34`.
The build used 33 parallel C units and literal `-prod`. The build and
smoke guards exited zero at 11,533,451,264 and 65,568,768 sampled bytes.
The AVIF library, LibJS bulk runner, and adblock worker respectively
used SHA-256
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`,
`57f6044ac43c370bca9343976f41037208a2bd957db806fe00d9e9cabbe31db7`,
and `23730813384f8a6d4e0e9a5effa9d8f20ca266c56ea2b2c6cd315306fa918bbe`.

| Pair | Lazy (ms) | Eager (ms) | Lazy, reverse order (ms) | Eager, reverse order (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1592.799 | 1528.133 | 1476.768 | 1762.220 |
| 2 | 1472.166 | 1538.550 | 1702.027 | 1656.066 |
| 3 | 1565.551 | 1464.070 | 1526.564 | 1691.361 |
| 4 | 1468.318 | 1424.298 | 1598.815 | 1476.511 |
| 5 | 1550.104 | 1463.235 | 1461.251 | 1642.010 |
| 6 | 1461.940 | 1638.288 | 1609.376 | 1618.278 |
| 7 | 1473.964 | 1699.564 | 1473.406 | 1556.693 |

The lazy policy won three pairs in the first cohort and five in the
reverse-order cohort. The paired medians were a 44.020 ms delay and an
83.287 ms saving. Across both cohorts, the paired median saving was
37.643 ms. The spread leaves the whole-page gain from the change
unresolved. One-minute launch loads were 41.27–51.83 and 34.12–35.45
on the 18-CPU host. The guards exited zero and peaked at 381,747,200 and
398,491,648 sampled bytes.

Both browsers ran headless with fresh processes, private profiles and
HTTP caches, and retained OS caches. Timing began at direct browser
process launch and ended when the complete document PNG was available.
Brave opened a blank target before setting its 1024×768 at 1× viewport
and navigating at the original replay URL. Its interval includes CDP
capture and PNG delivery. Brave 158.1.100.62 reported Chromium
158.0.8127.108, with executable and framework SHA-256
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`
and `356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.
The same document viewport and replay were used in Vox. The paired
runs audited each browser's exact RGBA reference, ordered post IDs and
five author-script hashes. Vox ran LibJS with JavaScriptCore uninitialized.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1455.370 | 1618.352 | 939.174 | 1027.796 |
| 2 | 1457.706 | 1542.808 | 949.144 | 1021.849 |
| 3 | 1385.078 | 1556.308 | 940.064 | 1225.379 |
| 4 | 1374.277 | 1539.734 | 855.610 | 1146.112 |
| 5 | 1443.148 | 1959.601 | 859.669 | 1061.350 |
| 6 | 1468.362 | 1775.157 | 894.768 | 1215.531 |
| 7 | 1629.355 | 1655.561 | 831.302 | 1160.897 |

Vox finished first in every pair. With the shared 750 ms settle,
its paired median lead was 165.457 ms, or 10.75% less elapsed time.
Its median shortfall against the 30% target was 296.463 ms.
The slowest Vox time divided by the fastest Brave time was 1.05821.
The separate zero-added-settle cohort measured 23.28% less time at
the paired median, with a shortfall of 82.299 ms. Its highest Vox to
lowest Brave ratio was 0.92885. All audited browser and guard exits
were zero. The guards adopted seven Brave roots each and peaked at
822,312,960 and 843,399,168 bytes. One-minute launch loads were
36.42–41.27 and 33.87–36.75.

A preflight viewport pair on the previous executable captured at
2065.791 and 2268.211 ms for Vox and Brave. Both browser exits were
zero. The guard exited 2 because the script auditor tried to read a
request URL from a proxy connection record. The corrected auditor
passed each subsequent pair. The live signed-out Vox check on the
measured executable reached Reddit's login page with zero listing
posts. It exited zero under a 228,605,952-byte guard peak.

## December 9 common quoted character references

Commit `7856f2fb3` directly decodes `&quot;`, `&amp;`, `&apos;`, `&lt;`,
`&gt;`, and `&nbsp;` in quoted HTML attributes. It advances source positions
through the encoded spelling and resumes the existing literal-value scan.
Other spellings and unfinished input use the normal matcher. The
same-executable control sets `VOX_RETAIN_QUOTED_REFERENCE_MATCHER=1`.

The tokenizer suite passed both policies in default GC, `-gc none`, and
`-prealloc -gc none` with arena poisoning. The new regression compares
complete token values and source positions against streamed input and
checks both sides of a script insertion boundary. Existing cases cover
legacy ambiguity, numeric references, incomplete inputs and CRLF. Builds
used V `7ffce10` and the prepared compiler recorded in the stylesheet
cache section, clang, `-enable-globals`, and `-memory-limit 10G`. The
compile guards exited zero at 2,750,382,080, 2,749,595,648, and
2,786,017,280 sampled bytes. All six runtime guards exited zero.

The original archived HTML body matched SHA-256
`bb2c53652ab3c0b500490568ba1f2e60824d8eb485954d842bd457bb5fc0c65e`.
Recapture recovered all 148 responses and used the preceding fixture's
guest cookie, clock, banner and scroll anchoring settings. Its independent
manifest SHA-256 was
`0bc9ac2eafb9e1aa1dc50d6cbb247bacd2a18f0a7dbb77a593c06597bbcd9e91`.
The archive guard exited zero at 68,976,640 sampled bytes.

The standalone C `-prod -prealloc -gc none` probe tokenized the original
archive HTML with a fresh scratch arena for each of 20 scans per launch.
Both policies found 1,542 start tags, 3,457 attributes, and 247,980 bytes
of decoded attribute values. The attribute-name and value stream matched
exactly, with SHA-256
`18ce8943311b8ae56546707efa3fd3b18b07b4703d42cd29c18bd0ebd69c60eb`.

| Pair | Direct decoding (ms) | General matcher (ms) |
| ---: | ---: | ---: |
| 1 | 3.523 | 4.785 |
| 2 | 3.558 | 4.588 |
| 3 | 3.749 | 5.157 |
| 4 | 3.716 | 4.885 |
| 5 | 3.609 | 4.693 |
| 6 | 3.583 | 4.824 |
| 7 | 3.710 | 4.649 |

The paired median dropped by 1.170 ms. The paired median ratio of 0.76059
corresponds to a 23.94% reduction in this tokenizer scope. One-minute
launch load was 41.77. The compile and runtime guards exited zero at
4,486,217,728 and 113,115,136 sampled bytes.

Managed receipt `20261209-012113-41d24d14` verified `7856f2fb3` in 33
parallel C `-prod` units with a dirty source inventory. The executable
SHA-256 was `09524c30c2506df2dd3ff67d51c08de4ef0f76cf0a6871d8d61a346c14d7ec1c`.
The build and startup smoke guards exited zero at 11,502,878,720 and
58,834,944 sampled bytes.

Three diagnostic pairs with browser timing logs passed the existing
exact replay references. The first document parse timings were 102/99,
108/108, and 99/116 ms with direct decoding and the general matcher.
The launch-to-PNG times were 1088.716/878.758, 959.288/920.804, and
894.368/1046.474 ms. These parse timings include script and document
installation work. One-minute launch loads were 39.11–41.43, and the
guard exited zero at 741,900,288 sampled bytes.

| Pair | Settled direct (ms) | Settled control (ms) | Ready direct (ms) | Ready control (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1718.180 | 1782.284 | 1064.615 | 1232.082 |
| 2 | 1694.391 | 1738.259 | 1132.757 | 1056.120 |
| 3 | 1617.235 | 1483.161 | 1051.166 | 1108.442 |
| 4 | 1466.129 | 1507.295 | 1101.470 | 1037.496 |
| 5 | 1398.157 | 1412.261 | 1030.079 | 1029.684 |
| 6 | 1827.211 | 1513.887 | 1018.792 | 1097.838 |
| 7 | 1771.684 | 1862.865 | 1078.812 | 1135.816 |

The same-build direct decoder won five settled pairs and four ready
pairs, saving 41.167 and 57.004 ms by paired median. Both arms passed
their pixel, content and LibJS audits and exited zero. The 3 GiB guards
exited zero at 773,488,640 and 766,033,920 sampled bytes. Launch loads
were 41.15–42.51 and 42.23–45.53. The differences between whole-page
samples were larger than the isolated tokenizer saving.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1842.572 | 1903.615 | 948.240 | 1126.053 |
| 2 | 1773.039 | 1867.008 | 1349.085 | 1627.620 |
| 3 | 1733.508 | 1881.176 | 1185.286 | 1497.974 |
| 4 | 1691.915 | 1882.483 | 1202.881 | 1473.583* |
| 5 | 1802.365 | 1938.744 | 805.893 | 1345.268 |
| 6 | 1892.015 | 1878.388 | 882.444 | 1038.651 |
| 7 | 1850.019 | 1830.607 | 871.269 | 1135.269 |

Both headless comparisons used fresh processes, private profiles and HTTP
caches, the 1024×768 viewport at 1×, and retained OS caches. Launch-to-PNG
includes CDP delivery. Vox won five settled pairs and used 5.03% less
time at the paired median with the shared 750 ms settle. Its median lead
was 93.969 ms and it fell 466.133 ms short of the 30% threshold at the
paired median. The slowest Vox divided by the fastest Brave was 1.03355.
Every capture in both cohorts matched its existing pixel reference,
25 ordered posts and five script hashes. Vox executed LibJS with
JavaScriptCore uninitialized. Brave exceeded the 12-second shutdown
deadline in ready pair four (*) and was killed with exit -9. All other
browser exits were zero. The ready cohort failed validation despite an
observed paired median ratio of 0.81630 across the captured attempts.
The guards adopted eight Brave roots each and exited zero and 2 at
1,133,461,504 and 1,137,180,672 sampled bytes. Launch loads were
40.29–44.21 and 38.59–59.98, respectively.

The headless screenshot smoke set passed eight cases. `inline-node`,
`ordered-list`, and `text-decorations` reproduced the existing upstream
differences, with identical RGBA from both decoder policies. The smoke and
control guards exited 1 at 159,285,248 and 156,418,048 bytes. The
`svg-image-source-switch-same-size` reftest was pixel-exact and its guard
exited zero at 157,777,920 sampled bytes.

In two further diagnostic pairs, all ten stylesheet fetch workers logged
completion before the first native canvas update. Those first updates
arrived 191.290/207.309 and 159.268/197.407 ms after the last stylesheet
completion. The approximate starts of document installation, derived from
log receipt and the parse checkpoint, followed the first update by
2.334/11.160 and 2.455/4.546 ms. These spans include startup work and log
delivery. All four captures matched the exact references, with timings of
837.752/934.220 and 886.749/827.100 ms and launch loads of 39.60–40.18.
All exits were zero and the guard sampled 749,944,832 bytes.

## December 9 skipping unused values during resource discovery

Commit `dab5ae96d` skips decoding quoted `data-*` values during the
navigation resource scan. The lookahead still records attribute names,
checks for duplicates, and decodes resource URLs. The live HTML parser
still materializes author data attributes from the original markup.
`VOX_RETAIN_NAVIGATION_DATA_ATTRIBUTE_VALUES=1` restores full value
decoding in the lookahead for a same-executable comparison.

Tokenizer tests passed with default GC, `-gc none`, and
`-prealloc -gc none` with arena poisoning. The preallocation browser
navigation suite passed with both scan policies. Cases include duplicate
case-normalized names, raw markup inside quoted values, character
references, CRLF, NUL, a truncated attribute, and real resource URLs
following the skipped text. The tests used V `7ffce10` and the prepared
compiler recorded in the stylesheet cache section, clang,
`-enable-globals`, and `-memory-limit 10G`. The four compile guards
exited zero at 2,785,443,840, 2,747,236,352, 2,797,748,224, and
5,978,161,152 sampled bytes. All runtime guards exited zero.

The standalone optimized C probe tokenized the unmodified August 23 HTML
with a fresh scratch arena per scan. Its source body SHA-256 was
`bb2c53652ab3c0b500490568ba1f2e60824d8eb485954d842bd457bb5fc0c65e`.
Both policies found 1,542 start tags, 3,457 attributes, 49,104 bytes in
non-data values, and the same ordered `href` and `src` values. The new
path saved materializing 198,876 decoded bytes in quoted data values.
Each sample timed 16 scans after verifying the resource projection.

| Pair | Quoted data skipped (ms) | Full values (ms) |
| ---: | ---: | ---: |
| 1 | 2.762 | 4.735 |
| 2 | 2.835 | 4.762 |
| 3 | 2.804 | 4.727 |
| 4 | 2.553 | 4.871 |
| 5 | 2.742 | 4.655 |
| 6 | 2.580 | 4.681 |
| 7 | 2.747 | 4.593 |

The median paired tokenizer ratio was 0.58910, a 41.09% reduction for
this scan. One-minute load was 39.35. The compile and runtime guards exited
zero at 4,512,317,440 and 117,080,064 sampled bytes.

The archived listing and its 148 responses were recaptured for the
browser diagnostic. The frozen replay uses a synthetic guest `loid`
cookie, a `Date.now()` value of 1787509718000, a `Math.random()` value
of 0.5, and disabled scroll anchoring.
The fixed variant reproduced the existing exact Vox and Brave RGBA
references, 25 ordered posts, and five script hashes in a separate pilot.
The manifest SHA-256 was
`98542b05d47d4763ef24275125065c288e3f80c9f799cc43120c56df3b53f5eb`,
so this comparison uses a separately sealed input. The other two banner
pilots reached the listing and passed content and script checks, but their
pixels differed. The three Vox/Brave pilot times were 1318.896/1456.354 ms
with draw 0.1 and zero settle, 1569.818/1974.424 ms with draw 0.5 and 750 ms
settle, and 2014.468/2036.452 ms with draw 0.9 and 750 ms settle. The guards
exited 2, zero, and 2 respectively. All three pilots remain outside the
timed cohorts. Recapture had zero unavailable resources, and its guard
exited zero at 67,829,760 sampled bytes.

Managed receipt `20261209-010601-cc9120c3` verified `a28c23cbc`, which
includes `dab5ae96d`, with a dirty source inventory and 33 parallel C
`-prod` units. The staged executable SHA-256 was
`701dcc31f4693f0dfbf6849de929df4b564241b8f8c6a2c54b0f9c15f3fd68a7`.
The build and headless startup guards exited zero with 11,544,182,784 and
65,257,472 sampled bytes.

Three separate diagnostics with timing logs passed every audit. Their
new-path/control times were 1017.231/902.998, 1102.880/987.674, and
1062.816/1035.971 ms. The first stylesheet requests, measured at the replay
server relative to the main request, arrived at 37.575/22.451,
41.523/41.817, and 25.064/44.006 ms. The guard exited zero with 747,503,616
sampled bytes. One-minute launch loads ranged from 35.97 to 38.90.

| Pair | Settled new path (ms) | Settled control (ms) | Ready new path (ms) | Ready control (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1723.123 | 1656.892 | 976.938 | 982.553 |
| 2 | 1476.961 | 1658.227 | 1074.252 | 903.868 |
| 3 | 1591.001 | 1661.300 | 973.256 | 939.916 |
| 4 | 1526.777 | 1521.702 | 967.579 | 943.153 |
| 5 | 1485.031 | 1550.850 | 822.431 | 939.443 |
| 6 | 1773.237 | 1688.916 | 909.354 | 928.632 |
| 7 | 1815.191 | 1791.505 | 929.411 | 952.310 |

The new path won three settled pairs and four ready pairs. Its paired
median added 5.075 ms with the 750 ms settle and saved 5.615 ms without
an added settle. The first stylesheet request advanced 4.904 and 7.363 ms
at the paired medians. All headless captures matched the existing RGBA
references and passed the document, script, and LibJS audits. Guard and
browser exits were zero. The guards sampled 777,453,568 and 744,914,944
bytes at launch loads of 36.30–39.15 and 37.53–40.33 respectively.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1682.526 | 1889.263 | 1204.821 | 1308.816 |
| 2 | 1786.039 | 1952.401 | 1196.073 | 1476.319 |
| 3 | 1642.637 | 1944.630 | 1092.455 | 1382.170 |
| 4 | 1669.063 | 1902.737 | 1214.353 | 1402.546 |
| 5 | 1741.861 | 1948.308 | 1210.666 | 1547.783 |
| 6 | 1731.932 | 2052.465* | 1103.112 | 1359.599 |
| 7 | 1617.046 | 1859.455 | 1011.493 | 1628.673* |

The Brave comparisons used the same headless 1024×768 viewport at 1×,
fresh profiles and HTTP caches, and retained OS caches. Launch-to-PNG
includes CDP delivery. The observed paired median ratios were 0.87719
settled and 0.81017 ready. Both cohorts failed the exact pixel gate.
Brave settled pair six (*) differed by 2,610 pixels in a thumbnail at
(69, 528)–(138, 569). Ready pair seven (*) differed by 258 pixels at
(69, 588)–(138, 612). All Vox pixel checks and every content and script
check passed. Browser exits were zero and both guards adopted eight Brave
roots. Both guards exited 2 and sampled 1,126,400,000 and 1,206,763,520
bytes at launch loads of 36.41–39.88 and 36.85–42.41 respectively.

The same-build repeat switched the launch order in both cohorts.

| Pair | Settled new path (ms) | Settled control (ms) | Ready new path (ms) | Ready control (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1939.994 | 2135.880 | 1008.189 | 975.124 |
| 2 | 1900.937 | 1955.678 | 915.859 | 988.444 |
| 3 | 1833.392 | 1873.855 | 978.238 | 970.680 |
| 4 | 1828.154 | 1700.768 | 914.684 | 866.896 |
| 5 | 1659.501 | 1696.145 | 894.284 | 920.051 |
| 6 | 1642.631 | 1770.833 | 784.503 | 847.588 |
| 7 | 1776.582 | 1762.434 | 876.572 | 865.790 |

The new path won five settled pairs and three ready pairs. At the paired
median it saved 40.463 ms settled and added 7.558 ms ready. The first
stylesheet request arrived 0.517 ms later and 7.458 ms earlier at the
respective paired medians. All captures passed and guard and browser
exits were zero. The guards sampled 776,798,208 and 759,087,104 bytes
at launch loads of 36.40–39.60 and 37.37–39.35. The new path stays enabled
for its tokenizer saving. The whole-load effect varied with the cohort.

The headless screenshot smoke set passed eight cases and reproduced the
three upstream reference differences from the prior check. `inline-node`,
`ordered-list`, and `text-decorations` produced byte-identical RGBA with
both scan policies. The two guards exited 1 at 152,600,576 and 148,930,560
sampled bytes. The separate `svg-image-source-switch-same-size` reftest
passed pixel-exactly and its guard exited zero at 147,996,672 bytes.

The reverse-order settled Brave comparison used the same executable and
replay. All seven headless pairs matched the existing pixel references,
all 25 posts, and all five script hashes. Vox executed LibJS and kept
JavaScriptCore uninitialized. The same executable published after the
staged lease released.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1481.865 | 1922.999 |
| 2 | 1439.663 | 2049.664 |
| 3 | 1926.398 | 2091.792 |
| 4 | 1823.081 | 2078.953 |
| 5 | 1823.741 | 1971.710 |
| 6 | 1787.461 | 1966.306 |
| 7 | 1743.986 | 1969.456 |

Vox won all seven pairs, using 11.45% less time at the paired median.
The median lead was 225.470 ms and the shortfall against 30% was
367.814 ms. The slowest Vox divided by the fastest Brave was 1.00177.
Browser exits and the guard exited zero. The guard adopted eight Brave
roots and sampled 1,184,776,192 bytes. Launch loads were 37.19–40.78.

The final ready cohort switched the starting order and used the same
published executable. Validated Vox/Brave times were 1024.300/1176.261,
967.801/1170.930, 1104.516/1215.952, 1158.232/1219.560,
1158.854/1286.458, and 1086.494/1290.243 ms for pairs one through four,
six, and seven. Vox finished pair five in 1198.265 ms. Brave produced a
PNG in that pair but exceeded the 12-second shutdown deadline, so the
driver did not record a completed timing. The guard adopted all eight
Brave roots and exited 1 at 1,200,603,136 sampled bytes. The incomplete
cohort supplies no benchmark result for capture without an added settle.

## December 9 eager parser images

In the preceding settled Brave cohort, both engines requested the same
24 preview images. Relative to the replay server's main request, Brave
started the first and last preview requests 184.591 and 93.356 ms earlier
at the paired median. Vox attached image clients during resource scans at
script boundaries and parser completion.

Commit `7f91f85d8` uses the ordinary image loader when the initial HTML
parser inserts a connected, eager image with a simple HTTP or HTTPS source. It
continues to use the existing request policy, cache, transfer budget and
completion path. Responsive, lazy and CORS images keep the normal resource
scan. `VOX_RETAIN_PARSER_IMAGE_DISCOVERY=1` restores that scan for all
images in the same executable.

The focused parser-image tests passed in default GC and in
`-prealloc -gc none` with arena poisoning. Both discovery policies passed.
The regression checks whether a plain eager image can load before a
blocking script while an image in a picture and a lazy image retain
their existing handling. Existing parser-input tests also
covered successful and failed scripts. The compile guards exited zero at
6,788,874,240 and 5,930,991,616 sampled bytes. All four runtime guards
exited zero. The runs used V `7ffce10` and the prepared preallocation
compiler recorded below, with clang, `-enable-globals` and
`-memory-limit 10G`.

Managed receipt `20261209-004359-2d9b9fbe` verified `7f91f85d8` in 33
parallel C `-prod` units with a dirty source inventory. Executable SHA-256
was `253d6fb11c532a12c70068ac7c0a67139131b1749208313820783560b7f957b9`.
The build and the headless startup smoke guards exited zero at
11,545,001,984 and 83,820,544 sampled bytes.

In three instrumented pairs, the first preview request reached the replay
server approximately 65/44, 70/47, and 37/30 ms before the respective
Vox parse-completion log. Those intervals include transport and log
delivery. All six captures passed. The instrumented PNG times were
1166.977/1186.729, 1128.895/1110.591, and 1271.963/1113.886 ms at launch
loads of 49.04–49.32. The guard exited zero at 783,564,800 sampled bytes.

| Pair | Settled candidate (ms) | Settled control (ms) | Ready candidate (ms) | Ready control (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1725.527 | 1748.622 | 1091.967 | 1152.365 | 1724.087 | 1951.438 | 960.860 | 1198.468 |
| 2 | 1755.676 | 1853.421 | 1148.164 | 941.886 | 1846.766 | 2029.407 | 969.966 | 1199.753 |
| 3 | 1608.335 | 1481.937 | 1028.666 | 959.292 | 1634.175 | 1912.715 | 971.408 | 1209.794 |
| 4 | 1886.492 | 1980.181 | 1102.111 | 974.590 | 1732.836 | 1834.304 | 900.782 | 1153.809* |
| 5 | 1583.996 | 1868.078 | 1178.087 | 1087.153 | 1826.595 | 1899.053 | 938.007 | 1188.241 |
| 6 | 2100.989 | 1875.683 | 1124.363 | 1013.214 | 1822.901 | 2042.051 | 1043.891 | 1380.234 |
| 7 | 2124.865 | 1999.103 | 1013.642 | 1047.476 | 1724.176 | 1984.477 | 1114.462 | 1460.663 |

All cohorts used the same archive, headless scope, exact per-engine
references and script policy as the stylesheet comparison below. The
same-build candidate won four settled pairs and two ready pairs. Its
paired median saved 23.095 ms settled and added 90.934 ms ready. Launch
loads were 37.10–49.04 and 40.68–43.34. The guards exited zero at
762,626,048 and 755,761,152 sampled bytes.

The candidate won all seven settled Brave pairs and used 10.73% less time
at the paired median. Its paired median lead was 219.149 ms and the
shortfall against 30% was 393.466 ms. Its slowest capture divided by
Brave's fastest was 1.00679. The fourth ready Brave capture (*) differed
from its reference by 1,834 pixels in a thumbnail at (69, 261)–(138, 313).
That cohort failed the reference gate. Its observed paired median ratio
across all attempts was 0.78941. All Vox pixel, content and LibJS audits
passed, with JavaScriptCore uninitialized. All browser exits were zero.
The Brave guards adopted eight roots each and exited zero and 2 at
1,137,967,104 and 1,180,450,816 sampled bytes. Launch loads were
39.77–43.85 and 35.58–41.11.

The repeat reversed the starting order in both same-build cohorts.

| Pair | Settled candidate (ms) | Settled control (ms) | Ready candidate (ms) | Ready control (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1776.243 | 1749.784 | 911.945 | 1032.150 |
| 2 | 1643.672 | 1535.221 | 1122.908 | 973.622 |
| 3 | 1647.289 | 1623.543 | 1112.505 | 1108.224 |
| 4 | 1571.925 | 1687.003 | 1126.737 | 1111.648 |
| 5 | 1573.338 | 1832.972 | 1006.452 | 1079.902 |
| 6 | 1831.026 | 1614.935 | 993.010 | 960.222 |
| 7 | 1857.980 | 1886.836 | 961.936 | 868.186 |

The candidate won three settled pairs and two ready pairs. It added
23.746 and 15.088 ms at the paired medians. All captures were exact and
all exits were zero. Launch loads were 47.55–54.17 and 46.98–48.30. The
guards sampled 744,931,328 and 743,849,984 bytes. The request lead measured
relative to the first parse-completion log did not translate to an elapsed
gain across the repeats. The sampled Vox process CPU medians in the two
ready cohorts were 997.489/962.610 and 984.170/960.191 ms for the candidate
and control. Commit `aeff7e42c` restores the original discovery path after
the ready slowdown repeated. All five touched files match their contents
from before the experiment.

The headless screenshot smoke suite passed eight cases. `inline-node`,
`ordered-list`, and `text-decorations` differed from the upstream
references. The same executable with the original image policy produced
identical RGBA in all three and reproduced those failures. The smoke and
control guards both exited 1 at 156,467,200 and 150,880,256 sampled bytes.
A fresh direct request to the live listing redirected to Reddit sign-in
and returned HTTP 403.

### Comparison after restoring the original image discovery

Managed receipt `20261209-005145-cc37b7cb` verified `aeff7e42c` with 33
parallel C `-prod` units and a dirty source inventory. The benchmark held
a lease on the staged executable, SHA-256
`a7d79207d811683c47230489b5ccc1ff0bc26a26e6782ce63d30ba7e30ed13b6`.
The build and headless startup smoke guards exited zero at 11,489,968,128
and 69,337,088 sampled bytes.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1883.337 | 1990.481 | 1043.447 | 1109.377 |
| 2 | 1722.891 | 1949.294 | 834.564 | 893.307 |
| 3 | 1606.217 | 1570.476 | 670.566 | 1242.314 |
| 4 | 1560.320 | 2314.836 | 684.991 | 998.062 |
| 5 | 1793.446 | 1924.205 | 915.229 | 1293.556 |
| 6 | 1864.372 | 1765.288 | 865.395 | 1103.271 |
| 7 | 1804.924 | 1784.279* | 921.246 | 1175.801 |

Vox won all seven ready pairs with a 21.65% reduction at the paired
median. Its median lead was 254.555 ms and the shortfall against 30% was
93.105 ms. The slowest Vox divided by the fastest Brave was 1.16807.
The settled cohort failed the reference check after 768 thumbnail pixels
changed on Brave in pair seven (*) at (69, 672)–(138, 741). Its observed
paired median ratio across all attempts was 0.94617. All Vox references,
25 ordered posts, five original script hashes and LibJS audits passed.
All browser exits were zero. Both guards adopted eight Brave roots,
including calibration. The settled and ready guards exited 2 and zero
at 1,205,501,952 and 1,176,289,280 sampled bytes respectively. Launch
loads were 33.30–44.82 and 28.06–31.59.

The settled repeat started with Brave and used the same executable
after it published to the shared bundle.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1979.042 | 2103.097 |
| 2 | 1845.288 | 2054.090 |
| 3 | 1928.552 | 1932.263 |
| 4 | 1827.501 | 2027.818 |
| 5 | 1891.008 | 2162.151 |
| 6 | 1844.395 | 2049.946 |
| 7 | 1815.924 | 2049.246 |

Vox won all seven pairs and took 10.03% less time at the paired median.
Its median lead was 205.551 ms, leaving 408.028 ms against the 30% goal.
The slowest Vox divided by the fastest Brave was 1.02421. All pixel,
content, script and runtime audits passed. All browser and guard exits
were zero. The guard adopted eight Brave roots and sampled 1,157,988,352
bytes at launch loads of 29.84–40.93.

## December 9 compiled stylesheet spellings

Commit `68a85f772` interns compiled stylesheet spellings by offsets into
the encoded cache image. Equality still compares the complete spelling,
including the separator in packed declaration sources. The writer keeps
offsets valid across buffer growth, and cache readers use the existing file
format. `VOX_RETAIN_COMPILED_STYLESHEET_TEXT_KEYS=1` restores the previous
string-key index for a same-executable comparison.

The focused suite passed both policies in default GC, `-gc none`, and
`-prealloc -gc none` with arena poisoning. It covered a forced collision,
buffer growth, mapped selectors and declarations, rejected files, and
cache size limits. The checks used clang, `-enable-globals`, and
`-memory-limit 10G`. V `7ffce10` and the prepared preallocation compiler
had SHA-256 values
`ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69` and
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`.

Managed receipt `20261209-003338-1116e363` verified `68a85f772` in 33
parallel C `-prod` units with a dirty source inventory. Executable SHA-256
was `c9f03ed8270f7be662783f87b3220ac7a30bd1c1b655ac6e45686855a501ecb0`.
The build and headless smoke guards exited zero at 11,522,899,968 and
61,358,080 sampled bytes.

The candidate and control encoding scopes used 5,382,557/5,611,192,
5,517,333/5,590,230, and 5,510,499/5,530,487 main-thread instructions.
The paired median reduction was 72,897 instructions. Each encoded
412,272 bytes with two top-level selectors and 2,080 distinct declaration
lists from 2,798 input lists. The three diagnostic capture pairs took
1055.134/1207.610, 1267.903/1153.813, and 1113.147/1185.414 ms at launch
loads of 36.30–37.48. The guard exited zero at 789,528,576 sampled bytes.
A separate fresh process using the legacy writer setting mapped the
candidate's cache and restored both selectors and all 2,798 declaration
lists. Both captures matched exactly and exited zero. Their guard exited
zero at 729,038,848 sampled bytes.

The unprofiled comparisons use the 148-response original-origin replay,
fresh headless processes and private profiles and HTTP caches, retained
OS caches, and a 1024×768 viewport at 1×. The endpoint is completed
document PNG capture from launch, including CDP delivery in Brave.
Settled runs include 750 ms in both arms. Ready runs use no added settle
and begin with the control or Brave. Brave 158.1.100.62 (Chromium
158.0.8127.108) uses executable SHA-256
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`
and framework SHA-256
`356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.

| Pair | Settled candidate (ms) | Settled control (ms) | Ready candidate (ms) | Ready control (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1737.121 | 1859.589 | 697.045 | 692.855 | 1744.975 | 1637.534 | 874.992 | 970.264 |
| 2 | 1463.031 | 1681.391 | 630.706 | 608.744 | 1629.673 | 1660.741 | 799.074 | 1026.505 |
| 3 | 1524.931 | 1481.178 | 595.998 | 597.048 | 1459.620 | 1722.518 | 692.781 | 1012.182 |
| 4 | 1469.916 | 1493.542 | 588.426 | 577.890 | 1466.724 | 1697.931 | 694.375 | 1307.867 |
| 5 | 1483.256 | 1466.111 | 536.706 | 549.377 | 1498.268 | 1711.951 | 1073.505 | 1166.223 |
| 6 | 1472.547 | 1478.707 | 542.240 | 611.641 | 1459.206 | 1744.328 | 802.042 | 1030.177 |
| 7 | 1406.682 | 1426.263 | 695.972 | 698.806 | 1481.226 | 1699.389 | 894.061 | 1180.461 |

The same-build candidate won five settled pairs and four ready pairs,
with median paired savings of 19.581 and 1.050 ms. Launch loads were
29.09–38.23 and 24.79–27.80. The guards exited zero at 744,472,576 and
757,284,864 sampled bytes. The cache writer remains enabled based on
the smaller encoding scope and compatible storage. Whole-load variation
limits how much of the elapsed difference can be attributed to the change.

Vox won six settled Brave pairs and took 12.84% less time at the paired
median. Its median lead was 218.163 ms and its median shortfall against
30% was 291.654 ms. Vox won seven ready pairs and took 22.16% less time,
with a median lead of 228.134 ms and a median shortfall of 80.520 ms.
The slowest Vox divided by the fastest Brave was 1.06561 and 1.10640
respectively. All captures matched the existing per-engine pixel references,
all 25 ordered posts, and all five script response hashes. Vox executed
LibJS with JavaScriptCore uninitialized. All exits were zero. The guards
adopted eight Brave roots each, including calibration, and sampled
1,124,352,000 and 1,195,540,480 bytes. Launch loads were 25.84–29.15 and
28.60–33.84.

## December 9 JPEG bitmap rows

The archive requested 22 distinct JPEG responses with 1,263,360 bytes of
decoded RGBA rows. Commit `8396cd5fb` writes those rows directly to
the V allocation retained by the bitmap and releases failed output through
the same allocator. Libjpeg-turbo still determines eligibility and decoded
pixels. The separate native paint decoder still controls paint sampling.
The same-executable control uses `VOX_RETAIN_JPEG_BITMAP_PIXEL_COPY=1`.

The focused suite checks exact rows for baseline and progressive JPEGs,
including odd widths and heights, and covers ICC-profiled and truncated
input. A first combined test invocation lacked a PNG fixture declared in
the raster suite. The JPEG suite then compiled independently. A managed
production attempt required the current V `uint` spelling in the native
interface, which replaced the deprecated `usize` spelling. Both policies
passed the standalone suite under default GC, `-gc none`, and preallocation.
The corrected interface passed the production-style preallocation rerun
with arena poisoning. The focused guards exited zero. The checks used
clang, `-enable-globals`, and `-memory-limit 10G`.

Receipt `20261209-001925-5ca1fec2` published head `f72c4f688` with 33
parallel C `-prod` units and a dirty inventory. Executable SHA-256 was
`0464d98fc9700f37d50ef4d68a637df3817a35256e7ca2285670be3c4be72aad`.
The build and headless smoke guards exited zero at 11,484,020,736 and
67,502,080 sampled bytes. The same-size SVG source-switch reftest was
pixel-exact and its guard exited zero.

All six instrumented runs called the native bitmap decoder 22 times.
The direct and copying scopes used 16,134,920/16,911,082,
16,545,304/17,026,156, and 16,264,985/16,855,862 main-thread
instructions. The paired median was 590,877 instructions lower.
Diagnostic PNG times were 1251.660/1113.306, 1062.802/1079.337, and
966.719/986.672 ms at loads of 37.55–38.75. The guard exited zero at
809,762,816 sampled bytes.

| Pair | Settled direct (ms) | Settled control (ms) | Ready direct (ms) | Ready control (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1548.890 | 1472.644 | 806.002 | 672.530 | 1795.545 | 1893.460 | 1367.566 | 1472.538 |
| 2 | 1574.261 | 1514.631 | 879.462 | 866.181 | 1870.514 | 1885.013 | 1141.136 | 1384.532 |
| 3 | 1710.316 | 1455.840 | 706.268 | 777.974 | 2058.758 | 2801.815 | 922.274 | 1208.572 |
| 4 | 1529.335 | 1651.266 | 782.390 | 933.559 | 2320.003 | 2802.248 | 769.381 | 1104.080 |
| 5 | 1531.552 | 1622.401 | 708.246 | 711.780 | 2159.938 | 2200.100 | 792.015 | 976.047 |
| 6 | 1493.812 | 1639.619 | 1007.889 | 873.574 | 2086.932 | 2075.135 | 923.057 | 1047.389 |
| 7 | 1436.209 | 1400.442 | 963.870 | 775.019 | 2007.120 | 2074.689 | 917.170 | 1025.473 |

The direct decoder won three pairs in each same-build comparison. It
took 35.767 ms longer at the settled paired median and 13.281 ms longer
at the ready paired median. Launch loads were 33.06–38.75 and
31.09–34.56. The guards exited zero at 740,638,720 and 762,331,136 bytes.

Vox won six settled Brave pairs and used 3.26% less time at the paired
median. The first ready Brave capture differed from its reference by
5,405 pixels in thumbnail regions within (69, 364)–(138, 612), which
invalidated that cohort. Its observed median ratio was 0.82420. Launch
loads were 33.06–39.44 and 42.93–46.21. All browser exits were zero.
The settled and ready guards exited zero and 2 and sampled
1,202,913,280 and 1,135,132,672 bytes with eight Brave adoptions each.
All Vox references, posts, and external script hashes matched. Vox ran
LibJS with JavaScriptCore uninitialized throughout.

The reverse settled comparison used receipt `20261209-002158-98a5ecbb`
at head `476bdce27`, with identical build inputs and executable SHA-256
`ecf51b90404ab4f563e0ec3b3853187191c4640a3cfc8a55cfca06ebbbd8aff9`.
The previous executable had already left the bundle lease. The build
and startup smoke guards exited zero at 11,460,919,296 and 69,648,384
sampled bytes.

| Pair | Settled direct (ms) | Settled control (ms) |
| ---: | ---: | ---: |
| 1 | 1767.834 | 1738.970 |
| 2 | 1798.693 | 1662.587 |
| 3 | 1478.628 | 1593.110 |
| 4 | 1593.886 | 1781.698 |
| 5 | 1592.851 | 1572.037 |
| 6 | 1590.077 | 1469.073 |
| 7 | 1523.974 | 1463.758 |

The direct decoder won two pairs and took 28.863 ms longer at the paired
median. Every exact capture and process exit passed. Launch loads were
35.58–41.06 and the guard exited zero at 755,941,376 sampled bytes.
Commit `141889ef6` restored the original decoder after the settled
regression repeated. All three touched files matched their pre-experiment
contents after the revert.

### Cold stylesheet-cache diagnostic

Two separate native stack samples, taken at 1 ms intervals for up to one
second after launch, observed CSS stylesheet serialization and file
rename on the document thread. Both samples and captures passed. The
instrumented PNG times were 2287.609 and 2083.650 ms at launch load 36.33.
The guard exited zero at 799,801,344 sampled bytes. The sample timings
were excluded from the unprofiled comparisons.

Three instrumented pairs used the same executable with the original JPEG
path in both arms and toggled `VOX_CSS_CACHE=0`. The normal arm wrote a
412,272-byte compiled stylesheet to its fresh profile in each run.
Turning off the cache reduced the parser scope by a paired median of
10,680,677 main-thread instructions. PNG times with the cache off/on were
1163.219/874.997, 955.139/820.830, and 868.774/990.156 ms. All six passed
the exact audits. Launch loads were 30.27–31.41 and the guard exited zero
at 785,137,664 bytes. The normal cache policy stayed enabled.

The final `--headless-smoke` passed on the available `476bdce27` bundle
with its original-JPEG-path control enabled. Both exits were zero.

## December 9 CSS box type inputs

Four headless baseline captures on verified head `42f810426` computed
1,571 styles per launch. Exclusive main-thread computed-property work
was 197.4–197.9 million instructions. The instrumented zero-settle
captures took 797.585, 689.305, 685.886, and 760.862 ms. All matched the
existing reference and passed the content, script, and LibJS audits.
Launch loads were 43.13–46.45 on 18 CPUs. The guard exited zero at
777,289,728 sampled bytes, and the executable SHA-256 was
`4510493c33441e194c2e8d0194fb13e17dd2e90f6572883eadb1e375891d41d6`.

Commit `e6cb33b62` reuses computed display and position when deriving an
element's box type. The grid-lanes check shares the display lookup, and
legacy line-clamp inputs are inspected for legacy box displays. The
ancestor walk reads the already published DOM display flags through
`display: contents`. The same-build control sets
`VOX_RETAIN_REPEATED_BOX_TYPE_INPUTS=1`.

Focused checks covered the root and its pseudo-elements, floating and
absolute-positioned boxes, flex items, grid items through nested
`display: contents`, changing the grid parent to flow layout, and legacy
line clamping. Both policies passed under default GC, `-gc none`, and
poisoned `-prealloc -gc none`. Builds used clang, `-enable-globals`, and
`-memory-limit 10G`. V `7ffce10` had SHA-256
`ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69`.
The preallocation compiler SHA-256 was
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`.

Receipt `20261209-000444-fba24a80` verified head `e6cb33b62` with a dirty
inventory and 33 parallel C `-prod` units. The staged executable
SHA-256 was `b6ee0b694f6fcd73dc28288d98d13b4b90b6d08a6db37414233f2afd77de2821`.
Its build and startup smoke guards exited zero at 11,517,247,488 and
88,457,216 sampled bytes. The `line-clamp-properties` headless reftest
compared pixel-exactly and exited zero.

The diagnostic box-transform scope used 26,178,267, 26,495,698, and
27,625,955 main-thread instructions with the change, compared with
27,579,266, 27,435,327, and 27,875,896 with repeated reads. Its paired
median reduction was 939,629 instructions. The zero-settle PNG captures
took 2702.676/1408.773, 1361.038/1384.916, and 1196.962/1222.947 ms at launch
loads of 40.70–42.59. The guard exited zero at 796,835,840 sampled bytes.

| Pair | Settled candidate (ms) | Settled control (ms) | Ready candidate (ms) | Ready control (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1796.272 | 1700.391 | 794.026 | 737.522 | 1436.053 | 1701.501 | 907.940 | 1084.770 |
| 2 | 1593.925 | 1671.174 | 695.658 | 777.014 | 1472.051 | 1908.912 | 704.119 | 1040.770 |
| 3 | 1539.883 | 1395.353 | 871.868 | 997.678 | 1458.351 | 1655.439 | 775.539 | 1070.939 |
| 4 | 1688.495 | 1482.198 | 736.842 | 732.100 | 1491.782 | 1923.296 | 814.452 | 1111.168 |
| 5 | 1554.843 | 1586.343 | 690.979 | 706.241 | 1773.823 | 1633.706 | 897.021 | 1392.062 |
| 6 | 1469.826 | 1763.394 | 809.865 | 916.770 | 1739.183 | 2199.371 | 1000.344 | 1311.681 |
| 7 | 1763.456 | 1584.542 | 631.178 | 1002.612 | 1893.428 | 1836.109 | 1070.708 | 1252.602 |

The same-build comparison won three of seven settled pairs and five of
seven ready pairs. At the paired medians, it took 95.880 ms longer and
81.356 ms less, respectively. Launch loads were 32.02–39.60 and
29.65–33.11. Guards exited zero at 744,488,960 and 743,407,616 bytes.

Vox used 15.60% less time at the paired median against Brave with the
shared 750 ms settle, winning five pairs. The shortfall against 30% was
245.002 ms. With zero added settle Vox won all seven pairs and used
26.70% less time, with a 36.634 ms shortfall. The ratios were 0.84399
and 0.73297. The slowest Vox divided by the fastest Brave was 1.15898
and 1.02877. Launch loads were 21.85–27.75 and 24.76–28.11. The guards
exited zero at 1,202,847,744 and 1,156,857,856 sampled bytes and adopted
eight Brave roots each, including calibration.

All 62 diagnostic and timed captures kept their browser's exact RGBA
reference, all 25 posts in order, the five original script hashes, and
normal process exits. Vox executed LibJS with JavaScriptCore
uninitialized. The same 148-response archive, private per-launch profile
and HTTP cache, retained OS caches, 1024×768 viewport, and 1× output were
used throughout. Timings ended at the completed document PNG including
CDP delivery for Brave.

The reverse-order settled repeat used the same executable and fixture.

| Pair | Settled candidate (ms) | Settled control (ms) |
| ---: | ---: | ---: |
| 1 | 1738.869 | 1695.390 |
| 2 | 1571.775 | 1484.705 |
| 3 | 1705.103 | 1625.237 |
| 4 | 1523.731 | 1561.791 |
| 5 | 1579.729 | 1667.751 |
| 6 | 1490.175 | 1635.720 |
| 7 | 1492.822 | 1459.752 |

The change won three pairs and added 33.070 ms at the paired median.
All 14 captures passed their audits, and the guard exited zero at
752,402,432 sampled bytes. Launch loads were 27.91–30.26. Commit
`6bc3cdbc5` restored the original box type calculation after the settled
delay repeated. All three affected files matched their pre-experiment
contents after the revert.

## December 8 background requests during style resolution

Commit `c8f3b665c` starts eligible Old Reddit listing background requests
as the first style pass publishes computed styles. It walks the light DOM
in the same order as the post-style scan and lets that scan resume from
the first unvisited element. Hidden subtrees, duplicate URLs, the shared
image and favicon budget, normal filtering, and the fetch pool still
follow the existing policy. The same-executable control sets
`VOX_RETAIN_POST_STYLE_BACKGROUND_PRELOAD=1`.

Focused tests covered cascade precedence, `display:none`, `display:contents`,
visibility overrides, URL deduplication and limits, capture readiness, and
the resume path. The first compile exposed the preload test's stale budget
name. The first preallocation run then caught a crash in the optional
pointer used to resume the scan. The revised code passed both policies with
default GC and `-prealloc -gc none` with arena poisoning. The separate
initial resource layout test also passed with default GC. All successful
test guards exited zero. Compiles used clang, `-enable-globals`, and
`-memory-limit 10G`. V `7ffce10` had SHA-256
`ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69`.
The preallocation compiler SHA-256 was
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`.

### First 128 elements

Receipt `20261208-232546-f7a5907e` verified head `c8f3b665c` with a dirty
inventory and 33 parallel C `-prod` units. Executable SHA-256 was
`10d6401584851ba75cde96f64196a5939b000ef705729232f44682113cef1f34`.
The build and smoke guards exited zero at 11,514,757,120 and 53,411,840
sampled bytes.

The three instrumented launches started the dropdown icon request and
favicon together at the ninth visited element. The icon moved earlier
by 1.694, 90.056, and 30.250 ms from the main response request. The last
of the five CSS image requests moved earlier in one pair and later in two.
Inclusive style-construction work fell by 341,316, 346,332, and 457,343
main-thread instructions. Diagnostic PNG times were 671.726/597.891,
604.243/604.806, and 565.354/542.847 ms. The guard exited zero at
768,802,816 sampled bytes.

| Pair | Settled candidate (ms) | Settled control (ms) | Ready candidate (ms) | Ready control (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1317.817 | 1334.601 | 439.389 | 443.674 | 1269.880 | 1391.591 | 390.550 | 544.173 |
| 2 | 1270.641 | 1276.743 | 490.939 | 481.573 | 1203.287 | 1328.330 | 385.542 | 558.198 |
| 3 | 1271.556 | 1276.932 | 552.137 | 543.936 | 1200.156 | 1282.728 | 394.163 | 568.102 |
| 4 | 1266.880 | 1268.637 | 515.564 | 504.182 | 1162.286 | 1286.719 | 382.838 | 586.511 |
| 5 | 1262.673 | 1225.196 | 481.579 | 491.045 | 1161.511 | 1287.523 | 446.733 | 616.093 |
| 6 | 1192.016 | 1176.930 | 480.487 | 504.225 | 1196.375 | 1339.525 | 435.705 | 569.652 |
| 7 | 1208.319 | 1230.231 | 493.213 | 504.508 | 1202.032 | 1333.585 | 475.304 | 585.411 |

The same-build comparison won five of seven settled pairs and four of
seven ready pairs, saving 5.377 and 4.285 ms at the paired medians. The
last of the five CSS requests moved earlier by paired medians of 1.863
and 5.160 ms. Launch loads were 13.49–15.79 and 13.49–14.55 on 18 CPUs.
The guards sampled 739,557,376 and 742,555,648 bytes.

Vox won every pair against Brave. With the shared 750 ms settle, Vox
used 9.67% less elapsed time at the paired median (ratio 0.90329), with
a 268.523 ms shortfall against 30%. Without the added settle, the ratio
was 0.71770, or 28.23% less time and a 9.630 ms shortfall against 30%.
The slowest Vox divided by the fastest Brave was 0.98998 and 0.87344.
Launch loads were 12.00–13.34 and 10.71–11.28. The guards sampled
1,121,566,720 and 1,160,822,784 bytes and adopted eight Brave roots each
including calibration.

All 62 launches in the diagnostics and timed pairs exited zero and
passed the existing exact per-engine RGBA references, viewport and
25-post order checks, and five original script hashes. Vox ran LibJS
with JavaScriptCore uninitialized. Both browsers ran headless at
1024×768 and 1×, with private per-launch profiles and HTTP caches, and
retained OS caches. Timings ran from process launch through the complete
document PNG, including CDP delivery for Brave. The executable, native
libraries, filter worker, and 148-response replay were pinned. The
manifest SHA-256 was
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
Brave reported Chromium `158.0.8127.108`. Its executable and framework
SHA-256 values were
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`
and `356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.
The signed-out live request redirected to login with HTTP 403.

### First 384 elements

Commit `c4df9abed` extended the scan to reach the header sprite, signup
art, and first post's controls. The focused suite passed again with both
policies under default GC and preallocation with arena poisoning. The
33-unit parallel production receipt `20261208-233116-da0b9665` verified
head `16fb6246c` with a dirty inventory. The executable SHA-256 was
`9ea82f6344ff7d7bfece39a2c8091457c2a6c98092d1c15ee7ea6c5768f4ce3d`.
Build and smoke guards exited zero at 11,484,364,800 and 63,406,080
sampled bytes.

The extended scan queued every CSS image and the favicon during style
resolution at visited elements 9, 165, 227, and 255. In three instrumented
pairs the last CSS request moved by −200.842, +183.370, and +135.374 ms,
where positive means earlier. Layout, script execution, and content
audits still completed. Inclusive installation used 8,623,036 more,
6,170,170 fewer, and 5,997,566 fewer main-thread instructions. Diagnostic
PNG times were 1247.449/1020.745, 968.934/1057.811, and 934.174/966.846 ms
at launch loads of 31.81–34.24. The guard exited zero at 813,744,128 bytes.

| Pair | Settled candidate (ms) | Settled control (ms) | Settled candidate, reverse (ms) | Settled control, reverse (ms) | Ready candidate (ms) | Ready control (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1598.827 | 1501.749 | 1473.803 | 1720.403 | 987.741 | 958.423 | 1652.681 | 1941.011 | 974.928 | 1283.183 |
| 2 | 1583.114 | 1554.416 | 1655.330 | 1534.305 | 1007.645 | 751.235 | 1812.047 | 1960.713 | 995.904 | 1128.945 |
| 3 | 1691.278 | 1678.338 | 1710.532 | 1779.445 | 804.392 | 957.479 | 1725.757 | 2232.356 | 893.448 | 1229.510 |
| 4 | 1677.501 | 1626.708 | 1600.343 | 1842.535 | 858.091 | 773.616 | 1729.257 | 1943.677 | 848.453 | 1032.580 |
| 5 | 1982.278 | 1506.477 | 1798.018 | 1800.826 | 881.472 | 877.054 | 1706.744 | 1705.458 | 886.273 | 1050.683 |
| 6 | 1548.536 | 1653.155 | 1848.820 | 1708.094 | 991.163 | 901.389 | 1488.709 | 1893.234 | 864.456 | 1113.333 |
| 7 | 1496.499 | 1663.390 | 1706.987 | 1732.888 | 694.565 | 999.844 | 1662.221 | 1622.614 | 694.531 | 1147.617 |

The last CSS request started a paired median 34.311 ms earlier in the
first settled cohort, 26.732 ms earlier in the reverse settled cohort,
and 20.809 ms earlier in the ready cohort. The candidate took 28.698 ms
longer, 25.900 ms less, and 29.319 ms longer at the paired capture medians,
winning two, five, and two pairs. Launch loads were 28.95–34.38,
24.62–29.78, and 30.13–33.07. The guards exited zero at 768,720,896,
764,493,824, and 756,170,752 sampled bytes.

The Brave comparison used 11.03% less time in the settled cohort (five
wins) and 22.35% less time in the ready cohort (seven wins). The median
shortfalls to 30% were 368.683 and 85.123 ms. The slowest Vox divided
by the fastest Brave was 1.11675 and 0.96448. Launch loads were
30.44–33.61 and 27.48–32.31. Guards exited zero at 1,125,187,584 and
1,142,276,096 sampled bytes, adopting eight Brave roots each. All 76
diagnostic and timed captures passed the same pixel, content, script,
and runtime audits, and all launches exited zero.

The headless screenshot smoke suite matched seven cases exactly and
`canvas-text` within its existing tolerance. `inline-node`, `ordered-list`,
and `text-decorations` differed from upstream by 6,106, 2,345, and 9,976
pixels in both policies. Their same-build candidate and control RGBA
hashes matched. Both smoke guards exited 1. The SVG image source-switch
reftest was pixel-exact and its guard exited zero.

Commit `e6d6b3aa3` restored the 128-element limit after the wider scan's
elapsed-time results disagreed. `paint/resource_preload.v` matched its
contents at `c8f3b665c` after the revert.

### Restored 128-element scan

The focused tests passed again with default GC and poisoned preallocation.
The 33-unit parallel production receipt `20261208-233756-07ad35e2`
verified head `e6d6b3aa3` with a dirty inventory. The executable SHA-256
was `3c3bb3226ffc703e0fb78b85dae309301839529185e380fcaf7f9e77a23edae8`.
The build and smoke guards exited zero at 11,452,661,760 and 91,258,880
sampled bytes.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1923.114 | 2481.814 | 1062.537 | 1326.321 |
| 2 | 1996.288 | 2114.823 | 940.663 | 1181.145 |
| 3 | 1916.376 | 2007.912 | 1030.420 | 1242.381 |
| 4 | 1928.800 | 1956.243 | 912.837 | 1120.175 |
| 5 | 1829.190 | 2006.840 | 905.535 | 1243.989 |
| 6 | 1856.080 | 1994.057 | 957.754 | 1250.742 |
| 7 | 1843.778 | 2066.612 | 991.937 | 1136.872 |

Vox won all seven settled pairs with 6.92% less elapsed time at the paired
median (ratio 0.93081) and a 460.240 ms shortfall to 30%. All settled
audits passed. The third ready Brave capture differed from its reference
by 2,610 pixels in the thumbnail region from (69, 528) through (138, 569).
That difference invalidated the ready cohort, whose observed median
ratio was 0.80112. The launch loads were 60.98–68.89 and 45.83–57.59.
All processes exited zero. The guards exited zero and 2 and sampled
1,131,626,496 and 1,199,079,424 bytes with eight Brave adoptions each.

## December 8 first LibJS task collection

On the restored build, three instrumented pairs raised both collection
thresholds to 128 MiB. They avoided one collection per launch and
118,329,545–120,746,433 main-thread instructions. At capture the mapped
heap was 34,816,000 bytes, compared with 32,325,632–32,505,856 for the
control. The paired median saving was 41.967 ms at launch loads of
42.27–45.83. The guard exited zero at 801,177,600 sampled bytes.

With the allocation threshold left at its standard value, separate
32 and 48 MiB task-only trials also avoided one collection and ended at
34,816,000 mapped bytes in all six launches. The 32 MiB arm avoided
118,611,102–120,206,085 main-thread instructions. Its paired median
diagnostic saving was 34.193 ms, while 48 MiB took 43.076 ms longer.
Launch loads were 43.06–45.68 and 43.23–44.58. All 18 instrumented
captures across the three threshold settings passed the exact audits.
The task-only guards exited zero at 804,716,544 and 775,241,728 bytes.

| Pair | 128 MiB task and allocation (ms) | Control (ms) | 32 MiB task (ms) | Control (ms) | 48 MiB task (ms) | Control (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1061.662 | 1103.629 | 1521.325 | 1555.518 | 1020.346 | 977.270 |
| 2 | 1021.067 | 1021.154 | 1275.666 | 1526.526 | 922.969 | 1005.385 |
| 3 | 1062.443 | 1110.470 | 1242.152 | 1103.216 | 776.437 | 689.535 |

Commit `e9336f924` sets the initial JavaScript task threshold to 32 MiB.
The allocation-triggered threshold starts at 64 MiB, and any collection
hands both back to the existing live-heap policy. The same-executable
control restores the 16 MiB initial task threshold with
`VOX_RETAIN_JS_HEAP_COLD_TASK_THRESHOLD=1`. The standalone startup test
checks the first collection under each policy. The trigger, scope, and
root tests passed in both modes with the production V compiler,
`-memory-limit 10G`, `-enable-globals`, `-prealloc -gc none`, `-d vox_js_heap`,
and arena poisoning. Running the new cold test inside the trigger suite
first disturbed a later test's live-heap baseline. Each suite passed
after the cold test moved to its own fresh process. The production-style
LibJS heap stress test also passed both policies, collecting unreachable
objects and preserving live objects across a second allocation cycle.
Its explicit collection left 2,605,056 and 2,670,592 bytes live in the
candidate and control.

Production validation of this source change was interrupted by the shared
build. Receipts `20261208-234901-97e4c7ce` and `20261208-234949-467d2e8d`
exited 1 because the concurrent Fetch trace accessed the private
`libjs.Position` type from `libjsdom/fetch_trace.v`. The successfully
compiled predecessor of those attempts had been marked superseded.

The latest published bundle for the follow-up was verified at `6622a7c3b`,
executable SHA-256
`02377470530acfb3b5b8172af7c83fd5300bab3389b21f26d4868b8796281605`.
Its existing environment override reproduced the initial 32 MiB task
threshold for a same-executable comparison. This override also fixes
later task thresholds, though none of its runs reached a collection
before capture. The control collected once in each run. All 28 captures
and exits passed headlessly. Candidate heap mapping was 34,816,000 bytes
compared with 32,309,248–32,358,400 for the control.

| Pair | Settled 32 MiB (ms) | Control (ms) | Ready 32 MiB (ms) | Control (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1753.470 | 1579.485 | 894.472 | 838.321 |
| 2 | 1706.823 | 1515.250 | 869.262 | 1009.581 |
| 3 | 1652.349 | 1867.710 | 852.801 | 910.922 |
| 4 | 1801.254 | 1769.238 | 883.622 | 686.151 |
| 5 | 1690.292 | 1726.880 | 969.159 | 959.878 |
| 6 | 1696.155 | 1459.837 | 844.344 | 957.625 |
| 7 | 1835.157 | 1750.453 | 889.305 | 902.221 |

With the shared settle it won two of seven pairs and the paired median
took 84.704 ms longer. Without the added settle it won four of seven and
saved 12.916 ms at the paired median. Launch loads were 31.38–35.53 and
29.46–31.33. The guards exited zero at 763,953,152 and 756,940,800
sampled bytes.

The reverse-order settled repeat used the same bundle and override.

| Pair | Settled 32 MiB (ms) | Control (ms) |
| ---: | ---: | ---: |
| 1 | 1573.294 | 1395.179 |
| 2 | 1939.944 | 1751.313 |
| 3 | 1938.444 | 1824.954 |
| 4 | 1851.006 | 1774.244 |
| 5 | 1746.620 | 1862.529 |
| 6 | 1824.092 | 1901.027 |
| 7 | 1884.676 | 1896.307 |

The override won three of seven pairs and took 76.762 ms longer at the
paired median. All captures passed, all browser exits were zero, and the
guard exited zero at 766,083,072 sampled bytes. Launch loads ranged from
33.43 to 37.16. Commit `a876faa67` restored the previous heap threshold
after both settled comparisons regressed. The active optimization remains
the 128-element background scan. It has passed exact production capture
audits, and the 30% elapsed-time target with the shared settle remains open.
The published `6622a7c3b` bundle passed the final `--headless-smoke` check
with the default heap policy. The browser and its guard exited zero.

## December 8 JPEG thumbnail decoding on fetch workers

The archived listing requested 24 preview images. Twenty-two had JPEG bodies
and two had PNG bodies. In one baseline trace the first preview request followed
the main request by 210 ms and the last by 250 ms. The first paint command
recording happened once per launch. Moving small JPEG decodes to the existing
fetch workers lets the document thread receive pixels while it runs style and
layout. Model publication, load callbacks, and the compressed response used
by native paint still follow the normal image path.

The worker checks up to 64 KiB of compressed input and allocates at most
128 KiB of decoded rows per result. The existing TurboJPEG decoder keeps
profiled and unsupported inputs on the usual decode path. The document
owner copies the rows before delivering callbacks. Cancellation drains
results already queued and a producer frees any buffer it could not publish.
Child document completions share the same handoff. The same-build control
sets `VOX_DISABLE_WORKER_JPEG_THUMBNAIL_DECODE=1`.

Focused suites passed with both decode policies in default GC, `-gc none`,
and `-prealloc -gc none` with arena poisoning. They covered exact JPEG rows,
oversized or color-profiled input, SVG fallback, buffered-result cleanup,
asynchronous image and load delivery, lazy images, favicon sharing, and
child documents. The wider preallocation harness initially failed an
existing lazy-image redraw assertion, then passed in both decode modes.
An earlier compile caught the second image completion consumer in child
documents. The first wider compile also hit a native header include-order
error, which the corrected test invocation avoided by loading the navigation
test header before the document frame test header.

Builds used clang, `-enable-globals`, and `-memory-limit 10G`. Default GC and
no-GC checks used V `7ffce10`, SHA-256
`ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69`.
Preallocation used the production compiler, SHA-256
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`.

The baseline traces used head `b17274841` and executable SHA-256
`3104bbe9d9720b8f9568fe5d5e927f7472789f00b81eb5f7371d2ba5d8e27d27`.
The two instrumented pairs used the ordinary and reduced initial
background-request batches. They took 760.258/659.788 and
577.118/597.075 ms without an added settle. All captures matched, and
the 3 GiB guard exited zero at 774,782,976 sampled bytes.

Receipt `20261208-230858-84eeba1e` verified staged head `4421a36fb` with
a dirty source inventory and 33 parallel C `-prod` units. Its executable
SHA-256 was
`8e08c15af2057f742733a771043e383d2795e6908a3f09fff21b3445c5ac2ca3`.
The production build and headless smoke guards exited zero at
11,536,973,824 and 68,206,592 sampled bytes. The measured cohorts pinned
the same executable, native libraries, filter worker, and archive inputs.

The eligibility pair adopted 22 worker-decoded JPEGs with the change
and zero in the control. Both exact captures passed at 621.416/610.822 ms
without an added settle. The guard exited zero at 729,661,440 sampled bytes.
In three separately instrumented pairs without the adoption logging,
inclusive main-thread image completion took 3,416,772/18,941,467,
3,469,367/18,858,334, and 3,643,471/18,874,311 instructions. The median
paired reduction was 15,388,967 main-thread instructions. The corresponding
zero-settle times were 619.190/616.346, 654.634/651.106, and
649.417/647.725 ms. All six captures passed at launch loads of 17.95–18.55.
The guard exited zero at 792,526,848 sampled bytes.

| Pair | Worker (ms) | Document (ms) | Worker, reverse (ms) | Document, reverse (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1295.225 | 1297.698 | 1333.253 | 1355.071 | 1272.772 | 1442.299 | 545.599 | 727.701 |
| 2 | 1354.416 | 1293.273 | 1340.387 | 1299.133 | 1341.680 | 1486.986 | 561.119 | 799.651 |
| 3 | 1346.090 | 1336.165 | 1354.831 | 1325.710 | 1333.652 | 1473.664 | 557.118 | 762.902 |
| 4 | 1347.457 | 1383.031 | 1308.939 | 1353.306 | 1342.877 | 1481.027 | 553.511 | 793.215 |
| 5 | 1371.492 | 1342.177 | 1330.892 | 1358.122 | 1332.479 | 1467.592 | 603.232 | 784.400 |
| 6 | 1382.249 | 1346.378 | 1346.117 | 1327.063 | 1348.583 | 1486.947 | 561.436 | 740.674 |
| 7 | 1416.619 | 1411.306 | 1304.261 | 1294.258 | 1331.308 | 1470.372 | 542.664 | 755.030 |

In two seven-pair unprofiled comparisons with the fixed 750 ms settle,
worker decoding won two and three pairs. It added 9.925 and 10.003 ms
at the paired medians. The repeat started with the document decoder.
Launch loads were 16.10–17.95 and 12.31–13.97. The guards exited zero
at 743,948,288 and 741,736,448 sampled bytes. Commit `0ba762b21`
restored the original decoder because the same-build elapsed-time
regression repeated. All 15 touched source and test files matched their
pre-experiment contents after the revert.

Vox won all seven pairs in both Brave comparisons. With the 750 ms settle
it took 9.46% less elapsed time by the paired median (ratio 0.90542).
The paired median lead was 139.064 ms and the shortfall to 30% was
302.088 ms. Without the added settle it took 26.97% less time (ratio
0.73026), with a 205.784 ms lead and a 23.087 ms shortfall to 30%.
The slowest Vox divided by the fastest Brave was 0.93502 and 0.82896.
Launch loads were 15.45–16.72 and 14.77–16.06 on 18 CPUs. The guards
exited zero, adopted eight Brave roots each including calibration,
and sampled 1,199,996,928 and 1,202,847,744 bytes.

Every cold launch used a fresh profile and HTTP cache. The archive
kept its 148-response manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
The browsers ran headless at 1024×768 and 1×. The endpoint included the
completed PNG and CDP delivery for Brave. OS caches stayed in place.
All captures passed their per-engine exact pixels, 25 ordered post IDs,
five script hashes, and browser exits. Vox executed LibJS with
JavaScriptCore uninitialized. Brave reported Chromium `158.0.8127.108`,
executable SHA-256
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`,
and framework SHA-256
`356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.
The direct signed-out live request redirected to login with HTTP 403.

The `svg-image-source-switch-same-size` reftest passed pixel-exactly.
The broader headless screenshot suite passed seven cases exactly and
`canvas-text` within its existing tolerance. `inline-node`,
`ordered-list`, and `text-decorations` exceeded upstream references in
both decoder modes. Candidate and control captures had identical RGBA
bytes for each case. Their upstream difference counts were 6,106,
2,345, and 9,976 pixels. The wider screenshot guards exited 1.

### Restored document-thread decoding

The focused preallocation suite passed again after the revert with
arena poisoning. Receipt `20261208-231354-eab4d6bf` published the restored
build at verified head `6b7742b3d` with 33 parallel C `-prod` units.
The receipt marks the source inventory dirty. The executable SHA-256 was
`cd0f11b6df03c69b13899a6be44638068f96f458f91106c9b058de4a747fc147`.
The build and smoke guards exited zero at 11,496,112,128 and
47,333,376 sampled bytes. Both headless cohorts followed the same
archive, timing, cache, viewport, and audit protocol on that build.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1400.991 | 1466.382 | 486.078 | 665.500 |
| 2 | 1350.462 | 1544.218 | 493.996 | 687.104 |
| 3 | 1278.399 | 1444.362 | 502.760 | 674.389 |
| 4 | 1289.612 | 1426.176 | 483.363 | 629.298 |
| 5 | 1266.290 | 1378.803 | 479.401 | 644.439 |
| 6 | 1281.986 | 1400.593 | 494.401 | 663.107 |
| 7 | 1297.438 | 1463.496 | 541.280 | 742.084 |

Vox won all seven pairs in both cohorts. With the fixed 750 ms settle
it took 9.58% less time at the paired median (ratio 0.90424), with a
136.564 ms lead and a 291.289 ms shortfall to 30%. Without the added
settle it took 25.61% less time (ratio 0.74390), with a 171.629 ms lead
and a 28.294 ms shortfall. The slowest Vox divided by the fastest Brave
was 1.01609 and 0.86013. Launch loads were 18.01–22.97 and 15.29–17.05.
All 28 captures passed their exact pixel, content, script, and runtime
audits. Every browser and guard exited zero. Each guard adopted eight
Brave roots including calibration and sampled 1,199,112,192 and
1,171,472,384 bytes respectively.

## December 8 custom-property data publication

Commit `02112879f` keeps the existing element or pseudo-element custom-property
data when the cascade inherits the same environment. The style pass reads
the previous environment once and skips a second publication when it already
owns the selected record. When sampled custom properties have an animation
overlay, the cascade publishes that overlay with its resolved base in one
operation. `VOX_RETAIN_UNCHANGED_CUSTOM_PROPERTY_PUBLICATION=1` restores the
redundant writes for the matched control.

The reproduction for an inherited color across a child style update and
removal of the parent's inline variable passed in both modes in default GC,
`-gc none`, and `-prealloc -gc none` with arena poisoning. The preallocation
cascade workspace, cascade storage, and map comparison suites also passed in
both modes. The workspace run included the existing empty-cascade and
deferred-declaration helpers. An earlier command named the deferred-declaration
test incorrectly and exited 1 before compilation. The environment reuse suite
exited 1 at the post-registration identity assertion at line 179 in both
modes and when rebuilt with the previous source. The focused builds used
clang, `-enable-globals`, and `-memory-limit 10G`. Default and no-GC builds
used V `7ffce10`, SHA-256
`ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69`.
Preallocation used the production compiler.

In a separate baseline trace on verified head `7b6829318`, installation took
204–226 ms and each launch ran one LibJS collection. The four captures
matched their reference. Two instrumented pairs alternated the default
heap trigger and `VOX_JS_HEAP_COUNT_DOCUMENT=0`. Their zero-settle PNG times were 801.956/707.821 and 667.091/641.384 ms. Under those settings the
collection still ran before the first complete frame in all four launches,
using 105,359,469–113,874,868 main-thread instructions. The guard exited
zero at 775,536,640 sampled bytes. The baseline executable SHA-256 was
`6341fd028e7f6147433f46f68bcca114d95815beca9610a65716468ab5a07c0b`.

Receipt `20261208-225109-4f3b6d29` published the build with 33 parallel C
`-prod` units at verified head `69bd4b3c8`, including `02112879f`, with a
dirty source inventory. The executable SHA-256 was
`298a272d19df5bbfe4198f42bbd5d1ae8e6471451581ece815e81716a9288341`.
The compiler SHA-256 was
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`.
Build and smoke guards exited zero at 11,522,031,616 and 53,149,696
sampled bytes. All cohorts pinned this executable, its runtime libraries,
the filter worker, and the replay inputs.

In three instrumented pairs, inclusive main-thread style-construction
counts with the change and with redundant writes were 695,797,760/694,673,960,
695,074,385/696,851,462, and 695,240,251/695,803,688 instructions. The paired
median reduction was 563,437. The corresponding zero-settle PNG times were
660.857/673.469, 655.356/650.665, and 711.319/729.779 ms. All six captures
passed at launch loads of 19.24–20.91 on the 18-CPU host. The guard exited
zero at 803,553,280 sampled bytes.

| Pair | Fewer writes (ms) | Control (ms) | Fewer writes, reverse (ms) | Control, reverse (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1401.665 | 1343.958 | 1293.264 | 1340.522 | 1407.294 | 1572.100 | 546.281 | 748.415 |
| 2 | 1273.758 | 1284.409 | 1335.586 | 1339.649 | 1410.190 | 1547.056 | 554.787 | 740.091 |
| 3 | 1303.606 | 1343.271 | 1338.201 | 1345.145 | 1352.348 | 1499.343 | 539.534 | 709.625 |
| 4 | 1345.661 | 1352.558 | 1403.344 | 1405.422 | 1359.830 | 1507.474 | 489.444 | 708.461 |
| 5 | 1376.242 | 1345.116 | 1326.804 | 1326.363 | 1385.384 | 1599.015 | 545.398 | 699.336 |
| 6 | 1330.918 | 1344.178 | 1328.030 | 1323.810 | 1410.431 | 1544.408 | 526.127 | 685.567 |
| 7 | 1327.801 | 1408.821 | 1269.656 | 1321.945 | 1409.931 | 1546.880 | 534.970 | 737.786 |

The two unprofiled same-build cohorts used the fixed 750 ms settle and
opposite starting orders. The change won five of seven pairs each time,
with median paired savings of 10.650 and 4.063 ms. Launch loads ranged
from 17.24 to 19.24 and from 16.44 to 19.02. The guards exited zero at
742,031,360 and 741,490,688 sampled bytes. The observed gain varied across
pairs and was small relative to normal whole-load variation.

Vox won every pair against Brave in both cohorts. With the 750 ms settle,
Vox used 9.79% less elapsed time at the paired median (ratio 0.90206).
Its paired median lead was 146.994 ms and the shortfall to 30% was
306.824 ms. Without the added settle, Vox used 25.04% less time (ratio
0.74962), with a 185.304 ms lead and a 36.723 ms shortfall to 30%. The
slowest Vox divided by the fastest Brave was 0.94070 and 0.80924.
Launch loads were 16.74–19.56 and 18.93–20.47. The guards exited zero,
adopted eight Brave roots each including calibration, and sampled
1,157,169,152 and 1,118,797,824 bytes.

All comparisons used headless 1024×768 at 1×, and timed launch through
completed document PNG including CDP delivery for Brave. Each launch had
its own process, profile, and HTTP cache. OS caches were retained. The
148-response original-origin archive kept manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
Every run passed its exact per-engine reference, 25 ordered post IDs,
all five script hashes, and process exit. Vox executed LibJS and left
JavaScriptCore uninitialized. Brave reported Chromium `158.0.8127.108`.
The executable and framework SHA-256 values were
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`
and `356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.
The direct signed-out live request redirected to login with HTTP 403.

## December 8 direct invalidation flags for simple compounds

Commit `241b55fcc` publishes the invalidation flags from a single compound
selector when none of its simple selectors takes selector arguments. This
avoids building and merging a temporary invalidation graph for each eligible
selector. Publication retains the existing self and subtree merge rules and
copies newly published keys into the destination arena. Combinators and
selector arguments keep the graph path. The same-build control sets
`VOX_RETAIN_FLAT_SELECTOR_INVALIDATION_GRAPH=1`.

Four initial headless traces on verified head `55529c9fa` used executable
SHA-256 `ac9ca3dece0f16d45ead099ef915e3a187fe9f4c531e8e4d276e308594950857`.
Each entered the rule-cache scope three times and measured 108,663,608 to
109,011,352 exclusive main-thread instructions there. All four captures
passed and their guard exited zero at 768,606,208 sampled bytes.

The workspace tests compared both paths against the full graph builder
with prepared and unprepared selectors, scope roots, and retired source
arenas. Both modes passed in default GC, `-gc none`, and preallocation
with arena poisoning. The rule-cache extension suite passed in default
GC and both preallocation modes. The repeated-storage suite passed in both
preallocation modes with the workspace helpers included through `-file-list`.
The compiles used clang, `-enable-globals`, and `-memory-limit 10G`. Default
and no-GC runs used V `7ffce10`, SHA-256
`ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69`.

Receipt `20261208-223512-289e612b` verified staged head `6db659312`,
including `241b55fcc`, with a dirty source inventory and 33 parallel C
`-prod` units. The executable SHA-256 was
`4096931661e30973921ccce35e2e6ffcdb5e61ac3b68139cc17810fbc6e0ce66`.
The compiler SHA-256 was
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`,
also used for the focused `-prealloc -gc none` builds. The production build
and smoke guards exited zero at 11,464,884,224 and 54,624,256 sampled bytes.
The cohorts pinned the same executable, native libraries, filter worker,
and other replay inputs and verified their identities throughout.

In three instrumented pairs, the direct and graph paths took
100,565,814/109,072,422, 100,813,287/108,914,026, and
100,797,365/107,734,881 exclusive main-thread rule-cache instructions.
The median paired reduction was 8,100,739 instructions. Their zero-settle
launch-to-PNG pairs were 787.029/741.765, 751.844/733.791, and
651.994/726.328 ms. All six captures passed. The guard exited zero at
782,204,928 sampled bytes at launch loads of 24.93–25.96 on 18 CPUs.

| Pair | Direct (ms) | Graph (ms) | Direct, reverse (ms) | Graph, reverse (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1419.340 | 1427.982 | 1336.748 | 1323.074 | 1342.664 | 1487.114 | 604.012 | 849.760 |
| 2 | 1343.903 | 1385.223 | 1347.670 | 1346.321 | 1326.641 | 1424.898 | 550.589 | 752.285 |
| 3 | 1354.028 | 1302.072 | 1335.254 | 1347.883 | 1340.405 | 1416.924 | 541.485 | 805.326 |
| 4 | 1292.343 | 1279.813 | 1332.414 | 1354.895 | 1374.031 | 1471.818 | 592.516 | 754.266 |
| 5 | 1291.981 | 1276.831 | 1344.272 | 1349.150 | 1343.121 | 1527.878 | 525.956 | 698.223 |
| 6 | 1309.655 | 1267.790 | 1352.185 | 1381.580 | 1383.860 | 1526.057 | 544.724 | 717.668 |
| 7 | 1304.774 | 1298.698 | 1295.462 | 1326.706 | 1338.441 | 1464.078 | 617.379 | 826.050 |

Both unprofiled same-build cohorts added a 750 ms settle. The first started
with the direct path, which won two pairs and added 12.529 ms at the paired
median. The reverse order won five and saved 12.629 ms at the paired median.
The opposite directions leave the elapsed-time effect unresolved. Launch
loads were 22.59–24.05 and 13.89–14.42. The guards exited zero at
741,490,688 and 744,734,720 sampled bytes.

Vox won all seven pairs in each Brave comparison. With the 750 ms settle,
it took 8.58% less time at the paired median (ratio 0.91419) with a
125.638 ms lead and a 315.620 ms shortfall to 30%. The zero-settle cohort
started with Brave and measured 25.26% less time (ratio 0.74739), a
201.696 ms lead, and a 37.200 ms shortfall to 30%. Dividing the slowest Vox
by the fastest Brave gave 0.97667 and 0.88421. Launch loads were 19.80–22.07
and 18.08–19.09. The guards adopted eight Brave roots each including
calibration and sampled 1,130,774,528 and 1,201,618,944 bytes. All browser
and guard exits were zero.

The cohorts ran headless through completed document PNG at 1024×768 and
1×, including CDP delivery for Brave. Each launch used a fresh process,
profile, and HTTP cache. OS caches stayed in place. Both browsers used
the same 148-response original-origin replay, with manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
Every capture passed its exact per-engine pixel reference, 25 ordered
posts, and five script hashes. Vox executed LibJS with JavaScriptCore
uninitialized. Brave reported Chromium `158.0.8127.108`, executable SHA-256
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`,
and framework SHA-256
`356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.
The signed-out live request redirected to login with HTTP 403.

The standard headless screenshot smoke passed seven cases exactly and
`canvas-text` within its existing tolerance. The three cases that exceeded
their upstream references also failed in the same-build control. Each
candidate/control pair had identical RGBA bytes across all 480,000 pixels.
Their differences against upstream were 6,106 pixels for `inline-node`,
2,345 for `ordered-list`, and 9,976 for `text-decorations`. The full and
focused screenshot guards exited 1.

The wider preallocation suites for style invalidation, relational selector
settling, and unchanged relational dependencies passed in both modes with
arena poisoning. All focused compiler and runtime guards exited zero.

## December 8 selector invalidation match sets

Four headless traces on verified head `9b0499f64` each entered the
style rule-cache scope three times and measured 115.81–116.30 million
exclusive main-thread instructions there. The executable SHA-256 was
`e3cf53abf90daad2ff3a3388e91c6e60050ce0bae8f9415cf5b27c34feab278b`.
All captures passed and the guard exited zero at 765,657,088 sampled bytes.

Commit `5d047baa8` builds one invalidation property set for a compound
without nested selectors. The descendant and sibling plans can read that
same set. Compounds with selector arguments still build the subject set
with the existing exclusions for `:not()` and collect dependencies for
`:has()`. `VOX_RETAIN_SEPARATE_INVALIDATION_SUBJECT_SET=1` restores the
previous two passes for the same-build control.

The selector workspace tests passed in default GC, `-gc none` and
`-prealloc -gc none` in both modes with arena poisoning enabled. The
rule-cache extension suite passed in default GC and in both preallocation
modes. The repeated-storage suite passed in both preallocation modes with
the workspace test file included through `-file-list`. A standalone
compile of that suite exited 1 because its helper lives in the workspace
test file. The compiled tests used clang, `-enable-globals` and
`-memory-limit 10G`. Default and no-GC runs used V `7ffce10`,
SHA-256 `ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69`.
Preallocation used the production compiler.

Receipt `20261208-222448-b769a091` verified the published build at
`5d047baa8` with a dirty source inventory and 33 parallel C `-prod`
units. The executable and compiler SHA-256 values were
`7bf24498a2b4646802c5a384b50738707a12a6da3b4b5ef03d06a85aab6cbe64`
and `abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`.
The build and smoke guards exited zero at 11,458,789,376 and
95,780,864 sampled bytes. The browser measurements pinned the
executable, native libraries, and worker under one lease.

In three instrumented pairs, exclusive main-thread rule-cache counts
with one or two sets were 109,427,616/116,160,493,
108,851,547/116,247,565, and 108,929,227/115,764,041 instructions.
The paired median reduction was 6,834,814 instructions. The corresponding
launch-to-PNG pairs with zero added settle were 911.597/730.628,
718.869/710.856, and 657.652/643.257 ms. The first candidate made two
flow layout passes and the other five launches made one. Launch loads
ranged from 23.58 to 24.16. The diagnostic guard exited zero at
796,344,320 sampled bytes.

| Pair | Shared set Vox (ms) | Repeated sets Vox (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1394.159 | 1361.972 | 1280.126 | 1393.817 | 540.573 | 787.967 |
| 2 | 1396.230 | 1401.802 | 1273.421 | 1395.670 | 522.913 | 684.191 |
| 3 | 1372.344 | 1417.164 | 1315.286 | 1454.009 | 487.893 | 699.530 |
| 4 | 1410.786 | 1462.778 | 1325.855 | 1450.829 | 487.216 | 638.681 |
| 5 | 1406.187 | 1408.854 | 1302.204 | 1419.332 | 505.588 | 678.157 |
| 6 | 1335.857 | 1343.135 | 1328.021 | 1472.947 | 496.799 | 672.628 |
| 7 | 1294.137 | 1311.053 | 1320.766 | 1417.389 | 434.321 | 634.304 |

The unprofiled same-build cohort used the 750 ms settle. Sharing won six
of seven pairs with a 7.279 ms paired median lead and a ratio of 0.99458.
Launch loads ranged from 22.50 to 24.88, and the guard exited zero at
745,406,464 sampled bytes. Individual variation exceeded the median gain.

Both Brave cohorts used headless 1024×768 at 1× and the 148-response
original-origin replay. The manifest SHA-256 was
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
Every launch had a fresh process, private profile and HTTP cache.
OS caches stayed in place. Timing ended at completed document PNG,
including its CDP delivery for Brave. Brave reported Chromium
`158.0.8127.108` and executable SHA-256
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`.
Every capture passed the exact per-browser pixels, 25 ordered posts
and five script hashes. Vox executed LibJS with JavaScriptCore
uninitialized. Every browser and guard exited zero.

Vox won all seven pairs in each cohort. The paired median ratios were
0.91386 with 750 ms settle and 0.73859 without added settle, or 8.61%
and 26.14% less elapsed time. Its paired median leads were 122.249 and
175.829 ms. The gaps to 30% were 304.453 and 25.960 ms. The slowest Vox
divided by the fastest Brave was 0.95279 and 0.85223 respectively. Launch
loads on 18 CPUs were 19.45–21.58 and 18.61–19.69. The guards each
adopted eight Brave roots and peaked at 1,208,696,832 and 1,205,043,200
bytes. A direct signed-out live request redirected to login with HTTP 403.

The wider preallocation CSS checks passed for style invalidation,
relational selector settling, and unchanged relational dependencies.
The standard headless screenshot smoke passed seven cases exactly and
`canvas-text` within its existing sparse tolerance. Three cases exceeded
their references in both lookup modes. The corresponding 480,000-pixel
RGBA captures were identical between the current and previous paths for
each case. The differing-pixel counts against the upstream references
were 6,106 for `inline-node`, 2,345 for `ordered-list`, and 9,976 for
`text-decorations`. The full and focused screenshot guards exited 1.

## December 8 parser stylesheet link discovery

The parser host used to query the full document for external stylesheet
links before each blocking script and at the end of parsing. The cache
keeps link elements in document order. Appending, removing, or moving a
subtree that can contain a link retires the cached list. The install
step still reads current attributes and resolves the preferred sheet set
on each call. A matching subtree tag bit can conservatively trigger an
extra scan after a hash collision. The scanner uses the document's
retained allocation owner when a script resumes parsing within scratch
storage. The control is `VOX_RETAIN_PARSER_STYLESHEET_LINK_SEARCH=1`.

The focused external-stylesheet suite passed with both lookup policies
under default GC, `-gc none`, and `-prealloc -gc none` with arena poisoning.
It covered late link attributes, current sheet-set selection, reordered
and removed links, fragment insertion, and use after scratch retirement.
Compiles used clang, `-enable-globals` and `-memory-limit 10G`.
The default and no-GC compiler was V `7ffce10` with SHA-256
`ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69`.
Preallocation used the production compiler. All final focused build
and run guards exited zero.

Commit `eeeae8279` published in receipt `20261208-221604-0f78c1ce`
with 33 parallel C `-prod` units and a dirty source inventory. The
compiler and executable SHA-256 values were
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`
and `41995b314ac35911454e4e602a0030d7aedbec17db741d8cb8d74c72927d7b72`.
The build and smoke guards exited zero at 11,475,828,736 and
59,244,544 sampled bytes. The same lease pinned the executable, native
libraries and worker through all four cohorts.

All three diagnostic pairs made ten calls to install parser stylesheets
per arm. Their measured DOM tag query stages fell from 18 to 11 per
launch. The entire stylesheet scope took 73,305,798/73,733,061,
73,212,124/73,892,376, and 73,093,675/73,839,424 main-thread instructions
with the cache and repeated search. The median paired reduction was
680,252 instructions. The diagnostic launch-to-PNG pairs with no added
settle were 814.571/739.174, 746.792/768.519, and 749.959/741.220 ms.
The diagnostic guard exited zero at 789,610,496 sampled bytes and
one-minute launch loads of 20.12–21.72.

| Pair | Cached Vox (ms) | Repeated search Vox (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1478.975 | 1454.957 | 1344.959 | 1478.057 | 552.949 | 742.218 |
| 2 | 1405.314 | 1496.950 | 1334.608 | 1469.380 | 519.462 | 681.697 |
| 3 | 1401.025 | 1406.226 | 1340.064 | 1493.052 | 538.966 | 713.639 |
| 4 | 1416.515 | 1409.200 | 1336.198 | 1467.137 | 550.524 | 725.506 |
| 5 | 1341.577 | 1415.580 | 1334.375 | 1479.492 | 616.596 | 793.650 |
| 6 | 1343.947 | 1405.842 | 1335.871 | 1497.971 | 605.710 | 858.210 |
| 7 | 1344.562 | 1347.370 | 1333.525 | 1470.025 | 650.550 | 878.396 |

The seven unprofiled pairs against the repeated search used 750 ms
settle. The cache won five pairs with a 5.201 ms median paired lead
and a ratio of 0.99630. Individual variation exceeded the median lead.
Launch loads ranged from 21.74 to 24.17, and the guard sampled
742,195,200 bytes with exit zero.

Both cross-browser cohorts used fresh headless processes, private
profiles and HTTP caches, and retained OS caches. They used the 148-response
manifest `bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`
and a 1024×768 viewport at 1×. The endpoint was completed document PNG,
including CDP delivery for Brave. Brave reported Chromium
`158.0.8127.108` with executable SHA-256
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`.
All captures passed the exact per-engine pixel references, 25 ordered
posts and five script hashes. Vox executed LibJS with JavaScriptCore
uninitialized. All browser and guard exits were zero.

Vox won all seven pairs in each cross-browser cohort. The paired
median elapsed ratios were 0.90714 with the 750 ms settle and 0.75524
without added settle, or 9.29% and 24.48% less time. The median paired
leads were 136.500 and 177.055 ms. The gaps to 30% were 304.507 and
39.419 ms. The slowest Vox divided by the fastest Brave was 0.91672
and 0.95431 respectively. Launch loads were 18.85–21.59 and 18.57–19.65
on 18 CPUs. The guards each adopted eight Brave roots and peaked at
1,175,191,552 and 1,199,931,392 bytes. A direct signed-out live request
redirected to login with HTTP 403.

## December 8 pseudo-element type lookup

Four headless traces on verified head `f3ad89b73` recorded 62.65–63.47
million exclusive main-thread instructions in pseudo-element style
recomputation. The full style pass visited 1,523 elements in each trace.
All four captures passed and the 3 GiB guard exited zero at 763,707,392
sampled bytes. The baseline executable SHA-256 was
`852709ac4599cc58c1a062bb780e104a006c252554bbdd84e0ad8224c54a9c43`.

Commit `53d20419e` gives each indexed rule cache a table keyed directly
by pseudo-element type. Caches allocate the table on the first indexed
pseudo rule. Matching still uses the same per-type rule buckets and
retains the separate shadow scope paths for parts and assigned slots.
`VOX_USE_SPARSE_PSEUDO_SUBJECT_INDEX=1` restores hash-map lookups for
the same-build comparison.

The pseudo-subject tests passed in default GC, `-gc none`, and browser
preallocation with both lookup policies. The generated-content and
rule-cache extension tests passed under default GC and preallocation.
Extension also passed with the sparse control. Compiles used
`-cc clang -enable-globals -memory-limit 10G`, and the focused guards
all exited zero. The compiler was V `7ffce10` with SHA-256
`ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69`
for default GC and no GC. Preallocation used the production compiler.

Receipt `20261208-220404-0d216d5a` verified head `72cf2af1e` with
a dirty source inventory and 33 parallel C `-prod` units. The
compiler and executable SHA-256 values were
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`
and `37041b3b80e6821c12b6672410f14fcde6ce7b90bec88b8d03b3b4e013c094fb`.
The build and smoke guards exited zero at 11,533,615,104 and
73,433,088 sampled bytes. One lease pinned the same staged executable,
native libraries, and worker through the timed and instrumented cohorts.

Three instrumented pairs measured the indexed/sparse pseudo-element
scope at 61,051,093/62,453,212, 61,189,724/61,158,955, and
61,272,116/62,417,292 instructions. The paired median reduction was
1,145,176 instructions. Their launch-to-PNG times with zero settle
were 622.022/562.862, 584.217/573.099, and 575.540/499.495 ms.
Launch loads ranged from 26.34 to 27.76, and the guard sampled
780,435,456 bytes with exit zero.

| Pair | Indexed Vox (ms) | Sparse Vox (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1261.545 | 1329.970 | 1228.133 | 1393.428 | 524.593 | 684.400 |
| 2 | 1338.287 | 1334.805 | 1206.693 | 1337.920 | 502.683 | 639.898 |
| 3 | 1319.807 | 1271.594 | 1220.986 | 1313.319 | 493.023 | 643.587 |
| 4 | 1223.243 | 1235.304 | 1210.034 | 1322.000 | 467.047 | 649.404 |
| 5 | 1220.677 | 1254.707 | 1208.023 | 1336.684 | 467.840 | 662.720 |
| 6 | 1205.141 | 1216.614 | 1220.606 | 1350.379 | 423.494 | 572.441 |
| 7 | 1311.454 | 1196.320 | 1212.512 | 1346.763 | 449.343 | 613.100 |

The seven unprofiled same-build pairs used 750 ms settle. Direct indexing
won four pairs with an 11.473 ms median paired lead and a 0.99057 paired
median ratio. Several individual variations exceeded that lead. Launch
loads ranged from 21.77 to 26.34, and the guard sampled 761,217,024 bytes.

Both Brave cohorts used the same headless 1024×768 viewport at 1× and
148-response original-origin replay, manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
The browsers started fresh with private profiles and HTTP caches. OS
caches stayed in place. Timing ran through completed document PNG,
including CDP delivery for Brave. Brave reported Chromium
`158.0.8127.108` and executable SHA-256
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`.
All captures passed the exact per-engine pixel references, 25 ordered
posts, and five script hashes. Vox executed LibJS with JavaScriptCore
uninitialized. Every browser and guard exited zero.

Vox won all seven pairs with 750 ms settle and all seven without
added settle. Its paired median elapsed ratios were 0.90375 and
0.73980, or 9.63% and 26.02% less elapsed time. The paired median leads
were 129.773 and 159.806 ms. The gaps to 30% were 272.344 and 22.786 ms.
The slowest Vox divided by the fastest Brave was 0.93514 and 0.91642.
Launch loads ranged from 18.72 to 21.77 and 17.75 to 19.39 on the
18-CPU host. The guards each adopted eight Brave roots and sampled
1,204,600,832 and 1,205,878,784 bytes. A fresh signed-out live request
redirected to login with HTTP 403.

## December 8 shared CSS cascade entries

A separate headless baseline verified at `9fa93b7ff` measured 201.6–204.5
million exclusive main-thread instructions in style construction and
197.2–199.8 million in computed properties across four captures. One
trace spent 162 ms in the first full style pass over 1,523 elements. All
four captures matched the archived reference. The guard exited zero at
726,908,928 sampled bytes before the Mac restarted.

Commit `4ada7ee83` keeps cascade entry chunks in a batch-owned snapshot.
A matching element reads the same entries and keeps its own property heads
and presence bits. Overrides and rollbacks copy entries into the active
cascade's scratch storage before writing. The comparison control uses
`VOX_COPY_CACHED_CASCADE_ENTRIES=1` to copy the same snapshot immediately.

The cascade reuse and scratch suites passed in default GC, `-gc none`,
and `-prealloc -gc none` with arena poisoning. Cascade reuse passed with
eager copying in each GC mode. Quirks table color passed in default GC
and preallocation. The focused builds used `-cc clang -enable-globals
-memory-limit 10G`. Default and no-GC tests used V `7ffce10` with SHA-256
`ae7265e91dcd9852d35da41bdf08fe7f1eb95223bd87b472990bae8944a72b69`.
The prepared preallocation compiler SHA-256 was
`811cf724b09527741a6d374360940ca9184792e1e65b6b0431461e674513a6e0`.
The separate entry-storage differential suite emitted the same two
assertion failures before and after the change. Its vector reference
rolls back named entries across cascade origins and shadow contexts.
The current engine limits each layer rollback to its origin and scope.
A signed-out live request redirected to Reddit's login page with HTTP 403.

The shared build compiled and passed smoke in
`20261208-212120-748615e1`, which was superseded after another source
inventory change. Receipt `20261208-212310-30a403bd` verified
`4ada7ee83` with 33 parallel C `-prod` units and a dirty source inventory.
The staged executable SHA-256 was
`8ccd7ccce06d25df4d1bb38b92f4f0e1a7dd17401127e91738f69c83b367f2ed`.
The production compiler SHA-256 was
`abc4acfa7c3a614e8ba23669a2a5dcf8521f6194b0ede82c7304d885a028d905`.
The build and managed smoke guards exited zero at 11,463,163,904 and
42,582,016 sampled bytes. A separate fresh headless smoke exited zero.
The measurements pinned the staged executable, native libraries, and
worker under the same lease.

Three diagnostic pairs with zero added settle measured exclusive
main-thread style construction instructions and the first full style
pass. The instruction differences were mixed.

| Pair | Shared instructions | Eager copy instructions | Shared style pass (ms) | Eager copy style pass (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 203,737,580 | 204,360,645 | 101.436 | 105.003 |
| 2 | 203,533,239 | 202,708,641 | 94.466 | 103.935 |
| 3 | 203,456,338 | 204,232,883 | 105.212 | 105.653 |

| Pair | Shared Vox (ms) | Eager copy Vox (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1261.657 | 1245.024 | 1266.057 | 1434.178 | 506.452 | 699.968 |
| 2 | 1222.624 | 1248.498 | 1272.971 | 1435.996 | 503.530 | 714.255 |
| 3 | 1263.466 | 1225.161 | 1200.818 | 1323.405 | 510.924 | 739.389 |
| 4 | 1212.316 | 1254.370 | 1254.523 | 1321.249 | 477.565 | 683.778 |
| 5 | 1206.603 | 1219.365 | 1262.323 | 1364.256 | 486.715 | 695.800 |
| 6 | 1208.815 | 1212.198 | 1246.712 | 1363.849 | 453.180 | 579.973 |
| 7 | 1221.594 | 1209.206 | 1268.338 | 1500.374 | 408.344 | 577.957 |

In the unprofiled same-build cohort with 750 ms settle, sharing won
four of seven pairs with a 3.383 ms median paired lead. The paired
ratio was 0.99721. The diagnostic and same-build guards exited zero
at 772,112,384 and 742,260,736 sampled bytes. Launch loads ranged from
25.15 to 26.38 and 20.00 to 25.15 respectively on the 18-CPU host.
The small whole-load difference varied across the pairs.

Both browser cohorts used the 148-response manifest
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`,
headless processes, a 1× 1024×768 document viewport, and fresh browser
profiles and HTTP caches. The OS caches stayed in place following the
host restart. Timing ran from each launch through the completed document
PNG, including CDP delivery for Brave. Brave reported Chromium
`158.0.8127.108` and executable SHA-256
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`.
The existing pixel-reference hashes, 25 ordered posts, and five script
response hashes passed in every candidate capture and both Brave
cohorts. Vox executed LibJS with JavaScriptCore uninitialized. All
browser and guard exits were zero.

Vox won all seven pairs with the 750 ms settle and all seven without
added settle. The median paired ratios were 0.90737 and 0.70497,
respectively. Vox took 9.26% and 29.50% less elapsed time. The median
paired leads were 122.586 and 206.213 ms. The gaps to 30% were 274.435
and 3.551 ms. The slowest Vox divided by the fastest Brave was 0.96346
and 0.88402. The guards each adopted eight Brave roots, including
calibration, and peaked at 1,203,552,256 and 1,141,669,888 bytes.
Launch loads ranged from 18.66 to 21.95 and 21.95 to 25.64.

Another settled cohort ran while the committed build was in progress.
Its published receipt `20261208-211901-86ca962c` verified an earlier
head `f69348a2a` and carried the cascade change in its dirty inventory,
as shown by the new control string in the executable. It is an interim
comparison. The executable SHA-256 was
`5b0f6f40aa527f1dbe54dd7193c90378a2cad2c6ff36654bcfa0d6d9ebdaac3c`.

| Pair | Interim Vox (ms) | Interim Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1554.898 | 1760.811* |
| 2 | 1530.231 | 1712.015 |
| 3 | 1521.243 | 1791.234 |
| 4 | 1546.416 | 1726.640* |
| 5 | 1388.910 | 1444.278 |
| 6 | 1309.424 | 1456.185 |
| 7 | 1397.838 | 1502.502 |

Brave pairs one and four differed from its reference by 2,610 and 350
thumbnail pixels. The full cohort failed the pixel gate despite zero
browser exits. Its observed median paired ratio was 0.89562. The
guard exited 2 at 1,209,860,096 sampled bytes and adopted eight Brave
roots. Launch loads ranged from 27.52 to 30.45. The 30% settled target
remains open.

## December 8 parallel PNG encoding at the logical viewport size

The two archive fetch attempts each downloaded 147 of 148 responses.
They missed different images. Combining the complete responses in
discovery order restored the pinned manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
Every response matched its manifest body hash.

On receipt `20261208-202927-9fd13341` at `ee8262bff`, two instrumented
pairs toggled the initial background preload. The guard exited zero at
780,943,360 sampled bytes. Each run still performed
exactly one full CSS style pass and one smaller subsequent pass.
With default preloads the first pass visited 1,523 elements. With
preloads disabled it visited 1,524, and the background requests moved
to the regular post-layout path. All four screenshots passed and
contained the same 23 ImageIO IDAT chunks. The diagnostic control is
independent of the PNG encoder comparison.

Commit `c9a2f4cac` lets a logical-size opaque sRGB screenshot with
3 MiB to just under 4 MiB of unfiltered scanlines use the existing two-band parallel
deflate encoder. Its same-executable control sets
`VOX_RETAIN_SNAPSHOT_PNG_BAND_THRESHOLD=1`. Larger images retain the
original band count. The PNG path carries the same decoded RGBA,
color-space and density metadata.

`tools/native_snapshot_png_test.m` passed with Apple Clang 21.0.0 and `-O2`
under manual and automatic reference counting. The tests verify the
lower threshold, a two-band 1024×768 logical capture, the larger Retina
capture and 45 smaller format, profile and density cases. The two full
snapshot cases compare decoded rows, logical dimensions and color
spaces against the ImageIO output. Compile guards sampled 165,675,008 and 152,272,896 bytes, in that
order. Runtime guards sampled 171,327,488 and 163,659,776 bytes.
All four guards exited zero.

A separate test loaded one archived Old Reddit frame and measured nine
encodes per sample across seven alternating pairs after a warmup.
The candidate median was 9.257 ms per encode and the control median
was 16.784 ms. The median paired ratio was 0.54589, a 45.41% reduction
for encoding. Decoded RGBA SHA-256
`90dbf9031c6650b74ff500db81811c6b60c795fc1b1ed348b3ec46ed791c960d`
and the 1024×768, 72 DPI sRGB metadata matched exactly. The two-band PNG
was 376,584 bytes versus 375,767 bytes for ImageIO. Both guards exited
zero with 162,824,192 sampled bytes for compilation and 38,240,256
for the test.

### Settled baseline during the production rebuild

Both browsers launched headless with fresh processes, private profiles
and HTTP caches at 1024×768 and 1×. OS caches stayed in place. The endpoint
was the completed document PNG including CDP delivery in Brave. The
baseline ran while the managed build retried publication. Its parallel
C `-prod` executable SHA-256 was
`936e75c8d49d43cc1a82942dc77e38d895ff6edb69777dfc54acfcff6ce35d0b`.
Brave and its framework retained the identities recorded in the
small-stylesheet measurements below.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1902.409 | 3406.280 |
| 2 | 1889.618 | 2385.994 |
| 3 | 2001.804 | 2555.536 |
| 4 | 1934.922 | 2631.982 |
| 5 | 1955.743 | 2725.571 |
| 6 | 1903.849 | 2681.187 |
| 7 | 1774.038 | 2010.404 |

Vox won all seven pairs with the 750 ms settle, taking 26.48% less
time at the paired median. Its median lead was 697.059 ms and its
median shortfall against 30% was 92.535 ms. Vox still used the ImageIO
fallback in every run. Launch loads were 18.63–33.01. All pixel,
post, script and LibJS audits passed and all browser exits were zero.
The guard adopted eight Brave roots including calibration and exited
zero at 1,083,523,072 sampled bytes.

### Production validation status

Managed receipts `20261208-203600-a3a10333`,
`20261208-203814-cba8143c`, and `20261208-204045-9989c233`
compiled and passed headless smoke with the encoder change. Each was
superseded before publication when the shared source inventory changed.
The paired browser runs above used the last completed bundle available
at the time.

### Published production comparison

Receipt `20261208-204435-97483955` also passed smoke and was superseded.
Receipt `20261208-204726-fbff2473` then published the encoder change at
`dc6ffb790`. The executable SHA-256 was
`eabb7b2edfc662c53f24779ae1a49fd3704133e43cc089dbf75d54f4fe7c1df5`.
The build used 33 parallel C `-prod` units and compiler SHA-256
`811cf724b09527741a6d374360940ca9184792e1e65b6b0431461e674513a6e0`.
It recorded a dirty source inventory. The build and smoke guards exited
zero at 11,023,646,720 and 76,644,352 sampled bytes. Overlapping leases
pinned the same executable through the timed runs and the diagnostic.
The archive rebuilt to the same 148-response manifest and each cohort
verified its inputs throughout.

| Pair | Two bands, settled (ms) | ImageIO, settled (ms) | Two bands, ready (ms) | ImageIO, ready (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1760.880 | 1426.984 | 935.699 | 913.836 |
| 2 | 2077.568 | 1440.268 | 1098.918 | 1029.131 |
| 3 | 1719.033 | 1726.110 | 1127.436 | 1031.829 |
| 4 | 1879.638 | 2024.194 | 1083.263 | 884.645 |
| 5 | 1921.445 | 1809.986 | 880.420 | 826.200 |
| 6 | 2087.232 | 1989.254 | 851.364 | 936.316 |
| 7 | 2038.168 | 1859.125 | 1156.361 | 1136.453 |

All 28 Vox captures passed the exact pixel and content audits. The
candidate produced two IDAT chunks in every run and the control produced
23. Launch loads were 21.96–32.56 and 30.54–32.19. At the paired median,
candidate whole-load time was 111.459 ms higher with the 750 ms settle
and 54.220 ms higher with no added settle. Both guards exited zero,
sampling 741,244,928 and 749,699,072 bytes. Main-thread CPU use varied
by considerably more than the duration of encoding in several pairs.

Three additional diagnostic pairs enabled the native capture instruction
checkpoints with zero added settle. The wall durations below are measured
between log receipt for `capture_converted` and
`capture_document_encoded`. The counters cover Vox's process, including
its compression workers.

| Pair | Two bands (ms) | ImageIO (ms) | Two bands (instructions) | ImageIO (instructions) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 11.644 | 24.146 | 111,738,848 | 132,800,678 |
| 2 | 14.436 | 26.976 | 113,868,508 | 133,075,886 |
| 3 | 11.408 | 24.417 | 111,624,797 | 134,796,681 |

The encode interval dropped 12.540 ms at the paired median. The
median paired ratio was 0.48223, and process instructions also fell in
every pair. One-minute launch loads ranged from 23.37 to 28.09. Every diagnostic
capture passed and the guard exited zero at 708,739,072 sampled bytes.
The pre-encode log arrived 797.950 to 1,230.448 ms after launch in these
traces. The unprofiled cohorts showed no end-to-end gain under the
measured load.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1778.286 | 2434.232 | 868.948 | 1049.262 |
| 2 | 1819.844 | 2310.977* | 1017.999 | 1326.079 |
| 3 | 1800.839 | 1994.141 | 1011.720 | 1464.981* |
| 4 | 1689.980 | 2108.052 | 1033.565 | 1264.378 |
| 5 | 1678.367 | 2003.841 | 988.088 | 1184.619 |
| 6 | 1541.933 | 2574.181 | 772.672 | 916.921 |
| 7 | 1779.152 | 1947.572 | 700.959 | 1147.295* |

Both comparisons used headless processes, the existing 1024×768 viewport
at 1×, private profiles and HTTP caches, and the same per-browser pixel
references. Vox passed all 14 pixel checks and executed LibJS with
JavaScriptCore uninitialized. All ordered-post and five-script hashes
passed in both engines. Brave thumbnail differences affected 8,357
pixels in settled pair two, and 258 and 768 pixels in ready pairs three
and seven. All browser exits were zero. The guards adopted eight Brave
roots each, including calibration, and exited 2 with sampled peaks of
1,131,626,496 and 1,173,078,016 bytes. Launch loads were 27.19–31.51 and
24.50–26.94. Both cohorts failed the reference gate. The paired ratios
across all attempts were 0.80168 and 0.81745. The 30% settled target
remains open.

## December 8 HTML tokenizer work during Old Reddit startup

The original-origin replay rebuilt all 148 responses and matched manifest
SHA-256 `bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
The listing contained 1,545 parsed start tags, with 184,714 decoded
characters in `data-cachedhtml` attributes alone. The original source
included 5,200 occurrences of `&quot;`, 1,647 of `&lt;`, 1,646 of `&gt;`,
and 688 of `&amp;`.

Commit `63e0b884e` retains the final position of committed quoted-value
runs in closed-input tokenization. Streaming and insertion-point pauses
keep the original source history. Commit `cba088c3d` uses a narrowing
range in the existing sorted entity table, removing prefix string
allocations from named-reference matching. Controls set
`VOX_RETAIN_QUOTED_ATTRIBUTE_POSITIONS=1` and
`VOX_RETAIN_NAMED_CHARACTER_REFERENCE_PREFIX_LOOKUP=1`.

V `33f185e` ran `html/html_tokenizer_test.v` in default GC, `-gc none`
and `-prealloc -gc none` for the position change. Matching was checked
with `html/entities_index_test.v`,
`html/named_character_reference_storage_test.v` and the tokenizer suite
in default GC and preallocation. Both control policies and both new
paths passed their focused checks. The test builds used `-memory-limit
10G -enable-globals -cc clang`. The preallocation matcher test verified
that advancement, lookup and result retrieval did not increase arena
usage. The entity index test compared every ASCII continuation of every
known prefix against the fixed table. The relevant tests also checked
positions, character-reference backtracking, and streaming equivalence.

An initial four-capture diagnostic used the wrong audit configuration
key. All captures reached the listing, but the missing post selection
invalidated the run and its guard exited 1. With the named selector
configured, all four captures passed on the same executable. The guard
exited zero at 730,595,328 sampled bytes.

The starting managed receipt `20261208-201423-007ee15c` verified
`057bfe4b7` with 33 parallel C `-prod` units. Its executable SHA-256
was `432efa9b58d04bfcb5182e2d632a13a973e8d37b72651c096fa0396592bb9e55`.
Vox and Brave both ran headless in fresh processes with private profiles
and HTTP caches, at 1024×768 and scale 1, retaining OS caches. Launch to
completed PNG includes CDP delivery in Brave. All timings kept the
established per-browser pixel references, five original script responses,
25 ordered posts and LibJS execution with JavaScriptCore uninitialized.

| Pair | Starting Vox, settled (ms) | Brave, settled (ms) |
| ---: | ---: | ---: |
| 1 | 1397.791 | 1605.062 |
| 2 | 1402.131 | 1598.550 |
| 3 | 1321.500 | 1363.777 |
| 4 | 1336.489 | 1385.040 |
| 5 | 1224.215 | 1343.863 |
| 6 | 1251.387 | 1360.381 |
| 7 | 1210.945 | 1382.511 |

The starting build won all seven pairs with the 750 ms settle and took
8.90% less elapsed time by the paired median. Its median lead was
119.648 ms and the median shortfall to 30% was 283.511 ms.
The guard exited zero at 1,127,481,344 sampled bytes, with eight Brave
roots including calibration, at one-minute launch loads of 10.27–10.61.

Candidate receipt `20261208-202523-e43350a1` published the two changes at
`cba088c3d`, with executable SHA-256
`e9806e162c8e3c08ada6d4e77d077828fa803d818a32fdae089b66a699d7cc02`.
Both build receipts marked their input inventories dirty and used the same
compiler SHA-256
`811cf724b09527741a6d374360940ca9184792e1e65b6b0431461e674513a6e0`
and literal parallel C `-prod` with 33 units. The candidate build and
smoke guards exited zero at 7,551,959,040 and 93,306,880 sampled bytes.
Brave and its framework retained the identities recorded in the
small-stylesheet measurements below.

| Pair | New, settled (ms) | Control, settled (ms) | New, ready (ms) | Control, ready (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1266.594 | 1182.265 | 486.577 | 488.488 |
| 2 | 1176.465 | 1175.158 | 478.703 | 493.714 |
| 3 | 1165.887 | 1257.901 | 518.800 | 520.569 |
| 4 | 1315.471 | 1375.759 | 485.522 | 491.273 |
| 5 | 1214.696 | 1160.683 | 481.070 | 483.279 |
| 6 | 1199.733 | 1195.882 | 475.229 | 489.171 |
| 7 | 1221.236 | 1232.402 | 487.671 | 487.450 |

The same-build comparison used both retained paths in the control. The
candidate added 1.307 ms at the paired median with the settle and saved
2.209 ms without it. Both cohorts passed every audit. Their guards
exited zero, sampling 738,344,960 and 737,722,368 bytes. The one-minute
launch loads were 19.77–24.51 and 16.88–18.59. These results leave the
whole-load effect unresolved.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1230.631 | 1420.910 | 402.314 | 656.943 |
| 2 | 1337.956 | 1496.475 | 388.925 | 576.079 |
| 3 | 1315.376 | 1440.349 | 411.514 | 603.876 |
| 4 | 1322.121 | 1433.684 | 462.951 | 625.003 |
| 5 | 1311.903 | 1417.775 | 475.127 | 667.980 |
| 6 | 1316.388 | 1419.163 | 419.245 | 589.639 |
| 7 | 1328.706 | 1430.406 | 583.489 | 643.869* |

With the 750 ms settle, Vox won all seven pairs and used 7.78% less
elapsed time at the paired median (ratio 0.92218). The paired median
lead was 111.563 ms, and the shortfall to 30% was 318.542 ms. The
slowest Vox over the fastest Brave was 0.94370. The cohort passed all
audits. Its guard adopted eight Brave roots and exited zero at
1,165,737,984 sampled bytes. Launch loads were 14.09–16.17.

Brave pair seven (*) in the ready-only attempt differed from its reference
in 768 pixels confined to one thumbnail. The other 13 captures and all
content audits passed. The paired median ratio across all seven attempts
was 0.71102. The guard exited 2 at 1,169,276,928 sampled bytes and adopted
eight Brave roots. Launch loads were 13.15–14.02. All browser exits were
zero. The pixel mismatch invalidates the ready-only cohort.

A separate microbenchmark used the frozen listing HTML with SHA-256
`51b8180183856b6ccf17caf5c2b4d82532ae47e7d727849f75abbd024f62fb5e`.
It ran the tokenizer in the existing speculative scanner's text modes,
without resource loading or construction of the DOM. A single V C
`-prod -prealloc -gc none` binary ran seven rounds with alternating
orders. Each policy executed 30 timed scans per round after one warmup
scan. The byte-count and source-position checksum was 194,509,723
in every run. The guard exited zero at 110,444,544 sampled bytes.
Host launch loads were 13.11–13.42.

| Tokenizer settings | Median time for 30 scans (ms) | Median paired ratio to both retained paths |
| --- | ---: | ---: |
| Both changes | 134.827 | 0.54180 |
| Range matching only | 138.763 | 0.54588 |
| Compact positions only | 257.267 | 1.00001 |
| Both retained paths | 250.957 | 1.00000 |

Together the changes reduced tokenizer scan time by 45.82% at the paired
median, with almost all of the measured gain from range matching. A fresh
signed-out live HTTP request redirected to Reddit sign-in and returned
403. The browser measurements apply to the archive.

## December 8 skipping browser chrome in headless document captures

Commit `3ce3a3453` skips mounting UI2's toolbar, menus and status controls
for headless document-only screenshots. The same native content inset and
document viewport apply. Full-window screenshots, visible test windows and
captures explicitly opening DevTools use the normal chrome. The matched
control sets `VOX_RETAIN_HEADLESS_CAPTURE_CHROME=1`.

V `33f185e` built `capture/paint_readiness_test.v` with the staged font,
HTTP and UI2 modules using `-memory-limit 10G -enable-globals -cc clang`,
`vox_ui2` and `vox_sparse_ttf` in default GC. All three tests passed.
The build and runtime guards exited zero at 4,395,843,584 and 32,768
sampled bytes.

Receipt `20261208-200952-9fcc7d66` published the change in a 33-unit
parallel C `-prod` build verified at `a6543fdad`, with executable SHA-256
`b934cce1b171574630161251236650b6f93bc8a4ddf10eafe6b43f361047e9db`.
The source inventory was marked dirty and includes separate DOM bindings.
The compiler SHA-256 remained
`811cf724b09527741a6d374360940ca9184792e1e65b6b0431461e674513a6e0`.
Build and smoke guards passed at 11,468,701,696 and 76,464,128 sampled bytes.

The two matched diagnostic pairs ran on that executable. Native-window
initialization used 3,976,393 and 3,985,337 main-thread instructions
with chrome omitted, compared with 106,861,452 and 106,314,429 in the
controls. Thread CPU times were 0.847 and 0.890 ms versus 19.338 and
21.060 ms. The frame chrome scope used at most 210,056 instructions in
both candidate launches versus 28,570,094 and 25,174,408 in the controls.
All four captures passed at one-minute launch loads of 14.65–15.15.
The guard exited zero at 765,673,472 sampled bytes.

The unprofiled cohorts used the same original-origin archive, fresh
processes, caches and profiles, 1024×768 viewport at 1×, and exact
per-browser RGBA and document checks. Both browsers ran headless. OS caches
stayed in place. Timing includes startup and complete PNG output,
including CDP delivery in Brave. Each cohort alternated browser order.

| Pair | Chrome omitted, settled (ms) | Chrome retained, settled (ms) | Chrome omitted, ready (ms) | Chrome retained, ready (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1332.093 | 1314.817 | 387.147 | 433.410 |
| 2 | 1265.376 | 1232.470 | 416.261 | 452.175 |
| 3 | 1246.894 | 1820.747 | 404.680 | 464.045 |
| 4 | 1254.383 | 1431.144 | 390.885 | 412.647 |
| 5 | 1316.081 | 1369.831 | 440.729 | 423.667 |
| 6 | 1255.511 | 1293.693 | 406.037 | 416.822 |
| 7 | 1266.555 | 1308.817 | 392.637 | 422.016 |

Omitting chrome won five of seven pairs with the 750 ms settle and six
of seven without an added settle. The paired median savings were
42.263 and 29.378 ms. Launch loads were 12.27–14.44 and 10.72–12.27.
All captures and guard runs exited zero. The 3 GiB guards sampled
752,795,648 and 742,719,488 bytes respectively.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1329.365 | 1411.497 | 430.665 | 659.765 |
| 2 | 1195.279 | 1375.833 | 426.040 | 646.631 |
| 3 | 1170.904 | 1414.419 | 464.323 | 670.989 |
| 4 | 1267.778 | 1449.567 | 420.980 | 607.689 |
| 5 | 1180.358 | 1313.616 | 520.634 | 675.555 |
| 6 | 1186.680 | 1342.953 | 509.180 | 685.167 |
| 7 | 1186.056 | 1342.215 | 530.662 | 781.750 |

Vox won all seven settled pairs and took 11.64% less time by the paired
median (ratio 0.88363). Its median lead was 156.274 ms and the median
shortfall against the 30% target was 246.612 ms. The slowest Vox divided
by the fastest Brave was 1.01199. With no added settle, Vox also won all
seven pairs and took 30.80% less time (ratio 0.69200). Its median lead
was 206.666 ms. It cleared 30% at the paired median by 5.370 ms and the
slowest Vox divided by the fastest Brave was 0.87325.

Every cross-browser capture passed its existing reference, the 25-post
audit and the five original script hashes. Vox ran LibJS with
JavaScriptCore uninitialized. Browser and guard exits were zero. Each
guard adopted eight Brave roots including calibration. Sampled peaks were
1,103,331,328 bytes settled and 1,074,200,576 bytes ready-only, at
one-minute launch loads of 9.72–10.90 and 8.66–9.41. The 30% result
applies to the archived listing captured without the added settle.

On the same build, a local focused-input fixture produced identical
640×480 document pixels in both chrome modes and preserved its expected
background and focus colors. The full-window capture produced 640×592.
The macOS observer sampled 26, 59 and 61 times across those launches
and found zero visible Vox windows and zero foreground activations.
All browser, observer and guard exits were zero, and the guard sampled
120,815,616 bytes.

## December 8 small stylesheet staging

The headless replay restored all 148 responses with the established
manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
Vox and Brave ran fresh processes with private profiles and HTTP caches,
a 1024×768 viewport at 1×, and retained OS caches. The endpoints ran from
launch through the completed document PNG, including CDP delivery in
Brave. Every capture checked the existing exact per-browser RGBA
references, 25 ordered posts and five original script responses. Vox
executed LibJS while JavaScriptCore stayed uninitialized.

The starting production receipt `20261208-194141-85439f0b` used 33
parallel C `-prod` units at `afd96ca26`, with executable SHA-256
`020bc768e16f529f48b42a37724c6d1919949dddb764eeb17ffc8bdaf8011afb`.
The receipt marks the source inventory dirty. Brave reported Chromium
`158.0.8127.108`, with executable and framework SHA-256
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`
and `356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1295.773 | 1358.548 | 558.798 | 661.749 |
| 2 | 1219.496 | 1297.274 | 482.437 | 651.319 |
| 3 | 1204.074 | 1327.236 | 1014.391 | 652.271 |
| 4 | 1230.066 | 1327.742 | 813.780 | 791.270 |
| 5 | 1297.195 | 1275.184 | 655.474 | 779.982 |
| 6 | 1243.195 | 1303.885 | 621.655 | 713.622 |
| 7 | 1341.642 | 1493.468 | 542.412 | 659.614 |

Vox took 6.00% less time by the paired median with the 750 ms settle
and 15.56% less in the ready-only cohort. It won six and five pairs,
respectively. The median shortfalls against 30% were 311.405 ms and
109.486 ms. The slowest Vox divided by the fastest Brave was 1.05212
and 1.55744. Both cohorts passed all audits and all browser and guard
exits were zero. The guards adopted eight Brave roots each, including
calibration, and sampled 1,121,665,024 and 1,127,251,968 bytes. Launch
loads were 6.23–6.77 and 6.12–7.53.

Four additional instrumented Vox launches each adopted the 306,287-byte
main stylesheet and four worker-prepared small sheets. The small
stylesheets adopted varied between runs. Main-thread CSS parsing
recorded 78,808,206 to 82,041,720 instructions and 12.744 to 14.884 ms
of CPU before the first native layer submission. All four captures
passed and the guard exited zero at 725,794,816 sampled bytes. This
diagnostic measured phase cost and excluded its launch times from the
timed cohorts.

Commit `f3fc18aac` admits up to eight small worker-prepared stylesheets
within the previous worst-case 16 MiB staging budget. It charges detached
arena capacity and returns the charge when a document claims the entry.
A large stylesheet still has its separate slot. The four-slot control
sets `VOX_RETAIN_FOUR_PRELOADED_STYLESHEET_SLOTS=1`.

V `33f185e` compiled the focused `css/preloaded_stylesheet_syntax_test.v`
suite with `-memory-limit 10G -enable-globals -cc clang`, using default
GC, `-gc none`, and `-prealloc -gc none`. Each test executable exited
zero under a 3 GiB guard in both slot policies. The native preallocation
tests cover the byte limit, oldest-entry eviction, capacity returned
on claim, and concurrent producers. One initial test fixture allocated
more than the per-sheet limit and exited 1. The corrected fixture bounds
each individual lease and exceeds the aggregate limit across leases.
Compile guards exited zero at 1,974,747,136, 1,936,130,048 and
2,095,038,464 sampled bytes in the order above.

Production receipt `20261208-195753-49d9bed7` passed compilation and smoke.
A newer source inventory superseded it before publication.

Receipt `20261208-195929-f2453389` published the candidate in a 33-unit
parallel C `-prod` build verified at `9a8f720ec`. The executable SHA-256
was `522504809b1c0990377fe35170f9a70a86d243a28f530b6b0cc383bd5427c2a4`
and compiler SHA-256 was
`811cf724b09527741a6d374360940ca9184792e1e65b6b0431461e674513a6e0`.
The receipt marks the source inventory dirty and includes a separate
LibJS change. Build and smoke guards exited zero and sampled
11,517,689,856 and 34,406,400 bytes.

In two matched pairs on that executable, the expanded staging cache
adopted all five eligible small sheets in both runs. The four-slot
policy adopted four small sheets each time. All four runs adopted the
306,287-byte main sheet and passed every content and pixel check.
Main-thread CSS parsing used 77,336,605 and 77,937,175 instructions with
expanded staging, compared with 81,969,353 and 79,553,732. Thread CPU
times were 15.320 and 14.383 ms versus 12.752 and 14.370 ms. Each run
made 19 parsing calls before the first native layer submission. The
diagnostic guard exited zero at 749,731,840 sampled bytes. Its timings
were excluded from the unprofiled cohorts.

Each unprofiled same-build cohort used seven alternating pairs without
an added settle. The second cohort reversed the starting order.

| Pair | Expanded (ms) | Four slots (ms) | Expanded, reverse (ms) | Four slots, reverse (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 709.796 | 744.960 | 871.783 | 1032.430 |
| 2 | 736.865 | 720.394 | 746.055 | 942.681 |
| 3 | 717.095 | 734.698 | 718.822 | 1006.101 |
| 4 | 700.567 | 707.551 | 689.590 | 941.748 |
| 5 | 723.473 | 701.639 | 882.752 | 899.302 |
| 6 | 679.786 | 671.689 | 837.762 | 821.750 |
| 7 | 654.234 | 670.308 | 813.836 | 739.770 |

Expanded staging won four and five pairs, with respective median
paired savings of 6.984 and 160.646 ms. The pooled median paired saving
was 16.312 ms. Launch loads were 11.08–11.66 and 12.65–13.72 on the
18-CPU host. All captures passed and the guards exited zero at
735,920,128 and 725,647,360 sampled bytes. The variation leaves the
size of the whole-load gain unresolved.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1645.449 | 1767.532 | 794.576 | 1146.842 |
| 2 | 1861.806 | 1537.147 | 788.681 | 1262.816 |
| 3 | 1696.997 | 2133.009 | 1134.747 | 1362.593* |
| 4 | 1953.852 | 1871.907 | 1196.624 | 974.554 |
| 5 | 1800.331 | 2046.745 | 747.212 | 898.826 |
| 6 | 1613.855 | 1771.742 | 809.452 | 949.498 |
| 7 | 2145.833 | 1868.182 | 1026.967 | 1261.218 |

In the settled headless comparison Vox won four of seven pairs and
took 6.91% less time at the paired median (ratio 0.93093). The paired
median lead was 122.082 ms and the paired median shortfall against 30%
was 408.177 ms. The slowest Vox divided by the fastest Brave was 1.39598.
All 14 captures passed. The guard adopted eight Brave roots including
calibration and exited zero at 1,090,600,960 sampled bytes. Launch loads
were 13.48–16.84, higher than in the starting comparison.

In the separate ready-only attempt, Brave pair three (*) differed from
its reference in 2,610 pixels in one thumbnail. All other checks passed
and all browser exits were zero. The descriptive median paired ratio
across all seven attempts was 0.83132. The failed pixel audit invalidates
that cohort. Its guard adopted eight Brave roots including calibration
and exited 2 at 1,085,128,704 sampled bytes. Launch loads were
15.86–18.11. The same archive, profiles, engine and headless capture
modes were in use throughout.

## December 8 headless production captures

Commit `5ee733170` keeps screenshot hosts off the macOS desktop and
makes both browsers headless by default in the load comparison tool.
The native window-policy test and 14 Python harness tests passed. The
managed 33-unit parallel C `-prod` receipt `20261208-190638-0ad6ce68`
verified the commit and executable SHA-256
`2c4f028a08f39736edccd1bd03a53b69e588cdeddc2a7c202494fa7c38c27402`.
The receipt marks the source inventory dirty. Build and smoke guards
exited zero at 11,397,513,216 and 90,357,760 sampled bytes.

An observer checked the foreground process and the WindowServer's
on-screen list during a headless Brave calibration, a full paired Old
Reddit replay and a local screenshot through `capture_screenshot.sh`.
It sampled each of the five launches, found neither a visible window
nor foreground activation and exited zero each time. The original
1024×768 per-browser RGBA references matched in the paired replay.
Vox reached all 25 posts and verified LibJS execution with JavaScriptCore
uninitialized. The local screenshot was 800×600 and matched both
fixture color samples. A launch that supplied `--headless=screenshot`
without an output path exited 2 before native startup. The calibration,
pair and wrapper guards exited zero at 482,344,960, 777,388,032 and
92,487,680 sampled bytes respectively.

Two attempts to reuse the older windowed benchmark harness reached
712 CSS pixels of document height in headless Brave because of its
extra startup flag. Both guards exited 1. Their Vox captures passed
the audits and neither attempt contributes to the timing comparison.
The corrected harness launched Brave directly with its default headless
flags and calibrated a viewport of 1024×768 at 1×. Both cohorts used the
original 148-response replay, fresh processes and private profiles and
HTTP caches. OS caches stayed in place. The endpoint remained the
completed document PNG, including CDP delivery in Brave.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1182.882 | 1341.844 | 538.399 | 657.171 |
| 2 | 1223.790 | 1259.654 | 538.218 | 703.410 |
| 3 | 1197.419 | 1336.613 | 621.997 | 721.743 |
| 4 | 1280.015 | 1345.114 | 593.033 | 661.927 |
| 5 | 1324.373 | 1368.271 | 561.930 | 640.304 |
| 6 | 1397.184 | 1392.648 | 552.135 | 634.270 |
| 7 | 1356.327 | 1445.881 | 477.861 | 627.952 |

With the 750 ms settle, Vox won six pairs and took 4.84% less elapsed
time by the paired median (ratio 0.95160). The paired median lead was
65.099 ms and the shortfall against 30% was 342.032 ms. In the separate
ready-only cohort, Vox won seven pairs and took 13.82% less elapsed time
(ratio 0.86180). The paired median lead was 99.746 ms and the shortfall
was 108.145 ms. All 28 captures matched their existing per-browser
RGBA references, 25 ordered posts, and five script response hashes.
Both guards adopted eight Brave roots including calibration and sampled
1,112,489,984 and 1,177,698,304 bytes. All browser and guard exits
were zero at one-minute launch loads of 4.48–5.43 and 5.79–6.61.
These headless comparisons include a different browser startup and
rendering setup from the earlier desktop-window measurements.

## December 8 layout readiness after document installation

Four captures on the previously published `6e8231e9b` build completed all
24 preview thumbnail transfers before the shell applied their buffered
responses. The last transfer ended 124–251 ms before that processing.
Each capture laid out the document before `DOMContentLoaded` and ran
another layout on the site's first `offsetWidth` query. The first layout
took 59.920–67.178 ms of wall time and the query layout took
17.496–23.106 ms. One-minute launch loads were 58.66–58.96 on 18 CPUs.
The instrumented PNG times were 1914.906/1807.219 and 1806.154/1792.780 ms
in two equal-policy pairs. All captures passed and the 3 GiB guard
exited zero at 754,302,976 sampled bytes.

A separate probe selected ordinary Core Foundation timers with
`VOX_RETAIN_CF_ZERO_TIMERS=1`. All four captures still laid out before the
listener and again at `offsetWidth`. The query took 23.047 and 19.802 ms
with Core Foundation timers versus 18.146 and 17.468 ms with the default
timer dispatch. The instrumented pair times were 1806.143/1779.908 and
1883.837/1732.810 ms. The guard exited zero at 752,615,424 sampled bytes
and launch loads were 45.01–46.85.

Commit `1479616ed` starts the Old Reddit readiness budget on the next
native frame, after the installation frame has released its cooperative
timer deferral. The budget remains 16 ms. The ordinary parser-blocking
and font waits keep their existing timing, and scripts can still force
geometry during the readiness window. The focused regression covers
installation exceeding 16 ms, readiness arriving between frames,
synchronous geometry, and budget expiry. The preallocation frame
suite passed in both modes with V `33f185e`, `-memory-limit 10G`,
`-enable-globals` and `-cc clang`. The control sets
`VOX_RETAIN_INITIAL_READINESS_DEADLINE=1`. The build and runtime guards
all exited zero, with sampled peaks of 6,756,483,072 bytes for the compile
and 112,803,840 and 113,655,808 for the suites.

Production receipt `20261208-183537-f4885096` verified the 33-unit
parallel C `-prod` build at `1479616ed`. The executable SHA-256 was
`dcf1fd98bbd2c3db21d61bb12d29dff214c97f05df96d60605ebd3ab49d9d4b8`.
The receipt marks the source inventory dirty. The compiler SHA-256 was
`811cf724b09527741a6d374360940ca9184792e1e65b6b0431461e674513a6e0`.
The build and smoke guards exited zero at 11,432,640,512 and 70,565,888
sampled bytes.

The next-frame wait started in both candidate diagnostics. The site's
first `offsetWidth` forced the first layout in all four captures,
taking 47.903 and 39.825 ms with the new deadline and 39.844 and
42.800 ms with the old one. The instrumented PNG times were
1550.261/1398.136 and 1313.941/1341.418 ms at launch loads of
13.84–14.09. All audits passed and the guard exited zero at
749,764,608 sampled bytes.

| Pair | Later deadline (ms) | Control (ms) | Later deadline, reverse (ms) | Control, reverse (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1338.691 | 1333.441 | 1237.180 | 1262.681 | 1189.718 | 1419.219 |
| 2 | 1565.823 | 1595.704 | 1343.227 | 1255.271 | 1215.801 | 1355.902 |
| 3 | 1557.865 | 1565.062 | 1343.967 | 1319.687 | 1167.802 | 1370.226 |
| 4 | 1550.399 | 1545.205 | 1169.313 | 1242.642 | 1281.451 | 1432.616 |
| 5 | 1550.894 | 1550.792 | 1281.132 | 1253.812 | 1275.687 | 1480.754 |
| 6 | 1562.161 | 1561.740 | 1221.816 | 1210.975 | 1387.371 | 1554.074 |
| 7 | 1521.016 | 1608.745 | 1234.173 | 1192.845 | 1344.879 | 1632.564 |

The two same-executable cohorts used the earlier deadline as the
control. The change added 0.102 and 24.280 ms at the paired medians and
won three and two pairs. The guards exited zero at 731,643,904 and
754,450,432 sampled bytes. Launch loads were 6.17–9.30 and 8.87–10.08.
Commit `2bd78f04f` restores the earlier deadline. The restored source
passed the focused preallocation frame suite with zero compile and
runtime guard exits at 5,914,624,000 and 57,360,384 sampled bytes.

With the established 750 ms settle, the candidate build won all seven
Brave pairs. Its paired median ratio was 0.86151, or 13.85% less time.
The median paired lead was 202.423 ms, with a 239.159 ms median
shortfall against 30%. The slowest Vox divided by the fastest Brave was
1.02321. All 14 captures passed the exact pixels, content, script and
runtime checks. All browser and guard exits were zero. The guard adopted
seven Brave roots and sampled 1,124,302,848 bytes at launch loads of
5.66–5.93.

A separate attempt on production receipt `20261208-184119-557f50e0`
captured as soon as the document was ready, starting with Brave.
The later deadline was still active. This receipt verified
`a15dd873a` and executable SHA-256
`93f44aa4e9a764adcb66caa14ab457d32b65904c03b3f05bda2440a1aaf47763`.

| Pair | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: |
| 1 | 722.217 | 857.756 |
| 2 | 616.264 | 727.641 |
| 3 | 477.243 | 673.423 |
| 4 | 453.235 | 774.868* |
| 5 | 545.655 | 728.458* |
| 6 | 480.505 | 845.481 |
| 7 | 627.494 | 878.014 |

Brave pairs four and five (*) differed in 361,722 and 2,610 RGBA
pixels. Pair four's differences spanned the viewport. All browser
exits were zero, the guard exited 2 and the cohort failed the reference
audit. Across all attempts the descriptive paired median ratio was
0.71467. The guard adopted seven Brave roots, sampled 1,187,872,768
bytes and recorded launch loads of 9.83–10.16.

On the same build, four separate captures with only timing, resource and
readiness diagnostics adopted all 2,799 staged selectors from the
306,287-byte main stylesheet. First document installation took
149–154 ms, including 84–87 ms in document parsing and 63–65 ms in
initial rendering preparation. The readiness gate then passed
228–250 ms after the first installation frame reported pending
backgrounds. This interval includes resource completion, JavaScript,
layout and paint. The guard exited zero at 705,691,648 sampled bytes.
The instrumented later-deadline/control pairs were 715.467/705.235
and 681.414/712.521 ms. All four captures passed the audits.

### Brave comparison after restoring the deadline

Managed receipt `20261208-184524-123d238c` verified head `7cc125d38`,
which includes the restored deadline. It used the same compiler and
33-unit parallel C `-prod` mode. Its executable SHA-256 was
`3501e2c02864d0effe4057dae5f1e8ef2a8be206e9adcfc930b1b999f64d8e8c`.
The receipt marks the source inventory dirty. Build and smoke guards
exited zero at 11,390,550,016 and 89,849,856 sampled bytes.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1454.937 | 1486.284 | 467.571 | 744.530 |
| 2 | 1257.477 | 1409.155 | 424.759 | 674.184 |
| 3 | 1246.021 | 1470.745 | 486.270 | 741.561 |
| 4 | 1236.171 | 1445.444 | 477.555 | 747.404 |
| 5 | 1217.389 | 1465.210 | 628.422 | 850.810 |
| 6 | 1219.519 | 1518.048 | 609.123 | 861.727 |
| 7 | 1195.425 | 1457.166 | 444.386 | 847.731 |

The established 750 ms settle cohort started with Brave. Vox won all
seven pairs with a paired median elapsed ratio of 0.84720, or 15.28%
less time. The paired median lead was 224.724 ms. That leaves a
216.500 ms shortfall against 30% at the paired median. The slowest
Vox divided by the fastest Brave was 1.03249.

The ready-only cohort also started with Brave. Vox won all seven pairs
with a paired median ratio of 0.63895, or 36.10% less elapsed time. The
paired median lead was 255.291 ms. It was 45.628 ms inside the 30% target
on this endpoint. The slowest Vox divided by the fastest Brave was
0.93212. The ready-only result measures a launch through completed
document PNG without an added settling delay.

Every capture in both cohorts passed its own browser's established exact
RGBA reference, the 25 ordered post IDs, and the five original author-script
hashes. Vox executed LibJS with JavaScriptCore uninitialized. Both cohorts
used the same 148-response original-origin archive, 1024×768 viewport
at 1×, fresh processes, private profiles and HTTP caches and retained OS
caches. The guards adopted seven Brave roots each. They sampled
1,100,398,592 and 1,183,350,784 bytes at one-minute launch loads of
11.73–14.46 and 10.69–11.73. All browser and guard exits were zero.

In a separate diagnostic on `a15dd873a`, four captures attempted to
sample native stacks at 1 ms intervals. Two captures provided call
graphs, which showed time in ordinary LibJS calls, bytecode dispatch,
layout and arena-root marking. The other two returned empty call
graphs. All four browser and sampler exits were zero, the captures
passed their audits and the guard sampled 824,426,496 bytes. The
sampling results do not contribute to the elapsed cohorts.

### Production recheck of CSS function indexing

Published receipt `20261208-182002-5fe9986a` verified head `e643b651a`
with CSS function indexing and singleton LibJS scope references. Its
33-unit parallel C `-prod` executable SHA-256 was
`4469f9b0140508fb8926a99932cbeb2425c1e12424d1ccd423bfb97552364b68`.
The staged compiler SHA-256 was
`04636e40b3d05585540bc3ed7fb7f31e167018fa5746c0b4f76b37973df6c69f`.
Build and smoke guards exited zero, sampling 11,396,677,632 and 54,738,944
bytes.

In two diagnostic pairs the first stylesheet cache build used
110,395,234 and 110,416,888 main-thread instructions with the combined
traversal, versus 109,408,719 and 109,967,184 with the separate walk.
Thread CPU durations were 13.112/12.856 and 13.041/13.849 ms.
Instrumented launch-to-PNG times were 2076.652/2348.310 and
1959.349/2182.120 ms. All four captures passed and the timing guard
exited zero at 751,714,304 sampled bytes.

| Pair | Combined (ms) | Separate (ms) | Combined, reverse (ms) | Separate, reverse (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1766.810 | 1683.044 | 1702.186 | 2132.053 |
| 2 | 2054.960 | 2059.894 | 1608.905 | 1747.426 |
| 3 | 1736.066 | 1768.384 | 1943.773 | 1666.120 |
| 4 | 1897.465 | 1950.733 | 1893.131 | 2005.393 |
| 5 | 1855.682 | 1896.326 | 1969.507 | 1911.350 |
| 6 | 1847.894 | 2182.540 | 1855.430 | 1629.086 |
| 7 | 1685.759 | 1795.381 | 1611.043 | 1611.452 |

The combined traversal won six and four pairs, with paired median savings
of 40.644 and 0.408 ms. Launch loads were 34.40–47.64 and 50.02–55.21.
The two guards exited zero at 749,289,472 and 732,233,728 sampled bytes.
The same-executable control was `VOX_RETAIN_CSS_FUNCTION_RULE_WALKS=1`.
The diagnostic scope and the difference across launch orders leave the
effect on cold page load unresolved.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1920.120 | 2243.482 | 1310.143 | 1364.083* |
| 2 | 2055.395 | 2066.387 | 1401.067 | 1454.713 |
| 3 | 1943.688 | 2173.271 | 1110.115 | 1381.142 |
| 4 | 1916.158 | 2110.115 | 936.873 | 1495.147 |
| 5 | 2081.687 | 2036.337 | 1414.584 | 1776.158 |
| 6 | 1825.085 | 2152.590 | 982.392 | 1282.435 |
| 7 | 1907.555 | 2325.053 | 1200.470 | 1352.038 |

The established 750 ms comparison passed every audit. Vox won six of seven
pairs and used 10.56% less elapsed time at the paired median (ratio 0.89436).
Its median lead was 229.583 ms, with a 422.398 ms shortfall against 30%.
The slowest Vox divided by the fastest Brave was 1.02227. The ready-only
cohort had an observed ratio of 0.80377 and failed the exact reference
because Brave pair one (*) differed in 375,507 RGBA pixels across the
viewport. All browser exits were zero. The guards adopted all seven
Brave roots in each cohort, returned 0 and 2, and sampled 870,924,288
and 1,159,430,144 bytes. Launch loads were 47.99–65.21 and 56.35–62.11.

Both comparisons used fresh processes, private profiles and HTTP caches,
retained OS caches, and the 148-response replay at its original URL.
The manifest SHA-256 was
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
The interval ran from launch to completed 1024×768 document PNG at 1×,
including CDP delivery for Brave. The five original script hashes and 25
ordered posts were checked and Vox executed LibJS with JavaScriptCore
uninitialized. Brave reported Chromium `158.0.8127.108` and matched the
app and framework hashes in the preceding comparison. The signed-out live
URL still redirected to sign-in and returned HTTP 403.

## December 8 CSS positioning fallback scope

Commit `7b6fed4be` resolves the declaring tree scope only when the cascade
supplies a `position-try-fallbacks` declaration. Lookup can still resolve
the subject's scope if no declaring scope was stored. The existing tests
cover a call from within a shadow root and a declaration on an outer
`::part` rule. The focused scope suite passed with V `33f185e`,
`-memory-limit 10G`, `-enable-globals`, and `-cc clang` in default GC,
`-gc none` and `-prealloc -gc none`, with either scope policy. All nine
compile and runtime guards exited zero. Compiler RSS peaks were
1,941,127,168, 1,927,512,064 and 2,076,459,008 sampled bytes.

Two managed attempts exited 1 on conflicting macOS declarations of
`_NSGetExecutablePath`. Commit `ebf508717` corrected the shared declaration.
Receipt `20261208-185442-c8b22ba2` then published the 33-unit parallel C
`-prod` executable at that head with SHA-256
`59d89efb8abea87fa57480099db841d6158379b5c323990635d41457e3718a91`.
The compiler SHA-256 was
`811cf724b09527741a6d374360940ca9184792e1e65b6b0431461e674513a6e0`.
The receipt marks the source inventory dirty. Build and smoke guards
exited zero at 11,420,418,048 and 88,834,048 sampled bytes.

The archived HTML and ten stylesheets contain no `position-try`
declarations. Both diagnostic pairs recorded 1,571 computed-style
scopes before first native layer submission on the published binary.
With the deferred scope lookup, the pairs spent 197,155,584 and
197,105,287 retired thread instructions in these scopes, compared with
197,588,680 and 197,731,470 with the eager lookup. Thread CPU durations
were 23.281/30.407 and 23.418/23.904 ms. The instrumented PNG times were
1533.162/1636.903 and 1500.573/1561.675 ms. The four captures passed and
the guard exited zero at 761,528,320 sampled bytes. Launch loads were
11.20–11.26.

| Pair | Deferred (ms) | Eager (ms) | Deferred, repeat (ms) | Eager, repeat (ms) | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1608.833 | 1494.462 | 1484.825 | 1366.550 | 1513.720 | 1856.032 | 898.312 | 1314.130 |
| 2 | 1413.831 | 1538.178 | 1337.590 | 1231.331 | 1492.724 | 1760.280 | 1032.823 | 1159.080 |
| 3 | 1438.769 | 1496.451 | 1366.758 | 1341.158 | 1526.663 | 1760.530 | 877.219 | 1194.060 |
| 4 | 1526.463 | 1506.201 | 1327.995 | 1331.746 | 1418.416 | 1693.832 | 1073.563 | 1275.964 |
| 5 | 1704.259 | 1491.818 | 1342.134 | 1404.952 | 1439.237 | 1631.828 | 899.105 | 1329.850 |
| 6 | 1493.934 | 1471.385 | 1332.872 | 1356.347 | 1345.921 | 1593.300 | 1020.905 | 1259.928 |
| 7 | 1488.647 | 1497.042 | 1272.860 | 1301.774 | 1410.467 | 2175.814 | 733.544 | 994.778 |

The matched control sets `VOX_RETAIN_EAGER_POSITION_TRY_REFERENCE_SCOPE=1`.
The first same-build cohort started with the eager lookup and added
20.261 ms at the paired median. The repeat began with the deferred
lookup and won four pairs with a 3.751 ms paired median saving.
The first cohort won three pairs. Launch loads were 10.49–12.61 and
11.67–13.01. The guards exited zero and sampled 732,397,568 and
729,989,120 bytes. Both cohorts used the published executable.
The timing cohorts provide no repeatable whole-load improvement.

Vox won all seven settled Brave pairs with a paired median ratio of 0.84474, or 15.53% less elapsed time. The median
paired lead was 267.556 ms and the median shortfall against 30% was
232.733 ms. The slowest Vox divided by the fastest Brave was 0.95818.
The guard adopted seven Brave roots and sampled 1,112,915,968 bytes.
One-minute launch loads were 12.09–12.72.

Vox won all seven ready-only pairs on this build with a paired median ratio of 0.73739, or 26.26% less elapsed time. The median
lead was 261.234 ms. The slowest Vox divided by the fastest Brave was
1.07920. The guard adopted seven Brave roots and sampled 1,096,335,360
bytes at launch loads of 12.41–14.20. All browsers and guards exited
zero. Every capture passed its original exact per-browser RGBA reference,
25 ordered posts, five author-script hashes and the LibJS runtime audit.

### Last desktop-window checks

The shared build at `f56726bbe` also includes packed LibJS shape
descriptor attributes. Its executable SHA-256 was
`348d68d64327255fa4b367f955d06ac708081a93716ffad79702a4316dbc4e4e`.
All seven ready-only pairs passed all audits and exited zero, with
Vox winning six. Paired median elapsed time was 24.31% lower (ratio
0.75694). The guard adopted all seven Brave roots and sampled
1,188,904,960 bytes at launch loads of 11.50–12.04.

| Pair | Ready Vox (ms) | Ready Brave (ms) | Settled Vox (ms) | Settled Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 788.453 | 956.386 | 1430.861 | 1645.312 |
| 2 | 1116.968 | 965.419 | 1370.538 | 1618.051 |
| 3 | 684.060 | 934.512 | 1367.817 | 1741.496 |
| 4 | 625.144 | 1132.444 | 1346.011 | 1608.985 |
| 5 | 690.511 | 972.181 | 1475.611 | 1695.215 |
| 6 | 857.624 | 1052.024 | — | — |
| 7 | 793.115 | 1047.797 | — | — |

The settled cohort stopped after five complete audited pairs when the
desktop windows interrupted work. It supplies no acceptance result.

## December 8 CSS function indexing

Commit `70734e9f0` collects CSS function definitions in the same effective
rule traversal as selectors and keyframes when building a complete stylesheet
cache. Sheets with shared selector indexes still contribute each function
definition in cascade order. The duplicate-sheet tests passed with V
`4c38c11` in default GC, `-gc none`, and preallocation. The default and
preallocation checks also passed with `VOX_RETAIN_CSS_FUNCTION_RULE_WALKS=1`.
The custom function scope and rule-cache extension suites passed in default
GC. Each compile used `-enable-globals`, `-memory-limit 10G`, and
`-cc clang`. All final compiler and test guards exited zero.

The standalone benchmark parsed the ten stylesheets linked by the archived
HTML, then measured thread CPU while it built the index on a fresh process
and eleven more times after invalidating it. It verified each stylesheet URL
and pinned the executable and input hashes for both arms. The ordered
354,683 input bytes had aggregate SHA-256
`0c039fffe6a600fe28418beafa4bf4e676441d61c9f3f5788aeda61cead2a459`.
The preallocation executable SHA-256 was
`14d383c0b44becf9de8185053e8398b4cfc651b4eb73d0610a77003d53d901f9`.

| Pair | First combined (ms) | First separate (ms) | Repeat median combined (ms) | Repeat median separate (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 36.491 | 35.292 | 36.905 | 36.177 |
| 2 | 34.775 | 34.681 | 34.515 | 35.043 |
| 3 | 37.179 | 33.604 | 34.381 | 35.576 |
| 4 | 35.736 | 37.602 | 34.114 | 34.980 |
| 5 | 37.017 | 36.623 | 34.916 | 35.355 |
| 6 | 36.282 | 38.354 | 34.636 | 35.487 |
| 7 | 36.456 | 36.363 | 35.067 | 34.953 |

The first build added 0.094 ms at the paired median. Repeat builds saved
0.529 ms at the paired median, or 1.51% of scope CPU time by the median
paired ratio. Launch loads were 59.97–66.96 on 18 CPUs. Four separate
instrumented pairs changed the first-build count by less than 0.05% at the
paired median and reduced repeat-build main-thread instructions by 0.40%.
The CPU and counter guards exited zero at 177,635,328 and 178,061,312
sampled bytes.

The managed production worker had an earlier build running when the commit
requested its build. The latest completed bundle available for this check
was still `6e8231e9b`. The production recheck above records the full browser replay and a fresh
Brave comparison.

## December 8 native window creation and first canvas update

Four instrumented captures on production receipt `20261208-175143-c5e2bfaa`
put the first AppKit canvas update 23.205–26.582 ms after the first redraw
request, at one-minute launch loads of 2.96–3.12 on the 18-CPU host. The four
captures passed and the 3 GiB guard exited zero at 754,761,728 sampled bytes.

Commit `e3473cd03` requested an initial AppKit view display on the main queue
after the canvas moved into its window. The prepared-wake and retained-capture
tests passed under manual and automatic reference counting. The managed
33-unit parallel C `-prod` build at `20261208-175557-0ea70392` and its
headless smoke both passed, sampling 11,411,865,600 and 91,914,240 guarded
bytes. The staged executable SHA-256 was
`44530c8205a61fe0b091245a7e3bc0cd021bc6b25e82a229614a92de67d3937a`.
Its probe never reached the added display call. The two candidate/control
pairs, with `VOX_RETAIN_APPKIT_INITIAL_FRAME_SCHEDULE=1` in the control,
were 2389.718/1725.054 and 1804.072/1784.341 ms at launch loads of 65.69–67.14.
The four captures passed at 751,091,712 guarded bytes. Commit `320150887`
restored the original scheduling, and both native test modes passed again.

Separate diagnostics on the original executable used temporary probes. Asking
the window to display finished before the canvas began updating. Asking the
canvas layer to display began its first update within 0.05 ms of the startup
delegate returning, compared with 3.28–3.58 ms in its control. The latter
pump also produced nested AppKit update attempts. Across four passive startup
captures under heavy host load, the browser window initializer took
35.116–43.490 ms of the delegate's 50.767–65.398 ms. The temporary Sokol window
initializer took 1.314–6.975 ms. The launch-to-PNG times below include profiling
overhead and show the variation of this host. All 12 captures passed and
their three 3 GiB guards exited zero, sampling 757,268,480, 760,512,512 and
750,288,896 bytes respectively.

| Probe | First pair (ms) | Second pair (ms) | One-minute launch load |
| --- | ---: | ---: | ---: |
| Window display / control | 2195.979 / 1934.016 | 1797.898 / 1786.061 | 63.10–65.48 |
| Layer display / control | 1890.660 / 2077.324 | 1877.248 / 2005.899 | 65.32–67.94 |
| Passive window timing / repeat | 1978.665 / 1732.696 | 1971.526 / 1821.116 | 64.01–67.48 |

Temporarily passing `defer:YES` to the browser's window initializer reduced
its two sampled wall times to 23.521 and 22.929 ms from 48.011 and 43.414 ms.
The full startup delegate changed to 58.180 and 57.891 ms from 67.630 and
61.977 ms. The temporary window consumed some of the saved time. Both
instrumented pairs passed at 756,432,896 guarded bytes and guard exit zero.
Their launch-to-PNG times were 1985.873/1782.391 and 1751.483/1805.465 ms.

The next two cohorts used the same injected initializer in both arms with no
stage logging. The candidate set `VOX_FORCE_WINDOW_DEFER=1`. The second
cohort reversed which arm started first. This was a provisional test of the
window initializer on the existing executable.

| Pair | Deferred (ms) | Control (ms) | Deferred, reverse (ms) | Control, reverse (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1921.239 | 1733.694 | 1594.477 | 1715.157 |
| 2 | 1626.907 | 1651.811 | 1651.107 | 1752.918 |
| 3 | 1680.436 | 1616.234 | 1648.912 | 1700.112 |
| 4 | 1655.494 | 1626.110 | 1724.262 | 1670.288 |
| 5 | 1678.005 | 1669.168 | 1677.629 | 1737.151 |
| 6 | 1665.109 | 1614.882 | 1649.696 | 1711.162 |
| 7 | 1655.954 | 1596.194 | 1646.012 | 1644.446 |

Deferring added 50.226 ms in the first order and saved 59.522 ms in the
reverse order at the paired medians. The pooled paired median was a
5.202 ms delay. All captures passed at launch loads of 49.57–59.31 and
57.32–59.68, with guard exits zero and peaks of 732,659,712 and
737,558,528 bytes. The startup probes showed no repeatable whole-load gain.
All window initialization probes remained temporary.

### Brave comparison on restored scheduling

The published production executable at `6e8231e9b` already contained the
restored source. Both comparisons used its SHA-256
`2fceb267f0ce12b75e94026ae8355614c6b70a662614792d8136d2ba8defbc3e`
under the shared bundle lease. The parallel C build used 33 units and
literal `-prod`. Brave reported Chromium `158.0.8127.108`. Brave executable
and framework SHA-256 values were
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`
and `356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.
The Vox AVIF helper SHA-256 was
`ebde1494c5aebaa69ebe6edab9f4e3333020cb4b2949d96fa1fbb35f19d6a202`.

The 148-response replay at the original URL retained manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
The endpoint was a completed document PNG, including CDP delivery in Brave.
Both browsers used fresh processes and private profiles and HTTP caches.
The viewport was 1024×768 at 1× and OS filesystem and graphics caches were
retained. All runs checked the five original external script responses,
the 25 ordered posts and the established per-engine RGBA references.
Vox passed its LibJS execution audit with JavaScriptCore uninitialized.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1687.433 | 2041.862 | 927.221 | 1217.904 |
| 2 | 1756.675 | 1935.032 | 868.178 | 1172.387 |
| 3 | 1609.529 | 1908.962 | 987.255 | 1177.153 |
| 4 | 1583.509 | 1946.398 | 995.430 | 1269.730* |
| 5 | 1657.363 | 1887.096 | 839.308 | 1233.538 |
| 6 | 1601.476 | 1940.721 | 886.553 | 1185.290 |
| 7 | 1689.478 | 2040.216 | 890.319 | 1232.161 |

With the established 750 ms settle, all seven pairs passed and Vox used
17.19% less elapsed time by the paired median (ratio 0.82809). Its paired
median lead was 339.245 ms, leaving a 261.327 ms median shortfall against
30%. The slowest Vox divided by the fastest Brave was 0.93089. The guard
exited zero, adopted all seven Brave roots and sampled 997,425,152 bytes
at one-minute launch loads of 62.39–75.22.

The separate ready-only attempt began with Brave. Pair four (*) differed
from Brave's reference in 5,147 RGBA pixels. Including every attempt, the
descriptive paired median ratio was 0.74796 and the slowest Vox divided
by the fastest Brave was 0.84906. This cohort failed the reference audit.
All browser exits were zero. The guard exited 2, adopted all seven Brave
roots and sampled 1,186,725,888 bytes at launch loads of 61.03–73.92.
A fresh signed-out live request redirected to Reddit sign-in and returned
HTTP 403.

## December 8 layout invalidation before the first build

On baseline receipt `20261208-173256-f39c53ae`, four instrumented
captures spent 63–67 ms in the first full style pass and 28.4–29.9 ms
in the first geometry query. In every run that query rebuilt the tree once.
The baseline executable SHA-256 was
`992c4d3132fee1cf794a18f5fada0113b359b152413c7185dc4fc0a10ae9e50f`.
The 3 GiB guard exited zero at 757,317,632 sampled bytes.

Commit `96d2ccb14` skips per-node geometry invalidation while the translated
layout hook will build an entire tree. Style and resource processing still
run. A DOM insertion checks for existing geometry after its post-connection
steps, which may synchronously force layout. The focused layout tests passed
with default GC and with preallocation and arena poisoning. The
default-GC hidden-style invalidation suite also passed. All compiles used
`-enable-globals`, `-memory-limit 10G`, and the staged V 0.5.3 compiler
SHA-256 `16a675081c1a489b98de207bcfab9ff58989cdbe20ef16dfa62a04a2efbc4d51`.

Receipt `20261208-174108-d5000048` verified the 33-unit parallel C
`-prod` executable with SHA-256
`280eb93fc10b99467532398381ce4d8a29abe9dd25ee867828c36c99d7602bd0`.
The build and smoke guards exited zero at 11,435,753,472 and 98,041,856
sampled bytes. Instrumentation still recorded the same parser insertion
invalidation counts in both arms at the first `offsetWidth` lookup.
The full style pass visited 1,523 elements in every diagnostic capture.
Its enabled times were 65.851 and 64.755 ms, compared with 65.709 and
66.851 ms in the control. The four diagnostic captures passed at
752,058,368 guarded bytes.

Two alternating seven-pair tests used the same executable and
`VOX_RETAIN_INITIAL_LAYOUT_INVALIDATIONS=1` as the control. The
second cohort reversed the starting order.

| Pair | Deferred (ms) | Control (ms) | Deferred repeat (ms) | Control repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1166.803 | 1156.161 | 1146.115 | 1159.110 |
| 2 | 1153.025 | 1155.327 | 1162.317 | 1148.916 |
| 3 | 1155.946 | 1156.380 | 1150.887 | 1149.142 |
| 4 | 1159.911 | 1156.751 | 1149.817 | 1167.879 |
| 5 | 1172.615 | 1146.198 | 1154.236 | 1155.014 |
| 6 | 1142.580 | 1149.500 | 1153.104 | 1151.087 |
| 7 | 1158.337 | 1162.822 | 1165.943 | 1155.860 |

The first build had a 0.434 ms median paired saving and a 1.745 ms
median paired delay. Launch loads on 18 CPUs were 4.33–4.84 and
4.01–4.59. The 3 GiB guards sampled 753,500,160 and 752,304,128 bytes.
These controls show no repeatable whole-load improvement.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1150.874 | 1413.988 | 373.189 | 594.817 |
| 2 | 1153.069 | 1353.253 | 359.796 | 621.843 |
| 3 | 1155.469 | 1380.012 | 371.450 | 598.486 |
| 4 | 1158.912 | 1351.118 | 367.335 | 633.468 |
| 5 | 1141.351 | 1377.427 | 373.104 | 606.337 |
| 6 | 1165.066 | 1381.373 | 367.446 | 612.980 |
| 7 | 1152.795 | 1382.750 | 363.840 | 604.756 |

The first build won every Brave pair. The paired median elapsed ratios
were 0.83729 with the 750 ms settle and 0.60163 without an added settle.
The settled result used 16.27% less time and was 189.461 ms short of 30%.
Slowest-Vox to fastest-Brave ratios were 0.86230 and 0.62740. Launch loads
were 3.72–4.01 and 3.46–3.59. Both guards adopted all seven Brave
roots and sampled 1,176,109,056 and 1,215,610,880 bytes respectively.

Commit `7a3430dd1` marked the complete build before the response parser
ran. The layout tests passed with default GC and with preallocation
and arena poisoning, and the preallocation control passed. Navigation
response-policy tests confirmed the full-build flag before and after
parsing while retaining HTTP and meta policy handling.

Receipt `20261208-174558-e9b56974` verified the 33-unit parallel
`-prod` executable SHA-256
`ac09bb29e5fddd621f56032e536af753c93ccea85c64e63903b773feb7b0e516`.
The build and smoke guards exited zero at 11,443,535,872 and 34,750,464
sampled bytes. Two diagnostic pairs confirmed the earlier branch
removed parser insertion invalidations from the first geometry query.
The query still rebuilt once at 28.322 and 28.263 ms, compared with
28.961 and 28.959 ms. Character-data changes remained in the
invalidation counts. The guard exited zero at 752,189,440 bytes.

| Pair | Earlier marking (ms) | Control (ms) | Earlier marking repeat (ms) | Control repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1175.415 | 1152.075 | 1159.699 | 1156.266 |
| 2 | 1157.924 | 1148.376 | 1153.738 | 1144.866 |
| 3 | 1161.345 | 1144.944 | 1171.326 | 1146.351 |
| 4 | 1144.331 | 1163.088 | 1143.985 | 1156.067 |
| 5 | 1159.517 | 1167.003 | 1160.688 | 1160.418 |
| 6 | 1154.216 | 1152.710 | 1148.087 | 1142.064 |
| 7 | 1163.932 | 1152.201 | 1162.541 | 1147.326 |

Earlier marking added 9.548 and 6.023 ms at the paired medians,
winning two pairs in the first order and one in the reverse order.
Launch loads were 4.08–4.63 and 4.02–4.31. The 3 GiB guards sampled
752,615,424 and 753,369,088 bytes.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1161.667 | 1413.873 | 374.460 | 621.881 |
| 2 | 1145.268 | 1364.171 | 373.554 | 608.668 |
| 3 | 1150.912 | 1367.969 | 383.583 | 614.686 |
| 4 | 1144.612 | 1358.139 | 370.720 | 601.375 |
| 5 | 1147.343 | 1379.178 | 367.842 | 590.874 |
| 6 | 1146.099 | 1376.211 | 370.439 | 608.598 |
| 7 | 1161.271 | 1374.108 | 376.271 | 593.919 |

The second build won all seven Brave pairs in both scopes. The paired
median elapsed ratios were 0.83953 and 0.61645. The settled result used
16.05% less time and was 190.349 ms short of 30%. Slowest-Vox to
fastest-Brave ratios were 0.85534 and 0.64918. Launch loads were
3.86–4.68 and 4.39–4.92. Both guards adopted seven Brave roots, sampling
1,125,711,872 and 1,219,543,040 bytes respectively.

Commit `fdec39503` reverted both changes. The source and tests match
`c4611e9a2` byte for byte, and the original resource-layout test passed
under preallocation and arena poisoning. Receipt
`20261208-174916-0c3b34d4` verified the restored 33-unit parallel
`-prod` executable SHA-256
`d0312847f69cd8e35ebe8255a7d5044b2a130a9ae78e6d5bef496bf2e8539592`.
Build and smoke guards exited zero at 11,393,335,296 and 30,425,088
sampled bytes.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1245.094 | 1348.392 | 379.397 | 601.216 |
| 2 | 1178.319 | 1368.170 | 376.194 | 569.084 |
| 3 | 1161.667 | 1372.563 | 365.026 | 607.686 |
| 4 | 1159.579 | 1340.045 | 386.480 | 617.331 |
| 5 | 1151.401 | 1366.550 | 377.805 | 588.774 |
| 6 | 1156.411 | 1359.434 | 373.544 | 627.851 |
| 7 | 1146.073 | 1361.902 | 378.312 | 607.083 |

The restored build won every pair. With the 750 ms settle, Vox took
14.93% less time by the paired median (ratio 0.85066) and was
204.807 ms short of 30%. Without an added settle it took 37.40%
less time (ratio 0.62605). Slowest-Vox to fastest-Brave ratios were
0.92914 and 0.67913. Launch loads were 4.97–5.43 and 4.92–5.26.
The guards adopted all seven Brave roots each and sampled
1,121,402,880 and 1,211,138,048 bytes.

Each browser comparison used the original 148-response archive with
manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`
and measured fresh launch through saved PNG at 1024×768 and 1×.
Both processes used fresh profiles and HTTP caches. OS caches were
retained. The settled cohorts started with Brave and the ready cohorts
started with Vox. Brave reported Chromium `158.0.8127.108`. Its
executable, framework and Vox's native libraries and filtering worker
kept the same hashes across builds. Every measured browser and guard
exited zero. Each capture matched its existing per-engine RGBA
reference, all 25 posts in order and five unchanged author-script
responses. Vox executed LibJS with JavaScriptCore uninitialized.
A fresh signed-out live request was redirected to sign-in and ended
with HTTP 403.

## December 8 pixel-aligned border replay

Commit `43e33e447` paints opaque square-corner strokes directly into the
existing BGRA region when both edges land on device pixels. Fractional,
rounded, clipped, translucent and wide-gamut strokes continue through the
existing raster path. The leaf-region suite compared the new output with
Metal at 1× and 2×, with and without multisampling and with region cropping
and row padding. Default GC, `-gc none`, and preallocation with arena
poisoning passed under the memory guards. The staged V 0.5.3 compiler had
SHA-256 `16a675081c1a489b98de207bcfab9ff58989cdbe20ef16dfa62a04a2efbc4d51`.
All checks used `-enable-globals` and `-memory-limit 10G`.

Receipt `20261208-172730-bdea883c` verified the production executable
SHA-256 `2e3817ad4968ccff6f307e7eac4f14afd2e8d93ad57e2455402c29608353eb14`
with 33 parallel C units and `-prod`. Build and smoke guards exited zero
at 11,395,514,368 and 28,557,312 sampled bytes.

Two instrumented pairs recorded four direct strokes per launch. The
aggregate border replay spans were 6.386 and 6.411 ms, compared with
10.203 and 9.528 ms with the GPU-only control. All 54 timed border leaves
were present in each capture. The guard sampled 753,188,864 bytes.
The separate glyph prefetch trial ran on receipt `20261208-171610-2281fd72`
with executable SHA-256
`9fb043ee95182294ba4c67b6fd080f3e9d9c31e3bb1baa89ae6345c1e1dcd700`.
Glyph prefetch published 50 masks before the join on the first
instrumented launch. It won three of seven unprofiled pairs and added
4.169 ms at the paired median, so it remains opt-in. The timing guard
sampled 754,663,424 bytes at launch loads of 2.28–2.59 on 18 CPUs.

The unprofiled control used `VOX_RETAIN_GPU_INTEGRAL_RECT_STROKES=1`
on the same binary. Both cohorts alternated fresh launches and used the
750 ms settle. The repeat reversed the starting order.

| Pair | Direct (ms) | GPU (ms) | Direct repeat (ms) | GPU repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1150.410 | 1164.138 | 1160.712 | 1163.245 |
| 2 | 1156.335 | 1177.699 | 1136.545 | 1154.237 |
| 3 | 1162.586 | 1164.055 | 1172.878 | 1155.670 |
| 4 | 1151.250 | 1174.510 | 1168.420 | 1168.387 |
| 5 | 1161.946 | 1161.016 | 1150.409 | 1168.318 |
| 6 | 1164.930 | 1153.417 | 1162.402 | 1169.796 |
| 7 | 1142.175 | 1154.184 | 1161.388 | 1151.905 |

Direct replay won five and four pairs, with paired median whole-load
savings of 12.008 and 2.533 ms. Launch loads were 3.84–4.66 and
3.87–4.40. The guards sampled 751,878,144 and 752,566,272 bytes.

The Brave comparison used the original-origin archive with 148 responses
and manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
Both browsers started fresh with private profiles and HTTP caches. The
1024×768 document viewport used 1× capture on the same display. OS caches
were retained. The timer ended when the document PNG had been saved. The
settled cohort started with Brave. The cohort without an added settle
started with Vox. Brave reported Chromium `158.0.8127.108`. Brave's
executable and framework hashes were
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3` and
`356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1166.897 | 1396.352 | 371.616 | 592.835 |
| 2 | 1152.055 | 1339.672 | 364.783 | 605.360 |
| 3 | 1157.484 | 1372.091 | 357.101 | 582.689 |
| 4 | 1149.765 | 1368.947 | 373.360 | 598.673 |
| 5 | 1155.401 | 1345.087 | 378.110 | 623.274 |
| 6 | 1160.514 | 1376.379 | 365.060 | 620.900 |
| 7 | 1159.627 | 1389.934 | 380.181 | 599.403 |

Vox won all seven pairs in both cohorts. With the 750 ms settle, Vox's
paired median elapsed ratio was 0.84316, or 15.68% less time. The median
shortfall to 30% less was 197.020 ms. The slowest Vox divided by the
fastest Brave was 0.87103. Without an added settle, the paired median
ratio was 0.61285, or 38.71% less time. The slowest Vox divided by the
fastest Brave was 0.65246. Launch loads were 3.37–3.91 and 3.13–3.32.
Each guard adopted all seven Brave roots and sampled 1,183,744,000 and
1,183,809,536 bytes respectively.

The existing parallel Metal compilation switches were also tested on
this build. Both diagnostic launches prepared 23 shader libraries and 42
pipelines off-thread. No early gradient submission was eligible, and
the pipelines were still pending when the first draw joined them.
The unprofiled pipeline/default capture pairs were 1161.827/1142.650,
1142.722/1154.857, 1152.062/1162.601, 1164.428/1149.821,
1157.335/1160.498, 1165.560/1162.922, and 1167.781/1155.452 ms.
Parallel compilation won three pairs and added 2.638 ms at the paired
median. Launch loads were 2.79–3.00, and the timing guard sampled
753,090,560 bytes. The switches remain opt-in.

All measured browser and guard exits were zero. Captures matched the exact
established per-engine RGBA hashes, all 25 ordered posts and the five
unchanged author-script responses. Vox executed LibJS with JavaScriptCore
uninitialized. The signed-out live request redirected to sign-in and
returned HTTP 403, so the results apply to the archived listing.

## December 8 scheduling document load completion

The 148-response replay restored to manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
In four instrumented baseline launches, the last of 24 thumbnail
requests started 191.5–233.1 ms after the main request. In each trace
the five stylesheet image requests came later. The four baseline
captures passed and the 3 GiB guard exited zero at 759,349,248 bytes.

Commit `45849fcaf` queues the top-level load completion task
when the last local blocker clears and the parser is already waiting
for load delays. Completion runs its microtask checkpoint and
rechecks the stream, child-frame delays and resources discovered
during layout. The production receipt `20261208-170448-500a0eec`
verified the 33-unit parallel C executable with SHA-256
`caded8dcf3b8d176d280943abe036af7dc5f26fe5d1d542179c95c340e327f6e`.
Build and smoke guards exited zero at 12,303,073,280 and 34,750,464
sampled bytes. The direct completion marker was absent in the three
enabled diagnostic launches. This was consistent with the progress
check still being queued while `DOMContentLoaded` ran.

The first build won three of seven same-build pairs against
`VOX_RETAIN_PARSER_LOAD_PROGRESS_TURN=1`, with a 1.811 ms paired
median delay. It won all seven settled Brave pairs with 16.17%
less elapsed time by the paired median (ratio 0.83828), leaving
189.964 ms to the 30% target. Without an added settle it won all
seven Brave pairs with 38.00% less elapsed time (ratio 0.62004).
Every capture passed the reference, post order, script hash and LibJS
audits. All browser and guard exits were zero. One-minute launch loads
were 4.17–4.48, 4.17–5.36 and 5.01–5.39 respectively. The guards
sampled 754,352,128, 1,132,150,784 and 1,200,111,616 bytes,
adopting all seven Brave roots in each cross-browser cohort.

Commit `41d39385a` starts the load continuation from the early
`DOMContentLoaded` task on eligible top-level pages. Pending
scripts still resume through the ordinary progress check. The full
default-GC parser end-state suite and the focused browser preallocation
tests passed with V `5efa06d`, `-enable-globals` and `-memory-limit 10G`
with either task order. The new cases cover task order, leaving the
document interactive until the load task runs, multiple blockers, and
a microtask that starts another load.

Receipt `20261208-170920-59e1bc8a` verified the 33-unit parallel
production executable with SHA-256
`8f9ec09c43114a15c5280b556069f3d209af3bc40f2b50c7d4f1f9ff1a75c9ac`.
Build and smoke guards exited zero at 11,428,282,368 and 87,457,792
sampled bytes. This build took the direct completion path once in each
of three instrumented launches. All three control launches used the
previous task order. All six captures passed the existing audits.

| Pair | Continuation (ms) | Control (ms) | Continuation, repeat (ms) | Control, repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1170.030 | 1162.704 | 1161.376 | 1144.732 |
| 2 | 1160.392 | 1164.692 | 1168.288 | 1160.117 |
| 3 | 1166.853 | 1161.072 | 1146.609 | 1162.468 |
| 4 | 1161.117 | 1156.653 | 1159.149 | 1159.814 |
| 5 | 1176.085 | 1138.319 | 1159.117 | 1146.804 |
| 6 | 1161.066 | 1170.780 | 1176.160 | 1173.728 |
| 7 | 1156.182 | 1149.725 | 1158.057 | 1165.177 |

The first settled cohort started with the control and the second
started with the continuation. The continuation added 5.781 and
2.432 ms at the paired medians. Launch loads were 4.13–4.84 and
4.26–4.62. The 3 GiB guards sampled 752,386,048 and 757,137,408 bytes.
In a same-build trial without an added settle, the continuation won
four of seven pairs and saved 4.462 ms at the paired median. Its guard
sampled 743,899,136 bytes at launch loads of 4.19–4.32.

In the cross-browser comparison, the continuation build took 15.45%
less time with the 750 ms settle (ratio 0.84551 and a 199.520 ms
shortfall to 30%). Without an added settle it took 38.12% less time
(ratio 0.61876). Vox won all seven pairs in both cohorts. Launch loads
were 3.85–4.28 and 4.27–4.68. The respective guards sampled
1,120,354,304 and 1,200,865,280 bytes, adopting seven Brave roots each.
Every browser and guard exited zero. All measurements kept the exact
per-engine pixel references, 25 ordered posts, five original external
script hashes, and verified actual LibJS execution. A fresh direct
request still redirected to Reddit sign-in.

Commit `2ca094681` reverted both scheduling experiments after the
two settled controls showed a delay. The parser source and tests
match their pre-experiment contents, and the default-GC parser suite
passed after the revert. Receipt `20261208-171352-be8a7582` verified the
restored 33-unit parallel C executable with SHA-256
`c35f04d2fd7235ba55f9116ebdf9021d3b1763e402db33766234cfebe23c03c1`.
Build and smoke guards exited zero at 11,459,723,264 and 25,804,800
sampled bytes.

| Pair | Settled Vox (ms) | Settled Brave (ms) | Ready Vox (ms) | Ready Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1228.292 | 1345.027 | 377.315 | 590.132 |
| 2 | 1150.695 | 1364.003 | 375.936 | 604.308 |
| 3 | 1162.948 | 1363.225 | 369.771 | 603.643 |
| 4 | 1160.276 | 1355.322 | 362.422 | 619.285 |
| 5 | 1154.287 | 1357.213 | 363.815 | 601.658 |
| 6 | 1158.255 | 1366.343 | 372.207 | 615.827 |
| 7 | 1161.999 | 1372.695 | 361.883 | 601.178 |

The restored build won all seven pairs in each scope. The cohort
with the 750 ms settle started with Brave. Vox took 14.95% less
elapsed time by the paired median (ratio 0.85048), leaving a
204.238 ms median shortfall against 30%. The slowest Vox divided
by the fastest Brave was 0.91321. The cohort without an added
settle started with Vox. Vox took 39.53% less time (ratio 0.60469).
The slowest Vox divided by the fastest Brave was 0.63937.
Launch loads were 4.31–5.16 and 4.37–4.54. The guards adopted seven
Brave roots each and sampled 1,161,592,832 and 1,128,448,000 bytes.
All browsers and guards exited zero. Every capture passed its
existing exact RGBA reference and the content, script and runtime audits.

## December 8 background preloads before initial layout

Four instrumented baseline launches on receipt `20261208-164454-d3ee5e16`
found the five stylesheet images requested 264.85–309.66 ms after
the main request. All captures matched the reference. The guard exited
zero and sampled 749,748,224 bytes. The executable SHA-256 was
`3afd6e99de7f9331ea7893a4c1ee8c465cef361004582ea6bcf64a8fdff26a7f`.

Commit `d223b39af` uses the ordinary computed-style background preload
before starting the bounded layout wait on eligible Old Reddit listings.
Later style changes still use ordinary paint discovery. The focused
preallocation frame suite passed in both orders with V `5efa06d`,
`-enable-globals` and `-memory-limit 10G`. It checks that style can
run during initial preparation while layout remains deferred, buffered
image callbacks still run, and script geometry reads still work.
The compiler and runtime guards exited zero.

Receipt `20261208-165110-bf94eba4` verified the 33-unit parallel build
with executable SHA-256
`9f5918c24d2f5ef688c66efe745b9d32e4b22cf2c4bbb676f3b1ca598d85aaae`.
Build and smoke guards exited zero at 12,011,438,080 and 34,635,776
sampled bytes. In three diagnostic pairs, requesting the last of the
same five stylesheet images moved forward from 275.51 to 265.61 ms,
268.46 to 238.76 ms, and 294.31 to 223.90 ms after the main request.
Style work moved into document installation. One early-preload run
still rebuilt geometry twice. The instrumented guard exited zero at
760,545,280 bytes, and all six captures passed their exact pixel and
content audits.

| Pair | Earlier preloads (ms) | Control (ms) | Earlier preloads, repeat (ms) | Control, repeat (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1150.566 | 1150.768 | 1158.671 | 1164.312 | 1142.555 | 1432.358 |
| 2 | 1153.922 | 1159.716 | 1157.912 | 1149.231 | 1156.740 | 1378.586 |
| 3 | 1147.902 | 1161.610 | 1162.962 | 1168.808 | 1156.199 | 1364.136 |
| 4 | 1163.381 | 1153.910 | 1146.719 | 1157.072 | 1164.616 | 1375.539 |
| 5 | 1154.887 | 1156.376 | 1149.513 | 1169.547 | 1143.115 | 1380.930 |
| 6 | 1149.231 | 1154.396 | 1168.227 | 1151.689 | 1157.616 | 1371.214 |
| 7 | 1136.569 | 1149.723 | 1162.374 | 1145.392 | 1145.620 | 1385.240 |

The same-executable control sets
`VOX_RETAIN_READINESS_BACKGROUND_PRELOAD_ORDER=1`. The first cohort
started with the control and the repeat started with the earlier
preloads. The new order won six and four pairs and saved 5.165 and
5.641 ms at the paired medians. Launch loads were 4.14–4.76 and
3.33–3.53. The guards sampled 755,892,224 and 751,910,912 bytes.

Vox won every Brave pair with 16.09% less elapsed time at the paired
median (ratio 0.83908). Its median lead was 221.846 ms. The median
shortfall against 30% was 191.730 ms. The highest Vox time divided
by the lowest Brave time was 0.85374. Launch loads were 3.53–3.89.
The guard adopted seven Brave roots and sampled 1,122,091,008 bytes.
Every timed browser and guard exited zero. Every capture passed the
existing exact per-engine references, 25-post audit and five original
external script hashes. Vox executed LibJS with JavaScriptCore
uninitialized. All three cohorts used the existing 148-response replay,
1024×768 at 1×, fresh browser profiles and caches, retained OS caches,
and launch through document PNG including the shared 750 ms settle.

### Capture as soon as the document is ready

Two separate cohorts used the same production executable, replay,
document viewport, profiles, readiness gates and per-engine pixel
references. Both browsers captured as soon as their readiness gates
passed, with zero added settle. Vox's endpoint was the completed PNG
written by the native capture. Brave's endpoint included CDP screenshot
delivery. Brave started the first pair of the second cohort.

| Pair | Vox-first cohort Vox (ms) | Brave (ms) | Brave-first cohort Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 375.657 | 665.632 | 360.215 | 657.236 |
| 2 | 366.802 | 625.082 | 369.330 | 599.325 |
| 3 | 373.714 | 600.970 | 371.817 | 601.787 |
| 4 | 370.433 | 598.298 | 378.322 | 595.079 |
| 5 | 361.378 | 599.122 | 376.995 | 585.811 |
| 6 | 376.332 | 616.251 | 360.311 | 579.032 |
| 7 | 369.196 | 592.467 | 374.626 | 615.948 |

All 28 captures matched their expected pixels, 25 ordered posts, and
five original external script hashes. The runtime audits passed and
all browser and guard exits were zero. The guards adopted seven Brave
roots each and sampled 1,221,246,976 and 1,155,710,976 bytes at launch
loads of 2.98–4.20 and 3.42–4.36.

Vox won all 14 pairs. It took 38.93% and 38.21% less elapsed time by
cohort, with a pooled paired median ratio of 0.61705 and a pooled
median lead of 229.982 ms. The pooled median landed 49.816 ms inside
the 30% threshold for capture without an added settle. The slowest Vox
time divided by the fastest Brave time across both cohorts was 0.65337.
The established 750 ms comparison above retains its 191.730 ms shortfall.

The earlier-preload control was also checked without an added settle.
Starting with the control and alternating, enabled/control times were
372.134/368.238, 355.908/369.455, 357.471/371.185, 373.681/369.573,
368.770/364.883, 362.994/367.837, and 372.809/379.064 ms. The earlier
preloads won four of seven, with a paired median saving of 4.843 ms.
All captures and exits passed. The guard sampled 743,702,528 bytes
at launch loads of 4.36–4.57. A fresh direct HTTP request still
redirected to Reddit sign-in.

## December 8 parser readiness and buffered images

Commit `e614c3592` queues `DOMContentLoaded` at parser EOF when the active
document has no deferred scripts or pending module evaluation. Delivery
still runs asynchronously, after the microtask checkpoint. The default-GC
parser end-state suite and the two focused preallocation regressions passed
with V `5efa06d`, `-enable-globals`, and `-memory-limit 10G`. The full
preallocation suite failed the deferred-script trace and container-style
child-arena assertions with both the new and original task order.

Receipt `20261208-162247-500f13df` verified `e614c3592` in 33 parallel
production C units with executable SHA-256
`ffcfc3d57e35203a65260bc7568ca01f9e9b0825b72ba18ff2bb62420ab7cf4d`.
Build and smoke guards exited zero and sampled 12,343,967,744 and
29,163,520 peak bytes. An earlier build was superseded by a source
change. The next worker stopped before publishing and its queued
request completed after the worker restarted.

The matched control sets `VOX_RETAIN_PARSER_END_PROGRESS_TURN=1` on
the same executable. Starting with the control and alternating,
the early queue won five of seven pairs and saved 7.524 ms at
the paired median. Launch loads were 9.63–12.06 and the guard
sampled 755,908,608 bytes. Two instrumented pairs still rebuilt
the layout tree inside `offsetWidth`, spending 7.846–8.416 ms in
those second rebuilds. The guard for that probe exited zero at
751,960,064 bytes.

Commit `b79392897` tried a 32 ms initial layout wait. The frame suite
passed under preallocation with both 32 ms and the 16 ms control
(`VOX_OLD_REDDIT_READINESS_LAYOUT_WAIT_MS=16`). Receipt
`20261208-162929-c7fb5943` verified the 33-unit build with executable
SHA-256 `4a038d104e081b0fc4123d28ba4f52d7b18f84b467a52e01e5decb5178f70fb2`.
Build and smoke guards exited zero at 12,370,132,992 and 26,132,480
sampled bytes. At launch loads of 5.55–6.18 the 32 ms arm won two
of seven same-build pairs and added 12.115 ms at the paired median.
Its guard sampled 754,335,744 bytes. In three diagnostic pairs,
all six documents were interactive, stylesheet-unblocked and
eligible to wait. In three of those six loads the first layout tree
already existed when the shell checked whether to wait. Buffered
image completions could trigger this early layout through script
state synchronization. The diagnostic guard sampled 755,662,848
bytes and exited zero.

| Pair | Early parser queue (ms) | Brave (ms) | 32 ms wait (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1156.433 | 1485.419 | 1209.167 | 1431.025 |
| 2 | 1154.033 | 1356.616 | 1271.120 | 1437.605 |
| 3 | 1158.134 | 1389.708 | 1212.180 | 1446.736 |
| 4 | 1162.336 | 1376.502 | 1280.247 | 1466.810 |
| 5 | 1152.324 | 1370.254 | 1329.884 | 1415.837 |
| 6 | 1160.809 | 1367.730 | 1331.968 | 1599.034 |
| 7 | 1168.558 | 1357.510 | 1232.652 | 1467.812 |

Vox won all seven pairs in each cross-browser cohort. The parser build
took 15.56% less time at the paired median (ratio 0.84441), leaving a
198.784 ms median shortfall against 30%. The 32 ms build took 15.50%
less time (ratio 0.84497), leaving 212.645 ms. The highest Vox divided
by the lowest Brave time was 0.86138 and 0.94076 respectively.
Launch loads were 12.06–15.43 and 6.02–6.65. The guards adopted all
seven Brave roots and sampled 1,129,234,432 and 1,129,578,496 bytes.

All timed captures and guards exited zero. The runs used the same
148-response archive, 1024×768 at 1×, fresh processes and profiles,
retained OS caches, and launch through completed document PNG with
the shared 750 ms settling period. Each capture passed its exact
per-engine pixel reference, 25 ordered posts, five script response
hashes and its runtime audit. The replay uses the public August 23
snapshot with a synthetic guest cookie, fixed timestamp clock and
fixed sign-up banner variant. Vox executed LibJS and left
JavaScriptCore uninitialized. Brave was Chromium `158.0.8127.108`
with app executable SHA-256
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`.

Commit `766174715` restores 16 ms and arms the wait before buffered image
completions can synchronize shell layout. The preallocation frame suite
passed with the new and original order
(`VOX_RETAIN_INITIAL_IMAGE_LAYOUT_ORDER=1`). The focused fixture covers
consumption of the buffered callback, asynchronous script-state replay,
synchronous geometry, and release at readiness or deadline. Its compiler
guard sampled 5,949,587,456 bytes. Receipt `20261208-163429-c933bf0b`
verified the 33-unit production executable with SHA-256
`529c014df96204bc665e791c46916d85a23f8c98e6cccdf5a0564d30d62bf0a8`.
The checkout also had this report's pending edits. Build and smoke
guards exited zero at 11,434,459,136 and 89,309,184 sampled bytes.

In four instrumented pairs, the new order armed the wait before shell
layout every time. The original order had already laid out two of the
four documents when it reached the wait. Three of the four new-order
captures needed one layout-tree rebuild, compared with two of four
in the control. All eight captures passed. The 3 GiB guard sampled
753,762,304 bytes and exited zero.

| Pair | Wait armed first (ms) | Original image order (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1215.874 | 1234.315 | 1207.319 | 1523.925 |
| 2 | 1196.782 | 1235.046 | 1189.541 | 1477.712 |
| 3 | 1190.833 | 1213.976 | 1236.158 | 1425.463 |
| 4 | 1213.089 | 1209.744 | 1188.946 | 1441.606 |
| 5 | 1228.813 | 1234.751 | 1198.283 | 1429.597 |
| 6 | 1197.250 | 1196.433 | 1178.624 | 1414.602 |
| 7 | 1198.779 | 1198.643 | 1187.419 | 1432.189 |

The new order won four same-executable pairs, saving 5.938 ms at the
paired median. That cohort started with the control and alternated.
Vox won all seven Brave pairs with 17.09% less elapsed time at the
paired median (ratio 0.82909). The median lead was 244.770 ms and
the median shortfall against 30% was 184.886 ms. The highest Vox
time divided by the lowest Brave time was 0.87386. Launch loads
were 7.09–7.90 and 6.36–7.09 respectively. All 28 captures passed
the same audits and exits were zero. The guards sampled
758,710,272 and 1,185,710,080 bytes. The Brave guard adopted all
seven roots.

Three unprofiled same-build probes each ran seven alternating pairs.
Disabling the persistent LibJS native and bytecode caches won all
seven and saved 15.195 ms at the paired median on fresh profiles.
The guard sampled 755,073,024 bytes at launch loads of 4.51–5.09.
Disabling initial background preloads won one pair and added 9.991 ms,
with 756,711,424 peak bytes at loads of 4.87–5.67. Disabling load
render throttling won three pairs and added 0.965 ms, with
753,188,864 peak bytes at loads of 4.99–5.60. All 42 captures passed
and all exits were zero. The production settings stayed enabled.

A direct unsigned-in HTTP request on December 8 still reached Reddit's
sign-in page. It returned HTTP 200 at the login URL, so the comparison
covers the archived listing.

### Image cache request filtering

Commit `23a93f382` reuses the image request's filter decision when
checking the disk cache. Rewritten addresses and replacement responses
keep their existing paths. The preallocation async-image suite passed
with the new path and with `VOX_RETAIN_IMAGE_CACHE_REQUEST_FILTER=1`.
It checks the first layout's cached image and cache lookup behavior
for original, rewritten and replaced requests.

Receipt `20261208-164149-0c3b34d4` verified the 33-unit production
build with executable SHA-256
`20006966c8f3fecc1b60cc767a330bf490ba71c2583b7f6e7432f9f75d56856a`.
The only pending edits were to this report. Build and smoke guards
exited zero at 11,453,710,336 and 34,144,256 sampled bytes. In two
separate diagnostic pairs, image request filter calls fell from 289
to 243 across two loads per arm. The stylesheet, script and
main-resource filter call counts were identical. All four diagnostic
captures passed and the guard exited zero at 749,666,304 bytes.

| Pair | Filter reused (ms) | Filter repeated (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1149.462 | 1139.561 | 1154.031 | 1429.465 |
| 2 | 1149.862 | 1153.444 | 1146.259 | 1359.936 |
| 3 | 1151.809 | 1160.461 | 1155.922 | 1384.817 |
| 4 | 1159.146 | 1159.519 | 1146.042 | 1367.074 |
| 5 | 1148.084 | 1149.428 | 1160.607 | 1376.468 |
| 6 | 1147.260 | 1151.849 | 1157.495 | 1372.267 |
| 7 | 1156.188 | 1161.805 | 1154.353 | 1369.434 |

Reusing the filter decision won six pairs with a 3.582 ms median
paired saving. The alternating cohort started with the control.
Vox won all seven alternating Brave pairs with 15.71% less elapsed
time at the paired median (ratio 0.84288). The median lead was
215.861 ms and the median shortfall against 30% was 194.304 ms.
The highest Vox time divided by the lowest Brave time was 0.85343.
Launch loads were 5.26–6.05 and 4.92–8.22 in table order. Both
cohorts passed every capture audit and exit check. The guards sampled
757,268,480 and 1,125,646,336 bytes, adopting all seven Brave roots.

The final same-executable comparison enabled or disabled the early
parser queue, image/layout ordering and filter reuse together.
Starting with the control and alternating, the enabled/control times
were 1154.093/1162.394, 1160.319/1164.089, 1154.729/1153.930,
1156.219/1154.167, 1161.321/1154.330, 1147.031/1148.666, and
1152.019/1157.767 ms. The three changes won four pairs and saved
1.635 ms at the paired median. Every capture and exit passed. Launch
loads were 6.52–7.72 and the guard sampled 755,564,544 bytes.

## December 8 stylesheet indexing

Commit `90b63e514` indexes selectors and keyframes in the same effective
stylesheet traversal. It looks up a pseudo-class bucket only when the
selector contains that pseudo-class. The rule-cache extension suite
passed with V `5efa06d`, `-enable-globals`, `-memory-limit 10G`, and
`-cc clang` under default GC, `-gc none`, and `-prealloc -gc none`.
All compiler and runtime guards exited zero. The new test checks
name collisions across sheets, nested pseudo-classes, and inactive
`@supports` blocks.

Separate instrumented launches on `8332832fb` placed the initial
rule-cache build at 119,902,612 and 121,076,041 main-thread instructions
and 10.215 and 10.638 ms of CPU. On `90b63e514`, that stage used
116,782,780 and 116,471,826 instructions and 10.285 and 10.339 ms of CPU.
Both builds used 33 parallel production C units. All four captures
passed and both guards exited zero. The trials used separate builds and
do not isolate an end-to-end improvement.

The following unprofiled cohort used production receipt
`20261208-153752-f213ceb9` at verified head `90b63e514`, with executable
SHA-256 `bd8baef351c653c032055942562d834eaa034b93add40b1e25d2f2e0af3711f5`.
The build and startup smoke passed. Brave reported Chromium
`158.0.8127.108`; the app executable SHA-256 was
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`.
Seven alternating pairs measured
launch through completed document PNG, including the 750 ms settle.
The 148-response replay, 1024×768 viewport at 1×, fresh browser profiles
and caches, retained OS caches, and per-engine pixel references stayed
fixed.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 2086.737 | 2185.610 |
| 2 | 1385.575 | 2098.354 |
| 3 | 1339.674 | 1562.073 |
| 4 | 1416.751 | 1610.028 |
| 5 | 1387.007 | 1534.582 |
| 6 | 1403.054 | 1615.644 |
| 7 | 1371.418 | 1502.215 |

All 14 captures passed the exact pixel and content audits, including
25 ordered posts and five unchanged script response hashes. Vox ran
LibJS with JavaScriptCore uninitialized. Vox won all seven pairs with
a paired median elapsed ratio of 0.87995, or 12.00% less time. The
median paired lead was 193.277 ms and the shortfall against the 30%
target was 289.731 ms. The slowest Vox capture divided by the fastest
Brave capture was 1.38911. Launch loads ranged from 12.15 to 16.03.
Every browser and guard exited zero. The guard adopted all seven Brave
roots and sampled 1,111,359,488 bytes at peak.

Commit `aa06cfd72` uses the ordinary selector index for unlayered
stylesheets. A scope adding its first layer rebuilds once with a
combined index. Later layer additions can extend that index. The
rule-cache extension suite passed under default GC, `-gc none`, and
`-prealloc -gc none`, and the layered matching suite passed under
preallocation. The same preallocation extension suite passed with the
original index enabled via `VOX_RETAIN_COMBINED_UNLAYERED_RULE_CACHE=1`.
All compilation and test guards exited zero with the compiler and flags
above.

Receipt `20261208-154414-6f30a11f` verified `aa06cfd72` in 33
parallel production units with executable SHA-256
`b76b756ee041cab16cc6c6677f8f324a25f610c181ae2440365a3a3719d575bb`.
This build also includes `cf2441ea8`, a separate URL suffix optimization.
Build and smoke guards exited zero at 7,879,196,672 and 83,591,168 sampled
bytes. Browser libraries, archive and Brave inputs matched the preceding
cohort.

In two instrumented pairs, the main rule-cache build used 110,521,303
and 111,761,603 main-thread instructions with the shared index, down
from 116,460,107 and 116,821,137 with the duplicate. CPU times were
11.569/12.499 and 13.058/11.392 ms. All four captures and exits passed.
The diagnostic guard peaked at 756,908,032 bytes.

| Pair | Shared index (ms) | Duplicate index (ms) | Updated Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1347.383 | 1354.116 | 1703.414 | 1796.563 |
| 2 | 1373.971 | 1432.659 | 1464.059 | 1758.639 |
| 3 | 1354.696 | 1403.154 | 1627.350 | 1832.709 |
| 4 | 1563.623 | 1542.176 | 1577.206 | 1979.164 |
| 5 | 1421.598 | 1315.012 | 1447.877 | 1756.951 |
| 6 | 1386.684 | 1404.422 | 1539.001 | 1805.124 |
| 7 | 1418.960 | 1432.976 | 1495.721 | 1820.460 |

The same-executable cohort started with the shared index. It finished
earlier in five of seven pairs, with a 14.015 ms median paired saving.
Launch loads were 16.49–20.59 and the guard sampled 728,809,472 bytes.
The reverse-order repeat gave shared/duplicate times of
1494.406/1479.345, 1490.612/1469.261, 1532.434/1508.447,
1402.995/1433.266, 2014.555/1410.902, 1552.669/1499.717, and
1615.986/1484.048 ms. The shared index won one pair and took
23.987 ms longer at the paired median. Launch loads were 11.13–12.22,
the guard peaked at 731,938,816 bytes, and every capture and exit
passed. The whole-load effect remains unresolved across the two cohorts.

The alternating Brave cohort started with Brave. Vox won all seven
pairs, taking 16.75% less elapsed time at the paired median (ratio
0.83250). Its median paired lead was 294.580 ms and the median
shortfall against 30% less time was 233.012 ms. The highest Vox time
divided by the lowest Brave time was 0.96953, and launch loads ranged
from 18.67 to 20.87. All captures in both cohorts passed the exact
pixel, content, script and LibJS audits. All browser and guard exits
were zero. The cross-browser guard sampled 1,099,825,152 bytes and
adopted all seven Brave roots.

### Ready-handler layout

A separate probe added callback timers to the archived HTML and left
all five external script responses unchanged. Both LibJS captures
matched the reference pixels and content. The main `reddit` ready
callback took 58.5 and 75.9 ms. Its nested jQuery
`.live-timestamp:visible` lookup took 24.9 and 35.2 ms. The
`reddit-init` telemetry callback took 2.7 and 2.9 ms. A preliminary
diagnostic stopped before launch because its linked replay bodies
failed archive validation. The file-backed retry exited zero.

On the original HTML, two separate diagnostic launches captured an
initial tree build at 79.504 and 82.737 ms, followed by another build
when `offsetWidth` ran at 24.315 and 21.672 ms. Both captures passed.
The guard exited zero at 684,834,816 sampled bytes. The timings are
instrumented and the second build runs inside the measured ready
callback.

Commit `6f0895c1b` gives the ready event one 16 ms frame interval
before the native shell builds the first layout tree on eligible
Old Reddit listings with LibJS. Synchronous geometry reads can still
flush layout. The focused preallocation frame suite and default-GC
HTML parser end-state suite passed with V `5efa06d`. An initial frame
fixture failed its geometry check before the test installed the layout
hook that real navigation supplies. Both corrected compiler and runtime
guards exited zero.

Receipt `20261208-155605-39f6359e` verified `6f0895c1b` with 33
parallel production C units and executable SHA-256
`dbad5b5c99ca9f61a2b2efb4acf12efcdc595096167e0eafa630e861e9370ea3`.
The build and smoke guards exited zero at 8,118,697,984 and
87,801,856 sampled bytes. In the diagnostic pair with detailed timing,
document installation's relayout marker fell from 154 ms to 0 ms
because layout moved outside installation. Both arms still built a
tree before the callback and rebuilt it inside `offsetWidth`. Those
second rebuilds took 12.042 ms with the wait and 13.228 ms with it
disabled. Initial native layer submission came 388 and 401 ms after
document installation respectively. All diagnostic captures passed.

The same-build control sets
`VOX_DISABLE_OLD_REDDIT_READINESS_LAYOUT_WAIT=1`. With the control first
and alternating, the wait/disabled times were 1508.049/1519.543,
1491.664/1776.483, 1353.704/1520.184, 1241.020/1323.592,
3087.662/1440.622, 2898.947/2599.512, and 2509.724/2680.032 ms.
The wait won five pairs with a median paired saving of 82.572 ms.
Launch loads were 24.33–32.54 and the guard sampled 730,185,728 bytes.
Starting with the wait and alternating gave 1344.828/1323.924,
1519.408/1358.462, 1419.770/1496.887, 1399.952/1458.056,
1396.903/1511.407, 1392.215/1520.079, and 1384.192/1945.699 ms.
The wait again won five pairs, with a 77.117 ms median paired saving.
Launch loads were 8.53–9.03 and the guard sampled 744,603,648 bytes.
Every capture and exit passed in both cohorts. The repeat confirms
an elapsed improvement on this replay, while the instrumented builds
still show both layout passes.

The first cross-browser command stopped before any launch when the
system temporary directory hit its disk limit. With the temporary
directory moved to the scratch volume, seven alternating pairs
completed on the original archive, starting with Vox.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1392.605 | 1967.395 |
| 2 | 1357.488 | 1726.049 |
| 3 | 1390.108 | 1554.261 |
| 4 | 1215.036 | 1527.528 |
| 5 | 1216.693 | 1437.708 |
| 6 | 1226.661 | 1471.134 |
| 7 | 1210.006 | 1508.430 |

Vox won all seven pairs. Its paired median elapsed ratio was 0.80216,
or 19.78% less time. The median paired lead was 298.424 ms and the
median shortfall against the 30% target was 154.105 ms. The highest Vox
time divided by the lowest Brave time was 0.96863. Launch loads were
10.11–12.53. Every timed capture passed the exact reference, 25-post,
five-script and LibJS checks, and all exits were zero. The guard
adopted all seven Brave roots and sampled 1,121,288,192 bytes.

In the reverse-order follow-up, Brave's second attempt hit the CDP
watchdog. The Vox/Brave times for the other pairs were
1387.398/1804.419, 1343.409/1666.586, 1357.386/1601.161,
1328.917/1655.429, 1339.075/1554.850, and 1407.923/1767.525 ms.
Vox finished the incomplete pair in 1416.198 ms. The 3 GiB guard
adopted all seven Brave roots, sampled 1,094,860,800 bytes at peak,
and exited 1. Launch loads ranged from 7.81 to 9.27. The incomplete
cohort supplies no acceptance result.

## December 8 Old Reddit DASH initialization

A diagnostic replay delayed the reviewed video bundle's Browserify DASH
entry until first access to `dashjs`. It left the site's video lifecycle
manager and player constructor in their original startup positions. The
diagnostic modified the video response and marked access in the DOM.
It kept the original listing, the other four author scripts, and the
exact Vox reference pixels. Every deferred capture reached the endpoint
with DASH still uninitialized.

| Pair | Deferred entry (ms) | Original entry (ms) |
| ---: | ---: | ---: |
| 1 | 1557.929 | 1522.239 |
| 2 | 1482.677 | 1510.411 |
| 3 | 1389.679 | 1400.302 |
| 4 | 1488.605 | 1525.899 |
| 5 | 1752.165 | 1944.396 |
| 6 | 1502.703 | 1642.662 |
| 7 | 1453.888 | 1529.425 |

The prototype won six of seven alternating pairs with a median paired
saving of 37.293 ms. Launch loads were 11.81–16.97. All exits were
zero and the guard sampled 732,217,344 bytes. This experiment used
different video response bytes and does not qualify against Brave.
A separate LibJS diagnostic first accessed DASH from `DOMContentLoaded`,
created a player, and checked the callable `initialize()` method and
stable object identity. Both captures matched the reference. Its guard
exited zero at 735,215,616 bytes. The replay contains no DASH manifests
or video segments, so these checks cover initialization and player
creation.

Commit `f3602a024` applies the policy to the exact reviewed bundle on
HTTPS subreddit listings with LibJS and adblocking. The network response and
HTTP cache keep the original bytes. A preload worker can prepare the
modified source, and the runtime reconstructs identical text when the
worker's syntax is unavailable. Existing globals use the eager entry.
Scripts with integrity, a nonce, or a content security policy keep
their original source. `VOX_DISABLE_OLD_REDDIT_LAZY_DASH=1` selects
the original entry on the same executable.
The focused tests passed with V `5efa06d`, `-enable-globals` and
`-memory-limit 10G`, under default GC, `-gc none` and
`-prealloc -gc none`. They cover first access, an existing global, an
assignment before first access, and the fallbacks for other sources.

The verification executable was the 33-unit parallel production build
from receipt `20261208-142209-d79a64b3`, with the DASH code in the
checkout at verified head `c17606e2d`. It had SHA-256
`10d9f906dc46ef848dbb52418b4f82ae6e841375a8898945e9be92adb386efac`.
The build and smoke guards exited zero at 6,773,473,280 and 94,437,376
sampled bytes. The native libraries, worker, and Brave inputs matched
the preceding cohort.

On the original script responses, LibJS used the worker's 588,006-byte
prepared source. The control used the 587,640-byte original. The video
script's scoped main-thread instructions fell from 280,014,749 to
16,556,712 and CPU time fell from 39.963 to 2.838 ms. Both captures
passed. Their instrumented capture times were 1810.429 and 1573.976 ms.
The guard exited zero at 749,633,536 bytes.

A separate browser probe used the original external scripts and an
inline first-use assertion in the markup. The enabled arm observed
the deferred property before creating the player and the control
observed an eager property. Both created a player with callable
`initialize()` and matched the exact reference. The guard exited zero
at 746,766,336 bytes. On a fresh-process revisit with the worker parse
disabled and `/usr/bin/false` as the native compiler, LibJS loaded five
functions from bytecode for the same 588,006-byte source. This separate
4.25-second-settle diagnostic passed both captures and exited zero at
767,606,784 guarded bytes.

| Pair | Deferred entry (ms) | Original entry (ms) | Updated Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1394.932 | 1381.474 | 1378.496 | 1671.431 |
| 2 | 1423.699 | 1372.465 | 1319.635 | 1547.563 |
| 3 | 1325.318 | 1326.493 | 1334.082 | 1548.618 |
| 4 | 1330.180 | 1363.129 | 1380.612 | 1586.071 |
| 5 | 1358.777 | 1334.011 | 1327.764 | 1555.652 |
| 6 | 1349.695 | 1406.135 | 1366.775 | 1640.887 |
| 7 | 1328.342 | 1455.571 | 1315.328 | 1567.999 |

The full-page control cohort started with the original entry and the
Brave cohort started with Vox. Both alternated launch order and used the
unchanged 148-response replay and 750 ms settle from launch through the
completed document PNG. All captures matched the exact per-browser RGBA
references, 25 ordered posts, and five author-script response hashes.
Vox executed LibJS with JavaScriptCore uninitialized. All browser and
guard exits were zero. The deferred entry won four control pairs and
saved 1.175 ms at the paired median. Launch loads were 11.86–14.20
and the guard sampled 749,142,016 bytes at peak.

The same-executable repeat started with the deferred entry. Its
deferred/original times were 1328.413/1348.368, 1369.984/1330.206,
1492.589/1475.989, 1477.095/1466.433, 1463.314/1468.289,
1581.403/1661.487, and 1562.511/1559.816 ms. The deferred entry won
three pairs and took 2.694 ms longer at the paired median. Every
capture and exit passed. Launch loads were 13.17–14.09 and the guard
sampled 729,088,000 bytes at peak. The two cohorts leave the full-page
elapsed gain unresolved.

Vox won all seven Brave pairs. Its median paired elapsed ratio was
0.85272, or 14.73% less time, with a median paired lead of 227.928 ms.
The median shortfall against the 30% target was 236.341 ms. The slowest
Vox capture divided by the fastest Brave capture was 0.89212. Launch
loads were 11.93–15.14. The 3 GiB guard adopted all seven Brave roots
and sampled 1,121,517,568 bytes at peak.

## December 8 pseudo-element style preflight

The baseline reused the pinned 148-response archive with fresh browser
processes, private profiles and caches, and a 1024×768 document viewport
at 1×. OS caches stayed in place. The timed interval ran from launch
through the completed document PNG, including the 750 ms settle.
The 33-unit parallel Vox build verified at `e999c3290` had executable
SHA-256 `0739dd610555ff175dd88adbbaa46dec7932128c5558a100392deeac023a71a0`.

| Pair | Baseline Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1654.136 | 2119.732 |
| 2 | 1568.452 | 1786.047 |
| 3 | 1569.661 | 1741.160 |
| 4 | 1489.059 | 1758.790 |
| 5 | 1553.870 | 1841.735 |
| 6 | 1489.081 | 2144.416 |
| 7 | 1495.033 | 1934.385 |

The alternating cohort started with Brave. Its sixth Brave capture
differed from the exact reference by 2,537 pixels in the thumbnail at
(69, 364)–(138, 402). All browser exits were zero. The 3 GiB guard
adopted all seven Brave roots and exited 2 at 1,102,888,960 sampled
bytes. Launch loads were 32.71–59.58 on the 18-CPU host. The failed
reference invalidates the cohort.

Two instrumented baseline pairs toggled early image and background image
completions. All four captures passed and used three successful worker
parses for the same 280,793-, 587,640-, and 598,332-byte scripts. The
default runs consumed 14 and 12 buffered image responses, plus six
buffered background responses each. Default/control capture times were
3095.305/1945.608 and 1825.479/1792.886 ms. The longer default trace spent
1,469.6 ms of elapsed time in document installation with 366.0 ms of
main-thread CPU there. The 3 GiB diagnostic guard exited zero at
754,548,736 bytes. Early completion behavior was retained.

Commit `0aa1e4fe5` resolves the rule scope once for a pseudo-element
batch and skips empty state writes when no rule or existing record can
affect the pseudo. The focused regression deletes a rule that produced
`::before` and checks that its style and custom properties clear while
`::after` survives. The indexed pseudo suite passed under default GC,
`-gc none`, and `-prealloc -gc none`. The preallocated control
`VOX_RETAIN_REPEATED_PSEUDO_CANDIDATE_PREFLIGHT=1` passed too. The default-GC
generated-content and rule-deletion suites passed. All used V `5efa06d`,
`-cc clang`, `-enable-globals`, and `-memory-limit 10G` with zero guard exits.

Both policy arms used the production executable recorded in receipt
`20261208-141234-134ba0e6` with SHA-256
`09a631f75efe4c479b7d0ff33cb13c574994893ed61069fdc801b0ac9878b11b`.
The staged build used 33 parallel C units and includes the separate
LibJS cache checksum change `03c278879`. The build and smoke guards
exited zero at 9,181,364,224 and 40,304,640 sampled bytes. The native
libraries, worker, and Brave framework matched the baseline cohort.

Two instrumented pairs measured 102,691,543 and 102,995,020 main-thread
instructions in the optimized pseudo scope, compared with 104,372,299
and 104,848,352 in the control. The respective thread CPU durations were
13.923/14.677 and 14.868/15.147 ms, with 1,551/1,550 and 1,553/1,552
scopes. The capture times were 1668.106/1631.975 and 1575.566/1608.123 ms.
All four captures passed. The diagnostic guard exited zero at
757,809,152 bytes.

| Pair | Shared scope (ms) | Repeated scope (ms) | Shared scope, repeat (ms) | Repeated scope, repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1424.528 | 1526.357 | 1393.998 | 1352.819 |
| 2 | 1421.215 | 1423.434 | 1442.885 | 1354.049 |
| 3 | 1471.822 | 1417.658 | 1411.517 | 1459.547 |
| 4 | 1499.875 | 1439.945 | 1421.914 | 1433.475 |
| 5 | 1474.450 | 1392.145 | 1380.468 | 1392.915 |
| 6 | 1552.373 | 1428.617 | 1351.611 | 1352.248 |
| 7 | 1417.000 | 1424.678 | 1370.105 | 1377.120 |

The alternating cohorts started with the repeated scope and then with
the shared scope. The first cohort had a 54.164 ms median paired delay
and the second saved 7.016 ms at the paired median. Every capture
and exit passed. Launch loads ranged from 12.24 to 13.68 and the
3 GiB guards sampled 730,300,416 and 730,218,496 bytes at peak. The
whole-load timings did not show a repeatable gain.

| Pair | Updated Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1508.049 | 1868.501 |
| 2 | 1483.080 | 1767.791 |
| 3 | 1509.232 | 1666.819 |
| 4 | 1616.958 | 1665.508 |
| 5 | 1605.208 | 1753.361 |
| 6 | 1537.773 | 1687.786 |
| 7 | 1435.717 | 1791.882 |

This alternating Brave cohort started with Vox. The final Brave capture
differed from the reference by 1,834 pixels within the thumbnail at
(69, 261)–(138, 313). All seven Vox captures passed the exact RGBA,
post order, author-script hash, and LibJS runtime checks. All browser
exits were zero. The 3 GiB guard adopted all seven Brave roots and
exited 2 at 1,104,658,432 bytes. Launch loads were 12.21–13.04. The
failed pixel check invalidates the cohort. The last qualifying comparison
remains the 17.15% reduction reported below.

## December 8 DOM tag queries

Commit `ecae45d1d` skips light-tree branches that cannot match the tag
required by a selector. Live `getElementsByTagName()` collections use the
same subtree summary for unprefixed ASCII names. Exact matching still
checks tag case, namespaces and selector conditions. The tests cover
detached branches, moves between documents, shadow roots, and live
collections after insertion and removal. The focused CSS and collection
tests passed with V `5efa06d`, `-cc clang`, `-enable-globals` and
`-memory-limit 10G`, under default GC, `-gc none` and `-prealloc -gc none`.
Both also passed with the same-binary control
`VOX_RETAIN_UNPRUNED_TAG_QUERY_WALK=1`. The default-GC DOM smoke suite
passed. Compilation and runtime guards all exited zero.

The pre-change 33-unit parallel build at `8d599fd3b` had executable
SHA-256 `5fdf7e080fed0b3def12ba944bb70914306227cab32d63ec671fa3bf77a10170`
and production receipt `20261208-132948-ddc972a7`. Seven pairs alternated
launch order, starting with Brave. The timed interval ran from fresh
launch through the completed document PNG, including the same 750 ms
settle. The 148-response original-origin replay, 1024×768 viewport at
1×, fresh processes, private profiles and caches, and retained OS
caches matched the prior cohort. All captures passed exact per-browser
RGBA hashes, the 25 ordered posts, and the five archived author-script
hashes. Vox executed LibJS with JavaScriptCore uninitialized.

| Pair | Baseline Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1446.897 | 1815.682 |
| 2 | 1428.343 | 1733.016 |
| 3 | 1489.292 | 1727.933 |
| 4 | 1411.945 | 1680.485 |
| 5 | 1493.287 | 1691.507 |
| 6 | 1476.968 | 1741.091 |
| 7 | 1424.503 | 1754.484 |

Vox won all seven pairs with a paired median elapsed ratio of 0.84020
and a median paired lead of 268.540 ms. The median shortfall against a
30% reduction was 235.606 ms. One-minute launch loads ranged from 8.73
to 10.66 on the 18-CPU host. The 3 GiB guard adopted all seven Brave
roots and sampled a peak of 1,098,842,112 bytes. The guard and every
browser exited zero. Brave 158.1.100.62 and the replay matched the
identities below.

In a separate diagnostic on that build, disabling the initial background
image scan left the style construction counts essentially unchanged.
Defaults recorded 3,334 scopes in both runs and the controls recorded
3,335 and 3,331. Disabling load-frame throttling in a second diagnostic
also preserved the audited captures. The default trace recorded its first
throttle mark after the page was ready for capture in both runs. The
probes left both behaviors in place.
An earlier style diagnostic stopped at the first capture because its audit
configuration was missing. Its guard exited 1 at 740,737,024 bytes. The
corrected style and throttle diagnostics both exited zero.

Receipt `20261208-134536-e0c88d0b` verified the updated 33-unit parallel
build at `ecae45d1d`. Its executable SHA-256 was
`0ede5f2599258adbf8d7441722ed67e39487a42582dcad7c18674121bc4903ae`.
The 12 GiB build guard exited zero at 11,384,193,024 sampled bytes and
startup smoke passed. The build also includes the separate LibJS arena
root-scan change `a77ffd1b6`. The parallel compiler, packaged native
libraries, adblock worker, Brave executable, Brave framework, and all
replay inputs matched the baseline. The ready artifact was leased before
publication, then the same executable published to the canonical bundle.

Two instrumented pairs on that executable used the subtree summary in the
default run and disabled it in the control. The default runs measured
7,880,620 and 7,520,408 main-thread instructions in 87 and 81 independent
tag queries, respectively. The controls measured 42,518,076 and
42,539,201 instructions in 81 queries each. Summed thread CPU was
0.949 and 0.831 ms by default and 4.277 and 4.073 ms with the full walks.
These scopes measure the independent CSS queries. They exclude collection
traversal and the cost of maintaining the subtree summary. Capture times
were 1733.335/1458.655 and 1435.865/1440.086 ms. The diagnostic guard
exited zero at 752,009,216 bytes.

The unprofiled same-executable comparisons alternated launch order.
The first started with pruning enabled and the repeat started with the
full walk. All captures and exits passed.

| Pair | Pruned walk (ms) | Full walk (ms) | Pruned walk, repeat (ms) | Full walk, repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1288.667 | 1351.577 | 1281.380 | 1416.274 |
| 2 | 1497.375 | 1357.927 | 1240.927 | 1242.741 |
| 3 | 1498.216 | 1881.922 | 1403.006 | 1350.003 |
| 4 | 1684.448 | 1701.533 | 1463.818 | 1467.091 |
| 5 | 1684.625 | 1864.687 | 1401.051 | 1416.431 |
| 6 | 1493.193 | 1636.742 | 1389.485 | 1396.005 |
| 7 | 1487.357 | 1494.103 | 1417.209 | 1402.480 |

Pruning won six pairs in the first cohort and five in the repeat. The
median paired savings were 62.910 and 3.274 ms. Launch loads were
13.57–31.13 and 14.68–15.79, with guard peaks of 750,534,656 and
747,962,368 bytes. The timing spread leaves the whole-load gain unresolved.

The Brave cohort used the same fixed capture scope and started with Brave.

| Pair | Updated Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1383.408 | 1648.216 |
| 2 | 1368.009 | 1586.108 |
| 3 | 1307.526 | 1601.163 |
| 4 | 1321.552 | 1630.617 |
| 5 | 1303.960 | 1634.158 |
| 6 | 1330.688 | 1559.127 |
| 7 | 1336.724 | 1722.040 |

Every exact pixel, ordered-post, script hash and runtime check passed.
Vox won all seven pairs. The paired median ratio was 0.81661, or 18.34%
less time, with a 293.637 ms median paired lead. The median shortfall
against 30% less time was 186.712 ms. The slowest Vox capture divided
by the fastest Brave capture was 0.88730. Launch loads were 20.66–27.02.
All browser exits and the 3 GiB guard exit were zero. The guard adopted
all seven Brave roots and sampled a peak of 1,190,445,056 bytes.

### Selectors with combinators

Commit `7b2218898` applies the same subtree summary to general DOM
queries when every selector alternative has a required ASCII tag on its
rightmost compound. The exact matcher still resolves ancestor and sibling
relations, namespaces, and pseudo-classes in the original scope. The
focused tests compare the bucketed walk with the full DOM walk in standards
and quirks modes, including scoped selectors, qualified names, and groups
whose tagless alternatives require a full walk. They passed with V
`5efa06d`, `-enable-globals` and `-memory-limit 10G` under default GC,
`-gc none`, and `-prealloc -gc none`. The independent-query suite passed
again in default GC. The follow-up control
`VOX_RETAIN_UNPRUNED_GENERAL_TAG_QUERY_WALK=1` also passed in default GC
and preallocation. Compilation and runtime guards exited zero.

Receipt `20261208-135455-20d5010d` verified the updated 33-unit parallel
build at `7b2218898`, with startup smoke passing and executable SHA-256
`218aab4ec32a94035ccc858142ff3687bf21e67be9e08ce59b2d708eca1aa754`.
This build includes `456bd2531`, which restores the previous LibJS arena
root scan. The same-executable control toggles only general tag pruning.
The measured browser and fixture inputs kept their previous hashes
except for Vox's executable. The production build and smoke guards exited
zero at 11,137,515,520 and 56,639,488 sampled bytes.

The two instrumented pairs recorded 35 general tag queries in each arm.
With pruning they used 3,244,626 and 3,243,211 main-thread instructions,
down from 8,333,046 and 8,295,325 with the full walks. Thread CPU was
0.503 and 0.379 ms with pruning, compared with 1.229 and 1.065 ms. The
capture times were 1771.930/1766.192 and 1504.822/1601.952 ms. The 3 GiB
diagnostic guard exited zero at 754,843,648 bytes.

| Pair | Pruned walk (ms) | Full walk (ms) | Updated Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1342.338 | 1406.352 | 1400.429 | 1672.048 |
| 2 | 1411.603 | 1407.370 | 1401.499 | 1691.582 |
| 3 | 1357.301 | 1381.858 | 1412.566 | 1692.736 |
| 4 | 1325.078 | 1360.825 | 1411.928 | 1702.581 |
| 5 | 1445.617 | 1491.206 | 1355.779 | 1800.720 |
| 6 | 1483.111 | 1401.044 | 1405.551 | 1771.729 |
| 7 | 1409.258 | 1409.538 | 1406.215 | 1720.816 |

Both unprofiled cohorts alternated launch order. The control cohort
began with the full walk and the Brave cohort began with Vox. Pruning
won five control pairs with a median paired saving of 24.557 ms. Launch
loads were 17.12–21.33 and the guard sampled a peak of 730,955,776 bytes.
Vox won all seven Brave pairs. Its paired median elapsed ratio was
0.82851, or 17.15% less time, and its median paired lead was 290.653 ms.
It finished 217.392 ms short of the 30% target at the paired median.
The slowest Vox capture divided by the fastest Brave capture was 0.84481.
Launch loads were 13.97–16.79. All captures passed the same reference,
25-post, five-script and LibJS runtime checks. Every browser and guard
exited zero. The cross-browser guard adopted all seven Brave roots and
sampled a peak of 1,099,415,552 bytes.

The repeat on the same executable started with the pruned walk. Its
pruned/full capture times were 1446.360/1346.385, 1484.883/1376.180,
1410.769/1406.868, 1412.692/1380.408, 1416.291/1420.397,
1346.734/1345.907, and 1341.774/1325.211 ms. Pruning won one pair and
had a median paired delay of 16.563 ms. At launch loads of 26.27–36.29,
all captures and exits passed and the guard sampled 729,874,432 bytes.
The two control cohorts show no repeatable whole-load gain.

### Native startup probe

A separate instrumented run of the same build timed two AppKit window
initializations and Metal device creation. The first titled window took
56.120 and 40.630 ms. The second, borderless window took 2.736 and
2.749 ms. The startup Metal device calls took 0.369
and 0.137 ms. Four captures passed, with instrumented/control capture
times of 2377.812/2118.957 and 2059.559/1837.381 ms. The guard exited
zero at 755,531,776 bytes. The probe SHA-256 was
`fe357161e282a5d359bab8721d1046914998a0f610a9a3d9959def9a74d1e548`.

## December 8 HTTP cache publication

Commit `e2ddc9ac9` stages the body and four metadata files for each
resource before entering the request scope's cancellation lock. The
existing entry remains readable during preparation. Under the lock,
the writer publishes the verified receipt after moving the other files
into place. A cancelled request disposes of the temporary files without
changing the published entry. The disk schema and reader checks are
unchanged. `VOX_SERIAL_RESOURCE_CACHE_PUBLICATION=1` keeps preparation
inside the lock on the same executable.

The `cachepolicy/disk_test.v` suite passed with V `5efa06d`, `-cc clang`,
`-enable-globals` and `-memory-limit 10G`, in default GC, `-gc none`, and
`-prealloc -gc none`. Its regressions cover staged visibility, abandonment,
repeated publication, and competing writers. The 3 GiB guards exited zero
at 223,838,208, 223,543,296, and 223,772,672 bytes respectively. The
default-GC browser cache suite passed with the staged graphics and HTTP
modules, including cancellation and an active `no-store` replacement.
Its combined compiler and runtime guard exited zero at 5,493,932,032 bytes.

A standalone production/preallocation probe wrote all 45 distinct
subresource bodies served in the baseline trace, 2,120,924 bytes in
total. Sixteen workers shared one lock and wrote into a fresh directory
on each trial. The same staged writer ran with preparation outside and
inside the lock, alternating order for seven pairs. Every result was
read back and checked for the exact URL and body. Compilation and run
guards exited zero at 514,031,616 and 49,233,920 bytes.

| Pair | Preparation outside lock (ms) | Preparation inside lock (ms) |
| ---: | ---: | ---: |
| 1 | 40.295 | 61.384 |
| 2 | 40.209 | 61.312 |
| 3 | 43.987 | 51.544 |
| 4 | 39.622 | 58.707 |
| 5 | 42.289 | 59.308 |
| 6 | 43.869 | 62.906 |
| 7 | 43.529 | 75.398 |

The paired median elapsed ratio was 0.67491, with a 19.085 ms median
paired saving. The probe includes spawning and joining the workers.
It measures cache publication with all workers contending for one lock.

The pre-change production control ran seven alternating pairs, starting
with Brave. The same archived 148-response replay, 25 ordered posts,
five author-script hashes, fresh browser processes and private caches,
1024×768 viewport at 1×, and fixed 750 ms settle were used. The timed
interval ran from launch through completed document PNG. OS caches stayed
in place. All browser exits, exact per-engine RGBA checks, and runtime
audits passed. Vox executed LibJS with JavaScriptCore uninitialized.

| Pair | Baseline Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1867.059 | 2131.805 |
| 2 | 1782.425 | 2036.147 |
| 3 | 1723.305 | 2026.155 |
| 4 | 1692.333 | 1965.441 |
| 5 | 1767.423 | 2012.893 |
| 6 | 1885.726 | 2090.404 |
| 7 | 2139.845 | 2013.679 |

Vox won six pairs and took 12.42% less time at the paired median.
The median paired shortfall against a 30% reduction was 358.398 ms.
One-minute launch loads were 101.90–113.20 on the 18-CPU host. The
3 GiB guard adopted all seven Brave roots, exited zero and sampled
1,111,310,336 bytes at peak. The baseline 33-unit parallel C build was
verified at `c5da26b66`, with executable SHA-256
`8f683e2138b09118703f40020a03423d4586b346336e17e141f2640d7c6baeaa`.
A separate instrumented baseline pair passed at 1939.669 and 1835.978 ms.
Its guard exited zero at 751,157,248 bytes.

The repeat on the same baseline build started with Vox. Its Vox/Brave
times were 1896.589/2054.905, 1659.796/1947.516, 1726.086/1992.780,
1646.703/1951.272, 1689.599/2030.261, 1771.672/1992.208, and
1728.102/2097.889 ms. Every capture and exit passed. Vox won all seven
pairs and took 14.77% less time at the paired median, 296.535 ms short
of the target. At launch loads of 39.46–65.57, the guard adopted all
seven Brave roots and sampled a peak of 1,117,323,264 bytes.

### Production browser checks

Receipt `20261208-132109-9bc96622` published a 33-unit parallel C build
verified at `e2ddc9ac9`, including the separate LibJS change `b1f119a01`.
Startup smoke passed. The executable SHA-256 was
`5b0cda7e9e296fcac4db89146cf09dfb21af6354fa7d48a7f9a850f9b04ecf03`.
The parallel compiler hash was
`16a675081c1a489b98de207bcfab9ff58989cdbe20ef16dfa62a04a2efbc4d51`,
changed from `491308ffbb67fb1bda5b5660c8d8836feb83fcd94d665eb7749ecc251c374031`
in the baseline. Brave, the replay, and the bundled libraries and adblock
worker retained their identities.

All four instrumented captures published 40 resource receipts with
unchanged audited results. Summing the durations of all lock holds gave
35.463 and 22.390 ms with preparation outside the lock, compared with
79.000 and 55.633 ms with preparation inside it. The corresponding
capture times were 1840.606/1782.315 and 1545.641/1620.609 ms. The sums
measure the lock holds across workers. The diagnostic guard exited zero
at 751,337,472 bytes with launch loads of 46.75–49.16.

In the first seven unprofiled pairs on that executable, outside/inside
capture times were 1519.815/1424.836, 1573.231/1431.518,
1494.060/1496.816, 1503.811/1511.805, 1484.608/1495.290,
1716.700/1707.122, and 1590.459/1542.942 ms. The default path won three
pairs and had a median paired delay of 9.578 ms. All captures and exits
passed. At launch loads of 32.75–43.64, the 3 GiB guard sampled a peak of
731,611,136 bytes.

The reverse-order repeat used the same executable. Outside/inside
times were 1499.533/1498.679, 1475.848/1421.595, 1421.629/1526.981,
1404.457/1416.902, 1386.796/1404.840, 1349.449/1411.574, and
1584.462/1431.207 ms. The default path won four pairs, saving 12.445 ms
at the paired median. All captures and exits passed. Launch loads were
18.79–24.06, and the guard sampled a peak of 731,021,312 bytes. The two
same-executable cohorts leave the whole-page effect unresolved.

| Pair | Updated Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1636.947 | 1779.329 |
| 2 | 1575.639 | 1758.387 |
| 3 | 1666.280 | 1789.159 |
| 4 | 1414.872 | 1675.545 |
| 5 | 1461.179 | 1678.082 |
| 6 | 1560.596 | 1651.442 |
| 7 | 1621.844 | 1835.142 |

Vox won all seven pairs, with a paired median elapsed ratio of 0.89607
and a paired median lead of 182.748 ms. It remained 344.768 ms short of
the 30% target. The slowest Vox capture divided by the fastest Brave
capture was 1.00898. Every exact RGBA, content, script, runtime, and
temporary-file check passed. The browser and guard exits were zero, and
the guard adopted all seven Brave roots and sampled 1,105,477,632 bytes
at peak. Launch load ranged from 24.33 to 31.73.

## December 8 CSS animation traversal

Commit `7f6eda8ed` lets style recomputation skip shadow-including branches
with no CSS animation targets when `display` changes. The focused test
covers cancellation and restart, transferring a shadow root, and moving
an animation target into a previously unmarked light-DOM branch. It passed
with V `5efa06d`, `-enable-globals` and `-memory-limit 10G` with default GC
and with `-cc clang -prealloc -gc none` and `-cc clang -gc none`. The
guards exited zero and sampled peaks of 1,014,284,288, 1,010,663,424, and
998,604,800 bytes respectively.

On the published executable, one instrumented pair entered the display
animation scope 1,306 times per arm. The optimized traversal recorded
20,346,202 main-thread instructions in that scope, 5.33% below the
21,491,536 recorded with `VOX_RETAIN_FULL_DISPLAY_ANIMATION_WALK=1`.
Thread CPU in the scope was 1.912 ms versus 2.563 ms, including probe
overhead. The instrumented captures took 1805.687 and 1786.454 ms.
On the earlier executable at `e711f4281`, a separate instrumented pair
took 2884.634 and 2199.699 ms at one-minute launch loads of 209.33–212.05.
An initial attempt in that probe stopped after the first browser exited
zero because its output audit was misconfigured. That guard exited 1.

The unprofiled CSS control and cross-browser cohorts used the December 8
baseline's 148-response original-origin replay and 1024×768 viewport at
1×. Browser processes, profiles and caches were fresh,
while OS caches stayed in place. The launch-to-complete-PNG interval
included the existing 750 ms settle. Each pair alternated launch order.
The control cohort started with optimized Vox and the Brave cohort started
with Brave.

| Pair | Pruned walk (ms) | Full walk (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1668.201 | 1711.344 | 1934.326 | 1964.875 |
| 2 | 1647.612 | 1706.260 | 1721.561 | 1883.347 |
| 3 | 1657.865 | 1658.663 | 1685.267 | 1934.416 |
| 4 | 1615.715 | 1613.025 | 1625.116 | 1897.023 |
| 5 | 1676.050 | 1602.979 | 1673.557 | 1810.148 |
| 6 | 1677.861 | 1594.050 | 1622.710 | 2082.910 |
| 7 | 1627.307 | 1645.374 | 1754.885 | 1915.817 |

Pruning finished earlier in four paired controls with a median paired
saving of 0.799 ms. In the cross-browser cohort Vox won all seven pairs
with a median paired elapsed ratio of 0.91410, or 8.59% less time, and was
403.219 ms short of the 30% target at the paired median. The slowest Vox
capture divided by the fastest Brave capture was 1.06860. These timings
leave the whole-load effect of the CSS change unresolved.

Both cohorts and the CSS diagnostic passed the existing exact per-engine
RGBA references, 25 ordered posts, five author-script hashes, and runtime
checks. Vox executed LibJS with JavaScriptCore uninitialized. All browser
and guard exits were zero.
The 3 GiB guards sampled peaks of 729,579,520 and 1,095,041,024 bytes,
and 743,276,544 bytes for the diagnostic. The Brave guard adopted all
seven browser roots. One-minute launch loads were 121.38–131.34 for the
CSS control and 127.87–141.20 for Brave on the 18-CPU host.

Receipt `20261208-125314-70934a30` verified a 33-unit parallel production
build at `7c939b0ba`, with dirty inputs, a passing startup smoke and
executable SHA-256
`e00703c9ceba1db51537b8000b1319b0ea2af5c93a74a73d1e6b990230368009`.
The adblock worker SHA-256 was `296ed9864d5c0301632132c95794e86484af457600e3073f4df09cfed2f3ce1f`.
Brave 158.1.100.62 and its Chromium framework used the same executable
and framework hashes as the baseline below. The manifest and all
replayed resources were unchanged.

That executable also included a candidate that delayed initial layout by
up to 16 ms when an unfinished head script could make progress. Focused
frame layout tests with the staged graphics and HTTP modules passed in
default GC and preallocation. The compilation guards exited zero at
6,514,294,784 and 6,285,639,680 bytes. The separate preallocated runtime
guard exited zero at 123,977,728 bytes. The three instrumented replay
pairs all passed with enabled/control capture times of 1833.123/1789.874,
1764.061/1717.811 and 1872.611/1773.975 ms. None entered the candidate
path. The diagnostic guard exited zero at 755,318,784 bytes. Commit
`d5213dd49` reverted the scheduling change.

### Production after the scheduling revert

Receipt `20261208-130007-065045e7` published the 33-unit parallel build
verified at `0cc92e28c`, which includes a separate LibJS branch change.
The executable SHA-256 was
`629ac8365898f8cb0b14d98cdaf282df95d8e7f34489d8fa1c22e9bee27e240b`.
Startup smoke passed. Brave, the replay, Vox's adblock worker, and the
bundled AVIF and LibJS libraries retained their pinned hashes.

An attempt with this executable under the staging lease was interrupted
by SIGKILL in the third pair. The five completed captures passed. In
Vox/Brave order their times were 1931.912/1927.772, 1666.603/1935.925,
and 1783.423 ms for Vox alone. The guard reported child exit 137 and a
peak of 926,662,656 bytes, below its limit.

The first canonical-bundle cohort completed all captures and audits,
with zero browser exits and all seven Brave roots adopted. The runner
exited zero. The guard exited 125 with `remaining_children` and a peak
of 1,089,208,320 bytes, invalidating that cohort. The observed paired
median ratio was 0.88023 at launch loads of 138.99–149.13.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1828.807 | 2119.117 |
| 2 | 1839.511 | 1992.663 |
| 3 | 1920.999 | 2129.101 |
| 4 | 1648.968 | 1909.935 |
| 5 | 1670.374 | 1961.908 |
| 6 | 1854.706 | 1897.797 |
| 7 | 1620.084 | 1840.519 |

The next cohort started with Brave and checked that the observed owned
Brave processes exited after each capture. This happened after the
timed endpoint. All 14 captures and audits passed. The guard adopted
the seven Brave roots and exited zero at 1,101,250,560 sampled peak
bytes. All browser exits were zero. Launch loads were 97.04–129.42.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1729.394 | 2050.371 |
| 2 | 1658.070 | 1877.942 |
| 3 | 1647.243 | 1955.232 |
| 4 | 1609.570 | 1866.884 |
| 5 | 1643.533 | 1920.777 |
| 6 | 1683.752 | 1936.455 |
| 7 | 1624.880 | 1875.341 |

Vox won all seven pairs and had a paired median elapsed ratio of
0.86217, or 13.78% less time, with a paired median lead of 257.314 ms.
It remained 302.752 ms short of the 30% target at the paired median.
The slowest Vox capture divided by the fastest Brave capture was
0.92635. This measures the archived listing on the pinned build.

## December 8 cold baseline for the 30% target

Seven alternating pairs used the 148-response replay at the original URL,
fresh processes and private profiles and caches, a 1024×768 document
viewport at 1×, and 750 ms of settling. OS caches stayed in place. The
measured interval started at fresh launch and ended when the complete
document PNG was available. Every run matched its browser's existing
exact RGBA reference and passed the 25-post identity and five author-script
hash checks. The Vox audit
confirmed that LibJS executed and JavaScriptCore stayed uninitialized.
The 3 GiB guard adopted all seven Brave roots and observed a peak of
1,098,842,112 bytes. The guard and all browser processes exited zero.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1791.100 | 2206.476 |
| 2 | 1759.523 | 1979.600 |
| 3 | 1705.932 | 1945.184 |
| 4 | 1693.267 | 1955.225 |
| 5 | 1661.095 | 2069.393 |
| 6 | 1720.727 | 1965.574 |
| 7 | 1799.541 | 2026.977 |

Vox won all seven pairs. The median paired elapsed ratio was 0.87543,
or 12.46% less time. The median paired lead was 244.847 ms and the
median paired shortfall against 30% less time was 344.304 ms. One-minute
launch loads ranged from 49.85 to 93.61 on the 18-CPU host. A separate
unsigned-in direct visit ended at the Reddit sign-in page.

The Vox executable from the successful 33-unit parallel production build
at `499768e99` had SHA-256
`0d00934e91e8812e6c871555a7776cf3f6ab589d6b999d477034181f54dd6e75`.
Its verified inputs were marked dirty in the build receipt. Brave
158.1.100.62 reported Chromium 158.0.8127.108. Its executable and
framework SHA-256 hashes were
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3` and
`356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`.
The manifest SHA-256 was
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.

The separate stage traces recorded 167 and 194 ms for document parsing
and 199 and 222 ms for the initial style and layout pipeline. The
instrumented captures were 1747.534/1747.772 and 2011.627/1887.162 ms
in two repeat pairs. In a separate instrumented code-cache probe, Vox
with the bytecode cache enabled and disabled captured at
2221.337/1931.519, 1922.557/2177.201, and 2098.633/1829.290 ms. The
same three large bundles adopted worker-prepared syntax in both modes.
All diagnostic captures passed. The 3 GiB guards exited zero and peaked
at 750,796,800 and 720,633,856 bytes respectively. The probes leave the
elapsed effect of the cache unresolved under the observed contention.

Commit `a112635ce` batches literal quoted HTML attribute text for both
the lookahead tokenizer and the live document parser, retaining the
ordinary tokenizer's full source-position history. Its focused suite
passed with V `5efa06d`, `-enable-globals`, and `-memory-limit 10G`
under default GC and `-prealloc -gc none`. The guards exited zero at
2,749,988,864 and 2,404,024,320 bytes respectively.
In a standalone lookahead probe on the archived HTML, each arm counted
1,545 start tags and 247,980 bytes of attribute values. Switching off the
bulk path with `VOX_DISABLE_QUOTED_ATTRIBUTE_RUNS=1` in the same executable
gave the following mean milliseconds per scan over 16 scans per launch.

| Pair | Bulk (ms) | Scalar (ms) |
| ---: | ---: | ---: |
| 1 | 37.855 | 51.369 |
| 2 | 54.303 | 58.026 |
| 3 | 53.889 | 86.116 |
| 4 | 44.481 | 71.471 |
| 5 | 55.280 | 61.710 |
| 6 | 48.326 | 58.675 |
| 7 | 52.232 | 71.099 |

The paired median scan time fell 26.31%. The probe used V `5efa06d`
with default GC. One-minute load ranged from 43.63 to 47.54, and the
3 GiB run guard exited zero at 83,116,032 bytes. This probe measured
tokenization of the listing's HTML bytes within each process. In a repeat
with `-prod -prealloc -gc none` and a scratch arena per scan, the bulk
path won all seven pairs with a paired median ratio of 0.73397. The
tag and attribute counts agreed, one-minute load ranged from 46.69 to
50.96, and the guard exited zero at 110,428,160 bytes.

Commit `b63af74af` decodes a response sniffed as UTF-8 directly into
the UTF-8 string used by navigation. The focused navigation suite passed
with the same compiler and flags plus the staged graphics and HTTP
modules. It compared the direct result with the public TextDecoder for
multibyte text, embedded NUL, malformed sequences, and competing byte-order
marks and charset declarations. The guard exited zero at 5,845,745,664
bytes. A second run with `-prealloc -gc none` exited zero at
5,643,354,112 bytes. The first compile without the staged graphics
module stopped at two missing shader-library functions and executed
no tests.

A standalone decoder probe first compared the complete decoded strings
for the archived 370,202-byte HTML body. Across seven alternating pairs
of 96 decodes per launch, the direct path took a median 0.142 ms per
decode and the UTF-16 projection took 26.622 ms with default GC. The
median paired ratio was 0.00548. One-minute load ranged from 70.65 to
76.24. The guard exited zero at 63,668,224 bytes. This probe measured
only decoding of the in-memory response bytes.

The same decoder probe with `-prod -prealloc -gc none` opened and
retired a scratch arena per decode. The medians were 0.028 ms direct
and 3.090 ms through UTF-16, with a paired ratio of 0.00879 across
seven pairs. One-minute load ranged from 180.26 to 182.55. The guard
exited zero at 69,484,544 bytes.

A later single-C-unit baseline requested at `08761f3e3` verified its
compiled inputs at `ab2fa06b5` and used executable SHA-256
`5835308894c1d6fd76d9266e7b7a3810da458447fda43ec22c66e8345fc88317`.
The browser timings are diagnostic because Brave's pair-two capture
differed from its pixel reference and the guard was given the wrong
Brave PID registry path. All browser exits were zero. The runner and
guard returned 2, with a sampled peak of 704,069,632 bytes. One-minute
launch load ranged from 60.15 to 73.03.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1809.567 | 2450.029 |
| 2 | 1717.206 | 2178.352 |
| 3 | 1953.672 | 2232.410 |
| 4 | 1699.954 | 2219.759 |
| 5 | 1738.223 | 2249.719 |
| 6 | 1938.065 | 2236.604 |
| 7 | 1656.807 | 2355.280 |

The observed paired median ratio was 0.77264, 163.420 ms short of the
30% target at the paired median.

The same single-unit executable also checked the existing short ASCII
shaping and per-range wait options together. The stage trace confirmed
61 consumed worker shapes with the options and 33 in the control, and
the captures took 1977.530 and 2134.219 ms respectively. In seven
unprofiled pairs, the enabled/control times were 1806.322/1688.059,
1642.642/1687.019, 1914.406/1753.514, 1788.175/1635.555,
1686.223/1978.199, 1610.843/1648.107, and 1846.597/1765.888 ms.
The options won three pairs and had a median paired delay of 80.709 ms.
All 16 captures passed, with zero browser and guard exits. The two
guards peaked at 712,048,640 and 742,440,960 bytes respectively.

Seven additional pairs on that executable disabled eager native-cache
startup with `VOX_LIBJS_NATIVE_CACHE_EAGER_STARTUP=0`. The disabled/default
times were 1780.638/1769.019, 1850.021/1934.250, 1720.456/1736.328,
1811.076/1568.940, 1621.928/1656.235, 1544.216/1645.822, and
1904.240/1865.210 ms. Disabling won four pairs with a median paired lead
of 15.872 ms. All 14 captures and exits passed, and the guard peaked at
700,874,752 bytes. The mixed timing results leave the existing policy
in place.

Two stack-sampling launches also passed at 2058.530 and 2077.910 ms.
Both `sample` processes exited zero and produced reports with empty
call graphs. The run supplied no stack attribution. The guard exited
zero at 776,634,368 bytes.

### Browser comparison after the parser changes

Production receipt `20261208-120029-61b36259` verified both changes at
`b63af74af` and passed build and headless smoke. The requested parallel
build fell back to a single C unit because the compiler lacked native-header
splitting support. The executable SHA-256 was
`460e6bf045cea69173d96dd256c29ff013c0edc1784744d787cc0f91c4989745`.

| Pair | Vox (ms) | Brave (ms) | Both changes enabled (ms) | Both disabled (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1904.045 | 2366.217 | 1780.154 | 1779.851 |
| 2 | 1845.804 | 2161.728 | 1838.658 | 1865.136 |
| 3 | 2089.204 | 2165.788 | 1879.586 | 1831.436 |
| 4 | 1859.265 | 2018.356 | 1826.813 | 1897.993 |
| 5 | 1733.629 | 2579.595 | 1957.997 | 1767.516 |
| 6 | 1858.493 | 2238.185 | 1892.890 | 1728.848 |
| 7 | 1814.529 | 2107.187 | 1783.146 | 1770.587 |

Vox with LibJS won all seven Brave pairs with a paired median ratio of
0.85386, or 14.61% less elapsed time. Its median paired lead was
315.923 ms and its paired median shortfall against the 30% target was
332.595 ms. The slowest Vox capture divided by the fastest Brave
capture was 1.03510. All captures passed the existing content, script,
runtime, and exact-pixel audits. All browser and guard exits were zero.
The Brave guard adopted seven roots and sampled a peak of
1,042,382,848 bytes. One-minute launch loads were 75.39–83.45.

The two parser controls on the same executable restored scalar quoted
attribute scanning and the original UTF-16 projection. With both changes
enabled, two of seven pairs finished earlier and the median paired delay
was 12.560 ms. The replay server's median paired delay from the main
document request to the first stylesheet request fell 0.613 ms. All
captures and exits passed. The guard sampled 727,220,224 bytes at peak.
One-minute launch loads were 80.11–82.11.

The reverse-order repeat used the same executable and ran the same
two controls. Enabled/disabled times were 1711.871/1860.925,
1817.942/1635.397, 1657.289/1724.932, 1626.214/1612.953,
1753.897/1711.435, 1660.123/1565.821, and 1557.412/1588.104 ms.
The enabled arm won three pairs with a median paired delay of 13.261 ms.
The delay from the main request to the first stylesheet request fell by
a paired median of 5.644 ms. The browser and guard exits were zero, all
captures passed, and the guard sampled 704,888,832 bytes at peak. The
launch loads were 79.58–86.59. The two cohorts leave any end-to-end
improvement from the parser changes unverified.

A separate unsigned-in live launch of this executable ended at Reddit's
sign-in page. The page reported complete readiness with the title
`Welcome to Reddit` and zero listing posts. The browser and 3 GiB guard
exited zero. Peak sampled RSS was 207,257,600 bytes.

The decoder-only control on this single-unit executable gave enabled/disabled
times of 1653.273/1549.319, 1625.509/1559.160, 1561.174/1578.919,
1626.244/1577.903, 1591.333/1646.957, 1587.735/1746.655, and
1734.038/1832.119 ms. Direct decoding won four pairs with a median paired
lead of 17.745 ms. All captures and exits passed. The guard peaked at
730,808,320 bytes and one-minute launch loads ranged from 109.69 to 117.52.

The shared build then published receipt `20261208-122356-3d78b0a9` at
`e711f4281` with the restored 33-unit parallel C build and both parser
changes. Its executable SHA-256 was
`ff6659069f70f173c83006f97ded06b8e087a92875d634195df2d0052323f4a5`.
The tokenizer-only control on this executable gave enabled/disabled times
of 1693.989/1929.093, 1684.198/2074.848, 2144.646/2022.975,
1848.516/2001.528, 1809.692/1888.747, 1850.876/1887.453, and
1737.526/1858.031 ms. Bulk scanning won six pairs with a median paired
lead of 120.505 ms. All captures and exits passed. The guard peaked at
729,677,824 bytes and one-minute launch loads ranged from 122.33 to 156.15.
Launch-to-PNG variations under contention were substantially larger than
the tokenizer-only probe's per-scan differences.

This parallel build passed its startup smoke and ran a separate
seven-pair Brave cohort in reverse launch order. The scope and reference
pixels from the baseline were kept.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1718.173 | 2111.216 |
| 2 | 1713.123 | 2054.979 |
| 3 | 1805.559 | 2173.552 |
| 4 | 1729.450 | 2045.044 |
| 5 | 1821.376 | 2123.529 |
| 6 | 1828.493 | 2144.057 |
| 7 | 1864.119 | 2061.760 |

The paired median ratio was 0.84568, or 15.43% less elapsed time.
Vox won all seven pairs, with a median paired lead of 315.594 ms
and a median paired shortfall of 297.919 ms against the 30% target.
The slowest Vox capture divided by the fastest Brave capture was
0.91153. All pixel, content, script, and runtime checks passed, all
browser and guard exits were zero, and the Brave guard adopted all
seven roots and peaked at 1,029,570,560 bytes. One-minute launch load
ranged from 137.54 to 152.99. The parallel compiler SHA-256 changed
from `42ede0a0685ea5285ca4ec46e03230099f1d258bdcb336f29ebb1c4dbc0ccc76`
at the baseline to
`491308ffbb67fb1bda5b5660c8d8836feb83fcd94d665eb7749ecc251c374031`.

## Selective telemetry suppression

Commit `91fc26ce1` suppresses two startup telemetry entry points after
the reviewed Old Reddit core bundle runs. It leaves the callable analytics
API available and prevents the cookie-name monitor from starting. It
requires an HTTPS `old.reddit.com` subreddit listing, enabled adblocking,
the exact `reddit.en.nBLA_HYpm1I.js` URL, and exact SHA-256
`6c85e8559258a34ccd04121ebbf4cde2de609d37a3c47aa89a5ec69faf3c4f3e`.
The original bytes still use ordinary fetch, preload, parse, and cache
paths. All five external bundles remain available, including the video
player, spoiler widget, and consent code. The legacy event path and
voting transport keep their existing behavior. Both archived telemetry
collectors name `/api/vote`, so a rule against that URL would also risk
blocking votes. `VOX_DISABLE_OLD_REDDIT_LISTING_TELEMETRY_POLICY=1`
restores the original collectors on a fresh launch.

Focused preallocation tests passed in LibJS and JavaScriptCore with V
`a140ebf0`, `-enable-globals`, and `-memory-limit 10G`. The 33-unit C
production build and smoke passed in receipt `20261204-040549-0f28ca72`.
The executable SHA-256 was
`683d37865204f4846672e6233c6b7f09e397f889748133a20d012bbeb8b33ab3`.
Two separate diagnostic pairs confirmed one policy activation per enabled
load and zero with the control. Their enabled/control times were
1404.042/1948.305 and 1416.061/1520.750 ms. A separate interaction probe
called the actual analytics method on the archived listing. It observed
zero writes to the event array and zero calls to the downstream transport
stub with the policy, compared with one of each in the control. Both arms
retained all 25 posts, an existing post-link destination, and callable access and
spoiler setup, with zero JavaScript diagnostics. The two guards exited
zero at 755,679,232 and 411,500,544 bytes respectively.

| Pair | Enabled (ms) | Control (ms) | Repeat enabled (ms) | Repeat control (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1323.261 | 1279.448 | 1822.118 | 1795.964 | 1472.741 | 1813.373 |
| 2 | 1377.318 | 1809.342 | 1496.391 | 1653.237 | 1517.197 | 1867.268 |
| 3 | 1394.690 | 1471.509 | 1651.905 | 1510.745 | 1534.439 | 1809.417 |
| 4 | 1274.721 | 1353.154 | 1507.564 | 1887.199 | 1514.831 | 1793.947 |
| 5 | 1819.189 | 1430.092 | 1418.091 | 1393.351 | 1503.263 | 1660.361 |
| 6 | 1439.705 | 1415.814 | 1568.515 | 1518.235 | 1617.614 | 1696.077 |
| 7 | 1432.186 | 1420.951 | 1465.183 | 1578.214 | 1492.388 | 2059.244 |

Both same-binary cohorts won three of seven pairs with the policy. The
median paired delays were 11.235 and 24.740 ms. The timings give
no repeatable speedup from suppressing telemetry. The full build won all
seven Brave pairs, with a paired median ratio of 0.844 and 15.56% less
elapsed time. It was 79.674 ms short of the 20% target at the paired median.
All captures passed the same 148-response replay, exact original RGBA
references, script hashes, LibJS and archived content checks. One-minute
launch loads were 15.16–16.74, 15.77–17.67, and 14.13–18.36 in table order
on the 18-CPU host. All browser and guard exits were zero. The guards
peaked at 760,840,192, 760,102,912, and 1,202,536,448 bytes. The Brave
guard adopted all seven roots. A fresh direct live request redirected to
Reddit sign-in and returned HTTP 403.

## Tokenizing speculative resource scans

Commit `db437774b` lets resource lookahead omit tokenizer source positions.
The active parser still records locations, and the lookahead uses the same
token and attribute values. The resource discovery suite passed with default
GC, `-gc none`, and browser preallocation, including the preallocation
control `VOX_KEEP_RESOURCE_DISCOVERY_POSITIONS=1`. The test directly checks
stylesheet URLs after newline normalization and character-reference decoding,
and verifies positions on the normal tokenizer. The earlier HTML-module
compile attempts hit the 12 GiB guard. The successful checks ran through the
browser resource suite with V `a140ebf0`, `-enable-globals`, and
`-memory-limit 10G`.

Production receipt `20261204-024218-9ceb60ee` verified the 33-unit C
executable at `4884f95e1`, SHA-256
`65672d4f0e67fae2babf0e1d352bfd0ea3a7114ce8fb7d9a06998ace377bd1a1`.
The production build and smoke exited zero. In two instrumented
pairs, the first stylesheet request reached the replay server 60.550
and 43.750 ms after the main request without positions, compared with
51.986 and 55.733 ms in the control. The respective capture times were
1942.681/2039.431 and 1943.803/2009.990 ms. All four passed and the guard
exited zero at 792,969,216 bytes. Launch load ranged from 81.08 to 84.20.

| Pair | Without positions (ms) | With positions (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1887.489 | 2177.108 | 1601.428 | 2093.204 |
| 2 | 1979.942 | 1948.964 | 2241.700 | 1953.495 |
| 3 | 1922.460 | 1984.357 | 1596.066 | 1981.016 |
| 4 | 2074.529 | 1807.826 | 1839.742 | 1932.781 |
| 5 | 2047.716 | 1925.321 | 1610.129 | 1987.202 |
| 6 | 2180.087 | 1819.485 | 1557.326 | 2368.891 |
| 7 | 2154.445 | 1643.945 | 1472.878 | 1950.243 |

The first same-binary comparison measured a 122.394 ms median paired
delay without positions. Its launch load ranged from 67.59 to 84.09.
Vox won six of seven Brave pairs, with a paired median ratio of
0.806, or 19.43% less elapsed time, and an 11.253 ms median shortfall
against the 20% target. The slowest Vox divided by the fastest Brave
was 1.160. The Brave cohort ran at launch loads of 42.11–65.46 on the
18-CPU host. Both guards and all browser exits were zero, with guard
peaks of 772,112,384 and 1,190,658,048 bytes. The Brave guard adopted all
seven roots. Every capture passed the archived content, runtime, script,
and pixel checks.

| Pair | Repeat without positions (ms) | Repeat with positions (ms) | Repeat Vox (ms) | Repeat Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1807.799 | 1520.168 | 1380.164 | 1679.470 |
| 2 | 1435.178 | 1456.124 | 1352.946 | 1612.432 |
| 3 | 1396.969 | 1337.994 | 1425.803 | 1674.509 |
| 4 | 1466.095 | 1367.352 | 1385.079 | 1529.878 |
| 5 | 1396.630 | 1347.942 | 1438.365 | 1616.551 |
| 6 | 1427.289 | 1408.643 | 1408.744 | 1689.093 |
| 7 | 1413.884 | 1486.003 | 1510.636 | 1886.143 |

The same-executable repeat measured a 48.687 ms paired median delay
without positions at launch loads of 17.37–23.12. The 3 GiB guard
exited zero at 760,905,728 bytes. The Brave-first repeat took place at
13.98–16.78 on the newer build at `190759744`, executable SHA-256
`8b04301882778594aa6797eb14e2a8b7f49c6444eaa46211f4aafae67f35e804`.
It observed a 0.839 paired median ratio, with all browser exits zero.
Its fifth Brave capture differed by 350 pixels within the thumbnail
region at (69, 752)–(138, 767). The guard adopted all seven roots and
exited 2 at 1,129,922,560 bytes, invalidating the cohort.

Commit `e8e5258a0` restored source tracking after both same-binary timing
cohorts favored the existing path. The focused browser resource suite
passed again in preallocation after the restore.

A separate fresh Vox launch on the live URL using that same executable
captured “Welcome to Reddit” at `/login/` and found zero listing posts.
The browser and guard exited zero. The guard peaked at 267,878,400 bytes.

### Production after the restore

Receipt `20261204-025056-7a51d820` published the 33-unit C build at
`e8e5258a0`, SHA-256
`a7b11d8ad61fe23aa4afdd2915b26679978d7f9986f6c6a72769f0908b2c0e4f`.
Build and smoke exited zero with V `a140ebf0`. Brave reported Chromium
158.0.8127.92. The fresh seven-pair archived comparison used the same
1024×768 viewport, 1× captures, and fixed 750 ms settling period.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1557.383 | 1668.220 |
| 2 | 1374.264 | 1549.514 |
| 3 | 1229.047 | 1472.096 |
| 4 | 1484.567 | 1539.221 |
| 5 | 1402.808 | 1441.138 |
| 6 | 1276.385 | 1501.203 |
| 7 | 1235.263 | 1444.145 |

Vox won all seven pairs. The paired median ratio was 0.887, or 11.31%
less elapsed time. The median paired lead was 175.249 ms, with a 134.653 ms
median shortfall against the 20% target. The slowest Vox divided by the
fastest Brave was 1.081. All browser exits and all archive, content,
script, LibJS execution, and pixel checks passed. One-minute launch loads
ranged from 9.33 to 10.34 on the 18-CPU host. The 3 GiB guard adopted all
seven Brave roots and exited zero with 1,127,890,944 bytes sampled.

## Resolving style roots once

Commit `682175bb7` returns the CSS scope already bound to the node's
current DOM owner. It also avoids a root walk when both the old and new
computed styles have empty anchor-name lists. The focused anchor name
suite passed in default GC, `-gc none`, and browser preallocation. The
shadow-scope suite and both preallocation controls also passed with V
`a140ebf0`, `-enable-globals`, and `-memory-limit 10G`.

Production receipt `20261204-023138-9dac2038` published the 33-unit C
executable at `831871282`, SHA-256
`98d4d9206986696712f2f89e1d8f56922991dbd21a59ccda1cd6dc15990e6a68`.
Build and smoke exited zero. The two instrumented pairs with
`VOX_KEEP_STYLE_ROOT_WALKS=1` as the control took 1444.516/1449.601
and 1362.936/1260.885 ms with and without reuse respectively. Exclusive
style update instructions were 114,252,537 and 114,396,671 with reuse,
compared with 114,249,255 and 115,289,628 in the controls. The four
captures passed and the guard exited zero at 780,025,856 bytes.

| Pair | Scope reuse (ms) | Repeated lookup (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1211.684 | 1222.875 | 1318.786 | 1629.821 |
| 2 | 1351.230 | 1405.789 | 1253.859 | 1564.171 |
| 3 | 1351.057 | 1355.505 | 1356.376 | 1452.561 |
| 4 | 1361.512 | 1454.575 | 1284.264 | 1467.623 |
| 5 | 1361.096 | 1413.669 | 1294.917 | 1482.040 |
| 6 | 1399.639 | 1322.680 | 1348.276 | 1489.910 |
| 7 | 1270.008 | 1303.788 | 1440.718 | 1677.067 |

Scope reuse finished first in six same-binary pairs, with a 33.781 ms
paired median saving. Vox won all seven against Brave and used 12.63%
less elapsed time by the paired median ratio of 0.874. Its median
paired lead was 187.124 ms and the median shortfall against 20% was
109.285 ms. The slowest Vox divided by the fastest Brave was 0.992.
One-minute launch loads were 8.15–10.14 and 8.54–9.60. The guards exited
zero at 756,793,344 and 1,188,036,608 bytes, with seven Brave roots
adopted. All browser exits and content, runtime, and pixel checks passed.

A separate one-second stack sampling run attached to four fresh Vox
processes. All sample, browser, and guard exits were zero. The four
PNG times in launch order were 1471.957, 1343.329, 1313.143, and
1395.232 ms, and the guard peaked at 789,266,432 bytes. The main thread
averaged 92 busy samples. Idle JavaScript heap marking accounted for
16 self samples per run. Native cache batch preparation and cache
receipt lookups contributed file checks on the main thread. These are
diagnostic samples from the already running process.

## Matching CSS type selectors

Commit `b1e016fbe` shares the original-spelling check between both selector
matchers. When a parsed type selector has the same original and lowercase
spelling, the match can compare the element name directly. Mixed-case
names still use HTML document and namespace rules. The focused DOM query
suite passed in default GC, `-gc none`, and browser preallocation, with
V `a140ebf0`, `-enable-globals`, and `-memory-limit 10G`. The preallocation
control `VOX_CHECK_ALL_SELECTOR_TAG_DOCUMENTS=1` also passed.

Production receipt `20261204-022701-3c3b225a` verified the 33-unit C
executable at `deb387d04`, SHA-256
`fec7f2affbf1369ad54628d6c907d55ddb350635644dbaf50ba29a1521b8ecc5`.
Build and smoke exited zero. Two separate instrumented pairs measured
85,969,705 and 86,104,584 exclusive main-thread rule-matching instructions
with the direct comparison, against 86,689,864 and 86,469,642 with the
control. The respective direct/control times were 1312.587/1315.848 and
1287.796/1257.679 ms. All four audits passed, and the guard exited zero
at 779,632,640 bytes.

| Pair | Direct (ms) | Control (ms) | Repeat direct (ms) | Repeat control (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1188.659 | 1223.296 | 1263.454 | 1271.106 | 1294.773 | 1403.317 |
| 2 | 1179.553 | 1226.494 | 1346.189 | 1330.781 | 1252.444 | 1456.106 |
| 3 | 1395.615 | 1270.737 | 1265.196 | 1331.381 | 1266.618 | 1589.723 |
| 4 | 1358.387 | 1250.450 | 1433.574 | 1437.029 | 1417.154 | 1488.275 |
| 5 | 1288.754 | 1330.266 | 1360.030 | 1281.838 | 1371.085 | 1491.562 |
| 6 | 1378.289 | 1258.195 | 1340.233 | 1251.463 | 1431.915 | 1679.951 |
| 7 | 1231.282 | 1223.191 | 1290.982 | 1370.658 | 1351.557 | 1643.921 |

The first timing cohort started with the control. The direct path had an
8.091 ms paired median delay. The repeat reversed the order and measured
a 3.455 ms saving. A repeatable elapsed-time gain remained unverified.
Vox won all seven Brave pairs with a paired median ratio of 0.860, or
13.99% less elapsed time. The median paired lead was 203.662 ms, with
an 87.954 ms median shortfall against the 20% target. The slowest Vox
divided by the fastest Brave was 1.020. One-minute launch loads ranged
from 9.05–10.91, 8.52–8.96, and 9.27–10.41 in table order. Every capture
passed the same archive, script, runtime, content and pixel checks.
All browser and guard exits were zero. The 3 GiB guards peaked at
755,777,536, 761,364,480, and 1,198,194,688 bytes. The last guard adopted
all seven Brave process roots.

## Stack snapshots for DOM insertion

The December 4 replay kept the same launch-to-document-PNG interval,
750 ms settle, and fresh profiles and HTTP caches. It used the existing
148-response archive, 1024×768 viewport at 1×, original per-engine RGBA
references, 25 ordered post IDs, and five exact script hashes. Every Vox
capture verified LibJS execution with JavaScriptCore uninitialized. The
baseline used the build at `f9576b7c7`, receipt `20261204-020137-722a5a20`,
with executable SHA-256
`cc2376a07ec266b8b9daea4a4ae1a00fdd888561c92ab704941657a2a7655d12`.
Vox won seven of seven, with a paired median ratio of 0.861, or 13.93%
less elapsed time, and an 86.621 ms median shortfall against the 20%
target. Its slowest capture divided by Brave's fastest was 0.963.

The first instrumented baseline capture spent 94 ms parsing and running
initial scripts and 108 ms in the first style and layout pass. Commit
`bd2302f2e` uses a one-pointer stack snapshot for ordinary DOM insertions
and calls post-connection steps directly when a connected root has no
descendants. Fragment and subtree insertions still snapshot membership
before callbacks, and observer records own copies of their node lists.
`VOX_ALLOCATE_SINGLE_NODE_INSERTION_SNAPSHOTS=1` runs the previous
snapshot allocation paths on the same executable.

The 33-unit production C build and smoke exited zero with V `a140ebf0`.
Receipt `20261204-022224-0e590e59` published at `368dc59db`, which
contains the insertion commit and other shared-checkout changes. The
executable SHA-256 was
`4bec677c48714ca4287ab6119d4f3cb27f5ed98dc602476363468db55a7d357e`.
Two earlier builds compiled and passed smoke, then were superseded when
their inputs changed before publication. On the published build, the
two instrumented pairs reduced exclusive main-thread document-install
instructions from 431,951,187 and 431,897,841 to 414,658,380 and
420,243,875. Instrumented stack/control times were 1401.256/1399.375
and 1407.593/1396.993 ms. The two baseline diagnostic pairs with
identical settings clocked 1305.572/1261.168 and 1415.556/1277.222 ms.

| Pair | Baseline Vox (ms) | Brave (ms) | Stack snapshots (ms) | Allocated snapshots (ms) | Updated Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1194.131 | 1571.522 | 1341.209 | 1344.194 | 1316.931 | 1470.565 |
| 2 | 1318.792 | 1523.539 | 1323.879 | 1309.697 | 1220.109 | 1506.601 |
| 3 | 1182.353 | 1369.180 | 1297.197 | 1375.434 | 1263.566 | 1449.683 |
| 4 | 1207.035 | 1416.539 | 1256.716 | 1296.636 | 1320.525 | 1383.584 |
| 5 | 1227.998 | 1426.721 | 1245.602 | 1313.943 | 1239.928 | 1390.552 |
| 6 | 1264.792 | 1552.268 | 1244.906 | 1260.941 | 1233.103 | 1428.536 |
| 7 | 1256.970 | 1391.723 | 1276.768 | 1347.275 | 1190.217 | 1426.392 |

The stack path won six same-binary pairs and saved 39.921 ms at the
paired median, with 3.08% less elapsed time. Updated Vox won seven of
seven against Brave. The paired median ratio was 0.872, or 12.84% less
elapsed time, with a 186.117 ms median lead and a 103.819 ms median
shortfall against the 20% target. The slowest Vox divided by the fastest
Brave was 0.954. The three timing cohorts above had one-minute launch
loads of 7.90–8.83, 14.74–17.89, and 12.76–15.16 on the 18-CPU host.
Every capture and browser exit passed. The 3 GiB guards exited zero
and sampled peaks of 1,141,063,680, 756,563,968, and 1,142,521,856 bytes.
Both Brave cohorts adopted all seven Brave process roots. The installed
Brave executable and framework hashes were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3` and
`eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.

The earlier shared executable at `3b011f967`, SHA-256
`d8b0ebc5010c5ecbaea9228c9d992211b9e364733ee4b6bbe2062a375a41fed8`,
included the stack path before its commit. The two instrumented
stack/control pairs recorded 2091.565/1612.948 and 1557.792/1519.621 ms
at launch loads of 30.76–32.31. The first Brave attempt on this build
stopped before launch when its desktop position changed, with guard
exit 1. The external-display cohort used position (2544, 30) with the
same viewport, capture scale, and pixel references.

| Pair | Earlier stack (ms) | Earlier allocated (ms) | Earlier Vox (ms) | Brave on external display (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1664.456 | 1704.248 | 1571.962 | 1986.509 |
| 2 | 1668.745 | 1685.737 | 1575.733 | 1841.817 |
| 3 | 1581.334 | 1557.058 | 1585.249 | 1732.905 |
| 4 | 1592.988 | 1651.939 | 1544.425 | 1772.393 |
| 5 | 1576.335 | 1632.735 | 1438.598 | 1664.421 |
| 6 | 1648.597 | 1654.532 | 1513.286 | 1765.609 |
| 7 | 1574.785 | 1533.046 | 1447.782 | 1796.052 |

The earlier stack path won five same-binary pairs and saved 16.992 ms
at the paired median, at launch loads of 26.16–28.57. Its paired median
ratio against Brave was 0.857 at launch loads of 29.32–36.30. All
completed audits and browser exits passed. The diagnostic, same-binary,
and external-display guards exited zero and sampled 784,269,312,
766,656,512, and 1,135,214,592 bytes respectively. The last guard adopted
seven Brave process roots.

Focused insertion snapshot checks passed in default GC, `-gc none`,
and browser preallocation, including a preallocation run with the
control. The post-connection storage and observer delivery suites
passed in preallocation. The insertion lifetime suite's existing
parent-scope scheduling case produced an empty result in both arms.
The HTML parser hardening test hit the 12 GiB guard during compilation
on both attempts. These checks used V `a140ebf0` with `-enable-globals`
and `-memory-limit 10G`. A separate direct live request redirected to
Reddit sign-in and returned HTTP 403.

## Refilling image transfers during document work

The current baseline kept the 148-response archive
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`,
fresh processes and profiles, a 1× 1024×768 document viewport, and
the same launch-to-PNG interval with 750 ms settling. It verified
the exact per-engine RGBA references, 25 ordered posts, five original
script body hashes, and actual LibJS execution with JavaScriptCore
uninitialized. The baseline used the production executable at
`f3adbcd95`, SHA-256
`8a4e76f487202f18675c55df66bbd0dddcbf62d3435ba88c2c99faf2888a84a3`.

In the separate startup trace, the image loader issued the last
thumbnail request about 360 ms after the main request. Ordinary
transfers could finish while parsing or layout held the document
thread, but that thread had to consume a response before filling
its slot. Commit `aa7fb5b4f` lets the fetch worker take the next
ordinary image as soon as it publishes a response. The eight-slot
limit stays shared with CORS requests, and queued CORS requests
retain priority when a slot opens. Decoding and callbacks still
run on the owning document thread.

Receipt `20261204-000128-8fc603dc` verified the 33-unit production C
executable `7c93da3b93f0c16235e3092bf4f3853fe908c22daa59e521869f0b574b6ad232`
with V `a140ebf0`. Production build and smoke exited zero. With
`VOX_REFILL_IMAGE_QUEUE_ON_MAIN=1` as the control in two instrumented
pairs, the last of 24 thumbnail requests started at 384.9 and
339.0 ms after the main request. Worker refill moved these to 204.4
and 206.8 ms. The initial complete-frame readiness marker moved from
451.9 to 387.8 ms and from 398.9 to 381.7 ms after the main request.
The four captures passed and the diagnostic guard exited zero
at 785,350,656 bytes.

| Pair | Baseline Vox (ms) | Brave (ms) | Worker refill (ms) | Main thread refill (ms) | Updated Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1267.442 | 1426.569 | 1211.291 | 1252.165 | 1229.527 | 1528.800 |
| 2 | 1287.650 | 1381.134 | 1186.743 | 1228.184 | 1384.880 | 1461.969 |
| 3 | 1279.885 | 1403.438 | 1201.160 | 1210.037 | 1373.625 | 1573.733 |
| 4 | 1246.887 | 1385.720 | 1187.630 | 1222.631 | 1380.962 | 1581.287 |
| 5 | 1230.580 | 1347.870 | 1180.607 | 1207.019 | 1324.505 | 1552.976 |
| 6 | 1240.197 | 1387.369 | 1185.851 | 1230.932 | 1391.570 | 1599.965 |
| 7 | 1208.068 | 1412.895 | 1223.657 | 1243.792 | 1317.433 | 1571.734 |

Every capture passed and all browser and guard exits were zero.
Worker refill won all seven same-binary pairs. Its median paired
elapsed saving was 35.001 ms, with 2.86% less elapsed time.
The baseline won all seven Brave pairs with a median paired ratio
of 0.900. The updated executable also won all seven with a ratio
of 0.870, a median paired lead of 208.395 ms, and a 111.598 ms
median shortfall against the 20% target. Its slowest capture divided
by Brave's fastest was 0.952. One-minute launch loads were
3.86–6.39, 4.52–4.79, and 4.78–6.08 for the three timing cohorts.
The respective 3 GiB guards sampled peaks of 1,205,239,808,
754,368,512, and 1,140,375,552 bytes. Each Brave guard adopted all
seven browser roots.

The repeat started with Brave on the same updated executable. It
retained the following attempts. Brave's first capture differed by
768 pixels in a thumbnail-sized region at (69, 672). The guard
adopted all seven Brave roots and exited 2 at 1,129,889,792 bytes.
All browser exits were zero. The observed median pair ratio was
0.867 at launch loads of 6.94–7.30. The pixel failure invalidated
that cohort.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1397.328 | 1785.567 |
| 2 | 1292.611 | 1562.702 |
| 3 | 1327.630 | 1562.372 |
| 4 | 1313.301 | 1470.222 |
| 5 | 1329.359 | 1525.679 |
| 6 | 1285.490 | 1482.985 |
| 7 | 1339.030 | 1521.751 |

Two diagnostic pairs then raised the JavaScript task collection
trigger to 64 MiB with `VOX_JS_HEAP_TASK_BYTES=67108864`. The
capture census counted one collection versus two. Mapped JavaScript
heap at capture rose from 41.2–42.5 MB to 62.0 MB. The respective
timings were 1366.973/1346.373 ms and 1331.024/1369.459 ms.

| Pair | 64 MiB task trigger (ms) | Default (ms) |
| ---: | ---: | ---: |
| 1 | 1174.765 | 1257.225 |
| 2 | 1206.891 | 1194.888 |
| 3 | 1224.960 | 1203.398 |
| 4 | 1196.541 | 1194.637 |
| 5 | 1176.786 | 1186.956 |
| 6 | 1172.817 | 1212.061 |
| 7 | 1198.333 | 1197.205 |

The larger trigger won three of seven unprofiled pairs and had a
1.128 ms paired median delay. Its median sampled main-thread CPU
was 350.106 ms, compared with 366.020 ms with defaults. All
captures and exits passed in both comparisons. The diagnostic
and timing guards sampled 784,072,704 and 756,662,272 bytes. The
timing cohort's launch load ranged from 5.85 to 6.51. The trigger
remains at its existing default.

Focused preallocation checks covered worker refill before a UI
poll, CORS priority, lazy images, idle polling, and early image
completion. Commit `2a9ec3c` updates two existing fixtures to
wait for the HTML readiness task and to verify that a cancelled
transfer leaves no buffered result. The full async and static
image suites then passed. The async suite also passed with main
thread refill and refill after decoding. These checks used V
`a140ebf0`, `-enable-globals`, and `-memory-limit 10G`.
The host's fresh direct live request redirected to sign-in and
returned HTTP 403.

## Scheduling computed longhands

The December 3 evening recheck kept the 148-response manifest
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
The comparison used fresh profiles and processes, empty browser HTTP
caches, a 1× 1024×768 document viewport, and the existing 750 ms settle
inside launch-to-PNG timing. The OS filesystem and graphics caches were
retained. Each run checked the original per-engine RGBA reference, 25
ordered posts, and five exact script response hashes. Vox also had to show
LibJS execution with JavaScriptCore uninitialized. Brave reported Chromium
158.0.8127.92. The host's direct live request redirected to sign-in and
returned HTTP 403.

| Pair | `b84230f80` Vox (ms) | Brave (ms) | `6efb4c4f6` Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1315.981 | 1460.025 | 1206.945 | 1402.730 |
| 2 | 1240.317 | 1663.513 | 1243.128 | 1385.721 |
| 3 | 1232.867 | 1381.833 | 1209.462 | 1371.873 |
| 4 | 1235.625 | 1384.039 | 1201.707 | 1395.488 |
| 5 | 1210.873 | 1381.798 | 1211.233 | 1386.701 |
| 6 | 1191.825 | 1370.255 | 1191.638 | 1388.233 |
| 7 | 1221.956 | 1363.766 | 1209.563 | 1393.482 |

The first cohort passed all checks, with seven Vox wins and 10.78% less
elapsed time by the median paired ratio. The second started with Brave
on a newer build. Its observed ratio was 0.868, but Brave pair six failed
the exact reference, differing in 313,572 pixels. Both used 33-unit
production C with V `a140ebf0`. The Vox executable SHA-256 values were
`f770c52b805c5c5e6ba19d77e8d247519b419d5a4dbb6707122f821dedeb4ad0`
and `e2ba86991d970853ce2ae34453d27a7296b5ecdeaec135c619b9035a4becbaa6`.
Launch loads ranged from 5.26 to 5.97 and from 5.08 to 5.91 on the
18-CPU host. All browser exits were zero. The guards adopted all seven
Brave roots in both cohorts and sampled peaks of 1,343,619,072 and
1,122,451,456 bytes. The guard exits were zero and 2 respectively.

Commit `5ac254e4f` keeps the dependency order and skips longhands whose
computed initial value is already present. It includes active cascade
winners and defaults that still need computation. Focused tests checked
reverted entries, shorthands, and computation order in default GC,
`-gc none`, browser preallocation, and with the full-order control.
The existing computed-longhand reuse suite passed in preallocation.
The focused builds used V `a140ebf0`, `-enable-globals`, and
`-memory-limit 10G`; all build and runtime guards exited zero.

Receipt `20261203-232907-4e2ea6c2` verified the 33-unit production
executable `daf8929080b6193008ff1986c7405c8320d9a03e4b19c16039a3b4b44fa009ad`.
Build and production smoke exited zero. Two separate instrumented pairs
compared the sparse schedule to `VOX_USE_FULL_COMPUTED_PROPERTY_ORDER=1`.
The computed-property scope used 209,669,531 and 208,537,985 exclusive
main-thread instructions, compared with 220,051,871 and 218,894,979
in the control. The reduction in the median scope count was 4.72%.
All four captures passed and the guard exited zero at 781,320,192 bytes.

| Pair | Sparse order (ms) | Full order (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1223.837 | 1233.363 | 1224.962 | 1402.193 |
| 2 | 1225.387 | 1251.679 | 1214.702 | 1356.440 |
| 3 | 1236.072 | 1218.976 | 1265.194 | 1352.205 |
| 4 | 1232.560 | 1218.485 | 1226.524 | 1362.994 |
| 5 | 1221.514 | 1234.973 | 1220.804 | 1372.936 |
| 6 | 1209.107 | 1196.433 | 1231.173 | 1378.153 |
| 7 | 1217.213 | 1213.039 | 1237.927 | 1383.891 |

The sparse schedule won three of seven same-binary pairs, with a median
paired delay of 4.174 ms and a paired ratio of 1.003. Median sampled
main-thread CPU was 330.702 ms with the sparse schedule and 330.335 ms
with the full order. Vox won all seven against Brave, with a median
paired ratio of 0.895 and a median paired lead of 145.964 ms.
The slowest Vox divided by the fastest Brave was 0.936. This cohort
measured 10.55% less paired elapsed time against the 20% target.
Launch loads in the two timing cohorts ranged from 6.81 to 7.65 and
from 6.44 to 6.97. All captures passed and all browsers and guards
exited zero. The guards sampled peaks of 752,369,664 and 1,202,896,896
bytes, and the latter adopted all seven Brave roots.

### Reusing the parent animation lookup

Commit `43b62cde9` reads the parent style already resolved for the
child's cascade and skips animated longhand lookups when that parent
has no animations. The focused full-style, inherited-refresh, and
animation-store tests passed with V `a140ebf0` in default GC,
`-gc none`, and browser preallocation. The preallocation control with
`VOX_RETAIN_REPEATED_INHERITED_PARENT=1` also passed. The separate
reparenting test in that file panicked with “missing style” in both
arms when the complete file ran under preallocation.

Production receipt `20261203-233401-9ea1c153` verified the 33-unit
executable `623ee94e3fc5afa3bff5f1cb247af47eaccbe85a9b38a94158ef7403ba093cb1`.
The build and smoke guards exited zero. Two instrumented pairs used
200,908,496 and 202,505,817 exclusive main-thread instructions in the
computed-property scope, compared with 209,847,650 and 208,991,880
with repeated parent lookup. The four runs each called the scope
1,566–1,571 times. Their guard exited zero at 784,482,304 bytes.

| Pair | Reused parent (ms) | Repeated lookup (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1201.966 | 1215.757 | 1209.787 | 1454.429 |
| 2 | 1206.623 | 1233.404 | 1207.658 | 1379.281 |
| 3 | 1232.770 | 1203.566 | 1225.363 | 1352.738 |
| 4 | 1214.370 | 1218.523 | 1213.375 | 1372.999 |
| 5 | 1246.881 | 1212.637 | 1216.878 | 1373.914 |
| 6 | 1204.315 | 1220.292 | 1219.304 | 1402.355 |
| 7 | 1202.237 | 1188.269 | 1238.447 | 1358.669 |

Vox won four same-binary pairs with a median paired saving of 4.153 ms.
In the cohort that began with Brave, Vox won all seven pairs, with a
median paired lead of 159.624 ms and a ratio of 0.884. This measures
11.63% lower elapsed time against the 20% target. The Vox and Brave
medians were 1,216.878 and 1,373.914 ms. The slowest Vox divided by
the fastest Brave was 0.916. The cohorts used launch loads of
4.42–5.36 and 4.84–5.10. All captures passed the same audits and all
browser and guard exits were zero. The guards sampled peaks of
753,582,080 and 1,179,615,232 bytes. The second adopted all seven
Brave roots.

On the same executable, two diagnostic pairs enabled
`VOX_LIBJS_NATIVE_CACHE_EAGER_STARTUP=1`. The eager captures recorded
689 and 1,630 native entries and eight in-process mapped batches each.
The default captures recorded zero native entries and zero batches.
The instrumented eager/default timings were 1258.870/1275.807 ms and
1284.873/1265.579 ms. All four captures passed and the guard exited
zero at 794,066,944 bytes. This records use of the native tier before
capture.

The separate unprofiled cache control disabled only the bytecode cache
with `VOX_LIBJS_CODE_CACHE=0`, keeping the native cache enabled.

| Pair | Bytecode cache off (ms) | Default (ms) |
| ---: | ---: | ---: |
| 1 | 1212.346 | 1212.797 |
| 2 | 1203.516 | 1210.987 |
| 3 | 1201.441 | 1216.546 |
| 4 | 1227.514 | 1221.065 |
| 5 | 1195.577 | 1207.440 |
| 6 | 1211.032 | 1222.302 |
| 7 | 1212.578 | 1202.139 |

The disabled arm finished first in five pairs and saved 7.470 ms at
the paired median. Median sampled main-thread CPU was 315.347 ms
with the cache disabled and 320.836 ms with it enabled. Launch load
ranged from 4.79 to 5.33. All captures passed and the guard exited zero
at 750,485,504 bytes. The fresh-profile comparison measured the
immediate costs; it did not measure cache reuse on a later visit.

## LibJS frontend and bytecode preparation

Before adding more startup changes, two seven-pair cohorts checked the
current shared production bundle at `bbfa37ef1`. The executable SHA-256 was
`65f213419a5087ed3d0913be448c160630d0e9065a2452c5befad58fc27b9eb3`.
The 148-response archive rebuilt to the same manifest SHA-256
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
These cohorts used fresh profiles, the original replay, the 1024×768
viewport at 1×, and the same launch-to-PNG interval with its 750 ms settling
period. The second cohort reversed the first pair's browser order.

| Pair | Vox-first cohort Vox (ms) | Brave (ms) | Brave-first cohort Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1411.944 | 1509.559 | 1302.931 | 1484.601 |
| 2 | 1379.266 | 1447.487 | 1390.516 | 1475.142 |
| 3 | 1313.087 | 1518.509 | 1320.263 | 1487.248 |
| 4 | 1329.281 | 1446.536 | 1330.738 | 1569.442 |
| 5 | 1348.691 | 1513.402 | 1429.005 | 1562.066 |
| 6 | 1242.376 | 1548.276 | 1397.164 | 1513.275 |
| 7 | 1232.044 | 1396.935 | 1323.538 | 1497.091 |

Vox won all 14 pairs. The median paired ratio was 0.889, or 11.06% less
elapsed time, and the median paired lead was 164.801 ms. The individual
cohorts reached 10.88% and 11.23% at launch load averages of 8.49–9.34 and
9.33–10.76. All 28 captures passed their existing exact RGBA references,
25 ordered posts, five exact classic script response hashes, and the
runtime checks. Both guards adopted every Brave root and exited zero.
The 20% target remains open. A fresh live attempt redirected to Reddit's
sign-in page and returned HTTP 403.

In the separate pre-change trace, three large classic scripts consumed
worker syntax for 280,793, 587,640, and 598,332 bytes. Three heap collections
cost 634,230,631 main-thread instructions in total. The third ran after the
first completed native submission, during the settling period.

Commit `404ae4996` adds main-thread diagnostics for frontend preparation,
top-level executable preparation, first-use function preparation, and
bytecode-cache encoding and writes. The focused code-cache suite passed
with V `a140ebf0` in default GC, `-gc none`, and browser preallocation.
The upstream AST comparison at Ladybird `963d46a829f` matched 99 of 100
fixtures and reproduced the known `classes.js` mismatch.

The diagnostic on the published `404ae4996` bundle used executable SHA-256
`ed3b16136fed50883f3d942e91e2fd039d4bcf3d3ef5c721784ba92f175d575a`.
The trace recorded 15 top-level preparations and 1,360 first-use function
preparations in each arm. The following are exclusive main-thread retired
instructions. They exclude nested collection, preparation, and encoding
scopes where applicable.

| Stage | Bytecode cache on | Bytecode cache off |
| --- | ---: | ---: |
| Frontend preparation | 10,523,086 | 7,368,809 |
| Top-level executable preparation | 27,577,561 | 24,230,332 |
| First-use function preparation | 185,847,705 | 161,799,596 |
| Bytecode-cache encoding | 73,672,769 | 0 |
| JavaScript execution and bindings | 708,379,575 | 707,602,234 |
| LibJS heap collection | 605,459,051 | 634,553,907 |

The cache-enabled arm encoded 1,357 executable records. Both captures
passed the existing checks and the guard exited zero. These traces include
instrumentation overhead. They showed no code-cache file writes in the
measured interval.

### Writing scalar cache fields into reserved capacity

Commit `55d26f491` writes fixed-size scalar records into reserved cache
buffer space, keeping the ordinary array growth path and on-disk layout.
The byte-exact regression covers unaligned fields and both capacity paths.
The cache tests passed in default GC, `-gc none`, browser preallocation,
and with the generic scalar writer enabled. The AST run retained the
99/100 result and the known `classes.js` mismatch.

Production receipt `20261203-153115-729ac387` published the executable
`53385296887f3895972d005901312199203b999b595b793080d85107522715b9`
with the scalar change and other checkout changes present. Two
instrumented pairs compared it with
`VOX_LIBJS_GENERIC_CACHE_SCALAR_WRITER=1`. Each run encoded 1,357 records.
The optimized writer used 69,926,736 and 70,279,848 main-thread instructions
inside the encoding scope. The generic writer used 75,142,831 and
74,771,730. The change reduced the median scope count by 6.48%.
The four diagnostic captures passed and the guard exited zero.

| Pair | Optimized Vox (ms) | Generic writer (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1283.296 | 1300.128 | 1316.066 | 1455.836 |
| 2 | 1295.479 | 1345.403 | 1330.653 | 1568.086 |
| 3 | 1320.734 | 1304.294 | 1310.192 | 1509.992 |
| 4 | 1389.846 | 1321.296 | 1338.912 | 1508.610 |
| 5 | 1279.039 | 1271.400 | 1293.892 | 1412.110 |
| 6 | 1283.682 | 1360.716 | 1440.210 | 1399.509 |
| 7 | 1327.697 | 1376.296 | 1272.822 | 1412.021 |

The same-binary cohort won four of seven pairs with a 16.832 ms paired
median saving and a median paired ratio of 0.987 at launch loads of
7.60–8.33. The separate Brave cohort won six of seven pairs with a
139.770 ms paired median lead and a median paired ratio of 0.901 at launch
loads of 7.40–9.13. Every capture passed the fixed pixel, content, script
and runtime audits. Browser and guard exits were zero. The cross-browser
guard sampled all seven Brave roots and a peak of 1,140,932,608 bytes.

### Document allocation controls

Two further controls on the same executable tested the document's
collection cost. Each also ran in two separately instrumented pairs with
the same exact capture checks. `VOX_JS_HEAP_DOCUMENT=0` moved from three
collections and 607–633 million main-thread instructions to one collection
at about 172 million. `VOX_JS_HEAP_COUNT_DOCUMENT=0` retained collected
document objects but excluded their growth from the JavaScript collection
triggers. It moved from three collections and 605–634 million instructions
to two collections at about 396 million.

| Pair | Default (ms) | Document collection off (ms) | Default (ms) | Omit document growth (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1263.062 | 1217.468 | 1265.690 | 1226.377 |
| 2 | 1268.967 | 1241.056 | 1263.781 | 1265.395 |
| 3 | 1309.602 | 1253.561 | 1261.968 | 1251.774 |
| 4 | 1285.549 | 1298.702 | 1242.872 | 1238.476 |
| 5 | 1371.280 | 1274.326 | 1240.043 | 1250.020 |
| 6 | 1354.828 | 1285.208 | 1255.784 | 1240.539 |
| 7 | 1311.748 | 1252.883 | 1253.147 | 1269.869 |

All captures passed and browser and guard exits were zero. Disabling
collection for the entire document won six pairs and saved 56.041 ms at
the paired median at launch loads of 8.25–9.00. Changing only the growth
accounting won four pairs and saved 4.397 ms at launch loads of 6.15–6.55.

### Reserving the first document allocations in the native arena

Commit `7dccd69dd` uses the ordinary native document arena for up to
32 MiB of eligible allocations on a scripted Old Reddit HTTPS HTML
navigation explicitly launched with LibJS. When an allocation exceeds
the remaining reserve, it and later eligible allocations use the
collected heap. Both kinds of allocation share the document's lifetime.
The control is `VOX_OLD_REDDIT_NATIVE_ARENA_RESERVE=0`.

The staged preallocation heap scope and trigger tests and the native DOM
adoption suite passed. The scope regression checks ownership on both
sides of the reserve and verifies that disposal clears weak references to
collected allocations. Compilation of the broader HTML retired-document
suite hit the 12 GiB guard and exited 137. A separate poison-mode scope
run exited 138 because the collector scanned a protected retired arena.
Commit `b5bd1d466` removes those roots before changing the pages'
protection. The same scope suite then passed with ordinary and poisoned
arena release. The completed production artifact for the fix
(`20261203-154615-29cb4cdf`, SHA-256
`cdcc05b4fd0ee7d5057478411511d91127ed45bcd0aeaad6f6fcebf83b4905eb`)
passed smoke and two fresh LibJS archive captures under its artifact lease
while another job held the canonical bundle. Those captures were
correctness checks outside the timing cohorts.

The reserve build and smoke checks exited zero. Receipt
`20261203-154123-16a21f11` verified
`7dccd69dd` with other local changes present. Its 33-unit executable
SHA-256 was
`bcd3c698a1d1784b7703524d1f763d0533f6fc31e833837ba922233df8014556`.

In two separate instrumented pairs, the reserve reduced three collections
to two. The default ran 396,417,968 and 414,914,842 instructions inside
collection. With the reserve disabled, it ran 634,390,749 and 634,904,750.
All four diagnostic captures passed. These instruction figures describe
the main-thread collection scope and do not include worker or other
browser costs.

| Pair | Reserve (ms) | Off (ms) | Vox-first cohort Vox (ms) | Brave (ms) | Brave-first cohort Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1300.500 | 1288.936 | 1394.796 | 1652.449 | 1384.221 | 1506.945 |
| 2 | 1277.871 | 1281.665 | 1353.993 | 1540.901 | 1345.972 | 1443.080 |
| 3 | 1278.826 | 1317.410 | 1408.162 | 1528.234 | 1324.079 | 1550.177 |
| 4 | 1307.680 | 1298.670 | 1370.013 | 1487.536 | 1381.329 | 1474.542 |
| 5 | 1284.546 | 1314.805 | 1384.811 | 1550.613 | 1266.552 | 1411.573 |
| 6 | 1298.078 | 1395.609 | 1330.516 | 1494.476 | 1296.249 | 1420.040 |
| 7 | 1373.144 | 1362.827 | 1291.359 | 1454.663 | 1349.159 | 1403.185 |

The reserve won four of seven same-binary pairs and saved 3.794 ms at
the paired median. Median sampled main-thread CPU fell from 410.035 to
386.256 ms at launch loads of 8.56–10.85. Vox won all 14 Brave pairs.
The combined paired ratio was 0.905, or 9.50% lower elapsed time, with a
134.406 ms paired median lead. The slowest Vox divided by the fastest
Brave was 1.004. The two cohorts measured 10.97% and 8.14% lower elapsed
time at launch loads of 10.79–11.48 and 10.08–11.03. The 20% target
remains unmet.

All 42 timed captures passed the original pixel, content, script and
runtime checks, and all measured browsers and guards exited zero. The
cross-browser guards adopted all 14 Brave roots and sampled peaks of
1,171,259,392 and 1,156,300,800 bytes.

## Adopting stylesheets prepared by preload workers

Commit `35904e523` lets a document adopt selector graphs from a fetch worker
and lets the stylesheet cache adopt a separately owned raw rule payload.
The document releases its selectors with its CSSOM. Conversion outside the
document's allocation arena still copies them. The stylesheet and compiled
CSS tests passed in the browser's preallocation configuration. The focused
stylesheet tests also passed with default GC, `-gc none`, and retired-arena
poisoning. These checks used V `a140ebf0`.

Shared production build `20261203-083842-de24438a` verified `35904e523` with
other local changes present. Its 33-unit executable SHA-256 was
`6e758cc4488f69b340f34ef140ff316fadebbd9fecc73af5d78f4f2fe128255a`.
The archive manifest SHA-256 was
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
Both cohorts used the documented 1024×768, 1× launch-to-PNG comparison,
including its 750 ms settling period. The same-binary control used
`VOX_REUSE_PRELOADED_STYLESHEET_STORAGE=0`. Brave still reported Chromium
158.0.8127.92.

| Pair | Worker storage on (ms) | Worker storage off (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1830.690 | 1971.277 | 1996.102 | 2152.695 |
| 2 | 1783.916 | 1954.302 | 2191.884 | 3054.720 |
| 3 | 1800.203 | 1806.894 | 2060.291 | 2323.672 |
| 4 | 1803.247 | 1786.769 | 2223.559 | 2362.180 |
| 5 | 1854.603 | 1997.615 | 2838.220 | 2095.062 |
| 6 | 1852.955 | 1812.601 | 2080.258 | 2144.202 |
| 7 | 1907.369 | 2078.886 | 2147.243 | 2324.706 |

Worker storage won five of seven same-binary pairs with 7.13% lower
paired median elapsed time and a 140.586 ms paired median saving.
Vox won six of seven Brave pairs with 7.27% lower paired median elapsed
time and a 156.593 ms paired median lead. Its slowest capture divided by
Brave's fastest was 1.355. Launch load averages were 57.58–65.72 for the
same-binary cohort and 56.80–78.10 for the Brave cohort on the 18-core host.
All captures passed the exact per-engine RGBA, ordered-post, classic-script
hash and runtime checks. All browsers and guards exited zero. The 3 GiB
cross-browser guard adopted all seven Brave processes and sampled a peak
of 1,079,525,376 bytes.

In a separate diagnostic pair, four stylesheets adopted worker selectors.
The 306,287-byte main stylesheet's worker completed after the document
already needed it. The disabled control consumed that stylesheet's staged
syntax and all 2,799 selector lists. Both diagnostics passed the audits.
The live request from this host returned HTTP 403.

### Publishing the raw syntax before optional preparation

Commit `630edbd2d` publishes large stylesheet rules as soon as the worker
parses them. It can then add prepared selectors and the compact rule-cache
payload to the same slot until the document claims it. The parser can
consume any result already available, including the raw rules alone. The
focused test pauses the worker after raw publication, converts the sheet,
then resumes the worker and checks that the consumed entry stays retired.
The focused suite passed with V `a140ebf0`, `-enable-globals`,
`-memory-limit 10G`, default GC, `-gc none`, and browser preallocation.
The preallocation suite also passed with arena poisoning and with the
progressive handoff disabled.

The host reboot interrupted publication `20261203-104631-df940dc1`, which
left no completion receipt. The next shared production build,
`20261203-110953-a369e50f`, verified `f1e940758`, including both stylesheet
changes, with other local changes present. The build and smoke guards
exited zero. The 33-unit executable SHA-256 was
`603305b40f297e8b40f7aed6c5c87e13b7e98e51154794fca47c7705e42f44e4`.

The separate browser diagnostic published raw syntax by 120.528 ms and
completed the optional preparation by 128.518 ms from Vox launch. It
consumed the main stylesheet's 2,787 rules and 2,799 prepared selector
lists and cached its 48,976-node payload. The disabled control also had
the complete payload ready at conversion. A separate four-second-settle
replay passed both captures but yielded no readable stacks from macOS
`sample`. Neither diagnostic contributed to the elapsed cohorts.

Both timed cohorts below began with the control and alternated order.
The same-binary control used `VOX_PROGRESSIVE_PRELOADED_STYLESHEET_SYNTAX=0`.

| Pair | Progressive (ms) | Control (ms) | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1294.141 | 1290.397 | 1288.027 | 1440.065 |
| 2 | 1357.294 | 1457.920 | 1255.784 | 1399.892 |
| 3 | 1272.937 | 1296.235 | 1295.291 | 1376.660 |
| 4 | 1283.072 | 1364.774 | 1284.972 | 1393.505 |
| 5 | 1403.275 | 1480.934 | 1242.078 | 1423.420 |
| 6 | 1316.684 | 1431.993 | 1267.717 | 1401.784 |
| 7 | 1494.388 | 1481.482 | 1290.949 | 1414.202 |

The progressive handoff won five of seven same-binary pairs with a 5.24%
lower paired median elapsed time and a 77.658 ms median paired saving.
Median sampled Vox main-thread CPU was 434.786 ms with the handoff and
536.452 ms with it disabled. All 14 captures passed the audits and the
guard and browser exits were zero. Launch load averages were 11.07–13.63.

The Brave cohort's observed median paired ratio was 0.904 at launch loads
of 13.03–14.58. Pair six had a 2,610-pixel difference in one Brave thumbnail,
within the 70×42 rectangle at (69, 528). The cohort retained that capture
and exited 2 on the exact-reference check. All browser exits were zero.
The 3 GiB guard adopted all seven Brave processes and sampled a peak of
1,195,327,488 bytes. The invalid cohort cannot establish the target.

A subsequent seven-pair cohort pinned the same bundle and alternated order
starting with Vox. It kept the original references and timing endpoint.

| Pair | Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1701.184 | 1921.974 |
| 2 | 1775.556 | 2065.144 |
| 3 | 1701.213 | 1892.687 |
| 4 | 1627.523 | 1917.234 |
| 5 | 1638.584 | 1870.866 |
| 6 | 1709.302 | 1923.559 |
| 7 | 1739.358 | 1965.186 |

All seven pairs passed the exact per-engine pixel, ordered-post, script-hash
and runtime audits. Vox won every pair. Its median paired ratio was 0.885,
or 11.49% lower elapsed time, and its median paired lead was 225.827 ms.
The slowest Vox capture divided by the fastest Brave capture was 0.949.
Launch load was 91.47–113.46 on the 18-core host. Both browser and guard
exits were zero. The 3 GiB guard adopted all seven Brave roots and sampled
1,203,535,872 bytes at peak. The 20% target remains unmet.

Two instrumented pairs also checked whether loading-frame throttling was
delaying captures. Enabled/disabled times were 1634.895/1626.512 and
1619.239/1646.309 ms at launch loads of 109.63–111.10. The diagnostic
reported no deferred frames before the first complete document frame.
All four captures and the memory guard passed.

## Parsing large LibJS classic scripts on preload workers

Commit `ab855d2df` parses network-fetched classic scripts of 64 KiB to
4 MiB on the preload workers for an explicit LibJS launch. The live
parser can use completed responses immediately. It transfers the syntax
only when it is ready and the source bytes match. The regular frontend
retains first use of cached syntax or bytecode and reparses if a worker
reports an error or exhausts its stack budget.

The runtime and navigation checks passed under their guards, including
the handoff of a worker result and a same-URL source replacement.
The LibJS syntax suite passed in default GC, `-gc none`, and
`-prealloc -gc none` with the browser JavaScript heap. These checks used
V `a140ebf0` with `-enable-globals -memory-limit 10G`. Three attempts
to compile a standalone browserjs test hit the 12 GiB guard and exited
137. The equivalent execution test ran in the guarded navigation suite.
The upstream AST comparison exited 1 with the known `classes.js`
mismatch and 99 of 100 fixtures matching.

The shared 33-unit production publication `20261203-081313-62ee8419`
verified `503687f17` with the worker code present in the checkout before
the commit. It produced executable
`10449f6ae33e4d11b72f0d1bf76247c9aee7ef318607f2fc12a9b87e5a0fe8a3`.
A separate diagnostic confirmed that LibJS consumed three worker
results of 280,793, 587,640 and 598,332 bytes. The disabled control
consumed zero. Both captures passed the existing reference and post
audits. The first attempted diagnostic exited 2 before launch because
temporary benchmark files had been removed. The harness was restored
before the successful runs.

Both timing cohorts below pinned the preview executable, used the
existing matched launch-to-PNG endpoint and omitted diagnostic logging.
The same-binary control set `VOX_LIBJS_CLASSIC_PREPARSE=0`.

| Pair | Vox (ms) | Brave (ms) | Worker parse off (ms) | Worker parse on (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1796.242 | 1977.872 | 1663.920 | 1592.951 |
| 2 | 1712.831 | 1981.234 | 1623.398 | 1688.069 |
| 3 | 1575.587 | 1848.775 | 1684.298 | 1615.124 |
| 4 | 1645.693 | 1784.949 | 1662.659 | 1957.815 |
| 5 | 1711.896 | 1923.298 | 1657.808 | 1714.969 |
| 6 | 1693.016 | 1931.753 | 1630.924 | 1573.503 |
| 7 | 1626.163 | 1858.008 | 1688.952 | 1571.197 |

Vox won all seven Brave pairs with 12.36% lower median paired elapsed
time and a 231.845 ms median paired lead. The slowest Vox divided by the
fastest Brave was 1.006. Launch load ranged from 26.17 to 32.36.
In the same-binary cohort, worker parsing won four pairs and saved
57.421 ms at the paired median. Median Vox main-thread CPU fell from
708.685 to 675.016 ms. Launch load ranged from 29.09 to 34.21.
Every browser and guard exited zero. The cross-browser guard adopted
all seven Brave roots and sampled a peak of 1,104,510,976 bytes.
Both cohorts passed the unchanged per-engine RGBA, ordered-post,
script-response hash and runtime audits.

### Production retest

Two automatic publication attempts exited 1 when other checkout files
changed during their source inventory checks (`20261203-082003-020de407`
and `20261203-082039-facc090b`). The third publication,
`20261203-082110-c47a8150`, verified `2c6ee2d66`, including
`ab855d2df`. It used 33 production C units and published executable
`f85f95f10352feab9f282ff66fd13e623b21755f02526a26312a05cb50fcec3b`.
The build and smoke guards exited zero.

The two seven-pair cohorts below pinned that executable and the same
archive and installed Brave. Both alternated pair order. The second
cohort started with Brave.

| Pair | Vox-first cohort Vox (ms) | Brave (ms) | Brave-first cohort Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1701.191 | 1714.093 | 1396.144 | 1639.505 |
| 2 | 1488.215 | 1672.473 | 1418.601 | 1604.442 |
| 3 | 1477.647 | 1780.601 | 1400.220 | 1675.797 |
| 4 | 1554.532 | 1693.397 | 1329.319 | 1610.936 |
| 5 | 1555.013 | 1771.364 | 1321.307 | 1527.410 |
| 6 | 1632.304 | 1814.205 | 1307.977 | 1501.997 |
| 7 | 1539.350 | 1808.406 | 1274.421 | 1518.544 |

Vox won all 14 pairs. The median of the paired ratios was 0.868, or
13.21% lower elapsed time, with a 211.227 ms median paired lead.
The individual cohorts measured 11.02% and 14.84% lower paired elapsed
time at launch load averages of 17.01–19.71 and 10.72–12.14. The
slowest Vox divided by the fastest Brave was 1.133 across both cohorts.
The paired median remains above the 0.80 target.

All 28 captures passed the exact per-engine RGBA references, 25 ordered
posts and five exact classic-script response hashes. Vox's audit
confirmed LibJS execution and an uninitialized JavaScriptCore context.
All browser, observer and guard exits were zero. The 3 GiB guards
adopted all 14 Brave roots, with cohort peaks of 1,105,526,784 and
1,100,726,272 bytes.

## Overlapping classic scripts with stylesheet fetches

The target for this run was at least 20% lower elapsed time, measured as
the median of the seven paired Vox/Brave ratios. The endpoint remained
fresh browser launch through the completed document PNG, including the
750 ms settling period. Both engines used a fresh profile and resource
cache, an archived original-origin HTTPS replay, and a 1024×768 viewport
at 1×. The operating system's filesystem and driver caches were retained.

The prior bundle was `aa08f55c2d03f0e9b17154174540bb03327dad832d9a877523f65c20b1b3ffa7`.
Commit `6f4b86131` begins eligible Old Reddit CDN requests alongside
stylesheets when the batch fits the transport budget. The live parser still
checks policy and cookies, owns execution order, and retries an unusable
speculative response through the normal fetch path. The navigation and
speculative transport tests passed under their memory guards using V
`a140ebf0` and `-memory-limit 10G`. Navigation used `-prealloc -gc none`
with the production JavaScript heap. The transport suite used default GC.

A parallel production build completed compilation and smoke but changed
inputs prevented publication (`20261203-075958-6ee86df1`). The subsequent
33-unit publication `20261203-080356-8dcf6ef1` verified `dbcf1c629` and
produced `d818534432ae90685b8dde4563915da94fdc086eabdc462c27d4219fc73a45c0`.
Its build and smoke guards exited zero. Brave reported Chromium 158.0.8127.92
with executable SHA-256
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`.

| Pair | Prior Vox (ms) | Brave (ms) | Overlapped Vox (ms) | Brave (ms) | Overlap off (ms) | Overlap on (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1492.421 | 1732.442 | 1745.323 | 2007.583 | 1650.677 | 1686.298 |
| 2 | 1317.418 | 1405.647 | 2038.453 | 2040.398 | 1537.989 | 1549.299 |
| 3 | 1317.445 | 1398.935 | 1786.051 | 2083.014 | 1883.083 | 1912.205 |
| 4 | 1346.973 | 1397.669 | 1728.745 | 2125.557 | 1815.682 | 1711.527 |
| 5 | 1346.279 | 1542.010 | 1694.510 | 2062.287 | 1785.999 | 1648.987 |
| 6 | 1326.196 | 1429.984 | 1785.499 | 1940.812 | 1780.344 | 2006.812 |
| 7 | 1318.260 | 1528.155 | 1984.102 | 1841.413 | 2226.196 | 1950.395 |

All measured browsers and guards exited zero. Each capture matched its
engine's exact RGBA reference and contained the 25 ordered posts and five
external classic scripts. The two cohorts on the new binary also checked
each JavaScript response SHA-256. Vox ran LibJS with its JavaScriptCore
context uninitialized. The 3 GiB guards adopted all seven Brave roots in
each cross-browser cohort and observed peaks of 1,129,201,664 and
1,138,409,472 bytes.

The prior Vox won seven pairs with 7.26% lower paired median elapsed time
at launch load averages of 7.41–8.68 on the 18-core host. The new production
Vox won six pairs with 13.06% lower paired median elapsed time and a
262.260 ms median paired lead at launch load averages of 61.54–67.81.
The slowest Vox divided by the fastest Brave was 1.107 in that cohort.

The same-build control used `VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS=0`.
Overlap reduced the median time to the last classic script request from
664.668 to 72.058 ms after the document request. Median sampled Vox main
thread CPU also fell from 794.285 to 723.625 ms. Overlap won three of seven
screenshot pairs. The median paired screenshot difference was an 11.310 ms
delay, with launch load averages of 67.03–85.38. The same-build elapsed results leave the contribution of overlap to the
cross-browser margin unresolved.

An earlier stock-bundle probe with the older opt-in preloader completed
three audited pairs. Their paired margins were 96.455, 50.176 and
13.194 ms in favor of preloading. The fourth control took 1349.898 ms,
then the volume ran out of space and the guard reported exit 1. Raising the LibJS heap thresholds avoided one collection in a separate
instrumented pair, with a 25.888 ms longer capture. Four GC markers
lengthened the measured marking pauses in another probe. A direct live
request returned HTTP 403.


## Deduplicating compiled stylesheet declaration lists

The 148-response archive rebuilt to the existing manifest digest
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
The replay used the 750 ms settle, the same 1024×768 viewport at 1×,
fresh profiles and the existing exact pixel and content checks. This
pass used the same launch-to-PNG endpoints described below.

Publication `20261203-061811-976de71f` used parallel production C and
executable SHA-256
`f40aa3a15e3a1e185b01cf65d31ef2f778d29ceb46c88b45de8552552f1d7a3b`.
It wrote 2,451,784 bytes for Reddit's main stylesheet, including 3,231
selector records and 2,798 declaration lists. In one instrumented pair,
`VOX_CSS_CACHE=0` reduced the main stylesheet's parse scope from
275,913,254 to 237,181,253 main-thread instructions. In a separate pair,
`VOX_DISABLE_STYLESHEET_RULE_CACHE=1` reduced the same scope from
283,202,694 to 248,926,422 instructions. The four captures passed the
exact reference checks and the two guards exited zero.

Separate timed cohorts used the same publication and alternated order
within each cohort. The in-memory syntax cache cohort began with default
Vox. Every capture matched its browser's existing exact reference and
passed the content checks. All browser, observer and guard exits were
zero. The 3 GiB guard adopted Brave and sampled 1,215,119,360 bytes in
the cross-browser cohort.

| Pair | Disk cache off (ms) | Default Vox (ms) | Syntax cache off (ms) | Default Vox (ms) | Default Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1658.977 | 1855.173 | 1944.686 | 1961.090 | 1571.007 | 1768.146 |
| 2 | 1425.513 | 1587.486 | 1899.053 | 2109.461 | 1502.646 | 1583.973 |
| 3 | 1866.772 | 1725.802 | 2062.853 | 1956.325 | 1468.707 | 1517.404 |
| 4 | 1652.229 | 1610.489 | 1937.108 | 1940.148 | 1578.108 | 1530.769 |
| 5 | 1638.362 | 1900.654 | 2124.856 | 1930.401 | 1554.136 | 1540.386 |
| 6 | 1944.079 | 1952.996 | 2098.716 | 2025.014 | 1660.902 | 1589.321 |
| 7 | 2006.255 | 1795.842 | 1970.249 | 1978.515 | 1651.449 | 1636.926 |

Each cache-off mode won four pairs, with median paired savings of
8.917 ms for the disk cache and 3.040 ms for the syntax cache. Launch
load ranged from 17.08 to 20.49 and 46.89 to 53.40 respectively. Both
caches remain enabled. Against Brave, default Vox won three of seven
pairs with a 13.750 ms median paired delay at launch load 49.18 to 72.74.

Commit `5da171dd8` builds the compiled cache's declaration lookup table
while collecting distinct lists. Lists share a record only when their
declarations match byte for byte in order, including importance and the
boundary between a property name and its value. The file layout and
reader still accept records that contain duplicate lists.

The focused `css/compiled_stylesheet_test.v` suite passed with staged V
`a140ebf0`, `-enable-globals`, `-memory-limit 10G`, default GC and
`-prealloc -gc none`. Both compilation and 3 GiB runtime guards exited
zero in those modes. The first two non-preallocated `-gc none` compile
attempts exited 1 when the volume ran out of space. A later parallel-C
retry completed and the `-gc none` suite exited zero.

A fresh launch of the control reproduced the exact RGBA hash and all
25 ordered posts. Inspecting its main stylesheet's lookup table found
2,080 distinct lists among 2,798 entries. Removing the duplicate records
and their source arrays would save 46,960 bytes in that image. The
production attempts `20261203-062731-7fdcbbbd` and
`20261203-063040-1ad59897` ran out of space while writing generated C.
A direct live request returned HTTP 403.

### Cache revisit and production storage

A focused preallocation probe parsed the exact 306,287-byte archived
stylesheet using V `a140ebf0`, `-memory-limit 10G`, `-enable-globals` and
`-prealloc -gc none`. The first process wrote a 2,404,824-byte record
with 2,080 distinct declaration lists, the predicted 46,960-byte
reduction. A fresh process mapped that record and reported 2,798
declaration lookups and 3,639 selector lookups served by the cache.
Both serialized all 2,784 accepted top-level CSSOM rules to the same
SHA-256 `0c3919954016f34a277f739643f776e9d2ab3c93b03ca4ba4da6a5862bb825ce`.
Both 3 GiB runtime guards and the compile guard exited zero.

Commit `b22dc2d3f` lets the macOS parallel build use the C backend from
`v.mod`. Explicit `-b c` caused V to retain an extra generated C file
beside the executable. A small split-production probe built and ran
with implicit C, explicit C and `-keepc`. It retained a 6,153,448-byte
translation in each explicit-retention case. The implicit build left no
C copy. The five parallel compiler tests passed.

The next shared build still ran out of space writing the initial C
translation (`20261203-063745-fec7cf61`). A 1 GiB RAM-backed compiler
scratch volume let the managed guard compile all 33 units. The first
attempt (`20261203-064013-c1a8d6a0`) failed when `install_name_tool` tried
to write a temporary executable on the full bundle volume. Commit
`e38ae7b6e` moves Mach-O relocation into compiler scratch. The three
focused relocation tests passed. With that fix, `20261203-064324-feb0cef4`
completed compilation and relocation, then ran out of space copying the
finished executable into the staged bundle. The automatic build of the
relocation commit (`20261203-064838-612dbc6b`) ran out of space generating
C for the helper.

### Published cache and worker selector comparison

Publication `20261203-065345-b03e2114` verified `b835cf861`. The managed
build used 33 parallel production C units, 1 GiB of RAM-backed compiler
scratch, and a 40 MiB on-disk reservation released after linking. The
build and smoke guards exited zero. The executable SHA-256 was
`2d2e5a50e87e9be4e6c06789ca7dac3afaa48f744d8d81099cde9f1e8516d086`.
A fresh browser wrote the 2,404,824-byte compiled stylesheet. A second
fresh browser mapped it and reported 2,798 declaration lookups and 3,639
selector lookups from the cache. The captures matched the exact Vox
reference and passed all post and LibJS audits. Both browser exits and the
guard exit were zero.

The two default cohorts and the selector experiment used this same
publication and the existing archive and capture conditions. The default
repeat started with Brave. All captures matched the existing RGBA
references and ordered-post audits. Every browser and guard exited zero.

| Pair | Default Vox (ms) | Brave (ms) | Default Vox repeat (ms) | Brave repeat (ms) | Worker selectors Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1807.284 | 2080.193 | 1973.961 | 1846.357 | 1807.515 | 1957.248 |
| 2 | 1866.855 | 1958.725 | 1898.691 | 1885.298 | 1999.994 | 1940.190 |
| 3 | 1817.162 | 1797.325 | 1868.397 | 1979.854 | 1992.688 | 1779.200 |
| 4 | 1812.934 | 1802.452 | 1843.062 | 1869.043 | 1739.610 | 1847.243 |
| 5 | 1800.297 | 1872.430 | 1849.746 | 1840.330 | 1747.791 | 1812.558 |
| 6 | 1928.222 | 1895.147 | 2011.604 | 1854.131 | 1744.865 | 1785.466 |
| 7 | 2067.162 | 1973.736 | 1880.561 | 1871.511 | 1943.249 | 1774.459 |

The default won five of 14 pairs and had a 9.949 ms median paired delay.
The selector experiment set `VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX=1` and
`VOX_PREPARE_PRELOADED_STYLESHEET_SELECTORS=1`. It won four of seven pairs
with a 40.601 ms paired median lead. The guards sampled peaks of
1,126,727,680, 1,204,109,312 and 1,140,408,320 bytes and adopted all Brave
roots. Launch load ranged from 58.42 to 68.64 and 61.66 to 69.23 for the
default cohorts and 67.11 to 92.15 for the selector cohort.

A separate diagnostic confirmed all 2,799 staged selector lists for the
large sheet were used. The detached arena used 28,311,584 bytes. The main
thread spent 88,658,913 instructions parsing and converting the stylesheet
with the worker result available and 276,875,808 in the default control.
These counts exclude worker instructions. Both captures passed the audits.

Two same-executable unprofiled comparisons alternated the worker options
and the default. Both arms used the same archive and fresh profiles and
retained OS filesystem and shader caches. The repeat started with the
default. Every launch passed the reference and content checks and every
exit was zero.

| Pair | Worker options (ms) | Default (ms) | Worker options repeat (ms) | Default repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1868.242 | 2008.371 | 1813.547 | 1803.174 |
| 2 | 1756.847 | 1814.565 | 1739.119 | 1806.948 |
| 3 | 1794.712 | 1983.684 | 1843.840 | 1794.636 |
| 4 | 2335.950 | 2126.193 | 1748.653 | 1938.563 |
| 5 | 2210.982 | 2266.351 | 1774.927 | 1772.347 |
| 6 | 1929.777 | 2238.634 | 1745.664 | 1786.569 |
| 7 | 1798.627 | 1790.231 | 1956.628 | 1981.388 |

Worker preparation saved 57.718 ms and 24.760 ms at the paired median,
winning five and four pairs respectively. Across both cohorts the paired
median saving was 48.138 ms. Launch load spanned 56.90 to 61.51 and 54.69
to 59.39. Peak guarded RSS was 759,136,256 and 761,905,152 bytes.

Commit `123a9d666` prefers both worker paths for HTTPS Old Reddit document
loads. The usual stylesheet parser still converts and validates the
result, and the worker publishes the response before doing any CSS work.
The size, arena, slot and concurrency limits are unchanged. The ordinary
fetch policy still applies to other document hosts. An explicit `0` in
either option controls its corresponding worker path.

The preloaded stylesheet suite passed under default GC, `-gc none` and
`-prealloc -gc none` with staged V `a140ebf0`, `-enable-globals` and the
10 GiB compiler limit. The preallocation suite also passed with selector
preparation disabled. The focused host test passed after compiling the
browser module normally. Its first invocation listed the same source
twice and the compiler rejected the duplicate. All successful runtime
checks ran under the 3 GiB guard.

### Published Old Reddit default

Publication `20261203-071249-20258008` verified `178f5ac6e`, which contains
the scoped worker policy. It used 33 parallel production C units and
executable SHA-256
`aa08f55c2d03f0e9b17154174540bb03327dad832d9a877523f65c20b1b3ffa7`.
The compilation and smoke guards exited zero. The compiler scratch volume
also held the temporary signing bundle using the change committed as
`b8a6982d7`. The focused test verified the entitlements and signature
after copying signed output across volumes. Changing a sealed resource
invalidated the signature as expected.

A separate diagnostic verified that the default consumed all 2,799
staged selector lists for Reddit's main stylesheet. The main-thread parse
scope was 86,733,724 instructions with the default and 275,144,842 with
both worker options explicitly disabled. Both matched the exact reference.

The repeat started with Brave. All captures matched their existing pixel
references and passed the same post and LibJS audits. Every browser and
observer exited zero. The 3 GiB guards adopted Brave and sampled peaks of
1,157,873,664 and 1,213,825,024 bytes. Launch load ranged from 29.97 to
41.18 in the first cohort and from 52.52 to 98.36 in the repeat.

| Pair | Default Vox (ms) | Brave (ms) | Default Vox repeat (ms) | Brave repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1526.564 | 1660.760 | 1689.070 | 1874.835 |
| 2 | 1689.686 | 1616.646 | 1772.603 | 1823.215 |
| 3 | 1777.447 | 1926.022 | 1943.476 | 1895.484 |
| 4 | 1761.439 | 1799.719 | 1881.179 | 2023.692 |
| 5 | 1813.260 | 1778.379 | 1846.351 | 1965.390 |
| 6 | 1745.398 | 1615.227 | 1725.421 | 1751.071 |
| 7 | 1763.828 | 1761.414 | 1832.758 | 1781.123 |

Vox won three pairs in the first cohort with a 2.414 ms paired median
delay. It won five in the repeat with a 50.612 ms paired median lead.
Across all 14 pairs it won eight, with a 31.965 ms median paired lead.
The production build also carries concurrent source changes. The
same-executable comparisons isolate the worker policy. The live listing
returned HTTP 403 again.

One final same-executable production cohort compared the scoped default
against both options set to `0`. All 14 captures matched their exact
reference and passed the content checks. All exits were zero. The guard
sampled 759,300,096 bytes and launch load ranged from 68.59 to 89.55.

| Pair | Old Reddit default (ms) | Both worker options disabled (ms) |
| ---: | ---: | ---: |
| 1 | 1816.944 | 1916.495 |
| 2 | 1876.797 | 1897.805 |
| 3 | 1730.932 | 1776.216 |
| 4 | 1697.467 | 1733.247 |
| 5 | 1604.615 | 1594.883 |
| 6 | 1554.117 | 1626.259 |
| 7 | 1545.245 | 1559.719 |

The default won six of seven pairs and saved 35.781 ms at the paired
median.

## Preparing the large Reddit stylesheet on a worker

The 306,287-byte Reddit stylesheet exceeded the 32 KiB limit for staging
stylesheet syntax on a fetch worker. Commit `b45ca20d9` adds a separate slot
for input up to 512 KiB and a retained arena up to 64 MiB, with one large
preparation running at a time. The fetch worker publishes the response
before parsing it. The owner claims matching staged syntax when available
and performs normal CSSOM conversion.

Focused tests with staged V `a140ebf0`, `-enable-globals`,
`-memory-limit 10G` and `-prealloc -gc none` passed. A 268,116-byte
sheet converted all 4,096 rules after its worker exited, retained the
last rule's relative URL, and coexisted with all four small-sheet slots.
The small-only control passed the same focused suite.

Production publication `20261203-055742-ffb8b67a` verified `b45ca20d9`,
passed headless smoke, and used parallel production C. Its executable
SHA-256 was
`d82bc7321a483a197e4e233052268f176274f7123bdcf6ca2c8900c8d2e93db0`.
The exact 148-response replay manifest remained
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.
All comparisons used fresh processes and profiles, LibJS in Vox, the
same 750 ms settle, and the existing 1× references at 1024×768.
OS filesystem and graphics caches were retained. Vox's endpoint was the
PNG end marker observed by the launch harness, which also polled Vox's
threads. Brave's endpoint included CDP delivery of the encoded PNG.
The capture commands ran without browser stage instrumentation in the
timed cohorts. Brave reported Chromium `158.0.8127.92`. Its executable
and framework SHA-256 hashes were
`16db606608c3101c4a2deace5822ec948acc4be8de524c0108e81356767fdcd3`
and `eba91727c2d8408bd397d776c9561bc0480d75cbc671318e42517e7e1c8c1ecc`.

Two instrumented pairs confirmed each worker result was used. The
306,287-byte sheet staged 2,787 rules in a 22,714,544-byte arena. All four
captures passed the content and pixel audits. The 3 GiB guard exited zero
and sampled 765,657,088 bytes at peak. The table counts instructions on the
main thread. Worker instructions are outside these scopes.

| Pair | Small-only CSS instructions | Large worker CSS instructions | Small-only Reddit sheet parse | Large worker Reddit sheet parse |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 351,600,471 | 216,642,117 | 278,978,705 | 143,678,403 |
| 2 | 346,502,831 | 218,907,178 | 274,703,523 | 145,762,163 |

Two unprofiled cohorts compared large staging to
`VOX_SMALL_PRELOADED_STYLESHEET_SYNTAX_ONLY=1` on the same executable.
The repeat started with the control. Every capture matched Vox's exact
reference and passed the document, post and execution-backend checks.
All exits were zero. Launch load ranged from 20.71 to 26.82 in the first
cohort and from 11.39 to 13.64 in the second. The guards sampled
761,249,792 and 757,874,688 bytes respectively.

| Pair | Large worker first (ms) | Small-only first (ms) | Large worker repeat (ms) | Small-only repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1329.593 | 1380.117 | 1579.282 | 1626.553 |
| 2 | 1584.734 | 1401.504 | 1580.281 | 1666.093 |
| 3 | 1654.203 | 1520.643 | 1438.541 | 1432.214 |
| 4 | 1577.963 | 1546.363 | 1567.255 | 1475.362 |
| 5 | 1540.153 | 1373.655 | 1476.243 | 1450.108 |
| 6 | 1367.258 | 1357.571 | 1755.964 | 1497.142 |
| 7 | 1370.123 | 1370.725 | 1470.444 | 1500.193 |

Large staging finished first in two and three pairs. Its median paired
launch-to-PNG delays were 31.600 ms and 6.327 ms. Commit `cfac51ec5`
keeps large staging opt-in with `VOX_LARGE_PRELOADED_STYLESHEET_SYNTAX=1`.
The focused suite passed again with checks for the default limit and the
opt-in path.

Before the default switch, two alternating Brave cohorts ran against the
large-staging publication. The repeat started with Brave. Every capture
passed its existing exact RGBA reference and all exits were zero. The
3 GiB guards adopted Brave's processes and sampled 1,129,168,896 and
1,178,370,048 bytes. Launch load ranged from 16.22 to 20.95 and from
12.30 to 14.51 respectively.

| Pair | Vox first (ms) | Brave first (ms) | Vox repeat (ms) | Brave repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1374.817 | 1380.665 | 1910.516 | 1939.809 |
| 2 | 1404.216 | 1406.536 | 1781.829 | 1946.041 |
| 3 | 1499.393 | 1553.949 | 1768.912 | 1880.995 |
| 4 | 1389.236 | 1574.449 | 1733.452 | 1769.468 |
| 5 | 1568.593 | 1559.167 | 1627.751 | 1776.255 |
| 6 | 1556.256 | 1553.750 | 1466.779 | 1501.378 |
| 7 | 1607.209 | 1641.207 | 1370.310 | 1539.910 |

Vox won five pairs in the first cohort and all seven in the second.
The paired median leads were 5.848 ms and 112.083 ms, with a 35.308 ms
paired median lead across all 14. The comparison shows what that published
build did against Brave. The same-binary runs isolate stylesheet staging.
Direct live access continued to return HTTP 403.

The next parallel-C publication, `20261203-060006-29eddcf3`, had the same
verified build inputs. It ran another Brave comparison with the old
small-only control enabled, matching the new gate's default behavior.
Executable SHA-256 was
`6b88691d0cbdd24cecc63c151721d6f3b45f40578db9fb4396a007d575e4e23d`.
All captures matched and all exits were zero. Host launch load ranged
from 34.54 to 43.91. The 3 GiB guard adopted the Brave processes and
sampled 1,125,548,032 bytes at peak.

| Pair | Small-only Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 1855.649 | 1810.122 |
| 2 | 1972.339 | 1885.430 |
| 3 | 1770.010 | 1673.130 |
| 4 | 1849.895 | 1711.099 |
| 5 | 1938.056 | 1968.899 |
| 6 | 1640.009 | 1778.363 |
| 7 | 1672.562 | 1938.045 |

Vox won three pairs and its median paired delay was 45.527 ms. The
earlier cross-browser wins and this result were recorded at different
levels of host contention. The focused test verifies the new source gate.

### Published default

Receipt `20261203-060242-4c189be2` exited 1 with disk-space errors during
parallel preprocessing and single-unit compilation. The next shared
publication, `20261203-060711-5221598c`, verified `cfac51ec5` and passed
headless smoke using 33 parallel production C units. Executable SHA-256
was `58e58ade22b364559ea810159bece094a37926eaf4cbdb331d2e3d6f669aa162`.
An instrumented pair matched both Vox references and confirmed that only
the explicit opt-in consumed the worker result for the 306,287-byte sheet.
Both browser exits and the guard exit were zero.

| Pair | Default Vox (ms) | Brave (ms) | Default Vox repeat (ms) | Brave repeat (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1793.989 | 1642.510 | 1393.700 | 1462.241 |
| 2 | 1742.849 | 1717.795 | 1350.510 | 1516.055 |
| 3 | 1711.425 | 1731.257 | 1506.189 | 1450.665 |
| 4 | 1793.909 | 1771.060 | 1437.126 | 1417.464 |
| 5 | 1741.591 | 1664.261 | 1441.901 | 1473.655 |
| 6 | 1898.410 | 1781.714 | 1668.253 | 2093.110 |
| 7 | 1647.735 | 1862.050 | 1432.009 | 1465.651 |

Vox won two pairs and its median paired delay was 25.054 ms. Every
capture passed the exact references and content audits. Browser, observer
and guard exits were zero. The 3 GiB guard adopted the Brave processes
and sampled 1,200,078,848 bytes. One-minute load ranged from 39.31 to
57.00 at launch on the 18-CPU host. This build includes concurrent source
changes. The earlier same-executable runs isolate the stylesheet change.

The repeat started with Brave. All captures passed the same audits and all
exits were zero. Vox won five pairs with a 33.643 ms paired median lead at
one-minute load 17.48 to 21.43. The guard adopted Brave and sampled
1,121,419,264 bytes. Across these two cohorts, Vox won seven of 14 pairs
with a median paired lead of 0.085 ms.

The next attempt used an 849-pixel Brave window after automatic
calibration chose the wrong toolbar offset. All seven Brave launches
produced a 1024×712 viewport. Vox produced all seven exact references at
1024×768, and browser exits were zero. The observer and guard exited 1.
The table preserves the timings from this invalid cohort.

| Pair | Default Vox (ms) | Brave at 712 px (ms) |
| ---: | ---: | ---: |
| 1 | 1331.557 | 1390.347 |
| 2 | 1334.926 | 1385.191 |
| 3 | 1338.484 | 1402.722 |
| 4 | 1342.687 | 1383.756 |
| 5 | 1353.074 | 1403.668 |
| 6 | 1363.088 | 1418.325 |
| 7 | 1379.300 | 1388.278 |

One more cohort reused the previously validated 905-pixel outer window
and verified the viewport and reference again on every launch. All 14
captures passed and all exits were zero. The guard adopted Brave and
sampled 1,129,234,432 bytes. Launch load ranged from 13.03 to 16.37.

| Pair | Default Vox (ms) | Brave (ms) |
| ---: | ---: |
| 1 | 1750.180 | 1748.703 |
| 2 | 1917.652 | 1820.929 |
| 3 | 1889.995 | 1923.488 |
| 4 | 1660.766 | 1866.553 |
| 5 | 1712.050 | 1693.010 |
| 6 | 1637.590 | 1718.473 |
| 7 | 1596.360 | 1519.643 |

Vox won three pairs and had a 1.477 ms median paired delay. Across the
three valid default cohorts, Vox won 10 of 21 pairs with a 1.477 ms median
paired delay. The default has yet to show a repeatable lead. The next
shared build attempt, `20261203-061058-c380cc61`, exited 1 when compilation
ran out of disk space.

A same-executable pilot also disabled the persistent bytecode cache with
`VOX_LIBJS_CODE_CACHE=0`. The first default launch exited zero but failed
to write its PNG because the volume ran out of disk space. The other 13
launches exited zero and matched the exact reference and content audit.
The observer and guard exited 1. All attempts are retained below. The
cache policy remains unchanged.

| Pair | Bytecode cache disabled (ms) | Default Vox (ms) |
| ---: | ---: | ---: |
| 1 | 2017.367 | PNG write failed |
| 2 | 2450.962 | 2026.203 |
| 3 | 1953.896 | 1801.908 |
| 4 | 1761.261 | 1791.125 |
| 5 | 1700.415 | 1404.598 |
| 6 | 1403.653 | 1480.811 |
| 7 | 1622.100 | 1585.090 |

## Overlapping initial classic script downloads

The initial navigation scanner can identify up to six cross-site classic
scripts with ordinary fetch settings. Only the live parser element can use
one of those responses and schedule execution. The navigation scope cancels
outstanding downloads if the document changes.

Candidates use simple script attributes and a matching HTTP scheme. The
scanner excludes responses with content security, embedder, or referrer
policy headers and markup with unsupported policy pragmas. Speculative
transport requires a request without cookies, stops on redirects and
responses that set cookies, and caps decoded bodies at 4 MiB. The ordinary
element request handles an unavailable speculative response. The element
checks current cookies and document policy before using a speculative
response.

The navigation regression withheld the first script while the second request
completed, then verified browser-visible execution order and `currentScript`.
It also exercised a failed speculative request followed by a successful live
request. The navigation suite passed with staged V `a140ebf0` and
`-prealloc -gc none`. The focused browser network suite passed with V at
`c61dd27f96` under default GC and `-gc none`, including the decoded-body
limit and responses that would redirect or set cookies. The existing
cancellable transport tests passed as well. The C compiler runs used
`-enable-globals` and `-memory-limit 10G`, and the guards exited zero.

The comparison uses the previous 148-response replay manifest
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`,
with all five external script bodies and both exact RGBA references.

### Requests started alongside the stylesheets

Commit `d472f2afc` starts script downloads alongside the stylesheet batch.
Production publication `20261203-053422-da85b228` verified that commit and
passed headless smoke. It used parallel production C and executable SHA-256
`2ab32bcfcab591e026cafad3571aec7c3c51f583c8b5ef41d7726b8d1f0d8577`.
The control set `VOX_DISABLE_INITIAL_CLASSIC_SCRIPT_PRELOADS=1` on the same
binary. Both arms used fresh processes and profiles and a 750 ms settle.
Every capture passed the exact-pixel, ordered-post, and LibJS audits. Each
trial requested each external script once, and all exits were zero. The
3 GiB guard sampled 774,455,296 bytes. Launch load ranged from 66.81 to
100.40 on the 18-CPU host.

| Pair | Overlap PNG (ms) | Serial PNG (ms) | Overlap last script (ms) | Serial last script (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 2265.472 | 2172.999 | 101.654 | 933.301 |
| 2 | 2559.830 | 1922.701 | 95.542 | 771.476 |
| 3 | 2141.831 | 2224.360 | 82.828 | 919.004 |
| 4 | 2101.510 | 2048.630 | 123.415 | 833.390 |
| 5 | 2434.312 | 2341.736 | 80.622 | 958.235 |
| 6 | 2491.038 | 2005.084 | 63.353 | 782.179 |
| 7 | 2442.053 | 2128.686 | 75.413 | 941.670 |

The script offsets start at the main request at the replay server. The
five script requests spanned 8.664–20.789 ms with overlap and
571.848–750.018 ms in the serial control. Launch-to-PNG worsened in six
pairs with a median paired delay of 92.577 ms. In pair 1, the replay
recorded the last stylesheet request at 102.7 ms with overlap and 61.8 ms
with serial scripts. Requests for the favicon and initial page images
started roughly 200 ms later with overlap.

The separate Brave attempt under load 41.91–62.74 retained the same
750 ms settle and references. Brave's fourth capture differed by 2,610
pixels in thumbnail regions. All browser exits were zero and the driver
rejected the cohort with exit 2. The 3 GiB guard adopted the Brave processes
and sampled 1,199,177,728 bytes.

| Pair | Vox (ms) | Brave (ms) | Brave pixels changed |
| ---: | ---: | ---: | ---: |
| 1 | 2327.155 | 2160.875 | 0 |
| 2 | 2395.757 | 1902.635 | 0 |
| 3 | 2027.066 | 1785.617 | 0 |
| 4 | 1798.675 | 2218.790 | 2610 |
| 5 | 2300.493 | 2115.873 | 0 |
| 6 | 2331.840 | 1795.716 | 0 |
| 7 | 1764.072 | 2010.635 | 0 |

### Requests started after the stylesheet barrier

Commit `37920fa99` starts script downloads after the stylesheet batch
completes and before document installation. An already buffered script
response uses the parser's existing synchronous cache path. The guarded
navigation test passed again and verified that the scripts waited for a
withheld stylesheet, that the second script could download first, and
that the live parser retried a failed speculative response in order.

Production publication `20261203-054317-c2a88c19` included `37920fa99`,
passed headless smoke, and used parallel production C. Its executable SHA-256
was `3d8b23e30e866ed2e89e52f0963fc8f82c38ac6d9d24b9b0a2bde021718c79ab`.
On the same-executable serial control, the five requests spanned
603.276–749.159 ms. With speculation after the stylesheet barrier they
spanned 2.747–13.276 ms. All 14 captures passed the browser identity, content,
and exact-pixel checks. All processes and the 3 GiB guard exited zero. The
guard sampled 845,496,320 bytes and launch load ranged from 21.01 to 56.36.

| Pair | Speculation PNG (ms) | Serial PNG (ms) | Speculation last script (ms) | Serial last script (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 2006.683 | 2189.712 | 327.728 | 821.730 |
| 2 | 2086.784 | 2187.198 | 214.987 | 936.284 |
| 3 | 2393.545 | 2195.860 | 337.386 | 971.364 |
| 4 | 2274.379 | 2227.527 | 304.084 | 985.321 |
| 5 | 2357.712 | 2243.442 | 330.762 | 923.789 |
| 6 | 2273.795 | 2246.386 | 254.963 | 954.761 |
| 7 | 2317.804 | 2210.954 | 322.043 | 966.602 |

The last external request arrived 632.718 ms earlier by the difference of
medians. Launch-to-PNG was slower in five pairs with a median paired delay
of 46.852 ms.

The seven-pair Brave comparison used the same bundle. Every Vox capture
matched. Brave pair 5 differed by 2,610 thumbnail pixels. Browser exits
were zero, the comparison exited 2 for the pixel mismatch, and the guard
reported remaining children and returned 125. It adopted the Brave roots
and sampled 1,178,992,640 bytes. Launch load ranged from 56.73 to 71.88.

| Pair | Vox (ms) | Brave (ms) | Brave pixels changed |
| ---: | ---: | ---: | ---: |
| 1 | 2301.844 | 2122.019 | 0 |
| 2 | 2364.488 | 2081.472 | 0 |
| 3 | 2457.730 | 2131.353 | 0 |
| 4 | 2340.346 | 2136.980 | 0 |
| 5 | 2247.470 | 2160.556 | 2610 |
| 6 | 2123.562 | 1989.280 | 0 |
| 7 | 2039.769 | 2015.786 | 0 |

Commit `df8bb612f` keeps serial parser requests as the default based on
the two same-binary results. Set `VOX_PRELOAD_INITIAL_CLASSIC_SCRIPTS=1`
to enable speculation. The focused navigation suite passed again with
checks for the default, the opt-in, and content-security-policy exclusion.
The live listing again returned HTTP 403 from this host.

Production publication `20261203-054819-6747dbbe` included `df8bb612f`
and passed headless smoke with executable SHA-256
`df3d22f395ce2966c720cd963c4bbc325597e46e2cee8b8fef559e487eb72325`.
A single probe verified the switch in that bundle. The five requests
spanned 3.972 ms with the opt-in and 674.128 ms with the default. Both
captures matched the existing Vox reference, both browser exits were
zero, and the guard sampled 826,048,512 bytes and exited zero.

The final default-path comparison used that same executable and Brave
with the existing references and 750 ms settle. Vox passed all seven
content, engine, and pixel audits. Two Brave captures differed from its
reference. Browser exits were zero and the driver rejected the cohort
with exit 2. The 3 GiB guard adopted all Brave roots and sampled
1,129,168,896 bytes. Launch load ranged from 43.48 to 64.90.

| Pair | Default Vox (ms) | Brave (ms) | Brave pixels changed |
| ---: | ---: | ---: | ---: |
| 1 | 2116.541 | 1948.818 | 0 |
| 2 | 2324.872 | 2071.490 | 0 |
| 3 | 1988.354 | 1933.066 | 0 |
| 4 | 2068.007 | 2137.868 | 0 |
| 5 | 2055.213 | 2041.594 | 2610 |
| 6 | 2295.351 | 2174.202 | 0 |
| 7 | 2167.445 | 2133.674 | 2 |

## Limiting early discovery to stylesheet URLs

The initial response worker uses tokenized discovery to start stylesheet
requests during window setup. It previously resolved the listing's 25 image
URLs and five external script URLs before discarding them. The stylesheet
scan now skips those resolutions and retains the full eligibility scan, raw
text handling, and stylesheet order in `eb87206a5`. Normal navigation
discovery collects all resource types.

The `resources/tokenized_preloads_test.v` suite built and passed with staged
V `a140ebf0`, C, `-enable-globals`, `-prealloc -gc none`, and the 10 GiB
compiler limit. The test compares stylesheet-only and full discovery,
including duplicate resource URLs and rejected markup after an eligible
stylesheet link. The guarded compiler and test process each exited zero.

The reconstructed 148-response replay initially produced two Vox references
82 pixels apart. The differing pixels were digits in Reddit's live relative
timestamps. The following launch-to-PNG attempt used production executable
`4886e5e7669c1e690caeb57f601570e83a0f15fdb08809d7b832a8199c347014`
with its existing startup stylesheet preload and the 750 ms settle. All
browser exits were zero. The driver rejected the cohort with exit 2.
The 3 GiB guard adopted the Brave processes and sampled 1,123,139,584 bytes.
Launch load ranged from 158.42 to 185.23 on the 18-CPU host.

| Pair | Vox (ms) | Brave (ms) | Vox pixels changed |
| ---: | ---: | ---: | ---: |
| 1 | 3146.986 | 2606.367 | 82 |
| 2 | 2733.762 | 2516.050 | 0 |
| 3 | 2943.232 | 2434.707 | 82 |
| 4 | 3131.346 | 2905.953 | 82 |
| 5 | 3319.026 | 2800.717 | 82 |
| 6 | 2946.329 | 2566.176 | 82 |
| 7 | 3039.940 | 2541.137 | 0 |

The subsequent replay pins the original timestamp formatter's clock to the
recorded Reddit response time. All five external scripts retain their bytes.
Every capture was compared with the existing exact RGBA references. The
replay manifest SHA-256 is
`bc7fca47c9feaa4620e169d73bc948fe1a52ffcd6691315b56f8402dd25ce947`.

Every Vox capture then matched. One Brave capture differed by 8,099 thumbnail
pixels and the driver rejected the cohort with exit 2. All browser exits
were zero. The 3 GiB guard sampled 1,181,876,224 bytes and adopted the Brave
processes. The 18-CPU host's launch load ranged from 179.97 to 197.60.

| Pair | Vox (ms) | Brave (ms) | Brave pixels changed |
| ---: | ---: | ---: | ---: |
| 1 | 3346.892 | 2747.470 | 0 |
| 2 | 3067.260 | 2770.895 | 8099 |
| 3 | 3027.715 | 2681.516 | 0 |
| 4 | 3038.933 | 2740.010 | 0 |
| 5 | 3354.452 | 2737.350 | 0 |
| 6 | 3071.189 | 2692.917 | 0 |
| 7 | 2987.341 | 2443.224 | 0 |

Production publication `20261203-051156-e809da82` verified `eb87206a5`,
passed headless smoke, and used parallel production C with V `a140ebf0`.
The executable SHA-256 was
`878b872b272dca5cd17816fbef03e31e773be61676410665edcc3b0de2804b76`.
Seven same-executable pairs alternated the default and
`VOX_EARLY_NAVIGATION_COLLECT_ALL_RESOURCES=1`. Every fresh LibJS process
loaded all 25 posts, had zero JavaScript diagnostics, kept JavaScriptCore
uninitialized, and matched the prior Vox RGBA reference exactly. All
browser and guard exits were zero. The 3 GiB guard sampled 482,164,736 bytes
and launch load ranged from 74.08 to 87.20.

| Pair | Full scan PNG (ms) | CSS-only PNG (ms) | Full scan first CSS (ms) | CSS-only first CSS (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 2962.783 | 3171.559 | 51.429 | 52.376 |
| 2 | 3009.276 | 2772.900 | 40.875 | 48.945 |
| 3 | 2864.499 | 2716.093 | 79.332 | 54.015 |
| 4 | 2692.182 | 2876.152 | 40.947 | 55.719 |
| 5 | 2583.932 | 2782.658 | 76.797 | 58.423 |
| 6 | 3213.631 | 2901.017 | 50.174 | 41.231 |
| 7 | 2709.739 | 2694.206 | 69.848 | 53.285 |

The first stylesheet request, measured relative to the main request at the
replay server, moved forward in four pairs with an 8.943 ms median paired
saving. Launch-to-PNG improved in four pairs with a 15.533 ms median paired
saving. The wall times varied substantially under host contention.

Seven further pairs compared the published default with Brave using fresh
processes, the same replay and existing per-browser references, and a 750 ms
settle. All 14 PNGs matched exactly and the content and backend audits passed.
All exits were zero. The 3 GiB guard adopted the Brave processes and sampled
1,177,223,168 bytes. Launch load ranged from 69.20 to 92.86.

| Pair | Vox with stylesheet-only discovery (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 2837.674 | 2401.047 |
| 2 | 2709.797 | 2905.906 |
| 3 | 2873.589 | 2344.255 |
| 4 | 2699.311 | 2539.982 |
| 5 | 2773.009 | 2526.758 |
| 6 | 2775.337 | 2422.454 |
| 7 | 2985.246 | 2600.053 |
| Median | 2775.337 | 2526.758 |

Vox won one pair. Its median paired delay was 352.883 ms. In the first
pair, the replay saw the first stylesheet at 52.365 ms for Vox and 41.505 ms
for Brave after the main request. Vox's five external script requests
arrived at 412.985, 651.825, 1007.458, 1388.717, and 1428.064 ms. Brave's
arrived at 122.432, 124.741, 135.310, 140.345, and 169.853 ms. These offsets
include the browsers' scheduling and local replay transport.

## Starting stylesheet requests during window setup

The 370,247-byte listing exceeded the 256 KiB limit for stylesheet discovery
on the initial response worker. Commit `53b8735d1` raises the limit to 512 KiB
and keeps the existing tokenized eligibility checks and stylesheet commit
barrier. The navigation regression uses a 360 KiB document and verifies that
the request starts before the navigation is polled and its CSS applies before
the new page is shown. The focused `navigation/fetch_state_test.v` C build
and test passed with staged V `42d828b5`, `-enable-globals`, the 10 GiB
compiler limit, `-parallel-cc`, and `-prealloc -gc none`.

Production publication `20261203-045117-85689a37` verified source at
`53b8735d1` with concurrent dirty inputs, parallel C, and compiler
`a140ebf0`. It passed headless smoke after an earlier build ran out of disk
space. Executable SHA-256 was
`e525082487ae4cad82ace6b4e58164b6a1fd7454abf42c6b44f33b7e3142b718`.

Four alternating same-binary pairs isolated the stylesheet path with
`VOX_DISABLE_EARLY_NAVIGATION_STYLESHEETS=1` as the control. All eight PNGs
matched the Vox reference and all processes exited zero. The columns for CSS
use the time between the main-resource and first stylesheet requests at the
replay server. The launch-to-PNG measurement used a 250 ms settle.

| Pair | Control PNG (ms) | Preload PNG (ms) | Control CSS (ms) | Preload CSS (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 940.191 | 1042.066 | 142.099 | 35.697 |
| 2 | 861.396 | 814.486 | 120.130 | 30.008 |
| 3 | 852.619 | 799.524 | 110.294 | 38.690 |
| 4 | 859.397 | 884.562 | 106.558 | 47.736 |

The first stylesheet request moved forward in all four pairs, with a median
advance of 80.863 ms. PNG timing improved in two pairs, with a median paired
saving of 10.872 ms. Host load at launch ranged from 20.61 to 22.14.

Two seven-pair Vox/Brave cohorts used that same published executable, the
same 148-response manifest and existing per-browser RGBA references, fresh
profiles and caches, and the 750 ms settle. Timing began at the Vox process
launch or Brave LaunchServices request and ended at the complete native
PNG or the DevTools PNG written by the observer. The second cohort began
with Brave. The executable, runtime inputs, Brave framework, archive, and
references retained their hashes throughout both cohorts. Vox executed
LibJS without initializing JavaScriptCore. Every capture matched all 25
ordered post IDs, the viewport, and its own browser's reference exactly.

| Pair | First Vox (ms) | First Brave (ms) | Repeat Vox (ms) | Repeat Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1345.532 | 1422.059 | 1767.073 | 1786.561 |
| 2 | 1480.678 | 1391.537 | 1774.660 | 1962.828 |
| 3 | 1626.213 | 1600.074 | 2071.339 | 2052.152 |
| 4 | 1488.231 | 1508.092 | 1913.721 | 2070.114 |
| 5 | 1446.532 | 1582.762 | 1742.373 | 1804.519 |
| 6 | 1650.303 | 1637.879 | 1484.390 | 1590.828 |
| 7 | 1576.428 | 1657.055 | 1512.358 | 1619.340 |
| Median | 1488.231 | 1582.762 | 1767.073 | 1804.519 |

Vox won four pairs in the first cohort and six in the second. Median paired
savings were 19.862 and 106.437 ms. Across all 14 pairs, the median paired
saving was 69.337 ms. Pooled browser medians were 1601.320 ms for Vox and
1628.610 ms for Brave. The timing ranges overlapped in both cohorts. Host
launch load ranged from 16.25 to 19.12 and from 12.93 to 15.81 respectively.
All browser and guard exits were zero. Both 3 GiB guards adopted the Brave
processes and sampled peaks of 1,142,718,464 and 1,211,023,360 bytes. The
browser comparisons include both code changes, concurrent build inputs,
and changing host load. The same-binary comparisons isolate each change.

A separate direct live visit from production executable `4886e5e7` with
the same build-input hash reached `Welcome to Reddit` at `/login/` and
found zero posts. The timing result applies to the archived listing.

## Deferring native-cache keys on a cold visit

Commit `2c0473013` defers native-cache key construction and disk lookups
when a LibJS document creates a fresh native-cache directory. The VM retains
each executable until the existing idle scheduler resolves at most 128 keys
per turn. Existing directories keep first-execution lookup. Module bodies
register their keys eagerly because evaluation can release their bytecode.
The ordinary record lookup at idle can use code a sibling compiler has
published in the meantime.

The replay rebuilt all 148 responses and matched both original RGBA references
from December 3. The new cold browser cohorts used a 750 ms settle in both
browsers to give the thumbnails more time to reach the captured frame. The
manifest SHA-256 was
`d8adedea7cee6cb3d3a277d7f79e2a746123dc28e1947a7ef6067654d60c44ab`.
The exact-pixel references, 25 ordered post IDs, scale, viewport, fresh
profiles, and launch-to-PNG boundary were the same as before. Live access
again returned HTTP 403.

The baseline used publication `20261203-042108-6eb11871` with executable
SHA-256 `ecbe7b2dc243ae7123510ebd180d61beea2b9052276cdd0db00db98e77fd7d3d`.
Publication `20261203-043541-b8de2d8c` verified the source at `2c0473013`
and contained the new path. Its executable SHA-256 was
`8fd682f0e597e7b1d618c5ed07a0407eb9da5f360f76bd88537777298ae36df2`.
Both used parallel production C. The compiler changed from the baseline's
`42d828b5` to `a140ebf0`, and the source also included concurrent changes.

| Pair | Baseline Vox (ms) | Brave (ms) | Updated Vox (ms) | Brave (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1839.596 | 1793.396 | 2042.193 | 1912.141 |
| 2 | 1967.263 | 1954.208 | 1886.241 | 1874.293 |
| 3 | 2029.874 | 1983.713 | 1910.547 | 2022.407 (scroll offset 728) |
| 4 | 1811.354 | 1817.618 | 2108.971 | 1978.788 |
| 5 | 1836.700 | 2047.603 | 1993.346 | 2035.889 |
| 6 | 1814.849 | 1804.757 | 2135.708 | 2085.494 |
| 7 | 1785.101 | 1670.694 | 2133.218 | 1998.346 |

Every baseline capture passed. Vox won two pairs and the browser medians
were 1836.700 and 1817.618 ms. Every updated Vox capture matched and held
1,383 deferred executables at capture, with zero recorded native-cache
misses. The updated cohort failed with exit 1 because Brave had scrolled in
pair 3 after the readiness check. All browser exits were zero. Launch load
ranged from 23.23 to 34.35 in the baseline and from 112.64 to 130.78 in the
updated cohort. The 3 GiB guard sampled peaks of 1,214,676,992 and
1,176,190,976 bytes.

Publication `20261203-044245-f4d79a3e` rebuilt the same verified source inputs
with the baseline compiler `42d828b5`. Its executable SHA-256 was
`6dc18dce2d17dc10fc23d6bd9a69260bb0cdeaedf26908d42877dd4f95f9b289`.
The Brave observer restored and verified a zero scroll offset immediately
before the PNG. All 14 references matched and all browser and guard exits
were zero. The 18-CPU host's launch load ranged from 68.00 to 82.68, and the
3 GiB guard sampled 1,166,311,424 bytes at peak.

| Pair | Compiler-matched Vox (ms) | Brave (ms) |
| ---: | ---: | ---: |
| 1 | 2248.133 | 1978.937 |
| 2 | 2365.677 | 1950.995 |
| 3 | 2228.775 | 2059.725 |
| 4 | 2139.546 | 2255.484 |
| 5 | 2013.359 | 1901.544 |
| 6 | 2303.741 | 2177.181 |
| 7 | 2376.905 | 1963.557 |
| Median | 2248.133 | 1978.937 |

Vox won one pair and the median paired delay was 169.050 ms. In the first
pair, 373.820 ms elapsed from the main response to the first stylesheet
request at the replay server in Vox, versus 28.209 ms in Brave.

Four same-binary, unprofiled pairs alternated the default with
`VOX_LIBJS_NATIVE_CACHE_DEFER_KEYS=0`. Each run had a fresh profile and
used a 250 ms settle. All eight PNGs were byte-for-byte identical, and all
browser and guard exits were zero.

| Pair | Eager lookup (ms) | Deferred lookup (ms) | Time saved (ms) |
| ---: | ---: | ---: | ---: |
| 1 | 1653.702 | 1617.963 | 35.739 |
| 2 | 1702.153 | 1591.681 | 110.472 |
| 3 | 1848.290 | 1609.535 | 238.756 |
| 4 | 1733.080 | 1544.256 | 188.824 |

The median paired saving was 149.648 ms. The host's one-minute load ranged
from 130.48 to 132.41. Two instrumented pairs with identical PNGs and 27
JavaScript stage calls per visit recorded 2,148,030,237 and 2,149,551,739
exclusive main-thread JavaScript and binding instructions with deferral.
Eager lookup used 2,216,187,132 and 2,218,794,113 instructions.

The focused LibJS native-cache suite passed in default GC, `-gc none`, and
`-prealloc -gc none` with V `0.5.2 3c6a222` at `c61dd27f96`,
the C backend, `-enable-globals`, and the 10 GiB compiler limit. The
upstream AST suite again matched 99 of 100 fixtures and reported the known
`classes.js` mismatch. Three standalone browser integration test builds
were stopped by the 12 GiB guard, including the retry with the staged
compiler. The production bundle built and passed headless smoke.

A separate two-response browser fixture exercised author code before and
after idle compilation. The first process compiled five executables and
entered native code three times. Its timed callback produced the expected
`Callback value 42` title. A fresh process with `/usr/bin/false` as its
compiler hit all five cached executables, entered native code eight times,
and produced the same title and identical PNG. Capture and shutdown both
reported zero pending executables, misses, invalid records, and compiler
invocations in the fresh process. Both browser and guard exits were zero.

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
