# BBC reset selectors, 14 December 2026

Commit 86275d9bf indexes long tag-only selector lists once per stylesheet
change. The diagnostic found three walks each for 82 and 12 tags. A mixed
list still takes the general path. The 2,322 and 2,044 restyles identified
in the [previous investigation](BBC_SIBLING_INSTRUCTIONS.md) both remain.
The reset really does select much of the document. Faster candidate lookup
alone did not establish an end-to-end improvement.

## Same-binary launch through document PNG

Controls set VOX_DISABLE_SHEET_TAG_LIST=1. The control median was
23,671,941,013 instructions and the candidate median was 23,646,105,505.5.
The 0.11% difference was small relative to variation. Three pairs regressed.
The first two pairs were followed by four more after the split result.

| Pair | First | Control | Candidate |
| --- | --- | ---: | ---: |
| 1 | Control | 23587844778 | 24032572602 |
| 2 | Candidate | 23879090446 | 23847661526 |
| 3 | Control | 23125555879 | 24239974185 |
| 4 | Candidate | 23083540882 | 23444549485 |
| 5 | Control | 23756037248 | 23377800266 |
| 6 | Candidate | 24230243579 | 23134649014 |

A live proxy launch timed out during TLS. A separate successful launch
identified the reset selectors. Two image timeouts during archive creation
were resumed using verified progress. A malformed optional URL returned
404. A pilot rejected ambient proxy variables before launch. The first
551-response replay missed 11 lazy scripts. Its control (19692385633)
and diagnostic (20285277633) matched pixels but contained zero headlines.
Both failed validation. Fetching the missing scripts through the proxy
produced a new 562-response archive. The new control pilot (23752655424),
diagnostic (24319352375) and all 12 trials passed the BBC audit with 86
headlines and exact pilot pixels. Pilot and diagnostic counts are excluded
from paired statistics.

The [launch protocol](BBC_SIBLING_INSTRUCTIONS.md) used bbc_replay_clock,
bbc_browser_instructions.prepare_capture and bbc_three_browser_instructions.measure
with a 65-second timeout. Original HTTPS origins used private SOCKS replay,
a fixed JavaScript date, fresh profiles and caches, retained OS caches,
1024 × 768 at 2× and two seconds of settlement. JavaScriptCore initialized
and ran author scripts. The native exclusive coalition includes startup,
window setup and exited tasks through PNG encoding before file write.
External services, GPU work, proxy, audit and teardown are excluded.
The guarded pilot and two series exited zero with 2, 10 and 16 adoptions
and peak RSS 665190400, 741081088 and 739803136 bytes. Browser exits
and ownership checks passed. The 18-CPU host was busy at 11:27–11:29 MSK
with one-minute load samples of 51.87, 57.18 and 66.28.

The shared production receipt used 33 parallel C units and V -prod,
dirty inputs verified at a29a18429. Application, native dependencies,
fixture and reference hashes were checked around trials.

| Input | SHA-256 |
| --- | --- |
| Vox | 35d3353ef801b66ea3201f204b2cc6004fcdc4ae664895cf426b9fc1223375ce |
| Fixed manifest | 7d74c8ffb2c9c999ba8f89491cebdf8850874eea5ff65abbca7e0c316226214b |
| Control PNG | dd5215b62b69e40afe1e6830033eb933b8448b657c6cd3ba0e34883eebebb7c7 |

## Three browsers on the 562-response replay

Brave used fewer instructions in all seven rounds. Median Vox was
23,820,976,728 against Brave 14,236,630,301–14,244,356,320 and Firefox
44,839,287,958–44,869,565,017. Maximum Vox divided by minimum Brave
was 1.715. Matching Brave at the median requires about 40.2% fewer
instructions. The Firefox round 7 outlier is included.

The first run was invalidated by publication of a new Vox executable
during Firefox round 1. The guard and driver exited 1. A separate run
used the new dirty production receipt verified at a1c7c1925 (33 parallel
C units, V -prod). All pilot PNG hashes were unchanged. Both runs used
tools/bbc_three_browser_instructions.py with --archive, --output and
--memory-guard-registry under run_memory_bounded with --adopt-pids-from.
Browser and fixture inventories were verified before and after launches.
The second run started at 11:31 MSK on the same 18 CPUs. One-minute
load samples ranged from 51.38 to 106.09. Driver and guard exited zero,
with 161 adopted processes and 2477948928 bytes peak observed RSS.

Scope and cache conditions were as above. Brave and Firefox include
screenshot delivery via CDP and WebDriver respectively, bracketed by
coalition samples. Odd rounds ran Vox, Brave, Firefox and even rounds
reversed that order. Every browser exited zero. All 24 new captures
passed content checks with 86 headlines and matching body text hashes.
All 21 measured PNGs matched their respective pilots. Vox had three
decoded viewport images and two missing Arial fallbacks. Brave and
Firefox had two decoded viewport images. These are frozen-page results.
Cross-engine pixel equality and live rendering speed remain unverified.

| Run | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
| --- | ---: | ---: | ---: | ---: | ---: |
| Invalidated pilot | 23243600877 | 13977389098 | 13986713702 | 46310431861 | 46338040362 |
| Invalidated 1 | 23925754674 | 14154025933 | 14162822403 | 44970433256 | 44973538867 |
| pilot | 25030040708 | 13861795179 | 13884531536 | 45078216246 | 45078627468 |
| 1 | 23820976728 | 14252775970 | 14273633356 | 44664504277 | 44686013414 |
| 2 | 24189313534 | 14239760599 | 14253424726 | 45332528367 | 45342054454 |
| 3 | 23848825735 | 14236630301 | 14244356320 | 44424325150 | 44431011660 |
| 4 | 23340071872 | 14102392016 | 14111765249 | 45187512310 | 45187800147 |
| 5 | 23026819843 | 14295133607 | 14320287281 | 44655717653 | 44658254643 |
| 6 | 23705100037 | 14160569621 | 14162079583 | 44839287958 | 44869565017 |
| 7 | 24119211320 | 14184793575 | 14191177400 | 77946678987 | 77975106954 |

| Input | SHA-256 |
| --- | --- |
| Vox | c1ba20cd8d80c485ca2d4b881cc3a94dee5844c12d0788e1724af050f6ee2c2b |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| vox pilot | dd5215b62b69e40afe1e6830033eb933b8448b657c6cd3ba0e34883eebebb7c7 |
| brave pilot | 463f6d41e476dd0408851a4fe034ecad93a3f498b9899ba36adc2b22225d0990 |
| firefox pilot | d46f2c9884a9ddc26bda0fdd84843be85fbc2c7ead457e54d739adf4dfb2a0bc |
