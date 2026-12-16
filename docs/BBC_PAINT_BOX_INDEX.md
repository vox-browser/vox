# BBC paint box index, 15 December 2026

Commit bdda4bef1 stores the first paint box separately only when a
second box for the same layout handle would overwrite it or a real
viewport entry would be replaced by the synthetic root mapping.
Unique handles use the last box directly. Client geometry and subtree
refresh still read the first box. VOX_FULL_FIRST_BOX_INDEX=1 records
all first boxes for the same-binary control.

**No demonstrated launch gain.** The sparse path won five rounds and
lost two, with a median paired change of −57383283 instructions. Its
overall median rose 0.52% from 16184681646 to 16268847619.
Host contention and variation limit attribution. The change is retained
for its isolated savings and reduced index storage.

Vox exceeded Brave's median lower bound of 14182296576 by 14.71%.
Maximum Vox / minimum Brave lower bound was 1.1657 against the 0.90
goal. One Brave pixel failure also invalidates acceptance. These are
diagnostic capture counts and cannot establish a rendering time gain.

## Focused checks

layout/client_geometry_index_test.v passed with default GC and
-prealloc -gc none. layout/paint_subtree_refresh_test.v passed with
preallocation. Both modes ran for every binary. Checks cover three
occurrences of a handle, real and synthetic viewport entries, live
animation, refresh and arena reuse. Staged V used production paths
with -memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running followed by separate execution. Compiler
and browser guards used 12 GiB and focused runtime guards 3 GiB.
All focused exits were zero.

A temporary preallocated test without -prod wrapped each of 87 escaped
headlines in section, div, article, div, p and span. Sections were 300px
wide, articles had 10px left margins, paragraphs were 360px wide and
the viewport was 1024×768. With native document and paint storage
enabled, each fresh process warmed the index, then counted calling
thread instructions for 100 invalidations and rebuilds. All recorded
43800 last entries in total. The final 437 real entries agreed by
pointer across first and last lookups. The separate first map held
437 entries in full mode and zero in sparse mode. Full, sparse,
sparse, full used 100721895, 60945070, 65057832 and 109881383
instructions. Median cost fell 40.2%.

## Launch through document PNG

The [prior comparison](BBC_SRCSET_WIDTHS.md) defines the same scope.
A live capture through HTTP proxy 127.0.0.1:52610 provided the
private resource cache. A new proxied GET for https://www.bbc.com/ and
eight-worker curl prefetch supplied tools/page_archive.py with 573
responses including the malformed Freight 404. tools/bbc_replay_clock.py
fixed Date, [affecting timers](BBC_TIMER_WAKEUPS.md). Original-origin
SOCKS/TLS replay used original scripts without forwarding, fresh processes,
private caches and profiles, 1024×768 at 2× and two seconds to settle.
OS filesystem and shader caches remained. Vox captured offscreen and
Brave used secondary display placement. Replay missed site.webmanifest
and the pilot also missed apple-touch-icon.png.

Exclusive coalition instructions include startup, window or target setup,
readiness polling, owned services, exited helpers and PNG encoding.
Individual exited helper identities are incomplete. Vox ends before disk
write, Brave includes CDP delivery and Firefox brackets WebDriver
delivery. Later audits, teardown, replay, outside services and GPU work
are excluded.

tools/bbc_three_browser_instructions.py --pilot-only supplied unchanged
references. Earlier Vox 0.1.9 used 16006574643 instructions, Brave
158.1.100.62 used 15057169523–15059911649 and Firefox 162.0 used
48206499688–48215715284. These are single observations. All saw 87
headlines and body text hash 46b5c24bfaa7ee2ca79d882424a47d64195e3c4a863552ebe2f4780d0d026660.
Vox had three visible decoded images and the others two.

Both Vox builds used -prod -parallel-cc with 33 units. The measured
build started at dirty bdda4bef1 and verified at dirty e5780e991 with identical build input hashes.
tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper set
VOX_FULL_FIRST_BOX_INDEX=1 only for control in the same executable.
Odd rounds ran full, sparse, Brave and even rounds reversed the order.

| Round | Full | Sparse | Brave | Sparse minus full |
|---|---:|---:|---:|---:|
| 1 | 16148463762 | 16091080479 | 14182296576–14184455507 | -57383283 |
| 2 | 16111438602 | 16356356012 | 14561578142–14577149793 | 244917410 |
| 3 | 16225224489 | 16009355799 | 14307058905–14317585135 | -215868690 |
| 4 | 16041273606 | 16486399519 | 14209236931–14213634001 | 445125913 |
| 5 | 16479054647 | 16344868705 | 14152527407–14177016962 | -134185942 |
| 6 | 16506939622 | 16268847619 | 14156008875–14156451143 | -238092003 |
| 7 | 16184681646 | 16164609365 | 14142525271–14149227588 | -20072281 |

All 21 kernel exits were zero and content matched. All 14 Vox
ownership and pixel checks passed. Brave validation exited 1 for
round two with three differing pixels. All other validations exited
zero. Cross-engine references differed by 2416885 pixels.
No retries or exclusions.

One-minute start loads ranged from 155.26 to 182.78 on 18 CPUs during
21:12:23–21:16:17 MSK. Pilot, diagnostic and cohort guards adopted
20, 2 and 79 processes via shared PID registries without adoption errors.
Peak sampled cohort RSS was 898203648 bytes. Pilot and diagnostic drivers
and guards exited zero. Cohort driver and guard exited 1.

## Diagnostics and broader checks

The first live trace logged 18 eligible images in a queue of 69 and
20 layouts, including 13 with image data changes as the leading dirty
reason. Browser and guard exited zero.

A separate --capture-reference with VOX_TRACE_FIRST_BOX_INDEX=1
logged nine rebuilds with 20331 last entries and zero first overrides.
JavaScriptCore initialized with 5599 traced execution and binding stages.
The bootstrap script failed CORS and NGAS timed out. Script behavior
remains incomplete. A separate live proxy check with a six-second delay
reached ready state complete with 86 headlines. It logged 24 rebuilds
with 53384 last entries and zero first overrides. The content differed
from replay. Browser and guard exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh produced
byte-identical actual PNGs across both modes for all 11 tests. Eight
passed. Against upstream, inline-node differed by 6106 pixels, ordered-list
by 2345 and text-decorations by 9976. Both suites and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | e10b5a389fdbb6d7c4ab0825523934957bef08c7209ce18ffc747ced0cb324b8 |
| Replay HTML | d1891b1bdd5ae8014eb94a95d380377a4f35c9b23dc1857c11eb5743a97c0d24 |
| Pilot Vox | 63e1131b1548e6914ae99f900fb95124560da01d66f7f197736cf1a020d7cf13 |
| Build inputs | 94581e7cad1d4f06cc2bb2dac1c271ad942d8f6cc6fc01ab39a2affc8ede7762 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | 06e61fc97b85a35fb7d2ee8e8c6d755c43b3cadd3b555c7cb06dcc06b9304f91 |
| probe | 354159183e4fb0a76443c73be06d6d00b1b23164cda9bf7c402c15eeead0dad5 |
| headlines | b81d57fa771d7f06e4f7bf779a7ca404ebc22d231240a163ee50cc937a22ec41 |
| raw/manifest.json | 2f6ede131ade1e43f643de5d21cdb279811b5917bc29e5e15a0790f46a37444f |
| frozen/manifest.json | d5f72fef1e152a3fee38bf1df0110f0ff1970413fa5440ea39c898b8fed3d228 |
| refs/inputs.json | e3c712b32c562da7be21c2cb3fab54f55967eecca03d8acf7c296d3048471b94 |
| cohort/inputs.json | f20cdcd435cb2a8745b98f1529346d645b663bab13f9832ddc76eaab5f961688 |
| cohort/pairs.json | 3d066b21955951fd8d9c81c9fea705fc0bdc830f477bf5f751ca6e4a4fac8261 |
| refs/vox-0/document.png | 51309a8876af2ae1397247884fdfba92115a9dfc0fb97a0fdf1fe850f6532aee |
| refs/brave-0/document.png | 3d32915f0f94177d402f9a0231edfa3bef981645bfa4df649dd3b346a7dcea05 |
| refs/firefox-0/document.png | a715b5e202eb10aa6d4032419e1cf9125de65d82f31645f571a887c571939b56 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | ba58e113c1652df7e1a8f1e7b02ff343c5f90e543d1f9b0c11bdb95652952df3 |
| VoxAdblockWorker | 4dcb7db1d7d7154bbad202a2c255cd2938b2a8c45a51691be930c4863856abcd |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
