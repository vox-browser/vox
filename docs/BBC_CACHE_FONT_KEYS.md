# BBC disk cache and prepared fonts, 16 December 2026

Neither series met the 10% instruction target. Vox used slightly more
instructions than Brave at both medians. The font series also failed
Brave pixel validation in round seven. Its statistics include that
attempt for diagnosis only. Neither change showed a reliable
whole-browser gain. See also [earlier measurements](BBC_PIXEL_CODES.md).

## Changes

Commit 193906ca4 uses same-directory rename for each staged response file.
A directory at a file destination now fails publication instead of receiving
a temporary file. The first write creates missing parents on demand and
retries once. Receipt-last publication, cancellation, integrity checks and
file names remain unchanged. Readers obtain file type and size together,
reject non-regular files and recheck the length after reading. A concurrent
invalidation produced intermittent os.file_size warnings under the control.

Commit 8b321247d uses the existing fastsha256 implementation for the complete
decoded font before storing it for file-backed shaping. On macOS it uses
CommonCrypto. The portable implementation remains available elsewhere.
The live proxy sample showed both resource cache publication and
sha256__block_generic under prepared_font_cache_path.

## Focused checks

The staged compiler d797ea7481123d9f7cf4634c913193ea7a06a5c14c8b3bc1913ba3b406e1c134
used -memory-limit 10G -cc clang -w -enable-globals -skip-running.
cachepolicy/disk_test.v passed default GC, -gc none and -prealloc -gc none.
platform/prepared_font_path_test.v passed default GC and -prealloc -gc none
using production paths, -d vox_sparse_ttf and -d vox_ui2. Both policies
ran in separate processes in each configuration. Compiler, test and guard
exits were zero. Compiler and browser limits were 12 GiB, test execution
3 GiB.

Temporary -prod tests used processmetrics.instruction_snapshot around
each operation group. One fresh process per row, each storing 87 new
32 KiB responses, reading them, replacing them and reading again.
All responses were verified. New stores fell 2.45% by median. Replacement
medians rose 0.12%. Read medians rose 28.07% and 13.74% with wide variation.

| Policy | New | Read | Replace | Read again |
|---|---:|---:|---:|---:|
| Control | 623807555 | 102409616 | 856686799 | 109966611 |
| Default | 608040209 | 91611577 | 782010837 | 90709631 |
| Default | 606035145 | 140701480 | 835266962 | 141273365 |
| Control | 622132713 | 102966534 | 790565462 | 103638538 |
| Control | 627122953 | 143524749 | 810983512 | 105770120 |
| Default | 613065442 | 122333662 | 790215649 | 97327739 |
| Default | 607363288 | 140755443 | 820509475 | 140863232 |
| Control | 613632072 | 100777201 | 797803377 | 100231900 |

In a separate read test each process read the 87 BBC cached responses
ten times (4009824 body bytes per pass). Control totals were 1322248083, 1478950722, 1276646030, 1302891360.
Default totals were 1197057270, 1221567536, 1182739486, 1198357429 in the same interleaved order
as above. Median change was -8.75%.
The synthetic read regression did not reproduce on this fixture.

Computing paths for 22 decoded WOFF2 fonts (4406180 bytes) took
203741038, 9760996, 9764890 and 203904071 instructions in portable,
accelerated, accelerated and portable order. Each filename matched the
full portable SHA-256 plus .ttf. This 95.2% reduction applies only to
key generation. The first temporary driver failed compilation (exit 1,
unsupported trim_suffix). The corrected driver and read and write
benchmarks passed with compiler, runtime and guard exits 0.

## Browser protocol

Fresh six-second Vox launch on https://www.bbc.com/ over HTTP proxy
127.0.0.1:52610, followed by eight-worker curl prefetch into a private
cache and tools/page_archive.py. The sealed archive held 580 responses
including the malformed Freight URL's 404. tools/bbc_replay_clock.py fixed
Date to the HTTP date, which [amplifies timers](BBC_TIMER_WAKEUPS.md).
Both browsers executed original author scripts through non-forwarding
original-origin SOCKS/TLS replay. JavaScriptCore initialized and compiled
code in diagnostics. The BBC bootstrap CORS error persists. Scripting
parity is unverified. There were 88 headlines and body hash
0e8649fb83d93b5b9a8a56538064929ccc401517672d360cdb31e26306bd535e.

tools/bbc_browser_instructions.py --capture-reference --repeat 1 recorded
14945802734 instrumented Vox instructions and 14330375176–14330375176
for Brave. Both original reference PNGs remained pinned. Separate
--reference-engine vox launches used JSC_reportCompileTimes=true and
cache or font diagnostics. VOX_CACHE_PUBLICATION_DIAGNOSTICS recorded
87 published entries on both arms with 14873537901 candidate and
14637107367 control instructions. No diagnostic counts earn credit.

Each comparison used --repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app
with --expected-vox and --expected-brave, a shared publication lease,
runtime library discovery and input verification. A run_trial wrapper
set one control flag per comparison. The other optimization stayed enabled
in both arms. The control, candidate and Brave ran in that order on odd
rounds and reversed on even rounds. All attempts are included. The guard
adopted processes using the driver's private PID registry. Other builds
shared the 18-CPU host. Each production build used -prod -parallel-cc,
33 units. Compare within each table.

Vox 0.1.9 and Brave 158.1.100.62 used fresh processes and private
profiles and caches, retained OS caches, 1024×768 at 2× and two seconds
to settle. Vox was offscreen and Brave on the secondary display.
Exclusive coalition counters cover launch through encoded document PNG
including native setup, readiness, exited helpers and owned services.
Individual exited identities are incomplete. Vox ends before file write.
Brave includes CDP delivery. GPU execution, outside services, replay,
later audits and teardown are excluded. Unless noted browser exits and
checks passed. Failed checks preclude acceptance. The 10% gate requires
ten times maximum Vox at most nine times minimum Brave lower bound.

The pinned Vox and Brave screenshots differ at 2446485 of 3145728
pixels. Per-engine stability cannot demonstrate equivalent rendering.

## Disk probes

Control set VOX_PROBE_CACHE_DIRECTORIES=1 to repeat parent and destination
checks and separate read probes. Both arms used exact rename.

00:45:33–00:47:51 MSK, one-minute load 12.55–16.53.

| Round | Control | Candidate | Brave interval | Difference |
|---|---:|---:|---:|---:|
| 1 | 14603834241 | 14484475092 | 14823861408–14835719838 | -119359149 |
| 2 | 14459656240 | 14375006285 | 14698801012–14700579136 | -84649955 |
| 3 | 14445682378 | 14306163376 | 14316921863–14332081427 | -139519002 |
| 4 | 14230898248 | 14417628622 | 14313149721–14314536594 | 186730374 |
| 5 | 14280560238 | 14449630339 | 14372711600–14372711600 | 169070101 |
| 6 | 14848393617 | 14292360928 | 14392807219–14395178341 | -556032689 |
| 7 | 14462377604 | 14479761129 | 14426705271–14439379078 | 17383525 |


Across 7 valid Vox pairs the medians were 14459656240 and 14417628622 (-0.29%).
Candidate won 4, median paired change -84649955.
Observed Vox and Brave lower medians were 14417628622 and 14392807219 (+0.17%). Maximum Vox over minimum Brave was 1.0120.
Driver and guard exit 1, 83 adopted processes and peak sampled RSS 846135296 bytes.

The result is small relative to variation. It does not establish a
repeatable browser improvement.

## Font hashing

Control set VOX_PORTABLE_FONT_SHA256=1.

00:50:14–00:52:36 MSK, one-minute load 9.11–23.53.

| Round | Control | Candidate | Brave interval | Difference |
|---|---:|---:|---:|---:|
| 1 | 14670040824 | 14610273390 | 14542112153–14565551944 | -59767434 |
| 2 | 14954859315 | 14379736865 | 14364809525–14374133022 | -575122450 |
| 3 | 14598790472 | 14958331913 | 14546477393–14548611309 | 359541441 |
| 4 | 14530239260 | 14676882161 | 14707826016–14728048356 | 146642901 |
| 5 | 14592988692 | 14602589062 | 14759684792–14763551780 | 9600370 |
| 6 | 14827103231 | 14358226175 | 14534634254–14546564407 | -468877056 |
| 7 | 14240981224 | 14191600763 | 14650107253–14660725536 | -49380461 |

brave 7 exit 1, kernel 0, Captured document differs from its unchanged pixel reference, pixels differing 3.
Across 7 valid Vox pairs the medians were 14598790472 and 14602589062 (+0.03%).
Candidate won 4, median paired change -49380461.
Observed Vox and Brave lower medians were 14602589062 and 14546477393 (+0.39%). Maximum Vox over minimum Brave was 1.0413.
Driver and guard exit 1, 80 adopted processes and peak sampled RSS 901906432 bytes.

Both diagnostic launches prepared the same six fonts (1265396 decoded
bytes), with identical digest sets and exact reference PNGs. Accelerated
and portable diagnostic counts were 14762640976 and 14518055625.
These single instrumented runs include compilation logging and do not
establish a browser speedup.

## Other checks

tools/bbc_three_browser_instructions.py --pilot-only ran on the same
archive. Launch counts were 14437777006 for Vox, 14303545493–14327879363
for Brave and 47856133220–47875279637 for Firefox 162.0 including
Marionette screenshot delivery. The pilot pins its own PNGs. It is one
sample per engine, with no repeatability check. All three browser exits
and the pilot and guard exits were zero. The guard adopted 20 processes
and sampled up to 2510176256 RSS bytes. Firefox has no separate kernel
status in this driver.

The updated browser loaded BBC Home through the live proxy at six seconds
with readyState complete, JavaScriptCore initialized, 88 headlines and
134 image elements. Browser and guard exited 0. This verifies a live
load only. Launch instruction counts do not measure rendering time.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh produced 11
byte-identical actual PNGs before and after. Both commands and guards
exited 1 for unchanged upstream differences in inline-node (6106),
ordered-list (2345), text-decorations (9976) and canvas-text (2033).

The reference and before build started at 206f6537f and verified at
67dd491ff. Both cohorts, diagnostics for the two changes, pilot, live
recheck and after screenshots used the same production executable,
built at 193906ca4 with local changes and verified at 8b321247d.
The receipt records matching build inputs across those revisions.


## SHA-256

| Input | SHA-256 |
|---|---|
| refs Vox | a415dd9b54e21a735fc605b8ad1486b7dd43a671fba31918e34168054031a1e2 |
| refs compiler | d797ea7481123d9f7cf4634c913193ea7a06a5c14c8b3bc1913ba3b406e1c134 |
| refs build inputs | f93858558a5affdda599a4351ac61aacfa7e5847d62a1185a6c6c69f9bc16dd0 |
| refs Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| refs VoxAdblockWorker | 930a746b06a8530e88dfa95121f9eb1d68c51d3503b1d3e142e918aa2a1302a2 |
| refs libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| refs libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| refs libVoxSnapshotDeflate.dylib | a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac |
| refs libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| cohort Vox | 4d59b2b8913b399fcd0b23edc47828845f8ae6fd0c3af6236baecd228a6f236c |
| cohort build inputs | d70941e7f4f092831f644c8a5d8b6d654703113125fec37916e5fbdcf85dd8fc |
| cohort VoxAdblockWorker | 1d22e1033f5c05b253600f693253edd7ca78f15dad38fb9d9ca70889fd221cad |
| trio firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| raw/manifest.json | 0961a9b9b6002e948e674c394a76bec9562ac7c3ba6f9aca2c5563cfae124723 |
| frozen/manifest.json | 92906548e26de97582f167a80318e2ff465ebd55f089bac911fb49f104192673 |
| refs/pair-1-vox/document.png | eaa83ce5fb7606be8bb38c2ff8a5d1e9bb1dfa075a4b9f84c830457b942f63bf |
| refs/pair-1-brave/document.png | a2f173a1cd931d2d0230e30e395b9c709345b14aae08db01a0c086901cab89c5 |
| trio/inputs.json | 6e5a8418aeabb2403b66c48fd3eeefdfce74bd5275a243179c2dc8c1b32aab93 |
| micro | 71a7a50924280e291fd835f7cbec5a9b624093af15c588c1c12cac23f1f443a4 |
| key | 6e9a271a03d7dcb0d5657bde83e6eb546b08bb26b4119298802895b90b07da9d |
| reader | 7a888cd44d3aec36e26edbd422316d6cec2ab2b7d8c95d29d4b9d273cf6671b7 |
| cohort/inputs.json | 131ff5a718b16db5adcf0d273ca680e67b526e0b715d206dc09e09059e97a961 |
| cohort/pairs.json | a0b1ccc3cf52a5898a41a30e4203302fcd50a66c796fed3d4c89bad8920e575f |
| cohort/runtime-libraries.json | 1df955b16becc9134916cdb7124fd2b58965331ccf4120fed158856349e7bd2a |
| fonts/inputs.json | 591ee96a0b5508188c1c9b280a68043bae8f320d8d5d3003b6749395dc1f5bfa |
| fonts/pairs.json | 467a73fdb9b6e271b3e153afefd912dda2553058277a7a07428e63479f5d0230 |
| fonts/runtime-libraries.json | c9d0d2ad47ade160fa5e055fe60ed659ada462e5846617bcd0c506548342e521 |
| Original HTML | d9cf8614639770c058b41fea95b57b6136d48891480a4d6bcd6283635d5e9238 |
| Replay HTML | cb425750291e18195ddfed89fe81eba0f9f8114a32d12dd70a90c30d9789c198 |
