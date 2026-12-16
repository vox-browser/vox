# BBC stylesheet rule attachment, 15 December 2026

Commit 324c6333f skips a second parent assignment after CSSRuleList
attaches a style, media or keyframes rule. It checks sheet identity
and retains the second assignment if a change callback could have
modified the sheet. Imports retain their loading behavior.

**No demonstrated launch improvement.** Reuse won four rounds with a
median paired change of −85325035 instructions. The overall median rose
0.026% from 16150030403 to 16154203572. Variation and heavy contention
limit attribution. Vox used 11.06% more instructions than Brave's median
lower bound of 14544967423. Maximum Vox / minimum Brave lower bound was
1.1591 against the 0.90 goal. These counts cover the capture workflow
and cannot establish a rendering time improvement.

## Focused checks

css/css_rule_list_parentage_test.v passed with default GC and with
-prealloc -gc none, both with and without VOX_REPEAT_RULE_ATTACHMENT=1.
Tests cover nested media ownership, resource URLs, detachment and a
callback that changes the base URL. Staged V used production paths
with -memory-limit 10G -cc clang -w -enable-globals -d vox_sparse_ttf
-d vox_ui2 -skip-running, followed by separate execution. Compile and
browser guards used 12 GiB, focused runtime guards 3 GiB. All focused
compiler, test and guard exits were zero.

A temporary preallocated probe without -prod split archived data-styled
CSS at /*!sc*/, trimmed whitespace and dropped empty and marker records.
In each fresh process it counted calling-thread instructions around
sequential insert_rule calls on an empty sheet based at https://www.bbc.com/.
All accepted 705 of 707 inputs. Parent checks passed and newline-joined
css_text() hashed to 78ba2d7fd87f78255cb5e26393c050132bc318bfc9547bcd670a6fa9b73f1afd.
Repeat, reuse, reuse, repeat used 321209840, 315851239, 318163987 and
325146910 instructions. Reuse reduced the median by 1.91% in this loop.

## Launch through document PNG

A live load via HTTP proxy 127.0.0.1:52610 logged 761 CSS insertions.
Its private cache and eight-worker proxy prefetch supplied 573 responses
to tools/page_archive.py including a malformed Freight 404.
tools/bbc_replay_clock.py fixed Date, [affecting timers](BBC_TIMER_WAKEUPS.md).
Original-origin SOCKS/TLS replay used original scripts, no forwarding,
fresh processes and private caches and profiles, 1024×768 at 2× and
two seconds to settle. OS file and shader caches remained. Vox captured
offscreen and Brave used secondary display placement. Replay missed
site.webmanifest and the pilot also missed apple-touch-icon.png.

Exclusive coalition counters include startup, window or target setup,
readiness polling, owned services, exited helpers and PNG encoding.
Individual exited helper identities are incomplete. Vox ends before disk
write, Brave includes CDP delivery and Firefox brackets WebDriver delivery.
Later audits, teardown, replay, outside services and GPU work are excluded.

tools/bbc_three_browser_instructions.py --pilot-only supplied unchanged
references. Earlier Vox 0.1.9 used 16161587369 instructions, Brave
158.1.100.62 used 14754420291–14759478953 and Firefox 162.0 used
49766327243–49769556140. These are single observations. All saw 87
headlines and body text hash 18d7f931547a27532742941e3e54f7dc564aca051166018df6278e1efc49b0d7.
Vox had three visible decoded images and the others two.

Both Vox builds used -prod -parallel-cc with 33 units. The measured
build started at dirty 2eaf13e8e and verified at dirty 7241d3c20 with
identical build input hashes. tools/bbc_browser_instructions.py --repeat 7
--timeout 90 --control-vox-app Build/v/Vox.app used the pilot Vox and
Brave PNGs. A wrapper set VOX_REPEAT_RULE_ATTACHMENT=1 only for the
control in the same binary. Odd rounds ran repeat, reuse, Brave and even
rounds reversed the order. All attempts follow.

| Round | Repeat | Reuse | Brave | Reuse minus repeat |
|---|---:|---:|---:|---:|
| 1 | 16221597099 | 15803504666 | 14808398750–14815422416 | -418092433 |
| 2 | 16117665577 | 16287635828 | 14271518370–14339363976 | 169970251 |
| 3 | 16087095251 | 16365606440 | 14118930377–14120544537 | 278511189 |
| 4 | 16150030403 | 16062746493 | 14166823828–14170490545 | -87283910 |
| 5 | 15954557451 | 16054662087 | 14544967423–14553953796 | 100104636 |
| 6 | 16274570484 | 16189245449 | 14570727010–14572692513 | -85325035 |
| 7 | 16444316122 | 16154203572 | 14613284554–14626528566 | -290112550 |

All 21 kernel and validation exits were zero. Content matched and all
Vox ownership audits passed. Every capture matched its engine's reference
exactly. Cross-engine references differed by 2421293 pixels. There were
no retries or exclusions.

One-minute start loads ranged from 188.38 to 245.14 on 18 CPUs during
18:36:42–18:42:58 MSK. Pilot, diagnostic and cohort guards adopted
20, 2 and 80 processes via shared PID registries without errors. Peak
sampled cohort RSS was 851394560 bytes. Pilot and diagnostic drivers
and guards exited zero. Cohort driver and guard exited 1.

## Diagnostics and broader checks

A separate --capture-reference with VOX_TRACE_RULE_ATTACHMENT=1
logged 395 style, 361 media and one keyframes reuse. JavaScriptCore
initialized and thread tracing recorded 5971 JavaScript execution
and binding stages. dotcom-bootstrap.js failed CORS. Script behavior
remains incomplete.

A separate live proxy check with the pinned executable, six-second
delay and trace reached ready state complete with 87 headlines and
the same 757 reuses. Both live checks and their guards exited zero.

SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh produced
byte-identical actual PNGs across both modes for all 11 tests. Eight
passed. Against upstream, inline-node differed by 6106 pixels, ordered-list
by 2345 and text-decorations by 9976. Both suites and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
|---|---|
| Raw HTML | a45a68219f30dab21ac15f57832db31edfa0a1b7c0fbe9df39586173158b9add |
| Replay HTML | fc816a2be68f6703759fa73304a93f1e4ba39bf750f41b270192da95f9011586 |
| Pilot Vox | 871a5c0dba36ee19f1ce7e225f8637e2a99d777a8eb42962799e0e920f43c6bb |
| Build inputs | aeab198fa90a3bd04ebb24e550e06e84eb0f30cbaa71b67a276a7ba4bc354a70 |
| Compiler | f8df3588ced175d8b33f1234c3691d92385cc6b19716809b0ffc2c2f8e892cf3 |
| Probe source | e24c3ef2051bc99fdad7c92ead6ac7bd3aed291fa70f651325dbdcd37250b039 |
| probe | 2304388f3e333290f25e0b7ffb5d49ab9761dd9e7320dc1d3fa137cba70f8b80 |
| rules | 7b72dddaf1156b092329935891b7d3bae523b115b99e99eaf6292ce0bba83d14 |
| raw/manifest.json | fb9bc9bc021f45ccef5dcf3d3f2d488c78c4ab2dac2d885923fcdf946ad993bb |
| frozen/manifest.json | 9570cd6a52f0f83b4a61e0215fcc8690309b92dca73f3198fccfb5500f5ebe46 |
| refs/inputs.json | fc56960109be12e0c666f0aa3c402fed6650ec405710f44c65484940dcd822af |
| cohort/inputs.json | f7c6e789c61743be19ada4bc5d61e3f9e02d5fca9af716eb714f0062385b56c5 |
| cohort/pairs.json | 78fa8e5f7476fec5530f4d5007ab160d417e0c28daca2f6cf05443096ed946c5 |
| refs/vox-0/document.png | 590540f8b8c35be5dd1545894cc065cf7ff17f79e8bb166e3337c9cbb321f949 |
| refs/brave-0/document.png | bf73279032e0d314898a03e758fe635291eca092a4502506a6a1a6b3a44ff08b |
| refs/firefox-0/document.png | ab6a55bf265d9fe1aa5b4732e1be3fde776ce0fb8ff4a398427a6ad7c13e10d3 |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Vox | c5b085da30fa70bb0253a850f51259791d4e7075058861f515bde4282ef9d0c0 |
| VoxAdblockWorker | 307623ddc1b75bc5f61b083faa69127b89d09cf744f8b78bdfdfbbd0a733580f |
| libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| libVoxSnapshotDeflate.dylib | 830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065 |
| libjs-bulk-runner-8414b31297e4f6f919c3a528122041f73383fd4566c732fca18e75bfab368330.dylib | e06bfeb1b49e963f20efe067cf679edf9d9194c9f7c132fe38a372e5f37ab3ad |
