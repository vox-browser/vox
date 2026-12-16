# BBC SVG style calculation, 14 December 2026

Commit 002cc1faa skips the preliminary writing-mode and direction cascade
when SVG declarations do not require logical mapping. The final cascade
still computes both properties. SVG presentation attributes contribute
physical properties. Logical longhands, possible logical shorthands and
position-try overrides keep the preliminary cascade.

The first eight alternating pairs had five wins and three regressions.
Median instructions rose 0.17% from 24151879715.5 to 24193656841.
This was inconclusive, so the second eight pairs started in reverse order.
Both groups are retained below.

## Diagnostics

The pre-change live trace recorded 7582 logical mapping calls.
In separate instrumented replays the candidate skipped 643 preliminary
cascades. The candidate logged 897 style_cascade calls and the control
1540. Logical mapping totaled 529032592 main-thread instructions over
7508 calls versus 589061537 over 7484 calls. The candidate used
43291377194 launch instructions versus 38651614499 for the control.
VOX_SVG_FLOW_DIAGNOSTICS, VOX_DIAGNOSTIC_LOAD_STAGES and
VOX_DIAGNOSTIC_THREAD_LOAD_STAGES were enabled only in diagnostics.
Logging changes the workload and these runs are excluded from the medians.

## Workload

A live HTTP proxy capture, raw cache and six-worker prefetch provided 580
responses for page_archive.py and bbc_replay_clock.py. A malformed
optional font URL returned 404. The fixed-clock archive was served over
the original HTTPS origins through a non-forwarding local SOCKS proxy.
All replay launches used fresh processes, private profiles and caches,
retained OS caches, author scripting, a 1024×768 viewport at 2× and two
seconds of settlement. JavaScriptCore initialized and executed scripts.
The BBC bootstrap CORS error persisted.

The paired driver used bbc_browser_instructions.prepare_capture and
bbc_three_browser_instructions.measure with --capture-reference and
--timeout 60. Control set VOX_RETAIN_SVG_FLOW_CASCADE=1 in the same
production executable. Each driver shared the memory guard's
--adopt-pids-from registry via --memory-guard-registry and verified
input hashes around every launch. Exclusive macOS coalition counters
include startup, native setup, owned services and exited helpers through
document PNG encoding. Vox ends before file write. The replay proxy, GPU
work outside the coalition, subsequent audit and teardown are excluded.
These replay counts do not measure live rendering time.

Both production receipts reported dirty checkouts with V -prod and 33
parallel C units. The measured candidate build started at 0bb8ac1bd
and verified at 002cc1faa with unchanged build input hashes. The original
pilot used 24171296487 instructions.

| Input | SHA-256 |
| --- | --- |
| Fixed manifest | e90bccd15084bd34dba824860be1fd5eabd4bd41f01ccad31f5b40bbfd56ab92 |
| Vox 20fcf7b3b | c48ade9d89026849c5d2d91cfd87952363b814eb72d9f997de4170f9f1be876b |
| Original PNG | 05d5b0ff1b797463024798ccecb90d047be2726b00a63494e5ab2a197fc11dec |
| Vox 002cc1faa | 509fd7faeb4d47c4e7cef31bee65106f635586dfc6bcacb566466496a8bc3396 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Brave pilot | 8b524ca5e974794c18f2bf5e21eb507517c75b0614eeecb25560b586b3fd082e |
| Firefox pilot | 56eeb02acfae538c0a5f818a019937de9d36e89ac1c05f06538e8acfd19deef9 |
| Pinned .dylib entries, Python json.dumps with sort_keys=True | dc39ff34467d03ddc297917e42696e7ccff3d71a8ed82389a3859fc9ddb39b7f |

## Matched results

The second group had seven wins and one regression. Its median fell from
24116153581.5 to 24106901643 (0.038%). Across 16 pairs, median paired
savings were 42436193.5 instructions, or 0.174% by paired percentage.
Pooling by arm instead gave 24116153581.5 control and 24147259888
candidate, up 0.129%. **No whole-page speedup is established.**

All 34 captures including diagnostics matched the pre-change PNG
exactly and passed the 88-headline audit. All browsers, drivers and
guards exited zero. On 18 CPUs at 13:16–13:18 MSK the first group
sampled one-minute load 11.25–13.10. The guard adopted 36 processes
and sampled 807239680 bytes peak RSS. At 13:18–13:19 the second group
sampled 11.08–15.50 with 32 adopted processes and 754401280 bytes peak
RSS. Neither guard reported an adoption error.

| Pair | First | Control | Candidate | Control attachments | Candidate attachments |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Control | 24072955945 | 24047199226 | 12 | 11 |
| 2 | Candidate | 25566795859 | 24224571850 | 13 | 12 |
| 3 | Control | 24222396036 | 24706209560 | 12 | 14 |
| 4 | Candidate | 24768548404 | 24212810405 | 12 | 13 |
| 5 | Control | 24081363395 | 24424089947 | 12 | 11 |
| 6 | Candidate | 23801822145 | 24042123218 | 11 | 12 |
| 7 | Control | 24462488801 | 24174503277 | 14 | 12 |
| 8 | Candidate | 24077417678 | 24053018541 | 12 | 12 |
| 9 | Candidate | 24305927697 | 24139153584 | 13 | 12 |
| 10 | Control | 24720456246 | 24681504785 | 12 | 14 |
| 11 | Candidate | 25018470563 | 24155366192 | 13 | 12 |
| 12 | Control | 24069747624 | 24031889773 | 12 | 12 |
| 13 | Candidate | 24103351436 | 24007834762 | 12 | 11 |
| 14 | Control | 24120570628 | 24074649702 | 12 | 12 |
| 15 | Candidate | 24111736535 | 23845916140 | 12 | 11 |
| 16 | Control | 23860142097 | 24506827571 | 11 | 12 |

## Three browsers, failed validation

Vox round 5 exceeded the 60-second watchdog after first paint and two
frame completions. It produced no PNG or final counter. The last log line
warned that the heap grew by 77344 KiB while GC was disabled. Coalition
instructions rose only from 5123027064 at 1.64 seconds after the first
sample to 5126324209 at 59.85 seconds. These incomplete readings are
excluded from capture statistics. The cause is unknown. The trial exit
was 1 and the cleanup kernel status was 15. No attempt was retried.

The other 23 launches exited zero and passed the 88-headline audit with
identical body text. All 20 measured PNGs matched their engine's pilot.
Vox matched its original pilot and showed three decoded viewport images
versus two in Brave and Firefox. Cross-browser pixel equality is unverified.

The diagnostic median of the six completed Vox rounds was 24174531176.5.
Seven-round medians were 14317813953–14330295719 for Brave and
46710340382–46716512145 for Firefox. Highest completed Vox divided by
lowest Brave was 1.759. The [previous validated comparison](BBC_FONT_SUBTREE_INSTRUCTIONS.md)
used a different fixture and executable.

The tools/bbc_three_browser_instructions.py run used --archive, --output
and --memory-guard-registry. Odd rounds ran Vox, Brave, Firefox and even
rounds reversed the order. Brave and Firefox intervals bracket CDP and
WebDriver delivery. All input hash checks passed. The guard adopted
157 processes without error and sampled 2527625216 bytes peak RSS. Driver
and guard exited 1. On 18 CPUs at 13:19–13:23 MSK sampled one-minute
loads included 13.46, 14.96, 17.69 and 23.92. A concurrent shared
production build overlapped the cohort.

| Round | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
| --- | ---: | ---: | ---: | ---: | ---: |
| Pilot | 24071997838 | 14616035874 | 14629394453 | 47955993231 | 47959286245 |
| 1 | 24035084931 | 14302928988 | 14332826663 | 45464491551 | 45489191341 |
| 2 | 25060857999 | 14437512896 | 14445308594 | 47551530679 | 47582778315 |
| 3 | 24066890567 | 14244179696 | 14245633639 | 47661947786 | 47687643050 |
| 4 | 24266108158 | 14388389472 | 14422317890 | 47341804305 | 47392400028 |
| 5 | timeout | 14305077208 | 14318263770 | 46022936735 | 46034908978 |
| 6 | 24401238047 | 14317813953 | 14330295719 | 45328147620 | 45339514029 |
| 7 | 24082954195 | 14323963248 | 14328485938 | 46710340382 | 46716512145 |

## Correctness and live coverage

V 0.5.3 4f0af06 with -memory-limit 10G -enable-globals -d vox_ui2 and
staged modules passed css/logical_context_deferred_test.v under default
GC and -gc none. The default-GC css/svg_hint_applicability_test.v and
css/svg_presentation_hint_reuse_test.v also passed. Each used the 3 GiB
guard and exited zero.

The shared executable changed after benchmarking during the initial
nine SVG checks. All passed, but that run was discarded for mixed build
identity. The repeat passed all nine pixel-exactly on the dirty production
receipt at 25fe43da1, executable SHA-256
fd88e0017c5aac5023388c372a8adc29ae19af65da9ee0c215dff10d87da5996.
The same executable ran SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh
both ways. Both runs exited 1. All 11 actual PNGs were byte-identical
between paths. Both failed the same upstream references as before.
Inline-node differed by 6106 pixels, ordered-list by 2345 and
text-decorations by 9976. No tolerances changed.

The first live check on this build exited zero but captured a proxy
CONNECT timeout page. After the proxy returned HTTP 200, a fresh launch
with the same hash and a private profile exited zero with a complete
BBC document, 87 headlines, 121 images and 643 SVG shortcuts. This
separate six-second diagnostic establishes eligibility only.
