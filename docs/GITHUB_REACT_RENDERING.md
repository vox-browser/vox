# GitHub complete React render, November 12, 2026

**Brave parity remains open.** The script-free GitHub result in
[the earlier comparison](GITHUB_BRAVE_INSTRUCTIONS.md) does not establish the
time to display React's commit messages and dates.

`613351905` avoids unconditional style recomputation for unrelated `data-*`
and ARIA changes. Selector invalidation, including descendant, sibling and
`:has()` dependencies, remains active. Elements using `attr()` still recompute.
Identical metadata assignments retain styles while preserving mutation records
and custom-element reaction scheduling. Other attributes retain the existing
presentational-hint handling. `VOX_DISABLE_METADATA_ATTRIBUTE_STYLE_REUSE=1`
restores the previous behavior for a comparison in the same binary.

Five focused cases pass in the current compiler's C backend with default GC
and `-gc none`, and with the rollback switch enabled. They cover style retention,
positive and negated attribute changes, shadow-host and sibling selectors,
typed `attr()` values, and unchanged writes with observable mutation records.
Builds retain `-memory-limit 10G` and the 12 GiB process-tree guard; separate
executions use the 3 GiB runtime guard. Earlier compiler/bootstrap and fixture
errors are retained in the local evidence. No page instruction savings have
been established, so no broad-suite optimization checkpoint is credited.

`dec6c10e6` adds [the full-render comparison tool](../tools/github_hydrated_render.py).
It requires every retained row ID to contain its commit link before settling,
then compares every row's complete text, the latest commit, README and commit
links with a retained native audit. Merely seeing filenames or the hydrated
Sponsor button cannot pass. Both browsers execute scripts against the same
original-origin offline replay. Brave runs windowed on the display away from
the pointer. The tool requires exact original per-engine PNGs, pins executable,
non-system runtime and resource identities, preserves failed validations, and
requires seven alternating pairs to accept the requested parity target.
Its four focused tests and all 40 existing instruction-driver tests pass.
Python with Pillow is required for exact decoded-pixel validation.

The frozen workload retains the November 8 archived responses and the shared
Date-only prefix; performance clocks and timers continue normally. Fresh private
profiles and HTTP caches are used, with OS filesystem/shader caches retained.
The viewport is 1024×768 at 1×. The recorded exploratory runs use a one-second
settle after content readiness. Vox's endpoint includes document PNG encoding,
audit and process teardown. Brave's endpoint is CDP PNG delivery, before its
audit and teardown. Their process-tree instruction totals are observed lower
bounds and exclude GPU/WindowServer work.

The last **diagnostic pair**, on baseline executable
`ec750b1d98c4e5c65bd042cf35a0309affc61a4ff9b3f668f611bff0e6dc24bb`,
records 3,513.404375 ms / 36,411,030,575 instructions for Vox and
2,065.423999999439 ms / 19,502,962,523 instructions for Brave. All 33 rows,
their React commit text, latest commit, README and commit links match exactly,
with no reported script/native errors and stable pinned runtime identities.
**Both PNG checks fail against the unchanged exploratory references.**
The native mismatch includes file-table glyph positioning and the Sponsor
heart. The earlier Brave reference was headless; the comparison uses windowed
Brave. No reference or tolerance was adjusted to turn these failures into a
pass. This single pair is not an acceptance cohort or an optimization result.

A separate fresh live baseline navigation completes with all 34 current file
rows, latest commit and README and no reported JavaScript errors. It is a
functional check, not a matched live performance measurement.

The metadata optimization is absent from that baseline executable. Its managed
post-commit rebuild was requested, but successive shared build attempts failed
source/compiler manifest verification, including `20261112-193326-cd201345`
and `20261112-193522-a74067eb`. The last completed bundle was reused; no duplicate
production build or app copy was made. Native performance validation of the
optimization remains pending a verified completed build. A fresh stable baseline
at the final-render boundary and a complete matched cohort are still required.

Raw commands, audits, PNGs, counters, host loads, identities, failures and actual
guard exits are retained locally in
`~/Library/Caches/Vox/benchmarks/github-react-rendering-20261112/evidence.tar.gz`.
The local structured record is
`docs/performance/github-react-rendering-20261112.json`. Neither is committed.
The original replay bodies remain in the separately pinned
`github-site-optimizations-20261108/evidence.tar.gz` cache archive.

Run a new cohort under the memory guard with retained inputs:

```sh
sh tools/run_v_tool.sh run_memory_bounded \
  --lock Build/github-react-UNIQUE.lock --report Build/github-react-UNIQUE.json -- \
  python3 tools/github_hydrated_render.py \
    --archive PATH_TO_ORIGINAL_SCRIPTED_REPLAY \
    --reference-audit PATH_TO_COMPLETE_NATIVE_AUDIT \
    --expected-vox PATH_TO_ORIGINAL_VOX_PNG \
    --expected-brave PATH_TO_ORIGINAL_WINDOWED_BRAVE_PNG \
    --output Build/github-react-UNIQUE --repeat 7 --settle-seconds 1
```

## November 13 continuation

The metadata change is present in completed executable
`081a75f66fbda26d5df97732bce84bfdb4664ea73257ee19ec3f9f381b474829`.
A retained diagnostic pair records **3,563.503333 ms / 36,773,272,120
instructions for Vox**, versus **2,252.528 ms / 20,793,591,610 for Brave**.
The full React text audit passes; both unchanged PNG checks fail. This is
one exploratory pair, with the endpoint differences documented above, and
does not establish parity or a metadata optimization gain.

Eight subsequent native controls use completed executable
`86516f7f2eb9c44f78173c2a4f7acd12834c9d31bb24aa1a7954ec0dca640234`.
Every complete text audit passes. Host load varies from 36 to 53, elapsed
times range from 6.0 to 8.75 seconds, and the file-table origin alternates
between x=32 and x=33. Neither metadata reuse nor a shorter load-render gap
earns performance credit. Disabling throttling increases observed work from
37–39 billion to 60–61 billion instructions without a latency benefit;
the throttle policy remains unchanged. A separate small table fixture stays
at x=33 through 32 text/attribute relayouts and block/flex switches, so no
speculative table correction was applied.

Separate diagnostics identify 18,419 `matches()` calls and 18,595 descendant
queries for React partial selectors. `d496fdafa` returns native selector
match booleans without JSON serialization. Pending facade mutations still
use the original transport, native custom-element reactions settle before
the read, and foreign owners retain their existing route. Selector argument
copies live in scratch storage; parsed selector sources use document storage.
Three focused cases pass with default GC and no GC, including the rollback
route, primitive argument branding, syntax errors, Unicode, adoption, queued
reactions, scratch callers and separate runtime owners.

`2a4d3edfa` returns `null` directly for absent `querySelector()` results.
Positive results keep the original element-state synchronization. It retains
selector validation, scope, fragment and foreign-document behavior and the
same mutation/reaction ordering. Its two focused cases pass in default GC
and no GC, with diagnostic path confirmation and rollback executions under
the 3 GiB guard. Compiles peak at 6.61 GB under the 12 GiB guard. An earlier
attempt rejected a changing UI2 adapter; that failure is retained. The
comparison tool's `--matches-control`
and `--first-control` switches retain the original transports independently;
the browser switches are `VOX_RETAIN_COMPACT_MATCHES_QUERY=1` and
`VOX_RETAIN_COMPACT_FIRST_QUERY=1`.

Production validation remains pending. The old coordinator used a compiler
whose runtime did not match; its idle process was retired after confirming
it had no compiler/guard child, and the supported upgrade worker uses the
matching compiler. Build `20261113-002650-16f47fd6` parsed the exact selector
and metadata sources but rejected a concurrently changed
`tools/ui2/gg_document_image.v` during frozen-input verification. The prior
bundle was preserved. Its successor, `20261113-003619-9c655d8b`, parsed both
committed selector slices and reached sealed single-unit C compilation.
A four-minute guarded wait for a published matching bundle exited 2 without
launching a page check. No unverified executable supplies optimization credit,
and no cumulative instruction saving or broad-check checkpoint is claimed.
The next gates are a diagnostic confirming both native paths on the full
GitHub replay, matched unprofiled controls with unchanged pixels, the bridge's
required SVG mutation captures, and seven complete alternating Vox/Brave pairs.

Continuation logs, counters, audits, PNGs, source-digest proofs, failed attempts
and actual guard exits are retained locally in
`~/Library/Caches/Vox/benchmarks/github-react-rendering-20261113/evidence.tar.gz`.
Its manifest is `docs/performance/github-react-rendering-20261113.json` (ignored).
The archive contains measurement evidence; browser bundles, generated compiler
outputs and the Python environment are excluded. The shared production build
is left running and no duplicate manual build was requested.

## Production selector regression and cache correction

Completed production executable
`5fb3eb909ae426b7cfcb1b0e8a67ab494177d13b0a0f693d5ae5d1e737561576`
contains both selector transports. A full-render diagnostic exposed a
production-only regression in the absent-query probe: React commit messages,
dates and the latest commit never appear, and native element-owner errors
follow. Disabling only the absent-query path restores the complete content;
the direct `matches()` path remains functional. The incomplete captures'
20–21 billion observed instructions earn no performance credit.

`3afd19a2d` fixes the ownership error. The probe called `node_for_key()`, which
also registers a key in the retained identity map. Its argument belongs to
the host's temporary string buffer, which is freed after the query under
`-prealloc`. The probe now reads registered owners without modifying that
map; unregistered owners retain the original transport. A new retained-key
test and the existing DOM integration test both fail before the fix under
`-prealloc`, then all three cases pass after it. Default GC, rollback and
protected freed-buffer checks also pass. Compilation retains the 12 GiB
guard and `-memory-limit 10G`; separate executions use the 3 GiB guard.

A fresh windowed test executable, compiled with the published build's frozen
compiler and patched preallocation runtime, passes the original full-text
audit for all 33 archived rows, latest commit, README and commit links. Both
native fast-path diagnostics execute, with no reported errors. A separate
fresh live navigation displays all 34 current rows with commit links and date
text, latest commit and README, also without native or script errors.
These are functional checks of a C-O0 test executable; their counters and
timings cannot establish production speed.

All nine focused SVG cases are pixel-exact: same-size image-source replacement,
gradient stop insertion, animation, offset and `moveBefore()`, gradient href
and transform changes, and both paint-server ID collisions. The capture
driver's attempt to compile its diff program selected FastC and failed; the
retained PNG pairs were then verified with the existing pinned
`Build/pixel-tools/pixel_diff` executable at zero tolerance and independently
with decoded-pixel comparison. No capture, reference or tolerance was changed.

Two full-browser `v -profile` builds fail on embedded-asset method/type
resolution. A minimal `$embed_file(...).to_string()` probe reproduces the
compiler failure with profiling enabled. No V profile was collected. A
separate native sample identifies the timed-out capture's repeated readiness
selector polling; it is diagnostic evidence, not optimization credit. An
earlier test executable built with the unmatched compiler crashes while
reallocating PNG data; that failed launch is retained too.

Two alternating native control pairs with the broken absent-query path
disabled retain complete React text. Observed work is 38.120/38.335 billion
instructions with both transports disabled, versus 36.639/35.229 billion
with native `matches()` enabled. One enabled capture has the known 1px table
shift; the host is contended. This is not a seven-pair acceptance cohort, and
neither a qualified instruction saving nor Brave parity is claimed.

`7aaff5e95` removes a production build blocker without weakening verification.
The font-runtime manifest includes the compiler and vlib paths, but its cache
key previously omitted both. Two compilers with identical font sources
therefore collided and rejected an intact cache as modified. The key now
includes those identities. An integration case reproduces the original
collision, then verifies separate reusable entries and continued rejection
of changed staged files. All five build-tool test files pass. The managed
production rebuild has restarted; a new production cohort remains required.

The cache correction lets `20261113-084549-677a637f` compile, seal and link
the production browser successfully (build guard exit 0, peak 8.69 GB).
Its mandatory headless startup then exits 139 in
`platform.enter_retained_allocations`, called by the HTML parser while
installing the smoke document. The smoke guard also records 139. Publication
is rejected and the prior bundle remains installed. Consequently the queued
seven-pair comparison cannot validate this source revision. The retained
startup failure must be resolved before production speed can be measured.

This continuation's raw captures, counters, compiler/profiler failures,
before/after regression checks, cache tests, startup stack and guard exits are
local in
`~/Library/Caches/Vox/benchmarks/github-react-rendering-20261113-r3/evidence.tar.gz`.
The ignored structured record is
`docs/performance/github-react-rendering-20261113-r3.json`.
No production instruction saving or broad-check optimization checkpoint is
credited. The installed `5fb3…` bundle still requires
`VOX_RETAIN_COMPACT_FIRST_QUERY=1` for complete GitHub hydration until a
corrected production bundle passes startup and is published.

## November 14 continuation

`78d478971` fixes the rejected production startup. Staging an already staged
compiler inserted closure-allocation hooks twice; the second leave restored
a null allocator. Staging now recognizes complete existing instrumentation
and rejects partial or duplicated hooks. The focused startup contract in
`5636f3c19` uses explicit checks that remain active with literal `-prod`.
The repaired runtime passes; its broken control fails.

Production receipt `20261113-103410-86416163` subsequently publishes executable
SHA-256 `07b5873dc78af20df3f730261db0fb44e79b6b7d061aa210bff1dcb4f9a0316c`
in single-unit C `-prod` mode. A fresh November 14 process passes the complete
33-row archived React text audit, including latest commit, README and commit
links, with no script/native errors. Both native selector transports execute.
The earlier absent-query rollback is no longer required. Browser and memory
guard exits are zero. The host load is 63–66 on 18 CPUs, and a production
compile runs concurrently; this check establishes functionality only.

An interrupted prior turn recorded seven full-content pairs on this build,
with all 14 original PNG comparisons failing and Vox slower than Brave. Its
first pair also overlapped a diagnostic. The original job directory is now
absent. A recovered summary preserves the previously recorded counts and
this limitation; it is not a replacement for raw receipts and supplies no
acceptance or optimization credit. References and tolerances remain unchanged.

The checkout is now `/Users/alex/code/vox`; historical receipts retain its
former `/Users/alex/code/vox2` location. `3d60705b4` fixes regeneration of staged
compiler links after a cache directory moves. The cache key includes the
absolute output root, so moved entries cannot reuse broken absolute symlinks.
The regression fails against the old implementation and all six build-tool
test files pass with the correction. The managed production hook requests
the normal coalesced rebuild.

The explicit embed-helper import in `f11a8b575` clears the V profiler's earlier
embedded-asset resolution failure. Both the test and regular entry points then
hit a separate compiler error: optional tuple returns of two fixed arrays in
`gg.canvas` produce invalid C initializers. The diagnostic executable repairs
only those two initializers to nested braces, with before/after hashes and the
exact compiler command retained. It is **not** a production validation build.
Its fresh capture passes the full archived text audit, both selector paths
execute, and browser and guard exit zero. The resulting 1.5 MB V profile is
retained. It records extensive repeated flow layout and style access, including
244,664 block-box layout calls and 138,235 uncached independent layouts.
These counts belong to the instrumented run; recursive inclusive times overlap
and profiling changes callback scheduling. They establish no production gain.

A separate native sample of the pinned production browser finds repeated
`CTFontCopyVariationAxes` calls while opening registered faces for missing glyphs.
Disassembly places the sampled return address at offset 268 in the registered
descriptor branch, before the collection/file fallbacks. This verifies that
the proposed cache applies to the workload. Axis enumeration also localizes
the names on every open. `6b4924d38` stores the immutable
color/variation flags beside the registry's retained descriptor after its first
successful open. Lookup and publication use the existing mutex. No additional
native font object is retained; ordinary file opens keep their prior behavior.
`VOX_DISABLE_REGISTERED_FACE_FLAGS_CACHE=1` restores the old work in the same
binary for a future comparison.

The native regression fails before the fix. With it, 17 opens query axes once
per registered face, versus 17 with the rollback enabled. Variable-font weights
and color emoji retain identical flags, advances, bounds and glyph pixels;
uncached file opens and failed opens retain their behavior. The new regression,
existing glyph raster references and retained-glyph tests pass in all three
test files with default GC and `-gc none`; the rollback regression passes too.
An initial test-driver error used an unavailable temporary-directory API; its
failed check is retained, followed by the corrected passing checks.

The installed `07b5…` bundle predates this font optimization. Its native sample
identifies the repeated work, and the focused checks validate the correction;
a completed production bundle and matched unprofiled page cohort are still
required to measure its benefit. No site instruction saving or broad-check
optimization checkpoint is credited, and Brave parity remains open.

This continuation's raw profiles, native samples, capture audits, PNGs, exact
commands, guards and failed checks are local in
`~/Library/Caches/Vox/benchmarks/github-react-rendering-20261114-r5/evidence.tar.gz`
(312 files; SHA-256
`7cca41feabf6bd7dd09154e9db347e328a18f85cac42b6d79ca5359881194007`).
The ignored structured record is
`docs/performance/github-react-rendering-20261114-r5.json`. Generated C units,
executables and the Python environment are excluded from the archive; the
diagnostic C repair's exact hunks, hashes and compiler command are retained.
All job guards have final exit receipts, and the job's scratch directory and
guard files are removed after verification of the archive.

## Production follow-up and checked selector matches

The completed single-unit C `-prod` executable
`6bf5db1e031eea8a68b6a4752ae3f45f603735510d16c6c7c5b43c27a0cde526`
contains the font-flag cache. Receipt `20261114-111608-a68550bc` seals the
expected `glyph_coretext.h` hash. Seven alternating normal/rollback pairs in
this same binary pass every complete-text audit. The observed instruction
medians are 31,911,369,766 normally and 36,066,520,908 with the cache disabled;
the corresponding time medians are 5,967.171 and 7,707.930 ms.
**These remain diagnostic observations, without qualified optimization credit.**
Six pairs have different pixels, and every capture differs from the original
native reference. Both settings produce both observed pixel states: directory
rows start at x=32 or x=33, with 25,387 differing pixels between those states.
The cause has not been isolated. Every attempt is retained, including the
initial controller directory-creation failure before any browser launched.

`60d87b57c` removes another repeated allocation from `Element.matches()`.
The CSS bridge validates and matches its document-owned parsed selector in
one callback. It avoids constructing the DOM's temporary opaque selector
vector and rewalking namespace metadata. Other bridges retain their existing
validation, namespace and matching callbacks. The existing matcher still reads
live element state with the element as its scope.
`VOX_DISABLE_CHECKED_SELECTOR_MATCHES=1` restores the old path.

The preallocation regression retains 49,152 bytes for 768 cached matches before
the change; afterward the same check retains less than 1 KiB. The five new
cases cover live relational/group selectors, `:scope`, syntax errors, foreign
bridge behavior, temporary argument retirement, and SVG/XML case. They pass
with default GC, production preallocation, and rollback. The seven-file
selector selection passes under preallocation; default-GC credit combines six
retained passing files with the corrected storage fixture. `25c94cefc` makes
that existing fixture independent of a helper in another test file, preserving
its assertions. Its original compile failure is retained.

A fresh C-O0 browser compiled from the canonical checkout passes mandatory
startup checks and the complete 33-row React audit without generated-C repairs.
All nine SVG mutation reftests remain pixel-exact in that executable, including
same-size image replacement and paint-server ID collisions. The full CPU
raster package passes all 38 test files in both default and no-GC modes, with
unchanged pinned inputs. The official LibJS AST driver matches all 100 cases.
These checks supply no production speed claim.

Production receipt `20261114-123523-3c4097b7` subsequently publishes executable
`243a18521e40b66394d8b6901294bf718bd8381e2eaf76aade81524ff9b0cb17`.
Its sealed hashes match all three checked-matcher implementation files,
although its recorded HEAD precedes the implementation commit. Seven
alternating normal/rollback pairs pass every content audit. Observed instruction
medians are 34,132,965,456 normally and 34,243,384,391 with checked matching
disabled; time medians are 5,209.788 and 5,330.809 ms. Only five pairs have
identical pixels, and none passes the original native reference. No production
page saving is credited from this cohort.

Two full seven-pair Vox/Brave cohorts retain the same frozen responses, complete
React-text requirement, viewport, private-cache policy and original PNG references:

| Pinned Vox executable | Vox median | Brave median | Highest Vox / lowest Brave |
| --- | ---: | ---: | ---: |
| `6bf5…` | 5,068.551 ms | 2,341.431 ms | 2.6283 |
| `243a…` | 3,629.312 ms | 1,932.544 ms | 2.4758 |

All 28 content audits pass; all 28 original PNG comparisons fail. Both cohorts
fail the requested parity gate. Host contention and other source changes
prevent attributing the difference between builds to this selector change.
These are fresh-launch-through-PNG observations with the previously documented
asymmetric audit/teardown endpoints, not isolated rendering timings. Process-tree
instruction counts remain lower bounds. References and tolerances are unchanged.

The benchmark validator also now rejects the capture format's current
`native_reported_error_count` and `native_reported_error_information` fields,
in addition to the earlier error field. All 44 driver tests pass. Revalidation
of all 56 retained cohort captures passes the stronger content/error check;
none contains previously missed reported native errors. Brave parity and
whole-page pixel conformance remain open.

Raw commands, captures, counter records, failed checks, source identities and
final guard exits are retained locally in
`~/Library/Caches/Vox/benchmarks/github-react-rendering-20261114-r6/evidence.tar.gz`
(931 files; SHA-256
`17e68bc7150b26f5e40eccb350232b1400f55988c53523dbf261184ebdf57b73`).
The ignored structured record is
`docs/performance/github-react-rendering-20261114-r6.json`. The environment,
private test executable and generated C are excluded. The job directory,
its guard files and its AST output are removed after archive verification.

## Table coordinate restoration (November 14)

`7cea23bf7` fixes the timing-dependent file-table shift. Bounded diagnostics
reproduce rows at x=32 and x=33 even though block layout consistently places
the principal table at x=1 inside its wrapper. Incremental restoration linked
rows, groups and columns to their CSS containing block, the anonymous wrapper,
skipping the table's border offset. Both bounded relayout and clean-subtree
reuse now preserve the resolved principal-table coordinate parent while it
remains an ancestor in the current tree.

Two browser integration cases pass with compiler-default GC and with production
preallocation/GC disabled. They check separate and collapsed borders, captions,
columns, row groups and cells through six unrelated text edits and three clean
subtree reuses. The unchanged-code executable fails the column-coordinate
check. Final builds peak below 6.7 GB under the 12 GiB guard; executions retain
the 3 GiB guard.

Three fresh C-O0 captures pass the complete 33-row React text/error audit and
are pixel-identical, with rows consistently at x=33. Their decoded RGBA digest
is `f0324073630dc41b827460d06c3f91e690c2ccbba24a9a9a8736f26bdac81c81`.
A separate fresh live navigation passes with all 34 current rows carrying
commit links, latest commit and README, without reported native/script errors.
Startup and all nine SVG mutation reftests pass on the final candidate.

Earlier failures remain in the evidence: five compiler memory-guard exits,
temporary V/C signature mismatches during concurrent native-gradient work,
and an 8/9 SVG attempt whose failing actual PNG matches the unchanged-code
control while its reference capture varies. A supplementary preallocation
text-control suite crashes in `Document.cursor_position()` before typing,
including with incremental layout disabled; no pass is claimed for it.

**Brave parity remains open.** These are functional C-O0 checks, and the original
native PNG reference still fails. No references or tolerances changed and no
instruction or latency saving is credited. The latest completed production
executable, `a7d897a12f0d662693441df9110770289fbacf73ebf98b678ce5993f5601481c`,
does not contain the fix. The managed post-commit hook requests its single-unit
literal `-prod` rebuild; production validation and a qualifying matched cohort
remain pending. No duplicate production build was requested.

Raw commands, identities, captures, failures and guard exits are retained in
`~/Library/Caches/Vox/benchmarks/github-react-rendering-20261114-r7/evidence.tar.gz`
(636 files; SHA-256
`2ebe9d9278093e4519a480ba367b08ef682f04afca32fe28fb904868ebb516e6`).
The ignored structured record is
`docs/performance/github-react-rendering-20261114-r7.json`. Generated C, private
executables and the Python environment are excluded; job scratch is removed
after archive verification.

## Cached query classifications and production follow-up (November 14)

`1cbb2af9d` keeps each valid selector's independent-compound classification and
namespace metadata with its document-owned parsed graph. Matches, scope,
relational contexts and DOM results remain fresh. General descendant walks
reuse the known classification instead of analyzing the selector at every node.
Each distinct valid selector retains one additional plan and compound vector.
`VOX_RECOMPUTE_DOCUMENT_QUERY_PLANS=1` recomputes those projections and uses the
old general walks for a same-executable diagnostic; the parsed-plan map remains
present in both modes.

Five new cases pass with compiler-default GC, preallocation/GC disabled, and
the recompute control. They cover live mutations, scope/relations, invalid
syntax, namespace metadata, separate documents and first-caller scratch
retirement. The 512-call warm-classification check allocates **0 bytes**, versus
**73,728 bytes** when recomputed. Ten existing query files pass in both GC
configurations; two additional namespace/quirks and general-workspace files pass
under preallocation. Startup, all nine SVG mutation reftests, and a fresh live
navigation with all 34 commit-linked rows also pass.

Three alternating C-O0 candidate/control pairs preserve complete archived
React content and identical paired PNGs. Their time medians are 9,923.914 and
10,711.615 ms. These development observations supply no production credit.

Production receipt `20261114-143607-0a077e61` publishes executable
`d94dced5f7643aa17ec662ec0a72400c5bb62a5e1ce87752af0a15ac07c41ce6` with
single-unit literal `-prod`. Its sealed CSS source hash matches the committed
query-plan implementation despite its earlier recorded HEAD. The previous
`314e…` bundle also verifies the table-coordinate fix in a fresh full-content
capture; its rows remain at x=33.

Seven production candidate/recompute pairs pass every complete-content audit.
Observed instruction medians are 31,752,569,697 and 32,103,418,111; time medians
are 6,528.990 and 6,659.184 ms, with overlapping ranges. Six pairs have identical
PNGs; one candidate differs by 54 header pixels in `(32,195)–(576,293)`. All 14
captures keep rows at x=33, but all fail the original native reference.
**No production page saving is credited.**

A separate seven-pair Vox/Brave cohort on `d94d…` passes all 14 complete React
text/error audits but fails every unchanged original per-engine PNG check.
Vox's median is **7,146.097 ms**, versus **2,564.486 ms** for Brave; the
highest-Vox/lowest-Brave ratio is **2.9865**. The requested parity gate fails.
These retain the launch-through-PNG scope, one-second settle, frozen responses,
fresh private HTTP caches and retained OS caches documented above, including
the asymmetric audit/teardown endpoints. Instruction totals remain observed
process-tree lower bounds. No references or tolerances changed.

`f70d47527` fixes the guard failure uncovered before the corrected cohorts:
current JSON decoding represents numeric PIDs as floats. The guard now accepts
finite integral values within signed `pid_t` range while rejecting fractions,
strings, booleans, out-of-range values and its own PID. A registry error also
stops newly observed descendants. Four new guard cases and existing tooling
checks pass, including RSS accounting and cleanup of a separately grouped
64 MiB process. The failed first attempt and identity-verified cleanup of its
one surviving owned Vox process are retained. Both corrected production
cohorts adopt all 14 browser roots without adoption errors and retain the
12 GiB guard.

A separate production sample confirms continuing layout, script and painting
costs; it is diagnostic evidence, not timing acceptance. Setup failures from a
namespace fixture and a mismatched Python/Pillow environment are also retained.
Raw commands, identities, counters, captures, profiles, failures and guard exits
are in
`~/Library/Caches/Vox/benchmarks/github-react-rendering-20261114-r8/evidence.tar.gz`
(738 files; SHA-256
`826bcab0d61b89292696e4eefe38ac5dfa994d9ebdd8ae73824d0afd550221fa`).
The ignored structured record is
`docs/performance/github-react-rendering-20261114-r8.json`. Generated C,
private test executables and the Python environment are excluded.

## Absolute generated-box measurements (November 14)

`1c21e2e0a` admits ordinary absolute `::before` and `::after` boxes to the
existing within-pass grid/flex measurement cache. The shared collector still
validates generated text, style revisions, fonts, child identities and internal
containing blocks. Replaced content, specialized generated kinds, anchors,
calculated insets and shifted/fixed/sticky positions retain their full paths.
Final absolute layout still runs. `VOX_DISABLE_ABSOLUTE_PSEUDO_MEASUREMENTS=1`
restores the prior admission policy. A separate diagnostic confirms an actual
new cache hit on the archived GitHub page.

Three new cases pass with compiler-default GC and preallocation/GC disabled,
plus the new rollback and existing static-generated rollback controls. They
compare static records, final geometry and glyph positions with an independent
uncached layout after producer scratch retirement, check copy-on-write rare
records, and reject live text/inset/containing-block changes. Test compilation
uses `V3_STR_CAP=1` to bound the current compiler's generated object formatters;
assertions remain active. Both builds peak near 4.12 GB under the unchanged
12 GiB guard, and runtime checks use 3 GiB guards. Initial uncapped attempts hit
the guard; a separate compiler sample identifies automatic formatter synthesis.
Temporary assertion changes were reverted. Transient shared LibJS compilation
failures and the initial missing cross-file test helpers are also retained.

The final C-O0 executable is
`966123836108a671f654a544c7ed0b39af03f1bfc542ace76a3ee802d6bdef5c`.
Startup, all nine SVG mutation reftests, and live navigation with all 34
commit-linked rows pass. Two alternating final candidate/control pairs pass
all four complete 33-row archived React audits, with identical decoded PNGs
(`f0324073…`). Their launch-through-native-PNG/audit/teardown time medians are
**12,140.762 ms candidate and 10,846.641 ms control**; observed instruction
medians are 117,766,534,061 and 115,170,506,267.5. Both counters remain
process-tree lower bounds. The 18-CPU host has recorded one-minute loads of
6.85–7.62, with other builds active. The candidate regresses at these medians.
An earlier, broader candidate had three exact-pixel pairs at 13,592.446 versus
14,753.690 ms; its heading extension never reported a heading hit and was
removed. These development results do not establish a production saving.

The original native PNG reference still fails. No reference or tolerance
changed, no instruction saving or broad-cadence credit is assigned, and Brave
parity remains open. The latest completed production executable remains
`d94d…`, which lacks this change. Its seven-pair Vox/Brave failure above remains
the last measured production comparison. The managed post-commit hook requests
a coalesced single-unit literal `-prod` rebuild; no duplicate build is queued.

Raw commands, identities, counters, captures, profiles, failures and guard exits
are retained in
`~/Library/Caches/Vox/benchmarks/github-react-rendering-20261114-r9/evidence.tar.gz`
(552 files; SHA-256
`5711f7d5d9f5f7f180ae25613e8616b43e886c96c4d98596b84a44757f9df693`).
The ignored structured record is
`docs/performance/github-react-rendering-20261114-r9.json`. Generated C, private
executables and the Python environment are excluded; scratch is removed after
archive verification.

## Parser-end layout and clean box reuse (November 14)

**Brave parity remains open.** This continuation compares observed
process-tree retired instructions, which vary less with host load than the
launch-through-PNG time; both remain lower bounds with the endpoints above.
Three fresh captures of the `d94d…` bundle retire 31.61–32.24 billion
instructions, against 19.49–20.91 billion (median 20.68) for Brave in the last
cohort. The counts still depend on timer-driven scheduling: the number of
document layout passes in otherwise identical captures ranges from 21 to 24.

A main-thread stage log of `d94d…` attributes about 10.1 billion instructions
to script execution and module completion, 8.2 billion to 22 document layout
passes, 4.1 billion to style (about 5,400 element computations and the rule
cache), 2.5 billion to two full raster replays before capture and 1.2 billion
to CSS parsing. These are diagnostic process-counter intervals with logging
enabled, not acceptance measurements.

`f7a56a2c4` removes one whole-document layout per readiness check. The
parser-end progress check flushed layout so font downloads selected by text
shaping could delay the load event, and the completion task queued behind it
flushed again. Rendered documents now leave that layout to the completion
task, which still returns to the load-delay phase when layout starts a
download. `VOX_RETAIN_PARSER_END_PROGRESS_LAYOUT=1` restores the old flush.
Five alternating pairs on production executable `731ef68c901b…` retire a
median **30.81 billion** instructions, versus **32.98 billion** with the
control; four pairs improve and one regresses by 1.07 billion. All ten
complete-content audits pass. Four captures in each arm share decoded digest
`f0324073…`; one in each arm differs from it by 114 and 60 pixels.

`34ffdf338` keeps the boxes of clean branches across layout tree rebuilds.
The builder previously constructed new boxes for everything except ordinary
flow branches, so one changed element rebuilt about two thirds of this page's
boxes and discarded their retained records. Elements without invalidation
flags, below ancestors that only carry the descendant mark, now keep their
boxes as upstream's TreeBuilder does. Counter and quote content, ordinal
markers, SVG trees other than closed shape trees with current natural
metrics, images other than available or pending rasters, controls with
internal boxes, first-letter text and boxes in shadow trees keep the complete
builder. `VOX_DISABLE_CLEAN_SUBTREE_REUSE=1` restores the previous builder.

An earlier variant without the SVG and image guards retired a median 29.91
billion instructions versus 31.03 billion with the switch on executable
`0be493a0a5cc…` (five pairs, four improving, ten identical captures). The
committed variant on `e19259550bdc…` does **not** establish a whole-page
saving: seven pairs have medians of 31.53 and 31.25 billion with overlapping
ranges, and three pairs improve. Thirteen captures share `f0324073…`; one
control capture differs. Five further pairs with stage logging in both arms
attribute a median 7.26 billion instructions to the layout stages, versus
8.12 billion with the switch, again with overlapping ranges. No instruction
credit is assigned to this change.

`af7bac2ff` lets committed subtree reuse restore subtrees that contain
bullets, authored-string `::before`/`::after` boxes and other static generated
content; ordinals, counters, quotes, images and `attr()` content still run
through layout. `VOX_RETAIN_STATIC_GENERATED_BLOCKING=1` restores the old
rule. In a C-O0 build the capture stays pixel-identical, the incremental
layout verifier reports no additional mismatch, and blocked subtree roots
fall from 3,351 to 1,175 over the load. Its production measurement is
pending: four managed builds after the commit were rejected by frozen-input
verification of files other sessions changed, or by a full disk, and six
private build attempts failed the same verification. The published
`e192…` bundle predates it.

`34ceadd82` and `dda5abcf5` add the diagnostics used here:
`VOX_STYLE_SHEET_CHANGE_DIAGNOSTICS`, per-pass reuse counters and the first
differing input under `VOX_INCREMENTAL_LAYOUT_DIAGNOSTICS`, and
`VOX_RETAINED_FLOW_REJECTION_DIAGNOSTICS`.

Eight new layout cases in `clean_subtree_reuse_test.v` and
`static_generated_subtree_reuse_test.v` compare kept and restored branches
with a complete rebuild's display list. They pass with the default collector
and `-prealloc -gc none`, together with the retained-tree, relayout and table
fixup files selected for these changes and the updated parser end-state
file. Four retained-flow test files suspend clean reuse so they continue to
exercise the validated salvage. `document_tree_builder_test.v`,
`retained_simple_svg_test.v` and `parser_script_lifecycle_test.v` fail
identically with the new paths disabled; they are not fixed here. With
`VOX_VERIFY_INCREMENTAL_LAYOUT=1` the existing incremental layout already
reports a 0.75px document-height difference at y≈16,990 on this page in
several passes, with and without these changes.

All eleven default smoke captures on `e19259550bdc…` are pixel-identical with
both new paths disabled through their switches. The seven reference-test
cases are exact against their references. The four upstream-PNG cases were
not judged against their tolerances, because the comparison tool did not
compile with the compiler on `PATH`; each capture equals its control. The
broad regression batch for instruction work was not run, so no broad
checkpoint is credited for the measured reduction.

Remaining measured costs, largest first: script execution and bindings; the
column-flex height measurement, which lays out its item in a throwaway state
that cannot restore committed subtrees and is about 40% of layout samples;
each element style computation, about 0.7 million instructions; a complete
viewport raster for a two-element style change 500 ms after the first paint;
and a rule cache rebuild for every style sheet added during hydration.

The stage logs, samples, captures and guard reports of this continuation are
retained locally in
`~/Library/Caches/Vox/benchmarks/github-react-rendering-20261114-r10/evidence.tar.gz`.

## Layout records, height answers and script bridge calls (November 14)

Private builds used for same-binary comparisons must carry production's
`com.apple.security.cs.allow-jit` entitlement
(`codesign --force --sign - --entitlements packaging/Vox.entitlements.plist`).
Without it JavaScriptCore runs interpreter-only: the unsigned optimized
builds of the previous section's work measured 38–43 billion instructions on
this workload, of which script execution was about 17 billion. Signed, the
same kind of build measures 28–30 billion, with script stages near 9.5
billion. Earlier private-build totals are not comparable with the ones
below, and private totals run about one billion below the production
bundle's.

Layout:

- `854e541c5` no longer treats a stale indefinite content height as an input
  of a recorded inner layout. A box laid out twice in a pass (anything inside
  a stretched flex item) kept the height of the first call as the recorded
  input of the second, so the first call of the next pass never matched.
  Unoptimized build: rejections for changed inputs fall from 2,565 to 635.
- `592d81368` restores clean committed subtrees inside flex and grid
  measurements, including from the first of two records of a stretched item
  while its baselines are unchanged: 3,856 and 394 restores on this page.
- Production bundle `aa19da698743…`, which contains both, 7 alternating
  stage-logged pairs against `VOX_RETAIN_INDEFINITE_HEIGHT_INPUT=1
  VOX_DISABLE_MEASUREMENT_SUBTREE_REUSE=1`: layout stages 5.53 against 5.88
  billion instructions at the median, totals 30.53 against 30.88 billion,
  identical pixels and passing content audits.
- `7741abd5e` answers a block item's max-content height, asked by its column
  flex container for the flex base size, from the inner layout that just ran
  at the same width without a height. `VOX_VERIFY_AUTOMATIC_HEIGHT_ANSWERS=1`
  runs the measurement as well: 251 answers on this page and 527 over 574
  upstream and WPT column-flex pages agree with it; flex and grid items keep
  the measurement, because their own formatting context runs differently in
  intrinsic-sizing mode (a wrapping navigation row measured 88px against
  40px). The upstream layout corpus prints identical output with the path
  disabled (1,089 cases). Private signed build, 7 pairs: layout stages 5.21
  against 5.57 billion; totals within noise.
- `cabc6812e` skips the plan registered for an attribute's name when no
  attribute selector changes its answer for the new value. It is neutral on
  this page: the remaining broad invalidations are attributes of elements
  that have no style yet.

Script bridge. GitHub's lazy custom-element loader asks, after each DOM
change, for every pending tag name: `node.matches(tag)`,
`node.querySelector(tag)` and `customElements.get(tag)`, about 42,000 rounds
in this load (48,693 `matches`, 42,000 `querySelector`, and 168,626 native
calls for the registry lookups, the most frequent host function). Per call,
in optimized test binaries with the entitlement:

| Operation | Before | After |
| --- | ---: | ---: |
| `customElements.get(name)` | 21,600 | 1,000 |
| `element.querySelector(absent tag)`, 2,500-element subtree | 707,900 | 9,500 |
| `element.matches(tag)` | 16,700 | 9,100 |
| a forwarded native DOM method, forwarding alone | 6,490 | 2,910 |

- `fece7dbb7` answers `customElements.get()` from a script-side mirror of the
  definitions whose `define()` has returned; `daeb889e1` extends the
  document's never-inserted-tag shortcut from document roots to every
  connected root. Together, 7 pairs: script stages 9.07 against 9.55 billion
  (every candidate run below every control run), totals 28.54 against 28.94
  billion.
- `f669598b0` forwards the native selector methods to their JavaScript
  implementation through a rest-parameter caller instead of argument and
  outcome arrays. 7 pairs: script stages 8.65 against 9.06 billion, totals
  28.39 against 28.64 billion.
- `8abfe2545` removes scratch workspaces from allocation-free matches and
  absent-tag queries, converts short arguments in the host call's frame,
  validates first-match queries through the plan cache and raises the
  document's parsed-selector cache from 256 to 2,048 entries (the loader's
  few hundred tag names emptied it on every round). 7 pairs: script stages
  8.07 against 8.41 billion; totals 28.38 against 28.41 billion, with layout
  pass counts between 20 and 24 in both arms.

All pairs have identical pixels and passing content audits. The private
signed build with every change above measures 28.4 billion instructions at
the median in these stage-logged runs. Stage logging itself costs about 1.2
billion: three runs of the same build without it measure 26.92, 26.95 and
27.35 billion. Brave's last measurement of this workload is about 20.5
billion. Parity is not met.

Other bridge costs measured with the same probe and not changed here:
`getAttribute` 37,000 instructions (half of it JSON transport),
`classList.contains` 49,000, `className` 39,000, `closest` 25,000,
`children.length` on a 300-row table 4 million. The page loads 5.4 MB of
JavaScript in 87 files and 2.6 MB of CSS in 24. Module completion is 1.56
billion exclusive for the engine's parse and evaluation of 82 modules, plus
0.43 billion inclusive for the specifier rewrite of their sources
(`javascript_module_source_rewrite`, `39e5e1b95`); CSS parsing is 1.25
billion.

Verification: the new and neighboring test files pass with the default
collector and with `-prealloc -gc none`. `document_tree_builder_test.v`,
`retained_simple_svg_test.v`, `chromium_control_intrinsics_test.v` and
`intrinsic_button_baseline_test.v` fail identically with the new paths
disabled, and `leaf_query_walk_test.v` does not compile on its own; they are
not changed here. The broad regression batch for instruction work was not
run, so no broad checkpoint is credited.

The stage logs, probes, captures and guard reports of this continuation are
retained locally in
`~/Library/Caches/Vox/benchmarks/github-react-rendering-20261114-r11/evidence.tar.gz`.

## LibJS syntax lifetime diagnostic, December 14, 2026

On the frozen `github.com/vlang/v` replay, the main process parsed five
released sources again while preparing functions. Those reparses took 116 ms
of exclusive CPU time and 119 ms of elapsed time in a separate instrumented
launch. The final audit reported LibJS execution generation 1029, no
JavaScriptCore context and zero persistent native cache hits.

Three alternating pairs used `tools/measure_load_parallelism.py` with
`--js-engine libjs --windowed --screenshot-scale 2 --repeat 3` and
`--control-env VOX_LIBJS_SYNTAX_RELEASE_AFTER_LOAD=1`. Each fresh process
used a private profile and empty HTTP cache. The interval began at launch
and ended at the completed 1024×768 document PNG at 2×, including replay,
script execution and encoding. Capture required commit links in rows 0–32
and an enabled Sponsor button.

| Pair | First launch | Default (ms) | Release after load (ms) |
| --- | --- | ---: | ---: |
| 1 | Default | 5974 | 5045 |
| 2 | After load | 5587 | 5407 |
| 3 | Default | 5975 | 5604 |
| Median | | 5974 | 5407 |

All browser and guard exits were zero. All six PNGs had SHA-256
`f8113a9e15ab444a000ea363a016247dd3836ffe6f7490c2ee6e449a4083fd39`.
The replay returned 404 for the favicon and Vinix README screenshot.
Host load exceeded 200 on 18 logical CPUs. The production parallel C
executable was `fd88e0017c5aac5023388c372a8adc29ae19af65da9ee0c215dff10d87da5996`
and the archive manifest was `d420582bd13144bc5ec883b79af00b811704b90222a41ae00c98b0ff95ac454f`.

This experiment delayed cleanup for all sources and could also shift cache
work. It predates the selector changes and `32ecc862e`, which extends the
loading interval only for modules compiling functions on demand. This can
increase temporary memory use. Compare that change with
`VOX_LIBJS_SHORT_ACTIVE_MODULE_IDLE=1` on the rebuilt binary. Its effect on
time and memory, the Brave comparison and live verification remain open.

## LibJS production checks, December 14, 2026

The shared production bundle built from a dirty checkout at `95a01d3c9`
used parallel C, 33 units, V `-prod`, executable SHA-256
`03148b16a398afc7a0830580c18c7f33a6a78ba3b5cbcb5c7607623152b7125c`.
The same archive, 2× viewport, readiness selector and timing tool as above
were used for alternating, fresh-process comparisons. A separate audit
recorded LibJS generation 1031 with no JavaScriptCore context and zero
persistent native cache hits. It deferred one idle heap scan after 11,511,776
bytes allocated since collection. The settled-page timer remains armed,
and a second eligible cleanup must collect even if the page stays busy.

| Control environment | Pairs | Default median ms | Control median ms | Default faster | Default / control median peak MiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| `VOX_LIBJS_SHORT_ACTIVE_MODULE_IDLE=1` | 3 | 5180 | 5405 | 3 | 963 / 910 |
| `VOX_JS_HEAP_REPEAT_RECENT_SCAN=1` | 3 | 5406 | 5369 | 1 | 955 / 952 |
| `VOX_JS_HEAP_REPEAT_RECENT_SCAN=1` | 7 | 5190 | 5236 | 5 | 952 / 951 |

Peak memory is the root process lifetime physical footprint observed through
capture. All 26 browser launches and three guards exited zero and all PNGs
matched the 2× digest above. One-minute load ranged from 156 to 194 on
18 logical CPUs. The seven-pair heap run included a 5971 ms default launch
against 5587 ms for its control. The timing evidence for that change is
mixed. Module retention increased median peak memory in the short run.

The separate 1× `tools/github_hydrated_render.py --vox-js-engine libjs`
diagnostic used the original one-second settle and endpoints documented
above. Both engines passed the 33-row, latest commit, README and link text
audit. Vox evaluated 82 modules, with zero reported errors. The old
`fd88e001` pair measured 6202 / 3068 ms (Vox / Brave), the new pair
5739 / 3054 ms. Both pairs failed. Brave's teardown watchdog exited 2
after PNG delivery, leaving its audit in the failed record. Vox exited 0
and the drivers exited 1. The two Vox captures were pixel-identical to
each other, as were the two Brave captures. The original references
differed by 62,776 pixels for Vox and 76,857 for Brave. These runs cannot
establish a speedup or Brave parity.

The fresh live LibJS capture contained 35 rows, latest commit, README and
54 commit links. It reported a missing CSSStyleSheet global and an undefined
value passed to GitHub's referrer processing. The standard screenshot
smoke suite passed 8 of 11 cases. Inline-node, ordered-list and
text-decorations exceeded the unchanged tolerances with 6,106, 2,345 and
9,976 differing pixels respectively. Local diagnostic receipts are
`docs/performance/github-libjs-20261214-1439.json` and
`docs/performance/github-libjs-20261214-1509.json`.

### Live LibJS follow-up

The live GitHub runtime called `indexOf` on the missing document referrer
and used a detached CSSStyleSheet for selector validation. `0892ba4df`
exposes the native referrer. `2a989f914` adds the constructor and delegates
rule insertion and deletion to the native CSS parser. This is partial CSSOM
support. The LibJS binding still lacks replaceSync and adoptedStyleSheets.

The shared parallel production executable
`9489a9a5efec2304f161192e39c46f594d8d5b66b5867a0e2fc27474b4e2f8f5`
included both edits from the dirty checkout before their commits.
A live capture with fresh profile and HTTP cache completed with LibJS
generation 869, 80 modules, 35 rows, latest commit, README, 54 commit
links and no reported script errors or initialized JavaScriptCore context.
The first live run exited zero but the guard exited 125 for remaining
children. The second allowed eight seconds after browser exit for helper
cleanup. Browser and guard both exited zero. This was a functional check.

On the same executable the 1× replay diagnostic recorded 5847 ms for Vox
and 3101 ms for Brave. Both full text audits passed and the per-engine
PNGs were unchanged from the preceding diagnostic. Both reference checks
still failed, and Brave again exited 2 after its teardown watchdog expired.
No qualifying cohort was obtained.

V 0.5.3 `4f0af06` passed the preallocated heap trigger and settled-policy
tests with `-gc none -d vox_js_heap`. The stylesheet file passed with both
default GC and `-gc none`. The referrer assertions passed in both modes,
but the document state file exited 1 in both on the initial document
state and domain setter assertions. Commands and guard exits are in the
local 1509 receipt above.

### URI encoding and RegExp flags, December 14

`df546b195` validates UTF-16 while sizing the encoded URI and avoids
per-character allocations. `96769e976` checks the receiver, prototype and
all eight getter identities before reading the internal RegExp flags.
The shared dirty parallel production build (33 C units, V `-prod`) was
`d95e473ffc4004b8e1a48c3dcc2bdadf6addfc9977e89effd3e15484c28d0d5a`.
A separate fresh-profile replay recorded LibJS generation 1039, no
JavaScriptCore context, persistent native cache enabled with zero hits,
762 encodeURIComponent calls and 35,794 guarded reads of 35,794 flags calls.

The 2× launch-to-PNG comparisons used the archive and readiness selector
above. Each row disabled one change on the same executable. The default
ran first in pairs one and three. Times are rounded to milliseconds.

| Disabled in control | Default | Control | Default median | Control median |
| --- | --- | --- | ---: | ---: |
| `VOX_LIBJS_RETAIN_URI_ENCODER=1` | 5140, 4925, 4913 | 5118, 5020, 5131 | 4925 | 5118 |
| `VOX_LIBJS_INDIVIDUAL_FLAG_READS=1` | 4553, 5210, 4832 | 4850, 4912, 4739 | 4832 | 4850 |

All twelve PNGs matched the 2× hash above. Browser and guard exits were
zero. Median observed process-tree instruction counts in billions were
34.343 versus 36.111 for URI encoding and 34.205 versus 35.086 for flags.
These are sampled lower bounds. One-minute load ranged from 95 to 104 on
18 logical CPUs. URI encoding won two pairs and flags won one. The small
timing differences are inconclusive.

The 1× launch diagnostic with one second of settling recorded 5728 ms for
Vox through PNG, audit and exit and 2856 ms for Brave through CDP PNG
delivery before audit and exit. Observed counts were 36,200,648,616 and
20,853,410,388. Both browsers exited zero and passed the text checks.
The original references still differed at 62,776 and 76,857 pixels
respectively. The driver and guard exited 1. This failed pair cannot
establish a speed comparison. A separate layout trace showed two rebuilds
during offsetWidth, including ten elements changing from flex to none.

The live check used an empty profile and HTTP cache. LibJS generation 874
loaded 80 modules with zero native errors and no JavaScriptCore context.
It found 35 rows, latest commit, README and 54 commit links. Browser and
guard exited zero. The screenshot suite passed 8 of 11 with the same three
failures and counts as above. V 0.5.3 `4f0af06` passed the URI and flag
tests with default GC, `-gc none` and `-prealloc -gc none`. The AST corpus
exited 1 with 99 of 100 passing due to the existing missing constructor
marker in classes.js. Commands, pins and guard records are local in
`docs/performance/github-libjs-20261214-1533.json`.

### Primitive string includes experiment

The dirty parallel production build at `feff38ba1` (33 units, V `-prod`,
SHA-256 `4adfc6119e7bb51ee0efceb565aab18d1bc4bf1a50abf6e448ef3b717ab74ffe`)
recorded 51,590 direct calls in a separate LibJS replay, generation 991,
zero persistent native cache hits and no JavaScriptCore context. With the
same 2× protocol the default direct path ran first in odd pairs and
`VOX_LIBJS_DIRECT_STRING_INCLUDES=0` ran first in even pairs.

| Cohort | Direct times (ms) | Ordinary times (ms) | Medians (ms) |
| --- | --- | --- | --- |
| Initial | 2450, 2767, 3406 | 2122, 2164, 3234 | 2767 / 2164 |
| Follow-up | 2371, 2726, 2904, 3195, 2930, 3233, 2992 | 2417, 2397, 3007, 3213, 2842, 3054, 2709 | 2930 / 2842 |

All 20 browser exits and both guards were zero with identical 2× PNGs.
Host load ranged from 11.2 to 14.2. Median observed instructions in
billions were 34.473 / 34.498 and 34.298 / 34.129. Neither cohort supports
enabling this path. Subsequent builds require
`VOX_LIBJS_DIRECT_STRING_INCLUDES=1` to exercise it.

The direct-enabled 1× diagnostic recorded 4064 ms and 33,779,997,195
observed instructions for Vox and 2902 ms and 19,242,889,315 for Brave.
Both browsers exited zero and passed the full text audit. Both PNGs
matched their respective preceding captures byte for byte and still
failed their original references. Driver and guard exited 1. Brave lacked
a final root sample. The separate live check passed with LibJS generation
862, 80 modules, 35 rows, latest commit, README, 54 commit links, no
reported errors and no JavaScriptCore context. Browser and guard exited
zero. These measurements predate the default change. Raw records are in
the local 1533 receipt above.

After `3b3f39f93` made the experiment opt-in, V 0.5.3 `4f0af06` passed
the direct string tests with and without the switch under default GC and
`-gc none`. The shared parallel production executable
`038049ad4def79b28b604afb0838798dfc10dcd8338d2a4ee994b687d5ddc2d8`
recorded LibJS generation 1039, zero persistent native cache hits, 38,671
guarded flags reads and zero direct includes calls in a separate replay.

The final 1× diagnostic recorded 3674 ms for Vox and 2350 ms for Brave
with the same asymmetric launch endpoints. Observed instruction lower
bounds were 33,899,664,901 and 19,059,626,328. Brave lacked a final root
sample. Both browser exits were zero and both text audits passed. The
original pixel checks failed again by 62,776 and 76,857 pixels. Driver
and guard exited 1. No qualifying comparison was obtained.

A live check of this build recorded LibJS generation 877 with 80 modules,
no JavaScriptCore context, zero reported errors, 35 rows, latest commit,
README and 54 commit links. Browser and guard exited zero. This checks
functionality only. The local 1533 receipt includes these runs.

### Intrinsic RegExp replacement frames, December 14

`1384dd151` uses the native frame pool and a single stack argument for
the intrinsic exec call inside RegExp replacement. Custom exec still
uses the ordinary JS call. The dirty shared V production build used
33 parallel C units and executable SHA-256
`afe76032b341a8ac5c05206c9312a4728d483f4b888a028fde1ccb2b4e8fd7d0`.
A diagnostic recorded 46,040 native replacement frames, LibJS generation
1071, zero persistent native cache hits and no JavaScriptCore context.

Using the same 2× launch-to-PNG protocol, five alternating pairs compared
the default with `VOX_LIBJS_POOLED_REPLACE_EXEC=1` on that executable.
Default ran first in odd pairs.

| Frame pool | Times in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Native | 3632, 4575, 4517, 4820, 4574 | 4574 | 34,889,677,085 |
| General | 3834, 3949, 4566, 4541, 4614 | 4541 | 34,827,880,709 |

All ten PNGs matched the 2× hash above. All browser and guard exits were
zero. Native won three pairs but regressed at both medians. One-minute
load ranged from 82 to 110 on 18 logical CPUs. Three additional profiled
pairs showed sampled mean instructions per Symbol.replace of 16,437,
16,466 and 15,714 versus 16,613, 16,890 and 16,674. Call counts varied
from 33,607 to 42,771. The profiles support keeping the simpler argument
storage but do not establish an end-to-end speedup.

The 1× diagnostic recorded 5301 ms and 33,958,458,880 observed instructions
for Vox and 2984 ms and 19,013,559,784 for Brave. The same asymmetric
endpoints and process sampling limitations apply. Brave lacked a final
root sample. Both browsers exited zero and passed the content audit.
The original references differed by 62,776 and 76,857 pixels respectively.
Driver and guard exited 1. No qualifying comparison was obtained.

A separate live check found the latest commit, README, 35 rows and
54 commit links. LibJS generation 872 loaded 80 modules without reported
errors or a JavaScriptCore context. Browser and guard exited zero.
V 0.5.3 `4f0af06` passed the replacement result tests with default GC,
`-gc none`, preallocation with GC disabled and the general pool forced
with GC disabled. The initial test lacked native diagnostic initialization
and exited 1 before the test setup was corrected. The AST comparison
passed 99 of 100 with the existing classes.js failure.
The screenshot suite exited 1 with 8 of 11 passing and the same pixel
counts for inline-node, ordered-list and text-decorations. Commands,
identities, profiles and guard reports are in the local receipt
`docs/performance/github-libjs-20261214-1601.json`.

### Strict comparison branches, December 14

`6d6cf9c90` dispatches an adjacent conditional jump directly when it
reads the strict comparison's output. The interpreter still writes the
Boolean, charges both instructions and supports direct entry at the jump.
A separate GitHub replay recorded 927,235 such branches, LibJS generation
1047, zero persistent native cache hits and no JavaScriptCore context.
The shared dirty V production build used 33 parallel C units with SHA-256
`bfd5b47cba129b9955d1a6e047ea56d90d185fb804e15275f1373c362400aca3`.

The same 2× fresh-profile launch-to-PNG protocol alternated the default
with `VOX_LIBJS_SEPARATE_EQUALITY_BRANCH=1` on that binary. The default
ran first in odd pairs.

| Dispatch | Times in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Combined | 5712, 5147, 5597, 6085, 5674 | 5674 | 34,955,298,893 |
| Separate | 5428, 5600, 5910, 5847, 5734 | 5734 | 35,039,320,260 |

All ten captures matched the earlier 2× hash. Browser and guard exits
were zero. The combined path won three pairs. One-minute load ranged
from 36.6 to 44.6 on 18 logical CPUs. The 1% difference in medians is
small compared with the variation across trials.

The separate 1× diagnostic recorded 5724 ms for Vox through audit and
exit and 3152 ms for Brave through CDP PNG delivery before audit and
exit. Observed instruction lower bounds were 35,500,214,666 and
21,063,609,987. Brave lacked a final root sample. Both browsers exited
zero and passed the text audit. Both failed their original references
by 62,776 and 76,857 pixels respectively. The driver and guard exited 1.
This failed pair cannot establish a speed comparison.

A live visit with empty profile and HTTP cache recorded LibJS generation
899, 80 modules, 35 rows, the latest commit, README and 54 commit links.
No JavaScriptCore context was initialized and no script errors were
reported. Browser and guard exited zero. This was a functional check.

V 0.5.3 `4f0af06` passed the interpreter tests with default GC,
`-gc none`, `-prealloc -gc none` and separate branch dispatch under
`-gc none`. The AST corpus exited 1 with the same classes.js failure
and 99 of 100 passing.
The screenshot suite exited 1 with 8 of 11 passing and unchanged
differences for inline-node, ordered-list and text-decorations.
The local receipt `docs/performance/github-libjs-20261214-1613.json`
contains commands, pins, guard exits and measurements.

### Clearing hidden hovercard text, December 14

GitHub cleared a whitespace text node in a message inside the hidden
hovercard. Removing the unrendered child already avoided marking layout
dirty, but the textContent setter then requested a tree rebuild.
`0d84918cf` omits that request when clearing a single boxless text child
under an HTML display-none boundary. Mutation observers and style
invalidation still run, including selectors that reveal empty elements.

The dirty shared parallel V production build (33 C units) was
`73de01f8ba024630fb5b410bea54cf231b71ef8d1d696d82169b478ca1198de9`.
A diagnostic recorded LibJS generation 1027, no JavaScriptCore context
and zero persistent native cache hits. Immediately after the hovercard
mutation the control recorded one layout rebuild taking 40,491 µs and
about 182 million instructions. The default trace recorded one skipped
request and proceeded to paint. These were instrumented observations.

The same 2× cold launch-to-PNG replay alternated the default and
`VOX_RETAIN_HIDDEN_TEXT_CLEAR_LAYOUT=1` on that executable. The default
ran first in odd pairs.

| Behavior | Times in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Skip redundant rebuild | 5365, 4963, 5129, 5159, 5220 | 5159 | 34,767,589,495 |
| Request rebuild | 5155, 5503, 5196, 5460, 4967 | 5196 | 34,983,657,434 |

All ten PNGs matched the 2× hash above. All browser and guard exits
were zero. The default won three pairs. One-minute load ranged from
140.6 to 162.4 on 18 logical CPUs. The median difference of 37 ms is
small compared with the spread of the trials.

The separate 1× launch diagnostic recorded 5630 ms for Vox through audit
and exit and 3095 ms for Brave through CDP PNG delivery before audit and
exit. Observed instruction lower bounds were 33,737,053,736 and
21,825,700,574. Brave lacked a final root sample. Both browser exits were
zero and the text audits passed. The original PNG references differed by
62,776 and 76,857 pixels respectively. Driver and guard exited 1.
No qualifying comparison was obtained.

A live visit with empty profile and HTTP cache recorded LibJS generation
893, 80 modules, latest commit, README, 35 rows and 54 commit links.
There were no reported script errors or initialized JavaScriptCore context.
Browser and guard exited zero. V 0.5.3 `4f0af06` passed
`layout/hidden_text_clear_test.v` under default GC and `-gc none`.
The screenshot suite exited 1 with 8 of 11 passing. The pixel counts
for inline-node, ordered-list and text-decorations were unchanged.
The local receipt `docs/performance/github-libjs-20261214-1627.json`
contains commands, pins, traces, guard exits and measurements.

### Adjacent posted messages, December 14

`8ea135f7e` lets consecutive runnable posted messages share a window
timer wakeup. Each retains its HTML turn and microtask checkpoint.
The loop checks elapsed time before starting another turn, stopping
at 8 ms, four turns, another task source or pending step-one work.
An individual task can run beyond the deadline. The existing font
batch retains its separate 4 ms and 16-turn limits.

The shared dirty parallel production build used 33 C units, V `-prod`,
SHA-256 `5c758dc91b930113705099bd6a14bdc5071bc0b380b210cd20d8c73817facebd`.
The diagnostic observed 13 wakeups with a second message, LibJS generation
1011, zero persistent native cache hits and no JavaScriptCore context.
It recorded 56 table-row insertions and two layout passes at offsetWidth.
The separate-wakeup diagnostic saw no row insertions and one pass there.
The change does not reliably prevent regeneration of the repository view.

Five uninstrumented pairs alternated the default and
`VOX_SEPARATE_MESSAGE_WAKEUPS=1` on that executable with the same 2×
fresh-profile launch-to-PNG protocol. The default ran first in odd pairs.

| Wakeups | Times (ms) | Median ms | Median observed instructions | Replayed requests |
| --- | --- | ---: | ---: | --- |
| Shared | 4339, 4799, 4433, 4320, 4355 | 4355 | 34,552,842,827 | 159, 163, 163, 159, 159 |
| Separate | 4709, 4530, 4456, 4440, 4552 | 4530 | 34,684,152,937 | 163, 159, 163, 159, 163 |

All ten PNGs matched the earlier 2× hash. Browser and guard exits were
zero. The default won four pairs. One-minute load ranged from 67.2 to
106.6 on 18 logical CPUs. Both arms saw different request counts across
trials. The 175 ms difference in medians includes that variation.

The separate 1× diagnostic recorded 5132 ms for Vox through audit and
exit and 2859 ms for Brave through CDP PNG delivery before audit and exit.
Observed instruction lower bounds were 33,924,563,911 and 20,948,582,270.
Brave lacked a final root sample. Both browsers exited zero and passed
the text audit. Vox differed from its original reference at 62,776
pixels and Brave at 76,857. Driver and guard exited 1. The comparison
does not qualify.

The live visit with an empty profile and HTTP cache recorded LibJS
generation 876, 80 modules, 35 rows, latest commit, README and 54 commit
links. No JavaScriptCore context was initialized and no script errors
were reported. Browser and guard exited zero. V 0.5.3 `4f0af06` passed
the message wakeup tests with default GC and `-gc none`, and the font
task tests with `-gc none`. The screenshot suite exited 1 with 8 of 11
passing and unchanged differences in inline-node, ordered-list and
text-decorations. Local commands, measurements, traces and guard records
are in `docs/performance/github-libjs-20261214-1648.json`.

### Direct ASCII conversion, December 14

`19bc30ba1` validates current UTF-16 units and writes ASCII into an
owned, terminated string, saving the intermediate array and its copy.
Mixed strings incur an extra scan up to the first non-ASCII unit.
The existing Unicode and WTF-8 encoder handles those inputs.

The shared dirty V `-prod` build used 33 parallel C units and executable
SHA-256 `52eb5bafa5af6ef07842ac246b904564a32dc97af980977858c84e643a05d9cd`.
The diagnostic confirmed the direct path, LibJS generation 1055, zero
persistent native cache hits and no JavaScriptCore context. Both diagnostics
rebuilt layout twice on offsetWidth, taking 536 ms with direct conversion
and 471 ms with the old encoder.

Five uninstrumented pairs alternated the default and
`VOX_DISABLE_DIRECT_ASCII_STRING=1` on that executable, default first
in odd pairs. The same frozen GitHub 1024×768 windowed 2× launch-to-PNG
protocol produced identical pixels in all ten runs. Browser and guard
exits were zero.

| Conversion | Times (ms) | Median ms | Median observed instructions | Replayed requests |
| --- | --- | ---: | ---: | --- |
| Direct | 5311, 4618, 5199, 4733, 4699 | 4733 | 34,797,717,721 | 164, 159, 164, 164, 163 |
| Array | 4951, 5629, 4952, 4881, 4563 | 4951 | 34,700,067,898 | 164, 164, 163, 164, 163 |

Direct conversion won two pairs. Median observed instructions rose 0.28%.
One-minute load ranged from 126.3 to 169.9 on 18 logical CPUs and replay
counts varied. The lower median time does not establish a page speedup.

The separate 1× diagnostic took 5743 ms for Vox through audit and exit
and 3418 ms for Brave through CDP PNG delivery before audit and exit.
Observed instruction lower bounds were 33,467,127,643 and 21,511,666,223.
Brave lacked a final root sample. Both browsers exited zero and passed
the text audit. Vox differed from its original reference at 62,776 pixels
and Brave at 76,857. Driver and guard exited 1. This pair cannot qualify.

The live visit with a fresh profile and HTTP cache recorded LibJS generation
882, 80 modules, zero persistent native cache hits, no JavaScriptCore
context and no reported script errors. The audit found 35 rows, latest
commit, README and 54 commit links. Browser and guard exited zero.
V 0.5.3 `4f0af06` passed the UTF-16 prefix suite under default GC,
`-gc none` and `-prealloc -gc none`. The exact AST comparison exited 1
with 99 of 100 passing and the existing `classes.js` mismatch.
The screenshot suite exited 1 with 8 of 11 passing. The existing
inline-node, ordered-list and text-decorations differences remained
6,106, 2,345 and 9,976 pixels. Commands, pins, measurements and guard
records are local in `docs/performance/github-libjs-20261214-1702.json`.

### Incremental layout membership, December 14

`1f76a83c6` checks layout ancestry and root membership against the current
preorder index. In-place refreshes now stamp attached nodes with a new
generation. Detached nodes can still point to the same index and have the
same range as a replacement. They fall back to parent walks, as do copied
nodes and invalid indexes.

The shared dirty V `-prod` build used 33 parallel C units and executable
SHA-256 `114329e4857aad7cf14b70d7e2ef2df54ac67a12d302907dc4a8fd6dd82a8d10`.
The diagnostic recorded LibJS generation 1058, no JavaScriptCore context
and zero persistent native cache hits. The offsetWidth read ran two layout
passes in 567 ms. The second style pass reported ten display changes
with a flex-to-none example. The first layout fell back to full layout
for too many changes and the second for a large root. Neither the default
probe nor two further diagnostic visits reported the indexed root check.

Five uninstrumented pairs alternated the default and
`VOX_WALK_RELAYOUT_PARENTS=1`, default first in odd pairs. Both retained
the generation fix. The frozen 1024×768 windowed 2× launch-to-PNG protocol
produced the same PNG in all ten trials. Browser and guard exits were zero.

| Membership | Times (ms) | Median ms | Median observed instructions | Replayed requests |
| --- | --- | ---: | ---: | --- |
| Indexed | 5494, 5360, 4830, 5446, 6019 | 5446 | 34,982,161,788 | 160, 164, 159, 159, 164 |
| Parent walks | 5339, 6380, 4788, 5650, 5377 | 5377 | 34,843,530,236 | 163, 164, 163, 164, 164 |

The default won two pairs and regressed on both medians. One-minute load
ranged from 106.9 to 135.3 on 18 logical CPUs. Replay counts varied and
focused test compiles overlapped the early trials. No speedup is established.

A separate diagnostic with `VOX_RETAIN_LARGE_RELAYOUT_ROOTS=1` confirmed
the indexed root check and accepted three incremental passes. Its offsetWidth
read saw a different mutation pattern and only one pass. This does not
demonstrate that allowing large roots prevents the second layout.

The separate 1× comparison took 5821 ms for Vox through audit and exit
and 3529 ms for Brave through CDP PNG delivery before audit and exit.
Observed instruction lower bounds were 35,593,500,864 and 19,739,315,173.
Brave lacked a final root sample. Both browsers exited zero and passed the
text audit, but differed from their original references by 62,776 pixels
for Vox and 76,857 for Brave. Driver and guard exited 1. This pair cannot
qualify.

The live visit with a fresh profile and HTTP cache recorded LibJS generation
889, 80 modules, zero persistent native cache hits, no JavaScriptCore
context and no script errors. It found 35 rows, latest commit, README and
54 commit links. Browser and guard exited zero. V 0.5.3 `4f0af06` passed
tree-order tests under default GC and `-gc none`, plus in-place tree order
and incremental retained caches under `-gc none`. The screenshot suite
exited 1 with 8 of 11 passing and the same inline-node, ordered-list and
text-decorations differences. Local commands, pins, traces, measurements
and guard records are in `docs/performance/github-libjs-20261214-1714.json`.

### Deferring the layout stabilization count, December 14

`c0f860973` defers counting connected elements until the ninth layout
iteration. That iteration samples the additional container-query allowance
once, using the tree at that point. Later mutations cannot keep extending
the loop. The control counts at entry.

The shared dirty V `-prod` build used 33 parallel C units and executable
SHA-256 `7384b233e3271f3823e5eede6528633203c1e1b69f494f12135756a41d456938`.
The default diagnostic recorded LibJS generation 1052, zero persistent
native cache hits and no JavaScriptCore context. It deferred the check on
98 calls and made zero counting walks. The control made 22 walks because
it could reuse counts between mutations. Both rebuilt layout twice during
offsetWidth.

Five uninstrumented pairs alternated the default and
`VOX_EAGER_LAYOUT_STABILIZATION_COUNT=1`, default first in odd pairs.
All ten launches on the frozen 1024×768 windowed 2× launch-to-PNG workload
matched the earlier Vox PNG hash. Browser and guard exits were zero.

| Counting | Times (ms) | Median ms | Median observed instructions | Replayed requests |
| --- | --- | ---: | ---: | --- |
| Deferred | 6876, 7412, 6967, 7225, 6338 | 6967 | 35,096,174,906 | 164, 164, 164, 164, 164 |
| Eager | 6734, 6946, 6809, 7063, 6962 | 6946 | 34,953,091,957 | 160, 164, 164, 164, 164 |

The default won one pair. Median time rose 0.3% and median observed
instructions rose 0.4%. One-minute load ranged from 98.9 to 138.5 on
18 logical CPUs. The reduction in counting walks did not establish a
page speedup.

The first 1× attempt stopped after Vox at 6963 ms and 34,306,348,478
observed instructions. It passed the text audit and differed by 62,776
pixels. The driver failed when the private compiled-js directory became
nonempty during removal. The following live run exited zero, but its
post-run check caught the driver edit, so that run is excluded from
validation. `e7b665ef8` retries only private profile deletion on ENOTEMPTY.
All six tests passed with
`/usr/bin/python3 tools/github_hydrated_render_test.py`.

A separate diagnostic pinned the updated driver and the same executable.
Vox took 6694 ms through audit and exit. Brave took 3203 ms through CDP
PNG delivery before audit and exit. Observed instruction lower bounds
were 33,693,333,456 and 21,851,884,970. Brave lacked a final root sample.
Both browsers exited zero and passed the text audit. Vox differed from
its original reference by 62,776 pixels and Brave by 76,857. Both attempts
had driver and guard exits of 1. Neither qualifies.

The fresh live visit under the updated pins recorded LibJS generation
888, 80 modules, zero persistent native cache hits, no JavaScriptCore
context and no reported script errors. The audit found 35 rows, latest
commit, README and 54 commit links. Browser and guard exited zero.
V 0.5.3 `4f0af06` passed the DOM stabilization tests with default GC
and `-gc none` and the container-query layout tests with `-gc none`.
The screenshot suite exited 1 with 8 of 11 passing. Differences remained
6,106 pixels for inline-node, 2,345 for ordered-list and 9,976 for
text-decorations. Local commands, pins, diagnostics, both attempts and
guard records are in `docs/performance/github-libjs-20261214-1726.json`.

### Native popover bindings in LibJS, December 14

`ddbd7856a` exposes the existing HTML popover implementation to LibJS.
It includes reflected state, show, hide, toggle, invoker targets and
actions, and ToggleEvent construction and delivery. GitHub tests for
`popover` on HTMLElement.prototype before wrapping selector methods.

The initial self profile attributed 94,569 calls apiece to the wrapper
and its selector rewrite helper. On the shared dirty 33-unit parallel
V `-prod` build with SHA-256
`3b6034b716f106f2c021b10e24a8c5683e6dc3e1554afd5eb7a63af4b427b36e`,
the control profile reported 48,869 calls each at
`pb-25305857c53068ff.js:223:57835` and `:285:323`. Neither appeared
in the default profile. The default recorded LibJS generation 1084,
zero persistent native cache hits and no JavaScriptCore context.
The offsetWidth read ran one pass in the default trace and two in the
control. Hydration timing can change this independently of the bindings.

Seven uninstrumented pairs alternated the default and
`VOX_DISABLE_LIBJS_POPOVERS=1` on that executable, default first in
odd pairs. All 14 fresh launches on the frozen 1024×768 windowed 2×
launch-to-PNG workload matched the earlier Vox PNG hash. Browser and
guard exits were zero.

| Bindings | Times (ms) | Median ms | Median observed instructions | Replayed requests |
| --- | --- | ---: | ---: | --- |
| Native | 3740, 3637, 3140, 3489, 3526, 3753, 6145 | 3637 | 33,625,013,648 | 159, 163, 159, 159, 159, 163, 164 |
| Disabled | 4269, 3743, 3377, 3582, 3779, 4647, 5785 | 3779 | 34,843,246,697 | 159, 163, 163, 159, 163, 163, 164 |

The default won six time pairs and regressed by 360 ms in the last.
Median time fell 3.8% and median observed instructions fell 3.5%.
One-minute load ranged from 17.7 to 20.5 on 18 logical CPUs. Request
counts varied and a shared production build overlapped the cohort.

The separate 1× diagnostic took 6059 ms for Vox through audit and exit
and 2932 ms for Brave through CDP PNG delivery before audit and exit.
Observed instruction lower bounds were 33,181,032,549 and 20,740,639,948.
Brave lacked a final root sample. Both browsers exited zero and passed
the text audit, but Vox differed from its original reference at 62,776
pixels and Brave at 76,857. Driver and guard exited 1. This pair cannot
qualify.

The executable changed during the subsequent live check, invalidating
that visit. A fresh live profile and HTTP cache on the new pinned parallel
production executable
`c2bdf7c8d27ae861f41fabd3b34ce2f5a5941ba1d44d5ea0a30bcbb51e8a65d5`
recorded LibJS generation 839, 80 modules, zero persistent native cache
hits, no JavaScriptCore context and no reported script errors. The audit
found 35 rows, latest commit, README and 54 commit links. Browser and
guard exited zero. V 0.5.3 `4f0af06` passed the LibJS DOM popover tests
with default GC and `-gc none`, and HTML popover tests with `-gc none`.
The screenshot suite exited 1 with 8 of 11 passing and the existing
inline-node, ordered-list and text-decorations differences. The live
audit covers loaded content, not interactive GitHub menu behavior.
Commands, profiles, pins and guard records are local in
`docs/performance/github-libjs-20261214-1740.json`.

### Map and Set iterator frames, December 14

`ab71dba62` lets LibJS step live keys and values without a native call
frame when the captured next method is the matching intrinsic. The
ordinary path handles deleted slots, entry pairs, custom methods, brand
mismatches and potential limit errors. The default diagnostic recorded
23,546 skipped frames across 65,045 direct iterator value steps, LibJS
generation 975, zero persistent native cache hits and no JavaScriptCore
context. The offsetWidth read needed two layout passes in this trace
and one in the control.

Seven uninstrumented pairs alternated the default and
`VOX_LIBJS_KEYED_ITERATOR_WITHOUT_FRAME=0`, default first in odd pairs.
The shared dirty V `-prod` executable used 33 parallel C units and
SHA-256 `76cd1d0fdcd6ab0cc8835e285ce3606b316172a119ad9ff5883335e93aec3647`.
All 14 fresh launches on the frozen 1024×768 windowed 2× launch-to-PNG
workload matched the earlier Vox PNG hash. Browser and guard exits
were zero.

| Iterator frames | Times (ms) | Median ms | Median observed instructions | Replayed requests |
| --- | --- | ---: | ---: | --- |
| Skipped when eligible | 2907, 3344, 2984, 2940, 2428, 2916, 3262 | 2940 | 33,348,667,513 | 159, 163, 159, 159, 159, 159, 159 |
| Always used | 3294, 3377, 3175, 3324, 3063, 2843, 3124 | 3175 | 33,323,428,753 | 159, 159, 159, 159, 159, 159, 159 |

The default won five time pairs and lost the last two. Median time fell
7.4% while median observed instructions rose 0.08%. One-minute load
ranged from 9.4 to 11.1 on 18 logical CPUs. Hydration variation and
the differing request count in pair two limit attribution.

The separate 1× diagnostic took 3733 ms for Vox through audit and exit
and 2380 ms for Brave through CDP PNG delivery before audit and exit.
Observed instruction lower bounds were 33,137,168,649 and 20,783,181,580.
Brave lacked a final root sample. Both browsers exited zero and passed
the text audit. Vox differed from its original reference by 62,776 pixels
and Brave by 76,857. Driver and guard exited 1. This pair cannot qualify.

The fresh live profile and HTTP cache recorded LibJS generation 876,
80 modules, zero persistent native cache hits, no JavaScriptCore context
and no reported script errors. The audit found 35 rows, latest commit,
README and 54 commit links. Browser and guard exited zero. V 0.5.3
`4f0af06` passed the Map suite under default GC, `-gc none`,
`-prealloc -gc none` and the disabled control with `-gc none`. The
iterator and Set suites passed with `-gc none`. The exact AST comparison
exited 1 with the existing classes.js mismatch and 99 of 100 passing.
The screenshot suite exited 1 with 8 of 11 passing and unchanged
inline-node, ordered-list and text-decorations differences. Local
commands, pins, measurements and guard records are in
`docs/performance/github-libjs-20261214-1751.json`.

### Single type selector experiment, December 14

Removed the shortcut in `3e7d4e93c` after both medians regressed. The
shared dirty parallel V `-prod` build used 33 C units and SHA-256
`0a7eff7fc400530ce1ca7559e7f567fd8b091ed07724190aa1f11696173c226a`.
A separate replay confirmed LibJS generation 1060 with zero persistent
cache hits and no JavaScriptCore context. The shortcut handled at least
16,384 element matches and 512 descendant checks. The offsetWidth read
took one layout pass in that trace and two in the disabled control.

Seven alternating pairs used the same frozen 1024×768 windowed 2×
launch-to-PNG workload, with the shortcut first in odd pairs and
`VOX_DISABLE_PLAIN_QUERY_TAGS=1` for controls. All 14 captures matched
the earlier 2× hash. Browser and guard exits were zero.

| Shortcut | Times (ms) | Median ms | Median observed instructions | Requests |
| --- | --- | ---: | ---: | --- |
| Enabled | 3596, 3044, 3735, 3333, 3114, 1974, 2253 | 3114 | 33,549,170,182 | 163, 159, 163, 159, 159, 159, 159 |
| Disabled | 2960, 2789, 3508, 3005, 3113, 2738, 2392 | 2960 | 33,096,590,055 | 159 in every run |

The shortcut won only the last two pairs. Host load ranged from 12.4
to 14.7 on 18 logical CPUs. Request and layout variation limit attribution.

The separate 1× diagnostic with the shortcut took 3014 ms for Vox through
audit and exit and 2221 ms for Brave through CDP PNG delivery before
audit and exit. Observed instruction lower bounds were 31,651,809,676
and 21,212,164,241. Brave lacked a final root sample. Both passed content
checks and exited zero. The original references differed by 62,776 pixels
for Vox and 76,859 for Brave. Driver and guard exited 1, invalidating
the comparison.

The live candidate used a fresh profile and HTTP cache. LibJS generation
879 loaded 80 modules with zero persistent native cache hits, no
JavaScriptCore context and no reported errors. The audit found 35 rows,
54 commit links, latest commit and README. Browser and guard exited zero.
The smoke suite exited 1 with 8 of 11 passing and the same three failures
as above. These browser checks predate removal of the shortcut.

V 0.5.3 `4f0af06` passed the DOM query tests in both GC modes before
and after removal. The candidate also passed the document plan and
LibJS DOM selector suites with `-gc none`. The first rollback test
omitted the browser selector hook and failed on SVG wildcard namespace
matching. Installing that hook explicitly fixed the test setup.
Commands, pins, all attempts and exits are local in
`docs/performance/github-libjs-20261214-1759.json`.

### RegExp replacement capture storage, December 14

`45a0ba7c9` uses a local buffer for the match and up to three capture
groups. Larger matches keep the original allocation. Inspection of the
V 0.5.3 `4f0af06` production C showed that slicing a fixed array copied
it, and taking the address of its first element also caused a heap copy.
The final code borrows the array directly during synchronous execution.
The production C check showed local storage without either copy.

The first replay setup lacked response bodies and exited 1 before browser
launch. Restoring the archived bodies enabled the verified replay. A
separate profile counted 32,872 Symbol.replace calls. On the candidate,
a diagnostic counted 44,856 intrinsic exec attempts using local bounds
(33,715 without groups, 3,781 with one, 7,360 with two). The control
recorded zero. Both traces had one offsetWidth layout pass. LibJS
generation 1064 recorded zero persistent cache hits and no JavaScriptCore
context.

Seven alternating pairs used the frozen 1024×768 windowed 2×
launch-to-PNG workload with fresh profiles, default first in odd pairs.
The shared dirty V `-prod` binary used 33 parallel C units and SHA-256
`bb77fc4f228d9cdedc60328922492674e463bb9fb12fb117f4ebaf4b8b4d65da`.
The control set `VOX_LIBJS_BORROW_REPLACE_SLOTS=0`. All 14 PNGs matched
the earlier 2× hash. Browser and guard exits were zero.

| Bounds | Times (ms) | Median ms | Median observed instructions | Replayed requests |
| --- | --- | ---: | ---: | --- |
| Local when eligible | 3273, 3510, 3163, 3278, 3589, 3187, 2792 | 3273 | 33,813,110,292 | 159, 163, 159, 159, 159, 159, 159 |
| Allocated | 3603, 3892, 2949, 3142, 3261, 3760, 3153 | 3261 | 33,870,818,543 | 159, 163, 159, 163, 159, 163, 159 |

The default won four pairs. Median time rose 0.36% and median observed
instructions fell 0.17%. Load ranged from 11.5 to 12.8 on 18 logical
CPUs. The spread and request variation leave timing inconclusive.

The separate 1× diagnostic took 3812 ms for Vox through audit and exit
and 2259 ms for Brave through CDP PNG delivery before audit and exit.
Observed instruction lower bounds were 33,306,177,295 and 20,703,218,135.
Brave lacked a final root sample. Both exited zero and passed the text
audit. The unchanged references differed by 62,776 pixels for Vox and
76,857 for Brave. Driver and guard exited 1. This comparison fails.

Live GitHub with a fresh profile and HTTP cache used LibJS generation
872 with 80 modules, zero persistent native cache hits, no JavaScriptCore
context and no reported errors. The audit found 35 rows, 54 commit links,
latest commit and README. Browser and guard exited zero.

The replacement result suite passed with default GC, `-gc none`,
`-prealloc -gc none` and the disabled control with `-gc none`. The AST
corpus run during development exited 1 with 99 of 100 passing and the
existing classes.js mismatch. The screenshot suite exited 1 with 8 of
11 passing and unchanged inline-node, ordered-list and text-decorations
differences. Commands, pins, guard reports and measurements are local
in `docs/performance/github-libjs-20261214-1810.json`.

### Arena root address bounds, December 14

A separate 1 ms sample of the previous production build found 227
top-of-stack samples in GC_mark_from and 137 in the vector arena marker.
`45fba01be` intersects Boehm's plausible addresses with the bounds of
current heap sections during nonincremental marking. It keeps all
interior bytes and refreshes the bounds on every scan. Collection
thresholds and scheduling are unchanged.

The candidate trace recorded eight scans. The first reduced the address
span from 1,370,934,636 to 1,233,747,968 bytes. After scattered heap
growth, the last reduced it from 477,246,351,813 to 476,999,581,696.
These spans include holes and do not measure allocated memory or bytes
scanned. The trace used LibJS generation 994 with no JavaScriptCore
context or persistent native cache hits. The offsetWidth read took one
layout pass in this trace and two in the control.

Seven alternating pairs used the original frozen windowed 1024×768
2× launch-to-PNG workload, default first in odd pairs and
`VOX_JS_HEAP_BOUND_ARENA_SCAN=0` for controls. The shared dirty V
`-prod` build used 33 parallel C units and SHA-256
`067fc7b554a12cb9e4f356b35dc06671c3649ebec887237d77ebf56c2acc9fcb`.
All 14 fresh launches matched the earlier 2× hash and all browser and
guard exits were zero.

| Bounds | Times (ms) | Median ms | Median observed instructions | Requests |
| --- | --- | ---: | ---: | --- |
| Current sections | 2941, 3178, 3292, 3206, 3123, 2604, 2836 | 3123 | 33,349,323,914 | 159 each |
| Original | 2760, 3342, 3269, 3614, 3001, 3538, 2916 | 3269 | 33,417,602,202 | 159, 163, 159, 163, 159, 163, 159 |

The default won pairs 2, 4, 6 and 7. Median time fell 4.45% and
median observed instructions fell 0.20%. The three controls with extra
requests all ran first and lost. The other four pairs favored the
control three times. Request and layout differences limit attribution.
One-minute load ranged from 9.7 to 11.4 on 18 logical CPUs during a
shared build.

The separate 1× pair took 4764 ms for Vox through audit and exit and
3027 ms for Brave through CDP PNG delivery before audit and exit.
Observed instruction lower bounds were 33,404,260,388 and 21,133,611,195.
Brave lacked a final root sample. Both passed the content audit and
exited zero. The original references differed by 62,776 pixels for Vox
and 76,857 for Brave. Driver and guard exited 1. This pair cannot qualify.

Live GitHub with a fresh profile and HTTP cache used LibJS generation
894, 80 modules, zero persistent native cache hits, no JavaScriptCore
context and no reported errors. The audit found 35 rows, 54 commit
links, latest commit and README. Browser and guard exited zero.

The initial stock V 0.5.3 `4f0af06` run did not exercise the production
allocator. An explicit ownership assertion exposed this even with the
runtime module path set. Using the production V 0.5.3 compiler
`89f6c0ff7a4c65d4e0f919288d804b5b643cbada3233afc2ef118f35c3b8cf5a`
and its prepared runtime with `-prealloc -gc none -d vox_js_heap`,
the root suite passed with default bounds, original bounds and serial
marking. Scope and trigger suites passed with default bounds. The first
screenshot run was invalidated by a new executable after the live checks.
The pinned rerun with parallel production executable
`9032954b34b1f54bc6462ecbbf01fcee703d5c55cb4757789a6bf84f737090b4`
exited 1 with 8 of 11 passing. The unchanged differences were 6,106
pixels for inline-node, 2,345 for ordered-list and 9,976 for
text-decorations. Commands, input hashes, timings, diagnostic summaries
and guard exits are local in
`docs/performance/github-libjs-20261214-1820.json`.

### ARM64 vector heap section checks, December 14

`8915a7bfb` checks eight candidate addresses at once against a table
of occupied 64 MiB buckets folded modulo 4 GiB. Surviving addresses
still undergo normal validation. During incremental marking the table
admits all lanes. `bff9e9cea` shares the input vectors between this
lookup and the bounds check. Both revisions passed the heap root suite
under default, disabled-filter and single-marker configurations plus
the scope and trigger suites using the production preallocation runtime
and compiler pinned in the previous section.

The first shared dirty parallel production build (V `-prod`, 33 C units)
had SHA-256
`9bed0fa3dcd2e9eb598fe2fe43d68583cc5ccd42eb27432d987db8f9a0ec952e`.
At 2600 ms the diagnostic recorded 9,843,827 individual section
rejections over 1,517,056,312 vector root bytes with filtering and
23,166,879 over 1,504,382,216 without. These are cumulative snapshots
during separate loads. Both traces had one offsetWidth pass. The
candidate recorded LibJS generation 1009 without a JavaScriptCore
context or persistent native cache hits.

The frozen windowed 1024×768 2× launch-to-PNG runs used seven alternating
pairs per build, default first in odd pairs. Each control disabled the
filter on the same executable. The first used `VOX_JS_HEAP_VECTOR_SECTIONS=0`.

| First version | Times (ms) | Median ms | Median observed instructions | Requests |
| --- | --- | ---: | ---: | --- |
| Enabled | 3060, 2983, 2913, 2854, 2821, 3488, 2782 | 2913 | 33,031,294,437 | 163 in pair 6, otherwise 159 |
| Disabled | 3399, 3047, 2726, 2817, 2787, 2765, 2951 | 2817 | 33,386,857,462 | 163 in pair 1, otherwise 159 |

The first version won pairs 1, 2 and 7. Median time rose 3.4% and
median observed instructions fell 1.1%. Load ranged from 9.0 to 12.7
on 18 logical CPUs. The separate 1× diagnostic took 3762 ms for Vox
through audit and exit and 2381 ms for Brave through CDP delivery
before audit and exit. Observed instruction lower bounds were
32,576,588,222 and 20,675,540,301. Live LibJS generation was 876.

The second shared dirty parallel production build (V `-prod`, 33 C
units) had SHA-256
`67523ea2d547956d031f12b314391f59974f003210c58828a42d64ce568b9450`.
The control used `VOX_JS_HEAP_VECTOR_SECTION_LANES=0`. At 2600 ms the
same diagnostic recorded 13,329,124 individual rejections over
1,503,800,768 vector root bytes with filtering and 21,719,101 over
1,429,730,416 without. Both traces had one offsetWidth pass. The
candidate recorded LibJS generation 1003 with no JavaScriptCore
context or persistent native cache hits.

| Shared loads | Times (ms) | Median ms | Median observed instructions | Requests |
| --- | --- | ---: | ---: | --- |
| Enabled | 2631, 2642, 2771, 2507, 2624, 2821, 2537 | 2631 | 32,941,258,823 | 159 each |
| Disabled | 2376, 2329, 2949, 2704, 2834, 2847, 2301 | 2704 | 33,600,076,982 | 159 each |

The default won pairs 3 through 6 and lost 1, 2 and 7. Median time
fell 2.7% and median observed instructions fell 2.0%. The variation
across controls limits attribution. One-minute load ranged from 8.8
to 10.7 on 18 logical CPUs. All 28 Vox captures across both experiments
matched the prior 2× image hash. All paired Vox browser and guard exits
were zero. Other shared changes separate the builds, so only compare
each version against its own control.

The revised 1× diagnostic took 3641 ms for Vox and 2413 ms for Brave
at the same respective endpoints as the first version. Observed
instruction lower bounds were 31,237,827,217 and 21,482,746,426.
Both diagnostics lacked final Brave root samples. The browsers exited
zero and passed the content audit in each pair, but the original
references differed by 62,776 pixels for Vox and 76,857 for Brave
both times. Driver and guard exited 1 in both comparisons. Neither
pair qualifies.

The revised live run recorded LibJS generation 880. Both live runs
used fresh profiles and HTTP caches and recorded 80 modules, zero
persistent native cache hits, no JavaScriptCore context and no reported
errors. Both found 35 rows, 54 commit links, latest commit and README.
Browser and guard exits were zero. Both screenshot suites exited 1
with 8 of 11 passing and unchanged differences for inline-node,
ordered-list and text-decorations. Commands, pins, diagnostic counters,
measurements and guard reports are local in
`docs/performance/github-libjs-20261214-1828.json` and
`docs/performance/github-libjs-20261214-1833.json`.

### Grouped UTF-16 checks, December 14

An executable change invalidated the first sample setup before launch.
After repinning, a 1 ms sample found seven array accessor samples under
the direct ASCII conversion. The V 0.5.3 `4f0af06` production C showed
`array_get` calls in both element loops. `fce99898d` checks eight units
at a time, checks the tail and narrows directly into owned storage.
Both loops now compile to direct loads. Wide inputs retain the existing
Unicode and WTF-8 paths.

The shared dirty V `-prod` build used 33 parallel C units and SHA-256
`2c63266a2d370fdc29c8e30ae569a2c25231d9e881e46ef17b9cfa15fdb49a7a`.
Separate diagnostics confirmed each implementation on a 79-unit string.
Both traces had one offsetWidth layout pass. The candidate recorded
LibJS generation 1019 with no JavaScriptCore context and zero persistent
native cache hits.

Seven alternating pairs used the frozen windowed 1024×768 2×
launch-to-PNG workload, default first in odd pairs and
`VOX_LIBJS_SCALAR_ASCII_CONVERSION=1` for controls. All 14 fresh runs
matched the earlier 2× hash. Browser and guard exits were zero.

| Conversion | Times (ms) | Median ms | Median observed instructions | Requests |
| --- | --- | ---: | ---: | --- |
| Grouped | 3419, 3286, 3402, 3132, 3382, 3032, 2783 | 3286 | 32,881,778,633 | 159 each |
| Scalar | 3249, 3450, 3497, 3133, 3604, 3306, 2841 | 3306 | 32,949,180,271 | 163 in pair 3, otherwise 159 |

The default lost pair 1 and won the other six. Median time fell 0.61%
and median observed instructions fell 0.20%. The timing spread and
different request counts limit attribution. Load ranged from 11.0 to
12.9 on 18 logical CPUs.

The separate 1× diagnostic took 3988 ms for Vox through audit and exit
and 2545 ms for Brave through CDP PNG delivery before audit and exit.
Observed instruction lower bounds were 31,972,582,906 and 20,896,197,834.
Brave lacked a final root sample. Both exited zero and passed content
checks. The unchanged references differed by 62,776 pixels for Vox and
76,857 for Brave. Driver and guard exited 1. This pair cannot qualify.

Live GitHub with a fresh profile and HTTP cache recorded LibJS generation
876, 80 modules, zero persistent native cache hits, no JavaScriptCore
context and no reported errors. The audit found 35 rows, latest commit,
README and 54 commit links. Browser and guard exited zero. The ASCII
suite passed with default GC, `-gc none`, `-prealloc -gc none` and the
scalar control with `-gc none`. The AST corpus exited 1 with 99 of 100
passing and the existing classes.js mismatch. The screenshot suite
exited 1 with 8 of 11 passing and the same three differences as above.
Local commands, pins, diagnostic summaries, timings and exits are in
`docs/performance/github-libjs-20261214-1840.json`.

### Indexed descendant queries, December 14

`6713958ba` probes a connected ID subtree for static CSS queries such
as `:has(#row a[href])`. The complete selector must match with the
original anchor and scope. Misses keep the general search, including
duplicate IDs. Style involvement tracking retains its traversal order.

The production diagnostic recorded at least 32 positive probes with
the usual readiness query. A separate five-second replay omitting that
query recorded zero, reached LibJS generation 1063, and produced the
same Vox PNG. It ran concurrently with live verification and supplies
no timing comparison. The evidence places this work in the readiness
check. It gives no evidence of faster ordinary browsing.

The shared dirty parallel production binary (V `-prod`, 33 units) had
SHA-256 `04d9f7b8b37677f859f19ffa06f15852bd93d79fbcf56ea0c57f51e1b17e2e42`.
The candidate diagnostic reached LibJS generation 1024. Both traces had
one offsetWidth layout pass. Seven pairs used the original windowed
1024×768 frozen 2× launch-to-PNG workload with the full readiness query.
The default ran first in odd pairs. The control used
`VOX_RETAIN_FULL_HAS_ID_WALK=1`.

| ID probe | Times (ms) | Median ms | Median observed instructions | Requests |
| --- | --- | ---: | ---: | --- |
| Enabled | 3382, 2743, 2604, 2906, 2858, 3402, 3434 | 2906 | 32,963,120,354 | 163 in pairs 6 and 7, otherwise 159 |
| Disabled | 2934, 2944, 2911, 3061, 2737, 3141, 2992 | 2944 | 32,554,450,983 | 163 in pair 6, otherwise 159 |

The default won only pairs 2 through 4. Median time fell 1.3% while
observed instructions rose 1.3%. Load ranged from 9.0 to 9.5 on 18
logical CPUs. All 14 fresh captures matched the prior Vox hash and
browser and guard exits were zero. Timing is inconclusive.

The separate 1× diagnostic took 5083 ms for Vox through audit and exit
and 2888 ms for Brave through CDP delivery before audit and exit.
Observed instruction lower bounds were 32,683,608,576 and 20,921,077,297.
Brave lacked a final root sample. Both passed content checks and exited
zero. Original pixel differences were 62,776 for Vox and 76,857 for
Brave. Driver and guard exited 1, invalidating the comparison.

The live check with fresh profile and HTTP cache recorded LibJS
generation 928, 80 modules, 35 rows, 54 commit links, latest commit,
README and no reported errors. Both replay diagnostics and the live
run used LibJS without JavaScriptCore or persistent cache hits.
Live browser and guard exited zero. V 0.5.3 `4f0af06` passed the
static descendant suite with default GC, `-gc none` and the disabled
control with `-gc none`, plus DOM queries with `-gc none`. The smoke
suite exited 1 with 8 of 11 passing and unchanged inline-node,
ordered-list and text-decorations differences. Commands, hashes,
measurements and guard reports are local in
`docs/performance/github-libjs-20261214-1849.json`.

### Deferred HTML attribute case checks, December 14

Rejected `8efa64143` after five timing losses. The candidate checked
whether an unqualified attribute needed a value comparison before
looking up HTML case sensitivity. Diagnostics recorded at least 262,144
skips with the usual readiness query and also in a separate five-second
replay without that query. The latter matched the prior Vox image and
ran concurrently with live verification. Neither trace supplies timing
credit. The candidate diagnostics recorded LibJS generations 1030 and
1200 respectively. The candidate and control layout traces each had
one offsetWidth pass.

The shared dirty V `-prod` executable used 33 parallel C units and SHA-256
`acf3f30705e5b4daea1407da4ccd36e68cf09cfb04e232c55a0ba5d0afb23847`.
Seven fresh alternating pairs used the same frozen windowed 1024×768 2×
launch-to-PNG protocol, default first in odd pairs. Controls set
`VOX_EAGER_ATTRIBUTE_CASE=1`. All images matched the prior 2× hash.
All Vox browsers and the paired driver and guard exited zero.

| Case lookup | Times (ms) | Median ms | Median observed instructions | Requests |
| --- | --- | ---: | ---: | --- |
| Deferred | 3045, 2917, 2467, 3138, 2779, 3413, 2958 | 2958 | 32,488,645,281 | 163 in pair 4, otherwise 159 |
| Original | 2767, 2740, 2793, 2592, 2692, 3344, 3060 | 2767 | 32,562,952,664 | 163 in pair 7, otherwise 159 |

The candidate won pairs 3 and 7. Median time rose 6.9% and median
observed instructions fell 0.23%. Host load ranged from 10.8 to 12.5
on 18 logical CPUs. Request counts and timing spread limit attribution.

The separate 1× diagnostic took 3445 ms for Vox through audit and exit
and 2269 ms for Brave through CDP PNG delivery before audit and exit.
Observed instruction lower bounds were 32,814,407,824 and 20,752,789,769.
Brave lacked a final root sample. Both passed content checks and exited
zero. Original pixel differences were 62,776 for Vox and 76,857 for Brave.
Driver and guard exited 1. This pair cannot qualify.

The fresh live profile and HTTP cache recorded LibJS generation 874
with 80 modules, 35 rows, 54 commit links, latest commit, README and
zero reported errors. The live and candidate diagnostic runs had no
JavaScriptCore context or persistent cache hits. Live browser and guard
exited zero. These browser results predate the rollback.

The screenshot suite exited 1 with the same three failures as above.
V 0.5.3 `4f0af06` passed the HTML attribute case suite with default
GC and `-gc none` before and after restoration, plus the original-order
control with `-gc none`. Local browser commands, pins, counters and exits
are in `docs/performance/github-libjs-20261214-1855.json`. Focused
test commands and exits are in the preceding 1849 receipt.

### Short LibJS tokens, December 14

`023ac2387` recognizes unambiguous single-unit punctuation and ASCII
identifiers outside templates before general lexing. Escaped or Unicode
tails and possible regular expression flags stay on the general path.
The regression test compares lookahead, source ranges, line positions,
trivia and lexer state against the general scanner.

An isolated V 0.5.3 `4f0af06` production diagnostic (`-prod -gc none`)
alternated seven pairs of scans on the archived react-core, pb and
code-view scripts in one process. Each scan started new lexers on the
same predecoded UTF-16 buffers, calling lex_token or lex_general_token
until EOF without parser feedback. All 14 scans returned 751,787 tokens
and the same rolling checksum of type, length and start. The shortcut
won all seven pairs. Median time fell from 12.223 to 10.307 ms and
median thread instructions from 192,065,135 to 145,609,265. The guard
and test exited zero. This isolates scanning and excludes parsing,
compilation and execution. The script hashes verified before and after
the runs, with a delimiter correction to the checksum command.

The shared dirty parallel production binary (V `-prod`, 33 units) had
SHA-256 `a7c1068581b9a35ccb5b94dbc3be55e02f590d3cb050c7c7402a711912182414`.
A separate replay logged 112 short tokens at offsets below 32 including
10 identifiers, versus zero in the disabled control. It recorded LibJS
generation 1012, no JavaScriptCore context and zero persistent native
cache hits. The offsetWidth read ran two layout passes with the shortcut
and one without.

Seven alternating fresh pairs used the frozen 1024×768 windowed 2×
launch-to-PNG workload, default first in odd pairs. The control used
`VOX_LIBJS_GENERAL_TOKEN_SCAN=1`. All 14 PNGs matched the prior 2×
hash. Browser and guard exits were zero.

| Lexer | Times (ms) | Median ms | Median observed instructions | Replayed requests |
| --- | --- | ---: | ---: | --- |
| Short tokens | 3338, 3008, 2702, 2659, 3008, 2781, 3101 | 3008 | 32,857,115,596 | 163 in pair 1, otherwise 159 |
| General | 3242, 3082, 2850, 2667, 2688, 3376, 2575 | 2850 | 33,103,832,483 | 163 in pairs 6 and 7, otherwise 159 |

The default won pairs 2, 3, 4 and 6. Median time rose 5.5% and median
observed instructions fell 0.75%. Load ranged from 10.7 to 11.7 on
18 logical CPUs. Request counts and layout variation limit attribution.
The isolated lexer improvement does not establish faster page rendering.

The separate 1× diagnostic took 3801 ms for Vox through audit and exit
and 2394 ms for Brave through CDP PNG delivery before audit and exit.
Observed instruction lower bounds were 32,043,642,979 and 20,789,519,948.
Brave lacked a final root sample. Both passed content checks and exited
zero. The unchanged references differed by 62,776 pixels for Vox and
76,857 for Brave. Driver and guard exited 1, invalidating the comparison.

Live GitHub used a fresh profile and HTTP cache. LibJS generation 876
loaded 80 modules with no JavaScriptCore context, persistent cache hits
or reported errors. The audit found 35 rows, 54 commit links, latest
commit and README. Browser and guard exited zero. The lookahead suite
passed with default GC, `-gc none`, `-prealloc -gc none` and the disabled
control with `-gc none`. Identifier and keyword suites passed with
`-gc none`. The AST comparison exited 1 with the existing classes.js
mismatch and 99 of 100 passing. The screenshot suite exited 1 with the
same three failures and 8 of 11 passing. Local commands, hashes,
measurements and exits are in
`docs/performance/github-libjs-20261214-1903.json`.

### 2026-12-14 19:11 MSK — layout invalidation cleanup

The production build included the working changes committed as
`f623b9e69` on a dirty checkout at `a041edecd`. V 0.5.3 4f0af06 used
`-prod -parallel-cc` with 33 units. Executable SHA-256 was
`4950fd30afdea9d7efe126759a0955618133113538c8ce3f115aba77bc51a3bb`.
Separate diagnostic loads spent 797 µs in 19 specialized walks and
995 µs in 19 generic walks. Each trace had one offsetWidth pass. The
default recorded LibJS generation 1034 without a JavaScriptCore context
or persistent cache hits.

Seven alternating pairs used the same frozen 1024×768 windowed 2×
launch-to-PNG workload and fresh profiles. The default ran first in odd
pairs. The control used `VOX_RETAIN_LAYOUT_FLAG_WALK=1`. All 14 PNGs
matched the previous 2× hash. Browser and guard exits were zero.

| Walk | Times (ms) | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Specialized | 2443, 2963, 3066, 3147, 3124, 3080, 2851 | 3066 | 32,575,057,709 |
| Generic | 2935, 2774, 3101, 3144, 2844, 3242, 2919 | 2935 | 32,604,465,991 |

The default won pairs 1, 3, 6 and 7. Median time increased 4.5% and
observed instructions fell 0.09%. Pair 5 replayed 163 requests for the
default and all other trials replayed 159. Load ranged from 11.0 to 11.6
on 18 logical CPUs with concurrent compilation. The cleanup time was
too small to explain the page timing variation.

The separate 1× diagnostic took 3864 ms for Vox through audit and exit
and 2451 ms for Brave through CDP PNG delivery before audit and exit.
Observed process-tree lower bounds were 32,452,222,623 and 21,366,602,296
instructions with one and three missing final samples respectively,
including Brave's root. Both browsers passed content checks and exited
zero. Vox differed from its reference by 62,776 pixels and Brave by
76,857. Driver and guard exited 1. This invalidates acceptance.

Live GitHub with a fresh profile and HTTP cache ran LibJS generation
878 with 80 modules, zero persistent cache hits, no JavaScriptCore context
and no reported errors. The audit found 35 rows, 54 commit links, latest
commit and README. Browser and guard exited zero. The focused DOM test
passed with default GC and `-gc none`. With `-gc none` the layout bridge
suite exited 1 on both paths with the same accessible-name assertion
at line 176 and missing target style at line 429.

The shared executable changed during the subsequent smoke suite. Its
result was discarded. The pinned rerun on
`c411d0dd96fa449bc58682469958ab629aeaf3c4d8de5eaa77b42d642d348968`
exited 1 with 8 of 11 passing. The existing inline-node, ordered-list
and text-decorations differences were 6106, 2345 and 9976 pixels.
Only 28 of the 62,776 GitHub Vox differences were in the first 192
rows of pixels. The original references and thresholds remain unchanged.
Local commands, receipts and measurements are in
`docs/performance/github-libjs-20261214-1911.json`.

### 2026-12-14 19:19 MSK — LibJS ASCII names

`c0ad2a07a` extends the one-letter path to full ASCII identifiers
and keywords. A Unicode or escaped continuation leaves the original
position available to the general scanner. V 0.5.3 4f0af06 passed the
lookahead differential suite with default GC, `-gc none`, preallocation
with `-gc none` and the single-letter control with `-gc none`. Identifier
and keyword tests passed with `-gc none`. Both AST corpus runs exited 1
with 99/100 passing. All 100 actual files had identical hashes between
runs, including the existing classes.js mismatch.

Seven alternating pairs used the same three pinned scripts as the
short-token diagnostic, with the previous dispatcher and the new one
in a single `-prod -gc none` test. The two paths shared the identifier
tail helper. All 14 scans without parser feedback returned 751,787
tokens and checksum 13240975761354465641. Median time fell 7.8% from
12.428 to 11.459 ms and median observed instructions fell from
147,343,783 to 136,124,038. The test and guard exited zero.

The production executable from a dirty checkout at `c0ad2a07a` used
33 parallel C units and V `-prod`. Its SHA-256 was
`a5e615fc4ac9a586f17d6506bbf1ef8af3387ebc3938ca0f33b75655fdeb5c38`.
Separate instrumented launches logged 176 multicharacter shortcuts
within the first 32 code units of sources and zero with
`VOX_LIBJS_SINGLE_NAME_SCAN=1`. Both had one offsetWidth layout pass.
The default recorded LibJS generation 981, zero persistent native cache
hits and no JavaScriptCore context. Among completed main-thread stages,
JavaScript execution and bindings accounted for 6.67 billion observed
instructions excluding nested stages, followed by flow layout at 2.14
billion and LibJS source preparation at 1.84 billion. One stage remained
open at the end of each trace.

Seven alternating fresh pairs used the same frozen 1024×768 windowed
2× launch-to-PNG workload. The default ran first in odd pairs.
All 14 trials replayed 159 requests and matched the previous 2× PNG
hash. Browser and guard exits were zero.

| Lexer | Times (ms) | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| ASCII names | 1894, 2270, 2399, 2292, 2410, 2335, 2529 | 2335 | 33,007,199,120 |
| Single letter | 1934, 2328, 2393, 2265, 2664, 2683, 2340 | 2340 | 32,776,517,049 |

The default won pairs 1, 2, 5 and 6. Median time fell 0.22% and observed
instructions rose 0.70%. One-minute load fell from 9.8 to 7.6 on 18
logical CPUs. The variation exceeds the median timing difference.
The isolated lexer gain does not establish a full-page speedup.

In the separate 1× diagnostic Vox took 3155 ms through audit and exit.
Brave took 2371 ms through CDP PNG delivery before audit and exit.
Both passed content checks and exited zero. Observed process-tree
instruction lower bounds were 31,316,650,788 and 21,246,070,438 with
one and two missing final samples respectively, including Brave's root.
Vox differed from its unchanged reference by 62,776 pixels and Brave by
76,857. Driver and guard exited 1, invalidating acceptance.

Live GitHub with a fresh profile and HTTP cache ran LibJS generation
872 with 80 modules, zero persistent native cache hits, no JavaScriptCore
context and no reported errors. The audit found 35 rows, 54 commit links,
latest commit and README. Browser and guard exited zero. The smoke suite
exited 1 with 8 of 11 passing and the previous inline-node, ordered-list
and text-decorations differences unchanged. Local commands, measurements,
hashes and exits are in `docs/performance/github-libjs-20261214-1919.json`.

### 2026-12-14 19:29 MSK — literal RegExp replacements

A separate frozen GitHub profile on executable
`23fb50d73e4a5e125b904dacd6140444fd89227b21b64f2d40aff0dbe380f1bd`
counted 41,033 Symbol.replace calls. It recorded LibJS generation 1084,
no JavaScriptCore context and zero persistent native cache hits.
`23c87b130` retains UTF-16 match offsets and a capture count for built-in
matches without named groups when the replacement is literal. The
capture count preserves the execution budget after all exec calls.
The control uses `VOX_LIBJS_MATERIALIZE_LITERAL_MATCHES=1`.

V 0.5.3 4f0af06 ran the result and replacement suites with default GC
and `-gc none`. The result suite also passed with preallocation and the
control separately under `-gc none`. The first expanded budget helper
failed to compile before its missing-message handling was corrected.
The AST run exited 1 with 99/100 passing. All 100 output hashes matched
the preceding run, including the existing classes.js mismatch.

Seven alternating pairs used one pinned `-prod -gc none` binary in fresh
processes. Each timed VM run replaced `/(a)(b)?/g` with `xy` in
`abc a ab` 10,000 times and verified a total length of 90,000. Parsing
was outside the interval. All tests and guards exited zero.

| Results | Times (ms) | Median ms | Median thread instructions |
| --- | --- | ---: | ---: |
| Offsets | 16.604, 17.003, 15.311, 15.075, 14.466, 14.423, 15.201 | 15.201 | 290,915,771 |
| Captures | 19.962, 20.090, 18.218, 19.084, 17.554, 17.499, 17.881 | 18.218 | 379,892,257 |

Offsets won all seven pairs. Median time fell 16.6% and instructions
fell 23.4% on this isolated workload during concurrent compilation.

The subsequent browser measurements pinned the production build from
a dirty checkout at `03b227307` with V `-prod`, 33 parallel C units
and executable SHA-256
`5a10cba16ca2ac851789c441530f8776e8f4e01c589f0c7a2a86a6e988b8ad3b`.
A separate replay recorded LibJS generation 940, no JavaScriptCore
context and zero persistent native cache hits. The trace recorded
15,663 offset results, all without capture groups. The control recorded
zero. The offsetWidth read triggered two layout passes in the default
trace and one in the control.

A second isolated test used `/ab?/g` to omit captures, with the same
input, output assertion, compiler mode and alternating process order.
Offsets won all seven pairs while the smoke suite and production build
were running. Time fell across both series. Median time fell 18.9%
and median thread instructions fell 16.9%. Test and guard exited zero.

| Results | Times (ms) | Median ms | Median thread instructions |
| --- | --- | ---: | ---: |
| Offsets | 15.110, 14.838, 13.514, 13.617, 13.259, 12.371, 11.185 | 13.514 | 241,139,320 |
| Captures | 19.020, 18.842, 17.403, 16.666, 16.410, 15.278, 13.936 | 16.666 | 290,261,463 |

Seven alternating pairs used the frozen GitHub 1024×768 windowed 2×
launch-to-PNG workload with fresh profiles and the default first in odd
pairs. All 14 PNGs matched the previous 2× hash. Browser and guard
exits were zero.

| Results | Times (ms) | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Offsets | 2563, 2744, 2534, 2890, 3037, 3015, 2217 | 2744 | 32,588,532,511 |
| Captures | 2817, 2838, 2820, 2800, 2962, 3501, 2284 | 2820 | 32,670,915,928 |

Offsets won pairs 1, 2, 3, 6 and 7. Median time fell 2.7% and observed
instructions fell 0.25%. The default replayed 163 requests in pair 5.
All other trials replayed 159. Load ranged from 11.2 to 12.5 on
18 logical CPUs. Timing variation, request counts and layout variability
limit attribution of the full-page difference.

The separate 1× diagnostic took 3310 ms for Vox through audit and exit
and 2183 ms for Brave through CDP PNG delivery before audit and exit.
Observed process-tree lower bounds were 30,995,775,737 and
20,829,292,842 instructions with one missing final sample each,
including Brave's root. Both passed content checks and exited zero.
Vox differed from its unchanged reference by 62,776 pixels and Brave
by 76,859. Driver and guard exited 1, invalidating acceptance.

Live GitHub with a fresh profile and HTTP cache ran LibJS generation
875 with 80 modules, zero persistent native cache hits, no JavaScriptCore
context and no reported errors. The audit found 35 rows, 54 commit links,
latest commit and README. Browser and guard exited zero.
The smoke suite exited 1 with 8 of 11 passing. The inline-node,
ordered-list and text-decorations pixel differences were unchanged.
Local commands, measurements, hashes and exits are in
`docs/performance/github-libjs-20261214-1929.json`.

### 2026-12-14 19:39 MSK — LibJS Object.is

`f5b96adc1` invokes SameValue directly for two arguments to the intrinsic
Object.is after checking the native and interpreter stack limits. Other
functions, arities, internal overrides and native function profiles retain
the normal frame. The control sets `VOX_LIBJS_FRAME_OBJECT_IS=1`.

The isolated VM test ran 30,000 iterations of object identity, integer
equality and opposite signed zeros through an alias of Object.is. Each
fresh process verified 30,000 successful iterations. Timing excluded
parsing. Seven alternating pairs used one pinned V 0.5.3 4f0af06
`-prod -gc none` executable with direct calls first in odd pairs.

| Dispatch | Times (ms) | Median ms | Median thread instructions |
| --- | --- | ---: | ---: |
| Direct | 14.443, 14.549, 13.647, 12.664, 13.027, 11.563, 11.176 | 13.027 | 222,836,522 |
| Frame | 16.891, 16.325, 17.018, 15.880, 14.898, 13.395, 13.401 | 15.880 | 256,375,062 |

Direct calls won all seven pairs. Median time fell 18.0% and median
instructions fell 13.1%. Both series ran during concurrent compilation
and became faster over time. Test and guard exited zero.

The direct Object.is suite passed with default GC, `-gc none`, the
frame control with `-gc none` and preallocation with `-gc none`. The
Object constructor suite panicked in ToObject with either dispatch.
A diagnostic passed all eight inputs in JavaScript and isolated the
invalid value to the V test's inline optional BigInt argument.
`578f145d5` unwraps it explicitly. The full constructor suite then
passed with default GC, `-gc none` and `-prod -gc none`. The AST driver
exited 1 with the existing classes.js mismatch and 99/100 passing.
All actual output hashes matched the previous run.

The browser trials pinned the dirty production build verified at
`578f145d5`, 33 parallel C units and V `-prod`, executable SHA-256
`ea400d4dbb4e4ce1c798fb4f778c99ea0453dc3e06a9c586e6fdddf1c40e5c9e`.
Separate diagnostics recorded 31,749 direct Object.is calls on the
default path and zero in the control. The default recorded LibJS
generation 1041 without a JavaScriptCore context or persistent cache
hits. The offsetWidth read took one layout pass in the default trace
and two in the control.

Seven alternating pairs used the frozen GitHub 1024×768 windowed 2×
launch-to-PNG workload with fresh profiles and the default first in odd
pairs. All 14 PNGs matched the previous 2× hash. Browser and guard
exits were zero.

| Dispatch | Times (ms) | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Direct | 2799, 2622, 2703, 2829, 3365, 2339, 2481 | 2703 | 32,639,463,282 |
| Frame | 2509, 2717, 3050, 2611, 3521, 3028, 2037 | 2717 | 32,308,356,708 |

Direct dispatch won pairs 2, 3, 5 and 6. Median time fell 0.52% and
observed instructions rose 1.02%. Pair 5 replayed 163 requests in
the control. Other trials replayed 159. One-minute load ranged from
12.6 to 14.6 on 18 logical CPUs. Variation across trials exceeds the
timing difference, leaving a page-level speedup unproven.

The 1× diagnostic measured 3141 ms through audit and exit for Vox and
2063 ms through CDP PNG delivery before audit and exit for Brave. The
observed process-tree instruction lower bounds were 31,928,740,722
and 20,528,602,446, with one and two missing final samples respectively,
including Brave's root. Both browsers passed content checks and exited
zero. Vox differed from its reference by 62,776 pixels and Brave by
76,857. Driver and guard exited 1, invalidating acceptance.

Live GitHub with a fresh profile and HTTP cache ran LibJS generation
884 with 80 modules, zero persistent native cache hits, no JavaScriptCore
context and no reported errors. The audit found 35 rows, 57 commit links,
latest commit and README. Browser and guard exited zero. The smoke suite
exited 1 with 8 of 11 passing and the prior inline-node, ordered-list
and text-decorations differences unchanged. Local commands, hashes,
measurements and exits are in
`docs/performance/github-libjs-20261214-1939.json`.

### 2026-12-14 19:51 MSK — parsing imported module-map entries

An initial module-host trace on executable
`ea400d4dbb4e4ce1c798fb4f778c99ea0453dc3e06a9c586e6fdddf1c40e5c9e`
recorded 56 imports supplied from HTML's module map, bypassing the
network response parser. The audit showed 26 background parses.
`7e5252800` uses the same four workers for imported JavaScript sources
of at least 4096 bytes from that map. This threshold keeps small scripts
out of the extra scheduling round trip. Unused preloads stay unparsed.
Cache hits, unavailable workers and already prepared scripts retain their
prior path. Importers share a pending operation through completion.

The production build verified at `7e5252800` used a dirty checkout,
V 0.5.3 4f0af06, 33 parallel C units, `-prod` and executable SHA-256
`2874000b48c18baaa8a3a668657105b6ae83ff040a2cc93530774a8139d9f3e6`.
The control used `VOX_LIBJS_SYNC_MAP_PARSE=1`. Separate diagnostic
launches recorded 80 versus 26 background parses. The new path queued
54 modules totaling 2,619,296 bytes. LibJS generations were 1107 and
950 with zero persistent native cache hits and no JavaScriptCore context.
Both offsetWidth reads required two layout passes. Main-thread
`libjs_frontend_prepare_source` instructions excluding nested stages
fell from 1,831,107,438 to 247,132,434 among completed stages. Two
stages remained open in each trace. This measures main-thread work
only. Worker CPU, layout, painting and scheduling affect the page result.

The new test verified two imports sharing one valid module, one rejected
syntax error, no evaluation during preload and no leftover waiters or
syntax. It passed with default GC and `-gc none`. The dynamic template
suite including the compiler-disabled revisit passed with `-gc none`.
The checks used V `-memory-limit 10G -enable-globals -cc clang -cflags -O0
-w -n -nocache` under the memory guard.

Seven alternating fresh pairs used the same frozen GitHub 1024×768 2×
windowed launch-to-PNG workload with default first in odd pairs. All
14 PNGs matched the previous 2× hash. Browser and guard exits were zero.

| Parsing | Times (ms) | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Workers | 4725, 4472, 4757, 4511, 4529, 4632, 4482 | 4529 | 34,673,275,981 |
| Synchronous | 4730, 4517, 4534, 4573, 4608, 4300, 4256 | 4534 | 33,104,768,454 |

Workers won pairs 1, 2, 4 and 5. Median time fell 0.12% while observed
instructions rose 4.74%. Median process CPU grew from 5056 to 5358 ms,
main-thread CPU from 3816 to 3884 ms and root peak footprint from
940 to 959 MiB. Every default replay made 163 requests, against 164,
163, 163, 159, 163, 159 and 159 in the control. Load ranged from 135.3
to 158.6 on 18 logical CPUs, including concurrent compilation. The data
do not establish a page speedup.

A separate one-pair 1× diagnostic took 5523 ms for Vox and 7392 ms
for Brave. Observed lower bounds were 33,567,599,385 and 21,672,792,416
instructions with one and three missing final samples, including Brave's
root. Both passed content checks and exited zero. Vox differed from
its reference by 62,776 pixels and Brave by 76,878. The driver and
guard exited 1. This single timing reversal motivated a separate
seven-pair diagnostic with the same unchanged references.

Both 1× diagnostics used the frozen 1024×768 page, fresh private
profiles and HTTP caches, retained OS caches and one second of settling
after readiness. Vox includes audit and exit. Brave ends at CDP PNG
delivery before audit and shutdown. The subsequent seven pairs alternated
order with Vox first in odd pairs. All attempts are retained, including
the last Brave capture before its abnormal exit.

| Pair | Vox ms | Brave ms | Vox observed instructions | Brave observed instructions |
| --- | ---: | ---: | ---: | ---: |
| 1 | 5686 | 3094 | 34034496691 | 21292405150 |
| 2 | 5519 | 2974 | 34144263052 | 20799042951 |
| 3 | 5723 | 2880 | 33183774828 | 20727632288 |
| 4 | 5355 | 2996 | 33309938792 | 20706338640 |
| 5 | 5447 | 3091 | 33431559030 | 21214408657 |
| 6 | 5813 | 2913 | 33297963406 | 21181185575 |
| 7 | 5771 | 3016 | 33992947616 | 21021566987 |

Median capture times across all attempts were 5686 and 2996 ms.
Maximum Vox time divided by minimum Brave time was 2.019. Load was
91.2–111.2 for recorded starts. Polled process-tree totals are lower
bounds excluding GPU and outside services. Missing final sample counts
were 1, 0, 1, 1, 1, 1, 0 for Vox and 3, 2, 1, 1, 2, 2, 4 for Brave,
including every Brave root. Each PNG differed from its own reference
by 62,776 pixels for Vox and 76,857 for Brave. The first 13 browsers
passed content audits and exited zero. The last Brave teardown watchdog
expired with exit 2. Its saved audit passed separate validation. Driver
exit was 1 and guard exit was 125 for remaining children. The interrupted
driver did not complete its final pin check. No acceptance claim follows.

Live GitHub with a fresh profile and HTTP cache ran LibJS generation
1013 with 80 modules, zero persistent native cache hits, no JavaScriptCore
context and no reported errors. The audit found 35 rows, 57 commit links,
latest commit and README. Browser and guard exited zero. The smoke suite
exited 1 with 8 of 11 passing and unchanged inline-node, ordered-list
and text-decorations failures. Local commands, hashes, measurements
and exits are in `docs/performance/github-libjs-20261214-1951.json`.

### 2026-12-14 20:07 MSK — adjacent networking turns

`95a79cff5` lets a window run adjacent networking tasks in the same
native wakeup. Each task retains its own HTML turn and microtask
checkpoint. The loop stops before another source, step-one work or a
blocked front task. It starts no further turn after two milliseconds
or eight turns. Manual processing still advances once. The timer and
networking tests passed with default GC, `-gc none` and the control
`VOX_SEPARATE_NETWORK_TURNS=1` with `-gc none` under V 0.5.3 4f0af06.

The dirty production build verified at `95a79cff5` used V `-prod`,
33 parallel C units and executable SHA-256
`20d63d6449b6fd66a8743590e57d823977bb9d4c5ff35bb41ee386e4ffdbaec0`.
The separate instrumented runs recorded 255 completed networking tasks
each. The default logged 199 follow-on turns in 41 shared wakeups.
Twenty reached eight turns. The control logged zero shared turns.
Both offsetWidth reads required two layout passes. LibJS generations
1118 and 1110 recorded 80 background parses each, no JavaScriptCore
context and zero persistent cache hits. The stage traces ended with
two and three open stages respectively.

Seven alternating pairs used the frozen GitHub 1024×768 2× windowed
launch-to-PNG workload with fresh profiles, default first in odd pairs.
All 14 PNGs matched the previous 2× hash. Browser and guard exits were
zero.

| Wakeups | Times (ms) | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Shared | 4560, 4654, 4375, 4996, 5544, 4701, 4128 | 4654 | 34,452,240,825 |
| Separate | 5085, 4704, 4549, 4788, 4556, 4911, 4473 | 4704 | 34,521,526,244 |

Shared wakeups won pairs 1, 2, 3, 6 and 7. Median time fell 1.07%
and observed instructions fell 0.20%. Median process CPU fell from
5455 to 5393 ms, main-thread CPU from 3949 to 3901 ms and root peak
footprint from 960 to 951 MiB. Pair 5 took 988 ms longer with sharing.
The default replayed 164 requests in pair 4 and 159 in pair 7. The
control replayed 159 in pair 3. All other runs replayed 163. One-minute
load ranged from 136.4 to 173.7 on 18 logical CPUs. Contention, request
variation and the size of the timing spread limit attribution.

The 1× diagnostic requested seven alternating pairs on the frozen
1024×768 page with fresh private profiles and HTTP caches, OS caches
retained and a one-second settle. Vox includes document audit and exit.
Brave ends at CDP PNG delivery before audit and exit. The third Brave
teardown watchdog expired. The driver stopped without completing its
final pin check. The first five browsers exited zero. The last saved
Brave capture and counters are included below with exit 2.

| Pair | Vox ms | Brave ms | Vox observed instructions | Brave observed instructions |
| --- | ---: | ---: | ---: | ---: |
| 1 | 5053 | 2857 | 33437047132 | 20873360752 |
| 2 | 4802 | 2940 | 32675590926 | 21033559203 |
| 3 | 5028 | 2931 | 32983322985 | 20779616428 |

Observed process-tree totals are lower bounds. Missing final samples
were 0, 1, 1 for Vox and 1, 2, 2 for Brave, including all Brave roots.
Recorded starts had load 126.9–132.0. All six content audits passed,
including separate validation of the saved last audit. Every Vox PNG
differed from its unchanged reference by 62,776 pixels and every Brave
PNG by 76,857. The driver exited 1 and guard exited 125 for remaining
children. The incomplete cohort fails acceptance.

Live GitHub with a fresh profile and HTTP cache ran LibJS generation
1015 with 81 modules, 78 background parses, no persistent native cache
hits, no JavaScriptCore context and no reported errors. The audit found
35 rows, 57 commit links, latest commit and README. Browser and guard
exited zero. The smoke suite exited 1 with 8 of 11 passing and the
same inline-node, ordered-list and text-decorations differences.
Local commands, hashes, measurements and exits are in
`docs/performance/github-libjs-20261214-2007.json`.

### 2026-12-14 · Local-name filtering in DOM queries

`667752027` rejects a mismatched local name before checking a single
compound with a case-invariant type selector. Descendants still participate.
V 0.5.3 `4f0af06` ran `css/independent_dom_query_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
in default GC, `-gc none` and `-gc none` with `VOX_RETAIN_TAG_WALK=1`.
All tests and guards exited zero.

The shared 33-unit parallel C production build verified at `49ca34693`
had executable SHA-256
`de58ed0b92c9e862f4e66283b1fd4aa5a6fae80677bbad3891d392a484743bcb`.
Separate diagnostics counted 26,687 skipped matches including 22,516
for react-partial. Without skip logging the tag stage used 328,192,803
thread instructions over 1,050 calls versus 333,779,141 over 1,056 with
the control. Both executed LibJS (generations 1098 and 1124) with no
JavaScriptCore context and zero persistent cache hits.

Seven alternating same-binary pairs with the candidate first on odd pairs
used the frozen GitHub manifest `d420582bd13144bc`, private empty profiles
and HTTP caches, retained OS caches, windowed LibJS and the same 33-row
and Sponsor readiness check. Fresh launch to 2× PNG in milliseconds
with `tools/measure_load_parallelism.py` gave the following results.

| Variant | Runs | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Filter | 4305, 4491, 4355, 4657, 4426, 4726, 4330 | 4426 | 34392542020 |
| Control | 4388, 4474, 4615, 4478, 4633, 4468, 4357 | 4474 | 34854914739 |

All 14 exited zero with 163 requests and identical PNGs
(`f8113a9e15ab444a`). Three pairs regressed. Load 140.2–168.3 on
18 logical CPUs and the small stage difference leave the 1.07% median
time improvement unattributed.

The separate 1× seven-pair `tools/github_hydrated_render.py` run with
one second of settling stopped at the first Brave shutdown. Vox through
audit and exit took 5254 ms and 34,488,500,450 observed instructions.
Brave through CDP PNG delivery before audit and exit took 2885 ms and
21,152,803,293. Process sampling provides lower bounds with zero and two
missing final samples respectively. Both content checks passed, including
the saved Brave audit. Unchanged references differed by 62,776 and
76,857 pixels respectively. Vox exited zero, Brave exited 2, the driver
exited 1 and the guard exited 125 with remaining children. No acceptance.

Live GitHub in a fresh profile and HTTP cache ran LibJS generation 1051
with 81 modules, no JavaScriptCore context, zero native cache hits and
zero reported errors. The audit found 35 rows, 57 commit links, latest
commit and README. Browser and guard exited zero. Smoke exited 1 with
8/11 passing and the prior inline-node, ordered-list and text-decorations
differences of 6106, 2345 and 9976 pixels. Local evidence is in
`docs/performance/github-libjs-20261214-2020.json`.

### 2026-12-14 · Preferred stylesheet discovery at resource completion

`640727c66` defers preferred-set discovery until a stylesheet owner
passes the eligibility checks and has a title. Each such owner still
sees the current set. V 0.5.3 `4f0af06` passed
`VOX_CHROME_TEST_FILE=resources/external_styles_test.v sh tools/test_address_bar.sh -b c -cc clang -memory-limit 10G -w -n -nocache`
with default GC and `-gc none`. Both guards exited zero.

The shared 33-unit parallel C production binary verified at `fbc1c03ee`
had SHA-256
`8076a150b59e0716319a7b5ac1e8009756fe2de3985ea6b31eb7596529efb59a`.
The control set `VOX_RETAIN_EAGER_SHEET_SET=1`. Separate LibJS
diagnostics (generations 1102 and 1122, no JavaScriptCore context or
persistent cache hits) recorded 498 tag walks costing 39,143,226
thread instructions versus 1,053 costing 328,336,837. Walks costing
over 450,000 instructions fell from 573 to 18.

The same frozen 2× launch-to-PNG protocol as above gave these results.

| Variant | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Deferred | 4496, 4341, 4453, 4105, 4567, 4272, 4207 | 4341 | 33841734743 |
| Eager | 4317, 4567, 4144, 4740, 4178, 4531, 3993 | 4317 | 33637959122 |

All 14 runs exited zero with identical PNGs (`f8113a9e15ab444a`).
Deferred discovery regressed in four pairs and by 0.55% at the median.
Requests varied from 159 to 164 and host load from 121.8 to 147.0 on
18 logical CPUs. The stage saving does not establish a page speedup.

The separate 1× run used the same asymmetric endpoints and references
as above. The third Brave shutdown stopped the planned seven pairs.

| Pair | Vox ms | Brave ms | Vox observed instructions | Brave observed instructions |
| --- | ---: | ---: | ---: | ---: |
| 1 | 5014 | 2840 | 33042198240 | 20860356865 |
| 2 | 4986 | 2834 | 33636031004 | 20830907369 |
| 3 | 5057 | 2931 | 33809942695 | 20888388487 |

These process-tree counts are lower bounds. Missing final samples
were 0/0/0 for Vox and 2/0/2 for Brave. All six content audits passed
including the saved last Brave audit. Every image differed from its
unchanged reference by 62,776 pixels for Vox and 76,857 for Brave.
The first five browsers exited zero and the last Brave exited 2.
Driver exit 1 and guard exit 125 with remaining children invalidate
acceptance. The last capture is included in the table.

Live GitHub ran LibJS generation 1021 in a fresh profile and HTTP cache
with 81 modules, no JavaScriptCore context, zero native cache hits and
no reported errors. The audit found 35 rows, 57 commit links, latest
commit and README. Browser and guard exited zero. Smoke exited 1
with 8/11 passing and the same three differences as above. Local
evidence is in `docs/performance/github-libjs-20261214-2034.json`.

### 2026-12-14 · LibJS short DOM lookup keys

`f25ca8e85` uses a short ASCII key for exact lowercase type matches,
provably absent descendants and synchronous custom registry reads.
Other inputs take the normal conversion and CSS paths. The first
prototype implicitly cloned a fixed slice and read the wrong buffer.
A scoped registry test caught it before any measurements. A separate
eight-error assertion for four invalid selectors failed with both the
shortcut and control. Its aggregate result remains unexplained. The
focused tests now check fallback for those spellings and SyntaxError
for an unmatched bracket in both APIs.

The 33-unit parallel production C build verified at `f25ca8e85` had
SHA-256 `067ff7b88c67561eca28209cd619bdbe1cabc899438ecc310b5ce454dd7aab3b`.
Separate diagnostics counted 12,012 matches, 12,230 querySelector
misses and 19,696 registry reads on the shortcut. With
`VOX_LIBJS_NATIVE_FUNCTION_PROFILE=1`, inclusive thread instructions
sampled every 16 calls averaged 6536/5669 for matches, 5036/3788 for
querySelector and 4064/3418 for get (candidate/control). These samples
overlap. Both stage traces executed LibJS (generations 1155 and 1119)
without JavaScriptCore initialization or persistent native cache hits.
The control set `VOX_LIBJS_OWNED_DOM_LOOKUPS=1`.

The frozen GitHub 2× protocol above alternated seven fresh pairs,
candidate first on odd pairs. Launch to PNG results follow.

| Variant | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Short key | 4685, 4597, 4483, 4151, 4828, 4917, 4663 | 4663 | 34192598261 |
| Control | 4518, 4212, 4633, 4612, 4585, 4275, 4678 | 4585 | 33672727349 |

All 14 browser exits were zero with identical PNGs (`f8113a9e15ab444a`).
Requests varied from 159 to 164 and load from 114.9 to 130.5 on 18
logical CPUs. Four pairs regressed and the median rose 1.69%.

The 1× comparison used the same manifest, one-second settle, private
profiles and HTTP caches, retained OS caches and asymmetric endpoints.
Vox includes audit and exit. Brave ends at CDP PNG delivery before both.

| Pair | Vox ms | Brave ms | Vox observed instructions | Brave observed instructions |
| --- | ---: | ---: | ---: | ---: |
| 1 | 5021 | 2863 | 32126523250 | 21039359786 |
| 2 | 5236 | 5378 | 33150504672 | 21370711419 |
| 3 | 5041 | 3034 | 31867534270 | 21201914031 |
| 4 | 5382 | 3459 | 33321241314 | 21180411877 |
| 5 | 5517 | 2979 | 33374895865 | 21267975585 |
| 6 | 5278 | 3178 | 33167770539 | 21240863245 |
| 7 | 5257 | 3129 | 32636479889 | 21441081185 |

Median 5257 versus 3129 ms, maximum Vox over minimum Brave 1.927.
Process-tree counts are lower bounds. Missing final samples were
1/0/0/1/0/1/0 and 2/1/2/3/2/3/2 respectively. All exits were zero and
all content checks passed. Vox differed by 62,776 pixels throughout.
Brave differed by 76,859 on pair two and 76,857 otherwise. The benchmark
and guard exited 1. No acceptance.

Live GitHub used LibJS generation 1012 with 81 modules, no JavaScriptCore
context, zero cache hits and no reported errors. The audit found 35 rows,
57 commit links, latest commit and README. Browser and guard exited zero.
Smoke exited 1 with the same three differences and 8/11 passing.
Local evidence is in `docs/performance/github-libjs-20261214-2059.json`.

### 2026-12-14 · Fixed-size LibJS DOM key copy

`a9f54ac62` writes at most 63 ASCII code units and a terminator into
the caller's 64-byte buffer. This removes the general array writes
and temporary array descriptors in the previous experiment.

For both revisions the focused commands inside the memory guard used
`v -memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
with `libjs/utf16_ascii_storage_test.v` and
`libjsdom/element_selectors_test.v` under default GC and `-gc none`.
V 0.5.3 `4f0af06` passed the first revision after the corrections above.
The installed compiler changed to `837e39b` before the fixed-buffer tests.
An overlapping output path prevented one DOM launch. Separate `-o`
paths and explicit execution under 3 GiB guards passed in both modes,
including the disabled shortcut in GC-none mode. All final focused
tests and guards exited zero. Both runs of
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
exited 1 at 99/100 with the existing classes.js mismatch. All 100
output hashes were identical between runs.

The shared 33-unit parallel C production build verified at `14bd26933`
had executable SHA-256
`43ccfaf17bf6d62a61b2177337f5842cb0bae5386c846522de730c66b14926f8`.
Compare only within this build. The control set
`VOX_LIBJS_OWNED_DOM_KEYS=1`. The separate shortcut trace again recorded
12,012 matches, 12,230 querySelector misses and 19,696 registry reads.
Profiles sampled every 16th call gave these inclusive thread instruction
means for the most frequently called functions with these names.

| Method | Calls per arm | Fixed buffer | Control |
| --- | ---: | ---: | ---: |
| matches | 27504 | 5372 | 5715 |
| querySelector | 20373 | 3622 | 3762 |
| get | 20840 | 2929 | 3400 |

Seven alternating fresh pairs used the same frozen windowed 2× protocol.

| Variant | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Fixed buffer | 4690, 4551, 4528, 4463, 4550, 4543, 4664 | 4550 | 33688343427 |
| Control | 4729, 4435, 4840, 4478, 4704, 4554, 4524 | 4554 | 34071430166 |

All 14 runs exited zero with 163 requests and identical PNGs
(`f8113a9e15ab444a`). Two pairs regressed. Load ranged from 65.0 to
76.5 on 18 logical CPUs. The median time difference of 0.09% is
inconclusive. Stage diagnostics recorded LibJS generations 1106 and
1116 with no JavaScriptCore context or persistent native cache hits.

The 1× frozen GitHub comparison retained the same readiness, one-second
settle, profiles, OS cache policy and launch endpoints as above. Vox
includes audit and exit. Brave stops at CDP PNG delivery before both.

| Pair | Vox ms | Brave ms | Vox observed instructions | Brave observed instructions |
| --- | ---: | ---: | ---: | ---: |
| 1 | 5217 | 3200 | 32950532616 | 21130529578 |
| 2 | 5278 | 3045 | 32253520787 | 20966561026 |
| 3 | 5507 | 3101 | 32764540890 | 21254625028 |
| 4 | 5607 | 3215 | 33681661206 | 20179660887 |
| 5 | 5109 | 3095 | 32175350781 | 21821802452 |
| 6 | 5417 | 3317 | 31607292251 | 19795116055 |
| 7 | 5392 | 3046 | 33197433849 | 21248661221 |

Median 5392 versus 3101 ms, maximum Vox over minimum Brave 1.842.
Process-tree totals are lower bounds with missing final samples of
1/0/1/1/1/0/0 for Vox and 1/0/2/3/1/2/2 for Brave. All 14 browsers
exited zero and passed content checks. Vox differed from its reference
by 62,776 pixels throughout. Brave differed by 76,859 on pairs five
and six and 76,857 otherwise. Driver and guard exited 1. No acceptance.

Live GitHub in a fresh profile and HTTP cache ran LibJS generation
1070 with 81 modules, no JavaScriptCore context, no native cache hits
and no reported errors. The audit found 35 rows, 58 commit links, latest
commit and README. Browser and guard exited zero. Smoke exited 1 with
8/11 passing and unchanged inline-node, ordered-list and text-decorations
differences of 6106, 2345 and 9976 pixels. Local evidence is in
`docs/performance/github-libjs-20261214-2122.json`.

### 2026-12-14 · Indexed custom element upgrades

`45ef1020a` looks up an autonomous definition by local name during
CustomElementRegistry.upgrade(). Only registries with customized built-ins
need a second lookup for the live is attribute. The walk still checks
HTML namespace, registry identity and the extended tag name. It visits
the host, shadow tree and light children in order. Enqueuing a reaction
does not invoke constructors during the walk, so the children can be
read directly.

V 0.5.3 `837e39b` compiled `html/custom_element_registry_test.v`
with `-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
and separate output paths under default GC and `-gc none`. Each binary
ran under a 3 GiB guard with the index and the original definition scan.
All four executions, builds and guards exited zero. Tests covered the
detached shadow subtree, multiple button definitions, changing the is
attribute, an unrelated built-in, a scoped registry and an SVG element.

The shared 33-unit parallel C production build verified at `d770a9a7b`
had executable SHA-256
`18999330cec96d4eb2daafe1e86275e8017406cc8d7d65b5ff14203efff17a67`.
The same binary with `VOX_SCAN_UPGRADE_DEFINITIONS=1` restored both
the definition scan and child snapshots. Separate stage diagnostics
measured all 16 upgrade walks. Their total fell from 25,790,336 to
978,449 thread instructions. The first scan alone cost 17,844,146.
The earlier one-in-sixteen native call sample therefore overstated
the potential saving. The walk excludes subsequent reaction delivery.
The runs executed LibJS generations 1122 and 1088 with no JavaScriptCore
context and no persistent native cache hits.

The frozen GitHub 2× launch-to-PNG protocol above used seven fresh
alternating pairs, index first on odd pairs. The manifest
`d420582bd13144bc`, 33-row and Sponsor readiness selector, private
profiles and HTTP caches, retained OS caches and window placement
were unchanged.

| Variant | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Indexed | 4709, 4379, 4605, 5787, 5216, 4655, 4285 | 4655 | 33268109248 |
| Scan | 4547, 4231, 4411, 4684, 4821, 4182, 4780 | 4547 | 33208877414 |

All 14 browsers and the driver and guard exited zero with identical
PNGs (`f8113a9e15ab444a`). Six pairs regressed. The median time rose
2.36%. Requests varied from 159 to 164 and load from 133.0 to 150.4
on 18 logical CPUs. The measured reduction in upgrade work is about
0.075% of total launch instructions. No page speedup is established.

The separate 1× comparison with one second of settling stopped after
the first Brave shutdown. Vox through audit and exit took 5277 ms and
32,645,700,959 observed instructions. Brave through CDP PNG delivery
before audit and exit took 2986 ms and 20,897,508,885. Process-tree
counts are lower bounds with zero and two missing final samples
respectively. Both content audits passed, including a separate check
of the retained Brave audit. Unchanged references differed by 62,776
and 76,859 pixels respectively. Vox exited zero. Brave exited 2 after
10.21 seconds of shutdown without a forced stop. Driver exit 1 and
guard exit 125 with remaining children invalidate acceptance.

Live GitHub with a fresh profile and HTTP cache executed LibJS generation
1032 with 81 modules, no JavaScriptCore context, zero persistent native
cache hits and no reported errors. The audit found 35 rows, 56 commit
links, latest commit and README. Browser and guard exited zero. Smoke
exited 1 with 8/11 passing and the same inline-node, ordered-list and
text-decorations differences of 6106, 2345 and 9976 pixels. Local
commands, pins, measurements and exits are in
`docs/performance/github-libjs-20261214-2146.json`.

### 2026-12-14 · Concurrent stylesheet preparation

`e95d918e5` lets existing fetch workers prepare up to four distinct
responses over 32 KiB and up to 512 KiB concurrently. Larger responses
retain exclusive preparation. Up to eight results share the existing
384 MiB large-sheet staging budget. That budget covers retained raw
syntax, selectors and rule payloads, excluding active parser workspaces
and results already claimed by a document. Publication checks lease
identity after every refinement. Evicted storage is released outside
the mutex. CSSOM conversion and installation stay in document order.

V 0.5.3 `837e39b` passed `css/preloaded_stylesheet_syntax_test.v`
with `-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
and separate outputs in default GC and `-gc none`. The production
compiler also passed with `-prealloc -gc none`. Each executable ran
with both modes under a 3 GiB guard. The worker staging path requires
macOS preallocation. Five more preallocation runs with diagnostics
recorded 40 raw publications. All focused builds, executions and guards
exited zero.

The initial diagnostic on `18999330cec96d4e` consumed one large
worker result. The new shared build verified at `e95d918e5` used 33
parallel production C units and executable SHA-256
`7a3f990f21a587a6701c4c8025f65e75a70418adcf0727d0a7712e605e5d028c`.
Comparisons below use only this binary. `VOX_SINGLE_STAGED_SHEET=1`
restored one large preparation and one retained large result.

Separate stage diagnostics recorded six large worker results consumed
versus one in the control. Both consumed five small results. Main-thread
CSS parsing excluding nested stages fell from 1,418,697,000 to
986,299,707 instructions. Including encoding it fell from 1,585,714,535
to 1,144,178,835. Both executed LibJS (generations 1113 and 1120)
without JavaScriptCore initialization or persistent native cache hits.

Seven alternating pairs used the frozen GitHub manifest
`d420582bd13144bc`, the same 33-row and Sponsor readiness check,
private empty profiles and HTTP caches, retained OS caches and windowed
LibJS. Candidate ran first on odd pairs. Results from fresh launch
to 2× PNG with `tools/measure_load_parallelism.py` follow.

| Variant | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Concurrent | 6082, 5621, 5995, 5929, 5921, 5852, 4994 | 5921 | 33714453714 |
| Single | 6399, 6373, 6066, 6121, 5783, 6113, 5853 | 6113 | 33672618213 |

The median improved by 3.14% with one regression in pair five.
All 14 processes and the driver and guard exited zero with identical
PNGs (`f8113a9e15ab444a`). The final candidate replayed 163 requests,
all others 164. Load ranged from 86.0 to 143.3 on 18 logical CPUs.
Median main-thread CPU time fell from 4141 to 4126 ms, while other
thread CPU time rose from 1514 to 1603 ms. Median process CPU time rose
from 5661 to 5694 ms and median root peak footprint from 951 to 957 MiB.
The stage evidence shows less parsing on the main thread. The contended
host and varying request count limit attribution of the elapsed-time gain.

The 1× seven-pair comparison with a one-second settle stopped during
the first Brave shutdown. Vox through document audit and exit took
5996 ms and 32,451,751,261 observed instructions. Brave through CDP PNG
delivery before audit and exit took 3663 ms and 21,526,328,067. These
process-tree counts are lower bounds with zero and four missing final
samples respectively. Both content checks passed, including a separate
check of the retained Brave audit. Unchanged references differed by
62,776 and 76,857 pixels respectively. Vox exited zero. Brave exited 2
after 10.30 seconds of shutdown without a forced stop. The driver exited
1 and guard exited 125 with remaining children. No acceptance.

Live GitHub with a fresh profile and HTTP cache ran LibJS generation
1015 with 80 modules, no JavaScriptCore context, zero native cache hits
and no reported errors. The audit found 35 rows, 56 commit links, latest
commit and README. Browser and guard exited zero. Smoke exited 1 with
8/11 passing and unchanged inline-node, ordered-list and text-decorations
differences of 6106, 2345 and 9976 pixels. Commands, input pins and
results are in local `docs/performance/github-libjs-20261214-2207.json`.

### 2026-12-14 · Shared stylesheet source budget

`409749a64` lets four fetch workers share 2 MiB of active stylesheet
input. Larger inputs still run alone and retained arenas remain capped
at 384 MiB. `VOX_FIXED_STYLESHEET_WORKER_BUDGET=1` restores the
512 KiB per-worker threshold. V 0.5.3 `837e39b` built
`css/preloaded_stylesheet_syntax_test.v` with `-memory-limit 10G
-enable-globals -cc clang -cflags -O0 -w -n -nocache` under default GC,
`-gc none` and `-prealloc -gc none`. Both modes passed in each build,
as did five additional preallocation runs. Compiler, test and guard
exits were zero.

The pinned 33-unit parallel production build at `2258211f0` had a dirty
checkout with matching before and after build inputs and executable
SHA-256 `2487c12c83b8974025466ffe613c6a93566d044d840839d377ecf11d9c814567`.
Separate diagnostics confirmed LibJS generations 1152 and 1113, no
JavaScriptCore context and zero native cache hits. Each consumed six
large and five small worker results. The shared run used the 821,460-byte
sheet where the fixed run used the 411,517-byte sheet. Main-thread CSS
parsing rose from 909,383,200 to 921,272,044 instructions excluding
nested stages and from 1,070,905,601 to 1,085,171,140 including them.

Seven alternating pairs repeated the windowed LibJS 33-row and Sponsor
check on manifest `d420582bd13144bc` with private empty profiles and HTTP
caches, OS caches retained. Shared ran first on odd pairs. Fresh launch
through 2× PNG with `tools/measure_load_parallelism.py` gave the following.

| Budget | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Shared | 5632, 5169, 5289, 5025, 5605, 5148, 5764 | 5289 | 33118400460 |
| Fixed | 5133, 5019, 5718, 5940, 5238, 5956, 5345 | 5345 | 33526709230 |

All 14 PNGs matched each other (`f8113a9e15ab444a`) and browser,
driver and guard exits were zero. The median improved 1.05%, with
regressions in pairs 1, 2, 5 and 7. Median main-thread CPU fell from
3970 to 3829 ms and process CPU from 5526 to 5394 ms. Median root peak
footprint rose from 959 to 970 MiB. Replay counts were 164, 163, 164,
159, 160, 164, 164 for shared and identical except for 164 in pair four
for fixed. That mismatch and host load of 95.9–131.3 on 18 logical CPUs
leave the cause of the small timing difference unresolved.

The 1024×768 windowed 1× comparison with a one-second settle stopped
during the sixth Brave shutdown. Five completed pairs had medians of
5459 ms for Vox through audit and exit and 3257 ms for Brave through
CDP PNG delivery before audit and exit. The final unpaired Brave
attempt reached capture at 8350 ms and exited 2 without a forced stop.
All previous exits were zero. The driver exited 1 and the guard reported
remaining children. Observed process-tree instructions are lower bounds.

| Engine | Launch to capture ms | Observed instructions in order | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5403, 6060, 5459, 5641, 5292 | 32348003053, 33200346909, 31841450944, 33157464125, 32443043260 | 1, 1, 1, 0, 0 |
| Brave | 3270, 3011, 3270, 3257, 3066, 8350 | 22105777784, 20769357454, 21395662511, 20914052179, 21409861539, 21966442410 | 3, 2, 1, 2, 0, 1 |

All content audits passed including separate validation of the last
Brave audit. Every Vox and Brave capture differed from its unchanged
reference by 62,776 and 76,857 pixels respectively. No acceptance.

Live GitHub in a fresh private profile and HTTP cache ran LibJS generation
1046 with 80 modules, no JavaScriptCore context, zero native cache hits
and no reported errors. It showed 35 rows, 56 commit links, latest commit
and README. Browser and guard exited zero. Smoke exited 1 with 8/11
passing and the same inline-node, ordered-list and text-decorations
differences of 6106, 2345 and 9976 pixels. Local evidence including
commands and pins is in `docs/performance/github-libjs-20261214-2230.json`.

### 2026-12-14 · LibJS demand-compiled module retention

A diagnostic on `2487c12c83b89740` reparsed 20 released sources.
`65f8304d2` gives up to 48 MiB of attached module syntax arenas per VM
a second three-second interval after the last demand compilation.
The timer and release pass charge arenas in registration order.
Unused modules, template-only compilation and explicit idle overrides
keep their prior deadlines. `VOX_LIBJS_SINGLE_MODULE_INTERVAL=1`
restores the previous behavior.

V 0.5.3 `837e39b` ran `libjs/syntax_release_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
under default GC, `-gc none` and `-prealloc -gc none`. All three and a
traced preallocation run exited zero under 3 GiB guards. The trace
confirmed staggered release of two 262,144-byte module arenas with
only one arena fitting the budget.

The dirty shared checkout moved from `19084d832` to `11fd19afd` during
the 33-unit parallel production build. Repository and build input
digests matched before and after. Both modes used executable SHA-256
`68a46a98960b52abc9d750edf7d65c0a854c4162622dc5ce43803a9e44352a68`.
Separate instrumented runs recorded 14 reparses and 270,975,758
reparse instructions with the extra interval versus 23 and 370,858,142
with one interval. LibJS executed through generations 1106 and 1114,
respectively, with no JavaScriptCore context or native cache hits.

Seven alternating windowed LibJS pairs used the frozen GitHub manifest
`d420582bd13144bc`, 33-row and Sponsor readiness check, private empty
profiles and HTTP caches, and retained OS caches. The extra interval
ran first on odd pairs. Fresh launch through 2× PNG with
`tools/measure_load_parallelism.py` yielded the following.

| Policy | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Extra interval | 5654, 5601, 5221, 5465, 5554, 4845, 4803 | 5465 | 33849554430 |
| Single interval | 5191, 5732, 5530, 4816, 5089, 4565, 4905 | 5089 | 33764739212 |

All 14 PNGs matched each other (`f8113a9e15ab444a`). Browsers, driver
and guard exited zero. The extra interval regressed in pairs 1, 4, 5
and 6, with a 7.39% higher median. Median main-thread CPU rose from
3802 to 3943 ms, process CPU from 5381 to 5515 ms and root peak
footprint from 975 to 985 MiB. Load ranged from 156.3 to 205.7 on 18
logical CPUs. Replay counts varied from 163 to 165. These differences
limit attribution, and the experiment showed no end-to-end benefit.

The candidate's 1× seven-pair comparison with a one-second settle
stopped at the first Brave shutdown. Vox through audit and exit took
6145 ms and 33,142,978,982 observed instructions. Brave through CDP
PNG before audit and exit took 3642 ms and 22,079,311,286 instructions.
These process-tree counts are lower bounds with zero and one missing
final samples respectively. Both content audits passed, including
separate validation of the retained Brave audit. Unchanged reference
differences were 62,776 and 76,859 pixels. Vox exited zero and Brave
exited 2 after 25.10 seconds of shutdown without a forced stop. Driver
exit was 1 and the guard reported remaining children. No acceptance.

Live GitHub with fresh profile and HTTP cache reached LibJS generation
1111 with 80 modules, no JavaScriptCore context, zero native cache hits
and no reported errors. The audit found 35 rows, 56 commit links, latest
commit and README. Browser and guard exited zero. Smoke exited 1 with
8/11 passing and unchanged inline-node, ordered-list and text-decorations
differences of 6106, 2345 and 9976 pixels. Local commands, pins and
results are in `docs/performance/github-libjs-20261214-2246.json`.

Withdrew the experiment in `d06ce9f66`. The restored syntax release
tests passed in all three memory modes with zero compiler, runtime
and guard exits. Browser results above describe the experimental
binary. They do not validate a post-restoration production build.

### 2026-12-14 · LibJS comparisons of nine to sixteen UTF-16 units

A 1 ms sample on `68a46a98960b52ab` found 37 top-of-stack samples in
`utf16_spans_equal`, including property and binding lookups. `df1a66483`
compares the first and last 16 bytes for equal-length spans of nine to
sixteen units. Unaligned bytecode views stay within bounds. V 0.5.3
`837e39b` ran `libjs/utf16_equals_ascii_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`.
Default GC, `-gc none` and `-prealloc -gc none` passed with cutoffs
16, 8 and 0 under 3 GiB runtime guards. A diagnostic counter originally
added one to the already incremented value. Corrected default GC,
no-GC and preallocation runs confirmed the first hit. All exits were zero.

The dirty checkout moved from `ce0362963` to `df1a66483` with matching
build and repository digests. The 33-unit parallel production binary
had SHA-256 `2c38aff03ea8e5bef15feb7eedaefd8e41968bf84d969e3ee75ab17dba39b891`.
Diagnostics reached at least 1,360,000 fixed comparisons of the new
lengths versus zero under `VOX_LIBJS_SHORT_UTF16_COMPARE=8`. LibJS
generations were 1131 and 1108, no JavaScriptCore context and zero
native cache hits. Both offsetWidth reads took two layout passes.

The following cohorts use manifest `d420582bd13144bc`, windowed LibJS,
33-row and Sponsor readiness, fresh processes, private empty profiles
and HTTP caches, with OS caches retained. Seven alternating pairs with
the new cutoff first on odd pairs measured fresh launch through 2× PNG
via `tools/measure_load_parallelism.py`.

| Cutoff | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| 16 | 4245, 4721, 4470, 5765, 5513, 4890, 4752 | 4752 | 33849716844 |
| 8 | 4667, 4690, 4587, 5045, 5087, 5315, 5509 | 5045 | 33543372364 |

Median time fell 5.79% with regressions in pairs 2, 4 and 5. Median
main-thread CPU fell from 3850 to 3680 ms and process CPU from 5335
to 5250 ms. Root peak footprint rose from 980 to 991 MiB. All exits
were zero and all PNGs matched (`f8113a9e15ab444a`). Both replayed
163 requests except for 164 in pairs 4 and 5 for the candidate and
4 and 7 for the control. Load ranged from 105.5 to 121.9 on 18 CPUs.
The request variation, contention and instruction increase limit attribution.

The 1× 1024×768 Brave comparison with one-second settle stopped on
the first shutdown. Vox through document audit and exit took 6478 ms
and 33,007,912,221 observed instructions. Brave through CDP PNG
delivery before audit and exit took 2961 ms and 19,492,666,452.
Process-tree counts are lower bounds, each missing one final sample.
Both content checks passed including separate validation of the retained
Brave audit. Unchanged reference differences were 62,776 and 76,857
pixels. Vox exited zero and Brave exited 2 after 10.22 seconds of
shutdown without a forced stop. The driver exited 1 and guard reported
remaining children. No acceptance.

Live GitHub ran LibJS generation 1049 with 80 modules, 35 rows, 56
commit links, latest commit and README. No JavaScriptCore context,
native cache hits or reported errors. Browser and guard exited zero.
Smoke exited 1 with 8/11 passing and the same inline-node, ordered-list
and text-decorations differences of 6106, 2345 and 9976 pixels.
Local evidence is in `docs/performance/github-libjs-20261214-2301.json`.

#### Moving diagnostic formatting out of the comparison

ARM64 disassembly showed a 208-byte frame even on the shortest paths
in the first build. `4b0419bb5` moves logging into a non-inlined helper.
The same focused tests passed in default GC and no-GC mode and at
all three cutoffs under preallocation. The production worker superseded
two builds after input changes. The published dirty build at
`d123097f8` had matching input digests, 33 parallel C units and SHA-256
`ca8e3a7ef51d64070c16097a1f25616468bd46e0d846449cf66d3affcc675363`.
The normal one to eight unit paths now skip the frame. Longer spans
use a 48-byte frame. The new path uses paired 64-bit loads.

Separate traces reached at least 1,330,000 new comparisons versus zero.
LibJS generations were 1116 and 1142, without JavaScriptCore initialization
or native cache hits. Both offsetWidth reads again took two passes.
The same 2× protocol on this binary gave the following.

| Cutoff | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| 16 | 6381, 6924, 6047, 6349, 5918, 6950, 6441 | 6381 | 33271247336 |
| 8 | 6788, 5919, 5632, 6415, 6544, 6500, 6038 | 6415 | 33781977781 |

All browser, driver and guard exits were zero. All 14 PNGs matched
`f8113a9e15ab444a`. The median fell 0.54% with regressions in pairs
2, 3, 6 and 7. Median main-thread CPU fell from 4244 to 4096 ms and
process CPU from 5911 to 5635 ms. Median root peak footprint rose
from 942 to 947 MiB. Each replayed 164 requests except candidate 3
and control 1 at 163. Load ranged from 169.2 to 212.0 on 18 CPUs.
This small elapsed difference is inconclusive. Both modes use the
new logging helper and unrelated source changes separate the builds.

The 1× comparison again stopped at the first Brave shutdown. Vox through
audit and exit took 7003 ms and 32,320,183,843 observed instructions.
Brave through CDP PNG before audit and exit took 3255 ms and
21,007,362,272. Each process-tree lower bound missed one final sample.
Both content checks passed including separate Brave audit validation.
Unchanged references differed by 62,776 and 76,857 pixels respectively.
Vox exited zero. Brave exited 2 after 10.19 seconds of shutdown without
a forced stop. The driver exited 1 and guard reported remaining children.
No acceptance.

Live GitHub with private empty profile and HTTP cache reached LibJS
generation 1038 with 81 modules, no JavaScriptCore context, zero native
cache hits and no reported errors. The audit found 35 rows, 56 commit
links, latest commit and README. Browser and guard exited zero. Smoke
exited 1 with the same 8/11 passing and identical failure counts as
above. Evidence is local in `docs/performance/github-libjs-20261214-2324.json`.

### 2026-12-15 · ARM64 LibJS heap section filtering

`23b655383` subdivides each 64 MiB arena pointer filter entry into four
16 MiB flags using the same 64-byte NEON lookup table. The collector
still checks the 1 MiB section bitmap on header cache misses and
validates surviving pointers. `VOX_JS_HEAP_VECTOR_SUBSECTIONS=0`
restores the old filter. A 17 MiB allocation exercises an interior root
whose referent starts in a different subdivision.

The prepared V 0.5.3 compiler (SHA-256 `c84f56f453bc5f36`, stock V
`837e39b`) built the platform js_heap roots, scopes and trigger tests
with `-memory-limit 10G -enable-globals -cc clang -nocache -prealloc
-gc none -d vox_js_heap` and the prepared runtime path. The root suite
passed with the new filter, old filter and serial marking. Scope and
trigger suites passed with defaults. All compilers, tests and guards
exited zero. Runtime guards used 3 GiB.

The shared dirty parallel production build at `597bd68b9` had 33 C
units, matching input digests and executable SHA-256
`1af8597f9a903cd44fbb36b404b4053b9d6b211c4402d7c8e467bdb5bf3261bd`.
Separate diagnostics confirmed the switch, LibJS generations 1116
and 1124, no JavaScriptCore context and zero native cache hits.
Both offsetWidth reads required two layout passes. At 2600 ms the
new filter left 244,631 fine section rejections over 337,728,792
vector root bytes versus 5,091,432 over 708,719,600 bytes for the
control. These snapshots covered different amounts of work. The
second dump labeled 1300 followed the 2600 ms dump and cannot establish
an earlier measurement. Seven versus eight collections took 783,260,546
versus 992,115,387 main-thread instructions over the diagnostic loads.

Seven alternating pairs used the frozen GitHub manifest
`d420582bd13144bc`, 33-row and Sponsor readiness, fresh processes,
private empty profiles and HTTP caches, retained OS caches and windowed
LibJS. The new filter ran first on odd pairs. Fresh launch through 2×
PNG with `tools/measure_load_parallelism.py` yielded the following.

| Filter | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| 16 MiB | 5024, 4707, 4765, 4350, 4386, 3339, 3310 | 4386 | 33178693589 |
| 64 MiB | 4659, 4831, 4469, 5166, 4161, 4305, 3611 | 4469 | 33395180932 |

Median time fell 1.85%, with regressions in pairs 1, 3 and 5.
Median main-thread CPU fell from 3908 to 3858 ms, process CPU from
5471 to 5417 ms and root peak footprint from 976 to 974 MiB.
All browser, driver and guard exits were zero. All 14 PNGs matched
`f8113a9e15ab444a`. Replays served 163 requests except candidate 7
at 159 and controls 2–4 at 164. Load ranged from 18.5 to 24.7 on
18 CPUs. Falling launch times across both modes and the different
request counts limit attribution of the small median gain.

The seven 1024×768 windowed 1× pairs with one-second settle used
`tools/github_hydrated_render.py`. Vox ended after document audit
and exit. Brave ended at CDP PNG delivery before audit and exit.

| Engine | Launch to capture ms | Observed instructions in order | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5379, 4284, 4910, 4291, 4093, 5071, 4186 | 32453196951, 31619197453, 32793155759, 31627149714, 31691663663, 32256347133, 31582467480 | 1, 0, 1, 0, 0, 1, 1 |
| Brave | 3016, 2816, 2686, 2881, 2855, 2961, 2757 | 21158590273, 21126616874, 20583546227, 20871647976, 20939529511, 21086330120, 20723484720 | 2, 2, 0, 1, 1, 2, 3 |

Medians were 4291 and 2855 ms and 31,691,663,663 and 20,939,529,511
observed instructions respectively. Process-tree counts are lower
bounds. Highest observed Vox over lowest observed Brave was 1.593,
with no Vox upper bound. Load ranged from 16.9 to 27.7. All content
audits passed and every browser exited zero. Each Vox capture differed
from its unchanged reference by 62,776 pixels and each Brave capture
by 76,857. Driver and guard exited 1. No acceptance.

Live GitHub with private empty profile and HTTP cache reached LibJS
generation 1003 with 81 modules, no JavaScriptCore context, zero native
cache hits and no reported errors. The audit found 35 rows, 56 commit
links, latest commit and README. Browser and guard exited zero. Smoke
exited 1 with 8/11 passing and the same inline-node, ordered-list and
text-decorations differences of 6106, 2345 and 9976 pixels. Commands,
pins and results are local in `docs/performance/github-libjs-20261214-2352.json`.

### 2026-12-15 · Local layout updates for shadow text

On `7741609600bfd03b` a `relative-time` shadow child in a repository
row prevented the local layout update. The text-only experiment on
`7b1adb7f68840a36` never took the new path in three diagnostic pairs.
The archived component wraps its text in a span. `bdf189b6c` rebuilds
the custom host in the parent's child list for text or text wrapped
in plain spans. Slots and nested shadow hosts keep the fallback.
Hidden light text loses its layout and paint handles only after the
whole update is accepted.

V 0.5.3 `837e39b` built `layout/in_place_tree_update_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
under default GC and `-gc none`. The initial test missed shadow text
when passing the recording directly into the command reader. It also
expected the old builder to clear the hidden text handle. The final
test retains the recording, checks that cleanup on the new path and
compares paint with a forced rebuild. Both modes passed with the change
enabled and with `VOX_DISABLE_IN_PLACE_SHADOW_TEXT=1`. All four final
runtime checks and 3 GiB guards exited zero.

The dirty shared build moved from `d6bb541e5` to `5cfca6f48` with the
same build input digest. The 33-unit parallel production executable had
SHA-256 `659da304a3e67e0ca3724b08f0b5474fbb224e65c57048f94be27752bafca77c`.
Instruction profiling changed the layout schedule. Neither profiled
run used the shortcut and both offsetWidth reads took two passes.
Those audits confirmed LibJS generations 1105 and 1063 with no
JavaScriptCore context or native cache hits.

With just the tree and layout diagnostics, all three candidates rebuilt
33 timestamp hosts as part of an accepted 75-parent update. All three
controls declined at the shadow child. The offsetWidth read took one
pass throughout and used 919, 910 and 910 million main-thread instructions
versus 1331, 1328 and 1313 million. All six PNGs matched.

Seven alternating unprofiled pairs used GitHub manifest
`d420582bd13144bc`, windowed LibJS, fresh private profiles and HTTP
caches, OS caches retained, and 33-row and Sponsor readiness. Local
updates ran first on odd pairs. Fresh launch through 2× PNG with
`tools/measure_load_parallelism.py` gave the following.

| Shadow text | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Local | 2655, 2662, 2500, 2619, 2575, 2519, 2847 | 2619 | 31989481456 |
| Fallback | 2495, 2719, 2694, 3088, 2614, 2639, 2873 | 2694 | 32066596938 |

The median fell 2.80% with one regression in pair one. Median main-thread
CPU fell from 2482 to 2346 ms, process CPU from 3591 to 3461 ms and root
peak footprint from 966 to 949 MiB. All 14 replays served 159 requests
and matched PNG `f8113a9e15ab444a`. Browser, driver and guard exits were
zero. Host load ranged from 9.0 to 10.6 on 18 CPUs. Layout scheduling
varies, so the diagnostic savings need not apply to every launch.

Seven alternating 1024×768 windowed 1× pairs with one-second settle
used `tools/github_hydrated_render.py`. Vox ended after document audit
and exit. Brave ended at CDP PNG delivery before audit and exit.

| Engine | Launch to capture ms | Observed instructions in order | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5561, 5552, 4784, 3351, 3517, 3474, 3730 | 32773175683, 32338228079, 32341879417, 30598380487, 31647429612, 31114437015, 31797974945 | 1, 1, 0, 1, 1, 1, 1 |
| Brave | 2967, 2907, 2949, 2792, 2283, 2375, 2533 | 21099508479, 20972431147, 20969427013, 21051378515, 20892800926, 20697163645, 20956871897 | 1, 1, 1, 2, 2, 2, 2 |

Medians were 3730 and 2792 ms, with 31,797,974,945 and 20,969,427,013
observed instructions. The process-tree counts are lower bounds. Highest
observed Vox divided by lowest observed Brave was 1.583 with no Vox
upper bound. Load ranged from 10.3 to 12.6. All browser exits were zero
and content audits passed. Each Vox and Brave capture differed from its
unchanged reference by 62,776 and 76,857 pixels respectively. Driver
and guard exited 1. No acceptance.

Live GitHub with fresh profile and HTTP cache ran LibJS generation 1077
with 81 modules, no JavaScriptCore context, zero native cache hits and
no reported errors. It showed 35 rows, 56 commit links, latest commit
and README. Browser and guard exited zero. Smoke exited 1 with 8/11
passing and unchanged inline-node, ordered-list and text-decorations
differences of 6106, 2345 and 9976 pixels. Commands, pins and results
are local in `docs/performance/github-libjs-20261215-0020.json` and
`docs/performance/github-libjs-20261215-0027.json`.

## Fixed image size snapshots, 2026-12-15

Change `17999cf6f` refreshes the committed per-node natural size after
a successful fixed-geometry raster repaint. Previously, two SVG icon
completions could trigger a layout that rediscovered 16 already painted
avatars as dirty. The aggregate size signature, explicit invalidations
and SVG layout path are unchanged.

Guarded V 0.5.3 `837e39b` builds with `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache` and runs of
`layout/image_contents_repaint_test.v` exited zero under default GC and
`-gc none`, both with and without `VOX_DISABLE_FIXED_IMAGE_SNAPSHOT_REFRESH=1`.
The second compile included an explicit missing-map-entry check added
after the first compiler warning. Production `e308dddf8499a687` used
33 parallel C units with `-prod`. Its dirty checkout receipt verified
the same build inputs at `17999cf6f` as at build start.

Three alternating diagnostic pairs on manifest `d420582bd13144bc`
refreshed 16 images each. Last-pass origins fell from 17 to 2 and the
pass used 225, 225 and 223 million instructions versus 873, 875 and
874 million. Separate instrumented launches saw only 229 versus 252
million on that pass. These costs depend on scheduling. LibJS executed
through generations 1122 and 1118 with no JavaScriptCore context and
zero native cache hits.

Seven alternating unprofiled pairs used `tools/measure_load_parallelism.py`,
windowed LibJS, fresh private profiles and HTTP caches, OS caches retained,
33-row and Sponsor readiness, and fresh launch through 2× PNG. Refresh
ran first in odd pairs.

| Snapshot refresh | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Enabled | 4935, 4373, 4527, 5039, 4769, 4950, 5080 | 4935 | 33703933253 |
| Disabled | 5070, 5167, 5063, 4966, 5102, 4787, 4911 | 5063 | 33674733845 |

All 14 captures matched `f8113a9e15ab444a`. Browser, driver and guard
exits were zero. Median time fell 2.53%, with regressions in pairs 4,
6 and 7. Median process CPU rose from 5212 to 5226 ms. Load ranged
from 83.7 to 104.7 on 18 CPUs and request counts varied from 163 to
164. The whole-launch improvement remains uncertain.

The seven-pair `tools/github_hydrated_render.py` run stopped in pair
one at 1024×768, windowed 1× with one second settle. Vox took 4885 ms
through audit and exit, Brave 3123 ms through CDP PNG delivery before
audit and exit. Observed process-tree instruction lower bounds were
31,769,133,129 and 21,663,295,359 respectively, each missing one final
sample. Both content audits passed, with 62,776 and 76,857 pixels
different from the respective unchanged references. Vox exited zero.
Brave's teardown watchdog expired and Brave exited 2. Driver and guard
exited 1. No retry or acceptance.

Fresh live GitHub ran LibJS generation 1013 with 81 modules, no
JavaScriptCore context, zero native cache hits and no reported errors.
It showed 35 rows, 56 commit links, latest commit and README. Browser
and guard exited zero. Same-size SVG replacement passed pixel-exactly.
Smoke exited 1 with 8/11 passing and the same inline-node, ordered-list
and text-decorations differences of 6106, 2345 and 9976 pixels.
Commands, pins, diagnostics and attempts are local in
`docs/performance/github-libjs-20261215-0035.json`.

## Sparse CSS rule indexes, 2026-12-15

`866917932` skips class, ID, tag, pseudo and attribute key extraction
when the corresponding rule map is empty. Present empty buckets and the
root and fallback stages remain visible. Guarded V 0.5.3 `837e39b`
builds of `css/rule_bucket_iterator_test.v` with `-memory-limit 10G
-enable-globals -cc clang -cflags -O0 -w -n -nocache` and executions
with and without `VOX_RETAIN_EMPTY_RULE_INDEX_WALKS=1` passed under
default GC and `-gc none`. All build, test and guard exits were zero.

Both production builds used 33 parallel C units with `-prod`. On
`43513a0643758453`, three diagnostic pairs showed at least 32,768
skipped index walks per candidate, identical PNGs and slightly higher
candidate instruction counts in each pair. Separate LibJS probes
reached generations 1095 and 1080. A later shared build
`9e21a59aacad6ab1` reached 1155 with at least 32,768 skips. No probe
initialized JavaScriptCore or recorded native cache hits.

Each build ran seven alternating unprofiled pairs with
`tools/measure_load_parallelism.py` on manifest `d420582bd13144bc`,
windowed LibJS, fresh profiles and HTTP caches, OS caches retained,
33-row and Sponsor readiness, fresh launch through 2× PNG. Skipping
ran first on odd pairs. All 28 PNGs matched `f8113a9e15ab444a`.
Browser, driver and guard exits were zero.

| Build and iterator | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| 43513a06 skip | 3778, 4979, 4846, 4488, 3556, 2779, 2678 | 3778 | 33264636111 |
| 43513a06 control | 2797, 5597, 5153, 4741, 2781, 2735, 2758 | 2797 | 32004993399 |
| 9e21a59a skip | 2665, 2819, 2939, 3505, 2954, 3233, 2810 | 2939 | 31781576715 |
| 9e21a59a control | 2963, 3149, 3071, 2984, 3183, 2958, 2923 | 2984 | 31628129889 |

On 18 CPUs load ranged from 20.4 to 26.4 and then 11.8 to 13.3.
Pairs 1, 5 and 6 regressed on the first build and 4 and 6 on the
second. Runs with 163 requests repeated two Vinix README image redirects
and both destinations, including one unarchived 404. Runs with 164 also
repeated the sidebar request. The second cohort served 159 requests
except candidate 4 with 163. Neither cohort establishes a whole-page
saving. Keep the two builds separate.

On `43513a06`, seven alternating windowed 1024×768 1× pairs with
one-second settle used `tools/github_hydrated_render.py`. Vox ended
after audit and exit, Brave at CDP PNG delivery before audit and exit.

| Engine | Launch to capture ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3908, 4200, 3760, 3805, 3726, 3713, 3623 | 31486018614, 31810761768, 31316875869, 32112651236, 31539164830, 30766322093, 31187942248 | 1, 1, 1, 1, 1, 1, 0 |
| Brave | 2519, 2459, 2401, 2550, 2479, 2611, 2453 | 20907060791, 21034529698, 21068072971, 21217017679, 20960382409, 21210312501, 20956468485 | 1, 1, 2, 2, 2, 1, 1 |

Medians were 3760 and 2479 ms, with observed process-tree lower bounds
of 31,486,018,614 and 21,034,529,698 instructions. Highest observed Vox
divided by lowest observed Brave was 1.536 with no Vox upper bound.
Load ranged from 15.6 to 22.3. All browser exits were zero and all
content audits passed. Every capture missed its unchanged reference by
62,776 Vox or 76,857 Brave pixels. Driver and guard exited 1.
No acceptance.

Live GitHub on the first build ran LibJS generation 1016, 81 modules,
no JavaScriptCore context, zero native cache hits and no reported errors.
The audit found 35 rows, latest commit, README and 56 commit links.
Browser and guard exited zero. The executable changed during subsequent
smoke checks, invalidating that check. Pinned second-build smoke exited
1 with 8/11 passing and unchanged inline-node, ordered-list and
text-decorations differences of 6106, 2345 and 9976 pixels.
Local commands, pins, requests and results are in
`docs/performance/github-libjs-20261215-0100.json`.

## Reusing a redirected image within one document, 2026-12-15

`2b65b156b` retains the first response headers for an unmodified
single-hop image redirect ending in HTTP 200. The current document's
image loader must recognize the exact retained response. Replay checks
both requests and both sets of response headers. Longer chains and
failed requests retain their previous behavior.

Guarded V 0.5.3 `837e39b` tests passed under default GC and `-gc none`.
The network tests used `v -memory-limit 10G -enable-globals -cc clang
-cflags -O0 -w -n -nocache` on `browsernet/accept_test.v`, including a
two-redirect fixture. Browser tests used
`VOX_CHROME_TEST_FILE=resources/async_images_test.v sh tools/test_address_bar.sh -b c -cc clang -memory-limit 10G -w -n -nocache`
and ran with reuse enabled and disabled. Builds, runs and guards exited
zero. The 33-unit parallel C production build `fb5db93e0cf26144` used
`-prod` and included the change before commit, with identical build
input hashes at build start and verification.

On frozen GitHub manifest `d420582bd13144bc`, separate diagnostic
launches executed LibJS generations 1109 and 1098 with no JavaScriptCore
context and zero native cache hits. The enabled trace reported reuse
of the first Vinix README screenshot. It served 161 requests versus
163 with `VOX_DISABLE_IMAGE_REDIRECT_REPLAY=1`. Both repeated the
second image's redirect and unarchived 404. Three additional diagnostic
pairs with one second settle saw no enabled reuse and only one control
with duplicate image requests. All eight diagnostic PNGs matched.

Seven alternating unprofiled pairs used `tools/measure_load_parallelism.py`,
windowed LibJS, fresh private profiles and HTTP caches, retained OS
caches, 33-row and Sponsor readiness and fresh launch through 2× PNG.
Reuse ran first in odd pairs.

| Redirect reuse | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Enabled | 2865, 2845, 3144, 3248, 3189, 3616, 3162 | 3162 | 31829401247 |
| Disabled | 3099, 4034, 3059, 3252, 3241, 3189, 3000 | 3189 | 31768104481 |

All 14 PNGs matched `f8113a9e15ab444a`. Browser, driver and guard exits
were zero. On 18 CPUs load ranged from 11.7 to 13.3. All runs served
159 requests except enabled pair 6 with 161 and disabled pair 2 with
163. Pairs 3, 6 and 7 regressed. The median fell 0.84% while observed
instructions rose slightly. The request savings are conditional and
these runs establish no whole-page speedup.

Seven alternating 1024×768 windowed 1× pairs with one second settle
used `tools/github_hydrated_render.py`. Vox ended after document audit
and exit. Brave ended at CDP PNG delivery before audit and exit.

| Engine | Launch to capture ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4078, 5338, 5337, 5547, 4979, 3607, 3758 | 32041687988, 31206189866, 32039056128, 32046235880, 31163864541, 30947799478, 31381305272 | 0, 1, 0, 0, 0, 1, 1 |
| Brave | 2584, 3288, 3009, 3080, 2782, 2616, 2257 | 20863749391, 20732379362, 21018675159, 20539929297, 20804232137, 20983036313, 20523548868 | 1, 1, 2, 2, 1, 2, 3 |

Medians were 4979 and 2782 ms, with process-tree instruction lower
bounds of 31,381,305,272 and 20,804,232,137. Highest observed Vox
divided by lowest observed Brave was 1.561 with no Vox upper bound.
Load ranged from 12.9 to 20.0 during concurrent builds. Browser exits
were zero and all content audits passed. Every capture missed its
unchanged reference by 62,776 Vox or 76,857 Brave pixels. Driver and
guard exited 1. No acceptance.

Fresh live GitHub ran LibJS generation 997 with 81 modules, no
JavaScriptCore context, zero native cache hits and no reported errors.
It showed 35 rows, 56 commit links, latest commit and README. Browser
and guard exited zero. Same-size SVG replacement passed pixel-exactly.
Smoke exited 1 with 8/11 passing and the same inline-node, ordered-list
and text-decorations differences of 6106, 2345 and 9976 pixels.
Local commands, pins, requests and results are in
`docs/performance/github-libjs-20261215-0116.json`.

## Ordered LibJS namespace lookup, 2026-12-15

`2a362ef16` uses comparison sorting and binary search for namespaces
with at least 16 exports. Both use UTF-16 code-unit order. Encountering
a numeric key during search falls back to exact matching within the
remaining interval. The optional hash index still takes precedence.
`VOX_LIBJS_ORDERED_MODULE_NAMESPACE=0` restores insertion sorting and
scanning with the same code-unit comparator.

Guarded V 0.5.3 `837e39b` builds used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache`. All nine runs of
`libjs/module_graph_test.v` passed across scan, ordered and hash lookup
with default GC, `-gc none` and `-prealloc -gc none`.
`libjs/code_cache_test.v` passed in both ordinary GC modes. Compiler,
runtime and guard exits were zero. The preallocated build warned about
existing unsafe calls in fast_push.v. The unchanged
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
matched 99/100 and exited 1 with the known classes.js constructor
uses-this-from-environment mismatch.

Production `9c7c2c4b2df4b301` used 33 parallel C units with `-prod`.
Separate GitHub diagnostics on manifest `d420582bd13144bc` reached
LibJS generations 1100 and 1148 without a JavaScriptCore context or
native cache hits. Three pairs with stage flags alone emitted no
thread counters. Three pairs with instruction profiling also enabled
gave the following inclusive thread counts.

| Lookup | Large namespace reads | Lookup instructions | Sort instructions across 79 namespaces per run |
| --- | --- | --- | --- |
| Ordered | 10897, 10844, 10689 | 178000463, 177918538, 175100147 | 1269342, 1293432, 1280995 |
| Scan | 10775, 10802, 10631 | 190038429, 191707463, 187261650 | 1246388, 1248391, 1276971 |

Measured instructions per read fell from 17,667 to 16,374 (7.3%).
This includes tracing overhead. Sort cost rose slightly. All 14
diagnostic PNGs matched.

Seven alternating unprofiled pairs used `tools/measure_load_parallelism.py`,
windowed LibJS, fresh private profiles and HTTP caches, OS caches retained,
33-row and Sponsor readiness and fresh launch through 2× PNG. Ordered
lookup ran first on odd pairs.

| Lookup | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Ordered | 3955, 3974, 4108, 4576, 4285, 5385, 3967 | 4108 | 33405506767 |
| Scan | 4049, 3866, 4637, 4265, 4317, 4550, 4721 | 4317 | 32933989422 |

All 14 PNGs matched `f8113a9e15ab444a`. Browser, driver and guard exits
were zero. All runs served 161 requests except ordered pair 6 with 162.
Pairs 2, 4 and 6 regressed. Median elapsed time fell 4.8% and median
observed instructions rose 1.4%. Load ranged from 47.8 to 58.3 on 18
CPUs. The whole-page timing difference remains inconclusive.

The seven-pair `tools/github_hydrated_render.py` comparison stopped on
pair five. Both engines launched fresh and windowed at 1024×768, 1×
and one second settle. Vox ended after document audit and exit. Brave
ended at CDP PNG delivery before audit and exit.

| Engine | Launch to capture ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5192, 5123, 4839, 4840, 5053 | 32855512748, 32251629712, 31969313421, 33294784027, 31456871323 | 1, 0, 1, 1, 0 |
| Brave | 3168, 2981, 2912, 3000, 3053 | 21068655462, 20962638672, 21215255369, 21030206808, 21076357133 | 1, 2, 3, 2, 1 |

All ten content audits passed. All captures differed from unchanged
references by 62,776 Vox or 76,857 Brave pixels. Brave's fifth shutdown
watchdog expired with exit 2. Other browsers exited zero. Driver and
guard exited 1. Process-tree counts are lower bounds. No retry or
acceptance.

Live GitHub ran LibJS generation 1094 with 81 modules, no JavaScriptCore
context, zero native cache hits and no reported errors. It showed 35
rows, 56 commit links, latest commit and README. Browser and guard
exited zero. The executable changed during subsequent smoke checks.
A separately pinned run on `819e91fb08c3dd94` exited 1 with 8/11 passing
and unchanged inline-node, ordered-list and text-decorations differences
of 6106, 2345 and 9976 pixels. Commands, counters and attempts are local
in `docs/performance/github-libjs-20261215-0131.json`.

## Integer RegExp lastIndex, 2026-12-15

`131c4c0ee` reads the single writable integer lastIndex slot directly
during built-in RegExp execution. Only this non-reentrant case reuses
the slot for a global or sticky write. Other values keep ordinary
conversion and checked writes, including when conversion makes the
property read-only. `VOX_LIBJS_DIRECT_REGEXP_LAST_INDEX=0` restores
the generic path.

Guarded V 0.5.3 `837e39b` builds used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache`. With the switch both ways,
`libjs/regexp_replace_result_test.v`, `libjs/regexp_execution_test.v`
and `libjs/code_cache_test.v` passed with default GC and `-gc none`.
Replacement tests also passed with `-prealloc -gc none` despite the
existing fast_push.v unsafe-call warning. Build, runtime and guard exits
were zero. The unchanged `v -memory-limit 10G -enable-globals run
tools/libjs_ast_corpus.v --all` exited 1 with 99/100 matches and the
known classes.js difference.

The initial function profile saw 32,863 Symbol.replace calls. Separate
probes of production `b1a3ab85afd5398c` (33 parallel C units, `-prod`)
on GitHub manifest `d420582bd13144bc` reached LibJS generations 1102
and 1118 without a JavaScriptCore context or native cache hits.
Three alternating RegExp diagnostic pairs gave these thread counts.

| Path | Executions | Instructions inside traced matches |
| --- | --- | --- |
| Direct | 71665, 72025, 71650 | 362325821, 363537817, 361835168 |
| Generic | 71988, 72650, 78457 | 392002068, 395509473, 431079640 |

All 215,340 candidate executions qualified. Mean measured instructions
per execution fell from 5462 to 5051 (7.5%). Pattern mix varied. For
the whitespace escape alone each candidate averaged 3055–3059 versus
3624–3631 instructions. All six PNGs matched.

Seven alternating unprofiled pairs used `tools/measure_load_parallelism.py`,
windowed LibJS, fresh private profiles and HTTP caches, OS caches retained,
33-row and Sponsor readiness and fresh launch through 2× PNG. Direct
access ran first on odd pairs.

| Path | Runs in ms | Median ms | Median observed instructions |
| --- | --- | ---: | ---: |
| Direct | 4530, 4022, 4414, 4346, 3976, 4429, 4266 | 4346 | 33536340518 |
| Generic | 4742, 4617, 4369, 4191, 4004, 4221, 4238 | 4238 | 33445853187 |

All 14 PNGs matched `f8113a9e15ab444a`. Browser, driver and guard
exits were zero. Direct runs served 161, 159, 161, 161, 159, 162 and
161 requests. Controls served 161 each. Pairs 3, 4, 6 and 7 regressed.
Median elapsed time rose 2.6% and median observed instructions rose
0.27%. Load ranged from 79.6 to 103.5 on 18 CPUs. The focused saving
does not establish a whole-page gain.

Seven alternating 1024×768 windowed 1× pairs with one second settle
used `tools/github_hydrated_render.py`. Vox ended after document audit
and exit. Brave ended at CDP PNG delivery before audit and exit.

| Engine | Launch to capture ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4785, 4984, 5124, 4993, 4860, 4888, 4975 | 32152989814, 32193220896, 32325782172, 32497306796, 32022245731, 32213123273, 32597224191 | 1, 0, 0, 0, 0, 1, 1 |
| Brave | 3147, 2918, 6105, 4472, 3639, 3140, 2951 | 21635047455, 21095489975, 21307479634, 21536050019, 20931788157, 20809470000, 21384183066 | 2, 2, 2, 0, 2, 1, 2 |

Medians were 4975 and 3147 ms with process-tree instruction lower
bounds of 32,213,123,273 and 21,307,479,634. Highest observed Vox
divided by lowest observed Brave was 1.566 with no Vox upper bound.
Load ranged from 90.5 to 106.7. All browser exits were zero and all
content audits passed. Vox missed its unchanged reference by 62,776
pixels each time. Brave missed by 76,859 on pairs 3, 4 and 6 and
76,857 elsewhere. Driver and guard exited 1. No acceptance.

Fresh live GitHub ran LibJS generation 1010 with 81 modules, no
JavaScriptCore context, zero native cache hits and no reported errors.
It showed 35 rows, 56 commit links, latest commit and README. Browser
and guard exited zero. Smoke exited 1 with 8/11 passing and unchanged
inline-node, ordered-list and text-decorations differences of 6106,
2345 and 9976 pixels. Commands, pins and results are local in
`docs/performance/github-libjs-20261215-0148.json`.

## Retaining identical flat style lists, 2026-12-15

Commit `f9fa50e1b` compares ordered keyword, string and identifier
lists with identical separators and collapsibility. Resource graphs still
require identity. `VOX_RETAIN_LAYOUT_LIST_IDENTITY=1` restores the control.
The standalone retained style test compile exited 1 for the missing
shared fixture. Including `computed_query_fixture` from
`css/computed_style_query_test.v` with `css/retained_layout_style_test.v`
passed both modes with default GC and `-gc none`. Guarded V 0.5.3
`837e39b` used `-memory-limit 10G -enable-globals -cc clang -cflags -O0
-w -n -nocache`. All four runtime and both combined build exits were zero.

Production Vox `5595f3d36edeee76` (33 parallel C units, `-prod`) built
across the commit with unchanged build input hash `afa82b3579372250`.
Separate LibJS probes recorded generations 1124 and 1130, no JavaScriptCore
context and zero native cache hits. On replay `d420582bd13144bc` three
diagnostic pairs matched 644, 162 and 616 lists versus zero in controls.
First differing style inputs fell to 28, 26 and 28 from 592, 400 and
400. Layout scheduling varied. A separate candidate probe still spent
3,165 million traced instructions in two passes for offsetWidth.

Seven unprofiled alternating pairs in `tools/measure_load_parallelism.py`
used windowed LibJS, fresh private profiles and HTTP caches, retained OS
caches, 33 rows and Sponsor readiness, from launch through 2× PNG.
Reuse ran first on odd pairs.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Reuse | 3401, 2675, 2876, 3029, 3065, 2953, 3432 | 33126143504, 31320563511, 31161532132, 31307599057, 31312719023, 31319001962, 31700893822 |
| Control | 2815, 2795, 2877, 3032, 3235, 3529, 3625 | 31799288883, 31753189056, 31430516555, 31639773550, 31764588266, 32133315916, 33064741329 |

Median instructions fell 1.4% from 31,764,588,266 to 31,319,001,962.
Elapsed medians were 3032 and 3029 ms. Pair 1 regressed on both
metrics. Load ranged from 17.6 to 23.8 on 18 CPUs. Each run served
159 requests except reuse 1 and control 7 with 161. All 14 PNGs and
six diagnostic PNGs matched `f8113a9e15ab444a`. Browser, driver and
guard exits were zero. The elapsed difference is within run variation.

Seven alternating 1024×768 windowed 1× pairs in
`tools/github_hydrated_render.py` used one second settle and fresh launches.
Vox included document audit and exit. Brave `a60f555df42e93cd` ended
at CDP PNG delivery before audit and exit.

| Engine | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5270, 4894, 5657, 6045, 5017, 5773, 4994 | 31880629528, 32550807335, 32314272259, 32320649386, 31438391571, 32050541151, 30938471115 | 0, 1, 0, 0, 1, 1, 1 |
| Brave | 2982, 2993, 2973, 3400, 3298, 3171, 3090 | 21580212705, 21145132672, 21302702695, 21081038972, 21303189434, 20817740734, 21212425517 | 2, 2, 1, 0, 0, 1, 0 |

Medians were 5270 and 3090 ms. Process-tree instruction lower bounds
had medians of 32,050,541,151 and 21,212,425,517. Highest observed
Vox over lowest observed Brave was 1.564 with no Vox upper bound.
Load ranged from 17.6 to 27.7. All browser exits were zero and all
content audits passed. Unchanged references differed by 62,776 pixels
for Vox and 76,857 for Brave (76,859 on pair 7). Driver and guard
exited 1. The comparison failed acceptance.

Fresh live GitHub executed LibJS generation 1089 with 81 modules,
zero native cache hits, no JavaScriptCore context and no reported errors.
It had 35 rows, 56 commit links, latest commit and README. Browser and
guard exited zero. Smoke exited 1 with 8/11 passing and unchanged
inline-node, ordered-list and text-decorations differences of 6106,
2345 and 9976 pixels. Local commands, hashes and results are in
`docs/performance/github-libjs-20261215-0224.json`.

## DOM interface name checks, 2026-12-15

On the previous production executable `5595f3d36edeee76`, a traced
offsetWidth flush used 3954 million instructions, including 1925 million
in flow layout. A separate sample of the replay found repeated DOM
interface checks. Commit `5b737ad92` tests local names before reading
optional namespaces. `VOX_NAMESPACE_FIRST_NODE_CHECKS=1` restores the
original order. Guarded V 0.5.3 `837e39b` builds of
`dom/node_name_check_test.v` with `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache` passed both orders under default
GC and `-gc none`. Compiler, test and guard exits were zero.

The published `-prod` executable `ec55ba91c35781a7` used 33 parallel
C units and build inputs `b4cbf4d1710e3eab`. LibJS probes recorded
generations 1106 and 1109 with no JavaScriptCore context or native cache
hits. The two offsetWidth passes still took 3139 and 3142 million
instructions in total respectively. Three separate diagnostic pairs
logged at least 524289, 589825 and 524289 skipped namespace lookups
with local names first, sampled every 65536 misses. Controls logged none.

Seven alternating unprofiled pairs on frozen manifest `d420582bd13144bc`
used `tools/measure_load_parallelism.py`, windowed LibJS, private fresh
profiles and HTTP caches, retained OS caches, 33 rows and Sponsor
readiness, launch through 2× PNG. Local names ran first on odd pairs.

| First check | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Local name | 4646, 3836, 3438, 3470, 3363, 4370, 3553 | 31498423731, 31841800920, 31162411720, 33022240457, 31346573809, 33088596191, 32008119873 |
| Namespace | 4675, 3824, 3623, 4121, 3227, 3436, 3903 | 32632966083, 33090768003, 32676236866, 33567464160, 31076213604, 31501146300, 33550707222 |

Observed medians fell from 3824 to 3553 ms and from 32,676,236,866
to 31,841,800,920 instructions. Time regressed on pairs 2, 5 and 6
and instructions on 5 and 6. Request totals were 161, 159, 159, 161,
159, 161, 161 versus 161, 161, 161, 161, 159, 159, 161. Load was
18.7–24.5 on 18 CPUs. Scheduling and request variation limit attribution
of the 7.1% elapsed difference. All 14 unprofiled and six diagnostic
PNGs matched `f8113a9e15ab444a`. Browser, driver and guard exits were zero.

Seven alternating windowed 1024×768 pairs in
`tools/github_hydrated_render.py` used 1× capture and one second settle.
Launch costs included audit and exit for Vox. Brave `a60f555df42e93cd`
ended at CDP PNG delivery before audit and exit.

| Engine | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4935, 5268, 5312, 5007, 5010, 5189, 5427 | 31645814239, 31974707516, 32066635794, 31610286524, 32209795578, 32059061572, 32299342923 | 1, 1, 0, 1, 0, 1, 1 |
| Brave | 2977, 3004, 3135, 3243, 2913, 3556, 2925 | 20923877285, 21326452850, 21393858899, 21099839489, 21018068706, 21344005500, 21078550359 | 0, 0, 1, 3, 3, 1, 3 |

Medians were 5189 and 3004 ms and process-tree lower bounds of
32,059,061,572 and 21,099,839,489 instructions. Highest observed Vox
over lowest Brave was 1.544 without a Vox upper bound. Load was
18.8–24.8. All browser exits were zero and all content audits passed.
Vox differed from its unchanged reference by 62,776 pixels each time.
Brave differences were 76,859, 76,857, 208,658, 76,857, 76,857,
76,859 and 76,859. Driver and guard exited 1. No acceptance.

Live GitHub executed LibJS generation 1007 with 81 modules, zero native
cache hits, no JavaScriptCore context and no reported errors. It showed
35 rows, 56 commit links, latest commit and README. Browser and guard
exited zero. Smoke exited 1 with 8/11 passing and unchanged inline-node,
ordered-list and text-decorations differences of 6106, 2345 and 9976
pixels. Local commands, pins and results are in
`docs/performance/github-libjs-20261215-0242.json`.

## Copying short inline layouts, 2026-12-15

Commit `755fbbc1e` uses a fixed lookup for up to eight glyph-run
references across all lines, including intrinsic runs. It clones each
distinct run once in the target owner. Larger copies keep the temporary
map. `VOX_RETAIN_LAYOUT_GLYPH_MAP=1` restores that path for all copies.

The guarded `layout/inline_layout_workspace_test.v` suite passed both
paths with V 0.5.3 `837e39b`, default GC, `-gc none` and the production
compiler's `-prealloc -gc none`. Flags included `-memory-limit 10G
-enable-globals -cc clang -cflags -O0 -w -n -nocache`. Updating the
local runner during compilation interrupted its first shell invocation
with 127. The compiled default binary then ran both modes. All three
compiler, six test and corresponding guard exits were zero. Preallocation
reported existing unsafe-call warnings in fast_push.v and parser_lists.v.

The production executable `7ccb987534b26820` used 33 parallel C units,
`-prod` and build inputs `036357200c72634a`. LibJS probes recorded
generations 1134 and 1128 with zero native cache hits and no
JavaScriptCore context. The two offsetWidth passes took 3138 million
traced instructions in total versus 3160 million in the control.
Three alternating diagnostic pairs each logged at least 18,433 short
copies including empty snapshots, sampled every 1024 calls. Controls
logged none.

Seven unprofiled alternating pairs in `tools/measure_load_parallelism.py`
used replay `d420582bd13144bc`, windowed LibJS, private fresh profiles
and HTTP caches, retained OS caches, 33 rows and Sponsor readiness,
launch through 2× PNG. Short copies ran first on odd pairs.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Short copies | 5647, 5125, 5831, 6179, 5813, 5898, 5878 | 32412694994, 32849155750, 32982630339, 32561317090, 32037464084, 32813682751, 32379995427 |
| Map | 5514, 5283, 5940, 5779, 5909, 6210, 5971 | 32533035950, 32969778760, 33154430987, 33278151252, 32593029389, 34178428354, 32530305522 |

Median observed instructions fell 1.24% from 32,969,778,760 to
32,561,317,090 with lower counts in all seven pairs. Median elapsed
time fell from 5909 to 5831 ms with regressions in pairs 1 and 4.
Load ranged from 89.1 to 129.3 on 18 CPUs, limiting timing conclusions.
Each run served 162 requests except control 6 with 161. All 14 PNGs
and six diagnostic PNGs matched `f8113a9e15ab444a`. Browser, driver
and guard exits were zero.

The seven-pair `tools/github_hydrated_render.py` comparison stopped
in pair 2. Windowed 1024×768 fresh launches used 1× capture and one
second settle. Vox included document audit and exit. Brave
`a60f555df42e93cd` ended at CDP PNG delivery before audit and exit.

| Pair | Browser | Elapsed ms | Observed instructions | Missing final samples | Exit |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Vox | 6163 | 32272885651 | 1 | 0 |
| 1 | Brave | 3432 | 21668799610 | 1 | 0 |
| 2 | Brave | 3177 | 20987337549 | 3 | 2 |

Process-tree totals are lower bounds. Pair 1 loads were 97.1 and
98.2. Brave's teardown watchdog expired after the second screenshot.
The failed record lacks the initial load. All three content audits
passed. Vox differed from its unchanged reference by 62,776 pixels
and Brave by 76,857 both times. Driver and guard exited 1. No retry,
browser median or acceptance claim.

Live GitHub executed LibJS generation 1093 with 81 modules, no
JavaScriptCore context, zero native cache hits and no reported errors.
It showed 35 rows, 59 commit links, latest commit and README. Browser
and guard exited zero. Smoke exited 1 with 8/11 passing and unchanged
inline-node, ordered-list and text-decorations differences of 6106,
2345 and 9976 pixels. Local commands, pins and results are in
`docs/performance/github-libjs-20261215-0302.json`.

## Atomic inline display checks, 2026-12-15

Commit `a71e37fd6` skips display resolution for unstyled inline flow
and avoids rechecking flex and grid after establishing inline flow.
Replaced elements and markers still take precedence.
`VOX_RETAIN_ATOMIC_INLINE_DISPLAY=1` restores the general check.

Guarded V 0.5.3 `837e39b` builds used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache`. The first fixture expected an
unnamespaced input to be an HTML control and failed both paths with
exit 1. The corrected test checks both namespaces. Combined
`layout/atomic_inline_test.v` and `layout/intrinsic_width_only_test.v`
passed both paths with default GC and `-gc none`. Both compilers and
all four corrected tests and guards exited zero.

The benchmark used production executable `24de35833fa99c8c` with
33 parallel C units, `-prod` and build inputs `d11772d06ae55924`.
This build included the change before commit. Separate LibJS probes
recorded generations 1118 and 1108, no JavaScriptCore context and zero
native cache hits. The two offsetWidth passes took 3124 million traced
instructions in total versus 3143 million for the control. Three
diagnostic pairs logged at least 196609, 131073 and 131073 inline flow
checks on the new path, sampled every 65536. Controls logged none.

Seven alternating unprofiled pairs in `tools/measure_load_parallelism.py`
used frozen manifest `d420582bd13144bc`, windowed LibJS, private fresh
profiles and HTTP caches, retained OS caches, 33 rows and Sponsor
readiness, from launch through 2× PNG. Candidate ran first on odd pairs.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Inline flow | 3710, 4750, 4455, 4235, 3806, 2326, 2636 | 31840270105, 32578026795, 33585607697, 32555046572, 31704222403, 30876244265, 31140827863 |
| General | 3434, 2761, 4369, 4282, 4044, 3011, 2727 | 33146140206, 31503393719, 32806097291, 33402752493, 32561844382, 31020641879, 31296037867 |

Median elapsed time regressed 10.8% from 3434 to 3806 ms despite faster
pairs 4–7. Median observed instructions fell 2.2% from 32,561,844,382
to 31,840,270,105 with regressions on pairs 2 and 3. Requests were
159, 161, 161, 161, 159, 159, 159 versus 161, 159, 161, 161, 161,
159, 159. Load ranged from 22.1 to 24.2 on 18 CPUs. Control times
varied from 2727 to 4369 ms. No elapsed improvement established.
All 14 PNGs and six diagnostic PNGs matched `f8113a9e15ab444a`.
Browser, driver and guard exits were zero.

Seven alternating windowed 1024×768 pairs in
`tools/github_hydrated_render.py` used 1× capture and one second settle.
Fresh launch costs included audit and exit for Vox. Brave
`a60f555df42e93cd` ended at CDP PNG delivery before audit and exit.

| Engine | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3810, 3649, 3800, 3714, 3717, 3996, 3812 | 30475835924, 30691696974, 30416770153, 30530870388, 31148466393, 30782663964, 30688639225 | 1, 0, 1, 1, 0, 1, 0 |
| Brave | 2611, 2669, 2402, 2376, 2474, 2931, 2690 | 20644744135, 20659670396, 20918120872, 21017721586, 20737896664, 21198354621, 20854615921 | 2, 3, 1, 1, 1, 1, 1 |

Medians were 3800 and 2611 ms with process-tree lower bounds of
30,688,639,225 and 20,854,615,921 instructions. Highest observed Vox
over lowest Brave was 1.509 without a Vox upper bound. Load ranged
from 18.1 to 24.4. All browser exits were zero and all content audits
passed. Vox and Brave differed from their unchanged references by
62,776 and 76,857 pixels respectively every time. Driver and guard
exited 1. No acceptance.

Pins held through the paired runs. The subsequent live launch exited
zero but failed its final executable hash check. A fresh live launch
on production `c7c51247810e4b1e` timed out at 120 seconds, guard exit 1.
A separate diagnostic under a bundle lease on that executable ran
LibJS generation 1017 with 81 modules, zero native cache hits, no
JavaScriptCore context and no reported errors. It showed 35 rows, 57
commit links, latest commit and README. Browser and guard exited zero.
The timeout remains unexplained. Smoke on this build exited 1 with
8/11 passing and unchanged inline-node, ordered-list and text-decorations
differences of 6106, 2345 and 9976 pixels. Local commands, hashes and
results are in `docs/performance/github-libjs-20261215-0339.json`.

## Global RegExp replacement reset, 2026-12-15

A separate LibJS profile on `c7c51247810e4b1e` counted 34,203
Symbol.replace calls. Commit `4fc581d6f` rechecks the receiver after
replacement coercion and flags lookup. It writes zero directly only for
the same ordinary RegExp with a sole writable integer lastIndex slot
and adequate stack space. `VOX_LIBJS_GENERIC_REPLACE_RESET=1` keeps
the general setter and the same bytecode cache identity.

Guarded V 0.5.3 `837e39b` builds used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache`. Both paths passed
`libjs/regexp_replace_result_test.v` and `libjs/code_cache_test.v` with
default GC and `-gc none`. Replacement tests also passed with
`-prealloc -gc none`, with existing unsafe-call warnings in fast_push.v
and parser_lists.v. All five compiler and ten runtime and guard exits
were zero. `v -memory-limit 10G -enable-globals run
tools/libjs_ast_corpus.v --all` and its guard exited 1 with 99/100
matches and the known classes.js difference.

Production `89c1c30040d9c330` used 33 parallel C units, `-prod`,
build inputs `3c4c0f2df42d7a52` and a shared bundle lease. Separate
LibJS probes recorded generations 1091 and 1098 with no JavaScriptCore
context or native cache hits. Three alternating diagnostic pairs on
frozen manifest `d420582bd13144bc` measured the reset helper alone.

| Path | Global resets | Traced thread instructions |
| --- | --- | --- |
| Direct | 18473, 20149, 18934 | 37205192, 40625228, 38149775 |
| General | 18299, 18713, 20163 | 40819625, 41731943, 44993153 |

All 57,556 candidate resets qualified. Mean observed instructions per
reset fell from 2231 to 2015 including measurement overhead. No control
used the shortcut.

Seven alternating unprofiled pairs in `tools/measure_load_parallelism.py`
used windowed LibJS, fresh private profiles and HTTP caches, retained
OS caches, 33 rows and Sponsor readiness, launch through 2× PNG.
Direct ran first on odd pairs.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Direct | 3077, 3429, 3722, 3335, 3718, 3172, 3628 | 31149746674, 31923868300, 32961185635, 31328268753, 33205387616, 31188958712, 33291061363 |
| General | 3221, 3490, 3499, 3143, 3856, 3910, 3069 | 30964397604, 33025116852, 31488818471, 31082515617, 32719602908, 33575432100, 31237495403 |

Median elapsed time fell from 3490 to 3429 ms with regressions in
pairs 3, 4 and 7. Median observed instructions rose 1.4% from
31,488,818,471 to 31,923,868,300. Request counts were 159, 159,
161, 159, 161, 159, 161 versus 159, 161, 159, 159, 161, 161, 159.
Load ranged from 29.3 to 37.0 on 18 CPUs. Variation exceeds the
focused saving and prevents attributing a page speedup. All 14 PNGs
and six diagnostic PNGs matched `f8113a9e15ab444a`. Browser, driver
and guard exits were zero.

Seven alternating windowed 1024×768 pairs in
`tools/github_hydrated_render.py` used 1× capture and one second settle.
Fresh launch costs included audit and exit for Vox. Brave
`a60f555df42e93cd` ended at CDP PNG delivery before audit and exit.

| Engine | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4144, 4639, 4149, 4038, 4726, 4188, 4061 | 30433107037, 31559178126, 30880175295, 30703929405, 32522232032, 30406000881, 30375555474 | 0, 1, 1, 0, 1, 0, 1 |
| Brave | 2743, 2679, 2724, 2661, 2952, 2872, 2853 | 21040267821, 21107158902, 20669054762, 20775251393, 20968944634, 20857886765, 20863955830 | 1, 1, 1, 1, 3, 3, 1 |

Medians were 4149 and 2743 ms with process-tree instruction lower
bounds of 30,703,929,405 and 20,863,955,830. Highest observed Vox
over lowest Brave was 1.573 without a Vox upper bound. Load ranged
from 25.1 to 31.7. All browser exits were zero and all content audits
passed. Vox and Brave differed from their unchanged references by
62,776 and 76,857 pixels respectively every time. Driver and guard
exited 1. No acceptance.

Live GitHub executed LibJS generation 1017 with 81 modules, zero native
cache hits, no JavaScriptCore context and no reported errors. It showed
35 rows, 57 commit links, latest commit and README. Browser and guard
exited zero. Smoke exited 1 with 8/11 passing and unchanged inline-node,
ordered-list and text-decorations differences of 6106, 2345 and 9976
pixels. Local commands, hashes and results are in
`docs/performance/github-libjs-20261215-0354.json`.

## Rejected combined intrinsic width traversal, 2026-12-15

Experiment `b2a5e4ea0` checked inline workspace closure and intrinsic
width eligibility in one descent, carrying the answer into the same
probe. `VOX_REPEAT_INLINE_WIDTH_WALKS=1` selected the previous path.
Production `c1a3398fcf497c68` (33 parallel C units, `-prod`, build
inputs `28350e77c60affbb`) included the change before commit. Separate
probes showed LibJS generations 1101 and 1126 without JavaScriptCore
contexts or native cache hits. Three diagnostic pairs on replay
`d420582bd13144bc` showed 1962, 1250 and 1250 reused checks versus zero
in controls. Two offsetWidth passes still cost 3100 million traced
instructions versus 3065 million.

Seven alternating unprofiled pairs in `tools/measure_load_parallelism.py`
used windowed LibJS, fresh private profiles and HTTP caches, retained OS
caches, 33 rows and Sponsor readiness, launch through 2× PNG. Combined
checks ran first on odd pairs.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Combined | 3217, 3342, 3831, 3933, 4372, 4311, 4265 | 31183029223, 31248586802, 32366287438, 31939722662, 33589162066, 33458123107, 32742879249 |
| Separate | 3709, 3299, 3134, 3349, 3765, 4173, 4450 | 32670599341, 31170399331, 31207184494, 31107433573, 30680434706, 32498412088, 33894148164 |

Median time rose from 3709 to 3933 ms and instructions from 31,207,184,494
to 32,366,287,438. Both regressed on pairs 2–6. Requests were 159, 159,
159, 159, 161, 161, 161 versus 161, 159, 159, 159, 159, 159, 161.
Load ranged from 31.5 to 79.0 on 18 CPUs. The variation limits attribution
but there was no evidence to retain the added complexity. All 14 PNGs and
six diagnostic PNGs matched `f8113a9e15ab444a`. Browser, driver and guard
exits were zero.

Seven alternating windowed 1024×768 pairs in
`tools/github_hydrated_render.py` used 1× capture and one second settle.
Fresh launch costs included audit and exit for Vox. Brave
`a60f555df42e93cd` ended at CDP PNG delivery before audit and exit.

| Engine | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4157, 3966, 3933, 4071, 3805, 3816, 3821 | 30582680384, 30150621775, 30550991700, 30738424316, 30158455309, 29455365225, 30657622838 | 0, 1, 1, 0, 0, 1, 0 |
| Brave | 2676, 2737, 2645, 2521, 2369, 2654, 2674 | 20647389400, 20684822316, 20875207231, 21123401128, 20747469143, 20849349744, 20947658636 | 2, 3, 3, 3, 2, 3, 1 |

Medians were 3933 and 2654 ms with process-tree instruction lower
bounds of 30,550,991,700 and 20,849,349,744. Highest observed Vox over
lowest Brave was 1.489 without a Vox upper bound. Load ranged from
52.7 to 90.6. All browser exits were zero and all content audits passed.
Vox and Brave differed from unchanged references by 62,776 and 76,857
pixels respectively every time. Driver and guard exited 1. No acceptance.

Live GitHub ran LibJS generation 1023 with 81 modules, zero native
cache hits, no JavaScriptCore context or reported errors, 35 rows,
57 commit links, latest commit and README. Browser and guard exited
zero. Smoke exited 1 with 8/11 passing and unchanged inline-node,
ordered-list and text-decorations differences of 6106, 2345 and 9976
pixels. Local records are in `docs/performance/github-libjs-20261215-0411.json`.

The separate checks were restored with the new nested style test retained.
Guarded V 0.5.3 `837e39b` builds used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache`. The 15 combined tests from
`layout/intrinsic_width_only_test.v` and `layout/inline_measurement_layout_test.v`
passed both settings with default GC and `-gc none`, then passed again
after restoration. Compiler, test and guard exits were zero with existing
pointer-map warnings.

## Retained text membership and style lookup, 2026-12-15

Replacing text while preserving child count reproduced a panic in
`retained_inline_inputs_are_current` at layout/node.v:441. The old text
no longer had a parent to supply its inherited style. The failing test
and guard exited 1, recorded in the 0411 measurements above. Commit
`89fc1dc6b` checks membership first and uses the validated style for
revision and animation checks. `VOX_REPEAT_RETAINED_STYLE_READS=1`
retains repeated lookups with the membership fix active in both paths.

Guarded V 0.5.3 `837e39b` builds of `layout/retained_text_font_owner_test.v`
used `-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n
-nocache`. The three tests passed both paths under default GC and
`-gc none`. All compiler, test and guard exits were zero.

Production `6f7f5c784901c572` used 33 parallel C units, `-prod`, build
inputs `f6695b34a3deff8d` and a shared bundle lease. Separate probes on
frozen manifest `d420582bd13144bc` showed LibJS generations 1104 and
1109 without native cache hits or JavaScriptCore contexts. Two
offsetWidth passes took 3089 million traced instructions versus 3096
million in the control. Each of three diagnostic pairs logged at least
5121 validated styles on the new path, sampled every 1024. Diagnostic
candidate 2 (`3845f9a8e93bfb64`) differed from its control by 131 RGB
pixels in the rectangle (64,390)–(1152,588) at 2048×1536. The cause
is unresolved. The other five diagnostic PNGs matched `f8113a9e15ab444a`.

Seven alternating unprofiled pairs in `tools/measure_load_parallelism.py`
used windowed LibJS, private fresh profiles and HTTP caches, retained
OS caches, 33 rows and Sponsor readiness, launch through 2× PNG.
One lookup ran first on odd pairs.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| One lookup | 3427, 3174, 3403, 3583, 4030, 4187, 3835 | 31199117146, 30167126442, 32499868473, 31643244140, 32536507090, 33735057591, 31706763822 |
| Repeated | 4053, 3729, 3699, 3592, 3426, 3749, 3899 | 32475774193, 32020778659, 31497018851, 33031709059, 31106424161, 32089809973, 32178641129 |

Median elapsed time fell from 3729 to 3583 ms and observed instructions
from 32,089,809,973 to 31,706,763,822. Pairs 5 and 6 regressed on
both metrics and pair 3 on instructions. Requests were 159, 159, 161,
161, 161, 161, 161 versus 161, 161, 159, 161, 159, 161, 161. Load
ranged from 37.5 to 77.7 on 18 CPUs. Variation limits attribution.
All 14 PNGs matched `f8113a9e15ab444a`. Browser, driver and guard
exits were zero.

The seven-pair `tools/github_hydrated_render.py` comparison stopped in
pair 2. Windowed 1024×768 fresh launches used 1× capture and one second
settle. Vox included document audit and exit. Brave `a60f555df42e93cd`
ended at CDP PNG delivery before audit and exit.

| Pair | Browser | Elapsed ms | Observed instructions | Missing final samples | Exit |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Vox | 4769 | 31820823617 | 0 | 0 |
| 1 | Brave | 2887 | 20911555443 | 3 | 0 |
| 2 | Brave | 2901 | 20913571578 | 2 | 2 |

Process-tree counts are lower bounds. Pair 1 loads were 78.9 and
84.2. Brave's teardown watchdog expired after its second screenshot.
The failed record lacks initial load. All three content audits passed.
Vox differed from its unchanged reference by 62,776 pixels. Brave
differed by 76,859 and 76,857. Driver and guard exited 1. No retry,
browser median or acceptance claim.

Live GitHub executed LibJS generation 1008 with 81 modules, zero native
cache hits, no JavaScriptCore context or reported errors, 35 rows,
57 commit links, latest commit and README. Browser and guard exited
zero. Smoke exited 1 with 8/11 passing and unchanged inline-node,
ordered-list and text-decorations differences of 6106, 2345 and 9976
pixels. Local records are in `docs/performance/github-libjs-20261215-0422.json`.

## Device layout scans, 2026-12-15

`5ba0aff89` remembers when no connected light-tree element requires a
device layout check. Membership changes clear the result. A hidden
embedding still requires current styles on every check. All nine tests
in `paint/device_layout_test.v` passed with and without
`VOX_REPEAT_DEVICE_LAYOUT_SCAN=1`, default GC and `-gc none`. Guarded
V 0.5.3 `837e39b` used `-memory-limit 10G -enable-globals -cc clang
-cflags -O0 -w -n -nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
Compiler, test and guard exits were zero.

The leased production executable `620a3c99351181a9` used 33 parallel C
units, `-prod`, and dirty build inputs `b633ad7e11c466bc`. Both paths
used this binary. Separate probes on manifest `d420582bd13144bc`
executed LibJS generations 1096 and 1107 with zero native cache hits
and no JavaScriptCore context. Diagnostic pairs skipped 7/13, 12/19
and 12/19 walks versus zero in controls. The candidate's offsetWidth
layout still took two passes and 3,074 million traced instructions.

Seven alternating unprofiled pairs in `tools/measure_load_parallelism.py`
used fresh windowed LibJS launches through 2× PNG, private profiles and
HTTP caches, retained OS caches, 33 rows and Sponsor readiness. Reuse
ran first on odd pairs. All six diagnostic and fourteen unprofiled
PNGs matched `f8113a9e15ab444a`. Browser, driver and guard exits were zero.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Reuse | 4159, 4070, 3930, 3984, 3590, 3508, 3747 | 33260079244, 32772379282, 33773421189, 33530612739, 31975653163, 31314093325, 32100547907 |
| Rescan | 4141, 4158, 3281, 3825, 3963, 3898, 4000 | 32996580256, 32739708283, 31258634046, 33342491477, 32449410827, 32902946202, 32995298188 |

Medians were 3930 versus 3963 ms and 32,772,379,282 versus
32,902,946,202 instructions. Pairs 1, 3 and 4 regressed on elapsed
time and the first four on instructions. Requests numbered 161 except
reuse 6 and rescan 3 at 159. Load ranged from 59.3 to 80.9 on 18 CPUs.
The small median differences are inconclusive.

`tools/github_hydrated_render.py` alternated seven fresh windowed pairs,
Vox first, with the same archive, private caches, 1024×768 at 1× and
one second settle. Launch through PNG included audit and exit for Vox
and ended at CDP delivery before audit and exit for Brave `a60f555df42e93cd`.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4730, 4854, 4129, 4855, 4535, 4340, 4239 | 32030105365, 31987940770, 30731703722, 32301797509, 31395013159, 31056365642, 30771125411 | 0, 0, 1, 1, 0, 0, 1 |
| Brave | 2957, 2829, 2783, 2720, 2794, 2736, 2656 | 21598213980, 20874742184, 20935171839, 20773141342, 20794607536, 21177581157, 20739920843 | 2, 0, 1, 2, 3, 2, 2 |

Vox was slower in every pair. Median times were 4535 and 2783 ms.
Process-tree instruction lower bounds had medians of 31,395,013,159
and 20,874,742,184. Observed max Vox / min Brave was 1.558, with no
Vox upper bound. Load ranged from 47.8 to 61.0. Every content check
passed and all browsers exited zero. Every Vox PNG differed from its
unchanged reference by 62,776 pixels and every Brave PNG by 76,857.
Driver and guard exited 1. No acceptance claim.

Live GitHub executed LibJS generation 1039 with 81 modules, zero native
cache hits, no JavaScriptCore context or reported errors, 35 rows,
57 commit links, latest commit and README. Browser and guard exited
zero. Smoke exited 1 with 8/11 passing. Inline-node, ordered-list and
text-decorations differed by 6106, 2345 and 9976 pixels as before.
Local records are in `docs/performance/github-libjs-20261215-0438.json`.

## First-letter invalidation, 2026-12-15

`8962bed5d` skips looking for an ancestor that owns a first-letter box
until the document has created or adopted a first-letter record. The
four DOM tests in `dom/pseudo_element_clear_test.v` and twelve in
`layout/first_letter_test.v` passed with and without
`VOX_REPEAT_FIRST_LETTER_WALK=1` under default GC and `-gc none`.
Guarded V 0.5.3 `837e39b` used `-memory-limit 10G -enable-globals -cc
clang -cflags -O0 -w -n -nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
All compiler, test and guard exits were zero.

The leased production binary `0f4cbb3a28da244b` used 33 parallel
`-prod` C units and dirty build inputs `db17b5f1458e2fe8`. Both probes
on archive `d420582bd13144bc` executed LibJS generation 1111 without
native cache hits or JavaScriptCore contexts. Each of three traced
loads skipped 133 walks. Controls ran 133, 133 and 138. The separate
offsetWidth probes still took two passes and 3061 versus 3058 million
instructions. There is no evidence of a reduction in that layout cost.

Seven alternating unprofiled pairs in `tools/measure_load_parallelism.py`
used fresh windowed LibJS launches through 2× PNG, private profiles
and HTTP caches, retained OS caches, 33 rows and Sponsor readiness.
The shortcut ran first on odd pairs. All 14 PNGs and six diagnostic
PNGs matched `f8113a9e15ab444a`. Browser, driver and guard exits were zero.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Shortcut | 4208, 4023, 3929, 4319, 4195, 3041, 2945 | 33477760342, 32839657857, 31861704683, 33622419411, 32286495556, 31406756706, 31187094177 |
| Walk | 4381, 4035, 4323, 4301, 3937, 4108, 3081 | 33351823035, 32913988784, 33619270145, 33425135927, 31798880573, 33736419813, 31237927925 |

Median times were 4023 versus 4108 ms and observed instructions
32,286,495,556 versus 33,351,823,035. Pairs 4 and 5 regressed on both
metrics and pair 1 on instructions. Request counts were 161 except
159 for shortcut 6 and 7 and control 5 and 7. Load ranged from 55.0
to 78.7 on 18 CPUs. Variation and the small number of walks make
attribution of the median difference unreliable.

`tools/github_hydrated_render.py` alternated seven fresh windowed pairs,
Vox first, with private caches, the same archive, 1024×768 at 1× and one
second settle. Vox launch through PNG included audit and exit. Brave
`a60f555df42e93cd` ended at CDP delivery before audit and exit.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3662, 4039, 3940, 3995, 4098, 4009, 4866 | 30415334425, 30616089998, 30972159431, 30508469115, 31211566278, 29662355165, 32041859542 | 1, 0, 0, 1, 1, 0, 1 |
| Brave | 2672, 2692, 2631, 2631, 2562, 2583, 2615 | 21474190821, 21111458290, 20988267386, 20952258546, 20544245061, 20397736480, 21046003461 | 2, 1, 2, 4, 1, 1, 3 |

Vox was slower in every pair with medians of 4009 and 2631 ms.
Process-tree instruction lower bounds had medians of 30,616,089,998
and 20,988,267,386. Observed max Vox / min Brave was 1.571 with no
Vox upper bound. Load ranged from 40.2 to 61.4. All content audits
passed and browser exits were zero. Every capture differed from its
unchanged reference by 62,776 pixels for Vox and 76,857 for Brave.
Driver and guard exited 1. The comparison fails acceptance.

Live GitHub executed LibJS generation 1021 with 81 modules, zero
native cache hits, no JavaScriptCore context or reported errors,
35 rows, 57 commit links, latest commit and README. Browser and guard
exited zero. Smoke exited 1 with 8/11 passing and unchanged inline-node,
ordered-list and text-decorations differences of 6106, 2345 and 9976
pixels. Local results are in `docs/performance/github-libjs-20261215-0456.json`.

## Generated content during incremental layout, 2026-12-15

The initial retained-flow tests failed with and without the empty-record
shortcut. Removing a rule cleared its computed pseudo style before retiring
the old generated box. In-place child lists could keep stale text. Disabling
in-place updates reproduced the intended full build. A first attempt to
rebuild the parent missed the stale child and broke the stray table-row
test. That attempt was discarded.

`6c28efea0` rejected retained children with leftover before/after boxes
and tried skipping pseudo lookups on elements without records.
`749dfd473` removed the slower shortcut and checks both style and box
through one record lookup. The insertion/removal paint oracle now covers
both pseudo-elements. Only the cache-specific test suspends in-place
updates so it actually reaches retained-flow validation.

Guarded V 0.5.3 `837e39b` used `-memory-limit 10G -enable-globals -cc
clang -cflags -O0 -w -n -nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
All three `layout/retained_flow_pseudo_styles_test.v` tests passed under
default GC and `-gc none` on both experimental paths and the final code.
Compiler, runtime and guard exits were zero. The table test passed on
both experimental paths after dropping the parent change. First-letter
and generated bridge tests passed on the initial shortcut under default GC.

The following measurements apply only to the experiment. The leased
production binary `7b9e546447fc021a` used 33 parallel `-prod` C units,
dirty inputs `9eda6af29da202e1` verified at `6c28efea0`. Separate probes
on manifest `d420582bd13144bc` executed LibJS generations 1102 and 1126
with zero native cache hits and no JavaScriptCore context. Both offsetWidth
reads took two passes, 3082 versus 3087 million traced instructions.
Diagnostic loads skipped 2750, 4195 and 4211 empty pseudo clearing loops.

Seven alternating unprofiled pairs in `tools/measure_load_parallelism.py`
used fresh windowed LibJS launches through 2× PNG, private profiles and
HTTP caches, retained OS caches, 33 rows and Sponsor readiness. The
shortcut ran first on odd pairs. Controls used `VOX_REPEAT_EMPTY_PSEUDO_LOOKUPS=1`.
All 14 PNGs and six diagnostic PNGs matched `f8113a9e15ab444a`.
Browser, driver and guard exits were zero.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Shortcut | 3609, 3957, 4050, 4028, 4043, 3855, 4045 | 30221461073, 32118201285, 33292126598, 32657830481, 33057555096, 32560736791, 33448869505 |
| Control | 3771, 3931, 3619, 3681, 3834, 3698, 4306 | 31475539833, 32384646945, 31046783963, 32283307166, 32083235940, 30842078763, 33265878130 |

Medians regressed to 4028 from 3771 ms and to 32,657,830,481 from
32,083,235,940 instructions. Pairs 2–6 regressed on time and 3–7 on
instructions. Requests numbered 161 except 159 for shortcut 1 and 2
and control 1, 3 and 6. Load ranged from 35.4 to 49.4 on 18 CPUs.

The seven-pair `tools/github_hydrated_render.py` run ended in pair 1.
Fresh windowed launches used private caches, 1024×768 at 1× and one
second settle. Vox through PNG, audit and exit took 4820 ms with
32,695,969,712 observed instructions, zero missing final samples and
load 60.2. Brave `a60f555df42e93cd` through CDP PNG delivery before
audit and exit took 3126 ms with 21,584,222,086 observed instructions,
two missing final samples and unavailable initial load. Process-tree
counts are lower bounds. Both content audits passed. The unchanged
references differed by 62,776 and 76,857 pixels. Vox exited zero and
Brave's teardown watchdog terminated it with exit 2. Driver and guard
exited 1. No retry, browser median or acceptance claim.

Live GitHub executed LibJS generation 1012 with 81 modules, zero native
cache hits, no JavaScriptCore context or reported errors, 35 rows,
57 commit links, latest commit and README. Browser and guard exited
zero. Smoke exited 1 with 8/11 passing and unchanged inline-node,
ordered-list and text-decorations differences of 6106, 2345 and 9976
pixels. Local records are in `docs/performance/github-libjs-20261215-0510.json`.

## Rejected short child snapshots, 2026-12-15

`068df5444` stored up to four child pointers directly in layout snapshots.
`cfb701d8d` restored the original builder and kept a test that removes
the first sibling and appends another after taking snapshots of zero
through five children. Earlier macOS sampling captured the shell or
empty Vox call graphs and supplied no performance evidence.

Guarded V 0.5.3 `837e39b` used `-memory-limit 10G -enable-globals -cc clang
-cflags -O0 -w -n -nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
The first reference receiver retained 14,329 bytes in the preallocated
large-vector test on both paths (limit 4096, exit 1). A value receiver
passed. All three `layout/child_snapshot_storage_test.v` tests passed
under default GC, `-gc none` and `-prealloc -gc none` on both experimental
paths and after restoration. The focused SVG switch test in
`layout/document_tree_builder_test.v` passed on both paths before the
receiver change. Successful compiler, test and guard exits were zero.

The following measurements apply to the experiment only. Leased
production binary `a13d742c04b184db` used 33 parallel `-prod` C units,
dirty build inputs `d3159c2c913d8105` verified at `068df5444`. Separate
probes on manifest `d420582bd13144bc` executed LibJS generations 1122
and 1123 without native cache hits or JavaScriptCore contexts. Both
offsetWidth reads took two passes, 3096 versus 3059 million traced
instructions. Three diagnostic loads used 3903, 2581 and 2581 short
snapshots. Controls used zero.

Seven alternating unprofiled `tools/measure_load_parallelism.py` pairs
used fresh windowed LibJS launches through 2× PNG, private profiles
and HTTP caches, retained OS caches, 33 rows and Sponsor readiness.
The shortcut ran first on odd pairs. Controls set
`VOX_REPEAT_SMALL_CHILD_SNAPSHOTS=1`. All 14 unprofiled and six
diagnostic PNGs matched `f8113a9e15ab444a`. Browser, driver and guard
exits were zero.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Short | 3871, 3380, 3209, 3938, 3838, 4133, 3971 | 31900366733, 32647127318, 31164081221, 32921180906, 32910904152, 33818875624, 32951037025 |
| Control | 3883, 3358, 3162, 3382, 3587, 3949, 4131 | 33703546798, 32026295621, 31012436054, 31375835828, 32709440417, 32962605982, 33557055261 |

Pairs 2–6 regressed on both metrics. Median time rose from 3587 to
3871 ms and observed instructions from 32,709,440,417 to 32,910,904,152.
Request counts were 161 except 159 for shortcut 3 and controls 2–4.
Load ranged from 51.1 to 69.0 on 18 CPUs. Contention limits attribution.

`tools/github_hydrated_render.py` alternated seven fresh windowed pairs,
Vox first, with the same archive, private caches, 1024×768 at 1× and
one second settle. Vox launch through PNG included audit and exit.
Brave `a60f555df42e93cd` ended at CDP PNG delivery before audit and exit.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4685, 4796, 4786, 4854, 4678, 4574, 4687 | 32261701671, 31680384955, 31535150657, 32078405268, 31881678044, 31313892104, 31561333108 | 1, 0, 1, 0, 1, 1, 0 |
| Brave | 2888, 2869, 2787, 2919, 2726, 2830, 2741 | 20969366763, 20860787604, 20922955731, 20929953095, 21073143730, 20877885186, 20937031337 | 2, 3, 2, 0, 1, 2, 2 |

Vox was slower in every pair with medians of 4687 and 2830 ms.
Process-tree instruction lower bounds had medians of 31,680,384,955
and 20,929,953,095. Observed max Vox / min Brave was 1.547 with no
Vox upper bound. Load ranged from 45.9 to 61.1. All content audits
passed and browsers exited zero. Each Vox capture differed from its
unchanged reference by 62,776 pixels and Brave by 76,857. Driver
and guard exited 1. The comparison fails acceptance.

Live GitHub executed LibJS generation 1009 with 81 modules, zero native
cache hits, no JavaScriptCore context or reported errors, 35 rows,
57 commit links, latest commit and README. Browser and guard exited
zero. Smoke exited 1 with 8/11 passing and unchanged inline-node,
ordered-list and text-decorations differences of 6106, 2345 and 9976
pixels. Local records are in `docs/performance/github-libjs-20261215-0532.json`.

## Rejected Function.prototype.call dispatch change, 2026-12-15

On restored executable `c833e88f784638f0`, exclusive main-thread stage
deltas attributed 5928 million instructions to JavaScript and bindings
and 3292 million to flow layout. A separate native profile counted
39,101 calls of the builtin named call. Inclusive samples contain
nested work. They cannot measure the cost of looking up the target.

`ffb22ef8b` reused the callable across argument forwarding and dispatch.
`fbcc4c745` restored the previous dispatch and kept the nested call,
bound receiver, proxy revocation and TypeError test. Guarded V 0.5.3
`837e39b` used `-memory-limit 10G -enable-globals -cc clang -cflags -O0
-w -n -nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
All four tests in `libjs/call_argument_forwarding_test.v` passed under
default GC, `-gc none` and `-prealloc -gc none` on both experimental
paths and after restoration. Compiler, test and guard exits were zero.
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and its guard exited 1 with 99/100 exact matches. The known classes.js
constructor dump omitted uses-this-from-environment.

The experimental leased production binary `3b88267019a1742f` used 33
parallel `-prod` C units and dirty build inputs `b0c2611de8dd1fa8`.
Probes on manifest `d420582bd13144bc` executed LibJS generations 1081
and 1069 with zero native cache hits and no JavaScriptCore context.
Three traced loads reused 32,770, 32,602 and 32,707 targets with
forwarded arguments and 8146, 8027 and 8027 on the owning path.

Seven alternating unprofiled `tools/measure_load_parallelism.py` pairs
used fresh windowed LibJS launches through 2× PNG, private profiles
and HTTP caches, retained OS caches, 33 rows and Sponsor readiness.
Reuse ran first on odd pairs. Controls set `VOX_REPEAT_CALL_RESOLUTION=1`.
All 14 captures and six diagnostic PNGs matched `f8113a9e15ab444a`.
Each unprofiled run replayed 159 requests. Browser, driver and guard
exits were zero. Load ranged from 10.6 to 13.2 on 18 CPUs.

| Path | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Reuse | 2527, 2490, 2579, 2146, 2052, 2459, 2546 | 31289199158, 31259984515, 31092903390, 30875673964, 30788292440, 30875829058, 31151963883 |
| Control | 2638, 2495, 2326, 2149, 2027, 2446, 2430 | 31257749516, 31167483670, 31074553017, 31077984632, 30887101335, 31264110356, 30977576924 |

Median time rose from 2430 to 2490 ms and instructions from 31,077,984,632
to 31,092,903,390. Pairs 3 and 5–7 regressed on time and 1–3 and 7 on
instructions. These results do not establish a speedup.

Both browser cohorts below used `tools/github_hydrated_render.py` with
seven alternating fresh windowed pairs, Vox first, same archive, private
caches, 1024×768 at 1× and one second settle. Vox launch through PNG
included audit and exit. Brave `a60f555df42e93cd` ended at CDP PNG delivery
before audit and exit. Process-tree counts are lower bounds without a
Vox upper bound.

| Experimental build | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3285, 3598, 3563, 3870, 3636, 3452, 2926 | 30309731589, 30941009620, 30514736896, 30654416746, 30392619644, 30205342952, 28646712734 | 1, 0, 1, 0, 0, 1, 0 |
| Brave | 2385, 2263, 2448, 2386, 2633, 2638, 2261 | 20748385819, 20611844806, 20851888632, 20956748365, 20983859435, 20956464219, 20749438714 | 1, 3, 1, 2, 1, 1, 2 |

Experimental medians were 3563 and 2386 ms, 30,392,619,644 and
20,851,888,632 instructions. Observed max Vox / min Brave was 1.501.
Load ranged from 10.2 to 17.6. All content checks passed and browsers
exited zero. Every capture differed from its unchanged reference by
62,776 pixels for Vox and 76,857 for Brave. Driver and guard exited 1.
Live GitHub ran LibJS generation 1009 with 81 modules, zero native
cache hits, no JavaScriptCore context or reported errors, 35 rows,
57 commit links, latest commit and README. Browser and guard exited
zero. Smoke exited 1 with 8/11 passing. Local results are in
`docs/performance/github-libjs-20261215-0600.json`.

### Restored dispatch

The second cohort used leased parallel production executable
`d00ca7d02bfc0d1a`, dirty inputs `fe670f17e1c68a74` verified at
`fbcc4c745`. A separate diagnostic ran LibJS generation 1143 with
zero native cache hits and no JavaScriptCore context. Other changes
landed between builds. Only the same-binary comparison above isolates
the dispatch experiment.

| Restored build | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3849, 3650, 3498, 3416, 3333, 3829, 3655 | 30474564740, 30232270823, 29289838327, 29574655554, 30691109261, 30446467666, 30273915820 | 1, 0, 1, 1, 1, 1, 1 |
| Brave | 2574, 2509, 2400, 2445, 2362, 2685, 2797 | 20732272486, 20923429518, 21082534633, 20989070151, 21012796111, 21069300131, 21345803850 | 1, 2, 3, 2, 2, 3, 1 |

Vox was slower in every pair. Medians were 3650 and 2509 ms,
30,273,915,820 and 21,012,796,111 instructions. Observed max Vox /
min Brave was 1.480. Load ranged from 12.0 to 13.6. Every browser
exited zero and all content audits passed. The unchanged references
differed by 62,776 pixels for Vox and 76,857 for Brave on every run.
Driver and guard exited 1. Neither cohort qualifies for acceptance.

Live GitHub ran LibJS generation 1044 with 81 modules, zero native
cache hits, no JavaScriptCore context or reported errors, 35 rows,
57 commit links, latest commit and README. Browser and guard exited
zero. Smoke exited 1 with 8/11 passing. Both builds retained the
inline-node, ordered-list and text-decorations differences of 6106,
2345 and 9976 pixels. Local records are in
`docs/performance/github-libjs-20261215-0600-current.json`.

## LibJS arena root marking, 2026-12-15

Both experiments used seven alternating windowed pairs per build with
`tools/measure_load_parallelism.py --js-engine libjs --repeat 7 --windowed
--screenshot-scale 2`, experimental setting first on odd pairs. Each
fresh launch used a private profile and HTTP cache, retained OS caches,
manifest `d420582bd13144bc`, 1024×768 and 33 populated rows plus Sponsor
readiness through PNG. Each production bundle was leased and hashed
along with libraries, tools and references.

### Marker count

On parallel production `d00ca7d02bfc0d1a` described above, setting
`GC_MARKERS=8` instead of 4 reduced main-thread collection work from
896 to 533 million instructions over seven collections in separate
probes. LibJS executed generations 1090 and 1108 with zero native cache
hits and no JavaScriptCore context.

| Scan | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Eight markers | 3860, 3830, 3921, 3292, 3208, 3068, 3045 | 32855697770, 33437211997, 33474672124, 32844135755, 32690911786, 31128706796, 31221932497 |
| Four markers | 3590, 3147, 3563, 3144, 2992, 3580, 3627 | 32525839033, 31194078600, 32541729087, 31135773864, 30862266183, 33144823933, 32187061482 |

Eight markers lost the first five pairs despite a lower median time
(3292 vs 3563 ms). Median observed instructions increased from
32,187,061,482 to 32,844,135,755 and median peak footprint from 966
to 977 MiB. Host load fell from about 60 to 38 on 18 CPUs. Both paths
replayed 159–161 requests and produced identical PNGs. All browser,
driver and guard exits were zero. The default remains four markers.

### Paired section lookup

`71d3b1a56` uses one ARM64 table lookup for sixteen pointer lanes,
preserving the address order of the two groups and subsequent exact
section and object checks. The new sparse test isolates each lane.
Guarded builds of `platform/js_heap_{roots,scopes,trigger}_test.v`
used prepared V `c84f56f453bc5f36` (0.5.3 `837e39b`) with
`-memory-limit 10G -enable-globals -cc clang -nocache -prealloc -gc none
-d vox_js_heap -w -n` and the production runtime path. All three passed.
Roots also passed with combined lookup, parallel marking and subdivision
filtering individually disabled. Compiler, runtime and guard exits were
zero. These tests target the preallocated heap only.

Leased parallel production `fe00bccd0c2c4028` used dirty build inputs
`96052d881261bed9` verified at `09c0acb07`. Controls set
`VOX_JS_HEAP_COMBINED_SECTIONS=0`. Diagnostics confirmed both settings
and 699,351,928 vs 636,860,184 vector root bytes by 2200 ms. Main-thread
collection totals of 893 vs 1013 million instructions include seven vs
eight collections, so they cannot isolate the lookup cost.
LibJS ran generations 1108 and 1126 without JavaScriptCore context
initialization or native cache hits.

| Scan | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Combined | 3728, 4102, 4176, 4226, 4131, 4154, 4060 | 31744604978, 32786921139, 33042195136, 33714307706, 33205147388, 33310374565, 32379587485 |
| Separate | 4026, 4226, 3873, 4077, 4162, 3964, 3889 | 31849756437, 33697815091, 31952456990, 33052121443, 33382010152, 32915560965, 31915125771 |

All 14 unprofiled and six traced PNGs matched `f8113a9e15ab444a`.
The unprofiled pairs replayed 159–161 requests, with zero exits.
Combining lanes lost pairs 3, 4, 6 and 7 on elapsed time. Median
time rose from 4026 to 4131 ms, observed instructions from
32,915,560,965 to 33,042,195,136, and peak footprint from 975 to
997 MiB. Load ranged from 103 to 151. These measurements provide
no evidence of a speedup. `0c8c67c49` restored the original scan.
All three tests and the serial and coarse root variants passed again.

### Browser comparisons

Both builds used `tools/github_hydrated_render.py --vox-js-engine libjs
--repeat 7` with the same archive, alternating fresh private launches
starting with Vox, 1024×768, 1× and one second settle. Vox includes
audit and exit through completed PNG. Brave `a60f555df42e93cd` ends
at CDP PNG delivery before audit and exit. Process-tree counts are
observed lower bounds. Missing samples preclude a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4619, 4880, 5030, 4789, 4691 | 31254944545, 31737513453, 32944677542, 31418537036, 31255906965 | 1, 1, 1, 1, 0 |
| Brave | 2989, 2861, 2938, 2803, 2776 | 20790302585, 21004819554, 21186968766, 20945705921, 20514144180 | 3, 1, 3, 2, 2 |

The experimental run stopped at pair five when Brave's teardown
watchdog exited 2. All other browser exits were zero. All ten audits
passed. Vox differed by 62,776 pixels and Brave by 76,857 against
unchanged respective references. Driver and guard exited 1. Load
samples ranged from 91.5 to 114.1. Retaining the failed capture,
medians were 4789 vs 2861 ms and 31,418,537,036 vs 20,945,705,921
instructions. The observed max Vox / min Brave ratio was 1.606.
Live GitHub ran LibJS generation 1004 with 81 modules, 35 rows, 57
commit links, latest commit and README, zero reported errors, zero
native cache hits and no JavaScriptCore context. Browser and guard
exited zero.

The restored parallel production build `c37d07b7d50c3bb0` used dirty
inputs `c6851e7439dd08dd` verified at `64a6cd120`. Other commits landed
between builds. Its separate frozen probe executed LibJS generation
1129 with zero native cache hits and no JavaScriptCore context.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4490, 4858, 4461, 4617, 4932, 4857, 4804 | 30696314479, 31508664895, 30837467889, 30956945221, 32803365409, 31646787316, 32212448526 | 1, 1, 1, 1, 1, 0, 1 |
| Brave | 2766, 2794, 2770, 2951, 2811, 2752, 2896 | 20931571102, 20727112078, 20854651971, 21268885801, 20768731111, 20757801214, 20621375285 | 1, 1, 1, 1, 3, 0, 3 |

Vox lost all seven pairs. Median elapsed times were 4804 and 2794 ms,
median instructions 31,508,664,895 and 20,768,731,111, and observed
max Vox / min Brave was 1.591. Load ranged from 50.6 to 63.2.
All 14 browsers exited zero and passed content checks. Pixel differences
remained 62,776 and 76,857 on every capture. Driver and guard exited 1.
Neither comparison qualifies for acceptance.

The first restored live and smoke wrappers exited 2 and 127 because
their scratch scripts had moved. No browsers launched from those
wrappers. After restoring the scripts and rechecking pins, live GitHub
executed LibJS generation 1022 with the same module and content counts
as the experiment, no reported errors, zero native cache hits and no
JavaScriptCore context. Browser and guard exited zero. Both builds
passed 8/11 smoke checks with driver and guard exit 1. Differences
remained 6106 pixels for inline-node, 2345 for ordered-list and 9976
for text-decorations. Local records are in
`docs/performance/github-libjs-20261215-0614{,-pair,-restored}.json`.

## Direct LibJS string storage, 2026-12-15

`e49841f27` decodes UTF-8 into owned UTF-16 storage, avoiding the
growable array header for immutable strings. Both paths share a decoder
and use V's rune conversion for malformed input. The new regression
mutates the original bytes after conversion and compares decoded units
including embedded NULs, supplementary characters, group boundaries
and malformed input.

V 0.5.3 `837e39b` built `libjs/unicode_source_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"` under default GC,
`-gc none` and `-prealloc -gc none`. Both values of
`VOX_LIBJS_DIRECT_UTF16_STORAGE` passed all three builds with zero
compiler, runtime and guard exits. The guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
returned 1 with 99/100 exact matches. The existing classes.js constructor
dump still omits uses-this-from-environment.

Parallel production `039a16dc986a8f66` used 33 `-prod` units and dirty
inputs `55daedcb811bea26` verified at `e49841f27`. The leased bundle,
native libraries, drivers, references and 161 unique bodies from
manifest `d420582bd13144bc` were pinned. Separate diagnostics ran
LibJS generations 1107 and 1062 without a JavaScriptCore context or
native cache hits. Three traced direct loads each reached the 110,000
decode marker. Array controls never reported direct decodes.

`tools/measure_load_parallelism.py --js-engine libjs --windowed
--screenshot-scale 2 --repeat 7` compared fresh launches through PNG
at 1024×768 with 33 populated rows and Sponsor readiness. The runs used
private profiles and HTTP caches and retained OS caches. Direct ran
first on odd pairs. Array controls used `VOX_LIBJS_DIRECT_UTF16_STORAGE=0`.

| Storage | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Direct | 2865, 2912, 2967, 2784, 2317, 2988, 3160 | 30811435786, 30454626818, 31220837428, 30858774490, 30654412521, 30840394722, 31519466785 |
| Array | 2870, 3050, 2831, 2785, 2599, 2554, 2889 | 31060813566, 30761603456, 30800414467, 31043568895, 31085094356, 30876338439, 30884093142 |

Direct took longer and used more instructions in pairs 3 and 7.
Pair 6 also took longer. Median time rose from 2831 to 2912 ms while
observed instructions fell from 30,884,093,142 to 30,840,394,722.
Median peak footprint rose from 942 to 951 MiB. Load was 16.0–19.5
on 18 CPUs. The last direct load replayed 161 requests and all others
159. All 14 PNGs and six diagnostic PNGs matched `f8113a9e15ab444a`.
All browsers, drivers and guards exited zero.

Because elapsed time and instructions moved in opposite directions,
a second run used `--repeat 14` with the array first on odd pairs.
The driver applied `--env VOX_LIBJS_DIRECT_UTF16_STORAGE=0` and
`--control-env VOX_LIBJS_DIRECT_UTF16_STORAGE=1` in that order. The
last assignment selects direct storage for the second variant.

| Storage | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Direct | 2579, 2479, 2771, 2445, 2800, 2469, 2280, 2438, 2305, 2839, 3210, 3143, 3203, 3039 | 30619996912, 30847520089, 30708676393, 31228575992, 30999163250, 31184430385, 30970278777, 30912385509, 30910553690, 31162487091, 31359688988, 30795919686, 31408623730, 31187226784 |
| Array | 2546, 2746, 2719, 2252, 2655, 2311, 2506, 2499, 2653, 3915, 3192, 3226, 3112, 2545 | 31757109215, 31201417971, 31360999351, 31081293882, 31208752421, 30749109890, 31011688302, 31185379626, 31206970192, 32997211242, 31099642722, 31086805184, 31306919355, 31123654938 |

The second run had load 11.9–16.7. Array trial 10 replayed 161 requests
and the others 159. All 28 PNGs matched the same hash and all exits
were zero. Median elapsed time was 2675 vs 2654 ms for direct vs array,
median process CPU time 3573 vs 3612 ms and median peak footprint 949
vs 955 MiB. Direct took longer in pairs 1, 3–6, 11, 13 and 14. It used
more instructions in pairs 4, 6, 11, 13 and 14.

Across the 21 pairs, direct storage used fewer observed instructions in
14 and finished sooner in 10. Median paired changes were 209,589,171
fewer instructions and 18 ms longer. The direct path retains the
allocation reduction. Timing variation, changes in the request count
and mixed footprint results leave the effect on rendering time and
peak memory unresolved.

### Brave comparison

`tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
alternated fresh private launches, Vox first, with the same replay,
1024×768, 1× PNG and one second settle. Vox included audit and exit.
Brave `a60f555df42e93cd` ended at CDP PNG delivery before audit and exit.
Observed process-tree totals are lower bounds without a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3797, 3854, 3742, 3867, 3808, 3978, 4004 | 30625760936, 31020998503, 30842993298, 30413413472, 30256469148, 30551788373, 30768735836 | 1, 1, 1, 0, 1, 1, 1 |
| Brave | 2536, 2539, 2645, 2676, 2717, 2534, 2483 | 20951996461, 20985542853, 21162061988, 21289926648, 21050105033, 20853856565, 20885731030 | 1, 1, 1, 2, 2, 3, 1 |

Vox lost all seven pairs. Medians were 3854 vs 2539 ms and
30,625,760,936 vs 20,985,542,853 instructions. Observed max Vox /
min Brave was 1.488. Load was 15.6–16.7. All browsers exited zero and
passed content audits. Every Vox capture differed from its unchanged
reference by 62,776 pixels and Brave by 76,857. The driver and guard
exited 1. This comparison fails acceptance.

Live GitHub ran LibJS generation 1011 with 81 modules, no JavaScriptCore
context, zero native cache hits and no reported errors. It showed 35
rows, 57 commit links, latest commit and README. Browser and guard
exited zero. Smoke and its guard exited 1 with 8/11 passing. The
inline-node, ordered-list and text-decorations differences remained
6106, 2345 and 9976 pixels.
Local runs and pins are in
`docs/performance/github-libjs-20261215-0648.json`.

## First geometry during LibJS script loading, 2026-12-15

The first replay on parallel production `263060932b790a84` (dirty inputs
`bc910e39d7590f1e` verified at `d88bd038a`, including the code later
committed as `2b85415ac`) checked whether the HTML rendering loop's
deferred-script predicate could also avoid early shell layout. Both
probes reported an interactive document with a queued script, no active
module evaluation, and an existing layout. LibJS executed generations
1101 and 1098 with no JavaScriptCore context or native cache hits.
Browser, probe and guard exits were zero. The wrapper stopped before
timing with exit 7 for the missed path.

The main-thread trace placed the first two passes inside document
installation, script state replay and viewport relayout. Buffered
image completions can trigger this replay before the shell requests
its own layout. The first document layout took 311 ms in the trace.

`8d5e240cd` also armed the existing 16 ms deadline when scripts were
queued. On parallel production `58cd30573d9cdd33` (dirty inputs
`abfcd312032571f2` verified at `2443d0e32`), diagnostics confirmed
the wait moved the first layout out of the callback. Both detailed
probes still reported 25 flow layouts. LibJS generations 1104 and 1116
ran without JavaScriptCore or native cache hits.

For each experiment, `tools/measure_load_parallelism.py --js-engine libjs
--windowed --screenshot-scale 2 --repeat 7` alternated the two settings
of one leased executable, experimental path first on odd pairs.
Fresh launches ran through PNG with 33 rows and Sponsor readiness,
1024×768, private profiles and HTTP caches and retained OS caches.
Pins covered the 33-unit parallel production binaries, native libraries,
tools, references and 161 unique bodies for manifest `d420582bd13144bc`.
The immediate control set `VOX_DISABLE_INITIAL_MODULE_LAYOUT_WAIT=1`.

| Layout | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Wait | 3946, 3814, 3966, 4214, 3996, 4057, 4088 | 32820982307, 31521734703, 32036843884, 33570647953, 33027276973, 32859861768, 32772653334 |
| Immediate | 4068, 3713, 4035, 4036, 3669, 3931, 3737 | 33331084003, 31943319539, 32216257928, 33039051501, 31175242040, 32904324238, 30739398531 |

Median time rose from 3931 to 3996 ms and median observed instructions
from 32,216,257,928 to 32,820,982,307. Waiting lost pairs 2 and 4–7 on
time. Load was 49.0–72.9 on 18 CPUs. All waits replayed 161 requests,
controls 159–161. The 14 PNGs and six traced images matched
`f8113a9e15ab444a` with zero exits. The wait was removed.

Browser comparisons used `tools/github_hydrated_render.py --vox-js-engine
libjs --repeat 7`, alternating fresh windowed launches starting with
Vox, same archive and private cache policy, 1024×768 at 1× and one
second settle. Vox includes audit and exit through PNG. Brave
`a60f555df42e93cd` ends at CDP PNG delivery before audit and exit.
Process-tree counts are observed lower bounds without a Vox upper bound.

The wait experiment stopped during pair two. Vox took 4437 ms and
30,374,191,286 instructions with one missing final sample. Brave took
3128 and 2867 ms and 21,667,336,295 and 20,827,678,888 instructions
with two and zero missing samples. The second Brave teardown watchdog
exited 2. Other browser exits were zero. All three content audits passed,
but the unchanged references differed by 62,776 pixels for Vox and
76,857 for Brave. Driver and guard exited 1. The live check ran LibJS
generation 1113 with 81 modules, 35 rows, 57 commit links, latest
commit and README. It reported no errors, no native cache hits and no
JavaScriptCore context. Browser and guard exited zero.

### Combining image replay with installation

`4b6557049` removed the wait and tested combining the shell's layout
requests during buffered image delivery. Production `40a87c9154f8cd75`
used dirty inputs `0828fe14e859f240` verified at `778cd8971`.
With `VOX_RETAIN_INITIAL_IMAGE_REPLAY_LAYOUT=1` the control requested
three shell layouts at installation. The combined path requested two.
Both processed 20 buffered images and ran 25 flow layouts. The probes
ran LibJS generations 1095 and 1098 without JavaScriptCore or native
cache hits.

| Layout | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Combined | 3943, 3921, 4143, 4106, 3800, 4128, 4206 | 31972151938, 31924093781, 32793136927, 32795656333, 31017734946, 32980284283, 32935477219 |
| Separate | 4018, 3891, 3823, 3788, 4062, 4086, 3766 | 32202402091, 32364861241, 31845525758, 31010288613, 33190730983, 33211703012, 31379772528 |

Combining requests lost pairs 2–4 and 6–7 on time. Median time rose
from 3891 to 4106 ms and median observed instructions from 32,202,402,091
to 32,793,136,927. Both replayed 159–161 requests. All 14 captures and
six diagnostic images matched the same 2× hash with zero exits.
Load climbed from 79.4 to 131.5. The changing host load and variation
in request counts prevent attribution of these differences to the code.
Neither change demonstrated a speedup.

The second Brave teardown watchdog again exited 2 in pair two. Vox
took 4291 ms and 31,036,009,090 instructions with one missing final
sample. Brave took 3139 and 2876 ms and 21,371,499,534 and 21,075,160,928
instructions with two and one missing samples. Other exits were zero
except the driver and guard, which returned 1. All three audits passed
with the same pixel mismatches as the wait experiment. Neither browser
comparison qualifies for acceptance. Live GitHub ran LibJS generation
1016 with the same module count, content, cache, context and error
results as the first live check. Browser and guard exited zero.

Both experiments passed 8/11 smoke checks with guard and driver exit 1.
The inline-node, ordered-list and text-decorations differences remained
6106, 2345 and 9976 pixels. The focused checks used V 0.5.3 `837e39b`
with `VOX_CHROME_TEST_FILE=initial/frame_layout_test.v sh
tools/test_address_bar.sh -memory-limit 10G -cc clang -w -n -o OUTPUT`.
The 13 tests passed with each experiment enabled and disabled under
the 3 GiB runtime guard. The new test checks delivery of a buffered
failure, synchronous geometry access and completion of initial layout.

### Restored layout order

`b725d69fd` restored the original shell behavior and kept the callback
regression. The focused suite passed again. Compiler, test and guard
exits were zero. The leased 33-unit parallel production executable
`87479ff808b4eeb6` used dirty inputs `523df0954cd4ffa4` verified at
`6bcc4cb03` and contained neither experimental wait nor the replay
switch. Other changes landed between builds. Only the comparisons
within each executable isolate the experimental switches.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4421, 4678, 4222, 4419, 4341, 4125, 3954 | 29821690286, 31958563674, 30347983503, 31440538154, 31072225071, 30389382850, 30422639488 | 0, 1, 1, 1, 1, 0, 1 |
| Brave | 2806, 2913, 2731, 2860, 2819, 2779, 2683 | 20972469716, 21114517244, 20570899148, 20953314968, 20821443801, 21128901489, 20992509768 | 1, 2, 2, 2, 2, 2, 2 |

Vox lost all seven pairs. Median elapsed times were 4341 and 2806 ms.
Median instructions were 30,422,639,488 and 20,972,469,716. Observed
max Vox / min Brave was 1.554. Load ranged from 24.5 to 30.2.
All 14 browsers exited zero and passed content audits. The unchanged
references differed by 62,776 pixels for Vox and 76,857 for Brave in
every trial. Driver and guard exited 1. This run fails acceptance.

The frozen probe and live check ran LibJS generations 1114 and 1010
with zero native cache hits and no JavaScriptCore context. The live
check again showed 81 modules, 35 rows, 57 commit links, latest commit
and README with no reported errors. Browser and guard exited zero.
Smoke and guard exited 1 with the same three differences and 8/11
passing. Local records are in
`docs/performance/github-libjs-20261215-0700{,-active,-replay,-restored}.json`.

## Reusing a validated tag name in LibJS, 2026-12-15

On the restored parallel production build `87479ff808b4eeb6` above,
`VOX_LIBJS_NATIVE_FUNCTION_PROFILE=1` counted 50,148 matches calls,
43,111 querySelector calls and 43,583 calls named get. Sampling includes
nested work and the first call of each function. Its mean for 72
toLocaleDateString calls included only five samples and could include
first-use Intl setup. The existing date formatter already caches pattern
selection. A separate `VOX_LIBJS_TRACE_SHORT_LOOKUPS=1` probe reported
25,407 short matches, 25,559 short querySelector misses and 41,185
short registry lookups. The profile, selector trace and short lookup
probes ran LibJS generations 1132, 1155 and 1133 without JavaScriptCore
contexts or native cache hits.

The archived custom element loader passes one name to matches, then
querySelector on a miss, then customElements.get. The experiment
retains the last validated short tag from matches in the document host.
Only an identical immutable string cell can reuse the ASCII bytes.
Element, subtree and registry checks still run on every call.
The new regression changes the tree and registers a constructor between
calls, then checks both scoped and global registry results.

Guarded V 0.5.3 `837e39b` built `libjsdom/element_selectors_test.v`
with `-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n
-nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`. The five
tests passed with `VOX_LIBJS_REUSE_SHORT_TAG` set to 0 and 1 on default
GC, `-gc none` and `-prealloc -gc none`. Compiler, test and guard exits
were zero. A separate test trace recorded three selector and three
registry hits.
The guarded `v -memory-limit 10G -enable-globals run
tools/libjs_ast_corpus.v --all` and guard exited 1 with 99/100 exact
matches. The known classes.js constructor dump still omitted
uses-this-from-environment.

Parallel production `5d495260123f1c6e` (dirty inputs `37668c48c3b0e3d0`
verified at `adc14c77a`) included the change committed as `54b481080`.
Separate diagnostic generations 1129 and 1159 ran LibJS without
JavaScriptCore or native cache hits. Three traced replays reported
11,985, 25,380 and 25,380 selector hits and the same counts on registry
get. Controls reported none.

Here and below, `tools/measure_load_parallelism.py --js-engine libjs
--windowed --screenshot-scale 2 --repeat 7` alternated fresh launches
through PNG with the experiment first on odd pairs. Runs used private
profiles and HTTP caches, retained OS caches, 1024×768, 33 populated
rows and Sponsor readiness. Pins covered the leased 33-unit parallel
production executables, native libraries, tools, references and 161
unique bodies from manifest `d420582bd13144bc`. The first control set
`VOX_LIBJS_REUSE_SHORT_TAG=0`.

| Key | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Reuse | 2654, 2521, 2687, 2745, 2618, 2355, 2316 | 31246836361, 30880857798, 30213573802, 31074969921, 30867475781, 30593690073, 30167491605 |
| Copy | 2414, 2319, 3031, 2984, 2443, 2457, 2436 | 30144861745, 30514918715, 31172558277, 30786362986, 31048879906, 30940652992, 30882087776 |

The first run replayed 159 requests throughout. Reuse lost pairs 1, 2
and 5 on time and pairs 1, 2 and 4 on instructions. Median time rose
from 2443 to 2618 ms. Load ranged from 15.7 to 20.8 on 18 CPUs.
A follow-up used 14 pairs with copy first on odd pairs. The first part
of this follow-up overlapped the smoke screenshots, so contention
limits interpretation. Load ranged from 14.3 to 19.5.

| Key | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Reuse | 2356, 2520, 2251, 2297, 2299, 2480, 2329, 2518, 2253, 2430, 2415, 3661, 3273, 2541 | 31265713689, 31001890690, 30719921145, 30651239241, 30601793655, 30981699379, 30625600832, 31237917972, 30903087590, 31262670669, 30346026280, 31479212970, 32615929426, 30889464088 |
| Copy | 2504, 2614, 2677, 2183, 2436, 2313, 2173, 2168, 2323, 2155, 2189, 3042, 2960, 2550 | 30939258420, 30875331223, 31123853376, 30416492480, 30775453885, 30863484739, 31019602016, 30476334337, 31062396244, 30965251769, 30928151980, 31574668605, 30849411960, 30971579210 |

The follow-up replayed 159–161 requests. All 42 unprofiled captures
and six diagnostic images matched `f8113a9e15ab444a` with zero exits.
Across 21 pairs reuse lost 11 on time and 10 on instructions. Median
time was 2480 vs 2436 ms and median observed instructions were
30,889,464,088 vs 30,928,151,980. The cache was withdrawn.

Browser comparisons use `tools/github_hydrated_render.py
--vox-js-engine libjs --repeat 7`, alternating fresh private launches
starting with Vox, same replay and viewport, 1× and one second settle.
Vox includes audit and exit through PNG. Brave `a60f555df42e93cd` ends
at CDP PNG delivery before audit and exit. Process-tree counts are
observed lower bounds without a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3238, 3507, 3334, 3676, 3290, 4057, 4625 | 29996458494, 30436293480, 30186668884, 31075990069, 30494266467, 30801501952, 31646132238 | 1, 1, 1, 0, 1, 0, 0 |
| Brave | 2465, 2277, 2316, 2337, 2802, 2882, 2878 | 20912257512, 20411396194, 20528607677, 20537159327, 21062714032, 21300190792, 20564650410 | 2, 2, 2, 1, 2, 2, 1 |

The experimental medians were 3507 vs 2465 ms and 30,494,266,467 vs
20,564,650,410 instructions. Observed max Vox / min Brave was 1.550.
Load was 13.5–15.7. All 14 browsers exited zero and passed content
checks. The unchanged references differed by 62,776 pixels for Vox
and 76,857 for Brave on every run. Driver and guard exited 1.
Live GitHub ran LibJS generation 1011 with 81 modules, no JavaScriptCore
context, zero native cache hits and no reported errors. It showed 35
rows, 57 commit links, latest commit and README with zero browser and
guard exits. Smoke and its guard exited 1 with 8/11 passing. Differences
remained 6106, 2345 and 9976 pixels for inline-node, ordered-list and
text-decorations.

After withdrawing the cache in `10af8a74f`, the five selector tests
passed again under default GC and `-gc none` with all exits zero.
Only the experimental implementation was tested under preallocation.
The local record is `docs/performance/github-libjs-20261215-0745.json`.

## Checking RegExp flag accessors by identity, 2026-12-15

The earlier GitHub profile counted about 39,000 calls to get flags.
In `b65e21053` the intrinsic flag reader compares the prototype key
and accessor cell with the identities captured at installation. The
getter and caching policy can change in place, so both are checked
on each read. A mismatch falls back to ordinary property reads.
The regression removes, replaces and restores a getter in the same cell.

With the guarded compiler command above and
`VOX_LIBJS_DIRECT_FLAG_SLOTS` set to both 0 and 1, all seven tests in
`libjs/regexp_flag_reads_test.v` passed under default GC, `-gc none`
and `-prealloc -gc none`. All six tests in
`libjs/regexp_replace_result_test.v` passed under default GC and
`-gc none`. Compiler, runtime and guard exits were zero. The repeated
AST comparison and guard exited 1 with the same classes.js mismatch.

The leased parallel executable `5b5f99b203b22bc7` had dirty build
inputs `c3a40a51c15de4bd` verified at `b65e21053`. The probe and
control ran LibJS generations 1119 and 1147 without JavaScriptCore or
native cache hits. `VOX_LIBJS_TRACE_FLAG_SLOTS=1` counted 36,500
direct reads versus zero with `VOX_LIBJS_DIRECT_FLAG_SLOTS=0`.

Three separate native function profile pairs sampled the calling
thread on the first and every 16th call thereafter. Inclusive mean
instructions for get flags were 2866, 2864 and 2864 across 37,094,
38,475 and 36,159 calls. Controls averaged 3236, 3236 and 3235
across 36,196, 39,909 and 42,236 calls. The 11.5% reduction at the
getter would save roughly 14 million instructions at 38,000 calls.
The probe also recorded 24 flow layouts and eight LibJS heap
collections. Those cost much more than the getter savings.

The unprofiled same-executable comparison used the 2× protocol above.

| Flags | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Slots | 3312, 3794, 3659, 4008, 3188, 3098, 3893 | 31318812760, 32811470223, 32945134051, 32822231850, 31153555433, 31035650210, 32377137415 |
| Control | 3783, 3483, 3749, 4074, 3653, 3179, 4077 | 33606783835, 31154548828, 32978613106, 33176202390, 33441920376, 31198631585, 33159662329 |

The fast path lost pair 2 on both metrics. Medians were 3659 vs
3749 ms and 32,377,137,415 vs 33,159,662,329 observed instructions.
All PNGs matched each other (`f8113a9e15ab444a`). Browser, driver and
guard exits were zero. Load ranged from 47.3 to 77.7 on 18 CPUs.
Request counts varied from 159 to 161. The observed page difference
greatly exceeds the estimated getter savings, so the profile supports
only a local improvement.
A follow-up waited three minutes for one-minute load below 23.
The host stayed busy and the launcher exited 1 before any trials.

The 1× browser comparison used the same endpoints and pins described
above with the new Vox executable.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4113, 4784, 4035, 4444, 4544, 4505, 4175 | 31028174574, 32038013142, 30315780808, 31837910720, 30779972396, 30681407662, 30428005414 | 0, 1, 0, 0, 1, 0, 1 |
| Brave | 3149, 2807, 2929, 2750, 2631, 2705, 2646 | 21727666511, 20833326610, 21274043387, 20819984733, 20925119634, 20902129107, 21322159305 | 3, 1, 3, 2, 2, 2, 3 |

Vox lost all seven pairs. Medians were 4444 vs 2750 ms and
30,779,972,396 vs 20,925,119,634 observed instructions. Observed
max Vox / min Brave was 1.539. Host load was 35.8–46.3. All browsers
exited zero and passed content checks. Vox differed from its reference
by 62,776 pixels each time and Brave by 76,859 pixels on the first
run and 76,857 thereafter. Driver and guard exited 1. The comparison
fails both speed and reference checks.

Live GitHub ran LibJS generation 1018 with 81 modules, zero native
cache hits, no JavaScriptCore context and no reported errors. The
audit found 35 rows, 57 commit links, latest commit and README.
Browser and guard exited zero. Smoke and guard exited 1 with 8/11
passing and the same three pixel differences as above. The local
record is `docs/performance/github-libjs-20261215-0745-flags.json`.

## Array.forEach callback arguments, 2026-12-15

LibJS previously allocated a three-value argument array for every
present index. In `181efd219`, Array.prototype.forEach reuses a
three-value stack buffer for ordinary ECMAScript and native functions
that copy arguments into their own frames. Each invocation owns its
buffer. The live target is resolved after reading each element because
a getter can replace it. Other callees retain owned argument arrays.

Guarded V 0.5.3 `837e39b` built `libjs/array_map_test.v` using
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n
-nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
All ten tests passed under default GC, `-gc none` and
`-prealloc -gc none`, each with `VOX_LIBJS_FOR_EACH_STACK_ARGUMENTS`
set to 0 and 1. Compiler, runtime and guard exits were zero.
New cases cover nested calls, retained arguments, live mutation,
exceptions and a getter that installs a retaining host callable.
The guarded `v -memory-limit 10G -enable-globals run
tools/libjs_ast_corpus.v --all` and guard exited 1 at 99/100 with
the existing classes.js omission of uses-this-from-environment.

The leased 33-unit parallel production executable `efd0dcbd4e8df0c1`
had dirty build inputs `763144f1d448b8a1` verified at `7877a4de6`.
The GitHub probe with `VOX_LIBJS_TRACE_FOR_EACH=1` counted 3,359
borrowed argument arrays versus zero in the control. LibJS ran
generations 1164 and 1114 without native cache hits or JavaScriptCore.
Three instrumented GitHub pairs showed large variation in inclusive
forEach costs because they include arbitrary author callbacks.

A separate local document ran 96 iterations of
`values.forEach(Math.abs)` on 512 dense integers per fresh process.
With `VOX_LIBJS_NATIVE_FUNCTION_PROFILE=1`, the calling thread sampled
the first and every 16th call thereafter. Mean instructions per
iteration across three alternating pairs were 734204, 734557 and
730913 vs 909840, 915672 and 908889. The median fell 19.3%.
This includes the native callback and profiling overhead. Browser,
driver and guard exits were zero. The fixed workload gives a reason
to keep the allocation change, but it covers only a small part of
GitHub's work.

The seven unprofiled pairs used the 2× launch-through-PNG protocol
above with `tools/measure_load_parallelism.py --js-engine libjs
--windowed --screenshot-scale 2 --repeat 7` and
`--control-env VOX_LIBJS_FOR_EACH_STACK_ARGUMENTS=0`. Stack reuse
went first on odd pairs. Both cohorts used private profiles and HTTP
caches, retained OS caches, 1024×768 and the pinned archive
`d420582bd13144bc`, tools, browser libraries and references above.

| Arguments | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Stack | 3937, 3798, 4018, 3890, 3916, 3898, 3957 | 32845644690, 31749673022, 32972623646, 31472545862, 31647621041, 32059022076, 32719533811 |
| Control | 3759, 3842, 4089, 4027, 3844, 4080, 3690 | 31757422093, 32085624179, 33132110930, 32731700888, 31795881416, 33278734050, 30712005229 |

Stack reuse lost pairs 1, 5 and 7 on time and 1 and 7 on instructions.
Medians were 3916 vs 3844 ms and 32,059,022,076 vs 32,085,624,179
observed instructions. Peak footprint medians were 976 vs 990 MiB.
All 14 PNGs matched each other (`f8113a9e15ab444a`). Each replay
served 159 or 161 requests. Load ranged from 34.0 to 46.2 on 18 CPUs.
Browser, driver and guard exits were zero. These mixed results do
not establish a page speedup.

The 1× comparison used `tools/github_hydrated_render.py
--vox-js-engine libjs --repeat 7` with Brave `a60f555df42e93cd`,
alternating fresh launches starting with Vox and settling one second.
Vox includes audit and exit through PNG. Brave ends at CDP delivery
before audit and exit. Process-tree instruction totals are observed
lower bounds. A Vox upper bound is unavailable.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4389, 4961, 4813, 4785, 4534, 4721, 5088 | 30374633795, 31984044337, 31722876134, 31328914446, 31074447681, 31377819512, 32027633788 | 1, 0, 1, 1, 1, 0, 1 |
| Brave | 3206, 2838, 2893, 2738, 2694, 3044, 3187 | 20998914423, 20839041747, 21121747928, 21065950767, 20710546118, 21091694773, 20785264611 | 4, 2, 3, 2, 1, 1, 2 |

Vox lost all seven pairs. Medians were 4785 vs 2893 ms and
31,377,819,512 vs 20,998,914,423 instructions. Observed max Vox /
min Brave was 1.546. Load was 44.0–49.9. All browsers exited zero
and passed content checks. Vox differed from its reference by 62,776
pixels throughout, Brave by 76,859 on the first capture and 76,857
thereafter. Driver and guard exited 1. Both speed and pixel checks
failed.

Live GitHub executed LibJS generation 1009 with 81 modules, zero
native cache hits, no JavaScriptCore context and no reported errors.
The audit found 35 rows, 57 commit links, latest commit and README.
Browser and guard exited zero. Smoke and guard exited 1 with 8/11
passing and differences of 6106, 2345 and 9976 pixels on inline-node,
ordered-list and text-decorations. Local evidence is in
`docs/performance/github-libjs-20261215-0818.json`.

## Direct namespace getter calls, 2026-12-15

The previous GitHub probe recorded 13,386 lookups in large namespaces.
In `0f6c891d8`, a LibJS property read that finds a module export can
invoke its getter without constructing a full descriptor. It still
calls the live getter with the normal receiver and frame. Symbols,
legacy platform objects and owned cells use the existing path.
Reflection builds the descriptor from the same export lookup.
The new test covers inherited reads before and after initialization,
mutation, an extracted getter and a missing key.

Guarded V 0.5.3 `837e39b` compiled `libjs/module_graph_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n
-nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
All 26 tests passed with default GC, `-gc none` and
`-prealloc -gc none`, each with `VOX_LIBJS_DIRECT_NAMESPACE_GETTERS`
set to 0 and 1. Separate runs with the hash index enabled or ordered
search disabled passed in all three modes and logged 48 direct calls
each. Compiler, runtime and guard exits were zero. The guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and guard exited 1 at 99/100 with the existing classes.js omission
of uses-this-from-environment.

The leased 33-unit parallel production executable `ac8ee54154c8a5ad`
used dirty inputs `e9bcf879a021c657` verified at `0f6c891d8`.
`VOX_LIBJS_TRACE_NAMESPACE_GETTERS=1` reported 18,287 direct getter
calls across all namespace sizes and zero with the shortcut disabled.
The two probes ran LibJS generations 1133 and 1126 without JavaScriptCore
contexts or native cache hits.

A loopback module exported 32 constants. Each launch read four of
them in a callback over 128 elements, repeated 96 times, and checked
the sum before capture. With `VOX_LIBJS_NATIVE_FUNCTION_PROFILE=1`,
the first and every 16th iteration thereafter gave six samples per
launch. Inclusive mean instructions per forEach were 1650125,
1650492 and 1650117 vs 1708275, 1707578 and 1714129 in three
alternating pairs. The median fell 3.4% for this loop including the
callback, getter calls and instrumentation. Browser, driver and
guard exits were zero.

The unprofiled GitHub comparison used the 2× fresh launch through PNG
protocol above with `tools/measure_load_parallelism.py --js-engine
libjs --windowed --screenshot-scale 2 --repeat 7`. Direct went first
on odd pairs with `--control-env VOX_LIBJS_DIRECT_NAMESPACE_GETTERS=0`
for the control. Both cohorts used private profiles and HTTP caches,
retained OS caches, 1024×768, the pinned archive `d420582bd13144bc`,
33 populated rows and Sponsor readiness. Tools, executable, libraries,
references and 161 unique resource bodies were hash checked.

| Lookup | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Direct | 3974, 4019, 3800, 4060, 3807, 4008, 3665 | 32787489742, 32287357532, 31732932859, 32451239116, 31515578246, 32722628429, 30942804534 |
| Control | 4122, 3999, 3899, 4012, 4035, 3910, 4044 | 32958185996, 32360192301, 32037516459, 32849342828, 33349572407, 32106021627, 32571684593 |

Direct lost pairs 2, 4 and 6 on time and pair 6 on instructions.
Medians were 3974 vs 4012 ms and 32,287,357,532 vs 32,571,684,593
observed instructions. Median peak footprint rose from 983 to 1000 MiB.
All 14 PNGs matched each other (`f8113a9e15ab444a`). Browser, driver
and guard exits were zero. Load ranged from 37.0 to 40.4 on 18 CPUs.
Direct replayed 159 requests in pairs 3 and 7 and 161 otherwise.
Controls replayed 161 throughout. Given the variation, the fixed
loop supports a local improvement but the page speedup is uncertain.

The 1× comparison ran `tools/github_hydrated_render.py
--vox-js-engine libjs --repeat 7` with Brave `a60f555df42e93cd`.
Fresh launches alternated starting with Vox and settled one second.
Vox includes audit and exit through PNG. Brave ends at CDP PNG
delivery before audit and exit. Process-tree instruction counts
are observed lower bounds without a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4818, 4798, 4496, 4737, 4660, 4755, 4658 | 31783230561, 30970951660, 30951175131, 31727527525, 31314188398, 31359282458, 30545285822 | 1, 0, 1, 1, 1, 1, 1 |
| Brave | 2920, 2872, 2706, 2749, 2832, 2828, 2784 | 20857711566, 20883599638, 21045718000, 20650741181, 20917675782, 21082836608, 20793874653 | 1, 1, 3, 2, 1, 1, 1 |

Vox lost all seven pairs. Medians were 4737 vs 2828 ms and
31,314,188,398 vs 20,883,599,638 observed instructions. Observed
max Vox / min Brave was 1.539. Load ranged from 35.6 to 44.6.
All browsers passed content checks and exited zero. Vox differed
from its reference by 62,776 pixels throughout and Brave by 76,857.
Driver and guard exited 1. Both speed and pixel checks failed.

Live GitHub executed LibJS generation 1008 with 81 modules, zero
native cache hits, no JavaScriptCore context and no reported errors.
The audit found 35 rows, 57 commit links, latest commit and README.
Browser and guard exited zero. Smoke and guard exited 1 with 8/11
passing and the same three differences as above. Local evidence is
in `docs/performance/github-libjs-20261215-0840.json`.

## Timing deferred-script rendering from the first skipped opportunity, 2026-12-15

Previously the one-second limit started when parsing ended. Time spent
waiting on scripts or stylesheets while rendering was still allowed
consumed that budget. In `16f530eb8` the clock starts at the first
rendering opportunity suppressed for a ready deferred script or pending
module evaluation. It does not restart between scripts or across
stalls. This can postpone animation callbacks later into loading.
Synchronous geometry reads retain their layout flushes.

Guarded V 0.5.3 `837e39b` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
Both tests in `html/deferred_script_rendering_test.v` passed under
default GC and `-gc none`. All 18 tests in `html/event_loop_test.v`
passed under default GC. Each ran with `VOX_DEFER_FROM_FIRST_RENDER`
set to both 0 and 1. Compiler, runtime and guard exits were zero.

The leased 33-unit parallel production executable `bf0aa5b0f5aa354a`
used dirty inputs `574c58d077046f0b` verified at `16f530eb8`. Separate
diagnostics ran LibJS generations 1128 and 1109 with zero native cache
hits and no JavaScriptCore contexts. With `VOX_TRACE_DEFERRED_RENDER=1`
the first eligible opportunity was 898 ms after parsing in the new
path and 839 ms in the control. Five of ten suppressed opportunities
in the new path were past the old deadline. The control suppressed
four of eight. Thread traces counted 22 vs 25 flow layouts.

Three further diagnostic pairs recorded 6, 4 and 3 event-loop layout
passes vs 7, 5 and 6 with the old deadline. The new path suppressed
1, 5 and 3 opportunities after the old limit. The second candidate
differed from the first control by 131 pixels at 2× within
(64,390)–(1152,588). All other diagnostic images matched. This
difference remains unexplained.

Seven alternating unprofiled pairs used
`tools/measure_load_parallelism.py --js-engine libjs --windowed
--screenshot-scale 2 --repeat 7 --control-env VOX_DEFER_FROM_FIRST_RENDER=0`
with the new path first on odd pairs. Both cohorts used fresh launches,
private profiles and HTTP caches, retained OS caches, 1024×768 and
the archived page with 33 populated rows plus Sponsor readiness.
Pins included tools, executables, libraries, references, manifest
`d420582bd13144bc` and 161 unique resource bodies.

| Deadline | Elapsed ms | Observed instructions |
| --- | --- | --- |
| First render | 3932, 3972, 3965, 4043, 4103, 3895, 4145 | 31943457046, 31834266573, 31914772092, 32305839888, 31298510315, 31144212386, 32343976174 |
| Control | 4123, 3886, 3752, 4061, 4103, 4270, 4310 | 32269423653, 31482812746, 30836357147, 31896251579, 33175740999, 33290483494, 33769179029 |

The first skipped opportunity policy lost pairs 2, 3 and 5 on time
(pair 5 by 0.4 ms) and 2–4 on instructions. Medians were 3972 vs
4103 ms and 31,914,772,092 vs 32,269,423,653 observed instructions.
All 14 PNGs matched each other (`f8113a9e15ab444a`). Each path replayed
159 requests once and 161 six times. Browser, driver and guard exits
were zero. Load ranged from 59.5 to 75.9 on 18 CPUs. The layout
reduction was consistent in the three traced pairs. The timing gains
were mixed and contention limits attribution.

The 1× comparison ran `tools/github_hydrated_render.py
--vox-js-engine libjs --repeat 7` with Brave `a60f555df42e93cd`.
Fresh launches alternated starting with Vox and settled one second.
Vox includes audit and exit through PNG. Brave ends at CDP PNG
delivery before audit and exit. Process-tree instruction counts
are observed lower bounds without a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4797, 4578, 4694, 4774, 4815, 5092, 5007 | 31132702810, 30560494984, 30643808461, 30938127663, 31167278088, 31190429501, 31970012684 | 1, 1, 1, 1, 1, 1, 1 |
| Brave | 3040, 2910, 2974, 2985, 2920, 2963, 2895 | 21358613588, 20717709408, 21508968151, 21142359007, 20886715691, 21206166795, 21024084950 | 1, 1, 2, 3, 2, 3, 2 |

Vox lost all seven pairs. Medians were 4797 vs 2963 ms and
31,132,702,810 vs 21,142,359,007 observed instructions. Observed
max Vox / min Brave was 1.543. Load ranged from 75.9 to 85.9.
All browsers passed content checks and exited zero. Vox differed
from its reference by 62,776 pixels throughout and Brave by 76,857
except for 76,859 in pair 3. Driver and guard exited 1. Both speed
and reference checks failed.

Live GitHub ran LibJS generation 1001 with 81 modules, zero native
cache hits, no JavaScriptCore context and no reported errors. The
audit found 35 rows, 57 commit links, latest commit and README.
Browser and guard exited zero. Smoke and guard exited 1 with 8/11
passing. Differences remained 6106, 2345 and 9976 pixels on inline-node,
ordered-list and text-decorations. The local evidence is in
`docs/performance/github-libjs-20261215-0857.json`.

## Two-way LibJS frame cache, 2026-12-15

The previous GitHub probe made 82,493 general pool searches with
4,501,079 slots available across those searches. Each search can stop
at an exact fit, so this total is an upper bound on slots examined.
In `a32e92cfc` two adjacent slots can hold cleared frames for bodies
that hash to the same pair. The most recently returned frame goes
first. The total remains 256 slots with a 64 KiB per-frame limit.
Existing checks for frame exposure, suspension, capacity and stack
space still apply.

The new regression finds three real colliding executable addresses,
checks the retained constant for each and verifies that the older
body goes to the pool. Guarded V 0.5.3 `837e39b` used
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n
-nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
All three `libjs/parked_frames_test.v` tests passed with default GC,
`-gc none` and `-prealloc -gc none`. All 14
`libjs/context_reuse_test.v` tests passed with default GC and
`-gc none`. Each ran with `VOX_LIBJS_PAIRED_FRAME_SLOTS` set to 0 and 1.
Compiler, runtime and guard exits were zero. The guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and guard exited 1 at 99/100 with the known classes.js omission of
uses-this-from-environment.

The leased 33-unit parallel production executable `a40a289d06791280`
used dirty inputs `5a0702533174df60` verified at `a32e92cfc`. Separate
diagnostic probes ran LibJS generations 1129 and 1117 with no
JavaScriptCore context or native cache hits. The paired probe reused
38,250 frames in the second slot. Pool lookups fell from 83,519 to
74,959. Three further pairs with `VOX_LIBJS_NATIVE_DIAGNOSTICS=1`
gave the following counts. Each used a fresh private profile.

| Mode | Parked hits | Second slot hits | General pool searches | Available slots summed across searches |
| --- | --- | --- | --- | --- |
| Paired | 392658, 423579, 499120 | 27560, 35591, 47599 | 65236, 69581, 81274 | 3496127, 3738786, 4519849 |
| Control | 444854, 408925, 473830 | 0, 0, 0 | 102100, 88784, 97585 | 5747492, 4865757, 5481905 |

As a fraction of parked hits plus general searches, searches fell
from 18.67%, 17.84% and 17.08% to 14.25%, 14.11% and 14.00%.
This accounts for some variation in work between runs. The general
pool also handles allocations outside the parked body path.

Seven unprofiled alternating pairs ran
`tools/measure_load_parallelism.py --js-engine libjs --windowed
--screenshot-scale 2 --repeat 7 --control-env VOX_LIBJS_PAIRED_FRAME_SLOTS=0`
from fresh launch through PNG. Paired went first on odd pairs.
Both cohorts used fresh profiles and HTTP caches, retained OS caches,
1024×768, 33 populated rows and Sponsor readiness. Hash checks covered
tools, executables, libraries, unchanged references, archive manifest
`d420582bd13144bc` and 161 unique resource bodies.

| Frame cache | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Paired | 3782, 4088, 3973, 3718, 3826, 3694, 3842 | 31216689472, 32207535144, 31854573985, 31224474431, 30947450959, 30689771243, 31637638764 |
| Control | 3951, 3875, 3993, 3939, 3637, 3780, 3345 | 32096410787, 32441587425, 32048973501, 31248031322, 31097389098, 31400445057, 30770046417 |

Paired lost pairs 2, 5 and 7 on time and pair 7 on instructions.
Medians were 3826 vs 3875 ms and 31,224,474,431 vs 31,400,445,057
observed instructions. Median peak footprint was 973 MiB for both.
All 14 PNGs matched each other (`f8113a9e15ab444a`) and all eight
diagnostic images matched these pixels. Browser, driver and guard
exits were zero. Load ranged from 35.6 to 45.4 on 18 CPUs.
Paired replayed 159 requests three times, control twice, otherwise
161. The decrease in general searches is consistent. Host contention,
variable request counts and mixed timings limit attribution of the
page time difference.

The 1× comparison ran `tools/github_hydrated_render.py
--vox-js-engine libjs --repeat 7` with Brave `a60f555df42e93cd`.
Fresh launches alternated starting with Vox and settled one second.
Vox includes audit and exit through PNG. Brave ends at CDP PNG
delivery before audit and exit. Process-tree instruction counts
are observed lower bounds without a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4515, 4154, 4452, 3979, 4387, 4514, 5027 | 30717696116, 30523137068, 30453507758, 30068003628, 31049971681, 30885840493, 31105884677 | 1, 1, 1, 0, 1, 0, 1 |
| Brave | 2962, 2808, 2762, 2710, 2851, 2856, 2919 | 20753727487, 21075242189, 21083643496, 20517819893, 20651102511, 20595457558, 20820615104 | 3, 2, 2, 1, 2, 1, 1 |

Vox lost all seven pairs. Medians were 4452 vs 2851 ms and
30,717,696,116 vs 20,753,727,487 observed instructions. Observed
max Vox / min Brave was 1.516. Load ranged from 33.5 to 42.9.
All browsers passed content checks and exited zero. Vox differed
from its reference by 62,776 pixels throughout and Brave by 76,857.
Driver and guard exited 1. Both speed and reference checks failed.

Live GitHub ran LibJS generation 999 with 81 modules, zero native
cache hits, no JavaScriptCore context and no reported errors. The
audit found 35 rows, 57 commit links, latest commit and README.
Browser and guard exited zero. Smoke and guard exited 1 with 8/11
passing and the same three differences as above. The local evidence
is in `docs/performance/github-libjs-20261215-0916.json`.

## Reinitializing reserved LibJS registers, 2026-12-15

An equal-sized recycled frame can have a different register layout.
With two registers and three retained constants followed by five
registers and one new constant, the old cleanup overwrote reserved
registers 2–4 with undefined. The new test in
`libjs/held_constants_test.v` failed on register 2 before the fix
(runtime and guard exit 1). In `2e23869cf`, cleanup happens before
initializing the reserved registers. All four held-constant tests
then passed with default GC, `-gc none` and `-prealloc -gc none`.
The fix remains active in both timing variants.

The experiment uses fixed stores for the five reserved registers on
a hit in the per-body frame cache. Frame capacity has already been
checked. The shortcut requires a full register prefix and unchanged
constant storage, count and offset, or no old or new constants.
Other layouts share initialization with general pool frames.
The new regression repeatedly reuses one frame while replacing the
constants and then changing the register count and removing constants.

Guarded V 0.5.3 `837e39b` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
With `4a3aba45a` and `VOX_LIBJS_FAST_FRAME_PREFIX` set to both 0 and 1,
the 12 tests in `libjs/held_constants_test.v`,
`libjs/context_initialization_test.v` and `libjs/parked_frames_test.v`
passed under default GC and `-gc none`. The four parked frame tests
also passed under `-prealloc -gc none`. Compiler, runtime and guard
exits were zero. The guarded `v -memory-limit 10G -enable-globals run
tools/libjs_ast_corpus.v --all` and guard exited 1 at 99/100 with
the known classes.js omission of uses-this-from-environment.

The leased 33-unit parallel production executable `03887e714e3aeb22`
used dirty inputs `252c03d7471c1e33` verified at `903828042`.
Separate diagnostics ran LibJS generations 1116 and 1107 with no
JavaScriptCore context or native cache hits. The shortcut ran on
398,828 of 398,828 parked hits vs zero of 418,598 in the control.
Three additional diagnostic pairs recorded 498,933, 388,057 and
469,744 fast initializations, covering all parked hits in each.
The controls reported zero.

A fixed local document ran 96 iterations of forEach with 512 calls to
an ordinary JavaScript addition callback each, checking the sum before
capture. With `VOX_LIBJS_NATIVE_FUNCTION_PROFILE=1`, sampling the first
and every 16th iteration thereafter gave six samples per launch.
Inclusive mean instructions per iteration were 2445888, 2437302 and
2444631 vs 2469226, 2472425 and 2466152 over three alternating pairs.
The median fell 1.0%. This includes callback and profiler costs.
Browser, driver and guard exits were zero.

Seven unprofiled alternating pairs ran
`tools/measure_load_parallelism.py --js-engine libjs --windowed
--screenshot-scale 2 --repeat 7 --control-env VOX_LIBJS_FAST_FRAME_PREFIX=0`
from fresh launch through PNG with the shortcut first on odd pairs.
All cohorts used fresh profiles and HTTP caches, retained OS caches,
1024×768, 33 populated rows and Sponsor readiness. Hash checks covered
tools, executables, libraries, references, archive manifest
`d420582bd13144bc` and 161 unique resource bodies.

| Frame prefix | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 2795, 3150, 3155, 2739, 2693, 2986, 2998 | 30885329534, 30960497742, 31495087568, 30590997327, 30834830545, 31051210729, 31011442967 |
| Control | 2856, 3129, 2747, 2835, 2413, 3022, 2850 | 30468809013, 31145115005, 31035675701, 31201702819, 30218421468, 30818449166, 31247051305 |

Fast lost pairs 2, 3, 5 and 7 on time and 1, 3, 5 and 6 on instructions.
Medians were 2986 vs 2850 ms and 30,960,497,742 vs 31,035,675,701
observed instructions. Median peak footprint rose from 941 to 956 MiB.
All 14 PNGs matched each other (`f8113a9e15ab444a`) and all eight
diagnostic images matched these pixels. Browser, driver and guard
exits were zero. Load fell from 41.2 to 28.4 on 18 CPUs. All launches
replayed 159 requests except the third fast run with 161.

A separate follow-up used the same leased binary and protocol with
`--repeat 14` after host load dropped to 15.8–25.3.

| Frame prefix | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 3137, 3169, 3106, 2956, 2899, 3590, 3823, 3560, 3963, 2864, 3328, 2527, 2580, 2582 | 31246936567, 31032808903, 30728228611, 31271804138, 31180505770, 31017110937, 32176120431, 31298054977, 32188953662, 30856494868, 30848857644, 30803617291, 30975686216, 30993506391 |
| Control | 2973, 2903, 3336, 3169, 2709, 3334, 3608, 3878, 3665, 3386, 2561, 2367, 2017, 2331 | 30908259952, 31137456455, 31327328359, 31123384904, 31122098637, 31196998279, 31192243056, 32574451625, 31083837286, 31184482232, 30796521723, 30608124885, 30602650957, 30708073115 |

Fast lost 10 of 14 on time and 9 of 14 on instructions. Median
time rose from 3071 to 3122 ms and median observed instructions
fell from 31,122,741,770.5 to 31,024,959,920. Peak footprint medians
were 938 MiB fast and 943 MiB control. Each path replayed 161 requests
twice and 159 otherwise. All 28 captures matched the first cohort
and browser, driver and guard exits were zero. Across all 21 pairs
the shortcut lost 14 on time with medians of 2998 vs 2903 ms.
The experiment was withdrawn because both page cohorts regressed
despite the callback measurement.

The experimental 1× comparison ran
`tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
with Brave `a60f555df42e93cd`. Fresh launches alternated starting
with Vox and settled one second. Vox includes audit and exit through
PNG. Brave ends at CDP PNG delivery before audit and exit.
Process-tree instruction counts are observed lower bounds without
a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3933, 3534, 3442, 3981, 4059, 3705, 3613 | 30246784180, 29484760964, 30453815555, 30472930381, 31062861050, 30687582498, 30196629720 | 0, 0, 0, 1, 1, 0, 1 |
| Brave | 2811, 2710, 2405, 2685, 2533, 2354, 2428 | 20925673560, 20618043498, 20921925743, 20720778628, 20763399478, 20824085858, 20916884026 | 1, 1, 2, 2, 1, 3, 3 |

The experiment lost all seven pairs. Medians were 3705 vs 2533 ms
and 30,453,815,555 vs 20,824,085,858 observed instructions.
Observed max Vox / min Brave was 1.507. Load ranged from 18.8 to
26.2. All browsers passed content checks and exited zero. Vox differed
from its reference by 62,776 pixels throughout and Brave by 76,857.
Driver and guard exited 1. Live GitHub ran LibJS generation 1074
with 81 modules, zero native cache hits, no JavaScriptCore context and
no reported errors. The audit found 35 rows, 57 commit links, latest
commit and README. Browser and guard exited zero. Smoke and guard
exited 1 with 8/11 passing, differing by 6106, 2345 and 9976 pixels
on inline-node, ordered-list and text-decorations.

### Restored frame path

`8ffcf6e36` removed the shortcut and kept both regressions and the
register-order fix. The four parked-frame tests passed with default
GC and `-gc none` and the four held-constant tests passed with default
GC after restoration. Compiler, runtime and guard exits were zero.
The restored parallel executable `a18f674ce5e91931` used 33 units and
dirty inputs `225c076a2577095b` verified at `918e49a3d`. The probe
ran LibJS generation 1130 without JavaScriptCore or native cache hits.
The same 1× browser comparison gave the following results.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3158, 3170, 4609, 3176, 4154, 3496, 3105 | 29318256609, 29526275025, 31096151456, 29522023588, 30493922563, 30680403366, 29352498850 | 0, 0, 1, 0, 1, 1, 1 |
| Brave | 2255, 2450, 2272, 2248, 2565, 2458, 2310 | 20960631030, 21174155713, 21001089484, 20722165203, 21245199497, 20659820709, 20900044466 | 2, 1, 0, 1, 1, 2, 1 |

Vox lost all seven pairs. Medians were 3176 vs 2310 ms and
29,526,275,025 vs 20,960,631,030 observed instructions. Observed
max Vox / min Brave was 1.505. Host load was 10.5–19.2. The build
and host conditions differ from the earlier comparison, so the time
difference between cohorts cannot be credited to the fix.
All browsers passed content checks and exited zero. Vox differed
from its reference by 62,776 pixels throughout and Brave by 76,857.
Driver and guard exited 1. The live check ran LibJS generation 996
with 81 modules, zero native cache hits, no JavaScriptCore context
and no reported errors. The audit again found 35 rows, 57 commit
links, latest commit and README. Browser and guard exited zero.
Smoke and guard exited 1 with the same three differences and 8/11
passing. Local records are in
`docs/performance/github-libjs-20261215-0931{,-restored}.json`.

## Using RegExp flag bits during replacement, 2026-12-15

A previous GitHub probe recorded 41,995 calls to [Symbol.replace].
In `6eced0d20` the intrinsic replacement method can read the global
and Unicode bits from the validated flag layout. This avoids calling
the outer getter, building a string and scanning it for g, u and v.
After replacement conversion, the shortcut checks the outer accessor,
its cache policy, native function and realm, available stack space,
receiver, prototype and all eight flag slots. When these checks fail,
ordinary property access handles custom getters and coercions.

Guarded V 0.5.3 `837e39b` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
The seven tests each in `libjs/regexp_replace_result_test.v` and
`libjs/regexp_flag_reads_test.v` passed with default GC and `-gc none`.
Replacement also passed under `-prealloc -gc none`. Each ran with
`VOX_LIBJS_REPLACE_FLAG_BITS` set to both 0 and 1. A separate test
trace recorded 426 direct reads. Compiler, runtime and guard exits
were zero. New cases cover Unicode empty matches, sticky matching,
overridden flags and global getters, a throwing getter and a getter
installed during replacement conversion. The guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and guard exited 1 at 99/100 with the known classes.js omission of
uses-this-from-environment.

The leased 33-unit parallel production executable `8979eb05df5e81cf`
used dirty inputs `1ff4de6de1b22ee0` verified at `6eced0d20`.
The diagnostic and control ran LibJS generations 1138 and 1110
without JavaScriptCore contexts or native cache hits.
`VOX_TRACE_REPLACE_FLAG_BITS=1` counted 33,186 direct reads versus
zero in the control.

Three GitHub profile pairs used `VOX_LIBJS_NATIVE_FUNCTION_PROFILE=1`.
The calling thread sampled the first call and every 16th thereafter.
Inclusive mean instructions per [Symbol.replace] call were 12519,
11725 and 11775 across 33,607, 36,954 and 35,937 calls vs 13624,
13493 and 14177 across 36,660, 35,730 and 38,168 control calls.
The median fell 13.6%. The inclusive counts reflect nested work,
profiling overhead and variation in the page's calls.

A fixed local document performed 4,096 no-match replacements of
`/z/gu` on "abc" and checked the sum of output lengths. Across three
alternating pairs, the mean of 256 inclusive samples per launch was
6790, 6832 and 6798 vs 12116, 12120 and 12135 instructions.
The median fell 43.9% on this specific operation. Browser, driver
and guard exits were zero.

Seven unprofiled alternating pairs ran
`tools/measure_load_parallelism.py --js-engine libjs --windowed
--screenshot-scale 2 --repeat 7 --control-env VOX_LIBJS_REPLACE_FLAG_BITS=0`
from fresh launch through PNG with direct bits first on odd pairs.
Both comparisons used fresh profiles and HTTP caches, retained OS
caches, 1024×768, 33 populated rows and Sponsor readiness. Hash checks
covered tools, executables, libraries, references, archive manifest
`d420582bd13144bc` and 161 unique resource bodies.

| Replace flags | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 3711, 4050, 3862, 4452, 4360, 4152, 4175 | 30908613649, 31757153452, 31012918868, 32575310774, 32497346224, 31742429694, 31742552861 |
| Control | 4194, 4281, 4072, 3936, 4424, 4256, 4109 | 32299648430, 32348888241, 31945764199, 30922133857, 31946844772, 32288342727, 32760924440 |

Fast lost pairs 4 and 7 on time and 4 and 5 on instructions. Medians
were 4152 vs 4194 ms and 31,742,552,861 vs 32,288,342,727 observed
instructions. Median peak footprint was 982 vs 994 MiB. All 14 PNGs
matched each other (`f8113a9e15ab444a`) and all eight diagnostic
images matched these pixels. Browser, driver and guard exits were zero.
Each path replayed 161 requests except fast pairs 1 and 3 and control
pair 4 with 159. Load ranged from 124.3 to 138.6 on 18 CPUs. The
profile supports a local improvement. Contention and workload variation
limit attribution of the page timing difference.

The 1× comparison attempted `tools/github_hydrated_render.py
--vox-js-engine libjs --repeat 7` with Brave `a60f555df42e93cd`.
Fresh launches were to alternate starting with Vox and settle one
second. Vox includes audit and exit through PNG. Brave ends at CDP
PNG delivery before audit and exit. Process-tree instruction counts
are observed lower bounds without a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5304 | 31406496708 | 1 |
| Brave | 5785 | 22250580906 | 3 |

Brave's teardown watchdog expired after the first capture. Brave
exited 2, Vox exited zero, and the driver and guard exited 1. Load
was 115.2 before Vox. The Brave failure record lacks a load sample.
Both content audits passed. Vox differed from its reference by 62,776
pixels and Brave by 76,857. The single observed instruction ratio
was 1.411. This failed cohort was not retried and establishes no
speed result against Brave.

Live GitHub ran LibJS generation 993 with 81 modules, zero native
cache hits, no JavaScriptCore context and no reported errors. The
audit found 35 rows, 58 commit links, latest commit and README.
Browser and guard exited zero. Smoke and guard exited 1 with 8/11
passing. Differences remained 6106, 2345 and 9976 pixels on inline-node,
ordered-list and text-decorations. Local records are in
`docs/performance/github-libjs-20261215-0958.json`, including
`finalpair/0-brave.failure.json` under the driver's chrome engine name.

## Direct LibJS own property checks, 2026-12-15

Commit `a7d12bd37` lets the installed Object.prototype.hasOwnProperty
answer a single string or symbol argument directly from ordinary
storage, including the array length property. A property containing
undefined or a getter still counts. Exotic objects, key conversions,
primitive receivers, stack pressure and native profiling retain
the normal call path.

V 0.5.3 `837e39b` compiled the focused tests with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
The three direct_has_own_test cases ran with default GC, `-gc none`
and `-prealloc -gc none`. Five object_prototype_methods_test cases ran
with default GC and `-gc none`. Each binary ran with
`VOX_LIBJS_DIRECT_HAS_OWN` set to 0 and 1 under the 3 GiB runtime
guard. Compilers, tests and guards exited zero.
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and its guard exited 1 with 99/100 passing. The existing classes.js
difference concerns the missing uses-this-from-environment annotation.

The leased 33-unit parallel production build `ee37ef1441b37808`
used dirty build inputs `55d8831ff7bff3a9` verified at `a7d12bd37`.
GitHub diagnostics recorded LibJS generations 1129 and 1126 with
no JavaScriptCore context and zero native cache hits. The candidate
had 2104 cache misses. `VOX_TRACE_HAS_OWN=1` recorded 33,830 direct
checks and zero in the control. Three further traced pairs recorded
32,121, 33,268 and 31,451 checks versus zero.

A local document tested one present and one absent key per iteration
and required 30,000 hits from 60,000 checks before capture. Across
three alternating pairs the calling thread spent 241, 240 and 240
million instructions in javascript_execution_and_bindings excluding
nested stages versus 283, 283 and 284 million. The median fell 15.2%
for this instrumented loop. Each launch executed LibJS generation 19
with zero cache hits and no JavaScriptCore context. Browser, driver
and guard exits were zero.

Seven unprofiled alternating pairs used
`tools/measure_load_parallelism.py --js-engine libjs --windowed
--screenshot-scale 2 --repeat 7 --control-env VOX_LIBJS_DIRECT_HAS_OWN=0`
from fresh launch through PNG, direct checks first on odd pairs.
Both browser comparisons used private profiles and HTTP caches,
retained OS caches, 1024×768, 33 populated rows and Sponsor readiness.
Hash checks covered tools, executables, libraries, references, archive
manifest `d420582bd13144bc` and 161 unique resource bodies.

| Own property | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 4960, 4351, 5206, 4313, 4629, 4818, 4682 | 32236966595, 31544973182, 32493036936, 31552827396, 32198315428, 32846626149, 31618168901 |
| Control | 4825, 4993, 4690, 4187, 4445, 4743, 4392 | 32878328034, 32467770385, 32527523775, 31103791864, 31653811733, 32424604119, 31908222334 |

Median time was 4682 vs 4690 ms. Direct checks lost every time pair
except pair 2. Median observed instructions were 32,198,315,428 vs
32,424,604,119 with regressions in pairs 4–6. Median peak footprint
was 973 vs 971 MiB. All 14 PNGs matched each other (`f8113a9e15ab444a`)
and all eight diagnostic images matched their pixels. Browser, driver
and guard exits were zero. Request counts varied from 159 to 162 and
load from 95.0 to 106.3 on 18 CPUs. These results support a local
saving but leave the effect on page time unresolved.

The 1× comparison attempted seven alternating pairs via
`tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
with Brave `a60f555df42e93cd`, Vox first and one second of settling.
Launch through PNG includes audit and exit for Vox. Brave ends at CDP
PNG delivery before audit and shutdown. Sampled process-tree counts
are lower bounds and omit outside services.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5483 | 31586487519 | 0 |
| Brave | 2958 | 21115346873 | 1 |

Brave's teardown watchdog expired after the first capture. Brave
exited 2, Vox exited zero and the driver and guard exited 1.
Load was 114.2 before Vox and absent from the Brave failure record.
Both content audits passed, but Vox and Brave differed from their
unchanged references by 62,776 and 76,857 pixels respectively.
The single observed instruction ratio was 1.496 without a Vox upper
bound. This failed attempt was retained without retry. It cannot
establish a speed advantage.

Live GitHub ran LibJS generation 1029 with 81 modules, zero native
cache hits, no JavaScriptCore context and zero reported errors.
The audit found 35 rows, 58 commit links, latest commit and README.
Browser and guard exited zero. Smoke and guard exited 1 with 8/11
passing. Differences remained 6106, 2345 and 9976 pixels on inline-node,
ordered-list and text-decorations. The local record
`docs/performance/github-libjs-20261215-1021.json` includes the
Brave failure and all completed measurements.

## LibJS reduction callback storage, 2026-12-15

Commit `35563c952` gives each invocation of reduce or reduceRight a
single four-value argument buffer. After each element read the runtime
checks whether the current callback copies its arguments into a frame.
Proxies and other ineligible callees still receive owned lists.
Focused cases check retained arguments across nested reductions, holes,
reverse iteration and proxy argument identity.

V 0.5.3 `837e39b` compiled `libjs/array_reduce_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`. All eight cases
passed under default GC, `-gc none` and `-prealloc -gc none`, each
with `VOX_LIBJS_REDUCE_STACK_ARGUMENTS` set to 0 and 1. Compilers,
tests and memory guards exited zero with a 3 GiB runtime limit.
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and guard exited 1. The only difference across 100 fixtures was
the known missing uses-this-from-environment annotation in classes.js.

The leased parallel 33-unit production executable `eec8d515cbc85bee`
used dirty build inputs `c4479c3186318690` verified at `35563c952`.
GitHub diagnostics recorded LibJS generations 1178 and 1149 with zero
native cache hits and no JavaScriptCore context.
`VOX_LIBJS_TRACE_REDUCE=1` recorded 8,698 stack calls vs zero in
the control. Three additional traced pairs recorded 9,388, 9,445
and 9,269 calls vs zero.

A local document checked a sum of 5,382,000 from 60 iterations of
both methods on 300 integers, totaling 36,000 callback invocations.
Three alternating pairs recorded 86, 86 and 86 million calling-thread
instructions vs 99, 99 and 98 million in javascript_execution_and_bindings
excluding nested stages. This instrumented loop used about 13% fewer
instructions. Each launch ran LibJS generation 19 with zero cache hits
and no JavaScriptCore context. Browser, driver and guard exits were zero.

Seven unprofiled alternating pairs ran
`tools/measure_load_parallelism.py --js-engine libjs --windowed
--screenshot-scale 2 --repeat 7 --control-env VOX_LIBJS_REDUCE_STACK_ARGUMENTS=0`
from fresh launch through PNG, stack arguments first on odd pairs.
Both browser comparisons used fresh profiles and HTTP caches, retained
OS caches, 1024×768, 33 populated rows and Sponsor readiness. Hashes
covered executables, libraries, tools, references, archive manifest
`d420582bd13144bc` and 161 distinct bodies.

| Reduction | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 5865, 6597, 6384, 6410, 6470, 6086, 5974 | 33597871496, 34584890743, 33612946958, 32036960038, 33173707939, 32846238567, 32666932161 |
| Control | 5998, 6297, 6070, 6402, 6679, 7107, 6226 | 34329149744, 34066981417, 34047089545, 33624019097, 33361244459, 32561882424, 34193981773 |

The stack path lost pairs 2–4 on time and pairs 2 and 6 on instructions.
Medians were 6384 vs 6297 ms and 33,173,707,939 vs 34,047,089,545
observed instructions. Median peak footprint was 989 vs 993 MiB.
All 14 PNGs matched each other (`f8113a9e15ab444a`) and all eight
diagnostic captures matched their pixels. Browser, driver and guard
exits were zero. Each launch replayed 161 requests except candidate
pairs 2 and 7 with 162. Load ranged from 176.1 to 253.0 on 18 CPUs.
The isolated savings justify retaining the change. The slower page
median and high contention leave page speed unresolved.

The 1× comparison attempted seven alternating pairs with
`tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
and Brave `a60f555df42e93cd`. Vox started first with one second of
settling in each browser. Launch through PNG includes audit and exit
for Vox and ends at CDP PNG delivery before audit and exit for Brave.
Observed process-tree counts are lower bounds without a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 6727 | 33082950658 | 1 |
| Brave | 4196 | 20958754778 | 3 |

Brave's teardown watchdog expired after the first capture. Vox exited
zero, Brave exited 2 and the driver and guard exited 1. Load was 250.2
before Vox and absent from the Brave failure record. Both content
audits passed. Vox differed from its reference by 62,776 pixels and
Brave by 76,857. The observed instruction ratio was 1.578. This
failed attempt was retained without retry and establishes no speed win.

Live GitHub executed LibJS generation 1120 with 81 modules, zero native
cache hits, no JavaScriptCore context and no reported errors. The audit
found 35 rows, 75 commit links, latest commit and README. Browser and
guard exited zero. Smoke and guard exited 1 with 8/11 passing. Pixel
differences remained 6106, 2345 and 9976 for inline-node, ordered-list
and text-decorations. Local records including the shutdown failure
are in `docs/performance/github-libjs-20261215-1044.json`.

## Direct JSON token output in LibJS, 2026-12-15

Commit `4f9b9c409` writes JSON syntax, short escape sequences and
formatted numbers into the UTF-16 output array after the existing
maximum length check. This removes a temporary UTF-16 allocation
for each token. Keys, string contents and custom indentation retain
their original code units. The new test combines escaped text,
non-ASCII keys, supplementary characters and custom indentation
with arrays, booleans, null and an exponent.

Guarded V 0.5.3 `837e39b` compiled `libjs/json_stringify_test.v`
with `-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n
-nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
All 13 cases passed with default GC, `-gc none` and
`-prealloc -gc none`. The default GC build of
`libjs/string_length_test.v` also passed. Each binary ran with
`VOX_LIBJS_JSON_DIRECT_ASCII` set to 0 and 1 and a 3 GiB runtime
limit. Compiler, test and guard exits were zero. The guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and guard exited 1 at 99/100 with the existing missing
uses-this-from-environment annotation in classes.js.

The leased 33-unit parallel production executable `d9cfad95680847c5`
used dirty build inputs `a5fa05ce6fc1f827` verified at `4f9b9c409`.
Separate GitHub diagnostics recorded LibJS generations 1230 and 1120
with no JavaScriptCore context or native cache hits.
`VOX_LIBJS_TRACE_JSON_ASCII=1` counted 31,044 direct writes and zero
in the control. Three additional traced pairs recorded 26,634, 31,283
and 28,694 direct writes vs zero.

A local document serialized a four-key object containing a nested
array 1,500 times and checked the combined length of 90,000 units.
Three alternating pairs spent 59, 59 and 60 million calling-thread
instructions vs 74, 74 and 73 million in javascript_execution_and_bindings
excluding nested stages. The median fell about 20% on this instrumented
loop. Each launch executed LibJS generation 19 with zero cache hits and
no JavaScriptCore context. Browser, driver and guard exits were zero.

Seven alternating unprofiled pairs used
`tools/measure_load_parallelism.py --js-engine libjs --windowed
--screenshot-scale 2 --repeat 7 --control-env VOX_LIBJS_JSON_DIRECT_ASCII=0`
from fresh launch through PNG with direct writes first on odd pairs.
Both browser comparisons used private profiles and HTTP caches, retained
OS caches, 1024×768, 33 populated rows and Sponsor readiness. Hash checks
covered tools, executables, libraries, references, archive manifest
`d420582bd13144bc` and 161 unique resource bodies.

| JSON tokens | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 3707, 3851, 4170, 4378, 4585, 4600, 4139 | 31257662137, 31038578711, 31501384264, 31304898497, 32196797936, 32368595964, 32021982278 |
| Control | 4194, 3935, 4035, 4348, 4119, 4581, 4301 | 32159260158, 32357657522, 31151435442, 32646679791, 32491715729, 32036845326, 31361238929 |

Direct writes lost pairs 3–6 on time and pairs 3, 6 and 7 on
instructions. Medians were 4170 vs 4194 ms and 31,501,384,264 vs
32,159,260,158 observed instructions. Median peak footprint was
977 vs 983 MiB. All 14 PNGs matched each other (`f8113a9e15ab444a`)
and all eight diagnostic images matched those pixels. Browser, driver
and guard exits were zero. Request counts were 161 except direct
pairs 1, 2 and 7 and control pairs 3 and 7 with 159. Load ranged from
127.5 to 148.7 on 18 CPUs. The isolated result supports the change.
Contention and variable page work leave the timing effect unresolved.

The 1× comparison attempted seven alternating pairs with
`tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
and Brave `a60f555df42e93cd`. Vox started first. Each browser
settled for one second. Launch through PNG includes audit and exit
for Vox. Brave ends at CDP PNG delivery before audit and exit.
Sampled process-tree totals are lower bounds without a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5804 | 31868034737 | 1 |
| Brave | 3150 | 21647197108 | 2 |

Brave's teardown watchdog expired after the first capture. Brave
exited 2, Vox exited zero and the driver and guard exited 1.
Load was 153.5 before Vox and missing from the Brave failure record.
Both content audits passed. Vox differed from its unchanged reference
by 62,776 pixels, including just 28 in the first 192 rows. Brave
differed by 76,857 pixels. The observed instruction ratio was 1.472.
This failed attempt was retained without retry and cannot establish
a speed advantage.

Live GitHub executed LibJS generation 1042 with 81 modules, zero native
cache hits, no JavaScriptCore context and no reported errors. The
audit found 35 rows, 62 commit links, latest commit and README.
Browser and guard exited zero. Smoke and guard exited 1 with 8/11
passing. Differences remained 6106, 2345 and 9976 pixels on inline-node,
ordered-list and text-decorations. Local records including the Brave
failure are in `docs/performance/github-libjs-20261215-1141.json`.

## LibJS JSON key snapshots, 2026-12-15

Commit `82faa163b` reuses immutable property metadata for ordinary
objects with string-only shapes in JSON.stringify. LibJS charges the
key enumeration budget before reading values. A getter or replacer can
change a later value, but the original metadata still determines key
order and enumerability. Numeric keys, symbols, exotic storage and
explicit property lists retain the original path.

Guarded V 0.5.3 `837e39b` compiled `libjs/json_stringify_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
All 15 tests passed with default GC, `-gc none` and
`-prealloc -gc none`, each with `VOX_LIBJS_JSON_SHAPE_KEYS` set to
0 and 1. Compilers, tests and guards exited zero with a 3 GiB runtime
limit. The guarded `v -memory-limit 10G -enable-globals run
tools/libjs_ast_corpus.v --all` and guard exited 1 with 99/100 passing.
The existing classes.js difference is the missing
uses-this-from-environment annotation.

### Retaining watchdog failures

Earlier Brave watchdog exits stopped the remaining scheduled launches.
In `645c9a46e` the GitHub driver reads the exact saved failure receipt
when Brave exits 2 after capture with a teardown watchdog message
and no forced cleanup. It records the failed trial once, checks its
audit and PNG, and continues the original schedule. Any abnormal exit
still fails the cohort. Forced cleanup, crashes and unidentified
shutdown errors still stop collection. No timing boundary changed.
Guarded `/usr/bin/python3 -m unittest discover -s tools -p PATTERN`
passed for `github_hydrated_render_test.py` (8) and
`measure_browser_instructions_test.py` (42), all exits zero.

### Experimental build

The leased parallel 33-unit production executable `7502ebc2e453a588`
used dirty inputs `c39755665654e590` verified at `82faa163b`.
GitHub diagnostics recorded LibJS generations 1139 and 1135 with no
JavaScriptCore context and zero native cache hits.
`VOX_LIBJS_TRACE_JSON_SHAPE=1` recorded 1,030 borrowed key snapshots
vs zero. Three further traced pairs recorded 1,177, 1,053 and 1,037
vs zero in all controls.

A local document serialized a four-key object with a nested array
1,500 times, checking the combined length of 90,000. The calling
thread spent 54, 54 and 54 million instructions in
javascript_execution_and_bindings excluding nested stages vs 59, 59
and 60 million. The median fell about 8% on this instrumented loop.
Each launch ran LibJS generation 19 without a JavaScriptCore context
or cache hits. Browser, driver and guard exits were zero.

Seven alternating unprofiled pairs used
`tools/measure_load_parallelism.py --js-engine libjs --windowed
--screenshot-scale 2 --repeat 7 --control-env VOX_LIBJS_JSON_SHAPE_KEYS=0`
from fresh launch through PNG, borrowing first on odd pairs.
Both comparisons used private profiles and HTTP caches, retained
OS caches, 1024×768, 33 populated rows and Sponsor readiness.
Hash checks covered tools, executables, libraries, references,
archive manifest `d420582bd13144bc` and 161 unique resource bodies.

| JSON keys | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 5066, 4585, 5182, 4291, 4691, 5111, 4647 | 32909709037, 32295074324, 32240834597, 31777549625, 32561247678, 33292446956, 31692704676 |
| Control | 4570, 4480, 4943, 4698, 4453, 4441, 4954 | 32081229934, 31180242219, 33784845930, 32558583821, 31481550012, 32238260792, 32598147126 |

The candidate lost pairs 1–3, 5 and 6 on time and 1, 2, 5 and 6 on
instructions. Medians were 4691 vs 4570 ms and 32,295,074,324 vs
32,238,260,792 observed instructions. Median peak footprint was
992 vs 963 MiB. All 14 PNGs matched each other (`f8113a9e15ab444a`)
and the eight diagnostic captures matched those pixels. Browser,
driver and guard exits were zero. Request counts varied from 159 to
162 and load ranged from 155.2 to 178.5 on 18 CPUs. Contention makes
attribution uncertain. The page results did not justify keeping the
optimization despite the isolated saving.

### Seven scheduled Vox and Brave pairs

The same experimental build ran at 1× against Brave `a60f555df42e93cd`
with `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`,
alternating with Vox first on odd pairs. Each browser settled one
second. Launch through PNG includes audit and exit for Vox. Brave
ends at CDP PNG delivery before audit and exit. Sampled process-tree
totals are lower bounds excluding outside services.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5264, 5061, 5018, 4784, 4932, 5246, 5070 | 31055934333, 31082491353, 30852402575, 30929478582, 30337048317, 30850420845, 31055025093 | 0, 0, 0, 0, 1, 0, 1 |
| Brave | 3025, 3018, 2964, 2851, 2939, 2865, 2886 | 21384097247, 21514878583, 20863855528, 20938106555, 21112266578, 20896759563, 20900067527 | 1, 1, 2, 1, 2, 1, 1 |

All 14 content audits passed. Every Vox image differed by 62,776
pixels from its unchanged reference and every Brave image by 76,857
from its own. All Vox processes exited zero. All seven Brave processes
exited 2 after capture with the teardown watchdog message. No attempts
were retried or omitted. The driver and guard exited 1. Load ranged
from 150.7 to 161.8. Diagnostic medians were 5061 vs 2939 ms and
30,929,478,582 vs 20,938,106,555 instructions. The highest observed
Vox count divided by the lowest Brave count was 1.490 without a Vox
upper bound. This failed cohort establishes no speed advantage.

Live GitHub ran LibJS generation 1027 with 81 modules, zero native
cache hits, no JavaScriptCore context and no reported errors. The
audit found 35 rows, 60 commit links, latest commit and README.
Browser and guard exited zero. Smoke and guard exited 1 with 8/11
passing. Differences remained 6106, 2345 and 9976 pixels for inline-node,
ordered-list and text-decorations. Local records including the seven
failure receipts are in `docs/performance/github-libjs-20261215-1213.json`.

### Restored serializer

Commit `6d4e2cac2` restored the previous implementation and kept the two
semantic tests. All 15 tests passed again in all three memory modes
with the same commands and zero compiler, runtime and guard exits.
The retired switch no longer changes execution. The page measurements
above apply to the experimental bundle only.

## Rejected reuse of containing-block paths during intrinsic sizing, 2026-12-15

A diagnostic on parallel production `7502ebc2e453a588` with
`VOX_LIBJS_JSON_SHAPE_KEYS=0` recorded 2,485 uncommitted layout
lookups. Of these, 2,372 had min_content_width in the measurement
chain. This indicated frequent sizing work. The subsequent experiment
targets the setup of repeated measurements. It does not remove these
lookups or skip layout passes. The probe ran LibJS generation 1194,
no JavaScriptCore context or native cache hits, all exits zero.

A cached path already contains the measured root's containing blocks
followed by any additional external blocks used by descendants. Fresh
width and height measurements can copy current geometry from this
ordered list without walking the ancestor chain first. On cache misses
or topology changes, the original walk still runs. Partly populated
states continue to check each slot before copying.

Guarded V 0.5.3 `837e39b` compiled `layout/intrinsic_seed_visits_test.v`
with `-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n
-nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
All six tests passed with default GC, `-gc none` and
`-prealloc -gc none`, each with `VOX_DIRECT_INTRINSIC_SEED_REPLAY`
set to 0 and 1. The new case changes both ancestor and external
geometry between measurements and verifies the first snapshot stays
independent. Default GC also passed with
`VOX_DISABLE_INTRINSIC_SEED_VISITS=1`,
`VOX_RETAIN_INTRINSIC_SEED_WALK=1` and
`VOX_INTRINSIC_SEED_VISIT_DIAGNOSTICS=1` separately.
Compiler, runtime and guard exits were zero with 3 GiB runtime limits.

The leased parallel 33-unit production executable `92d27d34ada8da54`
used dirty build inputs `dec9bddbdef73582` verified at `ca7a4a891`.
Separate GitHub probes ran LibJS generations 1172 and 1183 with no
JavaScriptCore context or native cache hits. Diagnostics recorded
1,438 direct replays across 40,789 blocks vs zero. Three additional
traced pairs recorded 1,230, 1,418 and 1,418 replays across 33,692,
39,875 and 39,875 blocks vs zero. Both offsetWidth probes ran two
passes, consuming 3140 vs 3161 million traced instructions. These
diagnostics overlapped a test build. Unprofiled pairs started after
the tests ended.

A local fixture with ten nested divs inside each of 160 inline blocks
timed out waiting for a positive body width and capture readiness
after 45 seconds. The driver and guard exited 1. A separate fixture
put the inline blocks inside the nested divs and signaled readiness
independently of geometry. Three instrumented pairs recorded
84,233,691, 84,423,909 and 84,513,855 exclusive flow layout thread
instructions vs 84,488,994, 84,352,892 and 84,034,792. A separate
diagnostic pair traced 137 direct replays across 1,781 blocks vs zero.
All eight PNGs matched (`964defdfdb0cc0dd`). Browser, driver and guard
exits were zero. This provides no evidence of a local instruction saving.

Seven alternating unprofiled pairs ran
`tools/measure_load_parallelism.py --js-engine libjs --windowed
--screenshot-scale 2 --repeat 7 --control-env VOX_DIRECT_INTRINSIC_SEED_REPLAY=0`
from fresh launch through PNG, direct reuse first on odd pairs.
Both browser comparisons used fresh profiles and HTTP caches, retained
OS caches, 1024×768, 33 populated rows and Sponsor readiness. Hash checks
covered executables, libraries, tools, references, manifest
`d420582bd13144bc` and 161 unique resource bodies.

| Intrinsic layout | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 5153, 6004, 5566, 4630, 5025, 3908, 5787 | 32718991230, 31766760132, 32544875846, 31833454331, 32733658193, 31050345302, 33434235757 |
| Control | 4500, 5999, 5839, 6016, 5224, 5438, 4355 | 31811807078, 33470215215, 31922593720, 31750812472, 31938625590, 31756554245, 32782129331 |

Direct reuse lost pairs 1, 2 and 7 on time and 1, 3, 4, 5 and 7 on
instructions. Medians were 5153 vs 5438 ms and 32,544,875,846 vs
31,922,593,720 observed instructions. Median peak footprint rose from
969 to 984 MiB. All 14 PNGs matched each other (`f8113a9e15ab444a`)
and the nine diagnostic images matched those pixels. Launches replayed
159–162 requests. Load ranged from 151.0 to 172.8 on 18 CPUs. Browser,
driver and guard exits were zero. The lower time median is inconclusive
given the spread and contention. Higher instruction and memory medians
and the isolated measurements led to withdrawal of the runtime change.

The same experimental build attempted seven alternating pairs at 1×
with `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
and Brave `a60f555df42e93cd`. Vox started first. Both browsers settled
one second. Launch through PNG includes audit and exit for Vox. Brave
ends at CDP PNG delivery before audit and exit. Observed process-tree
instruction totals are lower bounds without a Vox upper bound.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5358, 7170, 6833 | 31011715945, 33027314434, 33010694433 | 1, 1, 0 |
| Brave | 3301, 3705, 3103 | 21845065373, 21522047440, 21666704230 | 3, 2, 0 |

All six completed content audits passed. Vox differed from its pinned
reference by 62,776 pixels each time. Brave differed by 76,857, 76,859
and 76,857 pixels. Vox exited zero three times. Each completed Brave
launch exited 2 after a teardown watchdog expiry. The fourth Brave
launch timed out during the post-capture CDP audit. The driver did not
retain that launch's counters, PNG or final exit. Driver and guard
exited 1. No attempt was retried. Load ranged from 176.9 to 203.5.
Diagnostic medians for the three pairs were 6833 vs 3301 ms and
33,010,694,433 vs 21,666,704,230 instructions. The highest observed
Vox count divided by the lowest Brave count was 1.535. This incomplete
cohort establishes no speed advantage.

Live GitHub executed LibJS generation 1142 with 81 modules, zero native
cache hits, no JavaScriptCore context and no reported errors. The
audit found 35 rows, 58 commit links, latest commit and README.
Browser and guard exited zero. Smoke and guard exited 1 with 8/11
passing. Differences remained 6106, 2345 and 9976 pixels on inline-node,
ordered-list and text-decorations. Local evidence is in
`docs/performance/github-libjs-20261215-1252.json`.

### Retained changes

The experimental implementation was removed before commit. The original
layout code with the regression in `b7efa7c14` passed all six tests
again under default GC and `-gc none`, all exits zero. The removed
switch no longer changes behavior. The measurements above apply only
to the experimental bundle.

Commit `d01657387` saves the frozen counters, PNG, audit error and
process status for future CDP audit failures. It propagates the error
and marks the receipt invalid. It cannot recover the fourth Brave
launch above. Guarded `PYTHONPATH=tools /usr/bin/python3 -m unittest
measure_browser_instructions_test github_hydrated_render_test` passed
51 tests including timeouts on blank and direct launches. Test and
guard exited zero. No browser comparison was retried.

## 2026-12-15 — LibJS Array.filter callback storage

Commit `3880a01ee` uses the live own-data read shared with forEach
and lends a three-value buffer to callees that copy arguments.
The initial replay profile counted 1,833 filter calls. Separate
`VOX_LIBJS_TRACE_FILTER=1` runs recorded 8,338 borrowed calls on the
probe and 9,250, 9,148 and 8,312 across three candidate captures,
zero for the baseline and three controls. Probe and baseline executed
LibJS generations 1116 and 1128 with the native cache enabled, zero
hits and no JavaScriptCore context.

V 0.5.3 837e39b compiled `libjs/array_filter_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"` under default GC,
`-gc none` and `-prealloc -gc none`. All builds, four tests in both
switch settings per build and guards exited zero. Guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
exited 1 with 99/100 passing. The known classes.js constructor
difference omits uses-this-from-environment.

The leased 33-unit parallel production executable `cd2975690887de74`
used dirty head `72f542d34`, build inputs `24c47999d80b89a0`.
The 161-body replay manifest was `d420582bd13144bc`. Executables,
native libraries, resources, references and driver hashes were checked
throughout. Trials used fresh private profiles and retained OS caches.

### Isolated diagnostic and page comparison

Filtering 300 integers 120 times checked 18,000 retained elements.
Main-thread JavaScript execution and bindings took 110665956,
110773475 and 110661096 instructions versus 128083865, 128005310
and 128060661 in controls, a 13.6% median reduction. Order was
fast/control, control/fast, fast/control. Separate traces counted
36,000 versus zero borrowed calls. All eight launches executed
LibJS generation 19 with zero native hits and no JSC context.
This isolated saving is the reason to retain the change.

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_FAST_FILTER=0`
alternated fresh launches through PNG with the hydrated row selector.
All 14 images matched the diagnostic baseline exactly. All browsers
and guards exited zero. Requests varied from 159 to 162. Median
elapsed time increased from 4504 to 4589 ms and observed instructions
from 32.249 to 32.364 billion. Median process CPU fell from 5161 to
5093 ms. Load ranged from 133.7 to 153.5 on 18 CPUs. These mixed
results establish no page speedup.

| Filter | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 4376, 4589, 4158, 4521, 4812, 5287, 4725 | 32363655119, 32176205855, 31650042818, 32271269741, 32938631158, 32484393636, 32795426289 |
| Control | 4720, 4504, 4243, 4096, 4350, 4932, 4535 | 33006023435, 32452087999, 32196933416, 31253200849, 32305448192, 32248962275, 31867447363 |

### Incomplete browser comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
used the same original-origin scripted replay at 1024×768, 1×,
one second settle, alternating first engine. Fresh launch through
PNG includes Vox audit and exit. Brave `a60f555df42e93cd` ends at
CDP PNG delivery before audit and exit. Sampled process trees give
lower bounds and omit outside services and potentially short-lived
helpers. Load ranged from 133.4 to 156.2.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5875, 5688, 5196, 5041, 5035, 5171, 5286 | 32391291934, 32828882796, 31297048233, 31075277282, 30945869076, 31949262989, 31109893496 | 0, 0, 0, 1, 1, 0, 0 |
| Brave | 2923, 2862, 2969, 2918, 2930, 2824 | 21535761991, 21068520260, 21245048489, 20731748563, 20749790199, 20848622765 | 3, 2, 2, 2, 2, 1 |

Vox median was 5196 ms versus 2920 ms for available Brave captures.
Highest observed Vox divided by lowest observed Brave instructions
was 1.584. All 13 content audits passed. Each Vox capture differed
from its reference by 62,776 pixels. Brave differed by 76,859 then
76,857 pixels. Vox exited zero, Brave exited 2 after teardown
watchdog expiry on all six launches. A disappearing .jscc temporary
file interrupted profile deletion after Vox capture seven. Brave
seven never launched. Driver and guard exited 1. No retries or
acceptance credit. Commit `6fcde89d5` bounds cleanup retries for
vanished entries with the profile still present. Guarded
`PYTHONPATH=tools /usr/bin/python3 -m unittest measure_browser_instructions_test
github_hydrated_render_test` passed 52 tests, exit zero.

Live GitHub executed LibJS generation 1097 with 81 modules, zero
native cache hits, no JSC context or reported errors, 35 rows,
59 commit links, latest commit and README. Browser and guard exited
zero. Screenshot smoke and guard exited 1 with 8/11 passing. Inline-node,
ordered-list and text-decorations differed by 6106, 2345 and 9976
pixels. Local evidence is in
`docs/performance/github-libjs-20261215-1426.json`.

## Rejected inline storage for the first RegExp replacement, 2026-12-15

The initial LibJS native profile counted 32,895 Symbol.replace calls.
Candidate `d71ee939d` stored the first match locally, growing a list
only for subsequent matches. Three separate diagnostic replays with
`VOX_LIBJS_TRACE_FIRST_REPLACE=1` saw 15,413, 15,106 and 14,945
single-match replacements among 16,668, 16,340 and 16,167 uses of
the local slot. Controls had zero. Separate probe and control audits
confirmed LibJS generations 1132 and 1171, native cache enabled with
zero hits, no JavaScriptCore context.

The leased production build used 33 parallel C units, dirty verified
head `3ec88f932`, inputs `471b317195aeec0d`, executable
`33a67190da6aa20e`. Browser and library hashes, driver, fixture
and reference hashes were checked during measurement. Trials used
private fresh profiles and retained OS caches. Local receipts are in
`docs/performance/github-libjs-20261215-1504.json`.

### Same-binary trials

A diagnostic trimmed both ends of a string 12,000 times, checking
each result. Main-thread JS execution and bindings used 443317480,
442690518 and 443315581 instructions versus 460925927, 461071978
and 457541638 for controls, a 3.8% median saving. Order was fast/control,
control/fast, fast/control. Separate traces recorded 24,000 versus zero
local matches. All eight runs reached LibJS generation 19 with zero
native hits and no JSC context. Exits and guard were zero.

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_INLINE_FIRST_REPLACE=0`
alternated fresh launches through hydrated PNG capture. All 14 PNGs
matched the diagnostic baseline. Requests varied from 159 to 162.
All exits were zero. On 18 CPUs with load 125.7–142.5, median elapsed
time rose from 4637 to 4826 ms, median observed instructions from
31.711 to 31.858 billion, process CPU from 4963 to 4995 ms and median
peak root footprint from 962 to 990 MiB. Contention limits attribution.
The isolated saving did not justify keeping the change.

| First match | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 4830, 4925, 4941, 4826, 4771, 4645, 4397 | 32108800580, 32203110510, 31512304526, 31857585850, 31878139549, 31320591826, 31320707809 |
| Control | 4195, 4610, 5193, 5269, 4674, 4509, 4637 | 31025287307, 31085005627, 32920458481, 33514952266, 31225539381, 31710802065, 32001177098 |

### Browser comparison for the withdrawn candidate

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
ran seven alternating pairs on original-origin scripted replay
`d420582bd13144bc` at 1024×768, 1× and one second settle. Brave
executable `a60f555df42e93cd` ended at CDP PNG delivery before audit
and exit. Vox included audit and exit through PNG. Both included
startup. Process-tree samples are lower bounds and can miss helpers
and outside services. Host load was 147.6–205.7.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5609, 4885, 5599, 4911, 5373, 5187, 5040 | 31402617479, 30375733353, 31350503621, 30990872513, 31167633003, 30949595732, 30033014309 | 1, 1, 0, 0, 0, 1, 1 |
| Brave | 2853, 3034, 2959, 2839, 3000, 2876, 2997 | 20549080931, 21332441287, 21169801943, 20833976594, 20922160741, 21143078427, 20844926629 | 1, 2, 1, 1, 2, 2, 3 |

Medians were 5187 ms for Vox and 2959 ms for Brave. Highest observed
Vox divided by lowest observed Brave instructions was 1.528. All
14 content audits passed. Every Vox capture differed from its own
reference by 62,776 pixels, every Brave capture by 76,857. Vox
exited zero throughout. Brave exited 2 after teardown watchdog expiry
throughout. Driver exit 1, guard exit 125 for remaining children.
No acceptance credit.

The first Vox PNG differed in just 28 pixels above row 192.
Comparing reference rows 288–383 against candidate rows 287–382
reduced mismatches from 12,238 to 2,798. For reference rows 384–703
the same offset reduced 37,265 to 22,416. This points to a partial
vertical displacement. Acceptance used the original unshifted PNGs.

Live GitHub ran LibJS generation 1083 with 80 modules, zero native
hits, no JSC context and no reported errors. The audit saw 35 rows,
59 commit links, latest commit and README. Browser and guard exited
zero. Smoke and guard exited 1 with 8/11 passing. Inline-node,
ordered-list and text-decorations differed by 6106, 2345 and 9976 pixels.

### Retained tests

Commit `8de8d4e23` restored the implementation. New tests cover
mutation of an earlier result by later exec calls and a nested
replacement using the same global regex. V 0.5.3 837e39b compiled
`libjs/regexp_replace_result_test.v` using `-memory-limit 10G
-enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"` under default GC,
`-gc none` and `-prealloc -gc none` for the candidate, default GC
and `-gc none` after restoration. Nine tests passed under both switch
settings for each build. The switch no longer acts after restoration.
All builds, test binaries and guards exited zero. Guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
exited 1 at 99/100 with the known missing uses-this-from-environment
marker in classes.js.

## Task-end LibJS collections on large heaps, 2026-12-15

Commit `fb8134150` scales the task interval only above 64 MiB live,
up to the existing 128 MiB automatic allocation threshold. Idle
and retirement collection remain unchanged. The [heap policy](PREALLOC_MEMORY.md)
applies to all users of the collected heap. The benefit measured
here comes with higher peak memory.

### Exploration and verification

Parallel production `33a67190da6aa20e` spent 951,776,476 main-thread
instructions on seven collections in the initial profile. A pilot on
that build with `VOX_JS_HEAP_TASK_BYTES=134217728` fixed the task
threshold even on small heaps. The first diagnostic omitted the
instruction switch and recorded no stages (4870/4835 ms). Three
unprofiled pairs took 5360/5120, 4896/5137 and 4534/4412 ms with
peak root footprints of 1016/958, 989/958 and 1018/959 MiB. All
exits were zero. These trials motivated testing adaptive spacing.

Staged production V 0.5.3 (compiler SHA prefix `f8df3588ced175d8`,
installed V revision `837e39b`) compiled the trigger, scopes and roots
tests in `platform/js_heap_*_test.v` with `-memory-limit 10G
-enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib" -prealloc -gc none
-d vox_js_heap`. All 22 tests passed with scaling enabled and disabled.
The scopes binary also passed separately with
`VOX_JS_HEAP_POISON_RETIRED=1` and `VOX_JS_HEAP_STRESS_BYTES=4194304`.
All compiler, test and guard exits were zero.

The leased 33-unit parallel production executable `503d1febf34e1dc8`
had dirty verified head `fb8134150` and build inputs `e409a5a780944d34`.
Browser, library, driver, resource and reference hashes were checked
throughout. Separate probes confirmed LibJS generations 1157 and 1139,
native cache enabled, zero hits and no JavaScriptCore context. Three
instrumented pairs with `VOX_JS_HEAP_TRACE_TRIGGERS=1` showed six
collections versus seven each time. Main-thread collection instructions
were 671070528, 727107773 and 678922316 versus 802459733, 744717740
and 757477555. The task threshold progressed from 64 to 123–124 to
128 MiB while the allocation threshold stayed at 128 MiB.

### Same-binary launch through PNG

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_JS_HEAP_SCALE_LARGE_TASKS=0`
alternated first engine setting with fresh private profiles and HTTP
caches, OS caches retained, hydrated rows and Sponsor readiness.
All 14 captures were pixel-identical with 159–162 replayed requests.
All browser, driver and guard exits were zero.

| Task interval | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 5290, 5299, 4934, 4675, 5020, 4558, 4538 | 31583452371, 31491023449, 31266884865, 31801406905, 31779130924, 31533977871, 29638165054 |
| Control | 5199, 5329, 4979, 4855, 4878, 4700, 5108 | 31822787555, 32105982540, 31572573990, 32529735058, 31802284750, 31523549349, 32822738234 |

Elapsed time fell in five pairs and observed instructions in six.
Median elapsed time fell from 4979 to 4934 ms and observed instructions
from 31,822,787,555 to 31,533,977,871. Median process CPU increased
from 5070 to 5112 ms and peak root footprint from 987 to 1020 MiB.
Load varied from 57.6 to 85.8 on 18 CPUs. The timing change is small
relative to that variation. The consistent reduction in collections
supports retaining the bounded change.

### Comparison with Brave

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
used alternating fresh launches on scripted original-origin replay
`d420582bd13144bc`, 1024×768, 1× and one second settle. Vox includes
audit and teardown. Brave `a60f555df42e93cd` ends at CDP PNG delivery
before audit and teardown. Both include startup. Sampled process trees
are lower bounds that can miss short-lived helpers and exclude GPU
and external services. Load ranged from 82.0 to 91.2.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5150, 5009, 5114, 5043, 5117, 4949, 4757 | 29287160126, 29926385889, 30356409922, 30627834116, 29953254222, 29488576809, 29505246389 | 2, 0, 0, 0, 1, 1, 0 |
| Brave | 3414, 2951, 3049, 3070, 3274, 2942, 2975 | 21769184377, 21536490199, 20909358345, 21459686672, 23424941365, 20941591995, 20768219975 | 2, 0, 1, 0, 0, 1, 2 |

Median elapsed times were 5043 and 3049 ms. Highest Vox divided by
lowest Brave was 1.751 for elapsed time and 1.475 for observed
instructions. All 14 content audits passed. Every Vox PNG differed
from its reference by 62,776 pixels and every Brave PNG by 76,857.
Vox exited zero throughout. Brave exited 2 after a teardown watchdog
expiry on the first run and zero thereafter. Driver and guard exited
1. No acceptance credit.

Live GitHub ran LibJS generation 1030 with 80 modules, zero native hits,
no JSC context and no reported errors. The audit saw 35 rows, 61 commit
links, latest commit and README. Browser and guard exited zero.
Screenshot smoke and guard exited 1 with 8/11 passing. Inline-node,
ordered-list and text-decorations differed by 6106, 2345 and 9976
pixels. Local evidence is in
`docs/performance/github-libjs-20261215-1544.json`.

## Reusing live namespace binding positions, 2026-12-15

In `a444bb956` each named namespace getter reuses the existing import
binding lookup. On every read it checks the slot against the current
target environment and name, then checks initialization and reads the
live value. Namespace re-exports keep their existing resolution path.
A new regression replaces the environment, moves the binding and
checks errors and subsequent writes through the original namespace.

An earlier layout diagnostic on `b135d4b74c21ac8f` tried
`VOX_RETAIN_LARGE_RELAYOUT_ROOTS=1`. The two offsetWidth probes
needed one and two layout passes versus two each for controls.
Incremental verification reported no mismatches. All exits were zero.
The result did not justify changing layout policy.

### Correctness and path verification

V 0.5.3 `837e39b` compiled `libjs/module_graph_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"` in default GC,
`-gc none` and `-prealloc -gc none`. All 27 tests passed with
`VOX_LIBJS_NAMESPACE_BINDING_HINTS` set to 0 and 1. They also passed
with `VOX_LIBJS_DIRECT_NAMESPACE_GETTERS=0` and tracing in all modes,
with 17 slot reuses each. All compiler, test and guard exits were zero.
Guarded `v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v
--all` exited 1 at 99/100 with the known classes.js constructor
uses-this-from-environment omission.

The leased 33-unit parallel production executable `fc9dc469712150f1`
used dirty verified head `678fa616c` and inputs `2a3b4ac1e6439ffb`.
Browser, library, driver, resource and reference hashes were checked.
Probes ran LibJS generations 1136 and 1131, native cache enabled,
zero hits and no JSC context. Three separate diagnostic pairs with
`VOX_LIBJS_TRACE_NAMESPACE_HINTS=1` recorded 18,172, 17,610 and
18,251 reuses, zero in controls.

A loopback module read four of 32 exports 49,152 times in total and
checked the sum. A separate trace logged 49,148 reuses versus zero.
Detailed stage profiling instrumented every lookup and inflated costs
above six billion instructions. Lighter cumulative measurements from
launch through document encoding with `VOX_PROFILE_INSTRUCTIONS=1`
recorded 596806388, 592527175 and 587110607 instructions versus
601834188, 607751489 and 600872296. The candidate ran first in
pairs one and three. All loopback runs executed LibJS generation 30
without JSC or native hits. All browser and guard exits were zero.

### Same-binary GitHub comparison

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_NAMESPACE_BINDING_HINTS=0`
alternated fresh launches to PNG with hydrated row and Sponsor readiness,
1024×768, private profiles and HTTP caches, OS caches retained.
All 14 PNGs matched the diagnostic baseline. Replays served 159–162
requests. All browser, driver and guard exits were zero.

| Namespace binding | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 3555, 3755, 4353, 4330, 4104, 5487, 4895 | 29558252145, 30529975276, 32077924936, 31459036836, 31305896525, 31440096323, 31375385171 |
| Control | 5583, 4772, 4484, 4527, 4012, 4654, 5290 | 31280849555, 31623754363, 32223895657, 31530653687, 31996144302, 31705191765, 31453350076 |

Observed instructions fell in seven pairs and elapsed time in five.
Median observed instructions fell from 31,623,754,363 to 31,375,385,171.
Median elapsed time fell from 4654 to 4330 ms, process CPU from 5207
to 5050 ms and peak root footprint from 1022 to 1017 MiB. Load varied
from 34.7 to 48.5 on 18 CPUs. The first two candidates served fewer
requests than their controls, and timing varied substantially. The
isolated savings do not explain the full elapsed difference.

### Brave comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
ran alternating fresh launches on scripted original-origin replay
`d420582bd13144bc`, 1024×768, 1× and one second settle. Vox includes
audit and teardown. Brave `a60f555df42e93cd` ends at CDP PNG delivery
before audit and teardown. Both include startup. Process-tree samples
are lower bounds that can miss short-lived helpers and exclude GPU and
external services. Load ranged from 45.1 to 56.2.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 6022, 5170, 4933, 4699, 5553, 5437, 5756 | 30082745415, 29877398627, 28867085016, 29872161070, 31017532931, 29978123850, 29963300843 | 1, 0, 1, 1, 0, 0, 1 |
| Brave | 3345, 3052, 2955, 3013, 3038, 3300, 3282 | 21602921898, 21035758672, 21048151456, 21848771633, 21170009752, 21363281306, 22062350412 | 3, 1, 2, 3, 1, 2, 3 |

Medians were 5437 and 3052 ms. Highest observed Vox divided by lowest
observed Brave instructions was 1.475. All 14 content audits passed
and browsers exited zero. Vox differed from its reference by 62,776
pixels each time. Brave differed by 76,857 pixels six times and
76,859 on the last launch. Driver and guard exited 1. No acceptance
credit.

Live GitHub ran LibJS generation 1108 with 80 modules, zero native
hits, no JSC context and no reported errors. The audit saw 35 rows,
59 commit links, latest commit and README. Browser and guard exited
zero. Screenshot smoke and guard exited 1 with 8/11 passing. Inline-node,
ordered-list and text-decorations differed by 6106, 2345 and 9976 pixels.
Local receipts are in `docs/performance/github-libjs-20261215-1603.json`.

## Transparent backdrop snapshots, 2026-12-15

Two separate macOS samples of `fc9dc469712150f1` showed main-thread
copies from native_begin_backdrop_filter_layer into CFData. Commit
`f53db9b06` uses zero-filled storage for large snapshots containing
empty 16 KiB blocks. It copies the remaining spans, including row
padding and the final partial block. Dense inputs keep CFDataCreate.
The guarded native CSS filter source test passed, including ownership
after overwrite, fully empty, mixed and dense snapshots. All 20 optimized
and ASan/UBSan runs in `tools/test_native_document_canvas.py` passed.
Both drivers and 3 GiB guards exited zero.

The original launch cost analyzer hit RecursionError (exit 1).
Commit `8ff60969e` uses iterative aggregation. Guarded
`PYTHONPATH=tools /usr/bin/python3 -m unittest hacker_news_launch_pilot_test`
passed 12 cases including a 2,000-frame stack. Eight tables from
the original samples matched the temporary high recursion limit
analysis byte for byte. Samplers, fixed analyzer and guards exited zero.

### Isolated operation and page timings

Leased 33-unit parallel production `98f5462a3bb10d60` used dirty
verified head `8ff60969e` and inputs `ec0c873fc2095074`. Browser,
library, driver, resource and reference hashes were checked. Separate
probes executed LibJS generations 1109 and 1170 with native caching
enabled, zero hits and no JSC context. In three 2× diagnostic pairs
`VOX_BACKDROP_COPY_DIAGNOSTICS=1` showed six snapshots of 14,417,920
bytes each, all zero, skipping 82.5 MiB of copies per candidate.

The isolated native fixture used the same snapshot implementation,
one process per arm, alternating first arm and checking all bytes
after each of six snapshots per launch. Seven pairs on transparent
buffers took 5.11 vs 11.26 ms median for snapshot creation. All seven
favored skipping zero blocks. Dense buffers took 10.96 vs 11.15 ms
with four slower candidate trials. All exits and guard were zero.
These measurements support retaining the copy reduction.

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_BACKDROP_DENSE_COPY=1`
alternated fresh launches through hydrated PNG with private profiles
and HTTP caches, OS caches retained. All 14 PNGs matched the baseline.
Browsers, driver and guard exited zero. Request counts ranged from
159 to 162, load from 123.7 to 158.3 on 18 CPUs.

| Backdrop copy | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 4425, 4541, 4466, 4748, 4577, 4317, 5231 | 30948115159, 31495580478, 32114850693, 31246297755, 31331401695, 31289720105, 31641111272 |
| Control | 4404, 4583, 4380, 4998, 4337, 4395, 4442 | 31890382279, 31438956257, 30854830956, 33214929796, 31352356719, 31872400564, 32004124230 |

The candidate lost four pairs on time and two on observed instructions.
Median elapsed time increased from 4404 to 4541 ms while process CPU
fell from 5067 to 4996 ms, peak root footprint from 1030 to 1022 MiB
and observed instructions from 31,872,400,564 to 31,331,401,695.
The mixed results establish no page speedup.

### Incomplete browser comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
scheduled seven alternating pairs on scripted original-origin replay
`d420582bd13144bc`, 1024×768, 1×, one second settle. Both include
startup. Vox includes audit and exit. Brave `a60f555df42e93cd` ends
at CDP PNG delivery before audit and shutdown. Process-tree counts
are lower bounds that can miss helpers and exclude GPU and outside
services. Load was 150.1 and 154.0 in the completed pair.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5518 | 30413230597 | 1 |
| Brave | 3295 | 21824381199 | 3 |

Both text audits passed but PNGs differed from their own references
by 62,776 and 76,857 pixels. Vox exited zero, Brave exited 2 after
a teardown watchdog expiry. The second Brave launch timed out waiting
for the PNG. No endpoint, exit or counter receipt was available for
that launch. Driver exit 1, guard exit 125 for remaining children.
No retry or acceptance credit.

Commit `4ae71acb6` makes future CDP screenshot reads share the remaining
launch watchdog instead of timing out after 15 seconds per read. It
saves pre-capture errors and exit status without claiming an endpoint.
Guarded `PYTHONPATH=tools /usr/bin/python3 -m unittest
measure_browser_instructions_test github_hydrated_render_test` passed
54 tests, test and guard exits zero.

Live GitHub ran LibJS generation 1033 with 80 modules, no native cache
hits, JSC context or reported errors, 35 rows, 59 commit links, latest
commit and README. Browser and guard exited zero. Screenshot smoke
and guard exited 1 with 8/11 passing. Inline-node, ordered-list and
text-decorations differed by 6106, 2345 and 9976 pixels. Local receipts
are in `docs/performance/github-libjs-20261215-1624.json`.

## LibJS completion job publication, 2026-12-15

Commit `86cfb9335` publishes source references at parser depth 256
by exclusively creating an empty job. The worker reads the source
type from the checksummed cache header and validates the source and
depth against the key. Other depths and inline sources keep the
header format. Workers still read both formats.

Guarded `libjs/code_cache_test.v` with V 0.5.3 837e39b,
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"` passed under
default GC, `-gc none` and `-prealloc -gc none`, each with
`VOX_LIBJS_EMPTY_CACHE_JOBS` set to 0 and 1. Compiler, test and guard
exits were zero. Guarded `v -memory-limit 10G -enable-globals run
tools/libjs_ast_corpus.v --all` and guard exited 1, 99/100 passed.
The existing classes.js mismatch omits uses-this-from-environment.

A guarded Python filesystem diagnostic alternated seven pairs of
256 new jobs in private directories and verified every payload.
Exclusive create took 18.642, 19.838, 173.454, 95.827, 17.654, 55.649,
18.977 ms against 156.423, 162.917, 224.786, 200.061, 152.429, 155.327,
298.459 ms for existence check, temporary write and rename. Both
driver and guard exited zero. This isolates file operations and
excludes VM and worker costs.

### GitHub replay

The managed 33-unit parallel C production build used dirty verified
head `753e97beb`, input digest `9b8e8557f4eae376`, executable
`8c0a094a4ff676a8`. The guarded candidate and control diagnostics
recorded LibJS generations 1134 and 1130, cold persistent native
cache with zero hits, and no JavaScriptCore context. They published
16 empty and 33 header jobs respectively. Three more traced pairs
published 16/16, 16/16 and 4/3 module jobs. Work varied across
launches. The candidate probe recorded 5.78 billion instructions
in JavaScript execution and bindings and 3.07 billion in flow layout.
These stage counts are diagnostic and can overlap.

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_EMPTY_CACHE_JOBS=0`
alternated fresh browser launches through hydrated PNG with private
profiles and caches. OS caches were retained. All 14 unprofiled PNGs
matched the control, with 161–162 requests. Browser, driver, probe
and guard exits were zero. Load ranged from 137.2 to 144.4 on 18 CPUs.

| Cache job | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Empty | 4886, 5025, 5577, 5620, 5909, 4546, 5613 | 31399974635, 31692866880, 31192235914, 31370982103, 31611844787, 31564153459, 31041694493 |
| Control | 5141, 5232, 5483, 5758, 5852, 5019, 5204 | 31335747200, 31229224764, 31201624664, 31356364675, 31632247617, 31324636478, 31223753623 |

Empty jobs won four elapsed pairs and two instruction pairs. Median
elapsed time rose from 5232 to 5577 ms and observed instructions
from 31,324,636,478 to 31,399,974,635. Median process CPU fell from
5173 to 5121 ms. The file operation savings support retaining the
change, but this cohort shows no reliable page speedup.

### Browser comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7`
alternated fresh launches against Brave `a60f555df42e93cd` on scripted
original-origin replay `d420582bd13144bc`, 1024×768 at 1× with one
second settle. Both include startup, window setup and PNG encoding.
Vox includes audit and exit. Brave ends at CDP PNG delivery before
audit and shutdown. Process-tree counters are observed lower bounds
that can miss helpers and exclude GPU and outside services. Host load
ranged from 87.0 to 134.0.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5541, 5041, 4754, 6698, 5858, 6181, 6050 | 29869455508, 29871782182, 29042481834, 30219224204, 30152144572, 30188942492, 30172437084 | 0, 1, 1, 1, 0, 1, 0 |
| Brave | 3295, 2998, 2876, 23893, 3323, 3067, 3215 | 21780484944, 21109859273, 21269083518, 22119992028, 20289235083, 21230103421, 21237505669 | 2, 4, 2, 2, 2, 3, 2 |

Median elapsed times were 5858 and 3215 ms, with 30,152,144,572
and 21,237,505,669 observed instructions for Vox and Brave. The
observed maximum Vox / minimum Brave ratio was 1.489. All content
checks passed. Each Vox capture differed from its reference by
62,776 pixels and each Brave capture by 76,857. Vox exited zero
throughout. Brave exited 2 on pairs 3 and 7 and zero otherwise.
Driver and guard exited 1. No acceptance credit.

Live GitHub executed LibJS generation 1040 with 80 modules, zero
native cache hits, no JSC context and no reported errors. It showed
35 rows, 59 commit links, latest commit and README. Browser and guard
exited zero. Screenshot smoke and guard exited 1 with 8/11 passing.
Inline-node, ordered-list and text-decorations differed by 6106,
2345 and 9976 pixels. Local commands, pins, counters and receipts
are in `docs/performance/github-libjs-20261215-1701.json`.

## LibJS array predicate callbacks, 2026-12-15

Commit `0f0034fe6` shares the iteration loop for find, some and every.
Each invocation can lend a three-value stack buffer to callbacks
that copy their arguments. The loop resolves that target after
observable reads. Some and every use one lookup for ordinary own
data properties and preserve HasProperty and Get for other cases.
Find still visits holes. The control disables both optimizations in
the shared loop, so it cannot isolate the cost of merging the loops.

V 0.5.3 `837e39b` compiled `libjs/array_predicate_queries_test.v`
and `libjs/array_every_test.v` with `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
Both ran with `VOX_LIBJS_FAST_PREDICATES` set to 0 and 1 under default
GC, `-gc none` and `-prealloc -gc none`. Compiler, test and memory guard
exits were zero. Cases include escaped arguments, reentry, proxy
trap order, live mutations, sparse arrays and a compiler-disabled
native cache revisit in a second VM. Guarded `v -memory-limit 10G
-enable-globals run tools/libjs_ast_corpus.v --all` and guard exited
1 with 99/100 passing. The existing classes.js mismatch omits
uses-this-from-environment.

### Production diagnostics

The managed 33-unit parallel C production build used dirty verified
head `0f0034fe6`, input digest `b249a0004102b758`, executable
`871a5c0dba36ee19`. Candidate and control probes executed LibJS
generations 1147 and 1162 with cold persistent native caches, zero
hits and no JavaScriptCore context. Three separate traced pairs
logged these stack argument counts with zero control hits.

| Method | Candidate callbacks | Candidate instructions per call | Control instructions per call |
| --- | --- | --- | --- |
| find | 265, 313, 225 | 269582 | 267560 |
| some | 7273, 6790, 7459 | 16593 | 18805 |
| every | 1546, 1429, 1585 | 9501 | 10675 |

Instruction columns are medians of sampled inclusive means from
seven additional alternating pairs with
`VOX_LIBJS_NATIVE_FUNCTION_PROFILE=1 VOX_PROFILE_INSTRUCTIONS=1`.
They include callback work, sampling the first and every sixteenth
call thereafter. Some and every fell about 12% and 11%. Find rose
0.8% with just 10–11 samples per launch. Call counts and callback
work varied, so these are diagnostic estimates.

### Unprofiled replay

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_FAST_PREDICATES=0`
alternated fresh launches through hydrated PNG with private profiles
and HTTP caches, retaining OS caches. All 14 PNGs matched the control
and made 161–162 requests. Browser, driver, diagnostic and guard exits
were zero. Host load ranged from 249.5 to 271.6 on 18 CPUs.

| Array predicates | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 5180, 4648, 5473, 4713, 5781, 4590, 5720 | 31285421246, 31494711002, 31515978291, 31308396802, 32414734124, 32113166961, 32865095691 |
| Control | 5109, 5205, 4753, 5303, 5824, 4662, 4997 | 31372663183, 32714960164, 31324830976, 31596274144, 32478175116, 31529112979, 31131668331 |

The candidate won four elapsed pairs and four observed instruction
pairs. Median elapsed time rose from 5109 to 5180 ms. Median process
CPU fell from 5030 to 4980 ms and observed instructions fell from
31,529,112,979 to 31,515,978,291. The results under high contention
do not establish a page speedup.

### Incomplete browser comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs
--repeat 7 --timeout 180` scheduled seven alternating fresh pairs
against Brave `a60f555df42e93cd` on scripted original-origin replay
`d420582bd13144bc`, 1024×768, 1× with one second settle. Both include
startup, window setup and PNG encoding. Vox includes audit and exit.
Brave ends at CDP PNG receipt before audit and shutdown. Process-tree
counts are lower bounds that can miss helpers and exclude GPU and
outside services.

The first Vox launch at load 244.4 passed the content audit and took
6248 ms with 30,682,004,780 observed instructions and one missing
final sample. Brave reached PNG at 6777 ms with 22,649,102,435
instructions and three missing final samples. The subsequent CDP
audit timed out, leaving no verified Brave content or load sample.
Both browsers exited zero. The driver and guard exited 1. Vox and
Brave differed from their own references by 62,776 and 76,859 pixels.
No retry, completed pair or acceptance credit.

Commit `741f56e41` applies the remaining launch deadline to subsequent
CDP audit reads, preserving the frozen capture boundary. Guarded
`PYTHONPATH=tools /usr/bin/python3 -m unittest
measure_browser_instructions_test github_hydrated_render_test`
passed 54 tests with test and guard exits zero. The changed driver
has not yet run a browser cohort.

Live GitHub ran LibJS generation 1153 with 80 modules, zero native
cache hits, no JSC context and no reported errors. It showed 35 rows,
59 commit links, latest commit and README. Browser and guard exited
zero. Screenshot smoke and guard exited 1 with 8/11 passing. Inline-node,
ordered-list and text-decorations differed by 6106, 2345 and 9976 pixels.
Local commands, pins, counters, failure and guard receipts are in
`docs/performance/github-libjs-20261215-1722.json`.

## Direct intrinsic width of one shaped text item, 2026-12-15

Commit `7241d3c20` keeps text shaping and uses the resulting advance
plus inline edges for a single unbroken text item in a disposable
horizontal measurement. The width uses the same ordered saturating
additions and zero floor as line layout. A nonzero or relative indent,
first-line styling, trailing whitespace and possible min-content
splits retain the existing line builder. Published layout still builds
lines. The regression compares the shortcut with full layout, checks
fallbacks and verifies subsequent line publication.

Guarded V 0.5.3 `837e39b` compiled `layout/intrinsic_width_only_test.v`
with `-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n
-nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`.
An initial invocation targeted a nonexistent libjs path and exited 1
before compilation.
The corrected suite ran under default GC, `-gc none` and
`-prealloc -gc none`, each with `VOX_DIRECT_SINGLE_TEXT_WIDTH` set to
0 and 1. Compiler, test and memory guard exits were zero.

### GitHub replay

Managed 33-unit parallel C production used dirty verified head
`7241d3c20`, input digest `aeab198fa90a3bd0`, executable
`c5b085da30fa70bb`. Candidate and control probes recorded LibJS
generations 1143 and 1119 with cold persistent native caches, zero
hits and no JavaScriptCore context. The candidate skipped 130
min-content and 152 max-content line constructions. Flow layout
recorded 3053 vs 3269 million instructions over 22 vs 23 passes.
The pass counts differ, so this cannot isolate savings. Three
additional traced pairs saw 282, 208 and 282 direct measurements
in the candidate and zero in the control.

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_DIRECT_SINGLE_TEXT_WIDTH=0`
alternated fresh launches through hydrated PNG with private profiles
and HTTP caches, retaining OS caches. All 14 unprofiled captures
matched the control PNG. Request counts were 161–162. Browser,
diagnostic, driver and guard exits were zero. Host load ranged from
188.4 to 208.8 on 18 CPUs, with a preallocation test build in progress.

| Single text width | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 4687, 5045, 4811, 5366, 4847, 4970, 4524 | 31310479075, 33098164649, 31576419171, 33102116326, 31852334884, 31792444054, 31931004805 |
| Control | 4858, 5201, 5170, 5216, 4407, 4517, 4396 | 32620455590, 32016636536, 32305110579, 32731438499, 32632955470, 31632370488, 33391596278 |

The candidate won three elapsed pairs and four observed instruction
pairs. Median elapsed time went from 4858 to 4847 ms, median process
CPU from 5168 to 5076 ms and median observed instructions from
32,620,455,590 to 31,852,334,884. Under this contention and variation
the page speedup remains inconclusive.

### Brave comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs
--repeat 7 --timeout 180` with the audit deadline change in
`741f56e41` completed seven alternating pairs against Brave
`a60f555df42e93cd` on scripted original-origin replay
`d420582bd13144bc`, 1024×768, 1× with one second settle. Both include
startup, window setup and PNG encoding. Vox includes audit and exit.
Brave ends at CDP PNG receipt before audit and shutdown. Process-tree
counts are lower bounds that can miss helpers and exclude GPU and
outside services. Host load ranged from 183.8 to 208.7.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5141, 5742, 5853, 5503, 6386, 6123, 6624 | 29915321678, 29987184229, 32150278776, 30474476942, 30148650802, 31114263510, 30956633845 | 1, 0, 0, 1, 1, 1, 1 |
| Brave | 2913, 3100, 14003, 3097, 3043, 4947, 3623 | 18909638739, 19155836357, 20270847253, 19944983572, 19189083292, 20186179648, 21834169022 | 1, 2, 2, 1, 1, 2, 2 |

Median launch to PNG was 5853 ms for Vox and 3100 ms for Brave.
Observed medians were 30,474,476,942 and 19,944,983,572 instructions,
with maximum Vox / minimum Brave of 1.700. All content checks passed.
Vox differed from its reference by 62,776 pixels throughout. Brave
differed by 76,859 on pair 3 and 76,857 otherwise. Vox always exited
zero. Brave exited zero on pair 6 and 2 on the other six launches.
Driver and guard exited 1. No acceptance credit.

Live GitHub executed LibJS generation 1091 with 80 modules, zero
native cache hits, no JSC context and no reported errors. It showed
35 rows, 59 commit links, latest commit and README. Browser and guard
exited zero. Screenshot smoke and guard exited 1 with 8/11 passing.
Inline-node, ordered-list and text-decorations differed by 6106,
2345 and 9976 pixels. Local commands, pins, counters and receipts
are in `docs/performance/github-libjs-20261215-1809.json`.

## Sticky single-unit RegExp execution, 2026-12-15

An initial diagnostic on parallel production `c5b085da30fa70bb`
recorded 17,506 sticky whitespace checks among 72,842 match attempts.
Only 896 succeeded. Commit `e153cbcad` uses the compiler's single-scan
hint to check a case-sensitive literal or character class at the
requested index. It skips the RegExp VM's register and backtrack setup
and copies only the available output slots on success. Quantifiers,
captures and Unicode mode stay on the VM. JavaScript lastIndex
handling and execution budget checks are unchanged.

Guarded V 0.5.3 `837e39b` compiled `libjs/regex_engine_corpus_test.v`
and `libjs/regexp_execution_test.v` with `-memory-limit 10G
-enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`. Both ran with
`VOX_LIBJS_DIRECT_STICKY_UNIT` set to 0 and 1 under default GC and
`-gc none`. Compiler, test and guard exits were zero. Coverage includes
26,544 pinned Rust cases, short output buffers, failed sticky reads,
Unicode boundaries, lastIndex and match indices. Guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and guard exited 1. The corpus passed 99/100 with the existing
classes.js omission of uses-this-from-environment.

### Production diagnostics

The managed 33-unit parallel C production build used dirty verified
head `e153cbcad`, input digest `22e30359844aab3e`, executable
`12deca928ef022b1`. Separate probes with `VOX_LIBJS_TRACE_STICKY_UNIT=1`
logged 17,506 direct executions and zero in the control. LibJS reached
generations 1266 and 1234 with cold persistent native caches, zero
hits and no JavaScriptCore context.

Three additional alternating pairs used
`VOX_LIBJS_REGEXP_DIAGNOSTIC_TRACE=1 VOX_PROFILE_INSTRUCTIONS=1`.
Each recorded 17,506 sticky whitespace attempts and 896 successes.
The table counts calling-thread instructions within those attempts.
Other patterns varied across runs.

| Matcher | Traced instructions | Instructions per attempt |
| --- | --- | --- |
| Direct | 45631391, 45633545, 45713735 | 2606.6, 2606.7, 2611.3 |
| VM | 53887145, 53950045, 53936838 | 3078.2, 3081.8, 3081.0 |

The median difference is 8.30 million instructions per launch, about
15% of the traced sticky whitespace work. This is a small fraction
of the overall launch cost.

### Unprofiled replay

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_DIRECT_STICKY_UNIT=0`
alternated fresh launches through hydrated PNG with empty private
profiles and HTTP caches, retaining OS caches. All 14 unprofiled PNGs
matched the control. Browser, diagnostic, driver and guard exits
were zero. Request counts ranged from 161 to 162. Host load was
221.1–248.1 on 18 CPUs.

| Sticky unit | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 6925, 7609, 8132, 8267, 8076, 7413, 7110 | 31277101629, 31628530460, 32111408226, 32450841186, 31484596018, 31184425005, 32173426191 |
| Control | 6934, 7914, 7523, 7312, 8608, 7574, 8935 | 31491723608, 31878026162, 31443715957, 32023763381, 31536811891, 31883298587, 32561191856 |

Direct matching won five elapsed and five instruction pairs. Median
elapsed time increased from 7574 to 7609 ms. Median process CPU fell
from 6360 to 6339 ms and observed instructions from 31,878,026,162
to 31,628,530,460. The difference in observed instructions far
exceeds the isolated saving. The variation and contention leave
the full-page performance effect uncertain.

### Brave comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs
--repeat 7 --timeout 180` captured seven alternating fresh pairs
against Brave `a60f555df42e93cd` on scripted original-origin replay
`d420582bd13144bc`, 1024×768, 1× with one second settle. Both include
startup, window setup and PNG encoding. Vox includes audit and exit.
Brave ends at CDP PNG receipt before audit and shutdown. Process-tree
counts are lower bounds that can miss helpers and exclude GPU and
outside services. Host load ranged from 233.4 to 253.6.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 7853, 9266, 8288, 7493, 8631, 8354, 8880 | 30836152941, 31925727972, 30885730170, 30313557918, 31412009742, 30687485798, 31264669814 | 1, 0, 1, 0, 1, 0, 0 |
| Brave | 3507, 3496, 3622, 3636, 3628, 3766, 3551 | 21632674353, 21536951684, 21595987469, 21158916853, 21380767510, 20944923108, 21385618515 | 1, 2, 3, 1, 1, 2, 3 |

Median launch to PNG took 8354 ms for Vox and 3622 ms for Brave.
Observed medians were 30,885,730,170 and 21,385,618,515 instructions
with maximum Vox / minimum Brave of 1.524. All content audits passed.
Vox differed from its reference by 62,776 pixels throughout. Brave
differed by 76,857 on pairs 1–6 and 76,859 on pair 7. Vox exited
zero throughout. Brave's teardown watchdog fired on all seven
launches with exit 2. Driver and guard exited 1. No acceptance credit.

Live GitHub ran LibJS generation 1213 with 80 modules, zero native
cache hits, no JSC context and no reported errors. It showed 35 rows,
59 commit links, latest commit and README. Browser and guard exited
zero. Screenshot smoke and guard exited 1 with 8/11 passing. Inline-node,
ordered-list and text-decorations differed by 6106, 2345 and 9976 pixels.
Local commands, pins, counters and receipts are in
`docs/performance/github-libjs-20261215-1853.json`.

## Optional literal suffixes in LibJS RegExp, 2026-12-15

Initial parallel production `12deca928ef022b1` ran LibJS generation
1267 with no JSC context or native cache hits. A diagnostic counted
3,592 matches of `\/*\*?$` using 55,151,505 calling-thread instructions.
Commit `44ec21fc2` extends the suffix start hint to a single sequence
of optional literal runs ending at the input boundary. Matching the
runs backward respects each maximum and the requested start. The VM
still verifies the candidate and writes the captures. Alternation,
mandatory terms, Unicode, sticky, case-insensitive and multiline
patterns keep their previous paths.

Guarded V 0.5.3 `837e39b` compiled `libjs/regex_suffix_start_test.v`
and `libjs/regex_engine_corpus_test.v` with `-memory-limit 10G
-enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`. Both ran under
default GC and `-gc none` with `VOX_LIBJS_OPTIONAL_SUFFIX` set to 0
and 1. All compiler, test and guard exits were zero. Coverage includes
26,544 pinned Rust cases and differential checks at every offset in
the new fixtures. Guarded `v -memory-limit 10G -enable-globals run
tools/libjs_ast_corpus.v --all` and guard exited 1. The existing
classes.js omission of uses-this-from-environment left 99/100 passing.

### Production diagnostics

The managed 33-unit parallel C production build used dirty verified
head `44ec21fc2`, input digest `9b8da2bd11126bac`, executable
`f55fc9986e51bec1`. Separate probes with
`VOX_LIBJS_TRACE_OPTIONAL_SUFFIX=1` recorded 3,468 uses skipping
26,185 positions and zero control uses. LibJS reached generations
1134 and 1142 with cold persistent native caches, zero hits and no
JavaScriptCore context.

Three alternating pairs with `VOX_LIBJS_REGEXP_DIAGNOSTIC_TRACE=1
VOX_PROFILE_INSTRUCTIONS=1` recorded the following calling-thread
costs for `\/*\*?$`. Every attempt at this pattern matched.

| Suffix search | Matches | Instructions | Instructions per match |
| --- | --- | --- | --- |
| Reverse hint | 3407, 3377, 3377 | 15282444, 15096998, 14998920 | 4485.6, 4470.5, 4441.5 |
| Control | 3624, 3468, 3406 | 55604997, 53112150, 52316419 | 15343.5, 15314.9, 15360.1 |

Median instructions per match fell about 71%. Calls varied across
launches. This estimate applies only to this pattern in the trace.

### Unprofiled replay

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_OPTIONAL_SUFFIX=0`
alternated fresh launches through hydrated PNG with private profiles
and HTTP caches, retaining OS caches. All 14 unprofiled PNGs matched
the control. Request counts ranged from 159 to 162. Browser,
diagnostic, driver and guard exits were zero. Host load ranged from
147.7 to 178.8 on 18 CPUs.

| Optional suffix | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 5935, 5244, 4912, 8156, 4940, 5739, 6068 | 31867842358, 31461993249, 30793683597, 31816433333, 30971613868, 31667998132, 31109892794 |
| Control | 5622, 5536, 5770, 5915, 5878, 5873, 6120 | 30744538584, 31239326271, 31348953378, 31544606146, 31444891196, 31080056370, 31115252702 |

The candidate won five elapsed pairs and three instruction pairs.
Median elapsed time fell from 5873 to 5739 ms and median process
CPU from 5228 to 5124 ms. Observed median instructions increased
from 31,239,326,271 to 31,461,993,249 and peak root footprint from
974 to 996 MiB. Pair 4 took 8156 vs 5915 ms. The variable timings
and mixed results leave the overall page speedup uncertain.

### Brave comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs
--repeat 7 --timeout 180` captured seven alternating fresh pairs
against Brave `a60f555df42e93cd` on scripted original-origin replay
`d420582bd13144bc`, 1024×768, 1× with one second settle. Both include
startup, window setup and PNG encoding. Vox includes audit and exit.
Brave ends at CDP PNG receipt before audit and shutdown. Process-tree
counts are lower bounds that can miss helpers and exclude GPU and
outside services. Host load ranged from 140.0 to 173.2.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 6073, 5803, 5949, 5917, 5755, 5239, 5060 | 31510677683, 31872643149, 30218222664, 31648399690, 29863356008, 29666455829, 29788398799 | 0, 1, 1, 0, 0, 1, 1 |
| Brave | 3043, 2985, 3031, 2941, 3004, 2892, 2963 | 20887929955, 20942811059, 21168631740, 20719047709, 21043712485, 20976826282, 20940957146 | 2, 2, 0, 1, 1, 1, 1 |

Median launch to PNG took 5803 ms for Vox and 2985 ms for Brave.
Observed medians were 30,218,222,664 and 20,942,811,059 instructions
with maximum Vox / minimum Brave of 1.538. All content audits passed.
Vox differed from its reference by 62,776 pixels and Brave by 76,857
throughout. Vox exited zero throughout. Brave's teardown watchdog
fired on pairs 1–5 with exit 2. Pairs 6 and 7 exited zero. Driver
and guard exited 1. No acceptance credit.

Live GitHub ran LibJS generation 1100 with 80 modules, zero native
cache hits, no JSC context and no reported errors. It showed 35 rows,
59 commit links, latest commit and README. Browser and guard exited
zero. Screenshot smoke and guard exited 1 with 8/11 passing. Inline-node,
ordered-list and text-decorations differed by 6106, 2345 and 9976 pixels.
Local commands, pins, counters and receipts are in
`docs/performance/github-libjs-20261215-1931.json`.

## 2026-12-15 — LibJS dispatch counters on GitHub

`d24ded934` reuses the compact frame's activity pointer at 19 dispatch
sites. VM diagnostics cannot change during execution. The same-binary
control `VOX_LIBJS_CACHE_DISPATCH_ACTIVITY=0` repeats the tier lookup.
Production used V 0.5.3 `837e39b`, 33 parallel production C units,
dirty input head `d24ded934`, build inputs `017ecdb25f43edf2` and
executable `54e435f295c01de8`. Executable, library, resource, tool and
reference pins held under the bundle lease.

Guarded builds of `libjs/{interpreter,inline_pure_ops}_test.v` with
`v -memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"` and both default GC
and `-gc none` exited zero. All eight guarded runs exited zero across
both settings. `v -memory-limit 10G -enable-globals run
tools/libjs_ast_corpus.v --all` and guard exited 1 with 99/100 passing.
The existing classes.js mismatch omits uses-this-from-environment.

Separate diagnostics recorded 800,353 tagged and 450,264 direct strict
comparisons across 396,993 compact frames with caching. Candidate and
control executed LibJS generations 1133 and 1113 with cold persistent
native caches, zero hits and no JavaScriptCore context. Three instrumented
pairs measured 5672, 5678, 5912 versus 5665, 5650, 5923 million exclusive
thread instructions in javascript_execution_and_bindings. The candidate
probe also spent 3274 million instructions in 24 flow layouts.

### Unprofiled replay

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_CACHE_DISPATCH_ACTIVITY=0`
alternated fresh launches through hydrated PNG. All 14 images matched
the control. Requests ranged from 159 to 161. Browser, diagnostic,
driver and guard exits were zero. Load ranged from 154.0 to 166.2 on
18 CPUs. Both cohorts used private profiles and HTTP caches with OS
caches retained.

| Dispatch counters | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Cached | 4012, 4181, 4016, 4106, 3932, 3894, 4052 | 30847521449, 31193755001, 29038452469, 31180325837, 30993853956, 31177483130, 31354542190 |
| Control | 4189, 4168, 4212, 3958, 3807, 4033, 3874 | 30917375285, 31565750768, 31102651841, 30884608115, 30600367750, 31008146879, 30173982864 |

Caching won three elapsed and three instruction pairs. Median elapsed
time fell from 4033 to 4016 ms and process CPU from 4706 to 4644 ms.
Median instructions increased from 30,917,375,285 to 31,177,483,130
and peak root footprint from 1007 to 1034 MiB. No reliable page gain.

### Brave comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7
--timeout 180` alternated fresh launches against Brave `a60f555df42e93cd`
on scripted original-origin replay `d420582bd13144bc` at 1024×768, 1×,
with one second settle. Both endpoints include startup, window setup
and PNG encoding. Vox includes audit and exit. Brave ends at CDP PNG
receipt before audit and teardown. Process-tree samples are lower bounds
that can miss short-lived helpers and outside services. Host load ranged
from 129.4 to 160.8.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4444, 4497, 4648, 4715, 4515, 4767, 4711 | 29076376284, 28985129225, 29372629990, 29613517575, 28852381818, 29742058394, 28906245177 | 0, 0, 1, 0, 1, 1, 0 |
| Brave | 3004, 2957, 2884, 2844, 2995, 2963, 3077 | 21479184059, 21088243506, 20939641622, 20645364045, 21017216849, 21116077273, 21063528110 | 2, 2, 2, 1, 1, 1, 1 |

Median launch to PNG took 4648 ms for Vox and 2963 ms for Brave.
Observed medians were 29,076,376,284 and 21,063,528,110 instructions.
Maximum Vox / minimum Brave was 1.441. All content audits passed.
Every Vox capture differed from its reference by 62,776 pixels and
every Brave capture by 76,857. Vox exited zero throughout. Brave
exited 2 in pairs 1–6 and zero in pair 7. Driver and guard exited 1.
The comparison fails acceptance.

Live GitHub executed LibJS generation 1099 with 80 modules, zero
native cache hits, no JSC context and no reported errors. It showed
35 rows, 59 commit links, latest commit and README. Live check and
guard exited zero. Screenshot smoke and guard exited 1 with 8/11
passing. Inline-node, ordered-list and text-decorations differed by
6106, 2345 and 9976 pixels. Local evidence including commands and
receipts is in `docs/performance/github-libjs-20261215-1958.json`.

## 2026-12-15 — Definite border-box sizing

`ad70e6201` tried typed padding. `e5780e991` removed that experiment
and kept a single read of each padding edge for metric selection and
size adjustment. Both axes still resolve percentages against containing
width. The existing definite-size test initially panicked (exit 1)
on a calculated tag with no calculation. Resolution now checks the
payload before dereferencing it. A new test changes the percentage
basis while keeping height fixed.

Guarded V 0.5.3 `837e39b` builds used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`
for layout/definite_size_metrics_test.v and automatic_height_definiteness_test.v
with default GC and `-gc none`. Both experiment settings passed all eight
runs after the fix. All four simplified runs also passed. Build, test
and guard exits were zero.

### Rejected typed padding

Production used 33 parallel C units with dirty head `ad70e6201`, input
digest `0a0ec0b56c6523f5` and executable `63e1131b1548e691`. The trace
counted 1926 horizontal and 2442 vertical typed reads. LibJS reached
generations 1154 and 1143 with cold persistent caches, zero native hits
and no JSC context. Three instrumented pairs measured 3058, 2873, 3263
versus 2881, 3065, 3274 million exclusive flow layout instructions.
Pass counts varied from 21 to 24, including embedded SVG documents.

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_TYPED_DEFINITE_PADDING=0`
alternated fresh launches through hydrated PNG. All 14 matched the
control image. Browser, diagnostic, driver and guard exits were zero.
Load ranged from 112.9 to 141.3 on 18 CPUs.

| Typed padding | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Typed | 5378, 5430, 5393, 3969, 4681, 4248, 4070 | 32680285380, 31262296968, 32104959832, 29661073340, 31240100994, 31142332685, 31047152912 |
| Control | 5207, 5375, 5275, 4786, 4135, 4151, 4041 | 33119878751, 31462863783, 30924454953, 31221012264, 31079333607, 30961247300, 30598117724 |

Typed padding won one elapsed pair and three instruction pairs.
Median elapsed time fell from 4786 to 4681 ms, but median process CPU
rose from 4868 to 4957 ms and median instructions from 31,079,333,607
to 31,240,100,994. Both paths read each edge once. These trials cannot
isolate the benefit of removing the duplicate read.

### Brave comparisons

Both guarded `tools/github_hydrated_render.py --vox-js-engine libjs
--repeat 7 --timeout 180` cohorts alternated fresh launches with
private profiles and HTTP caches, retaining OS caches. Pinned Brave
`a60f555df42e93cd` and scripted replay `d420582bd13144bc` ran at
1024×768, 1× with one second settle. Both include startup, window
setup and PNG encoding. Vox includes audit and exit. Brave ends at
CDP PNG receipt before audit and shutdown. Process-tree counts are
observed lower bounds, missing some helpers and outside services.
Concurrent compilation and variable host load limit timing comparisons.

The rejected build took 4896 ms versus 3088 ms at median, with max
Vox / min Brave instructions of 1.597 and load 129.7–152.7. Brave
exited 2 on pairs 1–3 and 6 and zero otherwise.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4906, 4599, 4069, 4896, 4845, 5413, 5714 | 29782479808, 29043941808, 28646141957, 29946076575, 28977861962, 30281797547, 32212398525 | 0, 1, 1, 0, 0, 0, 0 |
| Brave | 3088, 8657, 2792, 8277, 18482, 2954, 2984 | 21732724246, 21606795726, 20176859139, 21727382304, 21987138664, 21111727120, 21387956999 | 2, 2, 2, 1, 0, 1, 1 |

The final 33-unit parallel production build used dirty head `e5780e991`,
input digest `94581e7cad1d4f06` and executable `ba58e113c1652df7`.
Load ranged from 97.8 to 183.4. Median launch to PNG took 5351 ms
versus 3026 ms. Median instructions were 29,847,807,839 versus
21,376,090,783 with a maximum Vox / minimum Brave ratio of 1.487.
Every Brave exit was 2. Pair 6 includes the 60,274 ms Brave outlier.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4995, 5611, 5632, 4780, 5351, 5454, 4904 | 29086744859, 30063372196, 30162960194, 29263645968, 29847807839, 30861513704, 29571450161 | 0, 0, 1, 0, 1, 0, 1 |
| Brave | 3308, 2908, 3026, 2995, 5470, 60274, 2904 | 21818409487, 20754421577, 21060056689, 21429971805, 21376090783, 21941748342, 21030438022 | 3, 2, 1, 1, 1, 2, 1 |

All content audits passed and Vox exited zero throughout. Vox missed
its reference by 62,776 pixels and Brave by 76,857 except 76,859 in
the rejected build's second pair. Both drivers and guards exited 1.
Neither cohort qualifies.

Live GitHub reached LibJS generations 1036 and 1028 respectively with
80 and 82 modules, no JSC context, no native cache hits and no reported
errors. Both displayed 35 rows, latest commit and README with 59 and
61 commit links. Live checks and guards exited zero. Both smoke runs
and guards exited 1 with 8/11 passing. Inline-node, ordered-list and
text-decorations differed by 6106, 2345 and 9976 pixels. Local commands,
pins and receipts are in `docs/performance/github-libjs-20261215-2025.json`.

## 2026-12-15 — More slots for small LibJS call frames

`e835cd2d6` spreads parked frames over 512 two-way sets. The 16 MiB
frame and environment budget now allows 1024 frames of up to 16 KiB.
Larger frames still use the general pool. The previous configuration
allowed 256 frames of up to 64 KiB. Both settings in the production
binary use the larger pointer tables, adding 12 KiB per stack compared
with the previous binary. The regression checks the budget and reuse
of an oversized frame through the general pool.

Guarded V 0.5.3 `837e39b` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"` on
`libjs/parked_frames_test.v` and `libjs/context_reuse_test.v` with
default GC and `-gc none`, plus `-prealloc -gc none` on parked frames.
All five builds and ten runs with `VOX_LIBJS_WIDE_FRAME_CACHE` set to
0 and 1 exited zero, including guards. The guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and guard exited 1 at 99/100. The existing classes.js difference
omits uses-this-from-environment.

Production used 33 parallel C units, dirty head `a49c8378c`, input
digest `0fe9a41fca3118d8` and executable `30f2032d12acfde6`.
Bundle, tool, reference and replay pins held under the lease.
Separate probes ran LibJS generations 1120 and 1136 with cold
persistent caches, zero native cache hits and no JavaScriptCore context.

| Slots | Parked hits | Pool searches | Pool hits | Slots offered | Direct body releases |
| --- | --- | --- | --- | --- | --- |
| 1024 | 411096 | 54118 | 39554 | 2682381 | 448282 |
| 256 | 404849 | 71865 | 56493 | 3822753 | 459448 |

Pool searches fell 24.7% while body releases fell 2.4%. An exact
fit ends a search early, so slots offered are an upper bound.
Three instrumented pairs measured 6090, 5582, 6395 versus 6352,
5735, 5822 million exclusive thread instructions in JavaScript
execution and bindings. Invocation counts varied from 219 to 255.

### Same-binary comparison

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_WIDE_FRAME_CACHE=0`
alternated fresh launches through hydrated PNG. All 14 images matched
the control. Requests ranged from 159 to 162. Browser, diagnostic,
driver and guard exits were zero. Host load ranged from 45.2 to 54.7
on 18 CPUs. Both cohorts used private profiles and HTTP caches with
OS caches retained.

| Frame cache | Elapsed ms | Observed instructions |
| --- | --- | --- |
| 1024 slots | 4107, 4020, 3875, 4148, 3907, 3897, 3691 | 30893130220, 30935445578, 30720444912, 30720784781, 30564639413, 30399592687, 28940870106 |
| 256 slots | 3800, 4096, 3985, 4526, 3943, 4459, 3628 | 30692644228, 31616607905, 30457186170, 31313687256, 30625168814, 30881538230, 29107359574 |

The larger table won five elapsed pairs and five instruction pairs.
Median elapsed time fell from 3985 to 3907 ms. Pair 1 regressed from
3800 to 4107 ms and pair 7 from 3628 to 3691 ms. Median process CPU
was 4745 versus 4743 ms for control and candidate. Median instructions
rose from 30,692,644,228 to 30,720,444,912 and median peak root
footprint from 1032 to 1036 MiB. The reduced pool pressure supports
keeping the change. Overall page acceleration remains uncertain.

### Brave comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7
--timeout 180` alternated fresh launches against Brave `a60f555df42e93cd`
on scripted original-origin replay `d420582bd13144bc`, 1024×768 at 1×
with one second settle. Both include startup, window setup and PNG
encoding. Vox includes audit and exit. Brave ends at CDP PNG receipt
before audit and shutdown. Process-tree observations are lower bounds
that can miss helpers and outside services. Host load ranged from
46.5 to 66.5.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4552, 4485, 4634, 4798, 4584, 4967, 4719 | 29331436179, 28791713893, 29658866403, 29761294166, 29623886301, 29780500086, 29856758653 | 1, 0, 1, 1, 1, 1, 1 |
| Brave | 3004, 2886, 2892, 2897, 2851, 2871, 2972 | 21096494162, 21160769714, 20773499363, 21432757582, 20030246962, 19412540545, 19948757869 | 1, 1, 3, 1, 1, 2, 3 |

Median launch to PNG took 4634 ms versus 2892 ms. Observed median
instructions were 29,658,866,403 versus 20,773,499,363 with maximum
Vox / minimum Brave of 1.538. All content audits passed and browser
exits were zero. Vox missed its reference by 62,776 pixels and Brave
by 76,857 throughout. Driver and guard exited 1. No acceptance credit.

Live GitHub executed LibJS generation 966 with 82 modules, zero
native cache hits, no JSC context and no reported errors. It showed
35 rows, 59 commit links, latest commit and README. Live check and
guard exited zero. Screenshot smoke and guard exited 1 with 8/11
passing. Inline-node, ordered-list and text-decorations differed by
6106, 2345 and 9976 pixels. Local evidence including commands and
receipts is in `docs/performance/github-libjs-20261215-2123.json`.

## 2026-12-15 — Direct writes to reserved object literal storage

`65b64b01b` appends fresh data properties into an ordinary object's
reserved value buffer after its normal shape transition succeeds.
Duplicate keys, arrays, accessors, full buffers and exotic storage
keep their existing paths. A failed transition converts to dictionary
storage. New regressions cover descriptors, key order, independent
values, full buffers and nonextensible objects.

Guarded V 0.5.3 `837e39b` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"` on
`libjs/{literal_properties,object_shape,native_dynamic_dispatch}_test.v`
under default GC and `-gc none`, plus `-prealloc -gc none` on literal
properties. All seven builds and 14 runs with
`VOX_LIBJS_RESERVED_LITERAL_PROPERTIES` set to 0 and 1 exited zero,
including guards. The guarded `v -memory-limit 10G -enable-globals run
tools/libjs_ast_corpus.v --all` and guard exited 1 at 99/100 with the
existing classes.js omission of uses-this-from-environment.

The leased production executable `01bdaeaec90c16e2` used 33 parallel
C units, dirty verified head `65b64b01b` and input digest
`bf295c409216f14c`. Bundle, tool, archive and reference pins held.
Separate GitHub probes executed LibJS generations 1140 and 1181 with
cold persistent caches, zero native hits and no JavaScriptCore context.
The candidate recorded 195,591 reserved object writes and the control
zero. Interpreted literal definitions totaled 259,425 and 247,022,
native definitions 36,999 and 40,825. Three instrumented pairs measured
5640, 5842, 5704 versus 5623, 5843, 5677 million exclusive thread
instructions in JavaScript execution and bindings.

### Unprofiled replay

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_RESERVED_LITERAL_PROPERTIES=0`
alternated fresh launches through hydrated PNG. All 14 images matched
the control. Requests ranged from 159 to 162. Browser, diagnostic,
driver and guard exits were zero. Load ranged from 147.7 to 181.4 on
18 CPUs. Both cohorts used private profiles and HTTP caches with OS
caches retained.

| Literal properties | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Direct | 6946, 5713, 5526, 5728, 5069, 5506, 5231 | 32807273821, 31144489325, 31132848837, 31130221039, 30255597804, 31430721536, 31252153669 |
| Control | 6767, 6222, 5158, 5088, 4748, 4428, 5491 | 31644227000, 31738524672, 31688090157, 31015247357, 30920789070, 30845684372, 31227008573 |

The candidate won two elapsed pairs and three instruction pairs.
Median elapsed time rose from 5158 to 5526 ms. Pair 6 regressed from
4428 to 5506 ms. Median process CPU fell from 5134 to 5049 ms,
observed instructions from 31,227,008,573 to 31,144,489,325 and
median peak root footprint from 1013 to 998 MiB. High contention
and mixed outcomes leave the page speedup unproven.

### Brave comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7
--timeout 180` alternated fresh launches against Brave `a60f555df42e93cd`
on scripted original-origin replay `d420582bd13144bc`, 1024×768 at 1×
with one second settle. Both include startup, window setup and PNG
encoding. Vox includes audit and exit. Brave ends at CDP PNG receipt
before audit and shutdown. Process-tree counts are observed lower bounds
that can miss helpers and outside services. Host load ranged from
122.0 to 187.8.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 6507, 6445, 5985, 7266, 7084, 6494, 5877 | 30303511484, 29949414653, 29593278277, 30054472943, 29964351608, 29999501016, 29995569801 | 0, 1, 1, 1, 0, 1, 0 |
| Brave | 6637, 5871, 3007, 3237, 3368, 17243, 2943 | 20197416127, 19653061974, 18922442756, 19067242213, 20561331442, 19759197546, 18306257091 | 1, 2, 1, 1, 2, 1, 3 |

Median launch to PNG was 6494 ms versus 3368 ms. Observed median
instructions were 29,995,569,801 versus 19,653,061,974 with maximum
Vox / minimum Brave of 1.655. All content audits passed. Vox exited
zero and missed its reference by 62,776 pixels throughout. Brave exited
2 throughout and missed its reference by 76,859 pixels on pairs 1, 2
and 5 and 76,857 otherwise. Driver and guard exited 1. No acceptance
credit.

Live GitHub executed LibJS generation 1046 with 82 modules, zero
native cache hits, no JSC context and no reported errors. It showed
35 rows, 59 commit links, latest commit and README. Live check and
guard exited zero. Screenshot smoke and guard exited 1 with 8/11
passing. Inline-node, ordered-list and text-decorations differed by
6106, 2345 and 9976 pixels.

### Isolated diagnostic

A separate guarded local page constructed 30,000 eight-property objects
and checked the sum of their first and last fields against 900,180,000.
Seven alternating fresh pairs used the same pinned binary and private
profiles. All checks passed, with identical PNGs, LibJS generation 25,
no JSC context, no reported errors and zero browser and guard exits.
Inclusive thread instructions in javascript_execution_and_bindings
were as follows.

| Path | Instructions |
| --- | --- |
| Direct | 533142123, 533732807, 532704069, 533201145, 533104653, 533613427, 532886762 |
| Control | 557487651, 555910391, 555956151, 555723101, 556034888, 556624882, 555838578 |

The 4.1% median reduction supports keeping the direct writes for this
workload. It measures only the isolated script stage. Local commands,
pins, input and receipts are in
`docs/performance/github-libjs-20261215-2157.json`.

## 2026-12-15 — Short operator scanning in LibJS

`96c3b9729` lets the short token scanner recognize operators without
leading trivia outside templates. It shares the general scanner's
longest-match logic, including optional chaining before a digit.
Slashes, potential HTML comment prefixes and leading decimal points
still use the general scanner. Differential tests cover module and
script comment rules, ambiguous prefixes, Unicode, positions and
lookahead.

Guarded V 0.5.3 `837e39b` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"` on
`libjs/lexer_lookahead_test.v` and `libjs/lexer_identifier_test.v`
with default GC and `-gc none`, plus `-prealloc -gc none` on lookahead.
All five builds and ten runs with `VOX_LIBJS_SHORT_OPERATOR_SCAN`
set to 0 and 1 exited zero, including guards. The guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and guard exited 1 at 99/100 with the existing classes.js omission
of uses-this-from-environment.

### Isolated scans

A guarded `-prod -gc none` diagnostic built with the same compiler
and path, without the O0 override, scanned archived react-core, pb
and code-view in module mode. The calling-thread interval covered
lexer construction and next() through EOF on predecoded UTF-16,
without parser feedback. All 14 fresh processes using executable
`6d64875eef3be73b` returned 751,790 tokens including EOF and checksum
6105399958839377554 over types, starts and lengths. Inputs and binary
were hash checked. Compiler, runtime and guard exits were zero.

| Scanner | Thread instructions |
| --- | --- |
| Short operators | 115154005, 115648102, 115291889, 115173259, 115481433, 115213400, 115159326 |
| Control | 122086990, 122382320, 122508445, 123081013, 123329644, 122265506, 122039823 |

Median instructions fell 5.9% and elapsed time fell from 13.829 to
13.370 ms. The instruction reduction held in all seven pairs.

### Unprofiled replay

The leased 33-unit parallel production executable `4e9cb7dc02e0c95b`
used dirty verified head `96c3b9729` and input digest `b67d15ab9a2dfc91`.
Bundle, tool, archive and reference pins held. Separate diagnostic
launches recorded 127 short operator markers near source starts versus
zero, 80 background parses each, LibJS generations 1153 and 1175,
cold persistent caches, zero native hits and no JavaScriptCore context.

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_SHORT_OPERATOR_SCAN=0`
alternated fresh launches through hydrated PNG. All 14 images matched
the control. Requests ranged from 159 to 162. Browser, diagnostic,
driver and guard exits were zero. Load ranged from 38.7 to 63.6 on
18 CPUs. Both cohorts used private profiles and HTTP caches with OS
caches retained.

| Operator scan | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Short operators | 5042, 6250, 4425, 4675, 4769, 6127, 4136 | 30605714642, 30990686249, 29098769482, 30299670347, 30697876462, 30631466432, 31154083951 |
| Control | 4877, 5840, 4350, 5372, 4539, 4634, 5675 | 29256536115, 31362820840, 30447770383, 30838036056, 30359591014, 31175751647, 30936277059 |

The candidate won two elapsed pairs and four instruction pairs.
Median elapsed time fell from 4877 to 4769 ms, median instructions
from 30,838,036,056 to 30,631,466,432 and median peak root footprint
from 997 to 982 MiB. Process CPU rose from 5066 to 5187 ms. Pair 6
regressed from 4634 to 6127 ms. The isolated savings do not establish
a page speedup.

### Brave comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7
--timeout 180` alternated fresh launches against Brave `a60f555df42e93cd`
on scripted original-origin replay `d420582bd13144bc`, 1024×768 at 1×
with one second settle. Both include startup, window setup and PNG
encoding. Vox includes audit and exit. Brave ends at CDP PNG receipt
before audit and shutdown. Process-tree observations are lower bounds
that can miss helpers and outside services. Load ranged from 23.5 to 36.5.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3930, 4263, 4149, 4008, 4056, 3988, 3572 | 28436320455, 28685719756, 28636899765, 28817005418, 28559740587, 29147627642, 28485264584 | 0, 1, 1, 1, 0, 0, 1 |
| Brave | 3065, 2930, 2731, 2909, 2635, 2861, 2561 | 20729584917, 21242175274, 20936881546, 20999415805, 20827824555, 21202354542, 20911179921 | 1, 1, 1, 2, 2, 1, 1 |

Median launch to PNG took 4008 ms versus 2861 ms. Observed median
instructions were 28,636,899,765 versus 20,936,881,546 with maximum
Vox / minimum Brave of 1.406. All content audits passed and browsers
exited zero. Vox missed its reference by 62,776 pixels and Brave by
76,857 throughout. Driver and guard exited 1. No acceptance credit.
In a separate diagnostic on pair 1, Vox reference rows 238–767
differed at 60,086 pixels. Comparing those rows with current rows
237–766 left 31,665 differences. The one-pixel displacement accounts
for part of the mismatch. Acceptance used the unmodified images.

Live GitHub executed LibJS generation 1017 with 82 modules, zero
native cache hits, no JSC context and no reported errors. It showed
35 rows, 60 commit links, latest commit and README. Live check and
guard exited zero. Screenshot smoke and guard exited 1 with 8/11
passing. Inline-node, ordered-list and text-decorations differed by
6106, 2345 and 9976 pixels. Local commands, pins and receipts are in
`docs/performance/github-libjs-20261215-2246.json`.

## LibJS literal scanning on 15 December 2026

`d56fff181` routes quoted strings through the same escape and newline
logic on both lexer paths. It consumes digit runs directly at EOF or
before unambiguous punctuation outside templates. The lexer retains
the opening line for strings spanning multiple lines.

V 0.5.3 `837e39b` compiled `lexer_lookahead_test.v` and
`lexer_identifier_test.v` with `-memory-limit 10G -enable-globals -cc clang
-cflags -O0 -w -n -nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`
under default GC and `-gc none`, plus lookahead under `-prealloc -gc none`.
Both settings of `VOX_LIBJS_SHORT_LITERAL_SCAN` passed. Compilers, tests
and memory guards exited zero. Guarded `v -memory-limit 10G -enable-globals
run tools/libjs_ast_corpus.v --all` and guard exited 1 with 99/100 exact.
The known `classes.js` missing `uses-this-from-environment` flag remains.

### Isolated scan

Seven alternating pairs of the guarded `-prod -gc none` scanner
`60293c17867a21a6` read the same three pinned GitHub scripts as the
operator experiment. Each produced 751,790 tokens including EOF with
checksum 6105399958839377554. All hashes held and exits were zero.

| Scanner | Thread instructions |
| --- | --- |
| Direct literals | 112901091, 112422810, 112383441, 112427715, 112715047, 112500343, 112472683 |
| Control | 117994010, 117550797, 117885224, 117597424, 117540482, 117916539, 117548970 |

Median instructions fell 4.36% and elapsed time fell from 12.788 to
12.322 ms. Every pair used fewer instructions.

### Unprofiled replay

The leased 33-unit parallel production executable `204f68066ffff185`
used dirty verified head `d56fff181` and input digest `11c8f3b534ea59c1`.
Bundle, tools, archive and reference pins held. Separate diagnostic
launches recorded 230 short string and 27 integer markers near source
starts versus zero for control. LibJS generations were 1156 and 1178,
with persistent caching, zero native hits and no JavaScriptCore context.

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_SHORT_LITERAL_SCAN=0`
alternated fresh launches through hydrated PNG. All 14 images matched
the control. Requests ranged from 159 to 162. Browser, diagnostic,
driver and guard exits were zero. Load ranged from 29.5 to 36.1 on
18 CPUs. Both cohorts used private profiles and HTTP caches with OS
caches retained.

| Literal scan | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 6288, 6403, 5669, 5757, 5884, 6184, 5236 | 30888493717, 30602033439, 30998717942, 30776999090, 30687404456, 31038342779, 30405264926 |
| Control | 5835, 5902, 5209, 5933, 5312, 5601, 5472 | 30870938597, 30575497966, 30517850411, 30711433587, 29336383510, 30612287810, 31112595401 |

The shortcut lost five elapsed pairs and six instruction pairs.
Median elapsed time rose from 5601 to 5884 ms, median instructions
from 30,612,287,810 to 30,776,999,090 and median process CPU from
5629 to 5736 ms. Median peak root footprint fell from 1008 to 986 MiB.
Host contention limits attribution. The isolated savings did not
justify enabling this by default.

### Brave comparison with the shortcut enabled

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7
--timeout 180` alternated fresh launches against Brave `a60f555df42e93cd`
on scripted original-origin replay `d420582bd13144bc`, 1024×768 at 1×
with one second settle. Both include startup, window setup and PNG
encoding. Vox includes audit and exit. Brave ends at CDP PNG receipt
before audit and shutdown. Process-tree observations are lower bounds
that can miss helpers and outside services. Load ranged from 30.9 to 72.3.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 7033, 6887, 7034, 6853, 6366, 5616, 5642 | 29704510835, 29886265572, 29611974043, 29663264956, 29571597552, 29479275878, 30540254306 | 1, 0, 1, 1, 1, 1, 1 |
| Brave | 3274, 3159, 3223, 3196, 3232, 2943, 3180 | 20963217714, 20881918202, 20948410027, 20994629124, 20973513922, 20966799082, 20883290948 | 1, 1, 1, 3, 2, 1, 1 |

Median launch to PNG took 6853 ms versus 3196 ms. Median observed
instructions were 29,663,264,956 versus 20,963,217,714 with maximum
Vox / minimum Brave of 1.463. All content audits passed. Vox missed
its reference by 62,776 pixels and Brave by 76,857 throughout. Brave
exited 2 on the third and fourth launches. All other launches exited
zero. Driver and guard exited 1. No acceptance credit.

Live GitHub executed LibJS generation 1042 with 82 modules, zero native
cache hits and no JSC context. It showed 35 rows, 60 commit links,
latest commit and README. Live check and guard exited zero. Screenshot
smoke and guard exited 1 with 8/11 passing. Inline-node, ordered-list
and text-decorations differed by 6106, 2345 and 9976 pixels.

`9ef93359e` made the shortcut opt-in via `VOX_LIBJS_SHORT_LITERAL_SCAN=1`.
The same focused lookahead checks passed with the variable unset and
enabled under all three memory modes. All six executions, builds and
guards exited zero. The browser numbers above predate this default
change. Local commands, pins and receipts are in
`docs/performance/github-libjs-20261215-2316.json`.

## LibJS inline binding counters on 15 December 2026

`55f989b75` reuses the interpreter frame's activity pointer to update
three counters after a successful lexical read or callee lookup.
The VM rejects diagnostic changes during execution. The new test
toggles diagnostics between executions of a closure reading a captured
variable and calling another closure.

V 0.5.3 `837e39b` compiled `native_dynamic_dispatch_test.v` and
`interpreter_test.v` with `-memory-limit 10G -enable-globals -cc clang
-cflags -O0 -w -n -nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`
under default GC and `-gc none`, plus dynamic dispatch under
`-prealloc -gc none`. Both settings of `VOX_LIBJS_CACHE_BINDING_ACTIVITY`
passed. Compilers, tests and guards exited zero. Guarded
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and guard exited 1 with 99/100 exact. The existing `classes.js`
mismatch omits `uses-this-from-environment`.

### Isolated closure

Seven alternating pairs of guarded `-prod -gc none` test executable
`c0043e37c663b59f` each checked a sum of 1,920,000 across 640,000
captured variable reads. Binary hashes held and all exits were zero.

| Binding counters | Thread instructions |
| --- | --- |
| Frame | 184120611, 184223954, 184599291, 184201269, 184409113, 184270685, 184070204 |
| Control | 185502860, 184837810, 184780899, 184706839, 184834035, 185324128, 185023457 |

Each pair used fewer instructions, with the median down 0.33%.
Median elapsed time increased from 11.374 to 11.908 ms.

### Unprofiled replay

Leased 33-unit parallel production executable `759687801604e2fb`
used dirty verified head `d83d8cff7` and input digest `22f3c0fcc147a5f1`.
The build picked up the change before commit. Its binary contained
the new selector. Bundle, tool, archive and reference pins held.
Separate diagnostics recorded 819,960 inline binding hits versus
848,287 for control, LibJS generations 1132 and 1121, persistent
caching with zero native hits and no JavaScriptCore context.
Three instrumented pairs spent 6456, 5616, 6425 versus 5509, 5758,
5796 million exclusive thread instructions in JavaScript execution
and bindings. Flow layout varied from 1902 to 3027 million across
these six runs. The candidate probe alone recorded 2136 million
instructions during initial debugging layout and 3100 million during
an offsetWidth read. Both required two layout passes and two rebuilds.

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LIBJS_CACHE_BINDING_ACTIVITY=0`
alternated fresh launches through hydrated PNG. All 14 images matched
the control. Requests ranged from 159 to 162. Browser, diagnostic,
driver and guard exits were zero. Load ranged from 12.8 to 43.6 on
18 CPUs. Both cohorts used private profiles and HTTP caches with OS
caches retained.

| Binding counters | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 4591, 3629, 5378, 4901, 5912, 5723, 4873 | 30903501351, 28926425170, 30331635000, 30051121986, 30957295262, 30881918419, 31113117985 |
| Control | 3872, 3408, 5478, 4990, 5941, 6120, 4296 | 29198440092, 28987462365, 30963107371, 31356686382, 30884196128, 30868789772, 31211001979 |

The candidate won four elapsed pairs and four instruction pairs.
Median elapsed time fell from 4990 to 4901 ms and median instructions
from 30,884,196,128 to 30,881,918,419. Median process CPU fell from
5087 to 5049 ms while median peak root footprint rose from 986 to
991 MiB. Pair 1 regressed from 3872 to 4591 ms. The variation in
load and rendering work precludes attributing a page speedup.

### Brave comparison

Guarded `tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7
--timeout 180` alternated fresh launches against Brave `a60f555df42e93cd`
on scripted original-origin replay `d420582bd13144bc`, 1024×768 at 1×
with one second settle. Both include startup, window setup and PNG
encoding. Vox includes audit and exit. Brave ends at CDP PNG receipt
before audit and shutdown. Process-tree observations are lower bounds
that can miss helpers and outside services. Load ranged from 25.2 to 35.6.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5258, 4178, 4757, 3939, 3958, 3649, 3482 | 29328167031, 28502342723, 29191907522, 28389286523, 28778814420, 28113172455, 28205722615 | 1, 0, 1, 0, 1, 1, 1 |
| Brave | 2713, 2832, 2783, 2860, 2808, 2718, 2426 | 20402414739, 21001177076, 20869736824, 20790067169, 20852005273, 20725350507, 20367354979 | 2, 1, 2, 1, 1, 1, 2 |

Median launch to PNG took 3958 ms versus 2783 ms. Median observed
instructions were 28,502,342,723 versus 20,790,067,169 with maximum
Vox / minimum Brave of 1.440. All browsers exited zero and content
audits passed. Vox missed its reference by 62,776 pixels and Brave
by 76,857 throughout. Driver and guard exited 1. No acceptance credit.

Live GitHub executed LibJS generation 995 with 82 modules, zero native
cache hits and no JSC context. It showed 35 rows, 59 commit links,
latest commit and README. Live check and guard exited zero. Screenshot
smoke and guard exited 1 with 8/11 passing. Inline-node, ordered-list
and text-decorations differed by 6106, 2345 and 9976 pixels.
Local commands, pins and receipts are in
`docs/performance/github-libjs-20261215-2332.json`.

## Bounding child list changes on 15 December 2026

The diagnostic for the navigation header showed a recorded formatting
context on the header itself, with no suitable ancestor. Its child list
was already updated in place. The subsequent layout still started at
the viewport. The two initial layout passes cost 2198 million observed
instructions in this trace. A later offsetWidth query encountered the
separate origin count and large root limits.

`69946c305` lets a container with unchanged layout inputs and inline
mode use its own recorded inner layout when the normal ancestor search
fails after an in-place child list change. A direct invalidation takes
precedence in either order. The measurement, root share, size and
baseline checks still apply. Escalation always moves upward.

The first test failed to enter the path. Its stack showed a DOM tree
notification marking the parent directly before the builder installed
the list. The revised bridge preserves that notification as provisional.
V 0.5.3 `837e39b` compiled `layout/detached_layout_origins_test.v` and
`layout/incremental_root_share_test.v` with `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache -path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"`
under default GC and `-gc none`, plus the former under `-prealloc -gc none`.
All five guarded builds and ten guarded runs with `VOX_CHILD_LIST_ROOT`
off and on exited zero. The separate `VOX_VERIFY_INCREMENTAL_LAYOUT=1`
check and guard exited zero. Revealing a child relaid two boxes with
zero differences across seven checked boxes. Changing the parent height
as well took the full path with zero differences across six boxes.

### Initial fallback experiment

The leased 33-unit parallel production executable `b7a058b13c55cf9f`
used dirty verified head `9b10d17d0` and build inputs `97f014ab007dc3a2`.
LibJS generations 1081 and 1100 ran with persistent caching, no native
hits and no JavaScriptCore context. The header qualified but the combined
root size still rejected the incremental pass. Separately setting
`VOX_RETAIN_LARGE_RELAYOUT_ROOTS=1` allowed 1762 boxes across two roots.
The verifier checked 2304 boxes with zero differences. A later change
failed the automatic size check. With verification off, three diagnostic
pairs allowing large roots spent 2183, 2200, 2174 versus 2200, 2179,
2172 million observed instructions on initial layout. The size cutoff
remains unchanged.

Both experiments used the guarded `tools/measure_load_parallelism.py
--js-engine libjs --repeat 7 --windowed --screenshot-scale 2
--control-env VOX_CHILD_LIST_ROOT=0` protocol with alternating fresh
launches through hydrated PNG. Each comparison used private profiles
and HTTP caches with OS caches retained. Bundle, library, archive,
tool and reference pins held. All 14 initial trial captures matched
the control. Requests ranged from 143 to 162 and load from 13.9 to
43.6 on 18 CPUs. Browser, diagnostic, driver and guard exits were zero.

| Child list root | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 3483, 5347, 4710, 5453, 4999, 5663, 4013 | 30482307412, 30525892502, 27834222842, 30889888041, 31238789588, 30957839035, 30565918249 |
| Control | 5034, 5008, 5348, 5074, 5834, 5702, 3363 | 31091257072, 31300410738, 30833621891, 30966627438, 30918398334, 31223825229, 31394268971 |

Median elapsed time fell from 5074 to 4999 ms and median observed
instructions from 31,091,257,072 to 30,565,918,249. Pair 7 regressed
from 3363 to 4013 ms. The missed path, variable host load and fewer
requests in candidate 3 prevent attributing the difference to this change.

For both Brave cohorts guarded `tools/github_hydrated_render.py
--vox-js-engine libjs --repeat 7 --timeout 180` alternated fresh launches
against Brave `a60f555df42e93cd` on scripted original-origin replay
`d420582bd13144bc`, 1024×768 at 1× with one second settle. Both include
startup, window setup and PNG encoding. Vox includes audit and exit.
Brave ends at CDP PNG receipt before audit and shutdown. Process-tree
observations are lower bounds that can miss helpers and outside services.
Load ranged from 24.3 to 37.4 in the first cohort.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3738, 3825, 3815, 3661, 5376, 3866, 3611 | 28438272424, 28502820101, 28577548837, 28547499290, 29454933244, 28564426888, 28267462618 | 0, 1, 0, 1, 0, 1, 0 |
| Brave | 2823, 2618, 2378, 2726, 2676, 3087, 2451 | 21156217369, 20767121079, 20725023613, 21240890966, 20720498604, 21281315757, 20666065839 | 0, 1, 1, 1, 1, 2, 1 |

Median launch to PNG took 3815 ms versus 2676 ms. Median observed
instructions were 28,547,499,290 versus 20,767,121,079 with maximum
Vox / minimum Brave of 1.425. All browsers exited zero and content
audits passed. Vox missed its reference by 62,776 pixels and Brave
by 76,857 throughout. Driver and guard exited 1. No acceptance credit.

Live GitHub executed LibJS generation 1092 with 82 modules, zero native
cache hits and no JSC context. It showed 35 rows, 59 commit links,
latest commit and README. Live check and guard exited zero. Screenshot
smoke and guard exited 1 with 8/11 passing. Inline-node, ordered-list
and text-decorations differed by 6106, 2345 and 9976 pixels.
Local commands, pins and receipts are in
`docs/performance/github-libjs-20261215-2343.json`.

### Nearest container on 16 December 2026

`82cae6155` starts the search at the retained container even when a
higher root exists. It keeps the same ancestor measurement exclusions
and root size limit. The same two test files passed in both GC modes
with the switch off and on. The root share tests also passed with
`-prealloc -gc none`. All five builds, ten runs and guards exited zero.
The separate geometry verifier confirmed two boxes relaid inside
the small nested container with zero mismatches across 307 boxes.
The large direct invalidation still took the complete path.

The second leased 33-unit parallel production executable
`6e9485c7badd88f9` used dirty verified head `60bebbfd9` and input
digest `ec059ca2a0d42c83`. Separate diagnostics recorded LibJS
generations 1100 and 1123 with persistent caching, no native hits
and no JavaScriptCore context. All eight candidate verification
checks matched. The header selected itself but the second child list
still selected the main PageLayout container. The root share cutoff
rejected the combined update. No bounded pass succeeded in this probe.

All 14 unprofiled captures matched the control with 159 to 162
requests. Browser, diagnostic, driver and guard exits were zero.
Load ranged from 14.2 to 29.0.

| Child list root | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 2881, 5382, 5019, 5386, 5118, 3155, 4617 | 29508331840, 30568316966, 30641597904, 31085425459, 30705755719, 29860190320, 30591001743 |
| Control | 3116, 5436, 5139, 5136, 5199, 3908, 4940 | 29614192339, 30965008522, 31026354249, 30430985442, 30941738612, 31138095044, 31670916329 |

The candidate won six of seven pairs in both columns. Median time
fell from 5136 to 5019 ms and median observed instructions from
30,965,008,522 to 30,591,001,743. Pair 4 regressed from 5136 to
5386 ms. Host variation and no verified incremental pass on the
default GitHub workload leave the cause unresolved.

### Brave comparison with nearest container selection

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5359, 4248, 3917, 4497, 6200, 5780, 5536 | 31151710897, 28711621157, 28467041782, 28675699662, 30006683228, 29681220678, 30453749038 | 0, 1, 1, 0, 1, 1, 0 |
| Brave | 3033, 2919, 2841, 2905, 2909, 3010, 2939 | 21183918756, 21221799631, 21386641873, 20889218388, 21298514265, 21317394653, 20225498895 | 3, 1, 1, 1, 2, 0, 1 |

Load ranged from 26.7 to 39.9. Median launch to PNG took 5359 ms
versus 2919 ms. Observed median instructions were 29,681,220,678
versus 21,221,799,631 with maximum Vox / minimum Brave of 1.540.
Browser exits were zero. All content audits passed. Vox differed
from its reference by 62,776 pixels every time. Brave differed by
76,859 pixels in pair 2 and 76,857 elsewhere. Driver and guard
exited 1. No acceptance credit.

Live GitHub executed LibJS generation 1059 with 82 modules, zero
native cache hits and no JSC context. It showed 35 rows, 59 commit
links, latest commit and README. Live check and guard exited zero.
Screenshot smoke and guard exited 1 with the same three differences
as the initial experiment. Local browser receipts are in
`docs/performance/github-libjs-20261216-0002.json`. Focused test
receipts for both revisions are in the first local evidence file.

## List numbering during layout on 16 December 2026

`44df24c5b` replaces the document-wide ordinal clearing walks in the
complete and in-place tree builders with a per-document generation.
The first list number read after a rebuild still derives the numbers
from rendered boxes. Adoption clears the item's generation because
another document can have the same counter. The same-binary control
`VOX_LAZY_LIST_ORDINALS=0` resets each element's generation by traversal.

Both paths include `206f6537f`. The original ordinal test showed stale
black markers after a red style change with either clearing policy,
including with child list roots disabled. Disabling in-place updates
restored the correct color. Replaced marker styles now use the complete
builder, which can refresh retained markers. A separate old identity
assertion expected all numbered items to rebuild. It passed under
legacy ordinal blocking and failed under the current reuse policy
even with in-place updates disabled. The test now isolates the complete
builder and checks reuse of plain ordinals and rebuilding of authored
markers. The new in-place regression checks the actual color in both
directions against a complete rebuild.

V 0.5.3 `837e39b` compiled `layout/ordinal_marker_reuse_test.v` and
`layout/retained_flow_list_items_test.v` with `-memory-limit 10G
-enable-globals -cc clang -cflags -O0 -w -n -nocache
-path "$PWD|$PWD/Build/v/modules|@vmodules|@vlib"` under default GC
and `-gc none`, plus the former under `-prealloc -gc none`. The five
final builds, ten runs across both policies and guards exited zero.
Legacy marker blocking passed separately. The ordinal verifier
reported zero mismatches in 19 geometry checks. Earlier failures,
including an optional enum compile error, remain in the local receipts.

### Withdrawn generation experiment

Leased 33-unit parallel production executable `a415dd9b54e21a73` used
dirty verified head `67dd491ff` and build input digest `f93858558a5affdd`.
Separate diagnostics recorded 21 generation changes versus 18 clearing
walks across all documents, including embedded SVGs. Six candidate and
five control geometry checks matched. LibJS generations 1094 and 1155
ran with persistent caching, zero native hits and no JavaScriptCore context.

Guarded `tools/measure_load_parallelism.py --js-engine libjs --repeat 7
--windowed --screenshot-scale 2 --control-env VOX_LAZY_LIST_ORDINALS=0`
alternated fresh launches through hydrated PNG. All 14 captures matched
the control. Requests ranged from 159 to 161 and load from 16.5 to
20.2 on 18 CPUs. Browser, diagnostic, driver and guard exits were zero.
All cohorts used private profiles and HTTP caches with OS caches
retained. Bundle, tool, archive and reference pins held.

| List ordinals | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Generation | 3098, 4520, 3275, 3189, 3104, 3842, 4196 | 30124541330, 30561440425, 30329002354, 30331190080, 30316165718, 30738974985, 30117719475 |
| Control | 3281, 4423, 3073, 3084, 3038, 3006, 4379 | 30811364438, 30917802037, 30161697791, 29900867601, 30086323890, 30160419984, 30590962229 |

The candidate lost five elapsed pairs and four instruction pairs.
Median time increased from 3084 to 3275 ms and median observed
instructions from 30,161,697,791 to 30,329,002,354. Median process
CPU increased from 4122 to 4277 ms and median peak root footprint
from 993 to 1002 MiB. The different rebuild counts limit attribution.
There was no page benefit to justify the additional state.

Both browser cohorts used guarded `tools/github_hydrated_render.py
--vox-js-engine libjs --repeat 7 --timeout 180` with alternating fresh
launches against Brave `a60f555df42e93cd` on scripted original-origin
replay `d420582bd13144bc`, 1024×768 at 1× and one second settle. Both
include startup, window setup and PNG encoding. Vox includes audit
and exit. Brave ends at CDP PNG delivery before audit and shutdown.
Process-tree observations are lower bounds that can miss helpers and
outside services.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5643, 5696, 5936, 4197, 6933, 6773, 6522 | 31141795426, 30849118758, 29865583997, 29185064645, 29791943105, 29608328141, 29939092052 | 0, 1, 1, 0, 1, 0, 1 |
| Brave | 3095, 2925, 3433, 3317, 29055, 3450, 2908 | 21085195801, 20779970064, 21489597507, 21107842589, 21896163258, 21431985440, 21163522505 | 1, 3, 1, 1, 3, 1, 3 |

The experiment took 5936 ms versus 3317 ms at the median, retaining
the 29,055 ms Brave outlier in pair 5. Load ranged from 16.4 to
47.5. Median observed instructions were 29,865,583,997 versus
21,163,522,505 with maximum Vox / minimum Brave of 1.499.
All browsers exited zero and content audits passed. Vox missed
its reference by 62,776 pixels and Brave by 76,857 throughout.
Driver and guard exited 1. No acceptance credit.

Live GitHub executed LibJS generation 1049 with 82 modules, zero
native hits, no JSC context, 35 rows, 59 commit links, latest commit
and README. Live check and guard exited zero. Screenshot smoke and
guard exited 1 with 8/11 passing. Inline-node, ordered-list and
text-decorations differed by 6106, 2345 and 9976 pixels.
Local receipts are in `docs/performance/github-libjs-20261216-0020.json`.

### Restored numbering and adoption fix

`d2e72da2b` removed the generation experiment and kept the marker
fix and regression tests. An adopted item also forgets its old list
number. The same five guarded builds, five default-path tests and
guards exited zero. The final leased 33-unit parallel production
executable `568888482b8d2654` used dirty verified head `19b25ecc9`
and build inputs `530ae87592b1e07c`. The separate diagnostic executed
LibJS generation 1089 with persistent caching, zero native hits and no
JavaScriptCore context. All six geometry checks matched.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3767, 3299, 3663, 3476, 3685, 3899, 3707 | 30056208326, 28136297138, 28755870794, 29824679766, 28982846229, 28995358414, 28751426202 | 1, 1, 1, 0, 0, 0, 1 |
| Brave | 2789, 2425, 2436, 2473, 2536, 2894, 2634 | 21192294038, 19634970696, 20903441841, 20911835508, 20903016872, 20422510269, 21093393957 | 3, 1, 1, 2, 1, 1, 0 |

The final build took 3685 ms versus 2536 ms at the median. Load
ranged from 15.4 to 20.6. Median observed instructions were
28,982,846,229 versus 20,903,441,841 with maximum Vox / minimum
Brave of 1.531. Different builds and contention prevent attributing
the change across cohorts to the restored policy. Every browser
exited zero and all content audits passed. Vox differed from its
reference by 62,776 pixels throughout. Brave differed by 76,859
in pair 4, 76,823 in pair 6 and 76,857 otherwise. Driver and guard
exited 1. No acceptance credit.

Live GitHub executed LibJS generation 1014 with 82 modules, zero
native hits and no JSC context. It showed 35 rows, 59 commit links,
latest commit and README. Live check and guard exited zero. Screenshot
smoke and guard exited 1 with the same three differences as above.
Local browser receipts are in
`docs/performance/github-libjs-20261216-0043.json` and focused test
receipts for both revisions are in the first local evidence file.

### 2026-12-28 navigation discovery of literal HTML tags

The discovery tokenizer now shares the live parser's simple tag scanner.
It retains attribute names and duplicate detection while omitting quoted
data-* values. Other syntax falls back at the original opening bracket.

The leased production bundle included the pending change at dirty HEAD
`612f921f4`, inputs `05d4136c9f615401`, executable `e25567bca46d6b93`,
33 parallel production C units. The old pins failed for Brave's two
binaries before testing. Brave 159.1.101.67 was pinned afresh
(`d69e1b728d5b6412`, framework `ebc3bdf41591312c`). The archived
manifest `d420582bd13144bc`, resources, references and tools matched.
Hashes were checked throughout. Separate traces recorded 4,500 scanner
hits versus zero with `VOX_SIMPLE_DISCOVERY_TAGS=0`. Explicit LibJS
executed generations 1338 and 1327 with persistent native caching,
5 and 31 hits respectively and no JavaScriptCore context.

Seven alternating 2× Vox pairs via `measure_load_parallelism.py`
used fresh profiles and the hydrated selector. All exited zero and all
16 captures including diagnostics matched each other exactly.

| Discovery | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 9542, 9237, 9379, 8610, 8123, 7846, 8322 | 32416317784, 32516021502, 32180098482, 31677852508, 31842783618, 33366862037, 31627801636 |
| Control | 9764, 9495, 10162, 9064, 8605, 8298, 10419 | 32679670619, 32860879377, 31722516500, 32022809748, 31693116954, 31621682005, 33519971338 |

The fast path finished first in seven pairs (median 8610 vs 9495 ms),
but median observed instructions rose from 32,022,809,748 to
32,180,098,482. Two candidate runs fetched `_sidebar` once instead of twice.
The distinct URLs, statuses and response hashes matched in all pairs. Load of 225.5–247.1 on 18 cores, concurrent compilation
and variable caching preclude attributing the elapsed difference.

The separate `github_hydrated_render.py --vox-js-engine libjs --repeat 7`
comparison used original-origin replay, scripts on, fresh profiles and
HTTP caches, retained OS caches, 1024×768 at 1× and one second settle.
Elapsed time spans fresh launch through PNG, including Vox audit and
teardown and ending at Brave CDP delivery before audit and teardown.
Process-tree samples exclude GPU and external services and are lower bounds.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 8684, 9296, 8739, 10367, 9531, 8673, 8859 | 30571558173, 29807712093, 30904812680, 29780608546, 29981467608, 30790735713, 32081256520 | 1, 1, 0, 0, 0, 1, 1 |
| Brave | 31637, 9818, 7855, 3790, 4060, 16722, 10871 | 22408045207, 21148966378, 20782763871, 20911418997, 21162064331, 20782021431, 20559249430 | 3, 3, 2, 2, 0, 1, 0 |

Median elapsed was 8859 vs 9818 ms at load 196.3–286.8. Median
instructions were 30,571,558,173 vs 20,911,418,997, worst observed
ratio 1.560. All content audits passed. Vox exited zero and missed
its reference by 67,316 pixels throughout. Brave missed by 76,888
in the first five pairs, then 76,855 and 76,889. Brave exited 2
except in the fifth pair (zero). The comparison failed (driver 1,
enclosing measurement script and guard 0). No acceptance credit.

Live GitHub loaded 36 rows, latest commit, README and 57 commit links.
LibJS executed generation 1094 with 75 modules, zero native hits
and no JavaScriptCore context. Live exit was zero. Screenshot smoke
and guard exited 1 with 8/11 passing. Inline-node, ordered-list and
text-decorations differed by 6106, 2345 and 9976 pixels respectively.

V 0.5.3 b8ab354 compiled `html/parser_simple_tag_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
and default GC. Both `VOX_SIMPLE_DISCOVERY_TAGS=0` and `=1` passed.
The first isolated production compile timed out (child 137, guard 125).
Separate no-GC and probe builds were interrupted. A combined temporary
test using `-prod -gc none` in place of `-cflags -O0` passed all
14 fresh processes with alternating pair order. Build and test guards
exited zero. Preallocation and the full tokenizer suite were untested.

The isolated diagnostic counted thread instructions from tokenizer
construction through scanning the 427,595-byte archived HTML, skipping
text runs and switching raw text states. Each run produced 5254 tokens
and the same offset and length checksum (1337756175). Control counts
were 47714166, 47761129, 47660980, 47518024, 47466262, 47801654,
47814200. Candidate counts were 38644027, 38015545, 38173326,
38175196, 38204365, 38081351, 38268193. Median instructions fell
20.0% from 47,714,166 to 38,175,196 and median time from 4.023 to
3.890 ms. Both had outliers above 7 ms. This measures tokenization
alone. Local receipts and probe source are in
`docs/performance/github-libjs-20261228-0148.json`.

### 2026-12-28 lower-load follow-up before the LibJS position table change

A new production build at dirty HEAD `d94225480` (33 parallel C units
with `-prod`, inputs `3883d5b7c6951940`, executable `1a3049207fd3cfe6`)
ran against the same pinned Brave 159.1.101.67 and archive
`d420582bd13144bc` as above. The leased bundle, libraries, tools,
resources and unchanged references passed hash checks. The prior failed
cohort stands. This run used `github_hydrated_render.py --vox-js-engine
libjs --repeat 7`, alternating fresh launches through hydrated document
PNG, 1024×768 at 1×, one second settle, original-origin replay with
scripts enabled, fresh profiles and HTTP caches and retained OS caches.
Vox includes audit and teardown. Brave ends at CDP delivery. Process-tree
counts are observed lower bounds excluding GPU and external services.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 3337, 3473, 3431, 4993, 5512, 4750, 4930 | 27448105716, 27532934037, 27456970389, 28204798791, 28638412332, 27802208591, 28151083180 | 0, 1, 1, 1, 1, 1, 0 |
| Brave | 3130, 2480, 2556, 2692, 2826, 3195, 6074 | 21717605626, 20389345797, 20664907724, 20172632447, 20614224728, 20917035622, 20478809968 | 2, 1, 1, 1, 1, 1, 1 |

All content audits passed and all browsers exited zero. Load rose from
4.6 to 26.4. Median times were 4750 vs 2826 ms. Median instructions were
27,802,208,591 vs 20,614,224,728 with worst observed ratio 1.420. Vox
missed its reference by 67,316 pixels each time. Brave missed by 76,889
in the sixth pair and 76,888 otherwise. Driver exit 1, enclosing script
and guard exit 0. The comparison failed.

The separate instrumented 2× capture ran LibJS generation 1084 with
persistent native caching, zero hits and no JavaScriptCore context.
Subtracting nested thread stages left 6.12 billion instructions in
JavaScript execution and bindings and 2.26 billion in flow layout.
Live GitHub reached generation 1178, 75 modules, zero hits and no
JavaScriptCore context with 36 rows, 54 commit links, latest commit and
README (exit 0). Screenshot smoke passed 8/11, with the same three
differences as above (script and guard exit 1). Local evidence is in
`docs/performance/github-libjs-20261228-0424.json`.

### LibJS position table checks

`193b6e650` avoids resizing on updates at the 75% load limit, reinserts
known distinct keys during growth and clears only the occupied-slot
markers on reuse. The collision test verifies that 12 entries remain
in 16 slots after updating the last key across a wraparound, then grow
to 32 slots on the 13th distinct key. It checks that reuse exposes no
old keys, including when the new entry stores position zero.

V 0.5.3 `b8ab354` with `-memory-limit 10G -enable-globals -cc clang
-cflags -O0 -w -n -nocache` built `libjs/position_table_test.v` under
default GC and `-gc none` and the indexed_properties, property_lookup
and binding_lookup test files under default GC. Compilers, tests and
guards exited zero. The unchanged `v -memory-limit 10G -enable-globals
run tools/libjs_ast_corpus.v --all` matched 99/100 (driver and guard 1).
The same classes.js constructor still lacks uses-this-from-environment.
No preallocation-specific unit run or isolated site speedup claim.

### Production comparison including the table change

Two builds were superseded after inputs changed. The published 33-unit
parallel production build at dirty HEAD `53b8762d8` (inputs
`0972d1d963aac739`, executable `bed224a867877fad`) includes the table
change and intervening paint changes. The same pinned launch-through-PNG
protocol, versions of the comparison tools, Brave, page and references
were used. Host load was 92.1–108.5. The builds and contention differ,
so changes across cohorts cannot be attributed to the table optimization.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4576, 4467, 4427, 4397, 4352, 4410, 4538 | 27921619472, 27791942437, 27924775830, 27926701908, 27811160835, 29145620151, 28278457474 | 1, 1, 1, 1, 1, 0, 1 |
| Brave | 3134, 2716, 2711, 2748, 2740, 2696, 2688 | 21407843749, 20947326582, 19908435758, 20566352353, 20289761599, 20474804671, 20391138636 | 2, 3, 0, 3, 2, 3, 1 |

All 14 processes exited zero with validated content. Vox was slower
in every pair, with medians of 4427 vs 2716 ms and 27,924,775,830 vs
20,474,804,671 observed instructions (worst ratio 1.464). Vox missed by
67,316 pixels throughout and Brave by 76,889 in the fourth pair and
76,888 otherwise. Driver 1, enclosing script and guard 0. No acceptance.

Separate diagnostics confirmed LibJS generation 1104 with persistent
native caching, zero hits and no JavaScriptCore context. Exclusive thread
counts included 5.68 billion instructions in JavaScript execution and
bindings and 2.83 billion in flow layout. Live generation 985 executed
75 modules with zero hits and no JSC context, 36 rows, 54 commit links,
latest commit and README (exit 0). Screenshot smoke again passed 8/11
with unchanged differences (script and guard 1). Local receipts are in
`docs/performance/github-libjs-20261228-0432.json`.

### 2026-12-28 exact LibJS matches for optional literal suffixes

An instrumented GitHub capture on `bed224a867877fad` reached LibJS
generation 1146, no JavaScriptCore context and zero native cache hits.
`VOX_LIBJS_FUNCTION_PROFILE=self` counted 3467 entries into the router's
rS function, which includes a replacement using `\/*\*?$`.
`VOX_LIBJS_NATIVE_FUNCTION_PROFILE=1` counted 34,050 replace calls
across the page. Inclusive samples overlap.

`35d710a18` returns the span already proved by the reverse scan for
a single end-anchored sequence of optional literal runs. Every term
can match empty and there are no subcaptures. Other suffix plans still
use the VM. `VOX_LIBJS_DIRECT_OPTIONAL_SUFFIX=0` keeps the reverse scan
and restores VM verification.

Guarded V 0.5.3 `b8ab354` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache` on regex_suffix_start_test.v
and regexp_replace_test.v under default GC and `-gc none`. Both
switch settings passed for each build (compilers, tests and guards 0).
Differential checks include overlapping runs, lazy quantifiers, offsets
beyond the input, partial output slots and untouched trailing slots.
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
and guard exited 1 with the known classes.js constructor annotation
uses-this-from-environment missing. The other 99 fixtures matched.

An isolated `-prod -gc none` probe executed 3600 matches per fresh
process over eight synthetic route strings with the router pattern.
Across seven alternating pairs with input and executable pins, all
checksums were 47250 and all exits zero. Control thread instructions
were 4797533, 4760831, 4755784, 4755791, 4755791, 4755667, 4755784.
Direct counts were 386493, 386493, 386502, 386494, 386502, 386493,
386501. Median work fell 91.9% (4,755,791 to 386,494) for matching
alone. The probe excludes compilation, replacement and browser work.

The leased `-prod` 33-unit parallel build at dirty HEAD `35d710a18`
(inputs `dadb7949d242918f`, executable `846e18d394bb9bed`) used the
same pinned replay and references as above. Diagnostic traces reached
3592 optional suffix scans on the direct path and 3438 on the control.
Explicit LibJS ran generations 1140 and 1133 with persistent native
caching, zero native hits and no JavaScriptCore context.

Seven unprofiled alternating pairs via `measure_load_parallelism.py`
measured fresh launches through 2× hydrated document PNG with the
same readiness selector. All 14 exited zero and produced identical PNGs.

| Optional suffix | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Direct | 3319, 3366, 3345, 3278, 3370, 3345, 3404 | 28337671827, 28862879708, 28847029784, 28638768267, 28956108397, 28820863540, 28767803371 |
| Control | 3285, 3394, 3229, 3323, 3271, 3270, 3280 | 28638422271, 28713280866, 28490548598, 28694595973, 28618479033, 28597186145, 28740957972 |

The direct path lost five pairs. Median elapsed rose from 3280 to
3345 ms and observed instructions from 28,638,422,271 to 28,820,863,540.
Load ranged from 68.9 to 73.6. Candidate five replayed two additional
requests for the Vinix screenshot and redirect (161 vs 159). Variation
and contention leave attribution uncertain. The result does not justify
enabling the direct path by default.

The separate comparison used the direct build with Brave 159.1.101.67
(`d69e1b728d5b6412`, framework `ebc3bdf41591312c`) on manifest
`d420582bd13144bc`. `github_hydrated_render.py --vox-js-engine libjs
--repeat 7` alternated fresh launches through 1024×768 1× hydrated
PNG with a one-second settle, scripts enabled, original-origin replay,
private profiles and HTTP caches and retained OS caches. Vox includes
audit and teardown. Brave ends at CDP PNG delivery. Sampled process-tree
instructions are lower bounds excluding GPU and outside services.
The binary, library, tool, page and reference hashes were checked throughout.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4500, 4298, 4340, 5004, 4726, 4277, 4622 | 27853666210, 27812826492, 27901872969, 28027274938, 27952042918, 28029209103, 27981173475 | 1, 1, 1, 1, 0, 1, 1 |
| Brave | 2907, 2789, 2657, 2651, 2751, 2754, 2661 | 20692002445, 20336646085, 20238369268, 20916149589, 20881715931, 20622464655, 20057894670 | 3, 1, 2, 2, 2, 2, 2 |

Load ranged from 71.4 to 92.9. Vox lost all seven pairs. Medians were
4500 vs 2751 ms and 27,952,042,918 vs 20,622,464,655 instructions
(worst observed ratio 1.397). All browsers exited zero with valid
content. Vox missed its reference by 67,316 pixels throughout. Brave
missed by 76,889 in pairs four and six and 76,888 otherwise. Driver 1,
enclosing measurement script and guard 0. No acceptance credit.

Live GitHub ran LibJS generation 1047 with 75 modules, zero native
hits and no JSC context. The page had 36 rows, 54 commit links, latest
commit and README (exit 0). Smoke and guard exited 1 with the same
three failures as above (8/11 passed). Local evidence is in
`docs/performance/github-libjs-20261228-0526.json`.

The final default restores VM verification. Set
`VOX_LIBJS_DIRECT_OPTIONAL_SUFFIX=1` to opt in. The two focused suites
passed again under both GC modes with the variable unset and set to 1
(all builds, tests and guards 0). The exact AST comparison again exited
1 on classes.js alone. The browser numbers above describe the experiment
and its same-binary control. No separate post-restoration cohort was run.

### 2026-12-28 fresh layout decision experiment

With no earlier layout to reuse, the first pass recorded fresh
decisions for boxes whose descendants already defaulted to fresh.
An initial instrumented replay on `846e18d394bb9bed` counted 5,043
calls with no reuse source. `66be4794c` skips those reuse checks and
map writes while the decision map is empty. The geometry records
and first-call bookkeeping are still needed by subsequent passes.

The leased experimental build at dirty HEAD `5ee34bedb` used 33 parallel
production C units, inputs `2a0d47559b035d94`, executable `51e428f5236db7eb`.
The archive, tool, browser and native library hashes and both reference
PNGs were pinned and checked. Separate diagnostic runs with
`VOX_VERIFY_INCREMENTAL_LAYOUT=1` each reported seven comparisons with
zero mismatches. Both retained 1,066 first-pass geometry records, with
0 vs 1,066 decision entries. First-pass geometry took 1,205,757,538 vs
1,207,147,207 thread instructions including instrumentation. LibJS
executed generations 1107 and 1119 with persistent native caching,
no native hits and no JavaScriptCore context.

`measure_load_parallelism.py --js-engine libjs --repeat 7 --windowed
--screenshot-scale 2 --control-env VOX_SKIP_FRESH_LAYOUT_DECISIONS=0`
alternated fresh launches through hydrated PNG. Every browser exited zero
and all 14 unprofiled PNGs matched each other exactly.

| Fresh layout | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Skip | 3306, 3455, 3559, 3523, 3588, 4103, 3904 | 28732876975, 28657942513, 28770832216, 28721609057, 28730016334, 29540878374, 28962674455 |
| Control | 3416, 3366, 4275, 3347, 3549, 4396, 3341 | 28905666716, 29055239046, 29029465087, 28421879635, 29745977182, 29330144230, 28623814301 |

The experiment won three of seven elapsed pairs. Median observed
instructions fell from 29,029,465,087 to 28,732,876,975, but median
elapsed rose from 3416 to 3559 ms. Load ranged from 75.2 to 82.1
on 18 CPUs. Replays served 159 or 161 requests. These data do not
establish a page speedup.

The experimental build ran `github_hydrated_render.py --vox-js-engine
libjs --repeat 7` against Brave 159.1.101.67 (`d69e1b728d5b6412`,
framework `ebc3bdf41591312c`) on manifest `d420582bd13144bc`.
Seven alternating pairs used original-origin replay, enabled author
scripts, fresh private profiles and HTTP caches, retained OS caches
and one second settle. Elapsed covers launch through 1024×768 1×
document PNG including Vox audit and teardown, ending at Brave CDP
delivery. Process-tree instructions are observed lower bounds excluding
GPU and external services.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4233, 4329, 4390, 4413, 4314, 4317, 4307 | 27265813025, 27675733267, 27867019454, 27629569986, 27690779877, 27670177161, 27678808769 | 1, 1, 1, 1, 1, 0, 1 |
| Brave | 3235, 2813, 2552, 2681, 2956, 2647, 2562 | 20873886161, 20340214081, 20340749443, 20406617775, 20227860340, 20513720309, 20325950600 | 2, 1, 1, 2, 3, 1, 2 |

Median elapsed was 4317 vs 2681 ms with Vox slower in every pair.
Median instructions were 27,675,733,267 vs 20,340,749,443, worst
observed ratio 1.378. Load ranged from 79.2 to 86.7. All content
audits passed with zero browser exits. Vox missed its reference by
67,316 pixels and Brave by 76,888 pixels throughout. Driver 1,
enclosing script and guard 0. No acceptance.

Live GitHub executed LibJS generation 1005 with 75 modules, zero
native hits and no JSC context. It showed 36 rows, latest commit,
README and 55 commit links (exit 0). Screenshot smoke passed 8/11,
with the same inline-node, ordered-list and text-decorations failures
(script and guard 1). Local evidence is in
`docs/performance/github-libjs-20261228-0553.json`.

The final default keeps the prior behavior. Set
`VOX_SKIP_FRESH_LAYOUT_DECISIONS=1` to opt in. The measurements
describe the experimental binary and its control. The restored
default was verified in focused tests only.

Guarded V 0.5.3 `b8ab354` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache` for
`layout/relayout_decision_storage_test.v` under default GC,
`-gc none` and `-prealloc -gc none`, plus
`layout/incremental_retained_caches_test.v` under default GC.
Both settings passed before and after restoring the default
(compilers, tests and guards exited zero). The storage test now
supplies a prior state to exercise growth and checks separately
that a fresh pass still records geometry.

### LibJS short attribute selectors on 28 December 2026

The compact JavaScript cache in `670853db3` was withdrawn in
`0f7973893`. LibJS took the native DOM path for 27,504 matches in
both diagnostic launches. A separate trace counted 25,407 short
tag matches among 50,148 matches. The cache receives no performance
credit. Its cross-engine regression test remains. An initial LibJS
fixture failed before running scripts because Performance needed
settings. Binding a navigation document fixed the test.

The first cohort used local production inputs at `1c0ca1b00`
(dirty, input digest `3d27143facfe2ba4`, executable `c06817055fa36fd0`,
33 parallel C units). LibJS generations were 1096 and 1127. The
2× control set `VOX_CACHE_TAG_SELECTORS=0`. Median elapsed was
3391 vs 3520 ms, with identical captures. The separate 1× comparison
took 4565 vs 2801 ms, median observed instructions 27,807,202,697 vs
20,445,701,025 and worst observed ratio 1.440. Loads spanned 68.0–83.4.
All 14 content checks passed. Vox differed by 67,316 pixels, Brave by
76,888 or 76,889. Live LibJS generation 1012 loaded 75 modules, 36 rows
and 54 commit links. The first SVG command passed the same-size image
test then exited 1 because nested references need full paths.

| Selector cache | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Cache | 3472, 3303, 3309, 3519, 3391, 3440, 3360 | 29080172855, 28818867812, 28810475259, 28691465674, 28692707075, 28750701967, 28784790421 |
| Control | 3425, 3274, 3544, 3569, 3470, 3602, 3520 | 28847948717, 28792229294, 28882952922, 28916781745, 28837443032, 28931162281, 29427487609 |

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5208, 4565, 5132, 4265, 4240, 4805, 4223 | 27973869012, 27886373021, 29124607540, 27735196677, 27602060944, 27781475518, 27807202697 | 1, 1, 1, 0, 0, 1, 1 |
| Brave | 2962, 2801, 2602, 2754, 2761, 2953, 2969 | 20822460177, 20445701025, 20313142795, 20631922638, 20223857084, 20682296856, 20375310917 | 1, 2, 3, 1, 1, 1, 1 |

The second cohort used `793211b27` (dirty, inputs `ff94929fdd710c90`,
executable `d99fb7eafa31fd24`, 33 parallel C units). The LibJS DOM
binding recognizes a restricted, fully checked ASCII attribute suffix
on a short tag query. It only rejects impossible subjects. Possible
hits, unsupported selectors and syntax errors still go through CSS.
With `VOX_LIBJS_TRACE_SHORT_LOOKUPS=1`, the probe recorded 15,241
attribute misses for matches and 15,228 for querySelector, versus
zero with `VOX_LIBJS_SHORT_ATTRIBUTE_QUERIES=0`. LibJS executed
generations 1232 and 1165. All probes used persistent caching,
with zero native cache hits and no JavaScriptCore context.

Both cohorts ran fresh alternating pairs on 18 CPUs with
`measure_load_parallelism.py --js-engine libjs --repeat 7 --windowed
--screenshot-scale 2` and the indicated `--control-env` setting,
from launch through hydrated PNG without extra settle. The second
cohort's fast path won two elapsed pairs. Median instructions fell
from 28,811,093,359 to 28,772,073,332 while median elapsed rose from
3428 to 3478 ms. Load spanned 101–113. All 14 PNGs matched each other
(SHA-256 prefix `1b08c427c7736ec4`).

| Attribute rejection | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 3657, 3537, 3478, 3543, 3460, 3329, 3273 | 29624151858, 28772073332, 28721135024, 29041728461, 28922561406, 28489605440, 28732000208 |
| Control | 3724, 3464, 3455, 3324, 3428, 3261, 3373 | 28854963916, 28842018971, 28762917894, 28764896179, 28844169477, 28811093359, 28771560887 |

A separate Vox comparison on the same pinned binary added
`--screenshot-scale 1 --settle-seconds 1` in place of the 2× setting.
Five of seven elapsed pairs improved. Medians were 4419 vs 4537 ms
and 28,668,494,636 vs 29,100,315,017 instructions. Load spanned
87–91. All 14 images matched each other (`3d2974a6d4`). The fast
path remains enabled. Variation and the opposite elapsed direction
at 2× leave the overall page speedup unresolved.

| Attribute rejection | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 4419, 5364, 4296, 4314, 4247, 5035, 4907 | 28706243704, 28415285045, 28621051631, 28770232255, 28668494636, 28734740222, 28627500269 |
| Control | 4537, 5910, 4300, 4288, 5867, 5124, 4381 | 29484271605, 30536610950, 28631105080, 28543194085, 29485987787, 29100315017, 28750659834 |

Both browser comparisons used `github_hydrated_render.py
--vox-js-engine libjs --repeat 7` on original-origin replay
`d420582bd13144bc` with Brave 159.1.101.67 (`d69e1b728d5b6412`,
framework `ebc3bdf41591312c`). Seven alternating pairs used fresh
private profiles and HTTP caches, retained OS caches, enabled scripts
and one second settle. Timing starts at process launch and includes
window setup and encoded 1024×768 document PNG at 1×, through audit
and teardown on Vox and CDP delivery on Brave. Process-tree instruction
counts are observed lower bounds, excluding external services and GPU
work. The tables include missing final samples. Executables, libraries,
inputs and references were hash checked.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4525, 4451, 4443, 5147, 4432, 5014, 5755 | 27963410024, 27822145090, 27854755870, 28223676195, 27755019728, 28085545739, 29379142252 | 1, 0, 0, 1, 1, 0, 1 |
| Brave | 3012, 2643, 2695, 2895, 2768, 2923, 3449 | 20861209252, 20149098841, 20465272612, 20502410691, 20482284624, 20571509043, 20578647158 | 3, 2, 2, 2, 2, 1, 1 |

Vox lost all seven pairs. Median elapsed was 4525 vs 2895 ms and
median instructions 27,963,410,024 vs 20,502,410,691. Worst observed
ratio was 1.458. Load spanned 81.0–92.4. All content audits passed.
Vox differed from `b0d22ce1f8ab25c9` by 67,316 pixels and Brave from
`803c35a688c539cd` by 76,888 throughout. Neither cohort qualifies.
Browser exits were zero, both comparison drivers exited 1 on references,
and both enclosing scripts and guards exited zero. Live GitHub ran
LibJS generation 1013 with 75 modules, 36 rows, 54 commit links,
README and latest commit present, no native errors or JavaScriptCore
context. Live checks and Vox A/B drivers exited zero.

Guarded V 0.5.3 `b8ab354` with `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache` compiled
`compact/selector_matches_test.v` and
`libjsdom/element_selectors_test.v` under default GC and `-gc none`.
Both switch settings passed each suite after fixture setup was fixed
(compiler, test and guard exits zero, 3 GiB runtime guards).
No LibJS parser, compiler or native cache code changed.
`compare_screenshots.sh` passed all ten SVG references using full
paths for nested inputs, including image source replacement, gradient
and pattern updates and both paint-server collisions (exit/guard 0).
Both smoke runs passed 8/11 with inline-node, ordered-list and
text-decorations still failing (exit/guard 1). Local receipts are
`docs/performance/github-libjs-20261228-0636.json` and
`docs/performance/github-libjs-20261228-0707.json`.

### Longer LibJS DOM selector keys on 28 December 2026

`bb845f357` raises the selector copy limit from 63 to 127 ASCII
bytes. Registry lookups keep their 64-byte buffer. A longer selector
still needs a complete valid suffix before an absent tag can reject
it. A separate `VOX_LIBJS_TRACE_SHORT_LOOKUPS=1` replay counted
1,122 additional attribute matches rejected and 1,100 additional
querySelector misses. The control rejected no extended keys.
LibJS ran generations 1168 and 1125 with persistent cache enabled,
no native hits and no JavaScriptCore context.

The shared production build included the change at dirty head
`50f2dc847`, inputs `f4f5ea2a18019285`, executable `360a21026d6d8ac7`,
33 parallel C units. Both settings shared the new stack buffer.
`measure_load_parallelism.py --js-engine libjs --windowed --repeat 7
--control-env VOX_LIBJS_EXTENDED_SELECTOR_KEYS=0` alternated fresh
launches through hydrated PNG. With `--screenshot-scale 2` and zero
extra settle, medians were 3435 vs 3554 ms and 28,687,552,237 vs
28,851,884,317 instructions. Three elapsed pairs improved.

| Extended keys | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 3338, 3429, 4172, 3390, 3570, 3632, 3435 | 28675697708, 28687552237, 28915318030, 28680658028, 28743796053, 28731554937, 28603250627 |
| Control | 3309, 3554, 3775, 4205, 3382, 3485, 3568 | 28851884317, 29783643598, 28877275390, 29684549880, 28648647329, 28681053696, 28704049499 |

With `--screenshot-scale 1 --settle-seconds 1`, medians were
4848 vs 4947 ms and 28,798,647,477 vs 29,473,757,840 instructions.
Five elapsed pairs improved. All captures matched within each scale.
Load spanned roughly 101–169 on 18 CPUs. The inconsistent paired
results and host contention leave the timing benefit uncertain.

| Extended keys | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 4391, 4893, 4368, 4897, 5598, 4848, 4786 | 28662443443, 30012891500, 28741064563, 30224940268, 28798647477, 28716272397, 29644965896 |
| Control | 4947, 4378, 4564, 5259, 4645, 5899, 6485 | 28757172413, 28466175726, 30429760564, 28788619316, 29473757840, 29664023664, 30270482094 |

`github_hydrated_render.py --vox-js-engine libjs --repeat 7` used
Brave 159.1.101.67 (`d69e1b728d5b6412`, framework `ebc3bdf41591312c`),
original-origin replay `d420582bd13144bc`, enabled scripts, fresh
private profiles and HTTP caches, retained OS caches and one second
settle. Executable, library, tool and fixture hashes were checked.
The seven alternating pairs include startup, window setup and
1024×768 1× encoded document PNG, ending after Vox audit and teardown
or at Brave CDP delivery. Process-tree instruction counts are observed
lower bounds excluding GPU and outside services.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4583, 4417, 4505, 4405, 5376, 7006, 4349 | 27805609398, 27780265709, 27906766315, 27912381995, 28043954897, 30850665179, 29175333183 | 0, 0, 1, 1, 0, 1, 1 |
| Brave | 2954, 2705, 2760, 2749, 3096, 2819, 2768 | 20482674907, 20394951129, 20697512403, 20409962857, 20582314257, 20076861180, 20380223652 | 1, 3, 2, 1, 0, 3, 1 |

Vox lost all seven pairs. Median elapsed was 4505 vs 2768 ms and
median observed instructions 27,912,381,995 vs 20,409,962,857.
Worst observed ratio was 1.537. Load ranged from 142.4 to 158.4.
Content checks passed. Every Vox capture differed from reference
`b0d22ce1f8ab25c9` by 67,316 pixels and every Brave capture from
`803c35a688c539cd` by 76,888. No acceptance. Browser exits were zero,
comparison driver 1, Vox A/B drivers and enclosing guard 0.
The live check exited zero with LibJS generation 1024, 75 modules,
36 rows, 54 commit links, README and latest commit, no native errors
and no JavaScriptCore context.

Guarded V 0.5.3 `b8ab354` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache` on
`libjs/utf16_ascii_storage_test.v` and `libjsdom/element_selectors_test.v`
under default GC and `-gc none`. Both switch settings passed
(compiler, test and guard exits zero, 3 GiB runtime guards).
`v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v --all`
passed 99/100 (exit and guard 1). The existing classes.js Animal
constructor mismatch lacks uses-this-from-environment.
`compare_screenshots.sh` passed ten SVG checks (exit and guard 0).
Smoke passed 8/11, with inline-node, ordered-list and text-decorations
still failing (exit and guard 1). Local evidence is in
`docs/performance/github-libjs-20261228-0730.json`.

### Rejected direct namespace binding reads on 28 December 2026

`ed15a619d` read initialized live bindings without entering the native
getter. `40b8b740d` restored the implementation and retained the stack
limit and live alias test. All timings below describe the experiment.
The pinned parallel production build used 33 C units at dirty head
`ed15a619d`, inputs `046099df9827b4f7`, executable `b756718e8ac3a3cf`.
Separate `VOX_LIBJS_TRACE_NAMESPACE_GETTERS=1` probes recorded 17,668
direct values versus 18,402 getter calls in the control. LibJS executed
generations 1118 and 1101 with persistent caching, zero native cache
hits and no JavaScriptCore context.

`measure_load_parallelism.py --js-engine libjs --windowed --repeat 7
--control-env VOX_LIBJS_DIRECT_NAMESPACE_VALUES=0` alternated fresh
launches through hydrated PNG. At 2× without extra settle the experiment
lost six pairs. Median elapsed rose from 3258 to 3358 ms and observed
instructions from 28,699,289,100 to 28,723,176,446.

| Namespace values | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Direct | 3355, 3358, 3412, 3283, 3324, 3382, 3439 | 28899460501, 28787379828, 28656740972, 28713253037, 28756377133, 28591947538, 28723176446 |
| Control | 3263, 3163, 3518, 3247, 3258, 3194, 3349 | 28669034017, 28360693919, 29367269035, 28355288981, 28699289100, 28745974222, 28877826596 |

At 1× with one second settle it won five pairs but median elapsed
rose from 4388 to 4903 ms and instructions from 28,623,713,885 to
28,804,611,485. All 28 captures were identical within each scale.
Load ranged from about 77 to 102 on 18 CPUs. The results do not
establish a speedup. These comparisons isolate the read switch,
with the expanded property record present in both variants.

| Namespace values | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Direct | 4185, 4670, 6798, 4903, 6090, 5213, 4277 | 28229830273, 28634001496, 29919729609, 28804611485, 30355020509, 28839174802, 28529960295 |
| Control | 4388, 4359, 6955, 5667, 7162, 4341, 4313 | 28615337519, 28491345889, 30442641115, 29037059872, 31208719450, 28560422431, 28623713885 |

`github_hydrated_render.py --vox-js-engine libjs --repeat 7` used
Brave 159.1.101.67 (`d69e1b728d5b6412`, framework `ebc3bdf41591312c`),
original-origin replay `d420582bd13144bc`, enabled scripts, fresh
private profiles and HTTP caches, retained OS caches and one second
settle. Binary, library, fixture and tool hashes were checked.
Seven alternating pairs included startup, window setup and encoded
1024×768 1× document PNG through Vox audit and teardown or Brave
CDP delivery. Observed process-tree instructions are lower bounds
excluding GPU and outside services.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4140, 4259, 4293, 4177, 4282, 4217, 4202 | 27776843815, 27882084404, 27536145287, 28526979884, 27925743209, 27831443236, 27910159387 | 1, 1, 1, 0, 0, 0, 0 |
| Brave | 3470, 2860, 2862, 2688, 2761, 2818, 2963 | 19887242349, 19726663142, 19629380682, 19630968253, 19635528171, 19557597864, 19436628713 | 3, 4, 3, 2, 2, 3, 0 |

Vox lost all seven pairs. Medians were 4217 vs 2860 ms and
27,882,084,404 vs 19,630,968,253 instructions, worst observed ratio
1.468. Load ranged from 85.9 to 94.0. All content audits passed.
Vox differed from reference `b0d22ce1f8ab25c9` by 67,316 pixels and
Brave from `803c35a688c539cd` by 76,881–76,889. No acceptance.
Browser exits were zero, comparison driver 1, Vox A/B drivers and
enclosing guard 0. Live GitHub exited zero with LibJS generation
1062, 75 modules, 36 rows, 54 commit links, README and latest commit,
no native errors or JavaScriptCore context.

Guarded V 0.5.3 `b8ab354` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache` on `libjs/module_graph_test.v`.
Initial null and implicit optional pointer returns failed compilation
(exit 1). Explicit conversion compiled. Both experimental settings
and both restored getter settings passed with default GC, `-gc none`
and `-prealloc -gc none` (compiler, test and guard exits zero, 3 GiB
runtime guards). The restored implementation received focused checks
only. `v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v
--all` passed 99/100 (exit and guard 1), with the known missing
uses-this-from-environment annotation on the classes.js Animal constructor.
`compare_screenshots.sh` passed ten SVG checks (exit and guard 0).
Smoke passed 8/11 with inline-node, ordered-list and text-decorations
still failing (exit and guard 1). Local receipts are in
`docs/performance/github-libjs-20261228-0757.json`.

### Direct whitespace scans on 28 December 2026

An inline-run diagnostic reached 13,000 runs. Both the chunk and
discarded-indentation checks copied their input with V string.bytes().
`6636d350b` tested direct byte iteration against that copy. In the
production probe, 34,340 nonempty scans avoided temporary arrays
(152,047 bytes of payload, 16,098 indentation checks). The control
made 35,302 copies totaling 156,091 bytes. Separate diagnostics with
`VOX_TRACE_WHITESPACE_SCAN=1` recorded LibJS generations 1106 and 1127,
persistent cache enabled, no native hits and no JavaScriptCore context.
The leased build at dirty head `27bc523bf` included the experiment
(inputs `f145cbf739027c35`, executable `cfcf39965502976d`, 33 parallel
production C units).

`measure_load_parallelism.py --js-engine libjs --windowed --repeat 7
--control-env VOX_DIRECT_WHITESPACE_SCAN=0` alternated fresh launches
through hydrated document PNG. At 2× without extra settle, direct
iteration won three pairs. Medians were 3274 vs 3265 ms and
28,752,347,541 vs 28,730,827,112 instructions.

| Whitespace scan | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Direct | 3305, 3352, 3283, 3262, 3243, 3274, 3183 | 28781338738, 28765441103, 28752347541, 28492220376, 28692296806, 28765964609, 28413156913 |
| Control | 3292, 3427, 3226, 3216, 3265, 3171, 3334 | 28730827112, 29515338206, 28438607717, 28610903620, 28747752853, 28684104882, 28747203247 |

At 1× with one second settle it won four pairs. Medians were 4331
vs 4261 ms and 28,745,885,261 vs 28,603,330,731 instructions.
All 28 captures matched within scale. Load ranged from approximately
87 to 115 on 18 CPUs. Both elapsed medians regressed. The final
implementation in `1ff6b255a` keeps allocation-free iteration with
the two original predicates and removes the shared branch, environment
switch and diagnostics. No page speedup is established.

| Whitespace scan | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Direct | 4419, 4331, 4344, 4179, 4332, 4222, 4155 | 29865195828, 29698504204, 30018306592, 28452271608, 28745885261, 28597789418, 28270940861 |
| Control | 4926, 4650, 4336, 4261, 4211, 4256, 4148 | 28703171778, 28482393593, 28639293321, 28480555148, 28603330731, 28615333715, 28510051683 |

Browser comparisons used `github_hydrated_render.py --vox-js-engine
libjs --repeat 7` with Brave 159.1.101.67 (`d69e1b728d5b6412`,
framework `ebc3bdf41591312c`), original-origin replay
`d420582bd13144bc`, enabled scripts, fresh private profiles and HTTP
caches, retained OS caches and one second settle. Executable, library,
fixture and tool hashes were checked. Alternating launches included
startup, window setup and encoded 1024×768 1× document PNG through
audit and teardown on Vox and CDP delivery on Brave. Observed
process-tree instructions are lower bounds excluding GPU and external
services.

The experimental build lost all pairs. Medians were 4364 vs 2981 ms
and 27,883,093,762 vs 19,550,006,563 instructions, worst observed
ratio 1.598. Load ranged from 86.9 to 100.9. Vox missed its reference
by 67,316 pixels throughout and Brave by 76,880–76,909. Live GitHub
ran LibJS generation 1030 with 75 modules, 36 rows and 54 commit links.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4268, 6815, 6658, 4359, 4364, 4268, 4432 | 27892441255, 30823372519, 29024308491, 27771164356, 27883093762, 27748382583, 27778631958 | 0, 0, 1, 1, 0, 1, 0 |
| Brave | 2805, 3050, 3358, 3134, 2800, 2981, 2785 | 19767129081, 19798161618, 19620652842, 19400208543, 19284888863, 19369451344, 19550006563 | 3, 4, 3, 3, 3, 3, 2 |

The final shared production build included `1ff6b255a` at dirty head
`f0c792471` (inputs `61acf9cb38ad65b9`, executable `0379cdb274d66bec`,
33 parallel C units). It also included unrelated changes including
Metal blur interpolation. The two builds cannot isolate the cleanup.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4476, 4401, 4254, 4240, 4171, 4485, 4289 | 27776663071, 27723703083, 27714759734, 27780675235, 27658581261, 27816031140, 27697914845 | 0, 0, 1, 1, 1, 1, 1 |
| Brave | 3144, 2779, 3003, 2673, 2864, 2991, 4142 | 20232143553, 19607200757, 19852094214, 19202699097, 19486002464, 19535553680, 19623479301 | 3, 2, 3, 2, 2, 3, 1 |

Vox lost all seven final pairs. Medians were 4289 vs 2991 ms and
27,723,703,083 vs 19,607,200,757 instructions. Worst observed ratio
was 1.449. Load ranged from 126.8 to 147.1. Vox missed its reference
(`b0d22ce1f8ab25c9`) by 67,316 pixels throughout and Brave
(`803c35a688c539cd`) by 76,880–76,889. All content audits passed.
Neither cohort qualifies. Browser exits were zero, comparison drivers
1, Vox A/B drivers and enclosing guards 0. Final live LibJS generation
991 loaded 75 modules, 36 rows, 54 commit links, README and latest
commit. Both live checks exited zero without JavaScriptCore context,
native errors or native cache hits.

Guarded V 0.5.3 `b8ab354` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache`. Both settings passed
`layout/text_node_chunks_test.v` with default GC and `-gc none`.
`layout/inline_measurement_layout_test.v` initially failed compilation
on three unchecked map reads (exit 1). `07287f634` added explicit
missing-entry failures. Both settings passed with default GC.
Both suites passed again after cleanup under default GC. Successful
compiler, runtime and guard exits were zero with 3 GiB runtime limits.
On the experimental binary `compare_screenshots.sh` passed ten SVG
checks (exit and guard 0). Smoke passed 8/11 with inline-node,
ordered-list and text-decorations still failing (exit and guard 1).
Local receipts are `docs/performance/github-libjs-20261228-0818.json`
and `docs/performance/github-libjs-20261228-0818-clean.json`.

### Direct pseudo-element buckets on 28 December 2026

`48ce2385d` records which target indexes contain a rule in the
corresponding pseudo-element bucket. A matching abstract target can
answer the candidate query immediately. Selector matching, generated
content and chained-target fallback still run as before. The production
worker picked up the edit before commit on dirty `088d02111`, inputs
`9ddeb31b9d2aec54`, executable `1cf4b9b3519b417b`, 33 parallel production
C units. The separate `VOX_TRACE_PSEUDO_BUCKET_BITS=1` replay counted
5,880 shortcuts each for before and after, 5,878 for selection and
270 for marker. Candidate and control executed LibJS (generations
1115 and 1180) without a JavaScriptCore context. Native compilation was
enabled with fresh caches and zero native hits. The candidate still
had 5,359 pending executables at audit.

`measure_load_parallelism.py --js-engine libjs --windowed --repeat 7
--control-env VOX_DIRECT_PSEUDO_BUCKET_BITS=0` alternated fresh launches
through hydrated PNG. At 2× with no extra settle the shortcut won four
pairs with medians 3279 vs 3306 ms and 28,725,654,658 vs 28,677,103,361
observed instructions.

| Pseudo bucket bits | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 3275, 3247, 3308, 3279, 3250, 4160, 4765 | 28611544073, 28725654658, 28700761559, 28903954989, 28639147548, 29082069555, 28851484601 |
| Control | 3195, 3292, 3415, 3260, 3306, 4367, 3452 | 28645310476, 28637184285, 28677103361, 28756685516, 28756615557, 29930947808, 28504906610 |

At 1× with one second settle it won three pairs with medians 4329 vs
4266 ms and 29,599,617,351 vs 28,568,359,893 instructions. Both settings
gave identical PNGs within each scale. The timing direction reversed
and both instruction medians increased. Host load ranged from 96 to
125 on 18 CPUs across the runs. The shortcut avoids bucket lookups
but these trials establish no page speedup.

| Pseudo bucket bits | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 4303, 4290, 4376, 5679, 4245, 4374, 4329 | 28355796723, 28500889042, 29908426981, 29984481450, 28619772171, 29643411079, 29599617351 |
| Control | 5001, 4262, 4227, 4512, 4247, 4266, 4475 | 28580893000, 28215673046, 28460930703, 28568359893, 28640791343, 28484524340, 28603524595 |

`github_hydrated_render.py --vox-js-engine libjs --repeat 7` used
original-origin replay `d420582bd13144bc`, scripts enabled, fresh
profiles and HTTP caches, retained OS caches and one second settle.
Pinned Brave 159.1.101.67 (`d69e1b728d5b6412`, framework
`ebc3bdf41591312c`), Vox, native libraries, fixtures and tools were
checked by hash. Alternating fresh launches included startup and window
setup through encoded 1024×768 1× document PNG, including audit and
teardown for Vox and ending at CDP delivery for Brave. Process-tree
counts are observed lower bounds with missing samples, excluding GPU
and outside services.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4576, 4376, 6857, 5890, 4262, 4341, 4311 | 27828808946, 27988948164, 29087937965, 27773817763, 27727057152, 27781210218, 27719108029 | 1, 0, 1, 1, 1, 1, 1 |
| Brave | 3090, 3357, 3637, 4546, 3063, 3009, 2792 | 19305165238, 19800639331, 19389174237, 20023372984, 20045293467, 19529697602, 19369157484 | 2, 0, 2, 0, 2, 1, 3 |

Vox lost all seven pairs. Medians were 4376 vs 3090 ms and
27,781,210,218 vs 19,529,697,602 observed instructions. Highest Vox
over lowest Brave was 1.507 for observed counts. All content checks
passed. Vox missed its pinned reference (`b0d22ce1f8ab25c9`) by
67,316 pixels every time and Brave (`803c35a688c539cd`) by
76,880–76,909. No pair qualifies. Browser exits, A/B drivers and
measurement guard were zero. The comparison driver exited 1. A
separate live check exited zero with LibJS generation 1057, 75 modules,
36 rows, 57 commit links, README and latest commit, no JavaScriptCore
context and zero native hits.

Guarded V 0.5.3 `b8ab354` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache`. An initial compile exited 1 on
two unwrapped options. After correction, both settings passed
`css/pseudo_subject_rule_index_test.v` with default GC and `-gc none`
and `css/pseudo_candidate_direct_test.v` and
`css/generated_pseudo_content_candidates_test.v` with default GC.
Compiler, runtime and guard exits were zero with 3 GiB runtime limits.
`compare_screenshots.sh` passed all ten SVG checks (exit and guard 0)
and 8/11 smoke cases (exit and guard 1). Inline-node, ordered-list and
text-decorations still failed. The local receipt is
`docs/performance/github-libjs-20261228-0859.json`.

### Withdrawn LibJS strict identity shortcut on 28 December 2026

`0559df48d` checked object and symbol identity before reading the
second cell tag. A separate traced GitHub replay recorded 60,913
shortcuts versus zero in control. Both ran LibJS (generations 1121
and 1132), with cold native caches, no native hits and no JavaScriptCore
context. The shared production build had dirty verified head `0559df48d`, input
hash `b7f70ee4610b67be`, executable `6f600e321121821c`, 33 parallel C units.

`measure_load_parallelism.py --js-engine libjs --windowed --repeat 7
--control-env VOX_LIBJS_STRICT_IDENTITY_FIRST=0` alternated fresh launches
to hydrated PNG. At 2× without extra settle the medians were 3401 vs
3325 ms and 29,057,213,225 vs 28,729,260,732 observed instructions.

| Strict identity | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 3422, 4653, 3389, 3401, 3299, 3300, 5028 | 29057213225, 29435558709, 28745063612, 29116596646, 28855254544, 28678282622, 30350419536 |
| Control | 3280, 3485, 3309, 3316, 3325, 3391, 3882 | 28611937237, 28753052081, 28804796319, 28691054402, 28616893233, 28922551281, 28729260732 |

At 1× with one second settle the medians were 4856 vs 4507 ms and
29,062,919,532 vs 28,699,856,787 instructions. PNGs were identical
within each scale. Both cohorts lost five pairs. Load averages of
97–116 on 18 CPUs and control times up to 5966 ms limit attribution.
`6071c5ff4` restored the original implementation and kept the mixed
cell comparison test.

| Strict identity | Elapsed ms | Observed instructions |
| --- | --- | --- |
| Fast | 4413, 4398, 4578, 6015, 6854, 4856, 5960 | 28982438359, 29522372161, 28511107318, 30140170467, 29689021797, 28875631123, 29062919532 |
| Control | 4352, 4316, 4507, 4917, 4408, 5150, 5966 | 29835909550, 29209810186, 28624583382, 28629427088, 28215985405, 29012872594, 28699856787 |

The browser comparison used the preceding section's
`github_hydrated_render.py --vox-js-engine libjs --repeat 7`
protocol and pinned Brave, references and archive. Alternating fresh
private launches included startup, window setup, enabled scripts,
original-origin replay, one second settle and 1024×768 1× document PNG
through audit and teardown for Vox and CDP delivery for Brave. OS
caches remained warm. Hashes were checked throughout. Process-tree
counts are lower bounds excluding GPU and external services.

The experiment lost every pair with medians of 4790 vs 2658 ms and
27,814,112,814 vs 20,363,230,788 observed instructions. Highest Vox
over lowest Brave was 1.448 for observed counts. Vox missed its
reference by 67,316 pixels and Brave by 76,888–76,889. The live check
reported LibJS generation 996, 75 modules, 36 rows and 55 commit links.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 4938, 5800, 4938, 4243, 4136, 4790, 4020 | 27710555217, 28027013188, 27828329765, 27509046184, 27814112814, 29204537448, 27597352369 | 1, 1, 0, 1, 0, 1, 1 |
| Brave | 2979, 2656, 3194, 2658, 2569, 2915, 2537 | 21026619955, 20270631530, 20594312040, 20363230788, 20357287745, 20829705955, 20163135081 | 1, 3, 4, 2, 2, 1, 2 |


V 0.5.3 `b8ab354` used `-memory-limit 10G -enable-globals -cc clang
-cflags -O0 -w -n -nocache` for `libjs/inline_pure_ops_test.v` and
`libjs/value_operations_test.v`. Both settings passed under default
GC and `-gc none`. The inline suite also passed in both configurations
after withdrawal. Compiler, test and guard exits were zero, with a
3 GiB runtime limit. The experimental browser passed all ten SVG
checks (exit 0) and eight of eleven smoke checks (exit 1). Inline-node,
ordered-list and text-decorations failed. All fourteen browser exits
were zero and all content audits passed. The comparison exited 1
and the enclosing guard exited 0. Local evidence is in
`docs/performance/github-libjs-20261228-0929.json`.

On 29 December, a separate replay of the same executable with
`VOX_LIBJS_STRICT_IDENTITY_FIRST=0 VOX_DOCUMENT_LAYOUT_DIAGNOSTICS=1
VOX_INCREMENTAL_LAYOUT_DIAGNOSTICS=1` reproduced the 2× PNG
(`1b08c427c7736ec4`). The synchronous offsetWidth read rebuilt the
tree twice. The first pass had 4,893 lookups without prior geometry,
including 654 td and 646 svg.octicon lookups. The second had 15.
The missing boxes had no matching entry even when diagnostics searched
all committed pages. These counts include repeated attempts on the
same box. Searching those pages adds diagnostic work, so this run
does not supply timing or instruction evidence.

### Previous layout lookup on 29 December 2026

Line box comparison and measurement storage used a separate search
for a box under its current and previous indices. They now share
`committed_values_lookup`, which uses a fixed pair of indices and
checks node identity before returning a slot. The search still
rejects subtree measurements and missing previous states.

With V 0.5.3 `b8ab354` and the same compiler flags as above,
`layout/committed_values_lookup_test.v` under `-prealloc -gc none`
measured 49,143 bytes of arena growth for 1,024 reindexed lookups
before the change (compile 0, test and guard 1) and zero afterwards
(compile, test and guards 0). This measures allocation in the focused
test only. The separate guarded `v -memory-limit 10G -enable-globals
run tools/libjs_ast_corpus.v --all` returned 1 with 99 of 100 passing
and the existing `classes.js` mismatch.

The same suite also passed with default GC. All candidate compilers,
tests and guards exited zero. The local layout trace is
`docs/performance/github-libjs-20261229-origins.json`.

### GitHub comparisons after the rollback on 29 December 2026

Both cohorts include `6071c5ff4` and `b95c4dcdb` and other changes on
master. They measure the full builds under the same seven-pair protocol
above. Neither isolates the line box change. The builds used the same
archive, reference images, Brave executable and framework hashes.

The 33-unit parallel build at verified head `03efd30d5`
used executable `b6dc1e612b8ac841` and build inputs
`e03bbbef44f6d352`. Load ranged from 90.0 to 111.8
on 18 CPUs. All seven Vox audits reported LibJS execution
(generations 1119–1179) with no JavaScriptCore context.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 5791, 5976, 6663, 5843, 6238, 6066, 6131 | 28659013888, 28164659509, 28125950928, 28006921200, 28491784032, 28307510026, 28324072060 | 0, 1, 0, 0, 1, 0, 0 |
| Brave | 3892, 3087, 3576, 3070, 3132, 3201, 3133 | 23032650884, 19610246179, 21934841804, 20793452427, 21242526486, 21468417634, 21409274247 | 4, 1, 2, 1, 2, 2, 1 |

Median launch through capture was 6066 ms for Vox and
3133 ms for Brave. Median observed instructions were
28,307,510,026 and 21,409,274,247. Highest Vox over lowest Brave was
2.170 for time and 1.461 for observed counts.

All fourteen content checks passed, and all browsers exited zero. Vox
missed its reference by 67,316 pixels each time. Brave missed by 76,888,
76,888, 76,889, 172,379, 76,888, 449,589 and 76,888 pixels. The
comparison failed and the enclosing guard exited zero. The separate
live check reported LibJS generation 1001, 75 modules, 36 rows,
57 commit links, README and latest commit, zero native hits and no
JavaScriptCore context. Local evidence is in
`docs/performance/github-libjs-20261228-0929-clean.json`.

#### Subsequent production build under heavy contention

All seven Brave captures triggered the teardown watchdog and exited
2. Vox exited zero in all seven trials. These measurements are invalid
for acceptance. Every attempt is included below.

The 33-unit parallel build at verified head `2fa151d6c`
used executable `1a1a6b9ad7ff45cd` and build inputs
`244836c354b2db31`. Load ranged from 238.4 to 402.0
on 18 CPUs. All seven Vox audits reported LibJS execution
(generations 1308–1436) with no JavaScriptCore context.

| Browser | Elapsed ms | Observed instructions | Missing final samples |
| --- | --- | --- | --- |
| Vox | 13022, 13158, 15364, 13503, 13272, 12190, 11711 | 32114623142, 31025801461, 31125661567, 30764392510, 31768229366, 30359208761, 30199512968 | 0, 0, 1, 0, 1, 0, 0 |
| Brave | 22808, 6568, 8594, 7153, 54904, 5524, 48271 | 20078982963, 20657120440, 21495572986, 20814317834, 20513837966, 20631959859, 21834577701 | 2, 1, 1, 0, 3, 1, 2 |

Median launch through capture was 13158 ms for Vox and
8594 ms for Brave. Median observed instructions were
31,025,801,461 and 20,657,120,440. Highest Vox over lowest Brave was
2.781 for time and 1.599 for observed counts.

All fourteen content checks passed. The comparison exited 1.
The live run exited zero with 75 LibJS modules, generation 1134,
36 rows, 54 commit links, README and latest commit, no JavaScriptCore
context, zero native hits and no reported native errors.
Vox missed its reference by 67,316 pixels each time and Brave by
76,855–76,889. The measurement and analysis guards exited zero.
Local receipts are `docs/performance/github-libjs-20261229-1335.json`
and `docs/performance/github-libjs-20261229-lookups.json`.
Neither comparison establishes a speedup or meets the GitHub target.

### Positional CSS attribute filtering on 29 December 2026

`0fadec945` tested the first and last byte pairs at the positions
required by prefix, suffix, exact and hyphen-separated selectors.
The pre-existing filter had already excluded every candidate the new
check rejected in the GitHub trace. With
`VOX_TRACE_POSITIONAL_ATTRIBUTE_PAIRS=1` the diagnostic counted zero
additional rejections. Both probes executed LibJS (generations 1100
and 1143) with zero native cache hits and no JavaScriptCore context.

The guarded `measure_load_parallelism.py --windowed --js-engine libjs
--screenshot-scale 1 --settle-seconds 1 --repeat 7 --control-env
VOX_POSITIONAL_ATTRIBUTE_PAIRS=0` comparison alternated fresh launches
on production executable `e318b30c00d15720`. All fourteen hydrated
captures had the same PNG hash (`3d2974a6d4a3f7a6`) and zero exits.

| Filter | Launch through PNG ms | Observed instructions |
| --- | --- | --- |
| Positional | 5672, 5141, 7952, 7134, 5395, 5526, 5871 | 29438437002, 28449267233, 30075675858, 30492893107, 28877031272, 28421690947, 29431410970 |
| Control | 5542, 5131, 5811, 5327, 5795, 6261, 4936 | 28401279099, 28175072053, 28611608672, 28524089517, 28256343612, 28872306390, 28190675424 |

The candidate lost five pairs. Median times were 5672 vs 5542 ms,
median instructions 29,431,410,970 vs 28,401,279,099. Load varied
from 156.7 to 164.8 on 18 CPUs. There is no evidence of a gain.
`fe9b4a5ab` withdrew the change and kept the new differential cases.

V 0.5.3 `b8ab354` compiled `css/attribute_bucket_byte_pairs_test.v` with
`-memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
under default GC, `-gc none` and `-prealloc -gc none`. Both experimental
settings and both restored selector paths (cached and live) passed
in each configuration. Compiler, test and guard exits were zero,
with 3 GiB runtime limits. The experimental build passed ten SVG
checks (exit and guard 0) and 8/11 smoke checks (exit and guard 1).
Inline-node, ordered-list and text-decorations still failed.

#### Experimental build against Brave

Both browser comparisons used the same original-origin replay
`d420582bd13144bc` and per-engine references as above, with
`github_hydrated_render.py --vox-js-engine libjs --repeat 7`, fresh
private profiles and HTTP caches, warm OS caches, scripts enabled,
1024×768 at 1× and a one-second settle. Hashes were checked throughout.
Each launch includes startup and window setup through document PNG,
including Vox audit and teardown and ending at Brave CDP delivery.
Observed process-tree counts are lower bounds excluding GPU and
outside services.

Verified head `347eccdc1`, inputs
`339d9c3d5db8978e`, executable
`e318b30c00d15720`, 33 parallel C units.
Load ranged from 103.3 to 187.2 on 18 CPUs.
All fourteen content checks passed. Vox ran LibJS (generations
1130–1217) without a JavaScriptCore context.

| Browser | Elapsed ms | Observed instructions | Missing final samples | Exits |
| --- | --- | --- | --- | --- |
| Vox | 5444, 5643, 5952, 6896, 5400, 5192, 6837 | 27881733890, 29162921549, 28481182602, 28048032521, 28595482521, 27791459286, 28083715877 | 1, 1, 0, 0, 0, 1, 0 | 0, 0, 0, 0, 0, 0, 0 |
| Brave | 60588, 60359, 8945, 13245, 10076, 3734, 3908 | 21039641218, 20360904838, 19867038884, 20259128953, 20502692378, 19379195236, 20031940852 | 2, 0, 2, 2, 2, 1, 3 | 2, 0, 0, 0, 0, 0, 2 |

Median times were 5643 ms for Vox and 10076 ms for Brave.
Median observed instructions were 28,083,715,877 and 20,259,128,953.
Highest Vox over lowest Brave was 1.847 for time and
1.505 for observed instructions.

Two Brave watchdog exits, two captures over 60 seconds and pixel
failures preclude speed credit. Vox differed by 67,316 pixels each
time and Brave by 76,880–76,888. The live check reported 75 modules,
36 rows, 54 commit links, README and latest commit with LibJS
generation 1051, zero native hits and no JavaScriptCore context.
Comparison exit 1, live and enclosing guard exits 0. Local receipt
`docs/performance/github-libjs-20261229-1351.json`.

#### Restored build against Brave

Verified head `38684affa`, inputs
`4e314c1c3ed0dd08`, executable
`81f75557822d41c3`, 33 parallel C units.
Load ranged from 78.2 to 104.3 on 18 CPUs.
All fourteen content checks passed. Vox ran LibJS (generations
1109–1218) without a JavaScriptCore context.

| Browser | Elapsed ms | Observed instructions | Missing final samples | Exits |
| --- | --- | --- | --- | --- |
| Vox | 6342, 5546, 5189, 5693, 5346, 5347, 6457 | 28183517052, 29270253750, 27483995824, 27600467501, 27828759920, 28101943540, 28287755770 | 0, 1, 1, 1, 1, 0, 0 | 0, 0, 0, 0, 0, 0, 0 |
| Brave | 4654, 5717, 11673, 7087, 10316, 17992, 8717 | 20199024692, 19811337458, 20741500786, 20023573628, 20363790264, 21071350995, 19804240575 | 1, 2, 2, 3, 1, 2, 1 | 0, 0, 0, 0, 0, 0, 0 |

Median times were 5546 ms for Vox and 8717 ms for Brave.
Median observed instructions were 28,101,943,540 and 20,199,024,692.
Highest Vox over lowest Brave was 1.387 for time and
1.478 for observed instructions.

Vox finished first in six pairs, but the slowest Vox capture exceeded
the fastest Brave capture. Brave varied from 4654 to 17992 ms, with
3649–17316 ms between navigation and capture. This breakdown only
locates the variation within Brave. We use full launch times for
the comparison. Host contention, the earlier contrary results and
the absence of a retained CSS optimization prevent attributing the
lower median to this work. The build also includes Metal blur changes.

All exits were clean, but Vox missed its reference by 67,316 pixels
and Brave by 76,880–76,881. The comparison exited 1. The separate live
run (exit 0) had LibJS generation 1057, 75 modules, 36 rows, 54 commit
links, README and latest commit, zero native hits and no JavaScriptCore
context. Measurement and analysis guards exited zero. Local receipt
`docs/performance/github-libjs-20261229-1351-restored.json`. The
rendering target remains open.

### Direct pseudo-element ancestry on 29 December 2026

The GitHub stylesheet has rules for all elements' `::before` and
`::after`. After `ac8d1bc72`, a top-down style update could walk each
element's candidate buckets a second time to prove that all candidate
selectors lacked matching ancestors. The GitHub probe recorded zero
such rejections. `fedaa7e69` records when a rule in the direct bucket
has a single compound and targets the requested pseudo. That rule
always survives the ancestor check. Content checks, full selector
matching and invalidation still apply.

Guarded V 0.5.3 `b8ab354` used `-memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache`. Both settings passed
`css/pseudo_subject_rule_index_test.v` with default GC and `-gc none`
and `css/pseudo_recompute_inventory_test.v` with default GC. These
include removal of the universal rule, a class-only subject and live
ancestor changes. Compiler, runtime and guard exits were zero with
3 GiB runtime limits.

Each build used the preceding section's archive, pinned Brave and
references. `measure_load_parallelism.py --js-engine libjs --windowed
--repeat 7 --screenshot-scale 1 --settle-seconds 1` alternated control
and candidate in fresh processes through hydrated PNG. Separately,
`github_hydrated_render.py --vox-js-engine libjs --repeat 7` alternated
Vox and Brave from launch through 1024×768 1× document PNG with a
one-second settle. This includes startup and window setup, Vox audit
and teardown, and Brave CDP delivery. Profiles and HTTP caches were
fresh, OS caches retained, scripts enabled and hashes verified. Polled
instruction counts are lower bounds excluding GPU and outside services.

#### Baseline with generated ancestor filtering

Control set `VOX_RETAIN_GENERATED_ANCESTOR_WALK=1`. Median candidate
and control times were 5997 and 5810 ms. LibJS probes reported
generations 1232 and 1138 with zero native hits and no JavaScriptCore
context.

Verified head `ac8d1bc72`, inputs
`32f7531d75df1b68`, executable
`12e07478e979f5a7`, 33 parallel C units.
Load ranged from 118.3 to 155.8 on 18 CPUs.
All fourteen browser content checks passed. Vox ran LibJS (generations
1128–1279) without a JavaScriptCore context.

| Trial | Elapsed ms | Observed instructions | Missing final samples | Exits |
| --- | --- | --- | --- | --- |
| Candidate | 5997, 6680, 5420, 6032, 5048, 5833, 7604 | 28942316400, 29800541227, 28017373244, 28562928081, 28261881529, 28746381430, 28150393762 | — | 0, 0, 0, 0, 0, 0, 0 |
| Control | 4933, 5810, 5667, 5566, 6202, 6327, 6584 | 28039295763, 28415685801, 28130052947, 28499062416, 28536079964, 29040509654, 29749401244 | — | 0, 0, 0, 0, 0, 0, 0 |
| Vox | 5622, 6889, 7200, 7202, 5520, 6496, 5393 | 28306883432, 29233126349, 28693770961, 28198038893, 27923225868, 28692523500, 27693715349 | 1, 1, 1, 0, 0, 0, 1 | 0, 0, 0, 0, 0, 0, 0 |
| Brave | 4430, 4810, 10688, 3971, 7076, 5237, 4851 | 19508081205, 19423497822, 20109823139, 19001191135, 19347702248, 19680970992, 19522257189 | 0, 0, 1, 2, 2, 3, 3 | 0, 2, 0, 0, 2, 0, 0 |

Median times were 6496 ms for Vox and 4851 ms for Brave.
Median observed instructions were 28,306,883,432 and 19,508,081,205.
Highest Vox over lowest Brave was 1.814 for time and
1.538 for observed instructions.

Brave hit two teardown watchdogs. Both references failed, with
67,316 different Vox pixels and 76,880–76,889 for Brave. The live check
reported generation 1051, 75 modules, 36 rows and 54 commit links.

In pair zero, the Vox navigation controls gained shading and the lower
divider moved up one pixel. Comparing the sidebar rectangle (720,240)
to (1010,766), exclusive end, against the reference one pixel lower
reduced differences from 15,221 to 1,437. The same offset increased
Brave differences from 18,857 to 25,533. This diagnostic explains
part of Vox's mismatch only. All gates retain unmodified coordinates.

#### Direct bucket shortcut

Control set `VOX_SKIP_PROVEN_PSEUDO_ANCESTRY=0`. Separate traces with
`VOX_TRACE_PROVEN_PSEUDO_ANCESTRY=1` counted 5,888 skips each for
before and after, zero in control. Both ran LibJS (generations 1122
and 1110) with zero native hits and no JavaScriptCore context. All
28 Vox-only 1× captures across both builds had PNG hash prefix
`3d2974a6d4a3f7a6`. Median process CPU fell from 5412 to 5034 ms
and median observed instructions from 28,558,173,137 to 28,407,840,691.
Elapsed time rose from 5977 to 6276 ms, with two candidate wins in
seven pairs. This does not establish a page speedup.

Verified head `c2061a9ad`, inputs
`39144480848db353`, executable
`2840fc130582ce3d`, 33 parallel C units.
Load ranged from 84.9 to 151.6 on 18 CPUs.
All fourteen browser content checks passed. Vox ran LibJS (generations
1123–1209) without a JavaScriptCore context.

| Trial | Elapsed ms | Observed instructions | Missing final samples | Exits |
| --- | --- | --- | --- | --- |
| Candidate | 6515, 5645, 6347, 5333, 6588, 6232, 6276 | 28025460333, 28550961653, 28168261802, 28017965551, 28407840691, 28650655969, 29286687848 | — | 0, 0, 0, 0, 0, 0, 0 |
| Control | 5897, 5937, 6275, 6438, 5977, 5682, 6009 | 28246063616, 29328220397, 29592504639, 28511099244, 29371283179, 28370531087, 28558173137 | — | 0, 0, 0, 0, 0, 0, 0 |
| Vox | 5425, 7848, 6370, 5361, 5422, 6621, 5844 | 27754935489, 29084607119, 28481247046, 27832612686, 28128032334, 28312157708, 28206631568 | 1, 1, 1, 0, 0, 0, 1 | 0, 0, 0, 0, 0, 0, 0 |
| Brave | 3827, 8277, 25186, 5556, 24830, 11215, 8362 | 19309231056, 20331140586, 19935081773, 19100769437, 20131010472, 20394214108, 19970814630 | 2, 3, 1, 3, 1, 3, 2 | 0, 0, 0, 2, 0, 0, 0 |

Median times were 5844 ms for Vox and 8362 ms for Brave.
Median observed instructions were 28,206,631,568 and 19,970,814,630.
Highest Vox over lowest Brave was 2.051 for time and
1.523 for observed instructions.

Vox finished first in six pairs. One Brave process exited 2 after the
teardown watchdog fired. Vox missed its reference by 67,316 pixels
and Brave by 76,880–76,889. Neither cohort qualifies. Both comparison
drivers exited 1, both live checks and enclosing guards exited zero.
The second live check reported LibJS generation 1020, 75 modules,
36 rows, 54 commit links, README and latest commit. Both live checks
had zero native hits and no JavaScriptCore context. All ten SVG checks
passed (guard and driver 0). The smoke suite passed 8/11 (guard and
driver 1), with inline-node, ordered-list and text-decorations still
failing. Local receipts are `docs/performance/github-libjs-20261229-1500.json`
and `docs/performance/github-libjs-20261229-1500-new.json`.

#### Separate 2× diagnostic

A changed executable stopped the first preflight before launch (guard
1). The new 33-unit parallel executable `f330dc6735bb26e4`, verified
head `5ab852fbc`, was pinned for both arms. A diagnostic recorded
8,560 bypasses, LibJS generation 1177, zero native hits and no
JavaScriptCore context. With `--screenshot-scale 2` and no extra settle,
all fourteen PNGs matched each other. Browser, driver and guard exits
were zero. Load ranged from about 55 to 64 on 18 CPUs.

| Filter | Launch through PNG ms | Observed instructions |
| --- | --- | --- |
| Shortcut | 3804, 4885, 4974, 5354, 5519, 3889, 5004 | 28157127791, 28901311418, 28960075496, 28288066563, 28757367237, 28072946132, 28579272510 |
| Control | 4265, 4776, 4883, 6112, 6245, 6218, 5754 | 28551774061, 28741394280, 27872754818, 28559283598, 29724672794, 29385569693, 29010678419 |

The shortcut won five pairs. Median elapsed time fell from 5754 to
4974 ms and observed instructions from 28,741,394,280 to 28,579,272,510,
while median process CPU rose from 5038 to 5153 ms. Retained the
shortcut because it removes redundant walks and both scales used
fewer median instructions. The mixed timings and host contention leave
the speed effect uncertain. The Brave target remains open.

### Checking live declarations before generated pseudo selectors (2026-12-29)

Commit `763f4dfe8` checks whether a rule can set `content` or `all`
before testing its selector during generated pseudo creation. CSSOM
mutations are read on every visit. Unknown declarations stay eligible.
Under V 0.5.3 b8ab354, the generated_pseudo_content_candidates tests
passed with default GC and `-gc none`, and pseudo_recompute_inventory
passed with default GC. Each guarded compile used
`v -memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
with the repository module path. Each 3 GiB runtime guard ran both
`VOX_GENERATED_DECLARATION_FIRST=1` and `=0`. All exited zero.

The shared production receipt recorded a dirty checkout at that head,
input hash `6127de30533cdc3c`, 33 parallel C units and executable
`3d9d23dfd1e8476f`. Pinned AVIF, launch, deflate and bulk libraries
began `1e1c57aa`, `e22a7baf`, `d85c2787` and `0de14410`.
Brave 159.1.101.67 executable and framework began `d69e1b728d5b6412`
and `ebc3bdf41591312c`. Used the same frozen replay `d420582bd13144bc`
and unchanged Vox and Brave references `b0d22ce1f8ab25c9` and
`803c35a688c539cd`. Fresh private profiles and HTTP caches, retained OS
caches, scripts enabled, 1024 × 768 at 1× with one second to settle.
Separate LibJS diagnostics recorded 31,716 early skips and zero in
control, generations 1192 and 1207, zero native hits and no JSC context.

`tools/measure_load_parallelism.py --js-engine libjs --windowed --screenshot-scale 1 --settle-seconds 1 --repeat 7 --control-env VOX_GENERATED_DECLARATION_FIRST=0`
gave identical PNGs across both settings.

| Order | Launch to PNG ms | Observed instructions | Process CPU ms |
| --- | --- | --- | --- |
| candidate | 5773, 7804, 7625, 6151, 5540, 4461, 4949 | 29004000279, 28718046583, 29196536195, 28433887892, 28216355128, 28131482186, 28103859426 | 4275, 4929, 4429, 4309, 4170, 4102, 4110 |
| control | 7721, 7878, 8572, 8311, 4493, 4460, 4707 | 29165365766, 28937578198, 29614316406, 29973985041, 28123590664, 27908781773, 28177789259 | 4632, 4625, 4806, 5001, 4102, 4079, 4105 |

The new order won four pairs. Median elapsed time fell from 7721 to
5773 ms, process CPU from 4625 to 4275 ms and observed instructions
from 28,937,578,198 to 28,433,887,892. Load ranged from 98 to 131 on
18 CPUs. The last three pairs all favored the control as load fell.
Retained the change for the reduced selector work, with uncertain
impact on page time.

`tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7 --timeout 180`
measured fresh launch through document PNG including startup and setup.
Vox includes audit and teardown. Brave ends at CDP delivery before audit
and teardown. Process-tree instruction samples are lower bounds excluding
GPU and external services. Missing final samples affect both engines.

| Engine | Launch to capture ms | Observed instructions | Missing final samples | Exit |
| --- | --- | --- | --- | --- |
| vox | 4383, 4427, 5088, 4173, 4304, 4242, 5220 | 27842991759, 27643645022, 27806613884, 27562119745, 27357269130, 27746880494, 28511470284 | 1, 1, 0, 1, 1, 0, 1 | 0, 0, 0, 0, 0, 0, 0 |
| brave | 4481, 7043, 7345, 4117, 3256, 7253, 4308 | 19275273346, 20230059263, 20094137203, 19290080383, 20233721017, 20170166871, 19979032853 | 2, 2, 2, 2, 1, 1, 1 | 2, 2, 0, 2, 0, 2, 2 |

Vox finished first in four pairs with median 4383 ms against 4481 ms.
Median observed instructions were 27,746,880,494 against 20,094,137,203.
Highest Vox over lowest Brave was 1.603 for time and 1.479 for observed
instructions. Load ranged from 107 to 119. All 14 content audits passed,
and all seven Vox audits showed LibJS execution without a JSC context.
Vox differed by 67,316 pixels and Brave by 76,880–76,909 pixels from
their respective references. Five Brave teardown watchdogs fired.
The comparison driver exited 1. The diagnostic and A/B drivers, Vox
processes, live check and wrapping shell exited zero. The outer guard
exited 125 for remaining children with peak sampled RSS 1,395,867,648
bytes. Neither the A/B timings nor the browser comparison qualify for
a performance claim.

Live GitHub reported 36 rows, 54 commit links, README and latest commit
with LibJS generation 1127, 75 modules, zero native cache hits, no JSC
context and zero reported errors. All ten SVG checks passed (guard and
driver 0). The smoke suite passed 8/11 (guard and driver 1) with the same
inline-node, ordered-list and text-decorations failures. Local receipt
`docs/performance/github-libjs-20261229-1531.json` retains commands,
pins and trial records.

### Pseudo-element custom property cleanup (2026-12-29)

Failed pseudo creation already clears custom properties in
`compute_style_impl`. Commit `c48643e10` skips the duplicate clear in
recomputation while preserving cleanup on candidate misses. The new
regression toggles both paths twice. V 0.5.3 b8ab354 passed
`pseudo_recompute_inventory` under default GC and `-gc none` and
`generated_pseudo_content_candidates` under default GC. Used guarded
`v -memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
with the repository module path and guarded 3 GiB runtime checks with
`VOX_SINGLE_PSEUDO_CLEAR=1` and `=0`. All exited zero.

Production receipt at that head recorded a dirty checkout, input hash
`b51e5fda1a140e2f`, 33 parallel C units and executable `0c1bf36cc22a71b2`.
Native dependencies, Brave, references and replay hashes match the
preceding declaration-order trial. Same fresh private profiles and HTTP
caches, retained OS caches, scripts on, 1024 × 768 at 1× with one second
to settle. Separate diagnostics counted 11,949 skips and zero in control.

Used `tools/measure_load_parallelism.py --js-engine libjs --windowed --screenshot-scale 1 --settle-seconds 1 --repeat 7 --control-env VOX_SINGLE_PSEUDO_CLEAR=0`.

| Setting | Launch to PNG ms | Observed instructions | Process CPU ms |
| --- | --- | --- | --- |
| candidate | 5567, 5375, 5774, 7536, 7036, 5732, 5353 | 28288115239, 28379190347, 28222836017, 29464261208, 28634173978, 28317396376, 28345394268 | 5191, 5195, 4883, 5007, 5361, 4520, 4465 |
| control | 6202, 6113, 5723, 6740, 5530, 6204, 6002 | 29855955685, 28649440187, 27974650793, 28528132607, 28394521162, 28453072060, 29646986927 | 5587, 5535, 5112, 5114, 5413, 4833, 5084 |

LibJS generations 1206 and 1200 showed no JSC context or native hits.
The default won four pairs with median 5732 ms versus 6113 ms, process
CPU 5007 versus 5114 ms and observed instructions 28,345,394,268 versus
28,528,132,607. All 14 PNGs matched. Load ranged from 100 to 163 on
18 CPUs. Keeping the redundant cleanup out of the default path is
reasonable, though these trials cannot isolate a page speedup.

`tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7 --timeout 180`
measured fresh launch through PNG with startup and window setup, including
audit and teardown on Vox and ending at CDP delivery before audit and
teardown on Brave. Process-tree instruction samples are lower bounds for
both engines and exclude GPU and external services.

| Engine | Launch to capture ms | Observed instructions | Missing final samples | Exit |
| --- | --- | --- | --- | --- |
| vox | 5907, 5821, 5602, 6566, 6317, 6049, 5934 | 27836356157, 27896619218, 28720988884, 27891885848, 28210410194, 27974953935, 27741379370 | 1, 0, 1, 1, 1, 0, 1 | 0, 0, 0, 0, 0, 0, 0 |
| brave | 4115, 4318, 18571, 5550, 8495, 12008, 4544 | 19653438524, 19153077612, 20695534057, 19618533956, 19596535097, 20596727032, 19936212615 | 3, 1, 1, 1, 2, 2, 3 | 0, 0, 0, 0, 0, 0, 0 |

Vox won three pairs. Median capture took 5934 ms against Brave's
5550 ms, with 27,896,619,218 versus 19,653,438,524 median observed
instructions. Highest Vox over lowest Brave was 1.596 for time and
1.500 for observed instructions. Load ranged from 81 to 152. All 14
content audits passed and all processes exited cleanly. The seven Vox
audits confirmed LibJS execution without JSC. The comparison exited 1
because both pixel references failed and Vox was slower. Other drivers
and the enclosing memory guard exited zero.

Vox differed by 67,316 pixels from its reference and Brave by
76,880–76,889. In pair zero the directory top border moved from y=310
in the Vox reference to y=309, matching the Brave reference. Across
the entire width from y=237 through 767 Vox matched the archived Brave
RGB pixels exactly. The remaining 4,544 differences against that other
reference were all above y=237. Current Brave's table separators at
x=200 and y=309, 362, 403 and 444 were RGB (210,217,223) against the
archived (209,217,224). These diagnostic comparisons leave both gates
unchanged.

Live GitHub had LibJS generation 1069, 75 modules, five native cache
hits, no JSC context, zero reported errors, 36 rows, 54 commit links,
README and latest commit. All ten SVG checks passed (driver and guard
0). Smoke passed 8/11 (driver and guard 1), retaining the inline-node,
ordered-list and text-decorations failures. Local evidence is in
`docs/performance/github-libjs-20261229-1602.json`.

### Short text shaping contexts (2026-12-29)

Commit `2e9ef07bc` rejects empty and single-chunk inputs before
retrieving rendered text and preparing script segments. A shared run
requires at least two chunks. The regression checks empty and single
Cyrillic chunks before testing full-run hyphen kerning. V 0.5.3 b8ab354
passed `chromium_context_shaping` under default GC and `-gc none` and
`chromium_inline_shaping_context` under default GC. Used guarded
`v -memory-limit 10G -enable-globals -cc clang -cflags -O0 -w -n -nocache`
with the repository module path. All builds and 3 GiB runtime guards
exited zero with `VOX_SKIP_SHORT_SHAPING_CONTEXT=1` and `=0`.

The production receipt at that head recorded a dirty checkout, input
hash `c6beb443756d3bf2`, parallel C and executable `5f14990725255eba`.
Native library, Brave, reference and replay pins matched the preceding
trial. Same fresh private profiles and HTTP caches, retained OS caches,
scripts on, 1024 × 768 at 1× with one second to settle. Separate
LibJS diagnostics (generations 1272 and 1252, no JSC context or native
hits) recorded 6,045 skipped single-chunk segment preparations and zero
in control.

`tools/measure_load_parallelism.py --js-engine libjs --windowed --screenshot-scale 1 --settle-seconds 1 --repeat 7 --control-env VOX_SKIP_SHORT_SHAPING_CONTEXT=0`

| Setting | Launch to PNG ms | Observed instructions | Process CPU ms |
| --- | --- | --- | --- |
| candidate | 7623, 7448, 6314, 5422, 4613, 4952, 4737 | 29714712493, 29189487598, 29331398902, 28952444217, 27840066296, 28378104428, 28202616246 | 4548, 4540, 4825, 4368, 4073, 4214, 4093 |
| control | 8402, 8410, 6800, 4886, 5246, 5759, 4339 | 29280717668, 29131952192, 29192428272, 28785353734, 28128005038, 29240574324, 27980777774 | 5087, 4522, 4605, 4261, 4095, 4368, 4070 |

The default won five pairs and all 14 PNGs matched. Median launch
time fell from 5759 to 5422 ms and observed instructions from
29,131,952,192 to 28,952,444,217. Median process CPU was 4368 ms
in both settings. Load varied from 103 to 125 on 18 CPUs. The skipped
work is verified, but the elapsed improvement is uncertain.

`tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7 --timeout 180`
measured fresh launch through PNG including startup and window setup.
Vox includes audit and teardown, Brave ends at CDP delivery before
audit and teardown. Observed process-tree instruction samples are lower
bounds for both engines and exclude GPU and external services.

| Engine | Launch to capture ms | Observed instructions | Missing final samples | Exit |
| --- | --- | --- | --- | --- |
| vox | 4994, 4364, 4278, 4728, 6040, 4767, 5250 | 27658204594, 27655037000, 27701413566, 27477766135, 28118125450, 27620853697, 27883363135 | 1, 0, 1, 1, 1, 1, 0 | 0, 0, 0, 0, 0, 0, 0 |
| brave | 3544, 4529, 4385, 3808, 3162, 11230, 7516 | 19148585076, 19425994669, 19822689871, 19328726026, 18651121971, 19883012816, 19674271166 | 3, 2, 1, 0, 3, 2, 2 | 2, 2, 2, 2, 0, 0, 0 |

Vox won four pairs but its median was 4767 ms against Brave's 4385 ms.
Median observed instructions were 27,658,204,594 and 19,425,994,669.
Highest Vox over lowest Brave was 1.910 for time and 1.508 for observed
instructions. Load ranged from 124 to 147. All content audits passed.
Each Vox audit showed LibJS execution without JSC. Brave teardown
watchdogs fired in the first four pairs. Vox differed from its reference
by 67,316 pixels and Brave by 76,880–76,909. The comparison driver
exited 1. No performance acceptance. The enclosing guard, paired Vox
driver, probes and live check exited zero.

Live GitHub showed LibJS generation 1027 with 75 modules, zero native
cache hits, no JSC context, zero reported errors, 36 rows, 54 commit
links, README and latest commit. All ten SVG checks passed (driver
and guard 0). Smoke passed 8/11 (driver and guard 1) with the same
inline-node, ordered-list and text-decorations failures. Local evidence
is in `docs/performance/github-libjs-20261229-1628.json`.

### In-place shaping chunk comparisons (2026-12-29)

Commit `d0095eb2b` compares a bounded ASCII source range without
allocating a substring. In a UTF-16 source it compares ASCII views
directly against the units when lengths match. Other views keep the
original conversion. Regression tests compare every range of short
ASCII and mixed strings with the materialized result, including embedded
nulls, surrogate boundaries, same-length mismatches and invalid ranges.

V 0.5.3 b8ab354 passed `chromium_context_shaping` with default GC and
`-gc none` and `chromium_inline_shaping_context` with default GC.
Guarded builds used `v -memory-limit 10G -enable-globals -cc clang
-cflags -O0 -w -n -nocache` with the repository module path. All builds
and 3 GiB runtime guards exited zero with `VOX_DIRECT_CHUNK_COMPARE=1`
and `=0`.

An initial probe on executable `668e50f6880a5e50` (LibJS generation
1176) already exercised the change. Two superseded production builds
were never timed. The pinned production executable `6617b4b05e80fe50`
used parallel C, verified head `6393cd4a6`, dirty input hash
`3a48e50213107468`. Native libraries, Brave, references and replay
matched the preceding trial. Same fresh private profiles and HTTP
caches, retained OS caches, scripts on, 1024 × 768 at 1× with one
second to settle. Both candidate diagnostics recorded 66,721 ASCII
comparisons without substring copies and 650 direct comparisons
against UTF-16 units. Control recorded zero. The pinned diagnostics
reported LibJS generations 1137 and 1168. All three probes showed
zero native cache hits and no JSC context.

`tools/measure_load_parallelism.py --js-engine libjs --windowed --screenshot-scale 1 --settle-seconds 1 --repeat 7 --control-env VOX_DIRECT_CHUNK_COMPARE=0`

| Setting | Launch to PNG ms | Observed instructions | Process CPU ms |
| --- | --- | --- | --- |
| candidate | 6426, 5554, 5199, 6426, 5643, 5453, 5516 | 29389717517, 28108820784, 28033303419, 28278562172, 28255916200, 28074470806, 29494029590 | 5045, 5115, 5170, 6269, 5500, 5566, 5757 |
| control | 5603, 6365, 5645, 6148, 5584, 5402, 5242 | 28186238435, 28476827347, 27983674912, 28150552654, 28094275766, 28044281257, 28506589380 | 4651, 4965, 4977, 5239, 5389, 5457, 5497 |

All 14 captures matched. Median elapsed time fell from 5603 to
5554 ms but the candidate lost five pairs. Median process CPU rose
from 5239 to 5500 ms, and median observed instructions rose from
28,150,552,654 to 28,255,916,200. Load ranged from 111 to 146 on
18 CPUs. Kept direct comparison opt-in via `VOX_DIRECT_CHUNK_COMPARE=1`.

The following measurements used the experimental default before that
switch was reversed. The pinned build also included the overflow changes
in `6393cd4a6`. `tools/github_hydrated_render.py --vox-js-engine libjs
--repeat 7 --timeout 180` measured fresh launch through PNG including
startup and window setup. Vox includes audit and teardown, Brave ends
at CDP delivery before audit and teardown. Process-tree instruction
samples are lower bounds for both engines and exclude GPU and external
services.

| Engine | Launch to capture ms | Observed instructions | Missing final samples | Exit |
| --- | --- | --- | --- | --- |
| vox | 6043, 5462, 5552, 5673, 5334, 4937, 5081 | 28300998437, 28235157182, 27996463465, 28353971589, 28321696978, 27767806096, 28303668995 | 0, 0, 0, 0, 0, 1, 0 | 0, 0, 0, 0, 0, 0, 0 |
| brave | 6671, 6916, 7122, 3250, 4366, 6245, 4444 | 19955032676, 19941388828, 20561425751, 19041208906, 19737629430, 19729638066, 20128198562 | 2, 2, 1, 2, 1, 2, 2 | 0, 0, 0, 0, 2, 2, 0 |

Vox won four pairs. Median capture took 5462 ms against Brave's
6245 ms with median observed instructions of 28,300,998,437 against
19,941,388,828. Highest Vox over lowest Brave was 1.859 for time and
1.489 for observed instructions. Load ranged from 81 to 119. All
content audits passed and all seven Vox audits showed LibJS without
JSC. Brave teardown watchdogs fired in pairs 4 and 5 (zero based).
Vox missed its reference by 67,316 pixels and Brave by 76,880–78,614.
The comparison exited 1. These results cannot establish a speed win.
The enclosing guard, probes, live check and A/B driver exited zero.

Live GitHub reported 36 rows, 54 commit links, README and latest commit
with LibJS generation 1112, 75 modules, zero native hits, no JSC context
and zero reported errors. All ten SVG checks passed (driver and guard
0). Smoke passed 8/11 (driver and guard 1) with the same inline-node,
ordered-list and text-decorations failures. Local evidence is in
`docs/performance/github-libjs-20261229-1708.json`.

After restoring the default in `ff64736a2`, the shaping suite passed again
with the switch unset and enabled under default GC and `-gc none`
(all guard and test exits zero). No new browser timing is attributed
to that build.

### LibJS iterator dispatch reuse (2026-12-29)

Commit `a866c0e0c` remembers the native step function after a successful
lookup on an iterator record. A host replacement of the method object's
callable forces fresh dispatch. Replacing the iterator's next property
only affects subsequent acquisitions. The fast path leaves the live
collection, stack and budget checks in place.

Used V 0.5.3 b8ab354 with guarded `v -memory-limit 10G -enable-globals
-cc clang -cflags -O0 -w -n -nocache` and the repository module path.
The initial test compile exited 1 for calling to_boolean on a bool.
After correction, map_intrinsics and iterator passed under default GC
and `-gc none`. map_intrinsics also passed with `-prealloc -gc none`.
Both `VOX_LIBJS_CAPTURE_NATIVE_STEP=1` and `=0` ran under 3 GiB runtime
guards, with zero exits.

Guarded `v -memory-limit 10G -enable-globals run tools/libjs_ast_corpus.v
--all` exited 1 with 7/100 exact against local Ladybird `963d46a829f`.
Those fixtures expect bindings. Vox commit `0c1bdfa67` switched to
syntax-only identifiers following upstream `294a17aa0c3`. A separate
comparison using that revision's Git blobs matched 99/100 identical
inputs. The remaining property-key-arguments dump adds a
`might-need-arguments` annotation. That revision's extra
arrow-this-in-nested-function input was absent locally and untested.
Neither comparison changed the fixtures.

Object creation tests also passed with default GC and no GC. The shared
33-unit parallel production build verified head `a866c0e0c`, dirty input
hash `fee67496c4202d29` and executable `c4b7138ce811e921`. Same library,
Brave, archive and reference pins as the preceding comparison. Fresh
private profiles and HTTP caches, retained OS caches, scripts on,
1024 × 768 at 1× with one second to settle. Separate LibJS diagnostics
showed 47,540 reused steps against zero in control, generations 1197
and 1153, no native cache hits and no JSC context.

`tools/measure_load_parallelism.py --js-engine libjs --windowed --screenshot-scale 1 --settle-seconds 1 --repeat 7 --control-env VOX_LIBJS_CAPTURE_NATIVE_STEP=0`

| Setting | Launch to PNG ms | Observed instructions | Process CPU ms |
| --- | --- | --- | --- |
| candidate | 6701, 7578, 7929, 9859, 9427, 5249, 5872 | 28645800582, 29421171265, 29731856746, 29937854995, 28652618244, 28097000236, 28201807234 | 4350, 4531, 4609, 4996, 4783, 4164, 4262 |
| control | 7587, 7170, 7322, 8938, 6980, 7786, 7789 | 29403549948, 28849447646, 28316733685, 29340672410, 28053956949, 29484352984, 28301875997 | 4595, 4380, 4393, 4702, 4301, 4625, 4467 |

The candidate won three pairs. Median elapsed time was 7578 ms against
7587 ms and median CPU was 4531 ms against 4467 ms. All 14 PNGs matched.
Load ranged from 127 to 154 on 18 CPUs.

`tools/github_hydrated_render.py --vox-js-engine libjs --repeat 7 --timeout 180`
measured fresh launch through document PNG including startup and window
setup. Vox includes audit and teardown. Brave ends at CDP delivery before
audit and teardown. Process-tree instruction observations are lower
bounds for both and exclude GPU and external services.

| Engine | Launch to capture ms | Observed instructions | Missing final samples | Exit |
| --- | --- | --- | --- | --- |
| vox | 8127, 6429, 6466, 6814, 5286, 6818, 6074 | 28508406464, 28413802947, 29062035481, 28431560992, 29346461647, 28608970884, 28677351884 | 1, 1, 1, 1, 1, 0, 0 | 0, 0, 0, 0, 0, 0, 0 |
| brave | 5355, 5532, 3506, 3649, 3136, 3319, 3496 | 20037648749, 19489270579, 20338888362, 20874866709, 21085258715, 21190698897, 20995525084 | 3, 1, 2, 1, 1, 2, 1 | 2, 0, 0, 0, 0, 0, 0 |

Brave won all seven pairs. Median elapsed time was 6466 ms for Vox and
3506 ms for Brave. Median observed instructions were 28,608,970,884 and
20,874,866,709. Highest Vox over lowest Brave was 2.591 for time and
1.506 for observed instructions. Load ranged from 100 to 158. Brave's
first teardown watchdog fired. All content audits passed. Vox missed
its reference by 67,316 pixels and Brave by 76,888. Comparison exit 1,
other measurement drivers and guard 0.

Live GitHub showed generation 1003 with 75 modules, no native hits,
no JSC context, 36 rows, 54 commit links, latest commit and README.
All ten SVG checks passed (driver and guard 0). Smoke passed 8/11
(driver and guard 1) with the same inline-node, ordered-list and
text-decorations failures.

#### Same binary after a host restart

All pins still matched. The following separate measurements retain
the earlier high-load cohort. The 2× diagnostic used the same paired
command with `--screenshot-scale 2 --settle-seconds 0`. A separate
trace recorded 47,515 reused steps, LibJS generation 1154, zero native
cache hits and no JSC context. Load ranged from 9 to 27 at 2× and
31 to 87 in the subsequent 1× run with one second to settle.

| Scale and setting | Launch to PNG ms | Observed instructions | Process CPU ms |
| --- | --- | --- | --- |
| 2× candidate | 3052, 2532, 2622, 2428, 2570, 2418, 2903 | 27998233127, 28072476492, 27774526665, 27779054840, 28259378269, 28190941085, 27374818294 | 3638, 3169, 3214, 3030, 3193, 3029, 3110 |
| 2× control | 2597, 2516, 2419, 2502, 2529, 2429, 2425 | 27742141108, 28554867319, 27808679324, 28424314293, 27924163971, 27674914577, 27950695309 | 3228, 3188, 3076, 3149, 3181, 3044, 3215 |
| 1× candidate | 3810, 4010, 3911, 4402, 4427, 4303, 4596 | 28245525063, 27980009017, 27976111097, 29436686486, 27806002592, 29104774997, 28118758201 | 3537, 3795, 3764, 4482, 4192, 4316, 4177 |
| 1× control | 3643, 3977, 3920, 4026, 4460, 4463, 4387 | 28009546479, 29071385365, 28050080748, 28235368525, 28307095636, 28193917270, 28230221976 | 3407, 3791, 3788, 3913, 4213, 4241, 4150 |

The candidate won two pairs at 2× and three at 1×. Median elapsed
time rose from 2502 to 2570 ms at 2× and from 4026 to 4303 ms at 1×.
Median process CPU fell from 3181 to 3169 ms and rose from 3913 to 4177 ms
respectively. All captures matched within each scale. Removed the cache
and its callable flag after the three inconclusive or slower cohorts.
Kept the two regression tests. The following seven pairs used the
experimental build before removal, with the same launch boundaries.

| Engine | Launch to capture ms | Observed instructions | Missing final samples | Exit |
| --- | --- | --- | --- | --- |
| vox | 5579, 5469, 5629, 5345, 4776, 5068, 5064 | 29435826844, 28407619444, 30127605311, 28264378024, 28161586953, 28202362176, 28256682133 | 1, 1, 1, 0, 1, 1, 1 | 0, 0, 0, 0, 0, 0, 0 |
| brave | 3997, 4158, 3203, 2817, 3285, 3103, 3029 | 21911663728, 20991140447, 20844700315, 20900070308, 21112489636, 20763194917, 20831102029 | 3, 3, 1, 0, 1, 2, 1 | 0, 0, 2, 0, 0, 0, 2 |

Brave won all seven pairs again. Median launch time was 5345 ms for Vox
and 3203 ms for Brave. Median observed instructions were 28,264,378,024
and 20,900,070,308. Highest Vox over lowest Brave was 1.998 for time
and 1.451 for observed instructions. Load had risen to 85–102.
All content audits passed. Vox missed its reference by 67,316 pixels,
Brave by 76,888–76,889. Brave teardown watchdogs fired in pairs 2 and
6 (zero based). Comparison exit 1, other drivers and guard 0. Both
browser cohorts showed LibJS execution without JSC on every Vox audit.
Neither qualifies for a performance claim.

Rollback `c79ecbdd9` restored the prior runtime. Both new tests passed
in map_intrinsics under default GC, no GC and preallocation (guard and
test exits 0). The exact AST rerun had identical per-case results, exit
1. No browser timings above are attributed to the rollback. Local
receipts are `docs/performance/github-libjs-20261229-1744.json` and
`docs/performance/github-libjs-20261229-1744-quiet.json`.

### Tab style lookup and deferred spacing experiment (2026-12-29)

The shared run already incorporates letter and word spacing. The experiment resolved
these again only when a tab stop or an individually shaped chunk needs
them. Both settings read tab size only for preserved tabs. The paired control restores
eager spacing resolution. Both settings use the same tab-size lookup
and shared slice helper, so their difference isolates spacing timing.

V 0.5.3 b8ab354 with guarded `v -memory-limit 10G -enable-globals -cc
clang -cflags -O0 -w -n -nocache` and the repository module path built
inline_spacing_context. The forced-break test initially failed under
both settings (runtime guards 1). The expected width used the node's
first available font, which differed from the tab's selected font.
Using the selected faces for the tab and letter metrics retained exact
width checks. With that correction and a mixed shared-text and tab
regression, both settings passed under default GC and `-gc none`
(compile and 3 GiB runtime guards 0).

The shared 33-unit parallel production build at `e4c2b9046` included
the pending change (dirty input hash `9635a2aa3bdf38d1`, executable
`521de9f3c1f50a05`). Native libraries, Brave, replay and references
matched the preceding comparison. Fresh private profiles and HTTP
caches, retained OS caches, scripts on, 1024 × 768 at 1× with one
second to settle. The diagnostic counted 39,165 chunks emitted before
per-node spacing resolution. Multiple chunks can share one lookup.

`tools/measure_load_parallelism.py --js-engine libjs --windowed --screenshot-scale 1 --settle-seconds 1 --repeat 7 --control-env VOX_LAZY_CHUNK_SPACING=0`

| Setting | Launch to PNG ms | Observed instructions | Process CPU ms |
| --- | --- | --- | --- |
| candidate | 5980, 5177, 5225, 4746, 4877, 4727, 5054 | 29932407404, 28516771837, 28174573523, 28012882183, 28141839938, 28350104774, 28269663874 | 5130, 4524, 4586, 4236, 4291, 4336, 4342 |
| control | 5548, 5340, 4867, 4880, 4725, 4725, 4465 | 29194277036, 28393495487, 28245036840, 28249904484, 27868148152, 28086402501, 27648403345 | 4936, 4577, 4266, 4320, 4215, 4208, 4124 |

The candidate won two pairs. Median elapsed time increased from 4867
to 5054 ms. Median process CPU rose from 4266 to 4342 ms and observed
instructions from 28,245,036,840 to 28,269,663,874. Load ranged from
49 to 89 on 18 CPUs. All 14 PNGs matched. The separate diagnostics
recorded LibJS generations 1231 and 1243 with no JSC context or native
hits. Control showed zero chunks before spacing resolution.

Dropped deferred spacing. Kept the computed-style lookup for tab size
inside the preserved-tab branch. This removes an unconditional ancestor
lookup for ordinary chunks. Both settings included it, so no speed
change can be attributed to that edit.

The following browser comparison used the experimental build before
removing deferred spacing. `tools/github_hydrated_render.py
--vox-js-engine libjs --repeat 7 --timeout 180` measured fresh launch to
PNG including startup and window setup. Vox includes audit and teardown,
Brave ends at CDP delivery before audit and teardown. Process-tree
instruction samples are lower bounds excluding GPU and external services.

| Engine | Launch to capture ms | Observed instructions | Missing final samples | Exit |
| --- | --- | --- | --- | --- |
| vox | 5042, 5538, 5169, 5938, 7007, 5336, 4703 | 28196315284, 28446152658, 28018498906, 28784721421, 28103433947, 28582922440, 27858647202 | 1, 1, 1, 1, 0, 1, 0 | 0, 0, 0, 0, 0, 0, 0 |
| brave | 6149, 6751, 2962, 4098, 34872, 5285, 2943 | 18382080468, 18456711311, 17834993353, 17945062515, 18858548374, 17495262879, 18642255191 | 1, 2, 2, 1, 0, 0, 1 | 0, 0, 0, 0, 2, 0, 0 |

The experimental Vox build won three pairs. Medians were 5336 ms for
Vox and 5285 ms for Brave. Median observed instructions were
28,196,315,284 and 18,382,080,468. Highest Vox over lowest Brave was
2.381 for time and 1.645 for observed instructions. Load ranged from
82 to 100. All 14 content audits passed. The Vox audits confirmed
LibJS execution without JSC. Brave's fifth process exited 2 after a
teardown watchdog. Vox missed its reference by 67,316 pixels and Brave
by 76,880–76,889. Comparison exit 1, other benchmark drivers and guard
0. No performance acceptance.

Live GitHub showed 36 rows, 54 commit links, latest commit and README
with generation 1049, 75 LibJS modules, zero native hits, no JSC
context and zero reported errors. SVG passed 10/10 (driver and guard
0). Smoke passed 8/11 (driver and guard 1), retaining inline-node,
ordered-list and text-decorations failures. Local evidence is in
`docs/performance/github-libjs-20261229-2016.json`.

The retained change in `ef5f0a8b9` passed inline_spacing_context under default
GC and no GC, and chromium_context_shaping under default GC. Two
tab_stop_advances assertions initially failed (runtime guard 1) for the
same first-available font assumption. Computing expected stops with the
selected tab face kept the existing tolerances and passed all four
cases. All final guards and tests exited zero. No browser timing above
measures the final code in isolation.
