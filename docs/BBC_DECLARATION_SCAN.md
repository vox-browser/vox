# BBC CSS declaration scan, 15 December 2026

A six-second live run through HTTP proxy 127.0.0.1:52610 recorded 3630
style construction calls and about 2.90 billion inclusive thread instructions.
Commit 3b6bcb0de checks author declarations for custom properties while
collecting the logical mapping inputs. It keeps scanning later author layers
when the flow context is already known. User and UA declarations cannot
supply this custom property flag. The inline check requires an author layer
and skips pseudo-elements.

## Checks

The staged compiler used -enable-globals -memory-limit 10G -cc clang
-skip-running for css/logical_context_deferred_test.v and
css/custom_property_empty_cascade_test.v. Each ran with
VOX_SEPARATE_DECLARATION_SCANS=0 and 1 under 3 GiB guards. Compiler, test
and guard exits were 0. A separate sampling attempt lost its private paths
in a subshell and exited 1. The corrected diagnostic exited 0.

## Replay and reference pilot

A private cache plus eight-worker proxy prefetch supplied tools/page_archive.py
and tools/bbc_replay_clock.py with 587 responses including one malformed
Freight font URL returning 404. Original author scripts ran over original-origin
SOCKS/TLS replay without forwarding. [Fixed Date increases timer activity](BBC_TIMER_WAKEUPS.md).
Each fresh launch used a private profile and cache with OS caches retained,
a 1024×768 document at 2× and two seconds to settle.

Exclusive coalition counters include startup, window setup, exited helpers and
owned services through encoded document PNG. Vox ends before file write.
Brave brackets CDP delivery and Firefox brackets WebDriver delivery. Replay,
audits, teardown, GPU execution and external services are excluded.

tools/bbc_three_browser_instructions.py --pilot-only recorded 16892470827
instructions for Vox, 14625429805–14639070779 for Brave 158.1.100.62 and
47244100396–47262287053 for Firefox 162.0. All three passed with 89 headlines
and body text SHA-256 bb033d2035c3e2254b411fc4ffde7d4d8709e21e0d63201a7cd11bb6baaffb58.
Vox decoded three visible images and both peers two. Pilot browser, driver
and guard exits were 0. Firefox has only this pilot.

## Matched trials

tools/bbc_browser_instructions.py --repeat 7 --timeout 65 used the unchanged
pilot PNGs and --control-vox-app Build/v/Vox.app under a shared publication
lease. A run_trial wrapper set VOX_SEPARATE_DECLARATION_SCANS=1 on control.
The control used the same refactored binary with independent scans for
custom and logical properties. It scanned logical inputs first, reversing
their original inspection order. Both modes installed custom properties
before resolving flow. Only discovery and validation enabled stage counters
and timer diagnostics. Both drivers used 12 GiB guards with PID adoption.

The dirty 3b6bcb0de production build used -prod -parallel-cc with 33 units.
The verified build input SHA-256 was
27b67ab7db61de41bc411045d9c37725d34e67fc371f47aa939e550a1d274ab8.
The JavaScriptCore context initialized and the timer diagnostic recorded
callback dispatch.

| Diagnostic | Mode | Exit | Launch | Input scans | Thread instructions inside scans |
| --- | --- | ---: | ---: | ---: | ---: |
| discovery | control | 0 | 25011771841 | 3137 | 237372717 |
| validation | control | 0 | 24520568217 | 3161 | 239380791 |
| discovery | vox | 0 | 24184086885 | 3161 | 237240199 |
| validation | vox | 0 | 25223653845 | 3161 | 238523704 |

The validation run saved 857087 instructions over 3161 scans (0.36%).
The discovery runs had different scan counts. These instrumented samples
cannot establish whole-browser savings.

Odd rounds ran left to right, even rounds in reverse.

| Round | Control | Combined | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 16943893981 | 17018494405 | 14392961020 | 14411123598 |
| 2 | 17206428163 | 17005107221 | 14352196664 | 14358420786 |
| 3 | 17070073514 | 17453222201 | 14265075226 | 14288473387 |
| 4 | 17513774160 | 17098787957 | 14224892661 | 14226250203 |
| 5 | 17041439747 | 17022132030 | 14193946008 | 14208242343 |
| 6 | 17031272903 | 16800673545 | 14341819755 | 14359260692 |
| 7 | 16822903916 | 17237549613 | 14117313683 | 14145696643 |
| Median | 17041439747 | 17022132030 | 14265075226 | 14288473387 |

The combined scan used fewer instructions in 4 of 7 rounds.
The median change against control was -0.113%.
Vox was 19.33% above Brave's lower median.
Maximum Vox divided by minimum Brave was 17453222201/14117313683 = 1.2363.
The 18-CPU host had concurrent builds and one-minute load averages
of 52.46–136.33 between 00:57:35 and 01:00:51 MSK.
The result misses the Brave target and does not establish a live speedup.

All browser processes exited 0 with matching text. All 14 Vox images matched.
Brave round 6 differed by 293269 pixels within 1480×549 at (32,882),
invalidating acceptance. The trial, driver and guard exited 1.
The pilot images differed across engines by 2432547 of 3145728 pixels.
No rounds were retried or excluded.

| Guard | Driver and guard exit | Peak RSS bytes | Adopted PIDs | Adoption error |
| --- | ---: | ---: | ---: | --- |
| tri | 0 | 2489729024 | 20 | None |
| paired | 1 | 861683712 | 78 | None |

## Live and smoke checks

The six-second live capture on the matched binary reached complete through
the proxy with 89 headlines and an initialized JavaScriptCore context.
Both live launches and their guards exited 0. The live page can change.

SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh passed seven
cases exactly and canvas-text within tolerance (2033 different pixels).
Failures were inline-node (6106), ordered-list (2345) and text-decorations
(9976). Repeating those four nonexact cases with separate scans produced
byte-identical PNGs. Both commands and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | 26b35e4382768e7d4be4c878e1e1254bbfe5a74912e48af53df814d9b28a1960 |
| Pilot Vox | e308dddf8499a68763176d1a9185fd372a7b6155a6ab9bdd0a470e9e99b49d82 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 590dc3ec2f7b6e1f1b7bfc1a508520fd538168a36c6dc8851d7ad751db105de0 |
| fixed/manifest.json | 3bea7626a76d812cfa4fc295f234d84665876f58a081e322d58f56cf0fceabb3 |
| tri/inputs.json | 0401e6eca8aa0144039b6e7dae6209e5b1b48f3292cc2c1c8cabfa96d9b86198 |
| paired/inputs.json | 5c7f5570f637760622792f26ab7f3dce947e7a5a5745cf3563d1f30e35bdd6b0 |
| paired/runtime-libraries.json | 3f3241011444ef77ea1ec14d918603e7eca709ff764905add1503651be487ff3 |
| tri/vox-0/document.png | 14b34d565cc475ac581cda601a12f05b06132970136387d0811915087f5c1f7e |
| tri/brave-0/document.png | 17d17ed9af7758740195644adec1b70b3316a7e3974c5b24532dd6eaa574e387 |
| tri/firefox-0/document.png | c0a019ee19e1f1d4514cfc86434e21fa37498670f7eacec145e2d4dc0ede335e |
| paired/pair-6-brave/document.png | 9d51335a4b54f4352c29e71354a113de1c9fac4dcd9eaa08ffd1494a382682a9 |
| after/document.png | 2ac204a0805b2145d292af496e95197944bb980b41a928be46fea87f40a3d0b2 |
