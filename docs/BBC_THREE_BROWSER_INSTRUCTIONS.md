# BBC homepage CPU instructions, 14 December 2026

Brave used the fewest instructions in all seven rounds. By median, Vox
used **85% more than Brave** and **43% fewer than Firefox**. The ranges
never overlap. The highest Vox count divided by the lowest comparison
count was 1.895 for Brave and 0.603 for Firefox.

**Diagnostic only.** All 21 measured launches passed the BBC content
audit and exited normally. The unchanged per-engine pixel checks failed.
Vox showed three photos in the viewport. Brave and Firefox reserved blank
space above the masthead and showed two. Vox differed from Brave on
2,414,124 of 3,145,728 pilot pixels and from Firefox on 2,414,947.
Small differences appeared around relative timestamps. Brave also varied
across the lead photograph despite the same selected URL. These results
cannot establish equivalent rendering or a performance acceptance pass.

## Retired instructions from fresh launch through encoded viewport PNG

| Round | Vox | Brave | Firefox | Changed pixels V / B / F vs own pilot |
| --- | ---: | ---: | ---: | --- |
| 1 | 27302292937 | 15202143479–15226022084 | 46814823960–46828935518 | 0 / 279458 / 0 |
| 2 | 27938857972 | 14885459746–14887271537 | 46335616758–46388237375 | 184 / 279458 / 0 |
| 3 | 27502332290 | 15033874829–15063798865 | 48109632285–48111878974 | 184 / 279458 / 0 |
| 4 | 27820568193 | 14785874461–14824564971 | 48135538215–48142781025 | 342 / 279610 / 0 |
| 5 | 27584595655 | 14743126136–14772548919 | 50933567094–50933630798 | 342 / 279610 / 153 |
| 6 | 27560197973 | 14866718202–14891595513 | 48814961865–48832085674 | 327 / 279610 / 153 |
| 7 | 27361644677 | 15013393675–15033173979 | 47050641103–47053237919 | 327 / 279610 / 153 |
| Median | 27560197973 | 14885459746–14891595513 | 48109632285–48111878974 | |

Odd rounds ran Vox, Brave, Firefox. Even rounds reversed that order.
No attempts were dropped. Each fresh process used a new profile and cache,
retained OS caches, JavaScript enabled, 1024 × 768 CSS pixels at 2× and
two seconds of settlement. The 125-response homepage snapshot was fetched
through the local HTTP proxy and replayed at original HTTPS origins over
one non-forwarding SOCKS proxy. Replay closed connections after each
response, so this cannot measure the [live connection reuse speedup](BBC_PROXY_RENDER.md).
Off-archive reporting and browser service requests were denied.

The same macOS exclusive resource coalition counter includes startup,
window setup, readiness, author scripts, PNG encoding, live and exited
helpers and allowed coalition services. GPU work, external services,
the replay server, post-capture audits and teardown are excluded. Vox
reported its native count before PNG file write. Brave and Firefox
include CDP and Marionette delivery respectively, bracketed by samples.
Their medians use the lower and upper endpoints separately. This measures
whole-browser work, including first-run overhead. It cannot isolate layout
cost or predict elapsed time.

All captures had 87 matching headlines, the authored image inventory,
decoded visible photos and settled fonts. Vox initialized JavaScriptCore
and reported a BBC bootstrap CORS error. The private Firefox automation
session accepted the replay certificate, Brave pinned its public key,
and Vox used the replay CA. The guard adopted 155 process identities
without error and sampled peak RSS of 2,507,112,448 bytes. On the 18-CPU
host at 00:26–00:29 MSK, launch load averages ranged from 8.35 to 11.81.
Browser exits were zero. The driver and guard exited 1 on pixel validation.

## Inputs and reproduction

Vox b3cda444e (dirty checkout, managed parallel C production build),
Brave 158.1.100.62 and Firefox 162.0. App files, fixture bodies and pilot
PNGs were hashed around launches. SHA-256 identities follow.

- manifest_sha256 `861ae5b9015f6a8e4f5168239f013abc2b9b9d6d7a8f4d4294e04c026dcfab64`
- document_sha256 `5d1860f15319cdc88567c7e7503adbef2a4871d3de16a91ba7d0d9e67fa3e548`
- Vox `984367dfdf8526262fe2fb6704a2b2b2e6269275ef46886de7b8172dc5021873`
- VoxAdblockWorker `47f6f785244a0bff833ccdce29c5c38523759e728aea979a522804a94e2a7acf`
- libVoxLaunch.dylib `e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9`
- libVoxAVIF.dylib `1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9`
- libVoxSnapshotDeflate.dylib `830c35d201acb96eec86bff5864da6c9e89b0ab7257a72111930ed5571a84065`
- Brave Browser `a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`
- Brave Browser Framework `356dae103e2ba20a6fb573b7ad85382bafcb691c0d46c6af7727632c0c4ca326`
- firefox `6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c`
- XUL `1616cba1bd8592f6dc62581a6b8939343c476673e4a3e90d50b23e7faab98bad`
- vox pilot PNG `13393b7f9d9ea348b0e4f082a03ebb127330a6374d0fc3b163adbc00e8aa0d8f`
- brave pilot PNG `4e2548a55e1adbbd88d82fb3022feddd89cda6ae07d1352acd1b7a915977e8de`
- firefox pilot PNG `91cd0843a8a65b0d14fb0fca08e1c69b93b30c3eb4e62390a241a94c4cf4836e`

The original temporary archive and profiles were removed. To run a new
cohort, supply a sealed BBC homepage archive in page_archive.py format,
including responsive images, fonts and script chunks. A new capture will
have a different identity.

```sh
env -u HTTP_PROXY -u HTTPS_PROXY -u ALL_PROXY -u NO_PROXY \
    -u http_proxy -u https_proxy -u all_proxy -u no_proxy \
  sh tools/run_v_tool.sh run_memory_bounded --lock "$job.lock" \
    --report "$job.json" --adopt-pids-from "$job.pids" -- \
  python3 tools/bbc_three_browser_instructions.py --archive "$archive" \
    --output "$job" --memory-guard-registry "$job.pids"
```

Preflight attempts are separate from the seven rounds. The first lacked
responsive images, causing a Vox inventory failure and Brave readiness
timeout. Firefox rejected the replay certificate in the first two pilots.
The third passed after completing the image set and setting the session
capability. Two icon responses were added before sealing the measured
fixture. The measured build then ran its own reference captures.
