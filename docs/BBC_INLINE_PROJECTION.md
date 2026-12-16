# BBC inline paint projection, 15 December 2026

The six-second live proxy trace recorded nine paint projections totaling
579 million main-thread instructions outside measured children. JavaScript
execution and bindings accounted for 5.16 billion and flow layout for
1.91 billion. These are instrumented observations.

Commit 1d61cbff7 skips text projection for containers with no line boxes.
A line with text still needs its fragments and geometry. When the whole
container has no inline pieces, neither the nested decoration pass nor the
hit region pass can emit anything. The control sets
`VOX_PROJECT_EMPTY_INLINE=1` to run both paths even for empty inputs.

## Focused checks

The first test inspected layout state after projection and found no lines
for the wrapped paragraph. The corrected test inspects the emitted boxes.
It checks empty, wrapped and nested decorated content including hit regions.
The staged V 0.5.3 compiler built layout/retained_inline_paint_test.v with
`-memory-limit 10G -enable-globals -cc clang -w -skip-running` and the
production module path, with default GC and with `-prealloc -gc none`.
Each binary ran with the switch set to 0 and 1 under a 3 GiB guard.
Final compiler, test and guard exits were zero.

A temporary preallocated layout test wrapped each of the 83 escaped pilot
headlines in a paragraph inside section, div, article and div. It used
180px paragraphs, 16px/20px sans-serif, Chromium font policy and a
1024×768 viewport. After layout it collected 418 styled nodes with used
values. Calling-thread counters covered ten passes of paint coordinate
sessions, position lookup and text line projection. Each process counted
2610 lines and 2610 fragments. In order, the counts were 25192607 control,
23050095 updated, 22502536 updated and 25254766 control. Median instructions
fell 9.7% in this isolated check. All exits were zero. Test source SHA-256
was 874c33c3c9cac77b9ea748d9239fcf35d960654f516a901ecce29fe7be4b0e65.

## Browser protocol

The live URL was https://www.bbc.com/ via HTTP proxy 127.0.0.1:52610.
The private resource cache and eight-worker prefetch supplied
`tools/page_archive.py capture` and `tools/bbc_replay_clock.py` with 536
responses including a malformed Freight font URL returning 404.
The replay kept author scripts, fixed Date and used original origins
over local SOCKS/TLS without forwarding. [Fixed Date increases repeated
timer work](BBC_TIMER_WAKEUPS.md). Each launch used a fresh process,
profile and cache with filesystem and shader caches retained, a 1024×768
document at 2× and two seconds to settle.

Exclusive coalition counters include startup, native window or target
setup, owned services and exited helpers through encoded document PNG.
Vox ends before file write. Brave brackets CDP delivery and Firefox
brackets WebDriver delivery. Individual exited identities are unavailable.
Audits, replay, teardown, GPU execution and outside services are excluded.

The guarded `tools/bbc_three_browser_instructions.py --pilot-only` run
recorded Vox 17020680922, Brave 158.1.100.62 13949515953–13978706578 and
Firefox 162.0 47857543679–47857919634. This was the only Firefox run.
All three passed content checks with 83 headlines and body text SHA-256
290a7b34a25789a670a6b7d69272d02428c930dc7769615aee65c91bb7bcba00.
Vox decoded three visible images and its peers two. Browser, driver and
guard exits were zero. The pilot supplied separate PNG references.

## Production comparison

The shared 33-unit `-prod -parallel-cc` build began at 74fe6fee2 and verified
at 1d61cbff7 with unchanged build inputs. A shared publication lease
pinned it for `tools/bbc_browser_instructions.py --repeat 7 --timeout 90`
with the same app as control and the pilot references. Only discovery
and validation enabled stage, timer and inline diagnostics. Discovery
confirmed an initialized JavaScriptCore context and current-global
dispatch. It skipped projection for 11347 empty containers and skipped
inline piece work on 5073 lines in seven passes. Validation recorded
16183 containers and 7260 lines in ten passes. Both control traces
recorded zero skips. Variable pass counts limit attribution.
Discovery and validation exited zero with 25454216447 and 25264449889
instructions on Vox and 24444346095 and 26029334843 on control.
Discovery logged 3297 HTML timer tasks on Vox compared with 535 during
the updated live capture. The largest measured discovery stage was
JavaScript execution and bindings at 5.46 billion main-thread instructions,
followed by flow layout at 2.05 billion. Those instrumented totals do
not enter the table.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 17464934029 | 17150569414 | 14000893829 | 14022783712 |
| 2 | 17141567356 | 16917005199 | 14293536560 | 14293536560 |
| 3 | 16848941346 | 16961263702 | 14440643947 | 14442069570 |
| 4 | 17081456248 | 16973345164 | 14151262524 | 14161134785 |
| 5 | 16773835385 | 16997052675 | 14204810937 | 14229264376 |
| 6 | 17130045667 | 17068004377 | 14117346465 | 14142126012 |
| 7 | 17424552431 | 16968083433 | 14127080919 | 14131927845 |
| Median | 17130045667 | 16973345164 | 14151262524 | 14161134785 |

All 21 measured browsers exited zero with exact content and per-engine
pixels. The two engines' references differed at 2416772 pixels. The
updated median was 0.91% below control with regressions in rounds 3 and
5. Worst updated over best control was 1.02246. This does not establish
a repeatable page-level gain. Vox used 19.94% more than Brave's median
lower bound. The conservative ratio was 1.22496. Both 0.90 gates failed,
so the driver and guard exited 1. This measures launch through capture
instructions, not isolated rendering time.

The 18-CPU host had one-minute load averages of 19.38–42.10 during the
rounds from 02:44:55 to 02:47:24 MSK. Each 12 GiB guard shared its PID
registry with its driver. Pilot and comparison adopted 20 and 79 PIDs,
respectively, without errors. Sampled peak RSS was 2487992320 and
923172864 bytes. The two live six-second checks used the pilot and
matched Vox executables respectively. Both reached complete readiness
with 83 headlines and browser and guard exits zero.

## Screenshot checks

Guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh` passed
seven exact cases and canvas-text within tolerance (2033 differing pixels).
The failures were inline-node (6106), ordered-list (2345) and
text-decorations (9976). Running these four nonexact cases with the
control switch produced byte-identical PNGs for all four. Both scripts
and guards exited 1. References and tolerances were unchanged.

## Pinned SHA-256 values

| Input | SHA-256 |
|---|---|
| Staged compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| Original HTML | fb5dfbb30a06da8a15b80a9e484879723a91a7778faab0cc9daf89454cca6c62 |
| Pilot Vox | 5595f3d36edeee767d56f60bc6705c126e2c16024ae0f589d14986e94a057bf0 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | affebbd2b0de79df1f5fa2cb861ebb94e14ad1db4c63fe1ad06ce11be2fe631a |
| fixed/manifest.json | ec6f05eaab12010bda84b91a40d5a94ff17ae78fbbd4707c33632938002aab26 |
| tri/inputs.json | 17dac77c960885b04263c03f056abf3bf9c227bc5a6a699e8fc26a813dfb45dc |
| paired/inputs.json | 03a3b084e45e2243ed07bd282f73c38fc7f21e611db955e1cef4e6bebf356c32 |
| paired/runtime-libraries.json | 36016d0652df09225721011207129edb395da406361fdcfb286c97abd1271888 |
| tri/vox-0/document.png | 048d834473f8397acb778e7545385415ffe5b7582692a9971c7d4b68d14c45f5 |
| tri/brave-0/document.png | 89b66f9a90aa03c7832ce3b4a069e220e6a47fa6d084a2ee93c238dc07986cad |
| tri/firefox-0/document.png | 03b0658573fd5ae53e00916c5bfc0bf73de0b95b43388a36088745c02dcfcbc0 |
| after/document.png | 3d0104e5c15658aadd430e9d6b04ab700a06118017fa8e76c911e0e6c7554fc7 |
