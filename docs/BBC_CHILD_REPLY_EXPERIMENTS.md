# BBC child navigation replies, 14 December 2026

The first version in 051b0a3ce wrote the first childNodes reply for ordinary numbered
elements directly into a string builder. It preserved the existing
attribute encoders, key order, escaping and materialization tracking.
Previously returned elements, images, form controls, custom built-ins,
video and non-element nodes kept the generic state writer. The control
sets VOX_RETAIN_CHILD_REPLY_GRAPHS=1 on the same binary.

Both experiments were reverted in b48b7f58b. Neither demonstrated
a reduction in total launch instructions.

## Workload

The live HTTP proxy at 127.0.0.1:52610 supplied the BBC home page and
resources. An initial live trace showed repeated single-image layout
passes. Only two passes on the instrumented replay began with an image
update. JavaScript execution and bindings accounted for about 5225
million main-thread instructions excluding nested stages. That category
includes all script execution and does not isolate child navigation.

The private native cache and eight-worker prefetch supplied 581 responses
to tools/page_archive.py and tools/bbc_replay_clock.py. The malformed
optional Freight font URL returned 404. The replay kept the original
author scripts, fixed Date to the document response time and served
original origins over local SOCKS/TLS without forwarding.

The guarded tools/bbc_browser_instructions.py --capture-reference
--repeat 1 pilot enabled process and thread stage tracing and layout
diagnostics in Vox. It recorded 28624401895 instructions for Vox and
14782477246–14801896497 for Brave. Both browsers, driver and guard
exited zero. These diagnostic counts are excluded from the comparison.

| Input | SHA-256 |
| --- | --- |
| Original HTML | 81badb2a2a12ba5c20b25d44194ce8564df3d6f6282d0fcd4c7b4cc80af8d502 |
| Fixed manifest | e4e8e945b4dbd139d31aac4a6fdaa61e140c0d7b517bc846a2ff15030bf2be1f |
| Vox pilot | 114329e4857aad7cf14b70d7e2ef2df54ac67a12d302907dc4a8fd6dd82a8d10 |
| Vox reference | d3697ef6951ac3523743622f0174d08f48e985290ac5f02c44fc652f97245a6f |
| Brave reference | b54593179dea837320b113ae5c8643428079398a1d71aa28b1cb1275a30b1c27 |

Brave 158.1.100.62 executable
a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3.

## Protocol

The scope was fresh launch through encoded document PNG, including
startup and native target setup, Vox before file write and Brave
bracketed around CDP delivery. Exclusive coalition counters include
exited helpers and owned services. They exclude GPU execution, outside
services, replay, subsequent audits and teardown. Fresh profiles and
browser caches, retained OS caches, 1024×768 at 2× and two seconds of
settlement were common to both browsers.

The driver ran with --archive, --output, --timeout 65, --repeat 7,
--control-vox-app Build/v/Vox.app and --expected-vox and --expected-brave
pointing to the pilot PNGs. The 12 GiB guard used --adopt-pids-from
with the same registry as --memory-guard-registry. A Python wrapper
around run_trial set the control switch only on control launches and
VOX_CHILD_REPLY_DIAGNOSTICS=1 only in the separate runtime discovery
and verification launches. Odd rounds ran control, default, Brave.
Even rounds reversed that order.

## First attempt

The 33-unit parallel production build from dirty 051b0a3ce verified
at c0f860973 used executable
7384b233e3271f3823e5eede6528633203c1e1b69f494f12135756a41d456938,
build inputs 154fe04b36cce78e9772202d7c7781ef01a521f8e83cb2ed0921ef0ba25842b3,
runtime manifest 92360a7d6ca8c18af5200995536d22bad36878e192b4634b18ac80b016131090
and benchmark inputs 33bb7573bff1041f639507a327c116dd05bc02df649df51f233d7f2500194a6a.
Neither diagnostic default launch recorded a direct initial element
reply. A live proxy trace with VOX_COMPACT_QUERY_DIAGNOSTICS and
VOX_CHILD_REPLY_DIAGNOSTICS also found zero despite 2443 childNodes:64
calls. Browser and guard exited zero.

| Control | Default | Brave lower | Brave upper |
| ---: | ---: | ---: | ---: |
| 19199568670 | 19634085827 | 14291037183 | 14291143647 |
| 19024585131 | 19929458658 | 14225962635 | 14225962635 |
| 19241626334 | 19064175177 | 14367377581 | 14388797383 |
| 18769999019 | 18895240070 | 14309933679 | 14324910151 |
| 18780020134 | 19158543928 | 14301022897 | 14305222447 |
| 18695614547 | 18766459202 | 14151832201 | 14152756872 |
| 19169251244 | 18623035320 | 14307910948 | 14308055856 |
| 19024585131 | 19064175177 | 14301022897 | 14305222447 |

The final row gives medians. Vox regressed 0.21%, losing five rounds.
The highest Vox count was 1.408 times the lowest Brave lower bound.
All 21 browser exits were zero and content and per-engine pixels
matched throughout. Driver and guard exited 1 on the speed gate.
The guard adopted 79 processes with no errors and observed a peak
884948992 bytes. The 18-CPU host had one-minute load 100.52–138.47
at 17:35:05–17:38:20 MSK with a concurrent focused compilation.

## Children discovered after startup

Commit c7300cb91 shares the original element key registration and
retained allocation scope with the direct writer. It now covers elements
without preassigned keys and writes identity-only replies on repeat
visits. The control still uses the generic child array encoder.

The production executable was
b50d2a6c921e79cf1dd0c375484a840155e739bf4096dd64ad20e3796becdf5c,
33 parallel C units with -prod. The worker compiled and verified dirty
4640ed90e with build inputs
4b1cd424026df685ca3da6f333024978e8db4b3b3811170244b0294edb8a3820,
also recorded at c7300cb91. The driver held a shared canonical bundle
lease and verified pinned inputs after each launch.

A fresh six-second 2× live proxy diagnostic with the same switches
recorded 2252 direct initial replies with unnumbered keys. The browser
and guard exited zero. JavaScriptCore initialized and executed scripts.
The live document reached complete with 86 headlines and 119 images.
The live content had changed, so this confirms eligibility only.
The NGAS dotcom-bootstrap.js request failed CORS live and on replay.

The JavaScriptCore discovery and verification runs each recorded 2271
direct replies for elements with keys assigned after startup and zero
in control. Both versions' four diagnostics exited zero and matched
content and pixels. The second cohort used runtime manifest
ad61319cb41574228f0dbcfa7fb5700ffe8c1ba06faa80b59cd58f2f7c982679
and benchmark inputs
2bdd6b464ae49ce796714549f7688bdef40b11c04ff4fd7bcac7d111bd0f6cfc.

| Control | Default | Brave lower | Brave upper |
| ---: | ---: | ---: | ---: |
| 18773545384 | 18987987382 | 14703621721 | 14722584811 |
| 18694656901 | 19105858534 | 14456753301 | 14463363662 |
| 18881738454 | 18852746025 | 14258428025 | 14258594229 |
| 18615732861 | 18846967092 | 14279062768 | 14282107799 |
| 19107004003 | 18909938495 | 14368415810 | 14368691487 |
| 18959753643 | 18992690457 | 14531602579 | 14531788001 |
| 19211884152 | 18845878404 | 14426069371 | 14446254448 |
| 18881738454 | 18909938495 | 14426069371 | 14446254448 |

The last row again gives medians. The default used 28200041 more
instructions (0.15%) and regressed four times. The highest default
divided by the lowest Brave lower bound was 1.33997. The 18-CPU host
had one-minute load 12.08–35.48 at 17:44:29–17:46:52 MSK. Variation
exceeded the difference between medians in both experiments.

All kernel exits were zero. Brave round 1 differed from its original
reference at 36353 pixels, so its trial status was 1. All other trial
statuses were zero. The comparison failed both the pixel and speed
requirements. Driver and guard exited 1. The guard adopted 82 processes
without errors and observed 944930816 bytes peak RSS. All attempts
are included. No reference was replaced.

All content checks matched 87 headlines and body hash
e4b792a5d698428152a401fb2753e060fd69edf0e317d0d213a7732e79d5bb9b.
The Vox and Brave references differed at 2440916 of 3145728 pixels.
Vox had three decoded viewport images and Brave two. Vox reported
Arial unavailable for BBCReithSans-fallback. Neither cohort establishes
a live timing gain, visual parity or a win over Brave.

## Focused checks

V 0.5.3 4f0af06 compiled compact/element_serialization_test.v with
-memory-limit 10G -enable-globals -d vox_ui2 -w, the repository and
Build/v/modules on the module path, and -skip-running -o CHECK.
The first version passed five tests with default GC in both modes and
with -prealloc -gc none in default mode. An intermediate experiment
expanding to other collection queries compiled but its runtime guard
refused a reused report path. That experiment was discarded.
The final version passed all six tests with -prealloc -gc none in both
modes under separate 3 GiB guards. These include byte comparisons for
mixed child lists, partial reads, repeated access and unseeded elements.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh passed
all eleven SVG reftests with zero differing pixels. Cases covered
svg-image-source-switch-same-size, both paint server ID collisions,
gradient stop movement, offset, animation and insertion, gradient
transform and href changes, hidden inherited style and removal from defs.
The comparison and guard exited zero.

After reverting, git diff --exit-code against the parent of 051b0a3ce
confirmed that all three files were restored exactly. The focused checks
above describe the experimental revisions.
