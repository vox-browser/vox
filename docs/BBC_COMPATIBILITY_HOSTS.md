# BBC compatibility rules, 28 December 2026

Commit 1c0ca1b00 uses the canonical hostname to reject incompatible
user-agent rules before running URLPattern. Only rules whose compiled
hostnames share a literal DNS name, optionally prefixed by a wildcard,
get a suffix check. Possible matches still require the full pattern,
including scheme, port and path. Rules with different hosts or complex
patterns keep the full scan.

## Checks

The staged V compiler used -memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 and production module paths with -skip-running
on loader/site_compatibility_test.v. Default GC and -prealloc -gc none
binaries ran separately under 3 GiB guards with the normal configuration
and VOX_RETAIN_COMPAT_PATTERN_SCAN=1. All compiler, test and guard exits
were zero. The tests compare transformation results to direct matching
including IDNA, nested subdomains, dynamic hosts, credentials, ports and
mixed rules. Commit b4877cde8 adds an isolated control to the BBC driver.
PYTHONPATH=tools python3 -m unittest bbc_browser_instructions_test passed
128 tests with driver and guard exits zero.

Separate live https://www.bbc.com/ launches used VOX_PROXY=http://127.0.0.1:53164,
private caches, document-only PNGs and six seconds of settling. Both
reached BBC Home, ready state complete, with JavaScriptCore initialized.
VOX_TRACE_COMPAT_HOST and JSC_reportCompileTimes on the candidate showed
484 rule skips and 806 optimization entries live. A separate replay
diagnostic showed 484 skips and 823 optimization entries. These are
rule counts, not distinct requests. Both live checks logged the bootstrap
CORS failure and NGAS timeout. Replay logged the CORS failure. Full script
parity remains unverified. Live browsers and guards exited zero.

Both SCREENSHOT_REUSE_PRODUCTION=1 ./compare_screenshots.sh runs and guards
exited 1. Eight cases passed and all eleven actual PNGs were byte-identical
between builds. Against upstream, inline-node differed at 6106 pixels,
ordered-list at 2345 and text-decorations at 9976. No allowances changed.

## Scope

The proxy and live cache supplied 640 responses, including a malformed font
URL returning 404. tools/page_archive.py and tools/bbc_replay_clock.py
retained author scripts and fixed Date at the response time, which can
[amplify timers](BBC_TIMER_WAKEUPS.md). Local original-origin SOCKS/TLS
replay never forwards misses. The fixture has 92 headlines. The
[previous comparison](BBC_TYPED_LONGHANDS.md) used a separate capture.

Each launch includes native startup, window and target setup, readiness,
two seconds of settling and PNG encoding at 1024 × 768 CSS pixels, 2×.
Vox 0.1.9 ends offscreen before file write. Brave 159.1.101.67 on the
secondary display includes CDP delivery. Firefox 162.0.2 includes Marionette
delivery. Fresh processes, private profiles and empty browser caches retain
OS caches. Exclusive coalition counters include exited helpers and owned
services. Individual exited identities may be incomplete. GPU execution,
outside services, replay, later audits and teardown are excluded.

tools/bbc_browser_instructions.py --timeout 180 --capture-reference --repeat 1
preceded --repeat 7 --control-vox-app Build/v/Vox.app --control-retain-compat-pattern-scan
with --expected-vox and --expected-brave pointing to the original reference
PNGs. Both Vox arms use the same production executable. Only the control
sets VOX_RETAIN_COMPAT_PATTERN_SCAN=1. Order is control, Vox, Brave in odd
rounds and reversed in even rounds. Pixel checks test stability within each
engine. tools/bbc_three_browser_instructions.py --pilot-only uses the same
archive without repeat pixel checks or a separate Firefox kernel status.
All drivers use shared publication leases, pinned inputs and matching
--adopt-pids-from and --memory-guard-registry paths under 12 GiB guards.

## Launch instructions

| Round | Full scan | Vox | Brave | Firefox | Validation exits |
|---|---:|---:|---:|---:|---|
| refs | — | 16642633110 | 14577253106–14578304868 | — | brave 0, vox 0 |
| diag | — | 17030247199 | — | — | vox 0 |
| 1 | 16945391746 | 16439177779 | 14286646585–14302019097 | — | brave 0, control 0, vox 0 |
| 2 | 16816955526 | 16686584123 | 14304987299–14311457090 | — | brave 0, control 0, vox 0 |
| 3 | 16809498465 | 16917895161 | 14352130425 | — | brave 0, control 0, vox 0 |
| 4 | 16678483151 | 16654194014 | 14150527998–14168905620 | — | brave 0, control 0, vox 0 |
| 5 | 16832979461 | 16772147959 | 14272345041–14272932306 | — | brave 0, control 0, vox 0 |
| 6 | 16803824897 | 16811965203 | 14488588953–14504345004 | — | brave 0, control 0, vox 0 |
| 7 | 16655456703 | 16737901165 | 14170169319–14179174786 | — | brave 0, control 0, vox 0 |
| Pilot | — | 16448866261 | 14261559748–14276980701 | 46414047992–46426604035 | vox 0, brave 0, firefox 0 |

All 21 browser launches exited normally and passed the content audits and
unchanged per-engine pixel checks. The two reference images differ at
2439606 of 3145728 pixels. The driver exited 1 on the instruction target.

The shortcut used fewer instructions in four rounds and more in rounds
three, six and seven. The median paired difference was -24289137
instructions (shortcut minus full scan). Variation within each arm was
larger than the difference of medians. These seven rounds do not establish
a consistent launch improvement.

Vox median 16737901165, Brave lower median 14286646585 (+17.16% for Vox).
Full scan median 16809498465, change -0.43%.
Maximum Vox / minimum Brave 1.1956. The 10% gate fails because 10 × 16917895161 > 9 × 14150527998.

- refs driver and guard exit 0, 8 adopted processes, peak sampled RSS 913211392 bytes.
- diag driver and guard exit 0, 2 adopted processes, peak sampled RSS 666173440 bytes.
- pairs driver and guard exit 1, 81 adopted processes, peak sampled RSS 852180992 bytes.
- trio driver and guard exit 0, 21 adopted processes, peak sampled RSS 2469920768 bytes.

Measured rounds 06:50:26–06:53:27 MSK on 18 CPUs, one-minute load 55.86–68.49.

refs from 9790e1a8c, verified at 288f48e99, -prod parallel C, 33 units.

diag from 1c0ca1b00, verified at 1c0ca1b00, -prod parallel C, 33 units.

pairs from 1c0ca1b00, verified at 1c0ca1b00, -prod parallel C, 33 units.

trio from 1c0ca1b00, verified at 1c0ca1b00, -prod parallel C, 33 units.

## SHA-256

Unchanged binaries appear once.

| Input | Digest |
|---|---|
| Original HTML | fe6c4b1137d74d306c7244bf0ee8e5d8fd782ced27135289cfd9f4f76936d6d4 |
| Replay HTML | a545c731698a4d7064d748ed8d7fad88f51c21028975f0277bde0421d672fdb0 |
| refs build inputs | 5cf81da531ce66a55695f96d55a63225278b634e6c08cf7904cbffa397ea8fee |
| refs compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| refs Brave Browser | d69e1b728d5b64126ef16314dd09cce88ec9488d3257eeeeb8c0a8f4803a43bb |
| refs Vox | 3c012c88606ae4234c2b8b021ffc30330506c738f3e4e03c881b41bba02cfd93 |
| refs VoxAdblockWorker | 0e3a0f8bf856067d280838a7da96c00f2d0133735cb7e906f2ee240067ee53d5 |
| refs libVoxAVIF.dylib | 1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9 |
| refs libVoxLaunch.dylib | e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9 |
| refs libVoxSnapshotDeflate.dylib | a109c1b4e737db66e48ca1c247177a1f7bab7e973a387bd82b33cc93133bb6ac |
| refs libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib | 0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650 |
| diag build inputs | 3d27143facfe2ba458e51bb362d1cd30f8f706692dcf99ac66b6a3e7ccb604e1 |
| diag compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| diag Vox | c06817055fa36fd043252973e4c82fcfdfa347b372cb5701e1c78aa8b8b4e102 |
| pairs build inputs | 3d27143facfe2ba458e51bb362d1cd30f8f706692dcf99ac66b6a3e7ccb604e1 |
| pairs compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| trio build inputs | 3d27143facfe2ba458e51bb362d1cd30f8f706692dcf99ac66b6a3e7ccb604e1 |
| trio compiler | 6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5 |
| trio firefox | 4bc47f7801ecdc1052691f00c2f7a60d960fb299d727e9570e16a9e5d87cbbce |
| full/manifest.json | 08549b1f1d0811ec284704822e54f3c59c4ddee41f6cb241e3a2f6839052cd74 |
| refs/pair-1-vox/document.png | e64d27fc1f086c57ea8292588eba3fa1474b708e5d45c9f4d7711626175cf6ef |
| refs/pair-1-brave/document.png | dece25d6f0e0a301166176f6c95a49486be11435b5e73366d3f14c32fb046fb5 |
| refs/inputs.json | 0ee4dea39155b078b2bf53b9101be3ab3d0d81869fb5e3df58d46344990f8813 |
| pairs/inputs.json | 357b1b190fe1422fedc424d590afe0b698a124d877eb4664675187cc370f755c |
| pairs/pairs.json | 2bd9725dd465c5a5a2041ee78359e14c34bdb09314c2e2c65d2733a791c6de7b |
| pairs/runtime-libraries.json | 11b24d3807d1a5406e66a0a807948d56a29acfbf19abef38968f5def8a9a4432 |
| trio/inputs.json | a5f5cecaccbff18ca7f0a913d207e3b4e67e1a6df49223344d2d850469ac454d |
