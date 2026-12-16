# BBC DOM navigation and element state, 14 December 2026

The [attribute change](#attribute-lookup-and-document-url-copies) saved
2.93% in an isolated record construction test. The full launch median
moved only 0.04% and remained 29.84% above Brave’s lower median.
The earlier child prefetch experiment was reverted.

## Child prefetch

Commit 2c92bbce9 includes empty-child answers and sole Text node
records in the compact DOM's bounded sibling prefetch. Only connected
nodes in the binding's document qualify. Script creates the Text wrapper
on demand. Pending edits bypass the cache and a change to the tree
version invalidates unused records. Ordinary childNodes reads are unchanged.

## Method

A six-second capture through HTTP proxy 127.0.0.1:52610 and an eight-worker
prefetch populated the private cache for tools/page_archive.py and
tools/bbc_replay_clock.py. Replay served 581 responses including the
malformed Freight URL's 404 via original-origin SOCKS/TLS without forwarding.
Original author scripts ran with Date fixed to response time, which
[amplifies timer work](BBC_TIMER_WAKEUPS.md). The document was 1024×768 at 2×.
Each launch used an empty private profile and cache. Filesystem and
shader caches remained warm where available.

Guarded tools/bbc_browser_instructions.py --capture-reference --repeat 1
recorded Vox 21298188812 with query, layout and instruction diagnostics
and Brave 14655191664–14680609752. Both browsers, driver and guard exited
zero. The reference PNGs differ by 2436888 of 3145728 pixels across
engines. Each engine is checked against its own original reference.

The same driver ran --repeat 7 --timeout 65 with both references and
--control-vox-app Build/v/Vox.app. A run_trial wrapper added
VOX_RETAIN_SINGLE_LEVEL_NAVIGATION=1 only for control. Separate runtime
discovery and validation enabled query, timer and load diagnostics.
The unprofiled rounds used exclusive resource coalition counts from fresh
launch through encoded PNG availability, including startup, window and
target setup, readiness polling, two seconds of settlement, exited helpers
and owned services. Vox ends before file write. Brave brackets CDP delivery.
Replay, content audits, teardown, external services and GPU execution are
excluded. These counts measure the launch and capture workflow.

Both Vox arms used one leased production binary from dirty a7e355b29
with 33 parallel C units and -prod. The input manifest pins browser,
tool and resource hashes. Brave was 158.1.100.62.

| Input | SHA-256 |
| --- | --- |
| Homepage | 5fbbbfd87794cfea920374125c6d369bf90d8bc4e9ff6804685299ab89a04fc4 |
| Fixed manifest | e6c8827e025381a91211208073ec302f46b814826a6eda3d9b1b0293c386823c |
| Vox reference | 3f77b19d8b4afc8be9e25855264572f2f9212c67ae7ac5081c47720f07de5345 |
| Brave reference | 9126a9fc3eab1ade82794e6ded028f7ec99334bef22fcd3dcc70833a8ee5901e |
| Vox | acf3f30705e5b4daea1407da4ccd36e68cf09cfb04e232c55a0ba5d0afb23847 |
| Build inputs | 1dc347a01ab356bc1bddfc1b7585e0be908de0ba4580ae902e7af8ec1af46258 |
| Brave | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Benchmark inputs | 012f8bed43a0de4fac5a6d4499f895de3faee98a5c3d0aeaf75804076abb90f0 |
| Runtime libraries manifest | 9e14b69dd8bf7f8187a80baafda0e50f36e8cac815bedefa147e338a6ee29a46 |

## Alternating rounds

| Round | Control | Prefetch | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18723621869 | 18738866900 | 14665859979 | 14666366531 |
| 2 | 18470751364 | 19066212867 | 14193997083 | 14220346473 |
| 3 | 18320051667 | 18497729108 | 14444936263 | 14451426774 |
| 4 | 18698437276 | 18850069880 | 14192013629 | 14200066176 |
| 5 | 18872461199 | 18726927751 | 14445247652 | 14445247652 |
| 6 | 18754594502 | 18857859124 | 14307616264 | 14313658099 |
| 7 | 18771234916 | 18700437616 | 14376762486 | 14390912068 |

The median rose 0.08% from 18723621869 to 18738866900 instructions.
Only rounds five and seven improved. Brave's median was
14376762486–14390912068. Prefetch ran 30.34% above the lower median
and the conservative ratio was 1.34345. The change was reverted in
ca87e0a7a after verifying exact restoration against the parent of 2c92bbce9.

Both diagnostics cut queries from 4583 to 3826, including 2463 child
lists down to 1706. Summed native child query time went from 17923 to
20127 microseconds in discovery and 18497 to 20118 in validation.
The larger replies cost more native time despite fewer calls.

All content audits passed with 87 headlines and body SHA-256
7b83a1395a19d569df4e706b3e9a91f8040aea70f260f527332b63893ef56e54.
Vox decoded three visible images and Brave two. Both Vox arms always
matched the Vox PNG. Brave differed by 188, 36353 and 188 pixels in the
first three rounds. All kernel exits were zero. Only those Brave verdicts
failed. Driver and guard exited 1, with 81 processes adopted, no adoption
error and peak RSS 945209344 bytes. The 18-CPU host had one-minute
load 10.16–12.29 at trial starts during 18:59:16–19:01:20 MSK.

## Other checks on the experimental build

Guarded tools/bbc_three_browser_instructions.py --pilot-only recorded
Vox 18815870461, Brave 14265765922–14284716577 and Firefox
46287827475–46300987834 through WebDriver PNG delivery. All three
content checks passed, both existing references matched and browser
trials, driver and guard exited zero. Firefox decoded two visible
images and had no earlier reference. Its PNG SHA-256 was
5ef33b9c5dff38574c1524954b7bcc70d20e7735c39289b29abc72512d490ec8.

The live six-second proxy check reached complete and logged 1706
navigationChildren queries. Live and replay used JavaScriptCore and
logged native timer dispatch. NGAS dotcom-bootstrap.js failed CORS
live. The live browser and guard exited zero. Live timing was uncontrolled.

V 0.5.3 4f0af06 compiled compact/node_navigation_cache_test.v with
-memory-limit 10G -enable-globals -d vox_ui2 -w and the repository and
Build/v/modules on the module path. Default GC passed before the cache
initialization cleanup and -prealloc -gc none passed afterward. Both
compilers, focused tests and guards exited zero.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh matched
seven of eleven upstream smoke cases. Inline-node differed by 6106 pixels,
ordered-list by 2345, text-decorations by 9976 and canvas-text by 2033.
Those four actual PNGs were byte-identical with prefetch disabled. Both
comparisons and guards exited 1. The first SVG invocation stopped after
the image switch passed because the nested test path was incomplete.
Using full paths, all eleven SVG cases matched exactly, including both ID
collisions, gradient stop insertion, movement, offset and animation,
transform, href, hidden inheritance, removal and same-size image switching.
The corrected SVG comparison and guard exited zero.

## Attribute lookup and document URL copies

Commit fc83bf6b3 reuses the first qualified attribute by name already
indexed for the script facade. It also serializes the document URL only
for lazy image records, the only records that use it. The same seven-round
protocol and unchanged BBC archive and references were used again with
VOX_RETAIN_INITIAL_ATTRIBUTE_SCANS=1 for control. A separate production
build from dirty 023ac2387 included the change before commit. Both arms
used the same leased -prod parallel C executable with 33 units.

| Input | SHA-256 |
| --- | --- |
| Vox | a7c1068581b9a35ccb5b94dbc3be55e02f590d3cb050c7c7402a711912182414 |
| Build inputs | 17b93a22e0025c4daa0abf409dc72478bcaa6f71e690f66f06310ae4b40ff928 |
| Benchmark inputs | ac11032cf6de8afad85588fb2c2a892a9680cbc925b925a3de592af0e56254ac |
| Runtime libraries manifest | bbc586541d05eb8df3ef21087955dcfaf4826f9b805c5512342109cde1f09cbf |

Both diagnostics logged 2709 non-image records and 140 images per arm.
Only the candidate reused indexed attributes and avoided the 2709 URL
copies. Summed native child query times rose from 47454 to 55743 and
39372 to 52845 microseconds with per-record diagnostics enabled.

| Round | Control | Reuse | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18776388681 | 18910009136 | 14830737890 | 14855313406 |
| 2 | 18719296010 | 18810610643 | 14312612732 | 14346521045 |
| 3 | 18787574351 | 18610318889 | 14388124184 | 14402150866 |
| 4 | 18797570032 | 18768955341 | 14455286278 | 14485369527 |
| 5 | 18541141569 | 18636651804 | 14447576579 | 14478751518 |
| 6 | 18899763980 | 18734438771 | 14455250878 | 14480050572 |
| 7 | 18776093652 | 18777464660 | 14462027371 | 14471762661 |

The median decreased 0.04% from 18776388681 to 18768955341. Only
rounds three, four and six improved. The difference is within run
variation. Brave's median was 14455250878–14478751518. The candidate
used 29.84% more instructions than the lower median and the conservative
ratio was 1.32121. Neither experiment met the Brave target.

All body and headline audits matched the previous cohort. Visible
image counts remained three and two. All kernel exits were zero. Only
Brave round five failed with 188 differing pixels. Driver and guard
exited 1 with 81 processes adopted, no adoption error and peak sampled
RSS 946061312 bytes. The same host saw one-minute load 9.68–11.71 at
trial starts during 19:07:05–19:09:01 MSK.

The separate three-browser pilot recorded Vox 18776609834, Brave
14358230202–14369171010 and Firefox 162.0 45532918133–45534131941.
All three PNGs matched the first pilot byte for byte. Content checks
passed and all browser trials, driver and guard exited zero. Both pilots
used Firefox executable SHA-256
6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c.
Single Firefox samples per build are diagnostic only.

The six-second proxy check reached complete with 87 headlines and
logged reuse for 2708 non-image records and 140 images. Browser and
guard exited zero. JavaScriptCore executed with native timer dispatch.
The NGAS CORS error remained. No live speedup was established.

Focused compact/initial_serialization_test.v passed in both modes
with the same compiler and flags as above, including separate runs of
the control. The preallocation build preceded the diagnostic marker
and final boolean assertion spelling. Default GC included both.

The same guarded smoke comparisons reproduced the four differences
with identical counts and byte-identical actuals in both modes. Both
smoke comparisons and guards exited 1. All eleven SVG cases passed
with zero differing pixels and the command and guard exited zero.

### Isolated record construction

A temporary compact test compiled with the preallocation flags above
parsed the pinned homepage HTML into a native document. It selected
all elements in tree order, then constructed five sets of
initial_element_state records in separate scratch scopes, summing the
field counts. The first probe omitted the browser's retained model
preparation and crashed in HTMLImageElementModel.complete (exit 139).
The corrected probe called prepare_compact_element_serialization on
each element under the document owner before entering scratch storage.
Browser trials use that preparation already and did not crash.

Seven alternating pairs used /usr/bin/time -l instructions retired
under a 3 GiB guard. Each process included test startup, parsing,
setup, five passes over 2764 elements and teardown. Every process
counted 235655 fields. The corrected test, paired driver and guards
exited zero. Executable, source and HTML hashes were checked around
each run. Executable SHA-256 was
422d83499a3cbda40d84cb8c6114ea211c8a5da6f03054df5d719af37b2a911f.

| Round | Control | Reuse |
| --- | ---: | ---: |
| 1 | 1973747749 | 1899718054 |
| 2 | 1954975270 | 1899779646 |
| 3 | 1954239910 | 1892482214 |
| 4 | 1961890239 | 1897111966 |
| 5 | 1947477353 | 1881276477 |
| 6 | 1966810793 | 1913752842 |
| 7 | 1954271223 | 1897678806 |

The median fell 2.93% from 1954975270 to 1897678806 instructions.
All seven pairs improved. This supports keeping the change for record
construction. It does not establish a measurable live page speedup.
