# Hacker News launch instructions on 12 December 2026

## Effect of the Vox change

Seven alternating pairs on one production executable reduced the median from
1,746,740,888 to 1,713,349,047 instructions (1.91%). The additional 10% goal
would require at most 1,572,066,799. Six pairs improved. Pair six regressed by
2,902,746 instructions. The worst candidate exceeded the best control.
High concurrent host load limits the precision of the estimate.

Commit `49ef74b76` skips the scratch JavaScriptCore realm for hidden
document-only web captures. The document realm parses the host factory on
demand and defaults to one GC marker, respecting an explicit marker count.
Interactive startup keeps its warmup. The same-binary control uses
`VOX_RETAIN_CAPTURE_WARMUP=1` to restore both defaults. The comparison
measures their combined effect. It does not establish a live-site improvement,
a wall-time speedup, or a change in isolated layout or scrolling performance.

## Browser comparison

Vox used a median 1,725,927,459 instructions in the three-browser runs.
Brave's median was bounded by 7,719,494,829 and 7,735,266,052. Firefox's
was bounded by 38,072,010,197 and 38,074,393,426. Relative to the lower
bounds, Vox used **77.64% fewer than Brave** and **95.47% fewer than Firefox**.
The highest Vox count divided by the lowest competitor bound was 0.22620
for Brave and 0.05481 for Firefox. Both satisfy the integer test
`10 × max(Vox) <= 9 × min(competitor lower bound)`. The Firefox comparison
has the image limitation below.

Every row uses fresh processes, profiles and browser caches with OS file and
shader caches retained. Each group alternates forward and reverse order,
starting with control then change, or Vox then Brave then Firefox.
Counts run from process creation through an encoded document PNG, including
startup and native setup. Vox uses its offscreen document host and samples
before file output. Brave and Firefox use windows on the test display and
include automation, readiness polling and base64 delivery via CDP or Marionette.
Their bounds bracket receipt. Browser content audits, pixel comparisons and
teardown follow the endpoint. Vox also collects its native capture audit.
The same macOS resource coalition counters include exited helpers and owned
Metal compiler, CascadeSets updater and video decoder services. GPU work and
services outside those coalitions are excluded.

| Round | Vox control | Vox change | Vox in comparison | Brave interval | Firefox interval |
|---:|---:|---:|---:|---:|---:|
| 1 | 1744243159 | 1702468500 | 1737692639 | 8025183981–8037886145 | 38108446583–38111971243 |
| 2 | 1727141012 | 1706211443 | 1722305861 | 7688675027–7688675027 | 38366111450–38373900529 |
| 3 | 1759417000 | 1722592092 | 1725927459 | 7682184562–7699091257 | 31705935083–31752313836 |
| 4 | 1758554202 | 1712140989 | 1719785274 | 7719494829–7735266052 | 38072010197–38074393426 |
| 5 | 1746740888 | 1713349047 | 1726566159 | 7773390249–7773878293 | 32115108395–32127693830 |
| 6 | 1749078070 | 1751980816 | 1726158401 | 7713502478–7733513971 | 39347858911–39357121721 |
| 7 | 1746501642 | 1717809175 | 1722624199 | 7852655753–7852655753 | 36476826235–36476860824 |

The frozen homepage ran over loopback HTTP with no-store responses, author
scripts enabled, 1024×768 CSS pixels at 2×, and two seconds of settling.
The loopback origin retains Vox filtering. The live news.ycombinator.com
origin is on the ad-free list. Every trial checked all 30 ordered story IDs.
Vox and Brave matched the unchanged Brave reference exactly. Firefox differed
from it at 122,875 of 3,145,728 pixels in the pilot. All seven Firefox captures
matched the separately pinned pilot. Treat Firefox as a diagnostic comparison
with different rendering. Automation and window setup also differ.

The diagnostic run reported on-demand bootstrap only on the candidate.
JavaScriptCore's sampler recorded two LLInt program frames for hn.js at line
100. An unrecognized sampling interval setting was ignored. The sampler was
absent from the measured runs. Vox audits showed an initialized JavaScriptCore
context and no JavaScript diagnostics. No LibJS execution credit is claimed.

## Reproduction and provenance

macOS 27.2 (26B123), 18 CPUs. Vox 0.1.8, Brave 158.1.100.62 (Chromium
158.0.8127.108), Firefox 162.0. Production receipt
`20261212-141924-b89a56aa` used V `-prod -parallel-cc` with 33 C units.
It started at `49ef74b76` and verified at `2cecf4e54` with a dirty inventory
and the same build input digest. The concurrent shape-cache work is present
on both sides. Compiler SHA-256
`8f95a8a1a4a8b3f42e9450c8876b875f4f54c11047b6132285084912d722dea6`.

The paired run spanned 11:25:01–11:25:56 UTC with one-minute load
99.3–164.2 at launch, 28 adopted processes and 216,711,168 peak sampled
bytes. Comparison runs spanned 11:26:02–11:29:16 UTC with load 133.3–198.5
and 2,334,621,696 peak sampled bytes. The guard observed 137 of 147
registered identities, including every browser root. Ten Brave helpers
registered after capture were absent from explicit adoption samples.
RSS sampling can miss short tasks. The separate coalition instruction
counters include exited tasks. All 35 browser launches, both drivers and
both memory guards exited zero without adoption errors.

The shared bundle was held under a read lease and inputs were hashed before
and after each trial. The following SHA-256 values identify the executables,
archive and images. Group hashes cover the sorted matching absolute paths,
each followed by a space, lowercase file digest and newline in the comparison
input manifest rooted at `/Users/alex/code/vox`.

```text
Brave Browser a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3
firefox 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c
Vox f7d532cecf8225b470890ead383425903765884b473b487ae0274ab5d61c66a8
VoxAdblockWorker 56ce6f1435e5fa4d87a142f82b78f440c2373c8980d5f38606fcd9f7fbcd66ae
hacker-news-home-instructions.png e19c2f094456366ca3ddcaac9032f4696c98b17c8705bdf6f875fb6bc95b15fb
manifest.json e1425162ca7c3373275914a5e7373f4a6a240ae4ce05d3160cf7039371c63ce0
Vox.app/ c7877d7ab8c275c10a45d244eaa6ed2c299b576181a0de640fe80f47210205ea
Firefox.app/ d44219ed0261fdc18cd4b5ec9f29f015ad58c0b80653ebbcc65bdd5940ade221
Brave Browser.app/ 4f1de68ea9746fb4a470101b0b405cc3683a06da71b466ff691c11ffcf0a9289
hn-home-instructions/ bd8bc82c0e4f80237f5d32bce2c9411d79ab9b5f1a88711599e3e067db293bbf
.dylib 989f4844b9d7e02e2df3872b8c27c88432438a81761c6b2dc83ee0fbd6bfb9a4
Firefox pilot PNG 39beb14325bb7c814d84dc712bf3895f30b8d5a73bf1a3a47e4dd02303144706
Vox PNG 2d11943df165339aa9508d7f14501fc0c5e842d7351b20db0ac4add7085f9e94
```

With proxy variables removed in both cases, run each command via
`sh tools/run_v_tool.sh run_memory_bounded --lock "$job.lock" --report "$job.json" --adopt-pids-from "$job-pids.json" --`
using a fresh job path under Build and the corresponding PID registry.
Generate the Firefox pilot once by omitting `--reference` and `--compare`
and using one repetition. Confirm its hash before comparison.

```sh
python3 tools/hacker_news_launch_pilot.py "$job" 7 \
  original=Build/v/Vox.app:VOX_RETAIN_CAPTURE_WARMUP=1 optimized=Build/v/Vox.app \
  --memory-guard-registry "$job-pids.json"
python3 tools/hacker_news_firefox_instructions.py --output "$job" --compare \
  --reference "$pilot/firefox-1/document.png" --repeat 7 \
  --memory-guard-registry "$job-pids.json"
```

## Checks and earlier attempts

Four capture readiness tests passed with V 5dd16be, default GC,
`-memory-limit 10G -enable-globals -cc clang -d vox_ui2 -d vox_sparse_ttf`
and staged font, HTTP and UI modules. Production smoke passed. The
87 focused Python tests passed. The broader 455 tests passed with system
Python after the default interpreter lacked Pillow for two tests.

The first broad batch was stopped when the screenshot wrapper requested
rebuilds. Rerunning `hacker_news_pixels_test` with the pinned executable
failed its existing Brave comparisons on three separate discussion fixtures.
The complete discussion, stitched discussion and initial comment differed
at 8,806, 15,075 and 1,667 pixels respectively. The control and repeat
failed at the same counts. Direct control versus repeat comparisons showed
zero differing pixels in all three. These local full-chrome fixtures do
not select the new remote document-only path.

The initial pilot rejected ambient no-proxy variables. The first Firefox
ownership audit rejected the previously unlisted Apple video decoder service.
One Brave launch found no active display while the panel slept. The driver
now uses online display bounds in that case. A one-round pilot captured all
three successfully (Vox 1,742,580,061, Brave 7,804,859,315–7,833,124,720,
Firefox 38,967,133,904–38,969,159,876) but exited 1 when the pair evaluator
required two rounds. Single-round diagnostics now skip that summary.
These pilots and the separate startup-option and profiling experiments
are outside both seven-round series.
