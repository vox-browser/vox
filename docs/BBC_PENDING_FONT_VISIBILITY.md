# BBC pending font visibility, 15 December 2026

The [ASCII font slot experiment](BBC_ASCII_FONT_SLOTS.md) avoided
repeated glyph coverage probes but still performed a style computer
lookup, font generation checks and allocation scope setup for each
character with a potentially relevant pending face.

Commit 74ad98a4a first asks the same CSS resolver for visibility without
starting a load. A request that could start loading, arm a display
deadline or acquire a document load delay takes the original path with
retained storage and generation tracking. This keeps the synchronous
cascade replacement check. The resolver still reads the live display
period, checks character ranges in order, handles failed faces and
records fallback use. It does not cache a visibility answer.
The same-binary control sets `VOX_RETAIN_PENDING_FONT_SCOPES=1`.

## Focused checks

The staged compiler used `-enable-globals -memory-limit 10G -cc clang
-w -skip-running` and the production module path. Both
css/pending_font_visibility_test.v and
layout/text_chunk_pending_author_font_test.v ran with default GC
and `-prealloc -gc none` and with the switch set to 0 and 1. The tests
cover an unrelated range, an unrequested second face, display period
transitions, load delay eligibility, font order and synchronous loading.
Compiler, test and guard exits were zero. Compilation used 12 GiB guards
and runtime checks 3 GiB.

## Isolated headline walk

A temporary preallocated layout test used one 16px/20px Arial block
per headline from the live capture, with Chromium font rendering.
The cascade placed a loading swap face for U+0000–007F before the
first resolved entry. Calling-thread counters included ten passes of
iterator creation and traversal with wrapping, no preserved breaks,
unidirectional left-to-right text, ASCII slot reuse and retained font
selection. The test checked visible fallback for every chunk. Every
process visited 83 headlines per pass, producing 15700 chunks and
50190 bytes across the ten passes. Counts in order were 357061202
control, 293546753 updated, 293819272 updated and 355956642 control.
Median instructions fell 17.62% in this loop. Compiler, runtime and
guard exits were zero. Test source SHA-256 was
7bea6cdf9534ad79dd991a6d924ffe40736d01830122fb5bcf34bd825df18cab
and headline file SHA-256 was
372602024d62426b7d71d7c3e0cc73ff8635bebd877ae721032e3c9204820e34.

## Browser protocol

A six-second live https://www.bbc.com/ capture used HTTP proxy
127.0.0.1:52610. The private native cache and eight-worker proxy
prefetch supplied `tools/page_archive.py capture` and
`tools/bbc_replay_clock.py` with 536 responses including a malformed
Freight font URL's 404. Replay kept author scripts and original
origins over local SOCKS/TLS without forwarding. [Fixed Date amplifies
timer work](BBC_TIMER_WAKEUPS.md). Each launch used a fresh process,
private profile and cache, retained OS filesystem and shader caches,
a 1024×768 document at 2× and two seconds to settle.

Exclusive coalition counts include startup, window and target setup,
owned services and exited helpers through document PNG encoding.
Individual exited identities are unavailable. Vox ends before file
write. Brave brackets CDP delivery and Firefox brackets WebDriver
delivery. Replay, audits, teardown, GPU execution and outside services
are excluded.

The guarded `tools/bbc_three_browser_instructions.py --pilot-only`
run measured Vox 16604292831, Brave 158.1.100.62 14018097884–14018214408
and Firefox 162.0 45137562376–45168045914. All three passed with
83 headlines and body text SHA-256
43fd07c2a042f519989fc176226bc37146583066af1999dd5108547ec43373c9.
Vox decoded three visible images and its peers two. Browser, driver
and guard exits were zero. Each browser supplied its own PNG reference.

## Production comparison

The 33-unit `-prod -parallel-cc` production receipt started at
c7a5ab57c and verified unchanged build inputs at 74ad98a4a in the
shared dirty checkout. The input digest was
3c4c0f2df42d7a5278daabf0d18c3bc3f2f58e0aa2cafaec9e153860170c182d.
Under the publication lease, `tools/bbc_browser_instructions.py
--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app` used the
fixed archive, pilot PNGs as expected Vox and Brave references and
a run_trial wrapper to set the control switch for control launches.
Input identities were checked throughout. The 18-CPU host had a
one-minute load of 34.89–118.21 during the alternating unprofiled
rounds from 04:03:01 to 04:05:12 MSK. Counts include all attempts.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16699766856 | 16603985851 | 14410925416 | 14439178918 |
| 2 | 16628083503 | 16604485850 | 14100798822 | 14125094542 |
| 3 | 16777611868 | 16702588266 | 14076003522 | 14079130974 |
| 4 | 16644911070 | 16391374719 | 14064183249 | 14065567503 |
| 5 | 16354678856 | 16750150317 | 14038546297 | 14039117241 |
| 6 | 16304633018 | 16295016774 | 14109891725 | 14133483553 |
| 7 | 16847650220 | 16748797346 | 14079119155 | 14094431157 |
| Median | 16644911070 | 16604485850 | 14079119155 | 14094431157 |

The median fell 0.24% with a regression in round 5. This difference
is within run variation. Vox used 17.94% more instructions than
Brave's median lower endpoint. The conservative ratio was
16750150317 / 14038546297 = 1.19315, failing the 0.90 gate.
All browser processes exited zero and all content checks passed.
Brave round 3 alone failed validation (trial exit 1). Its audit
matched the pilot exactly, but 70996 pixels differed, confined to
the left photo at x=32, y=882, width 472 and height 266 device pixels.
The maximum channel difference was 15/255. This differs in extent
from the earlier 219543-pixel failure. The cause remains unresolved.
No retries or reference changes. The two browser references differ
by 2413676 of 3145728 pixels. Brave leaves a blank strip above the
header while Vox starts with the header and shows more stories.
The engines therefore paint different visible workloads. The paired driver and guard returned 1.
Pilot and paired guards adopted 21 and 79 processes without errors
and recorded peak RSS of 2479833088 and 864321536 bytes respectively.

## Diagnostics

Separate discovery and validation launches initialized JavaScriptCore
and dispatched scripts. All four passed with exact pixels and exit 0.
Control and candidate launch counts were 24733832906 and 24645857393
in discovery, then 25056843085 and 24864712959 in validation.
The candidate skipped setup 67 times across 23 of 448 chunking calls
in both runs. Control skipped none. Instrumented chunking totals rose
from 211759702 to 212677220 and from 210288574 to 212487490.
Both six-second live proxy captures exited zero with complete readiness,
83 headlines and JavaScriptCore execution. The updated live run also
skipped 67 setups. Its instrumented chunking total was 211402868
against 4468530357 for style update and 3905152504 for posted message
tasks. These nested stages can overlap. The isolated reduction does
not establish a BBC instruction or render-time improvement.

## Screenshot regression checks

Guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh`
passed seven cases exactly and canvas-text within tolerance (2033
pixels). Three cases failed against upstream references, inline-node
(6106), ordered-list (2345) and text-decorations (9976). Running the
four nonexact cases with the control switch produced byte-identical
actual PNGs. Both scripts and their guards exited 1. The production
executable digest remained unchanged.

## Pinned SHA-256 values

| Input | SHA-256 |
|---|---|
| Original HTML | 59fa28f16a5e719c6440627c1db28222d7a9f99a1445847a5120dbd3a5102603 |
| Pilot Vox | 37a01decd73a05c968bf3cf05006b737a42dc19538f5fa00dec988dc0160b175 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 89c1c30040d9c3305511669efdc07371b367f6fb2ff0b2ebd30e34c8c692dd1d |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | 04d1b4348651170ff154cbd81eadd75c0068edba1dcaf1eb221225b1fe94c8be |
| tri/inputs.json | 98fc53db64f557ccba963838a36e8521d55f29b9867e82c07c2bee7c72b772b7 |
| paired/inputs.json | b3f4461fdd32dc134a94fe0323b0384dddce917120857fc94604ab8267981776 |
| paired/runtime-libraries.json | ce4d78512c60660ec4873186b7152e047746eda40d32e9cf2aa4ed2096b4c573 |
| tri/vox-0/document.png | 7e7eabae44ef3182560a321cc32ca45edc7f7888cc86be8ed4bf387e420b7785 |
| tri/brave-0/document.png | 3b1f640fac3780641dc60410d87b930814441224049194400a3f489ffaf943b9 |
| tri/firefox-0/document.png | c140b6031696e24c1c0f645de6007f3b688570d51f82b442532e4b5d47422de2 |
| after/document.png | 13f4ff553a29aa8ec14ffdd41e180486b3448ede5e885060ea7d461c3d310112 |
