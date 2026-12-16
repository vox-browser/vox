# BBC child-list dispatch, 15 December 2026

The initial six-second live https://www.bbc.com/ run through HTTP
proxy 127.0.0.1:52610 logged 2006 child-list requests and 17 layouts.
It reached 83 headlines with complete readiness. The diagnostic used
VOX_PROFILE_INSTRUCTIONS, VOX_DIAGNOSTIC_LOAD_STAGES,
VOX_DIAGNOSTIC_THREAD_LOAD_STAGES, query, layout, timer and receiver
traces and executable SHA-256
40a87c9154f8cd75171fda814c9e25758409b0663558d78e6593cfbd8e925aba.
Browser and guard exited zero.

**Withdrawn.** Commit 18f269b9a restored the original implementation
after five full-page regressions. The new regression test exercises
the existing query entry point. Both restored navigation suites
(default GC and preallocated) compiled and ran with all guard and
child exits zero. The control below uses the experimental binary.
There are no separate browser counts for the restoration.

In 6bcc4cb03 the compact bridge dispatches childNodes after snapshot replay and
custom element reactions, ahead of unrelated operations. Document
and node keys retain precedence. An existing element with the same
reverse key avoids rewriting both maps. Alias changes and native
lookups still use node_for_key. VOX_LATE_CHILD_LIST_DISPATCH=1
selects the old route in the same executable.

## Focused checks

The staged compiler used production module paths with
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running` for compact/node_navigation_cache_test.v.
Tests covered native and script mutation, repeated reads, sibling
identity, preferred aliases, invalid receivers and document keys.
Test executions used 3 GiB guards and compilation and browser runs
used 12 GiB guards.

A temporary preallocated test parsed the captured HTML, assigned
numbered keys in selector order and requested the first 64 children
of every element with children. It counted calling-thread instructions
around the 2139 queries and concatenation of their replies. This
synthetic traversal differs from script navigation. Control, candidate,
candidate and control recorded 215067128, 200176089, 199547653 and
212204765 instructions. The input and executable hashes held.
The median fell 6.45%. Concatenated reply hashes differed even between
controls because non-element keys use process-local pointer IDs.
A second test compared each reply byte for byte in the same process
against a separate binding on the same nodes using node_for_key and
node_tree_query directly. Both arms matched on all 2139 replies.
The second test's timings include comparison work and are excluded.
The navigation tests passed under default GC and `-prealloc -gc none`
with 18 known receiver hits per candidate and zero per control.
All focused compilers, tests, probes and guards exited zero.

## Browser protocol

The initial private cache and eight-worker prefetch through the same
proxy supplied tools/page_archive.py, including a separate HTML fetch.
The 536 responses include a malformed Freight URL returning 404.
tools/bbc_replay_clock.py fixed Date, which
[amplifies timers](BBC_TIMER_WAKEUPS.md). Archive and guard exited zero.
Original scripts ran over original-origin SOCKS/TLS replay without
forwarding. Fresh launches used private profiles and caches, a 1024×768
document at 2× and two seconds to settle. OS file and shader caches
persisted.

Exclusive coalition instructions span launch through document PNG
encoding including native window or target setup, readiness polling,
exited helpers and owned services. Exited helper identities are
unavailable. Vox ends before PNG write. Brave includes CDP delivery
and Firefox brackets WebDriver delivery. Audits, teardown, replay,
outside services and GPU execution are excluded.

tools/bbc_three_browser_instructions.py --pilot-only supplied the
unchanged per-engine references. Pilot counts were Vox 16064299639,
Brave 14666277182–14675922565 and Firefox 47371300093–47373062591.
All pilot results, driver and guard exited zero. Firefox is a single
observation without a separate kernel exit record. Each browser
reported 83 headlines and body text SHA-256
43113e6284b565ecd81c7e72c095e32b5c15968791563bb2fe462bae4cd0f7b6.
Vox reported three visible decoded images versus two in each peer
and a CORS error for dotcom-bootstrap.js.

tools/bbc_browser_instructions.py used `--repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app`, fixed replay, pilot PNGs and a
shared guard PID registry. A run_trial wrapper selected late dispatch
only for controls. Odd rounds ran control, candidate and Brave.
Even rounds reversed order. Both Vox arms used one production build
under a publication lease. Only separate diagnostics enabled query,
layout, timer and receiver traces.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15793731038 | 16099051834 | 14689598079 | 14701400923 |
| 2 | 15906663060 | 15912590078 | 14345778283 | 14358708169 |
| 3 | 15632340784 | 15632789053 | 14243013108 | 14244621092 |
| 4 | 15696129821 | 15967847826 | 14269256008 | 14280047502 |
| 5 | 15910508776 | 15883762825 | 14381702260 | 14381702260 |
| 6 | 15660747528 | 15845554093 | 14291810578 | 14291810578 |
| 7 | 15954982716 | 15671395781 | 14288594773 | 14313648631 |
| Median | 15793731038 | 15883762825 | 14291810578 | 14313648631 |

**Rejected.** Candidate instructions rose 90031787 (0.57%) at the
median. Only rounds 5 and 7 improved against control. The largest
candidate divided by the smallest control was 1.0299. The candidate
median exceeded Brave's lower median by 11.14%. Highest candidate
over lowest Brave lower bound was 1.1303, missing the 0.90 gate.
Trial variation and host contention limit causal attribution.
The isolated saving did not demonstrate a page-level improvement.

All 21 kernel exits were zero. All content checks passed. All Vox
captures matched their reference. Brave round 4 differed by 70996
pixels and returned 1. The other 20 trials returned zero. Comparison
driver and guard exited 1. The failure was retained without retry.
The per-engine references differed by 2416497 pixels.

Trials ran 07:38:47–07:41:11 MSK on 18 cores with one-minute load
37.94–74.48. The pilot and comparison guards adopted 22 and 77
processes without errors and peaked at 2467151872 and 887914496
RSS bytes. The production build used -prod -parallel-cc with 33 units.
The shared checkout advanced from a1f368c55 to 6bcc4cb03 during the
build with an unchanged build input digest.

Both discovery and validation runs used the shortcut for all 2007
child lists in the candidate, with zero uses in controls. All four
matched the reference and exited zero. Each candidate recorded ten
layouts versus nine in controls. The six-second candidate proxy
check used it for all 2011 child lists and reached 83 headlines and
complete readiness with 15 layouts. Browser and guard exited zero.
Live and replay diagnostics showed initialized JavaScriptCore and
actual timer and receiver calls.

On the experimental binary, SCREENSHOT_REUSE_PRODUCTION=1 with
compare_screenshots.sh gave seven exact results and canvas-text
passed tolerance with 2033 differing pixels. Inline-node (6106),
ordered-list (2345) and text-decorations (9976) failed upstream
tolerances. All four nonexact captures were byte-identical to controls.
Both scripts and guards exited 1. A separate run matched
svg-image-source-switch-same-size, svg-gradient-in-defs-removed-repaint
and svg-paint-server-hidden-inherited-style-update exactly with script
and guard exits zero.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Original HTML | 24469c2c5c74cda5bf8b3f43ab677ad5382d63064ec4ff03da461fe99105d234 |
| Pilot Vox | 40a87c9154f8cd75171fda814c9e25758409b0663558d78e6593cfbd8e925aba |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 87479ff808b4eeb674f5a37a519a1dfdef1e762f1d6fffb4e381da56438030ba |
| Build inputs | 523df0954cd4ffa4b6b1215b83aace24a8278501c12262c3232deaa7dbe600a3 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| probe | d89cbb255f520f2cf0ec638b2659f6aa10e5d7ddf68b64fa1f849fc182fe1e60 |
| compare | 6d40b71a38ffad3cc21aa811a7f0188dde73a34ef3802a961db4dd9c10e899b6 |
| fixed/manifest.json | ea6ca5040ca43561c7eeeae5bf4ef8b945603d85bfca4fb408d53b760c84cefa |
| refs/inputs.json | 290fb2c3248ec20f0d1b8c1f08e2bd7c83ca0cc89b9c0d750c8f05ac39f2f8c3 |
| cohort/inputs.json | 623e18eb899dc7111cd81d1d5e489c44e963b33a99b5c7cea10c88c8ca64c8f3 |
| cohort/runtime-libraries.json | 177337e4df790ba9db5876bb63afee65d5ca14cefa8c1e33edd52b4cd2f8a2e4 |
| refs/vox-0/document.png | 2619e4fe496dd2ed88b17c9b4204428adb6edbaa96d7194871f4ad74f173f87a |
| refs/brave-0/document.png | 725dc6b1aff92b880ec240feff6a2419ee69c5ff6d43cfcf29cf9b189bcf7a4a |
| refs/firefox-0/document.png | 7bafbdad3a1fbaf7c52373cece0b51a7c9e8d3596aaddc2d5bb839f189a48ab7 |
| after/document.png | 4ce9014b9b74a269d50e0958d19d13a0324700d3f25437aea25c75f711e61593 |
