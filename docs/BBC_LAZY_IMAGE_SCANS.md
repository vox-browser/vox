# BBC lazy image scans, 14 December 2026

The isolated scan used 3.76% fewer instructions. On frozen BBC the
launch median fell just 0.04% and remained 26.72% above Brave.

## Setup

A six-second live check through HTTP proxy 127.0.0.1:52610 traced 19
eligible lazy requests in a queue of 70. One set of 18 requests to
ichef.bbci.co.uk finished over about two seconds. The private cache and
eight-worker prefetch supplied tools/page_archive.py and
tools/bbc_replay_clock.py. The sealed 580 responses include the malformed
Freight URL returning 404. Replay retained the original author scripts
and served original origins over SOCKS/TLS without forwarding. Fixed
Date [amplifies timers](BBC_TIMER_WAKEUPS.md).

Exclusive coalition counters run from fresh launch through encoded
document PNG, including startup, window setup, owned services and exited
helpers. Vox stops before writing the file. Brave brackets CDP delivery
and Firefox brackets WebDriver delivery. Outside services, GPU execution,
replay, content audits and teardown are excluded. Fresh profiles and
caches, retained OS caches, 1024×768 documents at 2× and two seconds to
settle. All browser cohorts used the 12 GiB guard with PID adoption.
Both Vox builds used -prod with 33 parallel C units. The script engines
were JavaScriptCore, V8 and SpiderMonkey respectively.

Guarded tools/bbc_three_browser_instructions.py --pilot-only supplied
unchanged per-engine references. Vox recorded 18032302283 instructions,
Brave 158.1.100.62 recorded 14820031700–14845557375 and Firefox 162.0
recorded 46646500791–46648443743. The browsers, driver and guard exited
zero. All three had 88 headlines and matching body text SHA-256
334a738765968322e220415248d80e74e2de8ce3dcefbd044d12f1386aeac5c4.
Vox decoded three visible images, Brave and Firefox two. Vox reported
Arial unavailable for BBCReithSans-fallback. Firefox has only one trial.

## Rejected completion delay

8ef66f35b held partial batches for at most 64 ms when every pending
image was lazy, unshared and below the viewport. Reverted by 77c7f162a.
The live comparison used bbc_browser_instructions.prepare_capture and
run_trial with the HTTP proxy, --timeout 80 and a separate live control
PNG. Only control set VOX_DISABLE_LAZY_COMPLETION_BATCHING=1.
The paired diagnostics logged 20 successful image responses totaling
700535 bytes per arm. The two waits grew batches from three to four
and from one to two. Image-related layout calls were nine vs ten.
The ten live launches reproduced the same PNG. The changing body text
precludes attributing whole-launch differences to the code.

| Live pair | Control | Candidate | Body text matched within pair |
| --- | ---: | ---: | --- |
| Trace | 20669054006 | 20818594419 | True |
| 1 | 22373725516 | 22500542000 | True |
| 2 | 22612490825 | 22453385707 | False |
| 3 | 21883012138 | 22224489950 | True |
| 4 | 21813965506 | 20808190443 | False |

Excluding the separate trace, the candidate median rose 0.95% from
22128368827 to 22338937828.5. Two pairs improved and two regressed.
Trial starts saw one-minute load 68.32–143.33 on 18 CPUs during
22:24:48–22:27:37 MSK. Driver and guard exited 0.
The guard adopted 20 processes without errors and sampled peak RSS
721010688 bytes.

### Frozen page with completion delay

Both frozen comparisons used tools/bbc_browser_instructions.py --repeat 7
--timeout 65 --control-vox-app Build/v/Vox.app with --expected-vox and
--expected-brave from the pilot. A run_trial wrapper applied each control
flag to the same leased binary. Separate discovery and validation logged
timer dispatch, layout and lazy batches. All rounds excluded those traces.
The delay build used dirty e95d918e5. Neither candidate diagnostic logged
a wait on replay. Brave round one differed from its reference by 293269
pixels and its trial exited 1. All kernel exits were zero. The cohort
is invalid and the following counts are diagnostic only.

| Round | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18135196814 | 18074224902 | 14408401743 | 14410809431 |
| 2 | 17844151904 | 18272516398 | 14433451464 | 14433451464 |
| 3 | 18116269552 | 18302111721 | 14356432167 | 14357125134 |
| 4 | 18224017070 | 18166497298 | 14343295000 | 14352097726 |
| 5 | 18162292459 | 17958934521 | 14156394109 | 14159050170 |
| 6 | 18102049747 | 18211456807 | 14365457242 | 14370917529 |
| 7 | 18033668314 | 18175549511 | 14370330734 | 14378618779 |

Medians were 18116269552, 18175549511 and 14365457242–14370917529. Candidate changed +0.33%
against control. It improved in 3 rounds and regressed in 4.
Median paired saving was -109407060 instructions.
Candidate exceeded Brave's lower median by 26.52%. Highest candidate
divided by lowest Brave was 1.29285. The 10% gate failed.
Trial starts saw one-minute load 95.45–130.23 on 18 CPUs during
22:28:29–22:31:21 MSK. Driver and guard exited 1.
The guard adopted 76 processes without errors and sampled peak RSS
923598848 bytes.

## One viewport refresh per scan

Commit ef595e023 reuses the layout probe's scroll and transform refresh for
current requests in a read-only scan. The first eligible or stale request
allocates the eligibility array. Earlier entries remain false. Completing the rest of the scan
before invoking callbacks keeps one geometry snapshot while preserving
queue order and rechecking ownership. No response waits for a batch.
The same-binary control set VOX_RETAIN_LAZY_IMAGE_REFRESHES=1. It restores
per-image refreshes only. Both arms use the single-pass selection.

The production receipt verified the dirty checkout at 2258211f0. The unchanged Vox and Brave references
differed by 2434434 of 3145728 pixels across browsers.

The separate live diagnostic used the same proxy. Both arms completed
with loaded fonts and JavaScriptCore timer execution, and selected 19
of 70 requests. refreshed_once was false in control and true in the
candidate. The two PNGs matched byte for byte. Both kernel exits were
zero. The archive-based validation failed in both arms. The control
recorded 22030769182 and candidate 21453721803 instructions. Driver and
guard exited 1. A fresh proxy fetch (HTML SHA-256
338d60b4646cc76c9208f15f2f1ca8db36d8c0762a042467ceb7e5c7b677bf9b)
showed six changed headlines. Its 88 headlines in order and all 70 photo
sources matched both live audits. This explains the failure without
changing the original reference or granting live performance credit.

The first frozen diagnostic matched content and pixels in discovery
(candidate 18450867765, control 18262563213). Validation rejected
PID 71976 outside the measured coalition. Its command referenced the
concurrent GitHub job's control-3 profile. The validator stopped the
Vox root (cleanup status 15). Driver and guard exited 1 before any
acceptance round. After that job and the concurrent ChatGPT page
benchmark finished, a new diagnostic and cohort used the same production
receipt and unchanged ownership and pixel checks.

| Round | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 17892582865 | 17770065468 | 14428101657 | 14449407022 |
| 2 | 18174695692 | 18607473729 | 15000447833 | 15010834536 |
| 3 | 18383107635 | 18058103587 | 14336771560 | 14346138403 |
| 4 | 18371965379 | 18105906518 | 14202627709 | 14211487198 |
| 5 | 18057528769 | 18192659091 | 14241837767 | 14245283322 |
| 6 | 18135329556 | 18166967198 | 14326053068 | 14347784347 |
| 7 | 18249203865 | 18224125450 | 14490233893 | 14494555203 |

Medians were 18174695692, 18166967198 and 14336771560–14347784347. Candidate changed -0.04%
against control. It improved in 4 rounds and regressed in 3.
Median paired saving was 25078415 instructions.
Candidate exceeded Brave's lower median by 26.72%. Highest candidate
divided by lowest Brave was 1.31014. The 10% gate failed.
Trial starts saw one-minute load 61.47–111.50 on 18 CPUs during
22:44:37–22:47:26 MSK. Driver and guard exited 1.
The guard adopted 81 processes without errors and sampled peak RSS
940933120 bytes.

All 21 final browser and kernel exits were zero. Every trial matched
its own engine's PNG and the pilot body hash. Both discovery and
validation confirmed JavaScriptCore timer dispatch and the same 19
eligible images out of 70, with one viewport refresh on the candidate.
The median difference is well within the observed spread. These results
do not establish faster BBC rendering.

## Isolated diagnostic

A temporary test used the same layout and lazy-image harness with 70
10×10 lazy images below a 5000 px spacer and a 320×200 viewport. Each
iteration advanced the queue revision to force a fresh scan. No images
became eligible. Each group of 50 scans was bracketed by calling-thread
instruction counters with the production build worker active. This
default-GC diagnostic used the staged test compiler without -prod.
It isolates the per-image refresh cost for an entirely distant queue.
It cannot predict full-page savings.

| Mode | Six successive groups of 50 scans |
| --- | --- |
| Control | 35545463, 35560764, 35814652, 35846379, 35903362, 36092318 |
| Scan | 34186715, 34479188, 34329528, 34309388, 34173280, 34320851 |
| Scan | 34348945, 34253616, 34155517, 34121071, 34283002, 34360925 |
| Control | 35552490, 35544227, 35548770, 35601207, 35671438, 35778140 |

Median instructions changed from 35636322.5 to 34296195.0 (-3.76%).
All four diagnostic tests and their guards exited zero.

## Tests

The guarded build of resources/lazy_images_test.v used -memory-limit 10G
-cc clang -enable-globals -d vox_ui2 -w -skip-running with repository and
Build/v/modules on the module path. V 0.5.3 837e39b built the rejected
version. The replacement and isolated test used staged V 0.5.3
SHA-256 c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736.
Each version's 13 tests passed with its control set to 0 and 1.
Compilers, separate test executions and 3 GiB runtime guards exited zero.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh had
seven exact matches. Canvas-text passed within tolerance (2033 differing
pixels). Inline-node (6106), ordered-list (2345) and text-decorations
(9976) failed. All four non-exact PNGs were byte-identical on the
per-image refresh control. Both commands and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | 2d7e39f9986bd4ef918bc80fd73c036d55307e3851c3dc532892ce0a9b32c36e |
| Pilot Vox | 18999330cec96d4eb2daafe1e86275e8017406cc8d7d65b5ff14203efff17a67 |
| Delay Vox | 7a3f990f21a587a6701c4c8025f65e75a70418adcf0727d0a7712e605e5d028c |
| Scan Vox | 2487c12c83b8974025466ffe613c6a93566d044d840839d377ecf11d9c814567 |
| Scan build inputs | a80ba06a9e999d816fbcc7da2bf26123cd70c8ee6b1fb1766f0c445f6807890c |
| Brave | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| fixed/manifest.json | 2b46b756560d63337524a3ce6ca47c6f978b13bc2989e1bf6e2fc574582b2244 |
| tri/inputs.json | b3e8b81fe6acb9d0107a0f232b96367d8fa9a92bd85e5ad127a74e1285a7b62c |
| network/inputs.json | 66c3a7f7a40ee5d52ff190cba9fa651a9ba55fbf4fa708d36927f5e05b54908f |
| paired/inputs.json | e77b0ea3b41ac66e783523597abd1cce19b8a8875c33a6dcf2e5e2df3a2322db |
| paired/runtime-libraries.json | 5a7caf75da44cabd9721f42092c892ba0db639be694a2fd611bb7059c6a4d475 |
| cohort/inputs.json | 3e77424c7930f72e83b77c6029519113536cf9405b3270b44cca9b897c9917a0 |
| cohort/runtime-libraries.json | 6240f9fb4c0059623ff009c8da0f05737e9c0ada401e3e81fe281aa6250d3ecd |
| tri/vox-0/document.png | f6eba8871af2da347250ae8c7a7011e70aa314418d36ba7c542c8bd22d174c06 |
| tri/brave-0/document.png | 87436e24d4a9e3c57f3f04bffd0068a8d4ec5544365273d043c02f093e2ec320 |
| tri/firefox-0/document.png | 239d53cae523e3cff8d02ad548b56e54f5cda235c4f4d10752a8fd8a5ffaa688 |
| network/0-control/document.png | 1b86ee4d42ba2888189ddbde310cc7d10f004f3dadc4ecd78a98e786883670b6 |
| final_live/0-vox/document.png | 09f98dcf1cb3020755847554a70b1374b400b7c8cd7706340ce25caa40322241 |
