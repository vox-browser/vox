# BBC child-list replies, 15 December 2026

A seven-second sample of Vox on https://www.bbc.com/ through HTTP
proxy 127.0.0.1:52610 showed compact element queries during page scripts.
A separate six-second live capture with VOX_COMPACT_QUERY_DIAGNOSTICS
and VOX_DIAGNOSTIC_HOST_CALLBACKS logged 2005 childNodes requests
with limit 64 and 2766 initial element records across all actions.
Both reached 83 headlines. Browser, sampler and guard exits were zero.

Commit 1f36a246b streams childNodes into one JSON builder. Ordinary
HTML elements with at most 16 attributes use the existing attribute
writers and emit the sorted fields directly. Previously materialized
elements keep their identity-only response. Specialized elements,
prefixed names, foreign documents and other nodes use node_state.
The control sets VOX_RETAIN_CHILD_REPLY_MAPS=1 to build the complete
response graph. No navigation cache or prefetch limit changed.

## Focused checks

The staged V compiler built compact/element_serialization_test.v with
the production module path, `-memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 -skip-running`, default GC and
`-prealloc -gc none`. Both modes ran both paths. Tests compare
limited and repeated replies, empty lists, attributes with Unicode
and quoting, input, image, SVG, comments and text across scratch
release. All compiler, test and guard exits were zero. Compiles and
browser jobs used 12 GiB guards and focused runs used 3 GiB.

A temporary preallocated test parsed the captured HTML, assigned
numbered keys to 2689 elements, then queried each nonempty element's
first 64 children into temporary replies. Calling-thread counts include
copying the replies into a builder. Four fresh processes produced
2139 replies and 2187233 bytes each. Map runs used 515620649 and
514000668 instructions around direct runs of 257850745 and 256609981.
The median fell 50.03% for this loop. Cross-process SHA-256 differed
in all four runs, including controls. Non-element bridge keys include
process-local pointers from dom/node.v. A separate test on one DOM
used two independent bindings and compared each reply against the map
encoder before scratch release. All 2139 matched byte for byte.
Both temporary builds, all executions and guards exited zero.

compare_screenshots.sh with SCREENSHOT_REUSE_PRODUCTION=1 passed seven
default cases exactly. Canvas text passed tolerance with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) failed. All four nonexact cases were byte-identical on the map
control. Both scripts and guards exited 1. A separate run of
svg-image-source-switch-same-size, svg-gradient-in-defs-removed-repaint
and svg-paint-server-hidden-inherited-style-update was pixel-exact,
with script and guard exits zero. A fresh private live capture through
the proxy on the candidate reached 83 headlines and logged 1902 direct
initial child records. Browser and guard exited zero.

## Browser measurements

The first private resource cache and eight-worker prefetch through
the same proxy supplied tools/page_archive.py. HTML was fetched
separately. The archive sealed 536 responses including the malformed
Freight URL's 404. Archive and guard exited zero. tools/bbc_replay_clock.py
fixed Date, which [amplifies timers](BBC_TIMER_WAKEUPS.md). Original
author scripts ran over original-origin SOCKS/TLS replay with no
forwarding. Fresh processes used private profiles and caches, a
1024×768 document at 2× and two seconds to settle. OS file and
shader caches persisted.

Exclusive coalition CPU instructions span launch through document PNG
encoding including window or target setup, readiness polling, exited
helpers and owned services. Individual exited identities are unavailable.
Vox ends before PNG write. Brave includes CDP delivery and Firefox
brackets WebDriver delivery. Semantic audits, teardown, GPU execution,
replay and outside services are excluded.

Guarded tools/bbc_three_browser_instructions.py --pilot-only fixed the
per-engine references. Pilot Vox used 16105679342 instructions, Brave
14105076246–14106025969 and Firefox 48522537454–48535505085. Browser,
driver and guard exits were zero. Firefox lacked a separate kernel exit
status. All three reported 83 headlines and body text SHA-256
087bb782563e9249097e2bbf880710bdfb133647f22394278c5015545628aa21.
Vox reported three visible decoded images versus two in each peer
and a CORS failure for dotcom-bootstrap.js.

The comparison used guarded tools/bbc_browser_instructions.py with
`--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`, unchanged
pilot PNGs, the fixed archive and shared PID registry. A run_trial
wrapper set the map switch on control launches. Odd rounds ran control,
Vox, Brave and even rounds reversed the order. Only discovery and
validation enabled child-record, query, layout, timer and receiver
diagnostics. The 33-unit `-prod -parallel-cc` build began on the dirty
shared checkout at 8c97b239b with the candidate present. HEAD advanced
to fbcc4c745 by verification. The build input digest stayed identical.

The first discovery attempt stopped before any rounds. A concurrent
GitHub comparison launched Vox PID 6351 and worker 6352 outside the
measured coalition 151945 (Vox PID 6464). The ownership check rejected
the run, trial, driver and guard returned 1 and cleanup status was 15.
There was no capture count. After that job and the screenshot jobs
ended, a separate cohort used the same binary, references, ownership
checks and guard limits under a shared publication lease.

| Round | Map control | Direct Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16086228642 | 16052724299 | 14182014935 | 14191776942 |
| 2 | 16186065544 | 16031275404 | 14225926467 | 14245356385 |
| 3 | 15951382238 | 15762753863 | 14108278769 | 14112208437 |
| 4 | 16150656105 | 15960240536 | 14070264165 | 14087947117 |
| 5 | 16001380873 | 16042524772 | 14107873255 | 14133901249 |
| 6 | 16113721899 | 15750013459 | 14199874552 | 14202372508 |
| 7 | 15836998886 | 15968368631 | 14279499040 | 14279499040 |
| Median | 16086228642 | 15968368631 | 14182014935 | 14191776942 |

The cohort ran 06:13:51–06:16:16 MSK on 18 CPUs. One-minute load ranged
from 36.64 to 82.14. Pilot and comparison guards adopted 20 and 81
processes without errors and sampled peak RSS of 2465153024 and
878821376 bytes. Both discovery and validation used JavaScriptCore
callbacks and logged 2006 childNodes calls in each arm. Direct encoding
handled 1902 initial records on each candidate visit, versus zero on
control. All four diagnostic captures matched the references.

All 21 measured browser and kernel exits were zero with exact content
and per-engine pixels. The two reference images differ by 2416355
pixels. Direct encoding reduced the median by 117860011 instructions
(0.73%). Rounds 5 and 7 regressed. Highest candidate over lowest
control was 1.0136. The overlapping ranges and host contention limit
precision for the full-page effect. The isolated loop supports keeping
the change. Vox remained 12.60% above Brave's median lower bound.
Highest Vox over lowest Brave was 1.1409, missing 0.90. The cohort
driver and guard exited 1. Live elapsed-time improvement remains
unverified.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Initial sample Vox | c833e88f784638f0dd1c07e03507593d8faec85f2e8615b43cc3270b65449654 |
| Live query profile Vox | 3b88267019a1742fb5866cff2cc5fd619097cee6f7b68bfbbed9ebb217eade33 |
| Original HTML | 3400a6a2f2d0ed02a2d1ee59ad4a75700cf242d0785bcb75e74cd3fb7a34f0e2 |
| Pilot Vox | 3b88267019a1742fb5866cff2cc5fd619097cee6f7b68bfbbed9ebb217eade33 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | d00ca7d02bfc0d1a273181cbde04ff39cf5b469ae8fc8ac33823785ee653f7d8 |
| Build inputs | fe670f17e1c68a748d43cd0587a81e49d1018b9e2fcda0d15a6ddee468f1024b |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| probe | 266bf2e23b6d4d409f3ce22b02e8dfd9c6e43fdd39fad6f6126d3d3cf06bf7b5 |
| matched | f8fdfe0cd148f557aebb55b82cb18986b9b5124a1d69c091bac027f953dee2fc |
| fixed/manifest.json | ce6079937213ea0906dd6ae71b4d294e95ee4f8fb6ea381b3814440c4460d326 |
| refs/inputs.json | ab1ac58f2a4b421d720c2e7467ed0f885bce28880c9d1862c210604f5530c101 |
| paired/inputs.json | 800fd1a11d191b7d0810764c274129cab38b10685ed40fbaa5d74050832533cf |
| cohort/inputs.json | 4464f510baf93a1ad2a120e12fc57a68b0ca4a892abf80f415ff646068796dcc |
| cohort/runtime-libraries.json | d0c450b39638c6e3cc77545675096211ce17b8f412570854062b863c3c3ea623 |
| refs/vox-0/document.png | 68e724709c4e5adc94a1cef614c8a27e69ad0880e8e202ec90c0e834999edc03 |
| refs/brave-0/document.png | 297233b862a74fa4cd83b95be7d2e902690e8873b5656d30dfe7c14a40d9f1a6 |
| refs/firefox-0/document.png | 141b7abe6db8a4ab9f831eeea248d5a98e8842e88e3a1b304b389ab81968675d |
| after/document.png | b794c290a010de3a2c0202f4944e235f66a99559347ce94242e645b274500c15 |
