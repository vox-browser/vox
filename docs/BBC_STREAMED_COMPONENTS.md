# BBC streamed CSS component lists, 15 December 2026

The initial six-second https://www.bbc.com/ capture through HTTP proxy
127.0.0.1:52610 reached complete readiness with 83 headlines, 732
cssInsert calls and 22 layouts. Some image decodes invalidated layout.
In-flow percentage widths can affect intrinsic sizes, so this change
leaves those checks intact.

Commit 1d825f6fb checks the current token kind directly for EOF and
reserves four top-level component slots for nonempty streamed CSS.
A class rule needs three for the dot, identifier and declaration block.
The block owns its own storage. VOX_GROW_STREAMED_CSS_COMPONENTS=1
restores the prior loop in the same executable.

## Focused checks

The staged compiler built css/stylesheet_token_source_test.v with the
production module path and `-memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 -skip-running` under default GC and
`-prealloc -gc none`. Both arms passed both ways, including empty,
comment-only, short, long and unterminated inputs compared with the
raw-token parser. Compilers, tests and guards exited zero. All focused
executions used 3 GiB guards and builds and browser jobs used 12 GiB.

Using the [previous extraction and probe](BBC_CSSOM_RULE_STREAM.md),
a temporary preallocated test counted calling-thread instructions for
parse_css_rule_with_params over 678 captured data-styled rules.
Control, candidate, candidate, control gave 257945241, 255242122,
254372564 and 256286751 respectively. The candidate median fell
0.90%. All accepted 676, matched the decoded parser including both
rejections and produced concatenated CSS SHA-256
7079138f07be0efb25a074394975b7b4312335f2ff726177e21032125bbef1ae.
All exits were zero and input and binary hashes held.

## Browser protocol

The private cache and eight-worker proxy prefetch supplied 536
responses to tools/page_archive.py, including a malformed Freight
font URL returning 404. HTML was fetched separately through the same
proxy. tools/bbc_replay_clock.py fixed Date, which
[amplifies timers](BBC_TIMER_WAKEUPS.md). Archive and guard exited zero.
Author scripts ran on original-origin SOCKS/TLS replay without forwarding.
Fresh processes had private caches and profiles, a 1024×768 document
at 2× and two seconds to settle. OS file and shader caches persisted.

Exclusive coalition counts run from launch through document PNG encoding,
including window or target setup, readiness polling, exited helpers and
owned services. Individual exited identities are unavailable. Vox stops
before writing the PNG, Brave includes CDP delivery and Firefox brackets
WebDriver delivery. Audits, teardown, replay, outside services and GPU
execution are excluded.

tools/bbc_three_browser_instructions.py --pilot-only produced the
unchanged references. Pilot instructions were Vox 15690295498,
Brave 14109736006–14113879857 and Firefox 47266471828–47289545968.
All driver results and guards exited zero. Firefox is a single observation.
All reported 83 headlines and body text SHA-256
963f07d1a3dba48efef33ff12ee2459de437a48b44edd7dd385b81b0b5f4f962.
Vox counted three visible decoded images and each peer counted two.

tools/bbc_browser_instructions.py used `--repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app`, the same replay and reference PNGs
and a shared PID registry with the guard. A run_trial wrapper enabled
the old loop only for controls. Odd rounds ran control, candidate,
Brave and even rounds reversed the order. A publication lease held the
same Vox build for both arms. Only separate diagnostics enabled tracing.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15879753285 | unavailable | 14172977466 | 14196754996 |
| 2 | 15745059971 | 15813465005 | 14127515692 | 14127791123 |
| 3 | 15772681155 | 15823160748 | 14094257778 | 14097178530 |
| 4 | 15791268447 | 15958905913 | 14103444941 | 14117807870 |
| 5 | 15791476542 | 15336687826 | 14232683476 | 14248353559 |
| 6 | 15489784011 | 15753406630 | 14058168236 | 14078508329 |
| 7 | 15712829165 | 15841875119 | unavailable | unavailable |
| Median of complete rounds 2–6 | 15772681155 | 15813465005 | 14103444941 | 14117807870 |

**Invalid for acceptance.** In round 1 the ownership check saw another
Vox running a GitHub capture and its worker (44946 and 44947) outside
the coalition. In round 7 it saw Brave helper 50112 outside the
coalition. Both trials returned 1 with cleanup statuses 15 and 0
respectively. Neither was retried. The remaining 19 trials and kernel
exits were zero with exact content and per-engine pixels. The references
differed by 2416628 pixels across engines. Firefox had no separate kernel
exit record. Vox reported a CORS failure for dotcom-bootstrap.js.

The comparison driver and guard exited 1. Pilot and comparison guards
adopted 19 and 76 processes without errors, peaking at 2453159936 and
854409216 RSS bytes. The 18-core host had one-minute load 15.62–19.48
during trials from 06:53:03 to 06:55:02 MSK. The production build used
-prod -parallel-cc with 33 units. The shared checkout was dirty and
advanced from 1d825f6fb to e49841f27 during compilation with unchanged
build input digest.

For rounds 2–6 the median rose 40783850 instructions (0.26%) versus
control and exceeded Brave's median lower bound by 12.12%. The highest
observed candidate divided by the lowest Brave lower bound was 1.1352.
Only round 5 improved against control among rounds with both Vox counts.
There is no demonstrated full-page gain or live timing result.

Both diagnostic passes in both arms matched the reference and exited
zero. Each had 732 CSS insertions. The candidate logged 741 nonempty
streams per run, 247 with at most four components and 353 with eight.
Controls logged no new path use. The six-second post-build proxy check
reached complete readiness with 83 headlines, 732 insertions, 741
streams and 23 layouts. Both live checks and their guards exited zero.
Live and replay diagnostics showed initialized JavaScriptCore and
actual timer and receiver calls.

With SCREENSHOT_REUSE_PRODUCTION=1, compare_screenshots.sh produced
seven exact results and canvas-text passed with 2033 differing pixels.
Inline-node (6106), ordered-list (2345) and text-decorations (9976)
failed upstream tolerances. Repeating those four nonexact cases with
the control produced byte-identical PNGs. Both scripts and guards
exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Original HTML | be0e5d807d80a8b31b22ef510a34b7cab9ba187d1c52c82095181de164176f93 |
| Initial live and pilot Vox | c37d07b7d50c3bb04a96e0c77a07a6714e81f618b67805d69fe68fea08734636 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 039a16dc986a8f668172661a1461359ae39dd252ea1213f08440f430b5cc4771 |
| Build inputs | 55daedcb811bea26f35d85c4c8121873e29c27cfe47e85d44e293183df0dbf09 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| rules | 6e5c9cc139a9583c96639b347a5a135dcb4a5571cd0a9c836e1c8ee5482c87f0 |
| probe | f9c71dd901e90a904c9de302988ddee0b4ca67ee5546a1ca6de213cef1827b03 |
| fixed/manifest.json | b8926b558417e48cdf2550f51a2244757ddb2f864dc5eed05c48bc5886d2d617 |
| refs/inputs.json | 990deb5655755c8d5f53c6d0807e5a6a0673ca21761f70d6dc16213f36645914 |
| cohort/inputs.json | 481ba55d8597d6afd8408b771b526e8806e9343176e7c841820964eb11bd9944 |
| cohort/runtime-libraries.json | 7469dc64d29c60fb8b5ef040141c30b118d00cac27106ac642238181a61b08c9 |
| refs/vox-0/document.png | fd3bd5bbeb49ef8ef2f9efa7650e8ea33bc97aff6c44071fed6056b7fc0a8af8 |
| refs/brave-0/document.png | 7af6c79237c095d4474b07f2fe423c9d4696f0b22ad656bce9eba6b47b5cd601 |
| refs/firefox-0/document.png | 9ea936cde6ea1fd0d0dfa809d0e3401df37b7e056478c1b8e30b4264ab134eef |
| after/document.png | 456411ff5d3b054b8d5a95b200459a6887de9bf08a39f54ecdaf0f3fa066c0e7 |
