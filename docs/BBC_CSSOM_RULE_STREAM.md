# BBC single-rule parsing, 15 December 2026

A six-second live capture of https://www.bbc.com/ through HTTP proxy
127.0.0.1:52610 logged 732 CSS insertions. Commit 64a6cd120 streams
individual CSSOM rules directly into component values. It shares the
stylesheet token source while retaining decoded-text filtering for
initial U+FEFF and lone surrogates. Public parser constructors retain
their token arrays. VOX_RETAIN_CSSOM_RULE_TOKENS=1 enables the old
single-rule path in the same executable.

## Parser checks

The staged V compiler built css/stylesheet_token_source_test.v with
production module paths and `-memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 -skip-running` under default GC and
`-prealloc -gc none`. Tests compare component trees, positions, rule
acceptance and serialized CSS, including namespaces, nested selectors,
incomplete blocks, malformed input, escaped and non-ASCII text and
a long rule. Both compilers, both paths in both configurations and
all guards exited zero. Focused runs used 3 GiB guards and builds and
browser comparisons used 12 GiB guards.

A temporary preallocated V test used 678 rules extracted from the
captured HTML's data-styled style block by splitting at /*!sc*/,
trimming whitespace and dropping empty and data-styled marker records.
This subset differs from the live insertion sequence. Calling-thread
counts cover parsing with default parameters and storing results.
After measurement the probe compared each acceptance result and
accepted rule's css_text against the decoded array parser. Both paths
accepted the same 676 rules. Their concatenated CSS SHA-256 was
7079138f07be0efb25a074394975b7b4312335f2ff726177e21032125bbef1ae.
Fresh processes in array, stream, stream, array order used 273351750,
256204007, 257307504 and 270165096 instructions. The median fell 5.52%
for this loop. Compiler, runs and guards exited zero.

## Browser measurements

Private native cache and eight-worker prefetch through the same proxy
supplied tools/page_archive.py. The HTML was fetched separately.
The 536 responses include a malformed Freight font URL returning 404.
Archive and guard exited zero. tools/bbc_replay_clock.py fixed Date,
which [amplifies timers](BBC_TIMER_WAKEUPS.md). Original author scripts
ran over original-origin SOCKS/TLS replay without forwarding. Fresh
processes used private profiles and caches, a 1024×768 document at 2×
and two seconds of settlement. OS file and shader caches persisted.

Exclusive coalition CPU instructions span launch through document PNG
encoding including window or target setup, readiness polling, exited
helpers and owned services. Individual exited identities are unavailable.
Vox ends before PNG write. Brave includes CDP delivery and Firefox
brackets WebDriver delivery. Semantic audits, teardown, GPU execution,
replay and outside services are excluded.

Guarded tools/bbc_three_browser_instructions.py --pilot-only established
per-engine references. Pilot Vox used 15659394468 instructions, Brave
14150609783–14159514165 and Firefox 48268258155–48280251220. Browser,
driver and guard exits were zero. Firefox lacked a separate kernel exit
status. All three reported 83 headlines and body text SHA-256
991e9e5b7dec4c3e0cfd50aa9fe317e93cfb386e5e1a3fc81470110235595ea2.
Vox reported three visible decoded images versus two in each peer
and a CORS failure for dotcom-bootstrap.js.

Guarded tools/bbc_browser_instructions.py used
`--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`, unchanged
pilot PNGs, the fixed archive and a shared PID registry. A run_trial
wrapper set the switch on control launches. Odd rounds ran control,
Vox, Brave and even rounds reversed the order. Only discovery and
validation enabled parser, query, layout, timer and receiver diagnostics.
Both Vox arms used one binary under a publication lease.

| Round | Array Vox | Stream Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15840343025 | 16263860457 | 14585993310 | 14603169097 |
| 2 | 15625376886 | 15785795742 | 14160800075 | 14174651432 |
| 3 | 15678014598 | 15385632480 | 14109655021 | 14120717578 |
| 4 | 15795352015 | 15621709422 | 14024876123 | 14024876123 |
| 5 | 15569278803 | 15670990606 | 14249300296 | 14287375209 |
| 6 | 15873654986 | 15609422092 | 14238192000 | 14239735308 |
| 7 | 15806849026 | 15762656783 | 14066549349 | 14066549349 |
| Median | 15795352015 | 15670990606 | 14160800075 | 14174651432 |

The shared worker superseded an earlier build with changing inputs.
The measured 33-unit `-prod -parallel-cc` build used 64a6cd120 on a
dirty checkout and matched its input digest at verification. Rounds ran
06:40:45–06:43:14 MSK on 18 CPUs with heavy contention (one-minute
load 55.36–76.06). Pilot and comparison guards adopted 20 and 79
processes without errors. Peak sampled RSS was 2496331776 and
936067072 bytes respectively.

All four replay diagnostics executed JavaScriptCore callbacks, matched
the Vox reference and exited zero. Each logged 732 cssInsert queries.
Every candidate visit streamed 732 rules versus zero on control.
Discovery and validation logged seven and nine layouts on the candidate
and nine and ten on control. Both live proxy captures used empty
private profiles and caches and reached 83 headlines and complete
readiness. The candidate streamed 732 rules live. Browser and guard
exits were zero.

**No acceptance claim.** All 21 kernel exits were zero. Every content
audit passed and all 14 Vox PNGs matched. Brave round 5 differed in
70996 pixels within a 472×266 rectangle at (32, 882), with maximum
channel difference 15. Its audit file matched the pilot byte for byte.
That trial returned 1 and the other 20 returned zero. Driver and guard
exited 1. The failed attempt is retained without retry. Vox and Brave
reference images differed by 2416521 pixels.

Median Vox instructions fell by 124361409 (0.79%). Rounds 1, 2 and 5
regressed. Highest candidate over lowest control was 1.0446. The
variation between launches exceeds the median change. The isolated
parser saving supports retaining the change. The candidate exceeded
Brave's median lower bound by 10.66%. Highest Vox over lowest Brave
was 1.1596, missing 0.90. Live elapsed-time savings remain unverified.

With SCREENSHOT_REUSE_PRODUCTION=1, compare_screenshots.sh passed seven
default cases exactly. Canvas text passed tolerance with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) failed. All four nonexact PNGs were byte-identical on control.
Both scripts and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Initial live Vox | fe00bccd0c2c4028f6aca498bf43412ac14afe8cba905956c6c20b2b050a39a0 |
| Original HTML | 7194e8ca83783d1490dcc3a37a302f72102209a447c3e7b952f80e473fce785f |
| Pilot Vox | fe00bccd0c2c4028f6aca498bf43412ac14afe8cba905956c6c20b2b050a39a0 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | c37d07b7d50c3bb04a96e0c77a07a6714e81f618b67805d69fe68fea08734636 |
| Build inputs | c6851e7439dd08ddc18bd725cca3f483c38d00b078e865e3f73b910735ba718e |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| rules | 6e5c9cc139a9583c96639b347a5a135dcb4a5571cd0a9c836e1c8ee5482c87f0 |
| probe | adf3b5c1c0559ec859f4bd35407d42dceb7671721662f8e186166910e80b9967 |
| fixed/manifest.json | e529b6fe9d8518750802e07ad617cf89439d62a55547ba14fe88163b33410930 |
| refs/inputs.json | 6f897d5c5be3ab9b7d5c8507c69e1b9ceb0c37ed7b11587388337049d59aff52 |
| cohort/inputs.json | 1170510da84da20349aa3e1801526974d83399dfcde2112f013e5ff27a34a4ff |
| cohort/runtime-libraries.json | 02382e4f89b71307dce328ab027447a8b508be1ae8c8d09b05c58bea6adc9571 |
| refs/vox-0/document.png | 3c97413f63be0ed20e9e1c07e08956b5236fc48cef92cbfa485866ab11874b22 |
| refs/brave-0/document.png | 02ef6520339a68de3770867835daf81cbfafcc9a2ee269ba15d35a43160d4218 |
| refs/firefox-0/document.png | d8e8e59270a5b1a0540d075ddd360efb66401fb0f3ccde8b9fc69063d284ac92 |
| after/document.png | 456411ff5d3b054b8d5a95b200459a6887de9bf08a39f54ecdaf0f3fa066c0e7 |
