# BBC scrollable overflow geometry, 15 December 2026

Commit 4ec1d93af reuses the child's styled node, used values and
untransformed origin from its border calculation while propagating
descendant overflow. Both modes share the new border, alignment and
transform lookups. VOX_REPEAT_OVERFLOW_GEOMETRY=1 repeats the recursive
lookup and coordinate calculation only.

**No demonstrated launch gain.** The reuse path won three rounds and
lost four. Its median rose 0.55% from 15765256211 to 15851630979.
Median paired change was +126279490 instructions. Host contention and
run variation limit attribution. The isolated reduction is the reason
for retaining the change.

Vox exceeded Brave's median lower bound of 14534688348 by 9.06%.
Maximum Vox / minimum Brave lower bound was 1.1220 against the 0.90
goal. These measurements cover the capture workflow and cannot establish
a rendering time gain.

## Focused checks

The initial test and probe compiles exited 1 because a local variable
shadowed the geometry parameter. After renaming it,
layout/overflow_alignment_test.v passed with default GC and
-prealloc -gc none, with VOX_REPEAT_OVERFLOW_GEOMETRY set to 0 and 1.
The new case checks a translated child with a left margin and wider
descendant. Staged V used production paths with -memory-limit 10G
-cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running
followed by separate execution. Compiler and browser guards used 12 GiB
and focused runtime guards 3 GiB. All final focused exits were zero.

A temporary preallocated test without -prod wrapped each of 85 escaped
headlines in section, div, article, div, p and span. Sections were 300px
wide, articles had 10px left margins, paragraphs were 360px wide and the
viewport was 1024×768. After layout each fresh process counted calling
thread instructions for 50 coordinate sessions clearing and measuring
document overflow. Repeat, reuse, reuse, repeat used 242487423,
227563158, 229672544 and 243978896. Median cost fell 6.0%.
All runs produced 428 rectangles with raw width sum 10097408.

## Launch through document PNG

The [prior comparison](BBC_ATTRIBUTE_PROJECTION.md) defines the same
scope. A live capture through HTTP proxy 127.0.0.1:52610 provided the
private resource cache. A new proxied GET for https://www.bbc.com/ and
eight-worker curl prefetch supplied tools/page_archive.py with 559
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
references. Earlier Vox 0.1.9 used 15776263592 instructions, Brave
158.1.100.62 used 14741260575–14741871050 and Firefox 162.0 used
46835693965–46842640144. These are single observations. All saw 85
headlines and body text hash 0c090a0f38af0559f9cfea87834bad5ca7b7c72fd0fa0813a917d1ae552e9a8b.
Vox had three visible decoded images and the others two.

Both Vox builds used -prod -parallel-cc with 33 units. The measured
build started at dirty 4ec1d93af and verified at dirty d24ded934 with identical build input hashes.
tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper set
VOX_REPEAT_OVERFLOW_GEOMETRY=1 only for control in the same executable.
Odd rounds ran repeat, reuse, Brave and even rounds reversed the order.

| Round | Repeat | Reuse | Brave | Reuse minus repeat |
|---|---:|---:|---:|---:|
| 1 | 15846571148 | 15972850638 | 14590891668–14598185925 | 126279490 |
| 2 | 15820386065 | 15785285131 | 14682965854–14691364526 | -35100934 |
| 3 | 15660790341 | 15883966399 | 14534688348–14542824574 | 223176058 |
| 4 | 15762538086 | 15681606815 | 14236179165–14263539555 | -80931271 |
| 5 | 15544542015 | 15851630979 | 14259505261–14268896993 | 307088964 |
| 6 | 16458722146 | 15808245489 | 14437765890–14449736401 | -650476657 |
| 7 | 15765256211 | 15917435429 | 14540516539–14555344269 | 152179218 |

All 21 kernel and validation exits were zero. Content matched and all
Vox ownership audits passed. Every capture matched its engine's reference
exactly. Cross-engine references differed by 2422240 pixels. There were
no retries or exclusions.

One-minute start loads ranged from 121.91 to 177.30 on 18 CPUs during
20:12:37–20:16:03 MSK. Pilot, diagnostic and cohort guards adopted
20, 2 and 79 processes via shared PID registries without adoption errors.
Peak sampled cohort RSS was 928677888 bytes. Pilot and diagnostic drivers
and guards exited zero. Cohort driver and guard exited 1.

## Diagnostics and broader checks

The first live trace recorded 27 bounding rectangle and 12 scrollWidth
queries. A second recorded 17 layouts including 10 incremental passes
and 176232295 instrumented thread instructions in overflow measurement.
Both live browsers and guards exited zero.

A separate --capture-reference with VOX_TRACE_OVERFLOW_GEOMETRY=1
logged 9372 reuses. JavaScriptCore initialized with 5927 traced
execution and binding stages. The bootstrap script failed CORS.
Script behavior remains incomplete. A separate live proxy check with
a six-second delay reached ready state complete with 86 headlines
and 31657 reuses. Its content differed from replay. Browser and
guard exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh produced
byte-identical actual PNGs across both modes for all 11 tests. Eight
passed. Against upstream, inline-node differed by 6106 pixels, ordered-list
by 2345 and text-decorations by 9976. Both suites and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 8872098b8fef01e1fc3d484a515dfda9043fade62a3b446a7bb8bbd026ce75ac |
| Replay HTML | 1da342d4bd8019a5c963758bb5069605b3916fdba4d9011344ea088f8b964d91 |
| Pilot Vox | f55fc9986e51bec1f931ecb3b2c50e5cfbe2761a89985c7a3113e60ebd0fc852 |
| Build inputs | 017ecdb25f43edf2136673055caa02ca0db47a839a4f62161ae43a1eb4ba41c7 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | c49727c8813c93018e6a0180dd0fba053bde53e68352ba7262d9b9ec08eb35ee |
| probe | d433cc0c2cfed9be9701671938427d89ad5c5d22e6c20221983d9b6d15b44f74 |
| headlines | 096fc4ddd8abd92643c7c8f4eedf5ecba4ed4e8ffa5d02afe1f50a64c8a4f3fc |
| raw/manifest.json | 3f7e3ee53818d27ee0b752a7e346c330dc71bcb15f28f365042b3c5fc83e31ea |
| frozen/manifest.json | f89e4bab474bfd7521253424fe356af2e137919ed13f0430194dd5a42d6c99b3 |
| refs/inputs.json | a0f9d5763f0770a3f597c5a1baf55d23480c662dff67b25453794b76a70d6571 |
| cohort/inputs.json | c66b6a73c7509841f3bc5e4b9a298c9ea7ae27e5f8b6ffe9aa92087abc20b081 |
| cohort/pairs.json | 2a8c58bf2ad8922d3bde1f93e629aba36efe3f12d8c17276929db591349afdbd |
| refs/vox-0/document.png | d0c8e56adb64343ab52599ba123025cf86f09b692bede01a33fcac6b42ba40d7 |
| refs/brave-0/document.png | c910b7a9ba0378fa92d21c491294837d0e5e3aea15ac66deb1e32f9483977f61 |
| refs/firefox-0/document.png | 2c3a2e9eac554cfe7aa9f4a9aca1abd0d84886410a96b80cd2a969fd6a36d5c6 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 54e435f295c01de852bebb9d2d62afce5d502652babf46764991863ca2bcb513 |
| VoxAdblockWorker | 4dcb7db1d7d7154bbad202a2c255cd2938b2a8c45a51691be930c4863856abcd |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
