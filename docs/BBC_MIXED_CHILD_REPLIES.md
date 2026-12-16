# BBC SVG and character-data replies, 15 December 2026

A six-second https://www.bbc.com/ capture through HTTP proxy
127.0.0.1:52610 logged 2006 childNodes queries. The [HTML writer](BBC_CHILD_REPLIES.md)
still created intermediate JSON maps for text, comments and SVG.

An exploratory JavaScriptCore loop installed 16 getters on each of
2766 objects. The existing Object.defineProperties approach took
52692574 calling-thread instructions on the first pass, versus 81988491
for a loop of individual definitions and 60319440 for unrolled calls.
Null-prototype descriptors increased all three counts. The clang -O3
probe, JavaScriptCore runs and guards exited zero. No change was made
to wrapper property installation.

## Checks

The staged V compiler built compact/element_serialization_test.v with
production module paths, `-memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 -skip-running`, default GC and
`-prealloc -gc none`. The focused test compares first and repeated
replies with the original map encoder, including SVG case, namespaced
attributes, Unicode, comments and text. It checks native identity
after temporary storage release. Compiler and browser jobs used
12 GiB guards and focused runs used 3 GiB guards.

A temporary preallocated V test parsed the captured HTML, assigned
numbered keys to 2689 elements and measured calling-thread instructions
for the first 64 children of each nonempty element. The interval
includes concatenating temporary replies. A separate binding on the
same DOM then generated reference bytes with node_state and the map
encoder. This avoids comparing address-based node IDs across processes.
All 2139 replies (2187233 bytes) matched in each fresh process.
Control, direct, direct and control used 258993235, 194785291,
193532632 and 257066729 instructions. The median fell 24.75% for
this loop. The probe build, executions and guards exited zero.

Commit 09c0acb07 reuses the existing small-list writer for unprefixed
SVG in the current document. Character data uses the same node and
parent registration as the map encoder. The direct path writes only
navigation metadata. Content stays live. The same-binary control sets
VOX_RETAIN_MIXED_CHILD_MAPS=1 and keeps direct HTML replies.
All focused compilers, both paths in both memory configurations,
and their guards exited zero.

## Browser protocol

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
per-engine references. Pilot Vox used 16011250446 instructions, Brave
14115551837–14142130274 and Firefox 48454489898–48462142451. Browser,
driver and guard exits were zero. Firefox lacked a separate kernel exit
status. All three reported 83 headlines and body text SHA-256
2ae2ac3d1146fcb7775095ff5cd29e0b386ee9c942252a6b36ef6c3b3fe89e57.
Vox reported three visible decoded images versus two in each peer
and a CORS failure for dotcom-bootstrap.js.

Guarded tools/bbc_browser_instructions.py used
`--repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`, unchanged
pilot PNGs, the fixed archive and a shared PID registry. A run_trial
wrapper set the switch on control launches. Odd rounds ran control,
Vox, Brave and even rounds reversed the order. Only discovery and
validation enabled child-record, query, layout, timer and receiver
diagnostics. Both Vox arms used one binary under a publication lease.

| Round | Previous Vox | Direct Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15885978253 | 16011889198 | 14451044482 | 14457470408 |
| 2 | 16042438876 | 16016337764 | 14142753745 | 14154281003 |
| 3 | 15757613898 | 15899167230 | 14170297685 | 14182556072 |
| 4 | 16085182797 | 16197924199 | 14358638249 | 14371442445 |
| 5 | 16042869607 | 15847246284 | 14150296650 | 14151328158 |
| 6 | 15845314107 | 15653630037 | 14148494403 | 14149147275 |
| 7 | 15895881079 | 15970370881 | 14172707519 | 14176565539 |
| Median | 15895881079 | 15970370881 | 14170297685 | 14176565539 |

The 33-unit `-prod -parallel-cc` build began on the dirty shared
checkout at 9919e5ad4 with the candidate present. HEAD advanced to
09c0acb07 by verification. The build input hash matched. Rounds ran
06:25:51–06:28:50 MSK on 18 CPUs with substantial contention
(one-minute load 61.17–138.19). Pilot and comparison guards adopted
21 and 82 processes without errors. Peak sampled RSS was 2464825344
and 935985152 bytes respectively.

All four diagnostics executed JavaScriptCore callbacks, matched their
Vox reference and exited zero. All logged 2006 childNodes requests.
Direct encoding handled 305 SVG and 375 character-data records on each
candidate visit, versus zero on control. Discovery and validation had
nine layouts each on the candidate versus ten and eight on control.

All 21 measured browser and kernel exits were zero. Each launch
matched its own reference pixels and content. Vox and Brave references
differed at 2416370 pixels. The comparison driver and guard exited 1.
The median increased 74489802 instructions (0.47%). Rounds 2, 5 and 6
improved and 1, 3, 4 and 7 regressed. Highest candidate over lowest
control was 1.0279. The candidate median exceeded Brave's median lower
bound by 12.70%. Highest Vox over lowest Brave was 1.1453, missing
the 0.90 target. The full-page variation exceeds the observed median
shift. The change is retained for the repeatable isolated reduction
and exact output. No full-page instruction or live timing improvement
is established.

Both live proxy captures used fresh private profiles and caches, reached
83 headlines and complete readiness, and exited zero with their guards.
The candidate logged the same 305 SVG and 375 character-data records.

With SCREENSHOT_REUSE_PRODUCTION=1, compare_screenshots.sh passed seven
default cases exactly. Canvas text passed tolerance with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) failed. All four nonexact PNGs were byte-identical on control.
Both scripts and guards exited 1. A separate run of
svg-image-source-switch-same-size, svg-gradient-in-defs-removed-repaint
and svg-paint-server-hidden-inherited-style-update was pixel-exact,
with script and guard exits zero.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Initial live Vox | 1d2582f077c81e8514d75e4f49958d8def96565fbf691c0d1c97c8bd255555d4 |
| Original HTML | 6534fc27d621cb5f65fef8faa613acde2e6670dc75dbde996c34c0cc8f49590f |
| Pilot Vox | 1d2582f077c81e8514d75e4f49958d8def96565fbf691c0d1c97c8bd255555d4 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | fe00bccd0c2c4028f6aca498bf43412ac14afe8cba905956c6c20b2b050a39a0 |
| Build inputs | 96052d881261bed9289b8d25550fb2fbb0b88959d8d02340ba5e2d7f48ee4f82 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| bench | 632e933d29a7bcf7a1e26350ff2df9a66c4f914a8dc1991cab4fdd41078a44c3 |
| probe | 78e75c9d9591e552e3116fbdca9a87165d0cfcb98212de9789ba72faf5c7b616 |
| fixed/manifest.json | 7cb6ff9fea0bb1c2f9fb7b8469c647cd6140ae3a1bbce4da88bfadfd136829ac |
| refs/inputs.json | 1def2eb491d94f139b9f29640dfac0294795cae41f89e795840fa90856ed8036 |
| cohort/inputs.json | 2b494afd869c2cc8dc5d63dc7b108055aa1603ed2633970cb0d7b4f48c937f5b |
| cohort/runtime-libraries.json | 9cc34023cbfd546267b35e649092f77337d5261dfe2fb3a6abd4c7a7a68404f7 |
| refs/vox-0/document.png | b32c6e90dc9011977f26e8b8f5d021c61f6c7cc9a326d42d03d7ba61568e2a11 |
| refs/brave-0/document.png | 02ef6520339a68de3770867835daf81cbfafcc9a2ee269ba15d35a43160d4218 |
| refs/firefox-0/document.png | d8e8e59270a5b1a0540d075ddd360efb66401fb0f3ccde8b9fc69063d284ac92 |
| after/document.png | 1d1a8c86ca282e8ff1f305dfa8957b48da226659e173f65685a02be45174f03e |
