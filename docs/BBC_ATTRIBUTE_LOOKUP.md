# BBC attribute lookup experiment, 14 December 2026

**Rejected.** 978d0dfae skipped the HTML namespace and document checks for
attribute names without ASCII uppercase bytes. The launch median rose
0.10% and four of seven rounds regressed. Restored the old lookup and
kept coverage for HTML, SVG, XML and non-ASCII names.

## Protocol

A six-second live capture through HTTP proxy 127.0.0.1:52610 and eight-worker
prefetch supplied tools/page_archive.py and tools/bbc_replay_clock.py.
The sealed original-origin SOCKS/TLS replay used 581 responses including
the malformed Freight URL's 404. Author scripts remained enabled. The fixed
Date [amplifies timer work](BBC_TIMER_WAKEUPS.md).

Guarded tools/bbc_browser_instructions.py --capture-reference --repeat 1
recorded diagnostic Vox 25662081686 and Brave 14563029827–14575552679
instructions. Trials and driver exited zero but the guard exited 125
with remaining children. These PNGs were held fixed and independently
reproduced. The reference run earns no performance credit.

The same driver used --repeat 7 --timeout 65 --control-vox-app Build/v/Vox.app
with --expected-vox and --expected-brave. A run_trial wrapper set
VOX_RETAIN_ATTRIBUTE_CASE_CHECKS=1 only on control. Only discovery and
validation enabled attribute, timer, layout and stage diagnostics.
Both candidate diagnostics logged at least 230000 skips and both controls
logged none. The logical mapping stage used 214726333 versus 214319783
instructions across 3113 calls each during discovery. Validation had
different call counts (3113 versus 3137). The whole-launch effect remains
unresolved under high contention.

Fresh profiles and caches, 1024×768 at 2× and two seconds to settle.
OS filesystem and shader caches retained. Exclusive coalition counters
cover launch, setup, owned services and exited helpers through encoded
document PNG availability. Vox stops before file write. Brave brackets
CDP delivery. Replay, audit, teardown, GPU execution and outside services
are excluded. Vox used JavaScriptCore with observed timer dispatch.
Brave 158.1.100.62 used V8. Both Vox arms used the same leased production
parallel C build (33 units, dirty 7176749c4, inputs verified at 95a79cff5).

## Unprofiled launch instructions

| Round | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 17919813073 | 17922530614 | 14177758697 | 14185185487 |
| 2 | 17821705625 | 17442806954 | 14243032555 | 14243565241 |
| 3 | 17850030776 | 17942742620 | 14135763112 | 14147820842 |
| 4 | 17928797239 | 17915952002 | 14177629140 | 14183604193 |
| 5 | 17894492656 | 17898999729 | 14323034325 | 14323504638 |
| 6 | 18128804483 | 17791342426 | 14274904113 | 14287364115 |
| 7 | 17776113124 | 17913079880 | 14219802194 | 14234044965 |

Medians were 17894492656, 17913079880 and 14219802194–14234044965.
Candidate exceeded Brave's lower median by 25.97%. Highest Vox divided
by lowest Brave was 1.26932. The 10% gate failed. All 21 browser and
kernel exits were zero. Driver and guard exited 1, with 77 adopted
processes, no adoption error and peak sampled RSS 914866176 bytes.
Trial starts saw one-minute loads of 126.15–173.69 on 18 CPUs during
20:14:10–20:17:34 MSK.

All captures matched their engine's reference, with 87 headlines and body
SHA-256 5d4a9c2842f2562d5441493af831414ca5c147bb811e32b8c0a8b1711d38a3cc.
Vox decoded three visible images, Brave two. References differed on
2420933 of 3145728 pixels.

## Separate checks

Guarded tools/bbc_three_browser_instructions.py --pilot-only measured
Vox 17911561410, Brave 14189850519–14201019585 and Firefox 162.0
45870707091–45871878547. Browser trials, driver and guard exited zero.
Content checks passed. Vox and Brave reproduced their PNGs. Firefox
decoded two visible images and established its own reference. One pilot
does not establish a Firefox median.

V 0.5.3 4f0af06 compiled dom/named_node_map_enumeration_test.v with
-memory-limit 10G -enable-globals -d vox_ui2 -w -skip-running -o CHECK,
repository and Build/v/modules on the module path. Both default GC and
-prealloc -gc none passed with and without the shortcut under separate
3 GiB runtime guards. Compilers, tests and guards exited zero.

After restoring the original lookup in e737edd43, the default GC focused
test passed again. The separate live six-second candidate check through
the proxy reached complete with 87 headlines and at least 400000 skips.
JavaScriptCore dispatched timers. The NGAS bootstrap failed CORS and
timed out. Browser and guard exited zero. No live speedup is claimed.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh passed
seven of eleven cases. Differences against upstream were inline-node 6106,
ordered-list 2345, text-decorations 9976 and canvas-text 2033 pixels.
Rerunning those four with VOX_RETAIN_ATTRIBUTE_CASE_CHECKS=1 produced
byte-identical PNGs. Both scripts and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| HTML | 55b483b91ec106b981621f37b49b6cabfb191b07c863f620be89b80cd82da571 |
| Vox | 20d63d6449b6fd66a8743590e57d823977bb9d4c5ff35bb41ee386e4ffdbaec0 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| fixed/manifest.json | eadb8479f25dd0811c4b9c6f08570968101aea5b84a7b48cf06985fd92ac1aca |
| paired/inputs.json | 0fa6fb4336d9b7b2162a6ae7c0b1246839fb0e6fba5bf5a119a9599d5226e41d |
| paired/runtime-libraries.json | a58c1d8d6fa41b82a496afaacba7fc5f2603673f63b51ea98686073a0c4da295 |
| refs/pair-1-vox/document.png | 6c4bd04bbeb7acaf9b919d7ff19cdbde1789c38cca2adb6e65b1c149c8cfff85 |
| refs/pair-1-brave/document.png | a1b8736e8f936618957683fd0b9cd88ca732740499eaa3736e26516a7655484b |
| tri/firefox-0/document.png | 7647811b601df6b11a83748997503fe19c225eab07c6e78d9bd4ee311a0fcbaf |
