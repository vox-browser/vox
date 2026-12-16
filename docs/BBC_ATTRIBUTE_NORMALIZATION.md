# BBC attribute name normalization, 15 December 2026

Commit b33aaf22b defers normalization until the first attribute of
matching byte length. Only an ASCII uppercase byte requires checking
the element namespace and document type. This preserves first-match
order even when a namespace-aware setter stored a mixed-case spelling.

**No demonstrated launch improvement.** The cohort failed validation.
Across six complete Vox pairs the deferred path won four times. Median
paired change was −144761539.5 instructions, but the median of deferred
runs was 16759101249.5 versus 16742983007.5 eager (+0.096%). Host
contention and variation limit attribution. Across all seven candidate
and Brave observations, Vox's median 16931305397 exceeded Brave's median
lower bound 14368047985 by 17.84%. Maximum Vox / minimum Brave lower
bound was 1.2054 against the 0.90 target. These diagnostic counts cannot
establish a rendering time gain.

## Focused checks

dom/named_node_map_enumeration_test.v passed with default GC and
-prealloc -gc none, with VOX_EAGER_ATTRIBUTE_NAMES set to 0 and 1.
The new case checks mixed-case lookup and removal before switching
from HTML to XML. Staged V used production paths with -memory-limit
10G -cc clang -w -enable-globals -d vox_sparse_ttf -d vox_ui2
-skip-running followed by separate execution. Compile and browser guards
used 12 GiB and focused runtime guards 3 GiB. All focused exits were zero.

A temporary preallocated probe without -prod took 2761 nonempty
attribute lists from Python HTMLParser over the archived HTML. It
recreated each on an HTML div with value x. Each fresh process measured
calling-thread instructions for 40 passes per query using has_attribute.
All four runs had the same hits. Across this synthetic query mix the
median sum fell 24.2%. Page lookup frequencies differ.

| Query | Hits | Eager | Deferred | Deferred | Eager |
|---|---:|---:|---:|---:|---:|
| style | 160 | 108051952 | 82007723 | 81083171 | 108688447 |
| class | 87480 | 115717119 | 88950739 | 88384144 | 114622777 |
| id | 1440 | 80224000 | 46738737 | 46607562 | 80570431 |
| data-testid | 55760 | 134361279 | 83119585 | 83581489 | 133710983 |
| CLASS | 87480 | 253277008 | 224428937 | 222119887 | 252712938 |

## Launch through document PNG

The [prior comparison](BBC_RULE_ATTACHMENT.md) defines the same scope.
A live capture through HTTP proxy 127.0.0.1:52610 provided the private
resource cache. A new proxied HTTPS GET for https://www.bbc.com/ and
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
references. Earlier Vox 0.1.9 used 16066478390 instructions, Brave
158.1.100.62 used 14792028340–14834537845 and Firefox 162.0 used
45803355780–45804162655. These are single observations. All saw 87
headlines and body text hash ed8a5d5bb378ccb84736e44aa52cdad2d70f7b3991d17313a86db85abc998870.
Vox had three visible decoded images and the others two. Vox reported
the Arial fallback unavailable.

Both Vox builds used -prod -parallel-cc with 33 units. The measured
build started at dirty 9ded8f86b and verified at dirty e153cbcad with identical build input hashes.
tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper set
VOX_EAGER_ATTRIBUTE_NAMES=1 only for control in the same executable.
Odd rounds ran eager, deferred, Brave and even rounds reversed the order.

| Round | Eager | Deferred | Brave | Deferred minus eager |
|---|---:|---:|---:|---:|
| 1 | 16737775856 | 17029111942 | 14426781113–14449047626 | 291336086 |
| 2 | 17467858889 | 16586897102 | 14164167722–14171400173 | -880961787 |
| 3 | 16524298001 | 16931305397 | 14557425095–14566282018 | 407007396 |
| 4 | 16748190159 | 16505611828 | 14918217121–14925443985 | -242578331 |
| 5 | 17120846867 | 17073902119 | 14299463329–14321799809 | -46944748 |
| 6 | 16426708038 | 16007628989 | 14242269880–14247084492 | -419079049 |
| 7 | failed | 16997296036 | 14368047985–14378846264 | — |

The round seven control failed ownership validation (exit 1, cleanup
status 15). The scan flagged VoxAdblockWorker PID 21145, parent 21141,
while the measured root was PID 21432.
It vanished before identity verification, so its coalition is unknown.
The other 13 Vox trials passed ownership and pixel checks. All 20
completed launches had kernel exit zero and matched content. Brave
validation exited 1 for rounds one and two (14622 differing pixels each)
and four (69305). All other completed validations exited zero.
Cross-engine references differed by 2421294 pixels. No retries.

One-minute start loads ranged from 196.31 to 241.46 on 18 CPUs during
19:16:02–19:22:45 MSK. Pilot, diagnostic and cohort guards adopted
21, 2 and 83 processes via shared PID registries without adoption errors.
Peak sampled cohort RSS was 927137792 bytes. Pilot and diagnostic drivers
and guards exited zero. Cohort driver and guard exited 1.

## Diagnostics and broader checks

A separate --capture-reference with VOX_TRACE_ATTRIBUTE_NAMES=1
logged 94113 lookups with no matching name length. JavaScriptCore
initialized with 3569 traced execution and binding stages. The bootstrap
script failed CORS and NGAS timed out. Script behavior remains incomplete.
A separate live proxy check with a six-second delay reached ready state
complete with 87 headlines and 118758 skipped normalizations. Both live
checks and guards exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh produced
byte-identical actual PNGs across both modes for all 11 tests. Eight
passed. Against upstream, inline-node differed by 6106 pixels, ordered-list
by 2345 and text-decorations by 9976. Both suites and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 43cb75e9e00a263fee0016a27d99df3a530a8cf311a58d1b8e527cc7ac7e61c4 |
| Replay HTML | 79397a04c28087319a8899032bc46d344bc838438c818fea0a372ba393e266f4 |
| Pilot Vox | c5b085da30fa70bb0253a850f51259791d4e7075058861f515bde4282ef9d0c0 |
| Build inputs | 22e30359844aab3ed8f381d4adcef18f5116c04f5c476ada358eb1ea20e45a56 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | bb12f05aec661a6699f20141e6e2489cd8a58cbafaf6f6c7af23f235731a70fa |
| probe | 13476643c38c3cb88fe51d9b72158ca09e857460e453c886538364a35bb9c88e |
| names | efdae6043373072ab45cb1679d12856132b014a2346022bf6c35e493ec403055 |
| raw/manifest.json | 14aa7f8933d20b93c3d25bb8b13c6d913961213131a845daefa60356822d8bc6 |
| frozen/manifest.json | 9b988aea40f08a1d87882d8cbbdfa023679bd81c4d0791525b0f8973016531e1 |
| refs/inputs.json | 5ee27649ab88031db1a129e3f1515307decf29ce043f62308c52c2b5892ccde5 |
| cohort/inputs.json | dde32bb6146b349d253f01dd10f8b32bbfd97cddb9fcfaead5f946e4a24cfe57 |
| cohort/pairs.json | 4c7bdd679bade7857e7be9ec46cfe5b7264b130db0181e0200c59a01f09aa359 |
| refs/vox-0/document.png | 1955466cc5406c47a6b351fa1ba8a375666439cfacc210fa3cf889d18ff6bfbe |
| refs/brave-0/document.png | 894d26b3c1b8eb5cdca82465a3d85fae29e32a342aae5ec1b7b3cbd0b3ad5888 |
| refs/firefox-0/document.png | e735781846599365a9aef805be40a2c5cd2c43fed984854f697606f9e625c441 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 12deca928ef022b126d6519b95b745b6af48f299cd2e25abd0189576104a042f |
| VoxAdblockWorker | 4dcb7db1d7d7154bbad202a2c255cd2938b2a8c45a51691be930c4863856abcd |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
