# BBC single text child navigation, 15 December 2026

**Rejected.** Commit 6cba44d87 restored the two implementation files
after a 0.98% median launch regression. The navigation identity and
mutation test remains. The restored preallocated test file compiled
and passed under the guards with all exits zero. The measured control
used a switch in the candidate executable. The rebuilt rollback has
no separate browser measurement.

The six-second live proxy trace logged 2010 child-list prefetches.
Commit c5c3c4054 includes the identity of an element's only text child
when a navigation request fetches that element among its siblings.
Eligibility requires a connected element in the current document and
a single ordinary text node. The bridge defers creating its wrapper
until firstChild or lastChild is requested. Text data stays live.
Pending edits or a changed document tree version bypass the saved
identity. Normal childNodes lists keep their original format.
The same-binary control uses `VOX_RETAIN_SINGLE_TEXT_QUERIES=1`.

## Focused checks

The staged compiler built compact/node_navigation_cache_test.v with
`-memory-limit 10G -enable-globals -cc clang -d vox_ui2 -w -skip-running`
and the production module path with default GC and with
`-prealloc -gc none`. The two configurations each recorded 14 child-list
requests on the updated path and 17 on control. All compiler, test and
guard exits were zero with 12 GiB compile and 3 GiB test guards.
Coverage includes identity shared with childNodes, character edits,
a native insertion, script replacement, mixed text and comments,
sibling traversal and no additional query when reading a saved child.

A temporary preallocated test placed each of the 83 escaped live
headlines inside an h2 in its own div under main. After initializing
the document and JavaScriptCore, calling-thread counters measured a
walk through the div siblings and their headings and text. It checked
the type, first and last child identity and absence of a next sibling
for every text node. Compiler, test and guard exits were zero.

| Run | Mode | Headlines | Native child lists | Instructions |
|---|---|---:|---:|---:|
| 1 | Control | 83 | 167 | 69470407 |
| 2 | Updated | 83 | 84 | 66500586 |
| 3 | Updated | 83 | 84 | 67032730 |
| 4 | Control | 83 | 167 | 70871719 |

Median instructions fell 4.85% for this isolated walk. The test source
SHA-256 was 639ff5b147c39c380c420993dd3f6873b262ab989e201c69b47bb16b980c8876
and the fixture SHA-256 was
ac1e993ef0bbeea18a30131eaeb59b21a93db312085e76b88ed86fc29f2ed8e5.

## Browser protocol

The initial https://www.bbc.com/ capture used HTTP proxy 127.0.0.1:52610.
The private native cache and eight-worker proxy prefetch supplied
`tools/page_archive.py capture` and `tools/bbc_replay_clock.py` with
536 responses including a malformed Freight font URL's 404. Local
SOCKS/TLS replay preserved original origins and author scripts without
forwarding. [Fixed Date amplifies timers](BBC_TIMER_WAKEUPS.md).
Every launch used a fresh process, private profile and cache, retained
filesystem and shader caches, a 1024×768 document at 2× and a
two-second settle period.

Exclusive coalition counters include startup, window and target setup,
owned services and exited helpers through document PNG encoding.
Individual exited identities are unavailable. Vox ends before file write.
Brave brackets CDP delivery and Firefox brackets WebDriver delivery.
Replay, audits, teardown, GPU execution and outside services are excluded.

The guarded `tools/bbc_three_browser_instructions.py --pilot-only` run
recorded Vox 17114034200, Brave 158.1.100.62 14531846699–14537614510
and Firefox 162.0 47323443314–47339902206. Firefox ran only in this
pilot. All three passed the content audit with 83 headlines and body
text SHA-256 e4e45602286d4e83cc18569c9b7d92d224f04bdb92a70010667e60d827002e31.
Vox decoded three visible images and its peers two. Browser, driver and
guard exits were zero. The pilot supplied separate PNG references.

## Production comparison

The first production build at c5c3c4054 was superseded as inputs
changed. The measured 33-unit `-prod -parallel-cc` build began at
755fbbc1e and verified at b6ce3dbe8 with unchanged build inputs. A
shared publication lease pinned the executable for both Vox paths.
The guarded `tools/bbc_browser_instructions.py --repeat 7 --timeout 90`
used the pilot references and the same app as control.

Discovery confirmed an initialized JavaScriptCore context and
current-global dispatch. Both discovery and validation recorded
1657 child-list calls on the updated path compared with 2009 on
control, a reduction of 352 (17.5%). Discovery measured 25918448426
updated and 25547823261 control. Validation measured 25943069880
updated and 24983574778 control. All four diagnostics exited zero
with exact pixels. Stage, timer and query diagnostics were disabled
for the following rounds.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16898232810 | 16931830544 | 14661188604 | 14661385507 |
| 2 | 17060017426 | 16291744742 | 14340640648 | 14340640648 |
| 3 | 16724861606 | 16663759376 | 14106574496 | 14139990448 |
| 4 | 16731267004 | 16832840204 | 14039991072 | 14055014674 |
| 5 | 16609585923 | 16953291646 | 14091808988 | 14125337555 |
| 6 | 16822053529 | 17379949634 | 14036962083 | 14037651340 |
| 7 | 16767275066 | 16974274237 | 14115832824 | 14122063230 |
| Median | 16767275066 | 16931830544 | 14106574496 | 14125337555 |

All 21 measured launches exited zero with exact content and per-engine
pixels. The engine references differed at 2416781 pixels. The candidate
regressed in rounds 1, 4, 5, 6 and 7 and its median rose 0.98% relative
to control. Worst candidate over best control was 1.04638. The candidate
used 20.03% more instructions than Brave's lower median. Highest candidate
over lowest Brave was 1.23816. Both 0.90 gates failed. The comparison
driver and guard exited 1. The control median was 18.86% above Brave's
lower median. These counts cover startup through capture and cannot
establish live rendering time.

One-minute load averages on the 18-CPU host ranged from 31.76 to
131.09 during the rounds from 03:27:14 to 03:29:49 MSK. Contention and
variation preclude attributing the entire difference to prefetch.
Each 12 GiB guard shared a PID registry with the driver. Pilot and
comparison adopted 20 and 81 PIDs without errors, with sampled peak
RSS of 2475425792 and 932757504 bytes. The two live six-second proxy
checks used the pilot and candidate executables respectively. Both
reached complete readiness with 83 headlines and exited zero with
their guards. The candidate logged 1653 child-list queries live.

## Screenshot checks

Guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh` on
the candidate matched 11 selected SVG reftests exactly, with command
and guard exits zero. They covered same-size image replacement,
both paint-server ID collisions, gradient stop addition, moveBefore,
animation and offset, transform and href changes, hidden inherited
style and removal from defs.

Seven default cases matched exactly. Canvas-text passed within tolerance
with 2033 differing pixels. Inline-node (6106), ordered-list (2345) and
text-decorations (9976) failed. All four nonexact PNGs matched the
control byte for byte. Both suites of default cases and their guards
exited 1. References and tolerances were unchanged.

## Pinned SHA-256 values

| Input | SHA-256 |
|---|---|
| Original HTML | d1b2fcfe7f0a3ca88fbca828d5a22d05fc403821cd1b59c396e8dd7a18ca3b5d |
| Pilot Vox | 638f6f2bb9c115a25298530caaa620971d648fa62857683bb05f5906de3fbaad |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 7ccb987534b26820a37fb42c9abd84ad23d2e072958428bfaf6dc471539ea067 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | 28f9e8fadddd44f2d6c7617062d752f3459d8d9b95083d352f85d341fbeb2d46 |
| tri/inputs.json | 1e325890125046e505a88907c1f1dd13d82806cbabf3f3e61cda5577e1502d8b |
| paired/inputs.json | fb4862e59ee78229e8407d8af15d20103887b018b1cf4a08f65f9b7347754f47 |
| paired/runtime-libraries.json | 06bb4e54064a0a525e3f3a2fef0dc73b349d9ae8f129f4a15b4a5a8194435e4c |
| tri/vox-0/document.png | 2734d68bed3fffee89ee65c1647170628b6533c530519a2008f27b05016f0f7b |
| tri/brave-0/document.png | 89b66f9a90aa03c7832ce3b4a069e220e6a47fa6d084a2ee93c238dc07986cad |
| tri/firefox-0/document.png | 03b0658573fd5ae53e00916c5bfc0bf73de0b95b43388a36088745c02dcfcbc0 |
| after/document.png | 55356a29b1d06358e3a2da7ba9d330d99322c16a985a04bd818bcff97e67d6af |
