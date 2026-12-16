# BBC layout attachment queries, 15 December 2026

A live proxy trace showed repeated image invalidations. BBC uses
percentage widths with automatic heights, so a decode may change
geometry. A subsequent 1 ms sample found attach_layout_node_recursive
on the layout path. The first sampling attempt raced startup and
reported PID zero. Only the second attached to Vox. Both six-second
captures reached 83 headlines, with browser, sampler and guard exits zero.

Commit 9eddc51e3 preserves layout passes and projects the position flags
and scrollability from shared computed values during attachment. The
paintable gets the same scrollability as the DOM mirror. The control
sets VOX_SEPARATE_ATTACHMENT_QUERIES=1 to query position and overflow
separately. Both arms share the display conversion and overflow predicate.

## Verification

The staged production V compiler built layout/prepared_dom_attachment_test.v
with production module paths and `-memory-limit 10G -cc clang -w
-enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running` in default
GC and with `-prealloc -gc none`. Both arms ran in each configuration.
Compiler, tests and guards exited zero. Tests include the viewport,
fixed, sticky and relative boxes, hidden, clip and automatic overflow,
paintable flags and unstyled text children. Runtime tests used 3 GiB
guards and builds and browser measurements used 12 GiB guards.

## Browser protocol

The private cache from https://www.bbc.com/ and an eight-worker
prefetch through HTTP proxy 127.0.0.1:52610 supplied tools/page_archive.py.
The HTML was fetched separately through that proxy. The 536 responses
include a malformed Freight font URL returning 404. Archive and guard
exited zero. tools/bbc_replay_clock.py fixed Date, which
[amplifies timers](BBC_TIMER_WAKEUPS.md). Original author scripts ran
on original-origin SOCKS/TLS replay without forwarding. Fresh processes
used private profiles and caches, 1024×768 document viewports at 2×
and two seconds of settlement. OS file and shader caches persisted.

Exclusive coalition CPU instructions span launch through document PNG
encoding including window or target setup, readiness polling, exited
helpers and owned services. Individual exited identities are unavailable.
Vox ends before PNG write. Brave includes CDP delivery and Firefox
brackets WebDriver delivery. Semantic audits, teardown, GPU execution,
replay and outside services are excluded.

Guarded tools/bbc_three_browser_instructions.py --pilot-only established
the per-engine references. Pilot Vox used 16166837350 instructions,
Brave 14502030585–14523809326 and Firefox 49127471200–49132662248.
Browser, driver and guard exits were zero. Firefox lacked a separate
kernel exit status. All three reported 83 headlines and body text
SHA-256 a769fa93b79d47d4bf7e86ad7fc5df2ccf366ef812b05711df059f073c2392c6.
Vox reported three visible decoded images versus two for each peer
and a CORS failure for dotcom-bootstrap.js.

The guarded tools/bbc_browser_instructions.py comparison used
`--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`, pilot PNGs,
the fixed archive and a shared PID registry. A run_trial wrapper
selected separate queries only on control. Odd rounds ran control,
Vox, Brave and even rounds reversed the order. Both Vox arms shared
one production executable under a publication lease. Separate discovery
and validation visits enabled attachment, layout, timer, receiver and
thread instruction diagnostics.

| Round | Separate queries | Shared queries | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15867002432 | 15877549844 | 14436740447 | 14459108417 |
| 2 | 15853619083 | 16002740058 | 14159953639 | 14172971095 |
| 3 | 16108851366 | 16087893304 | 14088542516 | 14119325846 |
| 4 | 15965724435 | 16070649181 | 14236654530 | 14264534469 |
| 5 | 16037599551 | 16029104870 | 14184363738 | 14212516243 |
| 6 | 15892047422 | 16009644301 | 14285921323 | 14320616384 |
| 7 | 16030324024 | 16147420430 | 14176534450 | 14176976523 |
| Median | 15965724435 | 16029104870 | 14184363738 | 14212516243 |

**Rejected.** The shared-query median rose by 63380435 instructions
(0.40%), with increases in rounds 1, 2, 4, 6 and 7. Highest candidate
over lowest control was 1.0185. Its median exceeded Brave's median
lower bound by 13.01%. Highest candidate over lowest Brave was 1.1461,
missing 0.90. Variation between launches exceeds the median shift.
There is no evidence of a full-page improvement or a live speedup.
The runtime experiment was removed and the focused test retained.

The comparison ran 06:00:02–06:01:57 MSK on 18 CPUs with one-minute
load 14.37–30.57. The 33-unit `-prod -parallel-cc` build began on
the shared dirty checkout at 10d656b3f with the candidate changes
present. HEAD advanced to b2ff65e0e at verification. The production
build input hash matched throughout verification. Pilot and comparison
guards adopted 20 and 79 processes without errors, with sampled peak
RSS 2402025472 and 904708096 bytes respectively. All 21 measured
browser and kernel exits were zero. The comparison driver and guard
exited 1. Each launch matched its own reference pixels and content.
Vox and Brave references differed by 2416355 pixels.

Discovery and validation matched the references, executed JavaScriptCore
callbacks and exited zero. The shared branch logged 20 and 18 viewport
attachments versus zero for separate queries. First attachment costs
on the calling thread are below. These instrumented stages exclude
the rest of each launch. The number of layouts varied.

| Diagnostic | Layouts | First preparation | First commit |
|---|---:|---:|---:|
| Discovery separate | 9 | 11986893 | 22574544 |
| Discovery shared | 10 | 11961618 | 22350859 |
| Validation separate | 7 | 12023514 | 22989885 |
| Validation shared | 9 | 12006937 | 22601197 |

A separate six-second live proxy capture on the candidate reached 83
headlines and complete readiness. It logged 44 shared viewport attachments.
Browser and guard exited zero.

Subtracting nested thread stages from their immediate parents left
javascript_execution_and_bindings as the largest recorded stage in
both shared-query diagnostics (4923455382 and 4846328061 instructions).
Style construction used 1305432739 and 1280551392 and flow layout used
1302587761 and 1237229253. These figures include logging overhead and
the fixed-clock workload. They guide profiling only.

The candidate compare_screenshots.sh suite had seven exact matches
and canvas text passed tolerance with 2033 different pixels. Inline-node
(6106), ordered-list (2345) and text-decorations (9976) failed. Running
the four nonexact cases with separate queries produced byte-identical
PNGs. Both scripts and guards exited 1 with SCREENSHOT_REUSE_PRODUCTION=1.
Commit 86a392cc1 restored the original runtime. Both focused compiler,
test and guard runs on the restored source exited zero. The measured
control shares code with the candidate and is not a separate measurement
of the restored production executable.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Original HTML | 14eee7a027e9c076fa49225b2005d4734206da7b6d3a29eadd34b3cb718e0065 |
| Pilot Vox | a13d742c04b184db44ead499d1b1884344d54f9c9b3545afd5a32183877b0872 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | c833e88f784638f0dd1c07e03507593d8faec85f2e8615b43cc3270b65449654 |
| Build inputs | 5e86cc5e340a2fedbbd2c877b11aec08545082e1f0303327efc9a9559d26224a |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | 407e3f9a1ca62e12125c268d6d235eba68a6b3025eb7eeeecc54f67aa3007fc9 |
| refs/inputs.json | 8d193dcceb1a7d87f4f05511c6af10fd5eebd8650d5467fd593479f4301d5a8a |
| paired/inputs.json | 8ce56747841c114b5fd8d7eb9499df661cec56720a418b0c06e6f24d1eb9736d |
| paired/runtime-libraries.json | 401d169c9afd8e6f7c03540cd7f51a0e1c9e2e65308b30d217c3597fee6ffa8f |
| refs/vox-0/document.png | 68e724709c4e5adc94a1cef614c8a27e69ad0880e8e202ec90c0e834999edc03 |
| refs/brave-0/document.png | 297233b862a74fa4cd83b95be7d2e902690e8873b5656d30dfe7c14a40d9f1a6 |
| refs/firefox-0/document.png | 141b7abe6db8a4ab9f831eeea248d5a98e8842e88e3a1b304b389ab81968675d |
| after/document.png | 6e1c2d4eb95a1bb5afaf3ebd105ecd3ccfab25ad47b75b5d264e3d47a93634bb |
