# BBC text chunk font selection, 15 December 2026

**The Brave target remains open.** The revised implementation reduced
instructions in the isolated pending-font test. Its matched launch
comparison stopped before the first round. A separate three-browser
cohort observed 17.32% more instructions for Vox than Brave and
failed a Brave pixel check.

The initial six-second proxy trace logged 4200 chunks in 401 ASCII
strings totaling 13377 bytes. The iterator selects a font at the
start of a chunk and checks it again in the loop. Common letters
and spaces also recur throughout a text node.

Commit 36964f986 remembers the first matching cascade position for
each ASCII code point during synchronous chunk collection. A zero
byte means unknown. Only matches in the first 255 slots are stored.
The iterator still applies synthetic capitals, leaves system fallback
uncached, bypasses the table for pending faces and clears it on
cascade replacement. No entry survives the collection. The
same-binary control sets `VOX_SCAN_ASCII_CHUNK_FONTS=1`.

## Isolated measurement

A temporary preallocated layout test created one text node per live
BBC headline in a block with 16px/20px Arial, wrapping and Chromium
font rendering. Before counting, it compared collected chunks with
the uncached iterator for text, UTF-16 start, break decisions and font
identity. Calling-thread counters covered ten passes of
`collect_text_node_chunks` with wrapping, no preserved breaks,
unidirectional left-to-right text and no retained font allocation.
Each fresh process used the same 83 headlines and produced 15560
chunks. Counts in order were 249883635 control, 233812113 updated,
234237318 updated and 248587020 control. Median instructions fell
6.10% in this loop. All compiler, runtime and guard exits were zero.

The test source SHA-256 was
fc63e1ff6556647c5e12bd3a428e4c4bffa931d687e2b152009abf28506da818
and the headline list SHA-256 was
bd44edec47de45281dac45cc8658352e4ce2eb0315e51676d62c77a49742a547.

## Proxy workload

The initial https://www.bbc.com/ check used HTTP proxy 127.0.0.1:52610
and the last published executable with the previous text-child experiment
disabled. Browser and guard exited zero. The private resource cache and
eight-worker proxy prefetch supplied `tools/page_archive.py capture`
and `tools/bbc_replay_clock.py` with 536 responses, including a malformed
Freight font URL's 404. Original-origin SOCKS/TLS replay preserved
author scripts and had no forwarding. [Fixed Date amplifies repeated
timers](BBC_TIMER_WAKEUPS.md). Each launch used a fresh process, private
profile and cache, retained OS filesystem and shader caches, a 1024×768
document at 2× and two seconds to settle.

Exclusive coalition counts include startup, window and target setup,
owned services and exited helpers through encoded document PNG.
Individual exited identities are unavailable. Vox ends before file
write. Brave brackets CDP delivery and Firefox brackets WebDriver
delivery. Replay, audits, teardown, GPU execution and outside services
are excluded.

The guarded `tools/bbc_three_browser_instructions.py --pilot-only` run
measured Vox 16767129023, Brave 158.1.100.62 14029756954 and Firefox
162.0 46921079025–46926084672. This was the only Firefox run.
The pilot used the installed app defaults, including the prior text-child
experiment. All three passed with 83 headlines and body text SHA-256
984c5f18515489ea615deb8d5ff63ed7ba658430a8455c94aa38d3c3cccdee24.
Vox decoded three visible images and its peers two. Browser, driver
and guard exits were zero. The pilot supplied per-engine PNG references.

## Matched launch comparisons

Both cohorts used the guarded `tools/bbc_browser_instructions.py
--repeat 7 --timeout 90` with the unchanged pilot references and
the published Vox app as both control and candidate. A publication
lease pinned each executable. Only discovery and validation enabled
stage, timer and font hit diagnostics. The 12 GiB guards shared PID
registries with the drivers. The pilot adopted 20 PIDs and sampled
2438053888 peak RSS bytes without adoption errors.

### First version

The 33-unit `-prod -parallel-cc` build started and verified at 36964f986.
Discovery confirmed an initialized JavaScriptCore context and current-global
dispatch. Discovery counts were 24750749738 control and 24677913192
candidate. Validation counts were 24827611625 and 24822367016. All four
diagnostic launches reproduced their pixels and exited zero.
The candidate recorded 595 hits across 52 of 448 chunking calls in each
diagnostic. Control recorded zero. The six-second live candidate check
also recorded 595 hits and exited zero with its guard.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16630193238 | 16631619385 | 14498605628 | 14520417978 |
| 2 | 16784435401 | 16962622284 | 14067202162 | 14067773494 |
| 3 | 16682553957 | 16727775784 | 14051016733 | 14057087869 |
| 4 | 16663300507 | 16794605826 | 14192735939 | 14198576237 |
| 5 | 16696655256 | 16819977354 | 14193235258 | 14193699133 |
| 6 | 16730362790 | 16663445065 | 14168726126 | 14169743959 |
| 7 | 16817297094 | 16459384605 | 14221572881 | 14226006179 |
| Median | 16696655256 | 16727775784 | 14192735939 | 14193699133 |

The first five rounds regressed against control. Median instructions
rose 0.19%. Highest candidate over lowest Brave was 1.20722. Round 4
Brave differed at 219543 pixels, invalidating acceptance. That trial
exited 1. All browser kernel exits and other trials were zero, with
exact content throughout. The engine references differed at 2413589
pixels. Driver and guard exited 1 with 77 adopted PIDs, 864354304
sampled peak RSS bytes and no adoption error. From 03:43:51 to 03:46:16
MSK one-minute load averages on the 18-CPU host ranged from 29.78 to
57.95. Focused compilation overlapped part of this cohort.

| First inputs | SHA-256 |
|---|---|
| Original HTML | e0c5428dd50bdad017166cc18c5bc0de17ed71bfa0eea24b98feb3c82e591195 |
| Pilot Vox | 7ccb987534b26820a37fb42c9abd84ad23d2e072958428bfaf6dc471539ea067 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 24de35833fa99c8c4b593d40230cee937151de25f1e30142bc31cd4ed1e6ff21 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | ad590414383ba51797cd83811f3ada7dd81ac32994129c0248d748a7cf604c9d |
| tri/inputs.json | c6bbd7042e3f4a61dce0af308caea87e1445ef836337cd8d59534c944eb276e6 |
| paired/inputs.json | f4c159f9f979a77b860bc17e1068a25477aa81e480827dbc68d5ad8d063a3160 |
| paired/runtime-libraries.json | dca2511310385d11b19fe67b035f7859f454cf2c4d72ccfbde41d29e22cd2fda |
| tri/vox-0/document.png | f61955d25427478f3694dd58293f701500ed06c26d2b263607832399f139a9ef |
| tri/brave-0/document.png | 3b1f640fac3780641dc60410d87b930814441224049194400a3f489ffaf943b9 |
| tri/firefox-0/document.png | c140b6031696e24c1c0f645de6007f3b688570d51f82b442532e4b5d47422de2 |
| after/document.png | e7c0adf5f5eb5356addb6811b3754c12cce1ffdfd096646f1f9c04889a41fb0d |
### Revised version and discovery failure

Commit e578431a4 separates coverage from pending font visibility. A
cached position identifies a loaded font, and a pending face at or
before it still runs the normal visibility and generation checks.
A later first pending index already stops CSS pending resolution.
The 33-unit `-prod -parallel-cc` build started at a71e37fd6 and verified
at 1d11bda7a with identical build inputs. It includes a concurrent
atomic inline display change.

The matched-control experiment stopped at runtime discovery before
any unprofiled rounds. The ownership check detected PID 57244 in
coalition 88610 running a code cache task with another job's GitHub
profile. The Vox root was PID 57226. Discovery exited 1 with cleanup
status 15, no interval and no capture. Driver and guard exited 1.
One PID was adopted without an adoption error. Sampled peak RSS
was 210583552 bytes. Host load was 23.75. This experiment was not
retried. No whole-page reduction can be attributed to this revision.

A separate live proxy check initialized JavaScriptCore, logged
current-global dispatch, reached complete readiness with 83 headlines
and exited zero with its guard. It recorded 18523 hits in 445 of
448 chunk calls. The instrumented thread stages totaled 254989051
instructions for chunking compared with 339545440 on the initial
live build. Concurrent changes, instrumentation and live timing
prevent causal attribution.

| Revised inputs | SHA-256 |
|---|---|
| Vox | c7c51247810e4b1e9ad53a1cf0e6ab139aea85afaec4b0be2889e963042213a3 |
| Discovery inputs | 9843ed6e7d43bb0f34de167ffbc253800bbf56ae91e3b0419aef60bb02c492b8 |
| Discovery library manifest | f36740f431966c1c2317aec37c1b04566595ddad3464018473f4f51d98fb6b49 |
| Live PNG | e7c0adf5f5eb5356addb6811b3754c12cce1ffdfd096646f1f9c04889a41fb0d |

### Revised isolated test

The same headlines and loop now constructed a loading font for U+E800
before the first loaded Arial cascade entry for every iterator.
The counters included that setup. Both paths still resolve pending
visibility. The test compared text, UTF-16 starts, breaks and font
identity outside the counters. All four processes produced 15560
chunks. Counts were 784997348 control, 775863916 updated, 775838611
updated and 782936468 control, a median reduction of 1.04% for this
operation. Compiler, test and guard exits were zero. Source SHA-256
was e08a2b96226fd01fd8e2b7174e75d4d07e50a3c9b7d73a59c2df087df68304fb.

## Regression checks

The staged compiler used `-enable-globals -memory-limit 10G -cc clang
-w -skip-running` and the production module path. The layout files were
text_node_chunks_test.v and text_chunk_pending_author_font_test.v.
The first version passed with default GC and `-prealloc -gc none`,
the second with `-prealloc -gc none`, with both control and candidate
settings. The tests exercise missing space glyphs, cascade replacement,
pending font order and a block period ending between repeated reads.
All compiler, runtime and guard exits were zero. Compiles used 12 GiB
guards and tests 3 GiB.

On each published build guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh
compare_screenshots.sh` passed seven exact cases and canvas-text
within tolerance (2033 differing pixels). Inline-node (6106),
ordered-list (2345) and text-decorations (9976) failed. Each build's
four nonexact PNGs were byte-identical to its own separate control
run. Both scripts and guards exited 1 on both builds. References
and tolerances were unchanged.

## Revised build against Brave and Firefox

A separate guarded `tools/bbc_three_browser_instructions.py` run
measured all three browsers for seven rounds with the same archived
responses and launch scope. The revised executable was pinned under a
shared publication lease and checked before and after. Input manifest
SHA-256 was 0310a34c6fb1c8d1e8106ffbf770507dcd2b48c3634cf43135e7f8719ef4b46d.
In addition to the driver's own pilot comparison, every PNG was
checked against its original per-engine reference from the first pilot.
This cohort has no control and supplies no optimization credit.

| Round | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
|---|---:|---:|---:|---:|---:|
| Pilot | 16689873862 | 14168685415 | 14175243704 | 47562289412 | 47579050098 |
| 1 | 16608444611 | 13898704072 | 13921393094 | 46714858189 | 46716987638 |
| 2 | 16548274342 | 14105154199 | 14106892361 | 48043956460 | 48046082694 |
| 3 | 16588122374 | 14037144276 | 14054363027 | 46495756054 | 46503513158 |
| 4 | 16400719786 | 14025452302 | 14025896165 | 46057504648 | 46064712818 |
| 5 | 16437028388 | 14131356100 | 14138962321 | 46526600053 | 46532183702 |
| 6 | 16562380563 | 14148629405 | 14159098560 | 45832052452 | 45833338529 |
| 7 | 16531894774 | 14142510076 | 14168364666 | 46773557372 | 46773557372 |
| Median | 16548274342 | 14105154199 | 14106892361 | 46526600053 | 46532183702 |

All 24 trials exited zero and matched body text and 83 headlines.
The visible decoded image counts remained three for Vox and two
for each peer. All Vox and Firefox captures matched exactly. Brave
round 5 differed from both references by 219543 pixels. It was
byte-identical to the first cohort's failed Brave round 4, SHA-256
a7e5c82031884fac2e4396d5564086765b8a5674909b340ec1d09c6124b155d4.
The failure invalidates acceptance. Every count is retained.
Highest Vox over lowest Brave was 1.19496, above the 0.90 target.
Driver and guard exited 1 with 163 adopted PIDs, no adoption error
and 2498314240 peak sampled RSS bytes. One-minute host load ranged
from 24.48 to 98.38 between 03:50:44 and 03:55:21 MSK including
the pilot. These are instruction observations on replay and do not
demonstrate a live rendering time improvement.
