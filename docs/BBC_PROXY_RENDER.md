# BBC homepage through the live proxy, 2026-12-13

Reusing idle connections within one document's script loader (5dadd18b0)
reduced median elapsed time from **12.432 s to 9.090 s** (26.9%) on
[the live BBC homepage](https://www.bbc.com/). The endpoint was fresh
process launch through completed document PNG, audit and process exit.
It includes network, JavaScript, rendering and capture overhead. It does
not measure isolated layout speed or time until pixels reach the display.

| Pair in run order | First arm | Per-script connections (s) | Reuse (s) |
| --- | --- | ---: | ---: |
| 1 | Control | 12.410 | 9.090 |
| 2 | Reuse | 12.483 | 9.585 |
| 3 | Control | 12.432 | 9.135 |
| 4 | Reuse | 12.642 | 8.913 |
| 5 | Control | 12.276 | 7.993 |
| 6 | Reuse | 14.337 | 9.219 |
| 7 | Control | 12.273 | 8.106 |

All attempts are included. The slowest reuse run took 21.9% less time
than the fastest control. These are observations on a busy 18-CPU Mac
(one-minute load averages 172–234, starting at 19:15:19 MSK). Live
responses and network conditions varied. One control had different
below-fold headlines. Even among the six pairs with matching headline
inventories, every reuse run was faster.

## Workload and checks

Both arms used the same managed macOS parallel C production build
(d835e6244 with local edits, verified against 4d4b626a3). Executable SHA-256
`ca15f1cd21514288812187be3d6da85a9b4f2693967a3bff0bf892221e2f3a83`.
The driver verified executable, helper, bundled dylib and selector hashes
before and after each run. It used the 12 GiB memory guard, a fresh
private profile and cache for each process, retained OS caches, the same
local HTTP proxy from HTTPS_PROXY via VOX_PROXY, empty bypass lists,
and VOX_RETAIN_PER_SCRIPT_CONNECTIONS=1 for control or 0 for reuse.
No profiling or timing traces were enabled during the seven pairs.

Run with distinct output paths and the BBC selectors from
`tools/bbc_browser_instructions.py` in the audit config. Time the process
with a monotonic clock, excluding the subsequent pixel comparison.

```sh
VOX_PROXY="$HTTPS_PROXY" NO_PROXY='' no_proxy='' \
VOX_PROFILE_DIR="$out/profile" LADYBIRD_CACHE_DIR="$out/cache" \
VOX_RETAIN_PER_SCRIPT_CONNECTIONS="$control" \
VOX_CAPTURE_AUDIT_CONFIG="$config" VOX_CAPTURE_AUDIT_PATH="$out/audit.json" \
VOX_CAPTURE_DOCUMENT_ONLY=1 LADYBIRD_SCREENSHOT_DELAY_SECONDS=0 \
Build/v/Vox.app/Contents/MacOS/Vox --enable-javascript --window-width 1024 \
  --window-height 880 --screenshot "$out/document.png" https://www.bbc.com/
```

All browser and guard exits were zero. Every audit had a complete BBC
document, 87 headlines, 120 image elements, three decoded visible images,
loaded fonts and an initialized JavaScriptCore context. Both arms reported
the same NGAS CORS error and timeout. All 13 comparisons to the first
control had zero differing pixels across the 1024 × 796 viewport.
PNG SHA-256 was `43755b91ef7e1dad105ed958f81110b46ba58037e1492d1b2d2bbc623d364124`.

A separate traced pair (LADYBIRD_DEBUG_TIMING and VOX_RESOURCE_FETCH_LOG)
fetched 73 scripts totaling 3,252,549 bytes in each arm with no worker
errors. First script start to last completion fell from 21.128 to 10.127 s.
The V navigation-to-first-document-paint timer was 2.621 vs 2.585 s, so
this does not establish a 10% first-paint gain. The archived BBC proxy
sends Connection close and cannot exercise keep-alive across requests.

The guarded lifecycle suite (`python3 tools/test_resource_lifecycle.py`)
and `v -memory-limit 10G -enable-globals browsernet/cancellable_http2_test.v`
(V 0.5.3 4d52ccb) exited zero. They check scope isolation and one TLS
handshake across three proxied HTTP/2 workers.
