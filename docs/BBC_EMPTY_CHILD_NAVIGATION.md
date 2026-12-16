# BBC empty child navigation, 15 December 2026

The live proxy trace counted 2514 childNodes:64 requests. Commit f53ec95d6
uses the result of a parent walk to fill firstChild and lastChild for
character data, document types and newly materialized empty elements.
The tree version and pending mutation checks still apply. An identity-only
reply cannot vouch for the wrapper's original hasChildren flag.

The staged V compiler used -memory-limit 10G -enable-globals -cc clang
-d vox_ui2 -w -skip-running with the repository and Build/v/modules on
the path for compact/node_navigation_cache_test.v. Both modes passed
before and after restricting nodeType reads to native node records.
Compiler, test and guard exits were 0. The tests used 3 GiB guards and
covered native insertion, script mutation, sibling order and repeated
reads without another child-list request.

## Capture

A six-second live capture and eight-worker prefetch used HTTP proxy
127.0.0.1:52610. tools/page_archive.py and tools/bbc_replay_clock.py
sealed 578 responses, including a malformed Freight URL returning 404.
The replay kept author scripts at original origins with a fixed Date
and no forwarding. [Fixed Date increases timer activity](BBC_TIMER_WAKEUPS.md).
Every fresh launch used a private profile and cache, OS caches retained,
1024×768 document at 2× and two seconds to settle.

Exclusive coalition instructions include startup, window setup, owned
services and exited helpers through encoded document PNG. Vox ends before
file write. Brave brackets CDP delivery and Firefox brackets WebDriver
delivery. Replay, audits, teardown, GPU execution and outside services
are excluded. Both drivers used 12 GiB guards with PID adoption.

tools/bbc_three_browser_instructions.py --pilot-only recorded Vox
16821399103, Brave 158.1.100.62 14098012161–14098861547 and Firefox
162.0 48456560817–48459632633. All three passed with 89 headlines and
body text SHA-256 65ae56d72182777adec1a1134d1fe06b6aa0c17116ee2f6dd62668b07d551319.
Vox decoded three visible images and its peers two. Pilot browser, driver
and guard exits were 0. Firefox has only this pilot.

## Comparison

tools/bbc_browser_instructions.py --repeat 7 --timeout 65 used unchanged
pilot PNGs and --control-vox-app Build/v/Vox.app. A run_trial wrapper set
VOX_RETAIN_EMPTY_CHILD_QUERIES=1 only on control, with compact query and
timer host diagnostics only in discovery and validation. A shared lease
pinned the dirty 33-unit -prod -parallel-cc build from 8aa1fc45f verified at
f53ec95d6 with identical build input SHA-256
9d7bc44e8137e917b4b31eeff5046f50da63adf9d9bba1ec6bfbd710b3c18d14.

| Diagnostic | Mode | Trial exit | Launch instructions | Child prefetch requests |
| --- | --- | ---: | ---: | ---: |
| discovery | control | 0 | 17347947266 | 2513 |
| validation | control | 0 | 17430707570 | 2513 |
| discovery | vox | 0 | 17330528002 | 2110 |
| validation | vox | 0 | 17461503898 | 2110 |

Odd rounds ran left to right, even rounds in reverse.

| Round | Control | Cached | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 17014255046 | 16957550153 | 14134390058 | 14164604602 |
| 2 | unavailable | 16926464458 | 14403205463 | 14425953025 |
| 3 | 17154159144 | 17080032125 | 14165771925 | 14166886675 |
| 4 | 16852354518 | 16923624305 | 14142555344 | 14168105532 |
| 5 | 17044665282 | 16847861256 | 14171060380 | 14182599387 |
| 6 | 17065077263 | 17001348641 | 14144219840 | 14172331670 |
| 7 | 16930787938 | 16954975071 | 14086519859 | 14105288382 |
| Median | 17029460164.0 | 16954975071 | 14144219840 | 14168105532 |

The cached path used fewer instructions in 4 of 6 rounds with both Vox counts.
The difference between the seven cached and six control medians was -0.437%.
Vox was 19.87% above Brave's lower median.
Maximum Vox divided by minimum Brave was 17080032125/14086519859 = 1.2125.
The 18-CPU host had one-minute load averages of 10.63–13.30
between 01:12:35 and 01:14:33 MSK.
The result misses the Brave target and does not establish a live speedup.

| Guard | Driver and guard exit | Peak RSS bytes | Adopted PIDs | Adoption error |
| --- | ---: | ---: | ---: | --- |
| tri | 0 | 2495102976 | 20 | None |
| paired | 1 | 940621824 | 78 | None |

All seven cached and six completed control captures were pixel-exact.
All 20 completed browsers exited 0 and passed content. Control round 2
failed the ownership audit. PID 53999 had another benchmark's screenshot
arguments but exited before identity verification. The driver rejected
the sample and recorded cleanup status 15. Brave rounds 1 and 3 differed
by 55228 and 293269 pixels respectively. These three trials, the driver
and guard exited 1. No retries or exclusions. The two reference images
differed across browsers by 2432552 of 3145728 pixels.

The comparison fails acceptance. Six control counts and seven cached
counts cannot establish a causal improvement. Both diagnostics recorded
403 fewer requests (16.0%). Their total launch counts moved in opposite
directions. A concurrent Vox workload overlapped the trials.

## Live check and regressions

The live six-second proxy capture recorded 2111 child prefetch requests,
completed with 89 headlines and initialized JavaScriptCore. The replay
diagnostic also confirmed timer dispatch. The separate live stage, host
callback, query and updated query captures and guards all exited 0.
Live input was free to change.

SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh produced seven
exact smoke captures and canvas-text passed tolerance (2033 pixels).
Inline-node (6106), ordered-list (2345) and text-decorations (9976)
failed. All four nonexact captures matched the control byte for byte.
Both smoke commands and guards exited 1.

The same driver matched svg-image-source-switch-same-size exactly
before an incomplete SVG input path stopped the command and guard
with exit 1. With full paths the ten remaining paint server tests all
matched exactly (command and guard exit 0). They cover both ID collisions,
gradient stop insertion, movement, animation and offset changes, transform
and href updates, inherited style and removal from defs.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | 16dfef04bac9da9bcd5715e4f46263bcdc530f574f071c1158953ca20d79c1d3 |
| Pilot Vox | 43513a0643758453804c75a4b4f0b12a3399efa9091c8dac519edb95cbe9d1cc |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 9e21a59aacad6ab126e504e5bef3fb4decf0909d729ac2e0e6de8c4cc463d32f |
| fixed/manifest.json | 8aeb90dd11abfaae9d477e71bdfcf124b8bd62bb852383ea22c7c3a3cf81f14d |
| tri/inputs.json | 74d3b8f13840a1c1affbfe63396789b3886d9673a6dd1b27f353a84188990594 |
| paired/inputs.json | 6a006afd9740af4da2e34beb7023894bb50a409df57c8a92b489efba91407359 |
| paired/runtime-libraries.json | d7fe83c2b9e2717d1f4b484e49912e25b74e00843f766b3c1b711d1014b03dbb |
| tri/vox-0/document.png | 3af7392abd9867422fb8aa8ae7352aa2d8346e7badd2365339257e7a750b15b7 |
| tri/brave-0/document.png | 17d17ed9af7758740195644adec1b70b3316a7e3974c5b24532dd6eaa574e387 |
| tri/firefox-0/document.png | c0a019ee19e1f1d4514cfc86434e21fa37498670f7eacec145e2d4dc0ede335e |
| paired/pair-1-brave/document.png | 33ba69f0afaa51a1c6a9566e8a7c0c441c419d7d0d172368163569a0efe41ac9 |
| paired/pair-3-brave/document.png | 9d51335a4b54f4352c29e71354a113de1c9fac4dcd9eaa08ffd1494a382682a9 |
| after/document.png | 94e83ba93f864e74274f063d04bb7b777a38f19b529f538f9cd278b865c7ba8a |
