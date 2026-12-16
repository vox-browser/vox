# BBC background image projection, 14 December 2026

Commit fbc1c03ee classifies computed background images once when deciding
whether paint needs a color context. For an absent image or an all-none
list, boxes skip gradient and coordinated layer lookups. Inline fragments
also skip the unused owner color context. Mixed lists retain indices.
Filters on boxes can still request full color resolution without images.

**The Brave comparison failed.** Two paint diagnostics showed less work
per projection. These do not establish a faster launch or live render.

## Capture and measurement

A six-second live check and eight-worker prefetch used HTTP proxy
127.0.0.1:52610. The entry HTML was fetched via the proxy for the archive.
tools/page_archive.py and tools/bbc_replay_clock.py sealed 574 responses
including dynamic resources and the malformed Freight URL's 404.
Original-origin SOCKS/TLS replay had no forwarding and retained author
scripts. The fixed Date [amplifies timer work](BBC_TIMER_WAKEUPS.md).

Guarded tools/bbc_browser_instructions.py --capture-reference --repeat 1
recorded diagnostic Vox 25918198720 and Brave 14509526499–14515664885
instructions. The reference used the then-published build verified at
49ca34693, including the [since reverted timer experiment](BBC_TIMER_OPERATION.md).
Trials, driver and guard exited zero. Only its PNGs served as references.

The same driver used --repeat 7 --timeout 65 --control-vox-app Build/v/Vox.app
with --expected-vox and --expected-brave. A run_trial wrapper set
VOX_RETAIN_EMPTY_BACKGROUND_LOOKUPS=1 only on control. This keeps the
lookups for empty backgrounds. Both arms use the refactored color-context
code, so no credit is assigned to its shared changes. Both arms leased
one production parallel C build with 33 units, dirty a1a9594a9 verified
at fbc1c03ee. Vox used JavaScriptCore with observed timer dispatch.
Brave 158.1.100.62 used V8.

Fresh processes and empty private profiles and caches, 1024×768 at 2×,
two seconds to settle, OS filesystem and shader caches retained. Exclusive
coalition counters cover startup, window and target setup, owned services
and exited helpers through encoded document PNG availability. Vox stops
before file write. Brave brackets CDP delivery. External replay, content
audits, teardown, GPU execution and outside services are excluded.

## Separate diagnostics

Only discovery and validation enabled background, timer, layout and
instruction-stage logging during the comparison. Each candidate logged
at least 26000 empty backgrounds. Neither control logged skips.

| Calling-thread paint_projection | Passes | Total instructions | Median per pass |
| --- | ---: | ---: | ---: |
| Discovery control | 9 | 688203281 | 75417412 |
| Discovery candidate | 9 | 660759572 | 72470623 |
| Validation control | 6 | 462211082 | 76205124.5 |
| Validation candidate | 9 | 665150303 | 73528815 |

Median per-pass counts fell 3.91% and 3.51%. Discovery totals fell 3.99%.
Validation ran three more candidate passes and used more total instructions.
The stage projects committed layout into paint boxes and excludes raster.

## Unprofiled launch instructions

| Round | Control | Candidate | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 17728651318 | 17811626615 | 14481939725 | 14481939725 |
| 2 | 17933354394 | 17730484888 | 14142498243 | 14160788557 |
| 3 | 17813360052 | 17643757963 | 14057864804 | 14068567529 |
| 4 | 17977835764 | missing | 13946508556 | 13968314873 |
| 5 | 17797607648 | 17810210214 | 14126239453 | 14137376562 |
| 6 | 18040177705 | 17839242277 | 14210441798 | 14226640959 |
| 7 | 18365840958 | 17875417033 | 14269455175 | 14279626148 |

Round one Brave matched content but differed from its reference by
56005 pixels in a 472×266 region at (32, 882). Its trial exited 1 and
kernel exit was zero. Round four Vox failed ownership auditing before
capture. Worker 48328 was a child of preexisting Vox 30325, outside
root 48316's coalition. The driver rejected the run, trial exit 1,
cleanup status 15. No retries. All other trials and kernel exits were
zero. Driver and guard exited 1. The guard adopted 81 processes with no
adoption error and sampled 930643968 bytes peak RSS.

All 13 captured Vox PNGs matched the Vox reference. Completed content
audits found 86 headlines and body SHA-256
2a5c8d3a96c725f9834c5be1e61f7e83428694614f45cf2a51a75ae5a9d2389d.
Vox decoded three visible images and Brave two. The references differed
by 2424899 of 3145728 pixels.

Observed medians were 17933354394 control (seven), 17810918414.5
candidate (six) and 14142498243–14160788557 Brave (seven including
the mismatch). The candidate improved in rounds two, three, six and
seven and regressed in one and five. Highest observed candidate divided
by lowest Brave was 1.28171. Even the available counts fail the 10%
gate. The incomplete cohort and load of 112.10–141.89 at trial starts
on 18 CPUs during 20:53:54–20:57:12 MSK preclude attributing the median
difference to the shortcut.

## Other checks

Guarded tools/bbc_three_browser_instructions.py --pilot-only measured
Vox 17603778216, Brave 14186155931–14206218517 and Firefox 162.0
47170726173–47181201074. Vox and Brave reproduced the reference PNGs.
Firefox established its own reference. One pilot provides no Firefox median.
Pilot trials, driver and guard exited zero.

A six-second live proxy check with the candidate reached complete with
86 headlines, JavaScriptCore timer dispatch and at least 66000 empty
backgrounds in 23 projection passes. The NGAS bootstrap failed CORS and
timed out. Browser and guard exited zero. The initial live check used
another build and 22 passes. Neither supplies matched timing evidence.

V 0.5.3 4f0af06 compiled layout/no_image_allocation_test.v and
layout/paint_color_context_demand_test.v with -memory-limit 10G -cc clang
-enable-globals -d vox_ui2 -w -skip-running -o CHECK, repository and
Build/v/modules on the module path. A first test compile exited 1 due
to a test calling color() on ComputedProperties. After correction both
suites passed under default GC and the paint color suite also passed
with -prealloc -gc none. Each ran with the shortcut on and off under
3 GiB runtime guards. Final compilers, tests and guards exited zero.
The default paint color test build overlapped early measurement rounds.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh passed
seven of eleven cases. Differences against upstream were inline-node 6106,
ordered-list 2345, text-decorations 9976 and canvas-text 2033 pixels.
Rerunning those four with VOX_RETAIN_EMPTY_BACKGROUND_LOOKUPS=1 produced
byte-identical PNGs. Both scripts and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Replay HTML | f38aefbf844b5991b1bc118d2aeff88cf9b82b1403ec35f412f2c99080b65503 |
| Vox refs | de58ed0b92c9e862f4e66283b1fd4aa5a6fae80677bbad3891d392a484743bcb |
| Vox paired | 8076a150b59e0716319a7b5ac1e8009756fe2de3985ea6b31eb7596529efb59a |
| Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| fixed/manifest.json | c150f8499814f655d7f7755a42b8855938a09d607aaa724052acb4aa0ca9f823 |
| paired/inputs.json | 65475af21f3e000f79653a3a05187cdf45809fb84610706e3685e1a79707baa5 |
| paired/runtime-libraries.json | 851a172bbd19eac3be704f29ef431eed8433979f261e8aab67930b0961e0e019 |
| refs/pair-1-vox/document.png | 9349555ebce52027b77b8a0fd8ca8c8b2f82a0a9548155ed31854a143aadc45e |
| refs/pair-1-brave/document.png | a441dbc907aef681d72aab0f97bba3e8a6fe0a30081b4f286b20cdc396a2fc05 |
| tri/firefox-0/document.png | d087f66e168b67ee1f02f5047b51d04d32cd91698c4e89f9548f08a8d24ebc0d |
