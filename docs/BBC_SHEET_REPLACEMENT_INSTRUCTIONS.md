# BBC inline stylesheet replacement, 14 December 2026

## Baseline on the published production build

Brave used fewer CPU instructions than Vox in all seven rounds. Median
launch through document PNG cost was 24398195347 for Vox,
14424047958–14454042571 for Brave and 47185109239–47206720535 for Firefox.
Maximum Vox divided by minimum Brave was 1.729. Matching Brave's lower
median requires a further 40.9% reduction. Firefox round four is included.

This baseline predates both 8986c34f8 and the [tag reset change](BBC_TAG_RESET_INSTRUCTIONS.md).
The shared build starting at 13:37 was superseded. Its successor was busy
during the comparison. Neither optimization has browser performance credit.

| Round | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pilot | 24675925129 | 14680909414 | 14736385205 | 47406879917 | 47407341656 |
| 1 | 24227619065 | 14476448287 | 14505849790 | 47009514092 | 47009514092 |
| 2 | 23899447522 | 14342715122 | 14373180936 | 46793860535 | 46797475459 |
| 3 | 24398195347 | 14479255620 | 14508028667 | 47686795958 | 47692522873 |
| 4 | 24795112092 | 14641333940 | 14647906549 | 88810444179 | 88885373417 |
| 5 | 24638436024 | 14363231704 | 14379912622 | 47197526745 | 47206720535 |
| 6 | 24140397309 | 14424047958 | 14454042571 | 45398432869 | 45405329480 |
| 7 | 24760833209 | 14353498959 | 14357072792 | 47185109239 | 47228500666 |

## Capture and controls

Live HTTP proxy launches via 127.0.0.1 port 52610 exited zero. The style
trace recorded 2345 and 2068 directly dirty elements on separate passes.
A private cache and six-worker proxy prefetch fed page_archive.py and
bbc_replay_clock.py. The first 569-response pilot used 20368350750
instructions but failed the headline audit with zero headlines. The driver
and guard exited 1. The static resource scan missed 13 dynamically loaded
scripts. Adding these from the raw cache yielded 582 responses, including
one malformed optional font URL returning 404. A separate valid Vox pilot
used 25058373734 instructions and matched the three-browser Vox pilot PNG.

The guarded tools/bbc_three_browser_instructions.py run used --archive,
--output and --memory-guard-registry shared with --adopt-pids-from.
Odd rounds ran Vox, Brave, Firefox and even rounds reversed that order.
Each browser launched fresh with private profile and cache, retained OS
caches, a 1024×768 document at 2×, author scripts, a fixed JavaScript
wall clock and two seconds of settlement. Original HTTPS origins used
one non-forwarding SOCKS replay. JavaScriptCore initialized and ran code
in Vox. The BBC bootstrap CORS failure persisted.

Exclusive macOS resource coalitions covered startup, native setup,
exited helpers and owned services through encoded document PNG. Vox ends
before file write. Brave and Firefox intervals bracket CDP and WebDriver
delivery. Subsequent audits, teardown, replay and external GPU work are
excluded. These counts cannot establish live rendering time.

All 24 browser exits, driver and guard were zero. The guard adopted 164
processes without error and observed 2524971008 bytes peak RSS. On 18 CPUs
one-minute loads sampled around launches ranged from 153.24 to 266.01
at 14:27–14:39 MSK. Host contention was high. All captures passed the
87-headline audit with identical body text. Every round matched its own
engine's pilot pixel for pixel. Cross-engine pixel equality is unverified.
Input hashes were checked around every launch.

| Input | SHA-256 |
| --- | --- |
| Failed 569-response manifest | 70ae6fe777c4403228c9e78fdfa3ff9bcff2467c67d02b6f9c3e5e80b8f33f51 |
| Corrected clock manifest | 1fce7279de393e7d15d9a9cfec247ba7fa868a687a879f82f855f7fceb22b0bb |
| Vox dirty 25fe43da1, -prod, 33 parallel C units | fd88e0017c5aac5023388c372a8adc29ae19af65da9ee0c215dff10d87da5996 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox pilot | 68e61d5ac1abb5ee73cee4bb9e00bcfab95e70f1e80c1cb88d547ee4255c5b9e |
| Brave pilot | bdf7e11b754c8ed2e4370d1794b2012a6e4a9b31629cc209c55be5ce4f0afaa9 |
| Firefox pilot | 70aca00191c89fac4359692f6bcb707cadb807e51ecef7ca1eef5542a108dad8 |

## Candidate checks

8986c34f8 queues insertion work for a new inline sheet next to a large
predecessor. A style read drains it. Verified replacement keeps changed
declaration targets and separate keyframe invalidation. V 0.5.3 4f0af06
with -memory-limit 10G -enable-globals -d vox_ui2 and staged modules
passed css/redundant_sheet_removal_test.v under default GC and -gc none.
Tests and 3 GiB guards exited zero.

An isolated default-GC probe split the captured server CSS at styled-components
delimiters and inserted the non-metadata rules through CSSOM. After fixing
a probe variable name and isolating its list from automatically created
style nodes, the probe and guard exited zero. Of 837 parsed server rules,
141 were metadata. Vox accepted 696 client insertions and rejected two
selectors with descendants after ::after or ::before. The comparison
found zero changed declarations and coalesced all 696 insertions.

Full-page eligibility still requires VOX_STYLE_WORK_DIAGNOSTICS=1 on a
new production build. Compare alternating VOX_EAGER_SHEET_INSERTIONS=1
controls and defaults on that build, check the screenshot suite, and
repeat the browser cohort before attributing savings.
