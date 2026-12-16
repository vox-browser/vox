# BBC CSS replacement and flex layout, 14 December 2026

## Production CSS results

Enabling b98316f00 and 8986c34f8 together saved **7.14%** at the median
on the sealed BBC homepage. Median launch through encoded document PNG
fell from 23671032888.5 to 21982033054 observed CPU instructions. All
eight pairs improved. Maximum candidate divided by minimum control was
0.9872, short of a conservative 10% reduction. This measures CPU work
including startup. Live elapsed rendering time remains unverified.

The guarded driver used bbc_browser_instructions.prepare_capture and
bbc_three_browser_instructions.measure with --capture-reference and
--timeout 60. Control set VOX_RETAIN_STYLE_WORK=1 and
VOX_EAGER_SHEET_INSERTIONS=1 in the same executable. Control ran
first in odd rounds and second in even rounds. The separate control
pilot used 23744193937 instructions. All captures passed the 87-headline
content audit and matched that pilot exactly. The series guard adopted
36 processes without error and sampled 745979904 bytes peak RSS.
Browser, driver and guard exits were zero.

| Pair | Control | Default |
| --- | ---: | ---: |
| 1 | 24000491166 | 22360284556 |
| 2 | 23382328724 | 21903277300 |
| 3 | 24546328463 | 21824746343 |
| 4 | 23298102978 | 22060788808 |
| 5 | 23952632447 | 21764192172 |
| 6 | 23140103857 | 22843723387 |
| 7 | 23389433330 | 22216984258 |
| 8 | 25729540296 | 21478713416 |

Instrumented replay used VOX_STYLE_PASS_DIAGNOSTICS,
VOX_STYLE_WORK_DIAGNOSTICS and VOX_REDUNDANT_SHEET_REMOVAL_DIAGNOSTICS.
The candidate coalesced 696 insertions, identified zero changed
declarations and recognized the restored 82-tag reset. Control restyles
of 2345 and 2068 elements disappeared. Diagnostic counts of 22040935079
and 23187289480 respectively for default and control are excluded.
The two selectors rejected in the [isolated test](BBC_SHEET_REPLACEMENT_INSTRUCTIONS.md)
and the BBC bootstrap CORS failure remain limitations. JavaScriptCore
initialized and executed author code.

## Measurement scope

Live HTTP proxy capture through 127.0.0.1 port 52610, a private raw
cache, six-worker prefetch and extra dynamically requested scripts
yielded 580 responses via page_archive.py and bbc_replay_clock.py.
A malformed optional font URL returned 404. The fixed JavaScript clock
replay used original HTTPS origins via a non-forwarding SOCKS proxy.
Each trial used a fresh process and private profile/cache, retained OS
caches, 1024×768 at 2×, author scripts and two seconds of settlement.
Browser, native dependency, fixture and reference hashes were checked
around launches. The memory guard and drivers shared private PID registries
via --adopt-pids-from and --memory-guard-registry.

Exclusive macOS coalition counts include startup, target/window setup,
readiness, owned services and exited helpers. Vox ends after PNG encoding
before file write. Brave and Firefox intervals bracket CDP and WebDriver
PNG delivery. Subsequent audit, teardown, replay, GPU execution and outside
services are excluded. Each engine uses its own reference. Cross-engine
pixel equality remains unverified.

| Input | SHA-256 |
| --- | --- |
| Fixed manifest | 29f40ab035aaa0fc6111c6194eb7dc06d2849d2246e34d20b46ea03a260f915e |
| Vox dirty 95a01d3c9, -prod, 33 parallel C units | 03148b16a398afc7a0830580c18c7f33a6a78ba3b5cbcb5c7607623152b7125c |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox control and default pilots | 42d3cf0c0386d2822c0e5acbe030bbb31927b09c6318077f7e1294d0bfcd65b8 |
| Brave pilot | 1085459001e227c492bf9bfce31ba414bf6fd0e000f5c16f5df7682fa693349b |
| Firefox pilot | f70f983f04eb965986e9d5ce5d7e27fa0eae70a5ed63b3fae2891cb5c9b0858b |

## Incomplete comparison with Brave and Firefox

tools/bbc_three_browser_instructions.py ran Vox, Brave and Firefox
in odd rounds and reversed that order in even rounds. Brave won all
five completed rounds. These descriptive statistics cannot establish
seven-round acceptance. Medians were 21921718197 for Vox, 14264831908–14287374672 for Brave and
46503570252–46518762454 for Firefox. Highest Vox divided by lowest Brave was
1.571. Vox needs another 34.9% reduction to match Brave's lower median.

Firefox round six failed the private helper coalition ownership audit
before measurement. Firefox exited zero. The driver and guard exited
1 and the run stopped without retry. The earlier 18 browser exits were
zero. The guard reported 131 adopted
processes, no adoption errors and 2502148096 bytes sampled peak RSS.
All completed captures passed the 87-headline audit with equal body text and
matched their respective pilots exactly. Host contention was high.
The 18-CPU host recorded one-minute loads of 213.46–293.06 around
these launches. CSS pairs started at 15:10 and the browser comparison
at 15:14 MSK.

| Round | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pilot | 22328222076 | 14693541091 | 14703265716 | 46561758340 | 46565765803 |
| 1 | 22221868900 | 14163880403 | 14169400417 | 46146901390 | 46155623339 |
| 2 | 21797148624 | 14476537071 | 14478324341 | 46649104679 | 46655652218 |
| 3 | 21921718197 | 14264831908 | 14287374672 | 46503570252 | 46518762454 |
| 4 | 21853193949 | 14262725619 | 14277259795 | 46773439853 | 46775418395 |
| 5 | 22254237889 | 14321006290 | 14334765718 | 46467203741 | 46487405921 |

## Pixel and live checks

Both guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh
runs exited 1. All 11 actual PNGs were byte-identical between control and
default. Both differed from the same upstream references by 6106 pixels
for inline-node, 2345 for ordered-list and 9976 for text-decorations.
No thresholds changed. A separate six-second live HTTP proxy diagnostic
on this hash exited zero with the complete BBC document, 87 headlines
and 121 images. Both optimizations ran on the live page too.

## Separate flex layout experiments

A live trace on the prior dirty 25fe43da1 production executable
(fd88e0017c5aac5023388c372a8adc29ae19af65da9ee0c215dff10d87da5996)
showed 12 flow layout passes. In a separate trace 4362 lookups in
one pass lacked committed geometry. A further trace reproduced that
count. The cause of the missing records remains unresolved.

The following component results use tools/benchmark_layout_passes.v,
V 0.5.3 4f0af06, -memory-limit 10G -enable-globals -d vox_ui2 -gc none,
staged modules and VOX_BENCHMARK_LAYOUT_SCALE=2. These development
binaries omit author script execution, startup and browser painting.
Inputs were hash-checked before and after each fresh launch. The frozen
proxy HTML had 2762 parsed elements. Each number is the average main
thread instruction count across eight insert/remove passes at the BBC
search wrapper (.kfokpQ) or four full layout tree rebuilds. Controls
ran first in odd rounds. All component measurement and guard exits
were zero.

The first experiment reused natural-height measurements of stretched
items in fixed-height flex rows. It passed first_call_answer_test.v
under default GC and -gc none but raised the insertion median 0.11%,
so it was dropped. Control disabled it with VOX_DISABLE_DEFINITE_ROW_ANSWERS=1.

Commit fd1565abf instead resolves alignment and auto margins once per
row item. Compared with the disabled first experiment, the full rebuild
median fell 0.07% with seven wins. The insertion median rose 0.04%.
The binaries were built separately in the shared checkout. These small
differences do not establish a production improvement. The CSS browser
build above predates this flex change.

| Pair | Insert control A | Height reuse | Insert control B | Alignment | Full control | Full alignment |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 399848148 | 400433943 | 399461831 | 398789034 | 2986225842 | 2983491564 |
| 2 | 400968556 | 400712652 | 398076671 | 400510515 | 2994139959 | 2992438110 |
| 3 | 399861709 | 398935363 | 398984088 | 399109781 | 2992091189 | 2988382994 |
| 4 | 399780155 | 400073262 | 398369801 | 398319033 | 2986024724 | 2985507853 |
| 5 | 399551404 | 400014069 | 398768070 | 398351842 | 2987240028 | 2982938570 |
| 6 | 400484668 | 400984200 | 398687533 | 399369215 | 2988531743 | 2984435574 |
| 7 | 401870491 | 401006756 | 399546708 | 398936740 | 2989080691 | 2990451691 |
| 8 | 399270147 | 400186156 | 399382699 | 399434336 | 2987808166 | 2986509197 |

| Component input | SHA-256 |
| --- | --- |
| HTML | ed2722b01c65b6c8ac981a8c827c02582be22345052616150bae1581fec3f249 |
| Control and height reuse | c0f7a945a3e8934f2dd3916ebf3174ba6f8cb33abafd5e7a76a795e67bf98b18 |
| Alignment | 1ea79b59ce60c0f56317d0b9d7fc99d4f2e647fd148beca2844945e875b4b6f4 |

Separate VOX_VERIFY_INCREMENTAL_LAYOUT=1 insertion checks on .hBrumE,
.kfokpQ and body reported zero mismatches in 21 comparisons for each
experiment. The initial new flex test assumed ascending order groups
in a reversed row. The corrected case uses source order to isolate
wrapping, reversal, alignment and auto margins. With the corrected
test, layout/formatting_contexts_test.v under default GC and the 3 GiB
guard exited 1 on both original and candidate. The new test passed
and the same nine of 317 tests failed with identical assertions and
values. The failures concern fractional and anchor flex bases, two
absolute grid positions, a column group, heading font selection, float
bands and two replaced-size calculations.
