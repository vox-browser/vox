# BBC initial font layout, 14 December 2026

Commit 5f9e23ac1 starts requests for faces used by rendered text
before constructing the first native layout on scripted bbc.com and
www.bbc.com documents. A window can defer fallback for up to 16 ms.
Native document capture already waits for pending fonts before taking
the screenshot. It can now do that before the initial geometry pass.
Synchronous geometry queries still flush layout. Existing trees, focus
candidates, history restoration and non-native rendering keep their
previous behavior.

A live trace on d95e473f showed 13 image-related layout passes,
all already at frame preparation. A trial extension of GitHub image
batching was discarded because it handles a different callback path.
The subsequent reference pilot on dirty feff38ba1 (33 parallel C units)
contained that temporary change and logged no BBC deferrals. It showed
an expensive second layout affecting 87 headlines.

## Measurement protocol

The proxy at 127.0.0.1:52610 supplied the BBC document and resources.
page_archive.py and bbc_replay_clock.py sealed 580 responses including
the malformed Freight font URL's 404. The replay fixed Date to the
document's HTTP timestamp. Both engines used the same author scripts
and bytes through local replay, fresh private profiles and caches,
retained OS caches, a 1024×768 viewport at 2×, and two seconds to settle.
The comparison includes launch and native window setup. Exclusive macOS
coalition counts include owned services and exited helpers through
PNG encoding in Vox and bracket CDP PNG delivery in Brave. They exclude
the following audit, teardown, replay server, GPU execution and outside
services. These counts measure a frozen capture workflow. Live elapsed time remains unverified.

tools/bbc_browser_instructions.py used --archive, --output,
--memory-guard-registry matching --adopt-pids-from and --timeout 60
with ambient proxies removed. The --capture-reference pilot at 15:54 MSK
exited zero for both browsers, driver and guard. Its instrumented counts
were 22427958206 for Vox and 14085633427–14087556703 for Brave.
For the measured cohort --repeat 7 and --control-vox-app Build/v/Vox.app
selected the same binary on both arms, with --expected-vox and
--expected-brave fixed to the pilot PNGs. A wrapper set
VOX_DISABLE_BBC_INITIAL_FONT_LAYOUT=1 only on controls and enabled
frame and layout diagnostics only for the pilot and separate runtime
library checks. Odd rounds ran control, Vox, Brave and even rounds
reversed that order. Vox selected JavaScriptCore.

| Pinned input | SHA-256 |
| --- | --- |
| Original HTML | 9d691d5d701e0e883c2d3b41b88f0939c765913e1867c4b400fecd0dcb6dab99 |
| Fixed manifest | cab564ddc353a2f8455430c7a6e8937fceb8a6951bb33d9dd2e8db7870b00f09 |
| Pilot Vox | 4adfc6119e7bb51ee0efceb565aab18d1bc4bf1a50abf6e448ef3b717ab74ffe |
| Vox reference | dd2f20c454b997918b2726b7fd2b2f5f3a146fccae8c3358a73b4d747eeffa08 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Brave reference | f06776ce1d7bb4515dd3c02813a56c54b11c6d8150de35c6eb8f13ac348a0204 |

## First implementation

5f9e23ac1, -prod parallel C, 33 units, executable SHA-256
`038049ad4def79b28b604afb0838798dfc10dcd8338d2a4ee994b687d5ddc2d8`,
runtime manifest `d828e31f42326350ce74981ddad16a478d705aa920979b0c34243f749cf4e522`.
The 18-CPU host recorded one-minute loads 9.50–19.87 during measurement
from 15:59 to 16:02 MSK. All browser processes exited zero. Brave round
two differed from its pilot by 85999 pixels, invalidating acceptance.
That observation, driver and guard returned 1. All 21 content audits
passed with equal body text. The guard adopted 81 processes without
error and sampled peak RSS 848920576 bytes.

| Pair | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 21564074705 | 21824145193 | 14118323346 | 14152189430 |
| 2 | 21828460744 | 21581682223 | 14228117540 | 14250831277 |
| 3 | 21843626499 | 21846617983 | 14089821280 | 14115227390 |
| 4 | 21844850465 | 21445923680 | 14101880567 | 14114570516 |
| 5 | 22445603594 | 22745854211 | 14117372550 | 14120905244 |
| 6 | 22143307966 | 21749305601 | 14254953480 | 14255770417 |
| 7 | 23068362094 | 21429008139 | 14287452454 | 14293506936 |

Medians were 21844850465, 21749305601 and 14118323346–14152189430
respectively. Maximum Vox divided by minimum Brave was 1.614.
No optimization credit. Neither diagnostic replay showed the font wait.
A separate six-second live proxy diagnostic did show the wait. A traced
replay found that the earlier buffered image callback ran script-state
replay and forced viewport layout first. Both diagnostics exited zero.

## Preparation before buffered image completion

158b41cbe arms preparation before the image callbacks. The production
build (dirty 1384dd151 verified against 158b41cbe, -prod 33 parallel
C units) had SHA-256
`afe76032b341a8ac5c05206c9312a4728d483f4b888a028fde1ccb2b4e8fd7d0`.
The runtime library manifest had SHA-256
`230aba1ac7490e26a7530ba70fcbe14f11f1b0632476895671cb36656602557b`.
Separate library discovery and verification launches confirmed that
only the candidates entered the font wait. Their layout pass counts
were 9 and 8 versus 11 and 13 for controls. All four diagnostic
launches exited zero and matched the original reference and content.

**The Vox median fell 7.97%**, from 22338574837 to 20559271634.
All seven matched pairs improved and all 14 Vox captures passed content
and exact PNG checks. The highest candidate divided by the lowest
control was 0.9724. This falls short of the conservative 10% goal.
The 18-CPU host recorded high one-minute loads of 56.18–127.43 during
measurement from 16:08 to 16:12 MSK. Treat the size of the gain as
specific to these conditions.

| Pair | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 21982730399 | 20559271634 | 14556198182 | 14559683894 |
| 2 | 21995687088 | 20392810459 | 14185314922 | 14191530479 |
| 3 | 22338574837 | 19936132097 | 14465340754 | 14475965390 |
| 4 | 21778115627 | 20564224731 | 14115774386 | 14123525067 |
| 5 | 22350679333 | 20580115226 | 14482620411 | 14490726049 |
| 6 | 23057970022 | 21176738167 | 14467482228 | 14480459021 |
| 7 | 22931683217 | 20309223042 | 14358531134 | 14360543174 |

Brave's fifth capture differed from its fixed reference by 85999 pixels with
the same bounds as before (472×266 at 32,882).
No retries or exclusions. All browser processes exited zero, but that
observation, driver and guard returned 1. The guard adopted 82 processes
without error and sampled peak RSS of 857505792 bytes. All 21 content
audits had the same body text. The two engines' references differed
by 2448943 pixels. Cross-browser acceptance failed. Descriptively,
Brave's median was 14465340754–14475965390, maximum Vox divided by
minimum Brave was 1.5002, and matching Brave's lower median would
require 29.64% fewer Vox instructions.

## Checks

With V 0.5.3 4f0af06 the guarded VOX_CHROME_TEST_FILE=initial/frame_layout_test.v
sh tools/test_address_bar.sh -b c -memory-limit 10G -cc clang -gc none -w
-o "$job/test" checks exited zero, including the buffered callback,
synchronous query and deadline regressions. The first version also
passed a separate disabled run under the 3 GiB guard.

A separate live capture of https://www.bbc.com/ using the same HTTP
proxy, JavaScriptCore, a fresh private profile, 1024×768 at 2× and
a six-second settle recorded bootstrap evaluation, the font wait and
encoded document. Browser and guard exited zero on the measured hash.

Both guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh
runs exited 1. The control and candidate produced byte-identical actual
PNGs for all 11 cases. Both reproduced the [existing differences](BBC_MEDIA_INSERTION.md)
for inline-node (6106 pixels), ordered-list (2345) and text-decorations
(9976). No references or thresholds changed.
