# BBC responsive image widths, 15 December 2026

Commit 2074e2c32 parses a single positive width descriptor of up to
nine digits directly from srcset. Only whitespace followed by a comma
or end of input can follow the w. Longer numbers, multiple descriptors
and malformed candidates retain the full tokenizer. The change leaves
image scheduling and layout invalidation unchanged.

**The cohort failed validation.** Across six complete Vox pairs the
direct path won four times. Its median was 16293200746 versus 16342814449
for the tokenizer (−0.30%). The median paired change was −156711966.5
instructions. Variation and host contention limit attribution.

Across all seven direct and Brave observations, Vox's median 16205194868
exceeded Brave's median lower bound 14348370408 by 12.94%. Maximum Vox /
minimum Brave lower bound was 1.1701 against the 0.90 goal. These are
diagnostic launch counts and cannot establish a rendering time gain.

## Focused checks

html/source_set_test.v passed with default GC and -prealloc -gc none,
with VOX_TOKENIZE_SRCSET_WIDTHS set to 0 and 1. Cases include leading
zeros, nine and ten digits, mixed densities, duplicate widths, future
height descriptors, parentheses, whitespace and embedded URL commas.
Staged V used production paths with -memory-limit 10G -cc clang -w
-enable-globals -d vox_sparse_ttf -d vox_ui2 -skip-running followed by
separate execution. Compiler and browser guards used 12 GiB and focused
runtime guards 3 GiB. All focused exits were zero.

A temporary preallocated test without -prod measured calling-thread
instructions over 50 passes of parse_a_srcset_attribute on 69 img
srcset values extracted by HTMLParser from the archived HTML.
Each fresh process returned 28950 total candidates. The SHA-256 of
one pass of URL and descriptor lines was consistently
07e8f9534c8f925209cf0ef5efa88eebc1d0cfe2512e4f878d81e62300e0373f.
Tokenizer, direct, direct, tokenizer used 399918426, 273901932,
273438114 and 399814826 instructions. Median cost fell 31.6%.

## Launch through document PNG

The [prior comparison](BBC_OVERFLOW_GEOMETRY.md) defines the scope.
A live load through HTTP proxy 127.0.0.1:52610 logged 18 layouts,
including ten image shadow root changes. Browser and guard exited zero.
A separate curl check timed out after 12 seconds. A new proxied GET for
https://www.bbc.com/, the private resource cache and eight-worker curl
prefetch fed tools/page_archive.py. Eight curl timeouts were logged
during capture. tools/bbc_replay_clock.py fixed Date, [affecting
timers](BBC_TIMER_WAKEUPS.md). All archives included the malformed
Freight 404. Original-origin SOCKS/TLS replay used original scripts
without forwarding, fresh processes, private caches and profiles,
1024×768 at 2× and two seconds to settle. OS filesystem and shader
caches remained. Vox captured offscreen and Brave used secondary display
placement.

Exclusive coalition instructions include startup, window or target setup,
readiness polling, owned services, exited helpers and PNG encoding.
Individual exited helper identities are incomplete. Vox ends before disk
write, Brave includes CDP delivery and Firefox brackets WebDriver
delivery. Later audits, teardown, replay, outside services and GPU work
are excluded.

tools/bbc_three_browser_instructions.py --pilot-only ran on three
archives with identical replay HTML and the same earlier Vox binary.
Each is a single observation. The first returned zero headlines across
all three engines. Vox and Brave validation exited 1, Firefox returned
zero before the headline audit failed. Driver and guard exited 1.
The second included 11 missing JavaScript chunks fetched via the proxy
and passed with 87 headlines. Two more missing chunks were fetched
for the final archive. The last two pilots and guards exited zero.

| Responses | Vox 0.1.9 | Brave 158.1.100.62 | Firefox 162.0 |
|---|---:|---:|---:|
| 560 | 13077038197 | 13975988727–14016770591 | 50826550324–50842499347 |
| 571 | 15354164050 | 14346258993–14351505542 | 46325710402–46333425284 |
| 573 | 16571351261 | 14860995097–14861522646 | 48602841439–48609431487 |

Only the final archive supplied the fixed references. The pilot missed
site.webmanifest and apple-touch-icon.png. All three saw 87 headlines
and body text hash 8e38a46c13fc23013f872c740759f434ff3be2671f1f498219d7fc3bbac282ec.
Vox had three visible decoded images and the others two.

Both Vox builds used -prod -parallel-cc with 33 units. The measured
build started at dirty b6ef4dc9c and verified at dirty ad70e6201 with identical build input hashes.
tools/bbc_browser_instructions.py --repeat 7 --timeout 90
--control-vox-app Build/v/Vox.app used both pilot PNGs. A wrapper set
VOX_TOKENIZE_SRCSET_WIDTHS=1 only for control in the same executable.
Odd rounds ran tokenizer, direct, Brave and even rounds reversed the order.

| Round | Tokenizer | Direct | Brave | Direct minus tokenizer |
|---|---:|---:|---:|---:|
| 1 | 16066536922 | 16099483259 | 14543361516–14559191591 | 32946337 |
| 2 | 16080672948 | 16475093150 | 14219783173–14233844621 | 394420202 |
| 3 | 16345139798 | 16160056419 | 14267371561–14279938514 | -185083379 |
| 4 | 16340489100 | 16017560683 | 14223261346–14243423829 | -322928417 |
| 5 | failed | 16205194868 | 14386280650–14387819335 | — |
| 6 | 16768753074 | 16426345073 | 14348370408–14372496711 | -342408001 |
| 7 | 16766246130 | 16637905576 | 14814243821–14817691330 | -128340554 |

The fifth control failed ownership validation (exit 1, cleanup status 15).
Its root PID 79116 was in coalition 187820. A concurrently observed
code cache worker PID 79114 belonged to coalition 88610 and used the
gh2025 benchmark profile. The gate was left unchanged. The other 13
Vox trials passed ownership and pixel checks. All 20 completed launches
had kernel exit zero and matched content. Brave validation exited 1 for
rounds two and five with 64786 and three differing pixels. All other
completed validations exited zero. Cross-engine references differed by
2428832 pixels. No cohort retries.

One-minute start loads ranged from 126.09 to 194.59 on 18 CPUs during
20:45:29–20:49:33 MSK. Final pilot, diagnostic and cohort guards adopted
20, 2 and 78 processes via shared PID registries without adoption errors.
Peak sampled cohort RSS was 844988416 bytes. Final pilot and diagnostic
drivers and guards exited zero. Cohort driver and guard exited 1.

## Diagnostics and broader checks

A separate --capture-reference with VOX_TRACE_SRCSET_WIDTHS=1 logged
1314 direct widths and eight layouts. JavaScriptCore initialized with
4857 traced execution and binding stages. The bootstrap script failed
CORS and NGAS timed out. Script behavior remains incomplete.
A separate live proxy check with a six-second delay reached ready state
complete with 87 headlines and 1305 direct widths. No image request
failures were logged. Browser and guard exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh produced
byte-identical actual PNGs across both modes for all 11 tests. Eight
passed. Against upstream, inline-node differed by 6106 pixels, ordered-list
by 2345 and text-decorations by 9976. Both suites and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | 2579872da8a9b0ed3af0c58cddd54bda76b5979c11c8d5a70afe34cfdc1fc9d6 |
| Replay HTML | 176e84f8e55191170cce6466055bbc2ac4861a07808d665971a16c8c4413e028 |
| Pilot Vox | e2c509c6cc39537ad7eba17cd8c2f77f62725b60de058b52b3418c5f00aa6fc0 |
| Build inputs | 0a0ec0b56c6523f5ecb1d2512d86f1854f38a4d2377d8c072582261597d112b8 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | 44ffb21d2acdb445110d9e7e1803e4db8ad0a5b36def4ff9d3e830f9b1c93c2c |
| probe | e59e0353ccf2d28f1e6a345f0b8be0e46f40d6083dc73c167c08b2b79d666ed1 |
| srcsets | bde492e7bf6cde7b61653264dcc7f442f0b1b9d58e2b6ce4e44e3968f7543647 |
| failed/frozen/manifest.json | fb3ac1a56f284a3dc2032b9f93c6c5446606c6521794e4b7f43fd36500439201 |
| partial/frozen/manifest.json | 2840fffce37ad78136d3e3ec7fc03e73a04a08c5d5febd969e5e5992d6c2bb57 |
| raw/manifest.json | 9235b29f13b6b44cd5bd234e6af292a5ccc85acf0e90f6548742140dfc57122c |
| frozen/manifest.json | cb4e988c9ddfb8335ce00f921b6e49776be19bf32df7824cec83318c90f930b5 |
| refs/inputs.json | 860dcdd0297c1f269e60ad022b4f281c464fcd74d849c5c50ea865002cb3c12f |
| cohort/inputs.json | 6f1f6f7c0370d6f0d45a71be99ce410aa724140866a165d710337ce73fce4d4a |
| cohort/pairs.json | 02e0bda159e8997e8d192f6215a4e00d807fb696452c4a42eede2406f2a56a6f |
| refs/vox-0/document.png | fba054013426873f73131688f8f4255eb8af6b1ebc733ae119a423d11b1977f8 |
| refs/brave-0/document.png | 9f53fd125b6a05e410b296e286e6565f65219d3c571d9e3402dcc1ab0f6e48e9 |
| refs/firefox-0/document.png | 742eb28a87d869fd704c5706e9b63481d5c739344c0e5912f7133a5304d155b2 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | 63e1131b1548e6914ae99f900fb95124560da01d66f7f197736cf1a020d7cf13 |
| VoxAdblockWorker | 4dcb7db1d7d7154bbad202a2c255cd2938b2a8c45a51691be930c4863856abcd |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
