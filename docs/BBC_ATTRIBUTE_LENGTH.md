# BBC attribute length experiment, 15 December 2026

Withdrawn in 0df76c8f8. Commit 9ffb12863 delayed HTML name folding
until an attribute had the requested byte length. The mixed lookup
probe improved 9%, but the candidate used more instructions in four
of seven BBC launches. Its median was 15978069728 versus 15925180055
for eager folding (+0.33%). The median paired increase was 40733737.
Variation exceeds the observed difference. The retained DOM test covers
qualified-name collisions across namespaces, removal and later insertion.

## Proxy replay through document PNG

The [cascade experiment protocol](BBC_CASCADE_CHUNKS.md) supplied the
launch scope and settings. The HTTP proxy at 127.0.0.1:52610 supplied
https://www.bbc.com/ for the private cache. Eight-worker prefetch and
tools/page_archive.py sealed 574 responses including a malformed Freight
404. tools/bbc_replay_clock.py fixed Date, which affects timer work.
Fresh profiles used original scripts, original-origin SOCKS/TLS replay
without forwarding, 1024×768 at 2× and two seconds to settle. OS caches
remained warm or uncontrolled. The cohort missed site.webmanifest.
Vox ran offscreen and Brave used secondary display placement.

Exclusive coalition instructions cover startup, target setup, readiness,
owned services, exited helpers and PNG encoding. Exited helper identities
are incomplete. Vox stops before disk write. Brave includes CDP delivery
and Firefox brackets WebDriver delivery. Later audits, teardown, replay,
external services and GPU execution are excluded.

tools/bbc_three_browser_instructions.py --pilot-only provided the original
references. Vox 0.1.9 recorded 16152652800, Brave 158.1.100.62 recorded
16065815623–16089063713 and Firefox 162.0 recorded
48587118145–48593988108. This single pilot used an earlier Vox binary.
All three saw 87 headlines and the same body text hash
7a3c58f08366738ec1875b5d8d0f4ff4270ed1b5e9d4777ce8fe36096753955e.
Vox had three visible decoded images and the others two.

Both builds used -prod -parallel-cc with 33 units. The candidate began
on dirty 9ffb12863 and verified at fb8134150 with unchanged build inputs.
tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs and set
VOX_EAGER_ATTRIBUTE_NAME_FOLDING=1 only for control. The control uses
the same modified loop with eager normalization. Odd rounds ran eager,
deferred, Brave. Even rounds reversed the order.

| Round | Eager | Deferred | Brave | Deferred minus eager |
|---|---:|---:|---:|---:|
| 1 | 15869926816 | 15978069728 | 14902928893–14924500704 | 108142912 |
| 2 | 16147240041 | 15701515846 | 15577478527–15584520130 | -445724195 |
| 3 | 16292454143 | 15894539233 | 14396988702–14397639718 | -397914910 |
| 4 | 15925180055 | 16161172425 | 14580846617–14580846617 | 235992370 |
| 5 | 15862691077 | 16406820690 | 14584231676–14584632213 | 544129613 |
| 6 | 15702417094 | 15743150831 | 14349130041–14350620162 | 40733737 |
| 7 | 16209414460 | 16040860041 | 14451245593–14451245593 | -168554419 |

The candidate median exceeded Brave's median lower bound (14580846617)
by 9.58%. Maximum candidate / minimum Brave lower bound was 1.1434
against a target of 0.90. All 21 kernel exits were zero, content passed
and all 14 Vox ownership and pixel checks passed. Brave validation
exited 1 on rounds two and five (69305 and 3 differing pixels).
Other validations exited zero. No retries. The references differed
by 2427777 pixels across engines. Acceptance failed.

Trial start loads ranged from 42.39 to 88.63 on 18 CPUs during
15:51:31–15:54:04 MSK. Pilot, diagnostic and cohort guards adopted
20, 2 and 81 processes through shared PID registries without errors.
Peak sampled cohort RSS was 909705216 bytes. Pilot and diagnostic
drivers and guards exited zero. Cohort driver and guard exited 1.

## Coverage and regression checks

A separate --capture-reference with VOX_TRACE_ATTRIBUTE_LENGTH_MISSES=1
recorded 94132 skipped folds. JavaScriptCore initialized and thread
diagnostics recorded 7001 JavaScript execution and binding stages.
dotcom-bootstrap.js failed CORS and NGAS timed out. Script parity is
unverified. Live proxied Vox reached BBC Home with complete readiness,
87 headlines and 99471 skips after a six-second settle. Browser and
guard exited zero. This only verifies coverage.

The temporary preallocated probe warmed each query group and counted
calling-thread instructions for 100000 has_attribute calls on a div
with class, data-testid, id and href. Mixed cycled the four queries.
The first two-pass attempt raised class cost by about 11% and was
discarded. The single-pass measurements follow in execution order.

| Query | Eager | Deferred | Deferred | Eager |
|---|---:|---:|---:|---:|
| aria-label | 123202979 | 55346116 | 55311533 | 122940327 |
| class | 91643215 | 92233870 | 92576520 | 91611893 |
| STYLE | 244150760 | 244177378 | 244500069 | 243549626 |
| HREF | 231504086 | 231190168 | 231702199 | 230545520 |
| mixed | 177701938 | 161577384 | 161569713 | 177298783 |

dom/named_node_map_enumeration_test.v passed under default GC and
-prealloc -gc none. css/selector_attribute_visit_test.v passed with
preallocation. Both settings passed on candidate and restored code.
Staged V used production paths, -memory-limit 10G -cc clang -w
-enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running and separate
execution. All focused exits were zero. Guards used 12 GiB for compilation
and browser jobs and 3 GiB for focused execution.

Both SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh runs on the
candidate exited 1 with stable executable hash. All 11 actual PNGs
matched byte for byte between modes. Seven matched upstream exactly,
canvas-text passed with 2033 differing pixels, and inline-node (6106),
ordered-list (2345) and text-decorations (9976) failed both ways.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | cfc7a2e1a6045f4523d00149e1082b624003ea991218dc0ab6ecb0049b258fd9 |
| Replay HTML | b83d89635db5e46ee97fc72e7d712656cc364c431372ada8189acae18d312575 |
| Pilot Vox | 33a67190da6aa20e76331051dde737fe96d995a2322d1c9114ca5becf8592aca |
| Build inputs | e409a5a780944d34cae2dabf660c0c3712697b43ff695bb830741c1be2ec00f9 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | 41f75b42887e08f43adb3e075109c970301ead115fcd7cfd247c5b08ac600604 |
| probe2 | ba46a60723a35921d8729a5cdfde309049c596a54c8c6f4d40d926d2a8e26ba2 |
| raw/manifest.json | 6b45195ac7eed5f1b6fe0b44e267c8d3435ff06ae2c8bfd7521048ccd5ca7ee1 |
| frozen/manifest.json | 601efa0eb2a9cae8d56fc957c1310c5b3304ec7b6a5049d19f1384c37c73c312 |
| refs/inputs.json | 9d3069b521d13235fa6129eaf401fdea8f361fc70e0141101e4cde89f625de9a |
| cohort/inputs.json | 65087a4f298ae99f75cb59e60d4bcf8120a88ea99fb29868184ced73de63286e |
| cohort/pairs.json | 1b17e116962d0ad67b4eea939fb3297aaecba309e830e981b3fe36f5f2687508 |
| refs/vox-0/document.png | fef0e89aae8ea2eec7e33b7d4a7acb49547af575a3b83940b8b0527204611db2 |
| refs/brave-0/document.png | 4def9f4d398496e86d1c11414a210f4ee52bb8dd125320b7cf30241b7f6c2539 |
| refs/firefox-0/document.png | 57661c880c90f3bd787440dd2105830639d43479e2ca5eb8f11e1423e5aae12a |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 503d1febf34e1dc8168ec08e68778c3d16179820664414d962df8aedadfd2a44 |
| VoxAdblockWorker | 542832b9ef8b13b48abe00d37eb205f25b1a3bcac829e47d1078efb4af7936c6 |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
