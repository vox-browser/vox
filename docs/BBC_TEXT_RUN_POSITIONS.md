# BBC HTML text runs, 15 December 2026

**No demonstrated launch improvement.** Commit 2d5894899 counts line feeds
while finding the end of an HTML text run. It keeps the last line start
to determine the final column. VOX_RESCAN_TEXT_POSITIONS=1 restores a
second scan in the same executable. Both modes hoist the insertion and
4096-rune bounds out of the loop.

The single-pass median rose 0.07% from 16034537458 to 16045603647.
Four of seven paired differences favored the change, with median
difference −84958161. Brave's median lower bound was 14293728765.
Vox was 12.26% above that and the maximum Vox / minimum Brave ratio
was 1.1389 against the 0.90 goal. Brave also failed a pixel check.
These instruction counts cannot establish a render time improvement.

## Parser checks

html/parser_raw_text_run_test.v passed in both modes under default GC
and -prealloc -gc none. The staged compiler used -memory-limit 10G
-cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running
and the production module path. Compilation, runtime and guard exits
were zero. All jobs used run_memory_bounded with 12 GiB and 3 GiB
for focused runtime checks.

A temporary preallocated test with the same flags scanned the longest
inline BBC script in script_data state 40 times, resetting the input
offset and checking 6081400 consumed runes. Thread snapshots excluded
decoding. Fresh processes in rescan, single, single, rescan order used
1154135098, 604979429, 605591309 and 1155452648 instructions.
This 47.6% isolated reduction is why the change is retained. The probe
did not use production optimization.

## Proxy and references

The initial live Vox launch exited zero but supplied no reusable cache.
curl through HTTP proxy 127.0.0.1:52610 populated the page_archive.py
cache for https://www.bbc.com/ with eight resource workers.
bbc_replay_clock.py fixed Date, [affecting timers](BBC_TIMER_WAKEUPS.md).
bbc_three_browser_instructions.py --pilot-only used Vox 0.1.9,
Brave 158.1.100.62 and Firefox 162.0. All pilots used the same earlier
Vox executable. Counts below are in that order.

* 560 responses missed 11 scripts. The headline audit failed in all
  three browsers. Vox used 13191824243, Brave 13174851209–13176702465
  and Firefox validation aborted without a reported interval. Exit 1.
* 571 responses passed but missed two further scripts. Counts were
  15377186651, 14739772391–14743736003 and 46474088177–46475919463.
* 573 responses included all 13 scripts and a malformed Freight 404.
  Counts were 16061899384, 14800437510–14802823829 and
  45844568774–45847651624. This last pilot fixed the references.
  Both later drivers and guards exited zero. Firefox has one final
  pilot with exit zero and no separate kernel status.

Final pilots agreed on all 87 headlines and body text SHA-256
00496b44ca3fd120ebcd9b2ccda82ee64ad7d04bfe196c2d919c4662f40d7f53.
Visible decoded image counts were 3, 2 and 2. The pilot missed
apple-touch-icon.png and site.webmanifest, the cohort missed the latter.
External service connections were blocked.

## Launch through document PNG

As in the [previous run](BBC_PAINT_BOX_INDEX.md), exclusive coalition
counts include startup, target/window setup, exited helpers, allowed
owned services, readiness polling, two seconds of settlement and PNG
encoding. Exited helper identities are incomplete. Vox ends before disk
write, Brave includes CDP delivery and Firefox brackets WebDriver
delivery. Later audits, teardown, GPU execution, outside services and
replay are excluded. Fresh private processes and caches used original
scripts via sealed original-origin SOCKS/TLS replay without forwarding,
1024×768 at 2×, Vox offscreen and Brave on the secondary display.
OS filesystem and shader caches remained.

The managed -prod -parallel-cc build used 33 units with unchanged
inputs at dirty a49c8378c. Under a shared publication lease,
tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper
set the rescan variable only for control. Even rounds reversed the
column order. No retries or exclusions.

| Round | Rescan | Single | Brave | Single minus rescan |
|---|---:|---:|---:|---:|
| 1 | 16127652254 | 16026422599 | 14564283942–14565514097 | -101229655 |
| 2 | 16114924474 | 16026145485 | 14152111765–14177375898 | -88778989 |
| 3 | 15898365323 | 16118205264 | 14293728765–14295485685 | 219839941 |
| 4 | 16169956627 | 16051038501 | 14417722477–14425153820 | -118918126 |
| 5 | 16034537458 | 16045603647 | 14275231411–14285366521 | 11066189 |
| 6 | 15983384966 | 15898426805 | 14166974165–14176905373 | -84958161 |
| 7 | 15883104829 | 16082751459 | 14423155882–14423155882 | 199646630 |

All 21 kernel exits were zero and content matched. All Vox ownership
and pixel checks passed. Brave validation exited 1 for round five with
three differing pixels. Other validations exited zero. Cross-engine
references differed by 2424996 pixels. One-minute loads ranged from
45.99 to 103.15 on 18 CPUs between 21:46:08 and 21:48:58 MSK.
Contention and run variation limit attribution. Final pilot, diagnostic
and cohort guards adopted 20, 2 and 79 processes via shared PID
registries without errors. Peak cohort RSS was 925548544 bytes.
Cohort driver and guard exited 1.

## Independent checks

A separate --capture-reference run with
VOX_COMPACT_TEXT_RUN_POSITION_DIAGNOSTICS=1 logged rescan=false.
JavaScriptCore initialized with 6011 execution and binding stages.
The BBC bootstrap script failed CORS. Full scripting parity remains
unverified. The six-second live proxy capture also logged rescan=false,
initialized JavaScriptCore and reached complete with 87 headlines.
Both checks and guards exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh exited 1
with guard exit 1 in each mode. All 11 actual PNGs matched byte for
byte across modes. Both failed inline-node (6106 differing pixels),
ordered-list (2345) and text-decorations (9976).

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 37cb0dae86e748bea2deaae293f23a28e4667409d09a999034f630e9e9b73f93 |
| Replay HTML | 80a62df9cf38dc6e31ddb3ebe240c7cb620134231e6125cc47f0e6b12de9ed9c |
| Pilot Vox | ba58e113c1652df7e1a8f1e7b02ff343c5f90e543d1f9b0c11bdb95652952df3 |
| Build inputs | 0fe9a41fca3118d801f8dacdbc8509eefb2c489b940b6a020c979b1364234414 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | 2cdbbdb65b1b44dcfd22795ca9616e695ac17fd56e967b9c8c72f71f50c28e9d |
| script | 550d592834cb3e06b12269b24af5830bd272f5c628755c133ccb4fc0ca64e91c |
| probe | a12d4afe643c19a7f312e24b59dc020c1a7562ae94f70cc44f44815937173363 |
| failed/frozen/manifest.json | cbf2a5b0a7c22011d626feb5dacb63c3641879b432ced553d69cbcb89de46a1d |
| partial/frozen/manifest.json | ab7ecc41a5a29639bbf00e65a38c2f4dd88a128eb3d59600306ad903159a7e44 |
| raw/manifest.json | 9ab11ce7cdf8238ff1209f6ab3342fbfd438fd6816ac3b46297105046e94e304 |
| frozen/manifest.json | a2407101411a2e342d9ec90e6362c3712dc4c9eaa1ae4a4327f26b88c1c1f797 |
| refs/inputs.json | e38670c7a85905f6edb4638b07f992f9a600f2a5416b77afb0fb8c50ef17dc28 |
| cohort/inputs.json | 78189a7774db38ce54e65837f91fc64b5ffd7d89945c16544f4fafc23e354eb2 |
| cohort/pairs.json | 8bc44e719687f1f50275e29629b156999817abc7280d9e99d1c141d7350f2929 |
| refs/vox-0/document.png | bfc6aa0133a85e3b215c94c140c09549f834af5f938175c47ce0e7758bd4abc8 |
| refs/brave-0/document.png | a9dfdb6a8e357c3d4021004654b143f076e7ad77459d53232582c8f4992b8a08 |
| refs/firefox-0/document.png | 4d2a09daf533d1802034e84e64c86dbbe6d340b75ba66402bf478e437f9d6a52 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 30f2032d12acfde69ccd990527eae1ae48e92a6a11ae1afcb1f10f7460451ff3 |
| VoxAdblockWorker | 4dcb7db1d7d7154bbad202a2c255cd2938b2a8c45a51691be930c4863856abcd |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
