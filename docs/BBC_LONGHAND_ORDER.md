# BBC stylesheet replacement, 15 December 2026

The initial six-second https://www.bbc.com/ capture through HTTP
proxy 127.0.0.1:52610 logged 732 CSSOM insertions and 13 layouts.
It reached complete readiness with 83 headlines. Browser and guard
exited zero. The diagnostic used executable SHA-256
87479ff808b4eeb674f5a37a519a1dfdef1e762f1d6fffb4e381da56438030ba.

Commit adc14c77a compares corresponding entries directly when the
two declarations list the same unique canonical longhands in order.
The comparison checks serialized and typed values and importance.
Custom property checks still run. Duplicate names, reordered properties
and unexpanded shorthands use the existing name search, which handles
competing logical and physical properties. VOX_SEARCH_REPLACEMENT_LONGHANDS=1
restores the original comparison.

## Checks

The staged compiler used the production module path with
`-memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running` on css/redundant_sheet_removal_test.v.
Both paths passed with default GC and `-prealloc -gc none`, including
duplicate, shorthand, alias order, importance and custom value tests.
The candidate logged 126 direct comparisons per run versus zero in
controls. All compilers, tests, probes and guards exited zero. Focused
executions used 3 GiB guards and compiler and browser jobs used 12 GiB.

A temporary preallocated test split the first data-styled style block
at /*!sc*/, trimmed whitespace and discarded empty and data-styled
marker records. It parsed those 678 rules twice and materialized
declarations before counting calling-thread instructions around
redundant_sheet_declarations_equal for 343 top-level style rules.
All 343 had matching property order and all compared equal on every
run. Control, candidate, candidate and control used 29368848, 4915817,
4936268 and 29156103 instructions. The median fell 83.17%. The binary
and input hashes held. This isolates same-order comparisons and excludes
parsing, nested rules, CSSOM insertion and the rest of the browser.

## Browser protocol

The live private cache and eight-worker prefetch through the same proxy
supplied tools/page_archive.py, including a separate HTML fetch.
The 536 responses include a malformed Freight URL returning 404.
tools/bbc_replay_clock.py fixed Date, which
[amplifies timers](BBC_TIMER_WAKEUPS.md). Archive and guard exited zero.
Original scripts ran on original-origin SOCKS/TLS replay without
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
unchanged per-engine references. Pilot counts were Vox 15879283867,
Brave 14509365004–14535308038 and Firefox 49108519101–49110967720.
All pilot results, driver and guard exited zero. Firefox is one
observation without a separate kernel exit record. Each browser
reported 83 headlines and body text SHA-256
59a2874b2c3b953def440ed9d6ba3f43b434f5cb020fb0bf26d670a0a50f7e9c.
Vox reported three visible decoded images versus two in each peer
and a CORS error for dotcom-bootstrap.js.

tools/bbc_browser_instructions.py used `--repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app`, fixed replay, pilot PNGs and a
shared guard PID registry. A run_trial wrapper selected name search
only for controls. Odd rounds ran control, candidate and Brave.
Even rounds reversed order. Both Vox arms used one production build
under a publication lease. Only separate diagnostics enabled stylesheet,
query, layout, timer and receiver traces.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15667657553 | 15784939601 | 14484836469 | 14505451314 |
| 2 | 15933557720 | 15969372097 | 14323141891 | 14339694424 |
| 3 | 15965584652 | 15885211056 | 14356586348 | 14366614835 |
| 4 | 15905395519 | 15900555651 | 14279080808 | 14304300877 |
| 5 | 15692872834 | 16011275351 | 14511027726 | 14514132827 |
| 6 | 15946109908 | 15933473046 | 14321255331 | 14321717806 |
| 7 | 15854043784 | 15622880591 | 14225226786 | 14232686718 |
| Median | 15905395519 | 15900555651 | 14323141891 | 14339694424 |

**Target missed.** The median fell 4839868 instructions (0.03%)
versus control. Rounds 1, 2 and 5 regressed. The highest candidate
divided by the lowest control was 1.0219. Variation exceeds the
difference and the page-level effect remains inconclusive. The linear
comparison is retained for the isolated reduction. There is no claim
of faster live rendering.

The candidate median exceeded Brave's lower median by 11.01%.
Highest candidate over lowest Brave lower bound was 1.1256, above
the 0.90 goal. Driver and guard exited 1. All 21 trials and kernel
exits were zero. All content audits and per-engine pixel checks
passed. The cross-browser references differed by 2411300 pixels.

Launches ran 07:52:07–07:54:21 MSK on 18 cores with one-minute load
12.07–34.90. Pilot and comparison guards adopted 20 and 79 processes
without errors and peaked at 2474835968 and 906100736 RSS bytes.
The 07:48:30 build was superseded. The published build used
-prod -parallel-cc with 33 units at adc14c77a on a dirty shared
checkout with stable inputs.

Both candidate diagnostics used the shortcut on 683 declaration lists
containing 3133 longhands. Controls logged none. Discovery and validation
recorded eight and ten candidate layouts and nine each on control.
All four diagnostics matched the reference and exited zero. Live
and replay diagnostics showed 732 CSSOM insertions, initialized
JavaScriptCore and actual timer and receiver calls.
The final six-second proxy check used the shortcut on 683 lists
with 3133 longhands, logged 18 layouts and reached complete readiness
with 83 headlines. Browser and guard exited zero.

With SCREENSHOT_REUSE_PRODUCTION=1, compare_screenshots.sh recorded
seven exact matches and canvas-text passed with 2033 differing pixels.
Inline-node (6106), ordered-list (2345) and text-decorations (9976)
failed upstream tolerances. The four nonexact PNGs were byte-identical
when repeated on the control. Both scripts and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Original HTML | b66415d137173f1968bc0a96fe8cfd6b934e18d40ded366a980c0522adb71431 |
| Pilot Vox | 87479ff808b4eeb674f5a37a519a1dfdef1e762f1d6fffb4e381da56438030ba |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 5d495260123f1c6e5ba36768c12718bd413e8cd4bbed70638d2ecaa56744ff3e |
| Build inputs | 37668c48c3b0e3d02ee75845576f98feaaa68c5af1d336993b8fa39b8a7acd5e |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| rules.css | 6e5c9cc139a9583c96639b347a5a135dcb4a5571cd0a9c836e1c8ee5482c87f0 |
| probe | 2a79a7e901d08a052d877091bea3e48b7b1ae9ae92640ddc8bc6e20569cf7815 |
| fixed/manifest.json | bfcf05196ab646fda98a8f6d1dd9465569d4bac378ba8f4fc125cc1374b7ef0e |
| refs/inputs.json | 2db8edd89a9316b1eeb6492a68e5750565da5c95ff09f37a256a82c221e32217 |
| cohort/inputs.json | 87fcdf0a7ab3d2b01b2d075050325ea249e56a242b1333216de1cc46181f577c |
| cohort/runtime-libraries.json | 035852d8287f48326e4ee2efa1d06cb37b7245bb53d1161ecc7970ba14c91c89 |
| refs/vox-0/document.png | 4f6b7303535845f9f041c3c495bc14ece70661092e39fb8ece166c3a49d8e4b4 |
| refs/brave-0/document.png | 2087aa997e73a83fcd79fe0fc431c4b4bf3bd8d3d289612cf5eb26dd74875cb3 |
| refs/firefox-0/document.png | 84a4e6311ae29b05f3e9f3a5c522bc2e66278030af7b9851f32d6ea656ac385f |
| after/document.png | 0f82e025c1f02656d987652b6af639ee5fe04d779e35c329bf7fdf4d39d6ac85 |
