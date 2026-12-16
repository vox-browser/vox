# BBC compact DOM attribute serialization, 15 December 2026

Commit b3a365002 uses a fixed array of indexes for up to 16 attributes.
A stable insertion sort preserves the first qualified name across
namespaces. The writer skips subsequent duplicates. Larger lists retain
the three temporary arrays for names, values and sorted indexes.

**No demonstrated launch improvement.** The stack path won three rounds
and lost four. Its median rose 0.54% from 16096048730 to 16182894873.
Median paired change was +278597103 instructions. Host contention and
run variation limit attribution. The change is retained for its isolated
savings and reduced allocation. It earns no BBC launch credit.

Vox exceeded Brave's median lower bound of 14226138648 by 13.75%.
Maximum Vox / minimum Brave lower bound was 1.1860 against the 0.90
goal. These measurements cover the capture workflow and cannot establish
a rendering time gain.

## Focused checks

browserjs/compact_attribute_state_test.v passed with default GC and
-prealloc -gc none, with VOX_HEAP_ATTRIBUTE_PROJECTION set to 0 and 1.
The new test checks duplicate qualified names in different namespaces
at 16 and 17 attributes against json2. Staged V used production paths
with -memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running followed by separate execution. Compiler
and browser guards used 12 GiB and focused runtime guards 3 GiB.
All focused exits were zero.

A temporary preallocated test without -prod took 2761 nonempty
attribute lists from Python HTMLParser over the archived HTML. It
recreated each on an HTML div with value x. Each fresh process measured
calling-thread instructions for 20 passes of write_compact_attributes_json
into one reserved builder. Heap, stack, stack, heap used 448143908,
210055077, 209447175 and 450543398. The median fell 53.3%.
All outputs hashed to b8b6f947618563d7f32eeb293d1022fae5730663cbf2750df2d9cd46bd3595e8.
Actual pages have different value lengths and escape sequences.

## Launch through document PNG

The [prior comparison](BBC_ATTRIBUTE_NORMALIZATION.md) defines the same
scope. A live capture through HTTP proxy 127.0.0.1:52610 provided the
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
references. Earlier Vox 0.1.9 used 16012321608 instructions, Brave
158.1.100.62 used 14513662614–14515954482 and Firefox 162.0 used
46688777188–46704289328. These are single observations. All saw 87
headlines and body text hash d8379e0bd6723007802dace7b1550a77d788b16632c24cdffc1c0646694a0435.
Vox had three visible decoded images and the others two.

Both Vox builds used -prod -parallel-cc with 33 units. The measured
build started at dirty 979c37405 and verified at dirty 44ec21fc2 with identical build input hashes.
tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper set
VOX_HEAP_ATTRIBUTE_PROJECTION=1 only for control in the same executable.
Odd rounds ran heap, stack, Brave and even rounds reversed the order.

| Round | Heap | Stack | Brave | Stack minus heap |
|---|---:|---:|---:|---:|
| 1 | 15862506788 | 16420015965 | 14444366110–14444648176 | 557509177 |
| 2 | 15945544985 | 16366491137 | 14424941492–14430631264 | 420946152 |
| 3 | 15818818305 | 16097415408 | 14159331559–14163283490 | 278597103 |
| 4 | 16272035012 | 16055008859 | 14226138648–14226679268 | -217026153 |
| 5 | 16096048730 | 15957678033 | 14186773130–14212651677 | -138370697 |
| 6 | 16190983822 | 16631118680 | 14022391004–14033103463 | 440134858 |
| 7 | 16272003877 | 16182894873 | 14285568851–14313259622 | -89109004 |

All 21 kernel and validation exits were zero. Content matched and all
Vox ownership audits passed. Every capture matched its engine's reference
exactly. Cross-engine references differed by 2420695 pixels. There were
no retries or exclusions.

One-minute start loads ranged from 109.74 to 150.57 on 18 CPUs during
19:45:30–19:49:28 MSK. Pilot, diagnostic and cohort guards adopted
20, 2 and 81 processes via shared PID registries without adoption errors.
Peak sampled cohort RSS was 858292224 bytes. Pilot and diagnostic drivers
and guards exited zero. Cohort driver and guard exited 1.

## Diagnostics and broader checks

The initial live trace recorded 2968 JavaScript and binding stages.
The system sampler failed to attach in another diagnostic launch.
Both browsers and guards exited zero.

A separate --capture-reference with VOX_TRACE_ATTRIBUTE_PROJECTION=1
logged 3238 stack projections. JavaScriptCore initialized with 4475
traced execution and binding stages. The bootstrap script failed CORS
and NGAS timed out. Script behavior remains incomplete. A separate
live proxy check with a six-second delay reached ready state complete
with 87 headlines and 3237 stack projections. Browser and guard exited
zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh produced
byte-identical actual PNGs across both modes for all 11 tests. Eight
passed. Against upstream, inline-node differed by 6106 pixels, ordered-list
by 2345 and text-decorations by 9976. Both suites and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 24494e8e501b365d45c99db8d89127c5ece7458625a570edbceb175fadf9f72d |
| Replay HTML | 533f30906ff4755f386bf0f937fa2d19a2faacab49f633c6a3ff39c5f86020a5 |
| Pilot Vox | 12deca928ef022b126d6519b95b745b6af48f299cd2e25abd0189576104a042f |
| Build inputs | 9b8da2bd11126bac0863141ebfa6134d3f95b3bb41e4401e691292d23c274300 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | c63b47d7cb9aa870ef05a7e6b149c3b69946b8e68204f226f9daa2b1193bf297 |
| probe | c06c4548f5127210031bafebe68606762ef8b10c2ce09196d6e3288cb02e1012 |
| names | efdae6043373072ab45cb1679d12856132b014a2346022bf6c35e493ec403055 |
| raw/manifest.json | d8668ec839a734ab090bdd75b8e35d74a694770e028f75e88f7d2322e3b6eec2 |
| frozen/manifest.json | a030bacb5f4573ff9259aa435562f8bde527a41f98a696c3048eb4ee96551c61 |
| refs/inputs.json | e192681b9e249c0d4301d7462150d518d34362c96d18a0fe71c4a3132d02c6b1 |
| cohort/inputs.json | fcf7e909dbd2df09a7bec240a4e0783e49b78b838fd58f37ec2a2020fac664d6 |
| cohort/pairs.json | a3a365ba98f0a8143d3457a97013a61480b539889aa49cfafe8546e018a3a83a |
| refs/vox-0/document.png | 8d3fb18202b1e32cf2a471ff36adee33e0d644354ceb1dc6a3f8dd2db749cfb5 |
| refs/brave-0/document.png | 6093cc6eb7ccc3eb321f49700bb9dae273c7bd48694a1beb08ebed4f82f551c5 |
| refs/firefox-0/document.png | fd838ff13138634278fd9976ea57bf1f7c076721fe8bf42af8142ef4106d4366 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | f55fc9986e51bec1f931ecb3b2c50e5cfbe2761a89985c7a3113e60ebd0fc852 |
| VoxAdblockWorker | 4dcb7db1d7d7154bbad202a2c255cd2938b2a8c45a51691be930c4863856abcd |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
