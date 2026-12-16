# BBC attribute selector value comparisons, 15 December 2026

A six-second live https://www.bbc.com/ run through HTTP proxy
127.0.0.1:52610 with VOX_PROFILE_INSTRUCTIONS, VOX_DIAGNOSTIC_LOAD_STAGES
and VOX_DIAGNOSTIC_THREAD_LOAD_STAGES enabled logged 17 layouts.
Exclusive main-thread stage estimates included 5.70 billion instructions
for JavaScript and bindings and 1.27 billion for style construction.
Separate five-second samples at 1 ms used the same executable SHA-256
58cd30573d9cdd3374fab9802bc951ad62dda51dab916835b48276a76e77b8f0.
The first sampler reported PID zero. Only the second attached to Vox.
It showed HTML case lookup under fast selector matching. All three
captures reached 83 headlines. Browsers, samplers and guards exited zero.

Commit 3e4a71c6f looks up ordinary and explicit no-namespace attribute
names before deciding value case sensitivity. Missing attributes,
presence checks and exact matches with different byte lengths need no
value case decision. ASCII folding preserves byte length. Wildcard
and named namespace traversal and style invalidation remain unchanged.
VOX_EAGER_ATTRIBUTE_VALUE_CASE=1 selects the old path.

## Focused checks

The staged compiler built css/selector_attribute_visit_test.v using
production module paths with `-memory-limit 10G -cc clang -w
-enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running` under
default GC and `-prealloc -gc none`. Both paths passed in both
configurations, including comparison with the eager evaluator across
HTML and SVG mutations, missing and empty values, explicit flags and
namespace handling. Test executions used 3 GiB guards and builds and
browser measurements used 12 GiB guards.

A temporary preallocated test extracted 142 unique simple attribute
expressions from inline styles, including style markers. It modeled
2689 HTML start tags as divs with the relevant valued id, icon and
disabled attributes. The calling-thread counter bracketed only the
cross product of elements and selectors. This synthetic check weights
misses heavily and bypasses rule indexing. Control, candidate, candidate,
control recorded 254828107, 107444411, 107009715 and 254598654
instructions. The median fell 57.90%. All returned 26 matches with
stable binary and input hashes.

The preallocated css/html_attribute_case_test.v suite passed on both
paths. All focused compilers, tests, probe launches and guards exited
zero. VOX_TRACE_DEFERRED_ATTRIBUTE_CASE=1 logged the first skipped
lookup in each candidate test and none in controls.

## Browser protocol

A private cache and eight-worker prefetch through the same proxy supplied
tools/page_archive.py with 536 responses, including a separate HTML fetch
and a malformed Freight URL's 404. tools/bbc_replay_clock.py fixed Date,
which [amplifies timers](BBC_TIMER_WAKEUPS.md). Archive and guard exited
zero. Original scripts ran on original-origin SOCKS/TLS replay without
forwarding. Fresh processes used private profiles and caches, a 1024×768
document at 2× and two seconds of settlement. OS file and shader caches
persisted.

Exclusive coalition instructions cover startup through document PNG
encoding, including window or target setup, readiness polling, exited
helpers and owned services. Individual exited identities are unavailable.
Vox ends before PNG write. Brave includes CDP delivery and Firefox
brackets WebDriver delivery. Audits, teardown, replay, GPU execution
and outside services are excluded.

tools/bbc_three_browser_instructions.py --pilot-only produced the fixed
per-engine references. Pilot counts were Vox 15736926613, Brave
14706178941–14719186319 and Firefox 48116617201–48124769356.
All pilot results, driver and guard exited zero. Firefox is one
observation with no separate kernel exit record. Each browser reported
83 headlines and body text SHA-256
015794b366fecb5a6e25cfddeb9c148e406bb9e25e66cd0331e9dfe489b8b572.
Vox reported three visible decoded images versus two in each peer
and a CORS error for dotcom-bootstrap.js.

tools/bbc_browser_instructions.py used `--repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app`, fixed replay, pilot PNGs and a
shared guard PID registry. A run_trial wrapper enabled eager checks
only for controls. Odd rounds ran control, candidate and Brave.
Even rounds reversed the order. Both Vox arms used one production
build under a publication lease. Only separate diagnostics enabled
selector, layout, query, receiver and timer traces.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15611642498 | 15852825951 | 14454416340 | 14466913288 |
| 2 | 15828929859 | 15470487360 | 14137670947 | 14154938543 |
| 3 | 15810251341 | 15769815842 | 14006888113 | 14022159581 |
| 4 | 15893616627 | 15708588964 | 14125870575 | 14136605716 |
| 5 | 15751207828 | 15749678833 | 14221695522 | 14221695522 |
| 6 | 15781431595 | 15613560645 | 13828443564 | 13854573286 |
| 7 | 15768432368 | 15574313417 | 14130830174 | 14145078427 |
| Median | 15781431595 | 15708588964 | 14130830174 | 14145078427 |

**Target missed.** All 21 trials and kernel exits were zero and
all content and per-engine reference checks passed. The cross-browser
references differed by 2415242 pixels. The highest Vox count divided by
the lowest Brave lower bound was 1.1464, above the 0.90 threshold.
The driver and guard exited 1. The Vox median was 11.17% above
Brave's lower median. The candidate improved against the control in
six rounds, regressed in round 1 and used 72842631 fewer median
instructions (0.46%). Highest candidate over lowest control was
1.0154. The spread and host contention leave the size of the full-page
effect uncertain. There is no live timing claim.

Launches ran 07:21:39–07:24:23 MSK on 18 cores with one-minute
load 83.86–143.01. The pilot and comparison guards adopted 21 and 80
processes without errors, peaking at 2491564032 and 855851008 RSS
bytes. The earlier build at 313a1e1cb was superseded. The published
build used -prod -parallel-cc with 33 units at 778cd8971 on a dirty
shared checkout with stable inputs.

All four diagnostic runs matched the reference and exited zero.
Both candidate runs logged a skipped case decision and neither
control did. Both arms logged nine discovery and eight validation
layouts. Live and replay diagnostics recorded 732 CSS insertions,
initialized JavaScriptCore and actual timer and receiver calls.
The final six-second proxy run logged the shortcut, 14 layouts,
83 headlines and complete readiness. Browser and guard exited zero.

With SCREENSHOT_REUSE_PRODUCTION=1, compare_screenshots.sh recorded
seven exact matches and canvas-text passed with 2033 differing pixels.
Inline-node (6106), ordered-list (2345) and text-decorations (9976)
failed upstream tolerances. The four nonexact PNGs were byte-identical
when repeated on the control. Both scripts and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Original HTML | f3143690ce3107d09f3a96823e9db0e5df1b54433edf6e4ee306cbbc77d2ce2f |
| Pilot Vox | 58cd30573d9cdd3374fab9802bc951ad62dda51dab916835b48276a76e77b8f0 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 40a87c9154f8cd75171fda814c9e25758409b0663558d78e6593cfbd8e925aba |
| Build inputs | 0828fe14e859f24002eaf7f16bcb573b287161c2cec4b9537d1a8da0855db724 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| selectors | d00480c276d8bf972979ccc704bdb4392d33e2d5b834f36c92a60c1565dfb856 |
| elements | 9f2c54ea9f48f22f3e44671a769227396480f7d9ea30be6a9f52894ad0332af8 |
| probe | fb1e3d21aba6bb7edd8e539ee0da00399b53cc5c3d413ed95b33417b09f9d993 |
| fixed/manifest.json | acc34e50df1b7c0629c679bf2ef9b1c287a7b09f930f7929843be908c074c686 |
| refs/inputs.json | 886b7d771fe65ae96b779e7baf0309b6d79466f71781c97bf0b06070cfa370fc |
| cohort/inputs.json | cbdf0c2cae26690fca33805dd2175757f9c28231164ec93b7e824d21ec479790 |
| cohort/runtime-libraries.json | 37f00f19dc72cff7e734389d60e9356ff0504c83f24abe8330aa7c1b577c9bbe |
| refs/vox-0/document.png | a2041ace3172b229b4ec29aed360002ed7e1f798f48a8b0e95bacd1dae9acbb4 |
| refs/brave-0/document.png | b59b084fb518d25282b3d445e24a62663487037a54c708b5ed85c1da90a71f5e |
| refs/firefox-0/document.png | b6c90099ef7e1896502b52b03256dd2bd3b26e41d64e7de285c598bc2e985157 |
| after/document.png | fb8894f10e9e2e967e55c2b96ff0c1c6cb62b3f7b5dc0536725870b7252324c6 |
