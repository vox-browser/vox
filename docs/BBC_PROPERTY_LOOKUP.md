# BBC CSS property lookup, 14 December 2026

Commit d123097f8 checks the canonical property index before scanning
legacy aliases. Custom property names retain their original case. The
compatibility generator now folds 37 linear checks into the existing
length and first-byte index. The 477 name and ID pairs matched the
previous table exactly. The browser comparison isolates lookup order.
Both arms include the index change.

The first live capture produced no sample file. A separate sample with
a 150 ms delay showed string comparisons in alias and canonical lookup,
including during redundant stylesheet checks. Nine Python tests passed
in tools/css_compat_metadata_test.py and tools/test_css_name_dispatch.py.
The staged V compiler built css/name_lookup_dispatch_test.v with
-memory-limit 10G -enable-globals -cc clang -skip-running. Both lookup
orders passed under 3 GiB guards before and after adding tracing.
All compiler, test and guard exits were zero.

## Protocol and pilot

A six-second live launch used HTTP proxy 127.0.0.1:52610. The private
cache and eight-worker prefetch supplied tools/page_archive.py and
tools/bbc_replay_clock.py. The archive sealed 587 responses including
a malformed Freight URL returning 404. Original scripts ran on original
origins via SOCKS/TLS replay without forwarding. Fixed Date
[increases timer activity](BBC_TIMER_WAKEUPS.md).

Exclusive coalition instructions cover fresh launch, native window
setup, exited tasks and owned services through encoded document PNG.
Vox ends before file write. Brave brackets CDP delivery and Firefox
brackets WebDriver delivery. Outside services, GPU execution, replay,
audits and teardown are excluded. Each run used a private profile and
cache, retained OS caches, 1024×768 document at 2× and two seconds to
settle. The browser drivers ran under 12 GiB guards with PID adoption.

tools/bbc_three_browser_instructions.py --pilot-only supplied the unchanged
per-engine PNG references. Vox counted 17021104487, Brave 158.1.100.62
counted 14698859212–14699351732 and Firefox 162.0 counted
47868242633–47875619397. All had 88 headlines and body text SHA-256
1ff612de3fc9115dab25af150fed1a0ea41fa3c55b591213cbf360377e07cf86.
Vox decoded three visible images, Brave and Firefox two. All browsers,
driver and guard exited 0. Firefox has only one trial.

## Matched comparison

tools/bbc_browser_instructions.py --repeat 7 --timeout 65 used the pilot
references and --control-vox-app Build/v/Vox.app under a publication
lease. A run_trial wrapper set VOX_CSS_ALIAS_FIRST=1 only on control
and VOX_TRACE_CSS_CANONICAL=1 only during discovery and validation.

The matched -prod build used 33 parallel C units at dirty d123097f8
with verified input hash
efba4d7451d6a961c512d9307f0d80d4531557c6008e80d7a8864e030c08a97e.
Both candidate diagnostics logged 24419 direct canonical matches.
The diagnostic pairs counted 17420296293 and 19407928396, then
17246688374 and 18947520313, control first in each listing. All four
exited 0 with exact pixels and content. Logging adds work and was off
during the following rounds.

| Round | Alias first | Canonical first | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 17439127720 | ownership failure | 14399830089 | 14419820015 |
| 2 | 17414347461 | 17394490630 | 14326143759 | 14334504608 |
| 3 | 17770196377 | 17799837393 | 14342703271 | 14344262220 |
| 4 | 17067875079 | 17074297517 | 14061644763 | 14066169613 |
| 5 | 17275471070 | 17534067442 | 14526074592 | 14529418418 |
| 6 | 17003681329 | 17164776265 | 13964288378 | 14054384423 |
| 7 | 17342802639 | 17247462372 | 14117881529 | 14118131154 |

**Invalid for acceptance.** Round 1 candidate exited the trial with
status 1 and cleanup status 15. The ownership scan flagged PID 66312,
a Vox code cache helper referencing a concurrent gh2324 profile outside
the measured coalition. It vanished during identity verification.
No retry. The other 20 browser launches exited 0 with exact per-engine
pixels, 88 headlines and matching body text. Vox and Brave references
differed at 2425661 of 3145728 pixels. Driver and guard exited 1.
Pilot and comparison guards adopted 20 and 82 PIDs without errors and
peaked at 2502983680 and 920338432 bytes respectively.

Odd rounds ran left to right and even rounds reversed. Load averaged
over one minute ranged from 169.20 to 212.35 on 18 CPUs during successful
launches from 23:45:48 to 23:50:10 MSK. Available medians were 17342802639
control (7), 17320976501 candidate (6), 14326143759–14334504608 Brave (7).
Four of six complete rounds regressed. Even the observed candidate maximum
17799837393 exceeds the Brave minimum 13964288378 by 27.47%.
No page-level gain or rendering-time improvement is established.

## Isolated canonical lookup, completed 15 December

A temporary V driver read all 24419 canonical names from the validation
log in order. It measured process instruction deltas for 20 passes over
PropertyNameAndID.from_name, accumulating each ID and name length.
The same -prod executable ran eight times under 3 GiB guards with
VOX_CSS_ALIAS_FIRST set to 1 or 0. All checksums were 84529460. The
compiler, runs and guards exited 0.

| First | Alias first | Canonical first |
| --- | ---: | ---: |
| Control | 576761503 | 179190276 |
| Candidate | 577961819 | 178902248 |
| Control | 577584564 | 178575406 |
| Candidate | 575554715 | 178680775 |

Median instructions fell 69.02% on these canonical hits. This diagnostic
excludes alias misses, custom properties and other browser work.

## Live and screenshot checks

Both six-second proxy checks completed with JavaScriptCore initialized,
timer dispatch, 88 headlines and 136 image elements. The candidate logged
24419 canonical hits. Browser and guard exits were 0.

Guarded compare_screenshots.sh with SCREENSHOT_REUSE_PRODUCTION=1
had seven exact matches. Canvas-text passed within tolerance (2033
different pixels). Inline-node (6106), ordered-list (2345) and
text-decorations (9976) failed. All four PNGs matched the alias-first
control byte for byte. Both commands and guards exited 1.

## SHA-256 identities

| Input | SHA-256 |
| --- | --- |
| Original HTML | 38338c9ec9ad668baf746677c67d3d8bd0ea561f4d7db25b563234707c6b2d7b |
| Pilot Vox | 2c38aff03ea8e5bef15feb7eedaefd8e41968bf84d969e3ee75ab17dba39b891 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | ca8e3a7ef51d64070c16097a1f25616468bd46e0d846449cf66d3affcc675363 |
| fixed/manifest.json | 864c5222366524cbb0dd7be78517f6c9c5c74a749119b0c4af863457b358ae23 |
| tri/inputs.json | de54e4366249787d7b8948857b3582e35b47503b5d76e249c067cb31bc5748cf |
| paired/inputs.json | f38d32e78f9c179d0baa117509b27a4e7b39895aa525e36d66100c82dce6ebc3 |
| paired/runtime-libraries.json | bc471427a7b3859fcc2f0a6c280f6ccc4f9c5514cf8fb4d1e389a150d511b2cd |
| tri/vox-0/document.png | 4a3c54e34c66909c6bad32e972cd3d34ee4f2910d14fef86a090c0b8d6efd95a |
| tri/brave-0/document.png | 4b55456d18c3d5a03e23e92437f01cdc08d9360b0981a8dd4c798fd11ad806d7 |
| tri/firefox-0/document.png | 1f0ec589c047856033a7c3d1a790a5acd1102ff1c6095e2215a485c94787f8ad |
| after/document.png | 301fde225395a9d013415e215b7232951411697165a36bfdce8353cf7326ea65 |
| names | d476c7d051ab7db2848e7caf01d08ee78265457cb84fb4cb3e4171b6e535f529 |
| micro | d1f18ad795b47432be1fd3beb6fbc450a5f52eb61e1e65307d6a645ab4dc1ad4 |
