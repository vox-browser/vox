# BBC paint preparation, 14 December 2026

Reverted in c8933316b after a median regression. Commit b548ef2f2 skips constructing a length resolution context for
initial corner radii and avoids separate gradient and image lookups
when the computed background has no images. Solid colors, filters,
outlines and the distinction between snapped corners and unsnapped
overflow clips remain. The fast path is independent of the site.

## Method

Two private live captures at 1024×768 and 2× through HTTP proxy
127.0.0.1:52610 reached screenshot completion. Native cache resources
from the first capture plus eight-worker proxy prefetch supplied
tools/page_archive.py and tools/bbc_replay_clock.py. The fixed replay
has 581 responses, including a malformed Freight URL's 404. Original
author scripts ran with Date fixed at the response time. This amplifies
timer work as described in [the timer report](BBC_TIMER_WAKEUPS.md).
The fixture has changed since [the fallback runs](BBC_EXHAUSTED_FONTS.md).

The guarded tools/bbc_browser_instructions.py --capture-reference
--repeat 1 pilot used instruction, thread, layout and load-stage
diagnostics. Vox recorded 27627686288 and Brave 14716227143–14719845316
instructions. Both browsers, driver and guard exited zero. The pilot
defined per-engine references only. The audit found 87 headlines, three
visible decoded images in Vox and two in Brave. Body text SHA-256 was
5f7d5476938b97ec05a77fac516eeab2eeee801886739ff0015952446c20e882.

| Input | SHA-256 |
| --- | --- |
| Original HTML | ddbf5237daf1cc18ab2c2d7aeff7ae196cdb39d3409cd70295572c632276f2c1 |
| Fixed manifest | 499a812b1d6e014f31c94cab70cb24269315429b74fbab7315ad96584bac128c |
| Pilot Vox | 067fc7b554a12cb9e4f356b35dc06671c3649ebec887237d77ebf56c2acc9fcb |
| Vox PNG | 64463a59c0a0c636fe7e4257b1ab7e8bb064eac4ca672940da2173ac7a3ab40e |
| Brave PNG | 9eb650101fb4e513f5909db1d415e470539ca482214a5dd4d586ab109612175d |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |

The same driver used --archive, --output, --timeout 65, --repeat 7,
--control-vox-app Build/v/Vox.app and --expected-vox and --expected-brave
with the pilot PNGs. A run_trial wrapper set VOX_RETAIN_EMPTY_PAINT_INPUTS=1
only on control. Only separate discovery and validation enabled paint
and JavaScriptCore timer diagnostics and instruction stage logging.
The driver verified hashes under a canonical bundle lease and used the
same private registry for --memory-guard-registry and the 12 GiB guard's
--adopt-pids-from. Each fresh launch used an empty private profile and
cache, original-origin SOCKS/TLS replay without forwarding, a 1024×768
document at 2× and two seconds to settle. OS caches were retained.

Exclusive resource coalition counts include startup, window and target
setup, exited helpers and owned services through encoded document PNG
availability. Vox stops before file write. Brave brackets CDP delivery.
Replay, audits, teardown, GPU execution and outside services are excluded.
These are whole workflow instructions. They do not measure render time.

## Alternating rounds

| Round | Vox control | Vox candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18250812536 | 18488557572 | 14672108532 | 14704049430 |
| 2 | 18501097081 | 18623277409 | 14379813210 | 14398727111 |
| 3 | 18460971625 | 18531941888 | 14228888385 | 14236685001 |
| 4 | 18228669578 | 18489543340 | 14367195423 | 14398036616 |
| 5 | 18508610855 | 18475690137 | 14259213288 | 14299260812 |
| 6 | 18450070470 | 18602681707 | 14220207770 | 14241555708 |
| 7 | 18685963040 | 18614201507 | 14428129033 | 14448444433 |

Medians were 18460971625 for control, 18531941888 for the candidate
and 14367195423–14398036616 for Brave. The candidate used 0.38% more
instructions at the median and regressed in rounds 1–4 and 6. The
worst candidate / lowest Brave ratio was 1.30963. All content audits
passed and all browser kernel exits were zero. The only failed trials
were Brave rounds 3, 5 and 6 with 188, 188 and 278489 pixels differing.
The two engine references differed by 2436883 of 3145728 pixels.

The comparison fails both gates. Driver and guard exited 1 with 76
adopted processes, no adoption error and peak sampled RSS 893566976
bytes. Trial starts saw one-minute load 9.15–12.73 on 18 CPUs during
18:31:44–18:33:37 MSK. Both Vox arms used the same production build
from 8915a7bfb with -prod and 33 parallel C units.

| Input | SHA-256 |
| --- | --- |
| Vox comparison | 9bed0fa3dcd2e9eb598fe2fe43d68583cc5ccd42eb27432d987db8f9a0ec952e |
| Build inputs | ed5b1edee53b4f0fc7d5d2fd67e2a4c6912b3e857647f6d95a13a802606ce54d |
| Runtime library manifest | 52ac6c453a2a71a09a39bd1698c72f8d5eed5dc1d7d7a0fd7b495595f73b56f5 |
| Benchmark inputs | 7c6b08ac7661cd130a162790ae823738c05825ad792ad3c35a093539697289fc |

## Separate checks

The candidate logged the shortcut on both diagnostic replays and live.
During discovery, nine paint projections took 701540509 thread
instructions in control and 638615395 in the candidate. During validation
eight control projections cost 624487282 and nine candidate projections
cost 639206289. Pass counts varied, and the reduction within paint did
not produce a demonstrated launch benefit. The difference in overall
medians is within trial variation.

Guarded tools/bbc_three_browser_instructions.py --pilot-only on the
candidate recorded Vox 18598664814, Brave 14341293155–14344615826 and
Firefox 162.0 through WebDriver PNG delivery 46407582926–46413823041.
Browser trials, driver and guard exited zero. Content passed across all
three and Vox and Brave matched their original PNG hashes. Firefox
decoded two visible images and had no earlier reference on this fixture.
Its executable SHA-256 was
6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c
and PNG SHA-256 was
b621bc7d8b68e52c5368d6f2d21f82b450973c59ab191e12f85b2caa6d9c2433.

The six-second live proxy candidate check reached complete with 87
headlines and 121 images at 1024×768 and 2×. Browser and guard exited
zero. Live and replay selected and ran JavaScriptCore, including native
timer callbacks. Arial remained unavailable for BBCReithSans-fallback.
The NGAS dotcom-bootstrap.js request failed CORS and timed out live.
Live traffic was not controlled for timing.

V 0.5.3 4f0af06 compiled layout/box_paint_inputs_test.v and
layout/chromium_snapped_radius_constraint_test.v with -memory-limit
10G -enable-globals -d vox_ui2 -w -skip-running -o CHECK, default GC
and repository and Build/v/modules on the module path. The new test
initially failed compilation due to a helper in a different test file
and then an optional color assertion. After correction both suites
passed under 3 GiB guards and the new test also passed in control mode.
The experimental test is available in b548ef2f2.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh
on the earlier executable
9032954b34b1f54bc6462ecbbf01fcee703d5c55cb4757789a6bf84f737090b4
and on the candidate produced byte-identical actual PNGs in all 11
cases. Seven matched upstream. Both comparisons and guards exited 1
with inline-node differing by 6106 pixels, ordered-list 2345,
text-decorations 9976 and canvas-text 2033.
