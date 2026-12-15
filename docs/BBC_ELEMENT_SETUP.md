# BBC element construction, 15 December 2026

**Rejected.** Commit fa8d9fa0c restored the original setup and retained
the regression test. Both default GC and preallocated focused suites
passed after restoration, including compiler and guard exits. The
control below used the experimental executable. The automatic rebuild
after restoration has no separate browser measurements.

The six-second live https://www.bbc.com/ capture via proxy
127.0.0.1:52610 logged 2005 child-list queries. It reached 83 headlines
and complete readiness, with JavaScriptCore callbacks observed. Browser
and guard exited zero.

Commit 7701f519a constructs native element wrappers with the prototype
selected by the existing interface lookup. It initializes appendChild
and insertBefore once in their original key positions. The previous
bootstrap allocated two methods that it replaced during construction.
Legacy fragment and text objects retain their ordinary prototype.
The separate owner-document override still runs. The same-binary
control sets `VOX_LATE_ELEMENT_SETUP=1`.

## Focused checks

An initial default-GC compile failed with exit 1 because its module
path omitted Build/v/modules, which supplies the updated canvas shader
functions. With the production module path the staged compiler built
compact/shared_properties_test.v with `-memory-limit 10G -cc clang
-w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running` in
default GC and `-prealloc -gc none`. Both ran with the switch set to 0
and 1. The tests check HTML and SVG interfaces, property descriptors,
insertion order, detached calls, receiver behavior and native state.
All corrected compiler, binary and guard exits were zero. Runtime tests
used 3 GiB guards, compilation and browser measurements 12 GiB guards.

A temporary preallocated JavaScriptCore test created a main containing
500 divs, each with a span and a b. After document initialization,
calling-thread counters covered a native DOM walk of 1500 elements,
checking interface types and sibling identity. Fresh processes recorded
control 487373342, updated 489405613 and 488498019, control 492631261.
Median instructions fell 0.21%, within variation. Compiler, test and
guard exits were zero. The temporary test's SHA-256 was
c7294aecc65460badf45dcc625b94510d9e089e5e006bdafaab1eb1bdbd4c5ee.

## Protocol

The private native resource cache and eight-worker proxy prefetch
supplied tools/page_archive.py, which sealed 536 responses including
the malformed Freight URL's 404. tools/bbc_replay_clock.py fixed Date,
which [amplifies timers](BBC_TIMER_WAKEUPS.md). Archive and guard
exits were zero. Original author scripts ran on original-origin
SOCKS/TLS replay without forwarding. Each launch used a fresh process,
private profile and cache, 1024×768 document at 2× and two seconds
of settlement. OS file and shader caches were retained.

Exclusive coalition instructions include startup, window or target
setup, exited helpers and owned services through document PNG encoding.
Individual exited identities are unavailable. Vox ends before PNG file
write. Brave brackets CDP delivery and Firefox brackets WebDriver
delivery. Audits, teardown, replay, GPU execution and outside services
are excluded.

Guarded tools/bbc_three_browser_instructions.py --pilot-only recorded
Vox 16555949528, Brave 14373282850–14375521219 and Firefox
48314731946–48337155852. All three browsers, driver and guard exited
zero. Firefox had no separate kernel status. Each pilot defined its own
reference. All reported 83 headlines and body text SHA-256
0b97cdb83af3ad02cf5be844abd0140b1c7578e23968cdd65a75d736f0087520.
Vox reported three visible decoded images versus two in each peer
and a CORS error for dotcom-bootstrap.js.

Guarded tools/bbc_browser_instructions.py used the fixed archive,
`--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`, the pilot
PNGs and a shared guard PID registry. A run_trial wrapper set the switch
only on control launches. Odd rounds ran control, Vox, Brave and even
rounds reversed the order. Both Vox arms used one production binary
under a publication lease. Separate discovery and validation launches
enabled wrapper, console, query, timer and receiver diagnostics.
Pilot and live binaries differed and cannot isolate the change.

## Launch through capture

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16678238443 | 16565342078 | 14367321096 | 14375957943 |
| 2 | 16538376847 | 16755519936 | 14295432347 | 14305198887 |
| 3 | 16599379605 | 16344800957 | 14229285511 | 14252280014 |
| 4 | 16454307973 | 16645403963 | 14033964183 | 14034989766 |
| 5 | 16834334560 | 16620686803 | 14028592258 | 14056920672 |
| 6 | 16486768874 | 16420662000 | 14095793442 | 14120426373 |
| 7 | 16460016465 | 16547914519 | 14033993845 | 14035250012 |
| Median | 16538376847 | 16565342078 | 14095793442 | 14120426373 |

The 33-unit C build used `-prod -parallel-cc` on the active checkout.
It started at a7f8cdc14 with the change present and verified the same
build input hash at 6c28efea0. The run covered 05:21:05–05:23:19 MSK
on 18 CPUs with one-minute load 16.76–24.50. Pilot and comparison
guards adopted 19 and 75 processes without errors and sampled peak RSS
2459041792 and 928481280 bytes respectively. All four replay diagnostic
launches executed JavaScriptCore callbacks, logged 2005 child-list
queries and matched the reference. Each candidate diagnostic logged at
least 2500 direct setups, as did the separate six-second live proxy
check. Both controls logged none. The live check reached complete
readiness and 83 headlines. Browser and guard exited zero.

All content audits passed. Round three Brave differed from its pilot
by 290539 pixels in a 1480×549 region at (32,882), maximum channel
difference 15. Audit files were byte identical. This invalidated the
cohort. The trial, driver and guard returned 1. All other trials returned
zero and all kernel exits were zero. Cross-browser references differed
by 2413783 pixels. No trial was retried and no tolerance changed.

Four rounds favored the candidate and three favored control. Median Vox
instructions rose 0.16% compared with control, within variation. Vox
used 17.52% more than Brave's median lower bound. Highest Vox over lowest
Brave lower bound was 1.1944, above parity and the 0.90 target. The
experiment did not establish a page speedup.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Initial live Vox | 7879b3f10e1bb7434d3ae05dc5f0e16f26161b80f4ad1248ecf4d2d6a7c60dab |
| Original HTML | ed8c7834a22cd2d617efa2e606515d335332e9e7bc1b09db7b4f44f62b23d205 |
| Pilot Vox | 5ea61a5033ef29c81536291b95892a40829a0ed5176ed7b6297946b52d98a0a5 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 7b9e546447fc021ad4e410e52ab9e2b012830a1b208b1d4712948150bcc13eef |
| Build inputs | 9eda6af29da202e1aa3cf723862726ad14e19eb25e11504dd197022b7c9e25e0 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | 42b594a149347bd2032c3d19fa24a01890b880521b0e80b5e6eb0c4740498b90 |
| refs/inputs.json | daac41c5065e764db9fadc58a6e0436f366af2220ab0261a4014b116c9be6266 |
| paired/inputs.json | 37fec9d3f1f2c0c39c87f1389087a79348b1d7ccee42aca2d3ff34e2dfd584b0 |
| paired/runtime-libraries.json | 1077ae427ebe19ccb223e81666e843352d1623587eaa9aadaa6319700e9ea792 |
| refs/vox-0/document.png | 69719d1f45c654696bb1ac5ebb9dcb865db76eac9794fcf7bc1fea4acdad2efd |
| refs/brave-0/document.png | dfed72bf87457cdaf9f9873021dda8e9dc93f6409a81ad6671e656411cf03990 |
| refs/firefox-0/document.png | c0a9ed8e758095fff3b9f6c1046fb9efe36724208f0d1ad44fa6f54885a39d9e |
| after/document.png | 66252e0fb682ffbf16e62ad358dfdfdaae915b48055a07a4aafc4a9f19f4d24c |

## Screenshot checks

Guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh` on
the experimental build matched all eleven selected SVG cases exactly.
They cover same-size source replacement, HTML and SVG ID collisions,
gradient stop addition, moveBefore, animation, offset updates, transform
and href edits, hidden inherited style changes and removal from defs.
Script and guard exited zero.

The default suite passed seven cases exactly and canvas-text within
tolerance (2033 different pixels). The three upstream failures were
inline-node (6106), ordered-list (2345) and text-decorations (9976).
All four non-exact captures were byte-identical to a same-binary control
run. Both scripts and guards returned 1.
