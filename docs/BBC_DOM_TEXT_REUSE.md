# BBC DOM text attachment, 15 December 2026

Commit 34ffd6e54 passes already validated text to DOM collection during
layout attachment, keeping first-letter prefixes separate. A single flag
records when the collector returned the original bytes. Rendering cache
invalidation clears it, including on whitespace mode and range changes.
Collapsed buffers and iterator results need no extra lifetime. The
VOX_RESCAN_DOM_TEXT=1 control repeats validation and collection.

## Checks

The initial six-second proxy trace recorded 21 geometry passes and
seven flow layouts. The staged V compiler ran with the production
module path, -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 -skip-running on
layout/rendered_text_for_dom_test.v. Default GC and -prealloc -gc none
both passed with the shortcut enabled and disabled. All compilers and
focused tests exited zero. Guards used 3 GiB for focused runs and
12 GiB for builds and browsers.

A temporary preallocated test used HTMLParser data outside script and
style, skipping blank strings and those of 500 characters or more and
replacing line feeds with spaces. It attached 445 text nodes under one
16px parent with collapsing whitespace. After one warm pass it counted
calling-thread instructions over 16 passes of attach_dom_text with
chunk collection and length summation. Control, candidate, candidate,
control recorded 58112863, 15074199, 14908493 and 58073152 instructions
and 254016 bytes each. Input and executable hashes held. All tests
and guards exited zero. The 74.2% median reduction applies only to
this repeated attachment test.

## Browser protocol

HTTP proxy 127.0.0.1:52610 supplied the private live cache and eight-worker
prefetch. A serial tools/page_archive.py capture failed on a malformed
Freight font URL (HTTP 404, exit 1). The 523-response capture retained
that optional error. Including dynamic scripts from the cache gave
536 responses for tools/bbc_replay_clock.py. Both captures and guards
exited zero. Fixed Date [amplifies timer work](BBC_TIMER_WAKEUPS.md).
Original scripts ran on original-origin SOCKS/TLS replay without
forwarding. Fresh private profiles and caches, 1024×768 at 2×,
two seconds to settle, OS file and shader caches retained.

Exclusive coalition counts include fresh launch, window or target setup,
readiness checks, exited helpers and owned services through document PNG
encoding. Vox ends before writing, Brave includes CDP delivery and Firefox
brackets WebDriver delivery. Exited helper identities are unavailable.
Audits, teardown, replay, GPU work and outside services are excluded.

The first tools/bbc_three_browser_instructions.py --pilot-only attempt
failed with ambient NO_PROXY and no_proxy. Vox had no count, Brave
14412675663–14421368914 and Firefox 49530985888–49559752706.
Driver and guard exited 1. With proxy overrides removed, Vox recorded
15484142190, Brave 14261343478–14292909440 and Firefox
47656830057–47660105810. All three trials, driver and guard exited zero.
Firefox has no separate kernel exit record. These single observations
provided per-engine references only. Each pilot reproduced 83 headlines
and body text SHA-256
a8524edec345eaa102745e182c27ad7f8b7eb2551ed76823d2dc5fbff811d49b.
Vox showed three visible decoded images versus two in each peer.

## Launch comparison

The managed parallel C production build used 33 units and stable build
inputs in a dirty shared checkout. The request was for 34ffd6e54 and
the final verification was at b65e21053. A publication lease protected
the comparison. The diagnostic replay logged 2949 shortcut hits,
initialized JavaScriptCore and JavaScript execution stages, with a CORS
error for dotcom-bootstrap.js. It matched the pilot PNG. Its instrumented
24193168855 instructions are excluded. Browser, driver and guard exited
zero. Runtime discovery and validation for both Vox arms passed separately.

tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used the pilot references. A run_trial
wrapper set VOX_RESCAN_DOM_TEXT only for controls. Odd rounds ran
control, candidate and Brave, even rounds reversed order.

| Round | Control | Candidate | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 15772748091 | 15695748563 | 14841219569 | 14856747877 |
| 2 | 15974968209 | 16133541309 | 14236417556 | 14236906413 |
| 3 | 16045894583 | 15964099246 | 14297846981 | 14298809538 |
| 4 | 15710839982 | 16021158365 | 14542107981 | 14553773759 |
| 5 | 16017763830 | 15969816396 | 14197323561 | 14225821760 |
| 6 | 16019998244 | 15894330242 | 14245074548 | 14246128525 |
| 7 | 15918069151 | 16005775092 | 14247795141 | 14275597930 |
| Median | 15974968209 | 15969816396 | 14247795141 | 14275597930 |

Candidate minus control median was -5151813 instructions
(-0.032%). Rounds 1, 3, 5 and 6 improved. Rounds 2, 4 and 7 regressed. Highest candidate over lowest control was 1.0269.
Candidate median versus Brave lower median was +12.09%.
Highest candidate divided by lowest Brave lower bound was 1.1364.
The 0.90 gate failed. Driver and guard exited 1.
All 21 kernel exits were zero and content audits passed. Brave round 6
failed its unchanged pixel reference (266944 pixels inside a 976×549
rectangle starting at 536,882, trial exit 1). All other trial
exits were zero and their per-engine PNGs matched. The entire cohort
is ineligible for acceptance. The statistics retain every round.
Cross-browser references differed by 2411358 pixels.

The 18-CPU host had one-minute load averages of 25.33–38.25
during launches. The pilot and cohort guards adopted 20 and
79 processes respectively. Peak sampled cohort RSS was
929021952 bytes. The page-level change remains
uncertain given variation and contention. No live speed claim.
Launches ran from 08:06:40 to 08:08:57 MSK.

## Live and screenshot checks

A separate six-second live proxy capture on the matched executable
reached complete readiness with 83 headlines and logged 5182 shortcut
hits. Browser and guard exited zero.


With SCREENSHOT_REUSE_PRODUCTION=1, compare_screenshots.sh produced
byte-identical actual PNGs in all 11 cases across control and candidate.
Seven matched upstream exactly and canvas-text passed with 2033 differing
pixels. Inline-node (6106), ordered-list (2345) and text-decorations
(9976) exceeded upstream tolerances in both runs. Both scripts and
guards exited 1. The executable hash held across both runs.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 9c5f108ab530903177509f5717afa189c6950d809d37a8263403d49642885acf |
| Pilot Vox | ecd37732b7bb99518ceeca989e7550ffbcea74961bca628b0808c22b4a93b1f6 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 5b5f99b203b22bc78746583b998ab0fef4a4ebd108a2a2a646fe198cadb9f265 |
| Build inputs | c3a40a51c15de4bdd0e5221ef1205605aabeb7421aea406fcb618bdfc1ed9cbb |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| text.txt | 569eecf04f0a5ba9b4ef95aed6c98a7db78e3bfd32f3233c97a213d94e456d3b |
| micro | 5f2704e71f1502c9c3eaa8f88d2e8970a9354f7b6b3e6a6db47e0cc7a9b8cf6d |
| frozen/manifest.json | eaaf2c9b4593424b3f39f4b7b0417843740eaf2cd25cc7580b2bdb38cce0fddd |
| pilots/vox-0/document.png | 594312ba705535fde4039ee0944855958982dd4e2a66a1cd1b024f885767331a |
| pilots/brave-0/document.png | 2087aa997e73a83fcd79fe0fc431c4b4bf3bd8d3d289612cf5eb26dd74875cb3 |
| pilots/firefox-0/document.png | 84a4e6311ae29b05f3e9f3a5c522bc2e66278030af7b9851f32d6ea656ac385f |
| after.png | 0142500e87460a6ecf7292be34d90fde429c22bddb35154ee24cd5e73b4100f7 |
| cohort/pair-6-brave/document.png | 2ab00c531266afd75d01b5f219d87755cc86ff5a1aa17ff8717239f2bb277523 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
