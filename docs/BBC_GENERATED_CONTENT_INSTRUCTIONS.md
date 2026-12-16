# BBC stylesheet invalidation, 14 December 2026

Brave won all seven pairs. Vox used 25,012,657,317 instructions at the median
against 14,337,036,270–14,360,976,635 for Brave. The highest Vox count divided by
the lowest Brave count was 1.781. Vox needs a further 42.7% reduction
to draw level at the median.

The injected 59-rule sheet includes `.pn-spinner div:after`. Vox used to
mark every div when adding that rule. Commit eb6a321a6 checks the selector
against the originating element and its generated content. On this replay,
the sheet went from 1,253 marks to zero and a pass recomputing 1,244
elements disappeared. Three passes still recomputed 2,322, 2,044 and 2,382
elements. Commit a6b529283 skipped five sets of tag probes where every
selector needed a class absent from the document. These observations came
from separate diagnostic launches with the same reference pixels.

## Fresh launch through encoded document PNG

The [previous protocol](BBC_FONT_TASK_INSTRUCTIONS.md) ran on a new frozen
homepage captured via the HTTP proxy. The 233-response replay used a local
non-forwarding SOCKS proxy, original HTTPS origins and Date fixed to the
response date. Each process had a new private profile and cache, retained OS
caches, author scripts, 1024 × 768 CSS pixels at 2× and two seconds of
settlement. Counts include startup, window setup and encoding, exited helpers
and owned services in the exclusive macOS resource coalition. Vox stopped
before file write. Brave includes CDP delivery with the interval shown below.
External services, GPU work, replay server, post-capture audits and teardown
are excluded. Vox went first in odd pairs. No attempts were discarded.

| Pair | First change | Brave interval | Both changes | Brave interval |
| --- | ---: | ---: | ---: | ---: |
| 1 | 25087373757 | 14450522718–14456186172 | 25325933138 | 14363595495–14391012512 |
| 2 | 24703415796 | 14385972219–14386502381 | 24881456555 | 14389225670–14389556377 |
| 3 | 26179211978 | 14287084306–14316922429 | 25012657317 | 14260303222–14288017468 |
| 4 | 24624340863 | 14374025460–14407642781 | 24860777344 | 14249032771–14249032771 |
| 5 | 25095381812 | 14364923323–14377335097 | 25227947016 | 14488790899–14501454609 |
| 6 | 25927783842 | 14354608539–14358176494 | 25007904876 | 14309682614–14310613938 |
| 7 | 25663769556 | 14369369328–14380790418 | 25383802498 | 14337036270–14360976635 |

The first series had medians 25095381812 and 14369369328–14380790418,
with max Vox / min Brave 1.832. All measured launches passed the BBC
content audit and matched their own pre-change pilot PNGs. The pilots had
86 headlines and identical body text hashes. Vox showed three decoded
photos, Brave two. Vox initialized JavaScriptCore and ran author code,
with a CORS failure for dotcom-bootstrap.js and unavailable Arial
fallbacks. Cross-engine rendering parity remains open.

## Same-binary controls

The original control enabled VOX_DISABLE_GENERATED_CONTENT_MATCH=1 and,
where available, VOX_DISABLE_SHEET_TAG_PREFLIGHT=1. Each row gives the
exact counts in control, candidate, candidate, control order.

| Comparison | Control | Candidate | Candidate | Control |
| --- | ---: | ---: | ---: | ---: |
| First | 25602843106 | 25178191165 | 25600989153 | 25971602677 |
| First | 25400355202 | 26195508799 | 25018864633 | 25259314612 |
| Both | 25936042563 | 24496467357 | 25225410465 | 25857371883 |
| Both | 25798313940 | 25695437167 | 25401501814 | 25407639805 |
| Class check | 25643187956 | 25619537712 | 24892936797 | 24918234469 |

The first change alone reduced the median by 0.44%, with one pair
regressing by 795153597 instructions. On the final binary, enabling both
changes reduced the median from 25827842911.5 to 25313456139.5 (1.99%).
The last row disables only the class check in the control. Its 0.10%
difference is small relative to the observed variation. Both builds
were dirty production receipts using 33 parallel C units with V -prod.
The first was requested at 64f5d25d1 and verified at eb6a321a6.
The final receipt was verified at a6b529283.

## Checks and identities

The driver used bbc_browser_instructions.prepare_capture with
--capture-reference --timeout 90 and bbc_three_browser_instructions.measure
and the existing pixel comparator. run_memory_bounded shared the private
PID registry with each driver. Browser, driver and guard exits for the
sealed cohorts were zero. The 18-CPU host ran these series starting at
10:42 MSK.

| Series | One-minute load | Adopted processes | Peak RSS bytes |
| --- | ---: | ---: | ---: |
| ab | 13.98–15.61 | 16 | 809861120 |
| pairs | 12.37–14.63 | 58 | 838762496 |
| ab2 | 11.54–15.29 | 24 | 793100288 |
| pairs2 | 9.29–11.59 | 52 | 925908992 |

Before sealing the final inputs, two incomplete replays failed the Vox
photograph audit (27248763967 and 26844595897 instructions). Brave
recorded 14475482763–14491646256 on the first and timed out on the
second. Setup also encountered an optional HTTP 404, a request log
entry without a URL, a missing manifest and a reused lock name.
Combining the caches and fetching missing responsive images gave valid
pilots of 25178869354 and 14264712648–14269323501.
Both builds also completed a separate 1024 × 768 live proxy capture with
loaded fonts. These checks do not establish a live speedup.

The focused generated-content test failed before the fix. It passed with
default GC and -gc none after both changes. The covered stylesheet and
document class absence tests passed with default GC. Tests used V 0.5.3
with -memory-limit 10G -enable-globals. The broader suite failure in the
previous report was outside these focused checks.

SHA-256 inputs were checked before and after every measured launch.
The inventory digests cover sorted JSON fingerprints of app bundles,
native libraries, tools and services outside the job directory.

| Input | SHA-256 |
| --- | --- |
| First inventory | 843ee99289e1c72227ca381ba04163ef2d310117fc14d397a8d1b3a9664980a2 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| brave-1 reference | 9d8df0438d8d2b4496eaf3cc8cb384fa1b39869d32f6380d2561560314059a14 |
| vox-0 reference | 9f40cba949378b4e76b4ce844d5384fcae3d7a0663e49c0c9bbee393cea9ccbf |
| First Vox | 9e515ab57d2affe751188f83283a9f36cd39e6ed4878f0b40728a57d04e07300 |
| Manifest | 812bd359862748ee7eac8146b35703087e59bcea1d4866a58b6c06b6e296797e |
| Homepage | de9cb99ff8d195c48ea2bb212c1bd87e4ef7d32ef82d699094af3441751cd46d |
| Final inventory | 6f554c21dc5e854e4cfee83d5b89b0cddce815c4fc00f9356571fb9fe394540c |
| Final Vox | ad3f95eed1be4a698969cd9eaf43546b7b0d0b99fb8a0d73b84804aeb6e9d3ff |
