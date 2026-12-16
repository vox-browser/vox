# BBC CSS reset investigation, 14 December 2026

Commit b98316f00 queues one large tag-only reset deletion until style
invalidation runs. A matching insertion can cancel that deletion if the
sheet, index, predecessor, selectors and ordered declaration values agree.
Other dirty elements stay dirty. An intermediate style read drains the
queue. This change has no measured browser instruction credit yet.

## Evidence before the change

A live launch of https://www.bbc.com/ through the HTTP proxy at
127.0.0.1 port 52610 showed two style passes recomputing 2345 and 2068
elements. The fixed-clock replay reproduced both counts. Tracing the
first dirty transition of a header located the second pass in the tag
list invalidation from CSSStyleSheet.deleteRule. A separate instrumented
page logged nine successive deletions at index 196 and reinsertion of
the reset. The first large rule covers 82 tags.

The private cache and six-worker prefetch provided 580 responses for
page_archive.py and bbc_replay_clock.py. An optional malformed font URL
returned 404. Replay used the original HTTPS origins and local
non-forwarding SOCKS proxy, fresh processes and private profiles and
caches, retained OS caches, 1024×768 at 2×, author scripts and two seconds
of settlement. JavaScriptCore initialized and executed author code.
The BBC bootstrap request failed CORS.

The guarded driver used bbc_browser_instructions.prepare_capture and
bbc_three_browser_instructions.measure with --capture-reference and
--timeout 60. Each run verified input hashes around launch and shared a
private PID registry with the guard. The macOS exclusive coalition counts
include startup, native setup, owned services and exited helpers through
PNG encoding before file write. The proxy, external GPU work, subsequent
audit and teardown are excluded.

| Pre-change run | Instructions | Content | Pixel difference |
| --- | ---: | --- | ---: |
| Pilot | 25329971373 | 87 headlines, 121 images | reference |
| Style trace | 25217328187 | 87 headlines, 121 images | 0 |
| Injected CSSOM trace | 25377808016 | 87 headlines, 121 images | 0 |

All three browser, driver and guard exits were zero with two processes
adopted per run and no adoption errors. The injected trace changed the
page and added one DOM element. These diagnostics do not form a cohort.

| Input | SHA-256 |
| --- | --- |
| Vox dirty 25fe43da1, -prod, 33 parallel C units | fd88e0017c5aac5023388c372a8adc29ae19af65da9ee0c215dff10d87da5996 |
| Fixed manifest before instrumentation | 9939cb23cd0236d38f3837aa2d3f5a22d9c27d76ca401ed3743dea51c08bea17 |
| Pilot PNG | 8f748ecb3d3fc6019720933aeb305cb87345dd70cdae0e746e5d3871a86a99f5 |

## Checks and remaining work

V 0.5.3 4f0af06 with -memory-limit 10G -enable-globals -d vox_ui2 and
staged modules passed css/deleted_style_rule_invalidation_test.v under
default GC and -gc none. A separate temporary default-GC test inserted
the captured 82-tag rule and a body rule, deleted both at index zero,
then restored the reset. VOX_STYLE_WORK_DIAGNOSTICS=1 reported
`VOX_TAG_RESET restored tags=82`. Each test and 3 GiB guard exited zero.

The shared production build was busy while one-minute load exceeded
250 on 18 CPUs. The published executable still predated this change
when the replay preflight timed out before launch. The isolated CSS test
cannot establish whether an intervening read on the full page consumes
the queue. Verify the diagnostic on live and replay loads, then compare
alternating same-build controls with VOX_RETAIN_STYLE_WORK=1 against
default, check the screenshot suite and rerun the seven-round
three-browser comparison. The [earlier SVG results](BBC_SVG_FLOW_INSTRUCTIONS.md)
remain separate, including their timeout.
