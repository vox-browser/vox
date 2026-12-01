# Ladybird inventory: 2026-04-24 through 2026-05-03

## Scope and provenance

This is the next ten-day window immediately preceding the May 4–13 batch. It covers Ladybird committer timestamps from `2026-04-24T00:00:00Z` inclusive to `2026-05-04T00:00:00Z` exclusive. Author dates were not used to assign commits to days.

Vox native source was pinned to [`403ea4138feddf1cd8e315fc258c4e2add218679`](https://github.com/vox-browser/vox/commit/403ea4138feddf1cd8e315fc258c4e2add218679), the head of [PR #86](https://github.com/vox-browser/vox/pull/86) and base of this stacked batch. The inventory contains **349 distinct upstream commits** and **2,139 changed-file entries**, including upstream test paths.

The GitHub default-branch commit listing was paginated for this window with `per_page=100` and pages 1–5. The four populated pages contained **100, 100, 100 and 49 commits**; page 5 was empty. All 349 complete commit-detail file lists were retrieved. Additional file-list pages were required for [`cc6e048bd6cd4ea040d62fdf67d928d75ffb6f7e`](https://github.com/LadybirdBrowser/ladybird/commit/cc6e048bd6cd4ea040d62fdf67d928d75ffb6f7e), the removal of IDL `#import` support: **527 files across six pages, with 100, 100, 100, 100, 100 and 27 files**. That change includes 521 IDL files and six parser/generator/build files. No duplicate source SHA or duplicate per-source path remains.

- Commit listing endpoint: `https://api.github.com/repos/LadybirdBrowser/ladybird/commits?since=2026-04-24T00:00:00Z&until=2026-05-03T23:59:59Z&per_page=100&page={page}`.
- Per-source detail endpoint: `https://api.github.com/repos/LadybirdBrowser/ladybird/commits/{full_sha}?per_page=100&page={page}`.
- Newest included commit: [934b13b6fb21](https://github.com/LadybirdBrowser/ladybird/commit/934b13b6fb21caae83af524802237b33c0c3f72a) at `2026-05-03T15:59:32Z`.
- Oldest included commit: [a942da16ce2d](https://github.com/LadybirdBrowser/ladybird/commit/a942da16ce2d34a1650db696c34bc7657991f763) at `2026-04-24T02:07:40Z`.
- Compact source-list provenance blob in Vox: `58351d0bae85bfc0da1f2eabcc1777ebb708edf0`.
- Complete source metadata and changed-file inventory blob in Vox: `5ae79970d4b57859bbfb5550c356944412bc1bc6`.

Every commit message and complete changed-file inventory was screened. The **104 sources marked Detailed** received the narrower review recorded below: **93 full upstream production-diff reviews**, **five selected production-patch reviews**, and **six message/files plus selected native-owner reviews**. Tests were excluded from production-diff review. Native inspection depth varies and is stated for each source; a full upstream patch review does not imply complete native integration review. The other **245 rows** received message and file-path screening only. This document does not claim a line-by-line review or native implementation mapping for every upstream commit.

Eight upstream sources receive new production changes in 12 V files: five are translated within the inspected native boundaries and three receive explicitly partial adaptations.

## Dispositions

| Disposition | Sources | Meaning |
| --- | ---: | --- |
| Translated | 5 | Production behavior adapted to the inspected native owner and callers; source-specific boundaries remain in the detailed notes. |
| Translated partially | 3 | A useful production subset was implemented; the remaining source scope is explicitly deferred. |
| Already covered | 64 | The inspected native owner already has the relevant behavior, or its representation avoids the specific upstream defect. This is bounded evidence, not whole-subsystem parity. |
| Existing partial | 14 | Relevant native behavior exists, but owner/caller or representation work remains unresolved; no new implementation for this source. |
| Reverted in window | 2 | The speculative preload-map addition and its revert were reviewed as a cancelling pair. The reverted behavior is not reintroduced. |
| Deferred | 184 | Retained for follow-up. Message/files-only rows have no established exact native mapping; detailed rows record the specific unresolved work. |
| Skipped tests | 24 | Upstream changes touch only test paths and were skipped at the user's request. |
| Not selected (tooling/docs) | 53 | Build, generator, import, CI, documentation or nonfunctional comment/brace changes; no native production behavior selected. Generator-only rows are not a claim that generated behavior is irrelevant or equivalent. |

### Coverage by committer day

| UTC day | Commits |
| --- | ---: |
| 2026-04-24 | 36 |
| 2026-04-25 | 38 |
| 2026-04-26 | 70 |
| 2026-04-27 | 21 |
| 2026-04-28 | 18 |
| 2026-04-29 | 69 |
| 2026-04-30 | 43 |
| 2026-05-01 | 9 |
| 2026-05-02 | 2 |
| 2026-05-03 | 43 |
| **Total** | **349** |

### Review depth

| Review category | Sources | Meaning |
| --- | ---: | --- |
| Full production diff | 93 | All selected upstream production changes were read; the native inspection boundary is recorded individually. Tests were excluded. |
| Selected production patches | 5 | Specific upstream production hunks/files and the stated native owners were reviewed; the rest of the source diff is not claimed reviewed. |
| Message/native-owner | 6 | Commit message and complete paths plus selected native implementation/status evidence; no new complete upstream diff review. |
| Message/files | 245 | Commit message and complete changed-file inventory screened; exact native mapping and production-diff equivalence are not established. |

## Implementation and review boundaries

- **JavaScript arguments and arrays:** implicit arguments-object locals now prevent elision when shorthand properties bypass parser flags. Dense `indexOf` checks storage after `fromIndex` coercion, validates native data-property keys, rejects exotic providers and resumes generic lookup at a mismatch. Existing budget and diagnostic behavior is preserved; no measured speedup is claimed.
- **JavaScript declaration order:** variable initialization metadata keeps native insertion order. Hoisted function bytecode now emits only the last declaration of each name, preserving surviving source order while marking all declaration IDs initialized. The function change is explicitly partial: global-property creation and broader eval-owner migration retain their existing native owners.
- **HTML picture mutations:** generic DOM source mutations now reach the existing HTML image-source update model through the installed native callback. Subtree-root rules, following-sibling targeting, HTML namespace checks and target-document retained allocation ownership are preserved.
- **SVG scripts:** load-delay tokens survive through script execution and event dispatch on parser and non-parser paths. The transport remains a synchronous native host callback invoked by a queued networking task, so this is the missing lifetime subset of the upstream asynchronous-fetch change.
- **Pseudo-element styles:** absent pseudo-element rules clear stale custom-property state in both normal computation and the candidate-cache bypass. Native cascaded properties are transient scratch; ordinary computed-style queries keep their normal computation path.
- **Streaming text decoding:** Big5, EUC-JP and EUC-KR incomplete byte tails are retained across chunks using upstream-derived scans in the existing common decoder. Existing UTF-8/UTF-16/Shift_JIS/GB18030 owners, final flush, error/reset and BOM behavior remain in place. ISO-2022-JP shift-state retention and the general LibTextCodec/HTML parser owner migration remain deferred. Platform iconv mappings and malformed-input fallback are unchanged.
- **HTML parsing and preload integration:** native incremental-parser and speculative-scanner models exist, but the inspected document constructor wraps buffered response bytes and the speculative-fetch/preload-consumer hook callers remain unresolved. The preload-map addition and its in-window revert are retained as a cancelling pair. The general JS `TextDecoderStream` binding is also not established by its native stream model and UTF-8 body adapter.
- **Native owner boundaries:** worker completion IPC, inline PDF response wrapping, decoded-SVG flag population, general JS/stream ArrayBuffer transfer, DNS request ownership, and the WebDriver next-paint endpoint each have explicit partial or deferred records. Existing native models and adapters are not called absent.
- **CSS, fonts and rendering:** much of the selected behavior is already present. A per-system-font ASCII coverage cache does not establish the upstream per-cascade resolution cache; native image observation and list-style ownership do not prove GC lifetime equivalence. CSS helper extraction, Rust tokenizer migration and generated parser series remain at the review depth recorded below.

No tests or fixtures were added, modified or run, as requested. This inventory records source review and exact implementation-blob replay where indicated; those checks establish intended source contents, not runtime behavior. Compiler validation and its result are recorded separately in the [batch audit](LADYBIRD_2026-04-24_2026-05-03.md).

## Complete commit ledger

Times below are UTC committer times within the day's heading. **Files** counts all changed paths, including tests. **Message/files** means message plus complete changed-file inventory only; **Detailed** means the source has an individual record in the detailed review section. Native owner hints on message/files-only rows are candidates, not evidence of an inspected or absent implementation.

### 2026-05-03

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [934b13b6fb21](https://github.com/LadybirdBrowser/ladybird/commit/934b13b6fb21caae83af524802237b33c0c3f72a) | 15:59:32 | CI: Add libclang-rt-dev to the build image | 2 | Not selected (tooling/docs) | Message/files | — |
| [355fb6b8252c](https://github.com/LadybirdBrowser/ladybird/commit/355fb6b8252cca1b3b1ff948a926a988a1226af6) | 15:22:17 | LibWeb: Stream Rust CSS tokenizer tokens over FFI | 3 | Deferred | Message/files | css/; native CSS tokenizer integration |
| [41f19ccc1caa](https://github.com/LadybirdBrowser/ladybird/commit/41f19ccc1caa360a4c0c92dd0174f2a7b854dc3a) | 15:22:17 | Tests: Add --silent mode to css-tokenizer utility | 1 | Skipped tests | Message/files | — |
| [19e74815ed78](https://github.com/LadybirdBrowser/ladybird/commit/19e74815ed78ebc078353ba9be00254d6840098c) | 15:08:34 | UI/Gtk: Support keypad buttons for zoom actions | 1 | Deferred | Message/files | browserapp/; V/UI2 host integration |
| [6e50940b6ba4](https://github.com/LadybirdBrowser/ladybird/commit/6e50940b6ba4701db6415bb3e678529d6b264553) | 14:02:22 | CI: Include dev dependencies for libclang and llvm in build image | 2 | Not selected (tooling/docs) | Message/files | — |
| [e0108776fbf4](https://github.com/LadybirdBrowser/ladybird/commit/e0108776fbf43ed4d8ba6293ca483327588888e1) | 12:31:56 | CI: Update build image for linting, set explicit alternatives | 2 | Not selected (tooling/docs) | Message/files | — |
| [dafd624177e1](https://github.com/LadybirdBrowser/ladybird/commit/dafd624177e1df05452f6a8beac79fef3f2b9f9e) | 11:10:48 | LibJS: Assert asmint call frame ranges | 1 | Deferred | Message/files | libjs/ |
| [955de5392fe6](https://github.com/LadybirdBrowser/ladybird/commit/955de5392fe6a83dd45a5af1f5d3f493c64bd81c) | 11:10:48 | LibJS: Assert asmint boolean helper results | 1 | Deferred | Message/files | libjs/ |
| [a01d4fd6fe25](https://github.com/LadybirdBrowser/ladybird/commit/a01d4fd6fe258680ae32e2374b6caf17e03df4b3) | 11:10:48 | LibJS: Assert asmint shape and storage pointers | 1 | Deferred | Message/files | libjs/ |
| [4f74458024bd](https://github.com/LadybirdBrowser/ladybird/commit/4f74458024bd57a566231fb41595aa68eecdac4b) | 11:10:48 | LibJS: Use asmint tag assertions for value contracts | 1 | Deferred | Message/files | libjs/ |
| [143d61c77a07](https://github.com/LadybirdBrowser/ladybird/commit/143d61c77a071596fdff808b8540fe28de5f24c5) | 11:10:48 | LibJS: Add asmint tag assertions | 4 | Deferred | Message/files | libjs/ |
| [c1ff3c07e2c5](https://github.com/LadybirdBrowser/ladybird/commit/c1ff3c07e2c5ae09620da00a8b4d73975453dc71) | 11:10:48 | LibJS: Assert asmint cache data pointers | 1 | Deferred | Message/files | libjs/ |
| [15563aa9d406](https://github.com/LadybirdBrowser/ladybird/commit/15563aa9d406b98aec83ade7d8756e8f6ada2692) | 11:10:48 | LibJS: Assert asmint value contracts | 1 | Deferred | Message/files | libjs/ |
| [27b4527d8b09](https://github.com/LadybirdBrowser/ladybird/commit/27b4527d8b0936908c67da1c5c6ae87c22446134) | 11:10:48 | LibJS: Assert asmint size invariants | 1 | Deferred | Message/files | libjs/ |
| [ee1a9ab21aba](https://github.com/LadybirdBrowser/ladybird/commit/ee1a9ab21aba457b7846fedbfe0b9b725aa6ce5a) | 11:10:48 | LibJS: Add unsigned asmint assertions | 4 | Deferred | Message/files | libjs/ |
| [5ffcd4f5b92a](https://github.com/LadybirdBrowser/ladybird/commit/5ffcd4f5b92a32137a97fbbf57c5616b924c3c18) | 11:10:48 | LibJS: Assert asmint call-frame invariants | 1 | Deferred | Message/files | libjs/ |
| [69425b9892a5](https://github.com/LadybirdBrowser/ladybird/commit/69425b9892a50d3497d68f3e67fcf7be44b2091c) | 11:10:48 | LibJS: Assert asmint pointer invariants | 1 | Deferred | Message/files | libjs/ |
| [4467c6b21eef](https://github.com/LadybirdBrowser/ladybird/commit/4467c6b21eef92a5fdffa388e25e91092f306ee3) | 11:10:48 | LibJS: Add asmint assertion support | 7 | Deferred | Message/files | libjs/ |
| [6acc1d36aee7](https://github.com/LadybirdBrowser/ladybird/commit/6acc1d36aee70a0c465eee4c6206aae1c9d39811) | 11:10:48 | LibTest: Add verbose test file output | 3 | Deferred | Message/files | test tooling |
| [2222654db4ca](https://github.com/LadybirdBrowser/ladybird/commit/2222654db4ca5a316e079cb6e8de94a769e0a372) | 10:25:04 | LibWeb: Skip update_layout in IntersectionObserver internal lookups | 4 | Already covered | Detailed | dom/document.v; dom/element.v; dom/intersection_observer_algorithms.v; intersectionobserver/intersection_observer.v |
| [5538d62c9eae](https://github.com/LadybirdBrowser/ladybird/commit/5538d62c9eaeb50c37de18e86ad91d7a631c359a) | 10:24:04 | LibJS: Store pending completion on generator instead of CompletionCell | 8 | Existing partial | Detailed | libjs/generator_execution.v; libjs/execution_context.v; libjs/ecmascript_function.v |
| [132daf35beee](https://github.com/LadybirdBrowser/ladybird/commit/132daf35beee1fa501f4997b3ebf22b9714a8163) | 08:56:45 | LibWeb/Bindings: Use Vector for sequences of GC::Root | 7 | Deferred | Message/files | css/; clipboard/; mediacapture/; generator/build workflow |
| [538727884e22](https://github.com/LadybirdBrowser/ladybird/commit/538727884e225abcc27366cf7ddbc2f038604ebc) | 08:56:45 | LibWeb/Bindings: Ignore nullability in idl_type_name_to_cpp_type() | 1 | Not selected (tooling/docs) | Message/files | — |
| [0a8ff7867585](https://github.com/LadybirdBrowser/ladybird/commit/0a8ff7867585ed22871c5e782a27839fa2b108de) | 08:56:45 | Documentation: Update AddNewIDLFile for current IDL workflow | 1 | Not selected (tooling/docs) | Message/files | — |
| [7a503d8302c1](https://github.com/LadybirdBrowser/ladybird/commit/7a503d8302c1f82a4bd80593cd00c141cddda5f9) | 08:56:45 | Meta: Remove obsolete #import allowance from IDL linter | 1 | Not selected (tooling/docs) | Message/files | — |
| [268e5f1ba8e8](https://github.com/LadybirdBrowser/ladybird/commit/268e5f1ba8e8cfcd86938345a166073129055bff) | 08:56:45 | LibIDL: Resolve partial dictionary members during context resolution | 2 | Deferred | Message/files | native binding integration; generator/build workflow |
| [e2f0c340d499](https://github.com/LadybirdBrowser/ladybird/commit/e2f0c340d4993ab15c75494e8e777abb35f3e27d) | 08:56:45 | LibWeb: Remove some outdated #import related FIXMEs | 3 | Not selected (tooling/docs) | Detailed | Upstream IDL comments |
| [09c84d0d34e1](https://github.com/LadybirdBrowser/ladybird/commit/09c84d0d34e108821ec8fa95ef16884c16d5c54c) | 08:56:45 | LibWeb: Add missing CryptoKey to forward header | 1 | Deferred | Message/files | native build/binding integration |
| [46d0d241e6fe](https://github.com/LadybirdBrowser/ladybird/commit/46d0d241e6fed57b9bc8991649b157ef12eb4098) | 07:49:00 | LibWeb/CSS: Avoid reconsume-then-consume dance in Rust tokenizer | 1 | Deferred | Message/files | native CSS tokenizer integration |
| [d7bfbe3ee1df](https://github.com/LadybirdBrowser/ladybird/commit/d7bfbe3ee1dfbc1d6e585375462e17f70d82bc33) | 07:49:00 | LibWeb/CSS: Use a Rust enum for the internal Token type | 1 | Deferred | Message/files | native CSS tokenizer integration |
| [5e29a2a4199f](https://github.com/LadybirdBrowser/ladybird/commit/5e29a2a4199ff457afb05722b195fe159ea0467c) | 07:49:00 | LibWeb/CSS: Use Range for Rust Token ranged fields | 1 | Deferred | Message/files | native CSS tokenizer integration |
| [305d3eeb8051](https://github.com/LadybirdBrowser/ladybird/commit/305d3eeb8051c8b4e9b07d3d15c32b46fbf84044) | 07:49:00 | LibWeb/CSS: Replace series of ifs in consume_a_token() with a match | 1 | Deferred | Message/files | native CSS tokenizer integration |
| [77cdbd278d14](https://github.com/LadybirdBrowser/ladybird/commit/77cdbd278d146c7f30462c8aada6bdb8d672886c) | 07:49:00 | LibWeb/CSS: Use tuples instead of U32Twin and U32Triplet | 1 | Deferred | Message/files | native CSS tokenizer integration |
| [b02d96220c9c](https://github.com/LadybirdBrowser/ladybird/commit/b02d96220c9c866d183df249a41c90c73e6755c2) | 07:49:00 | LibWeb/CSS: Rename next_code_point() to consume_code_point() | 1 | Deferred | Message/files | native CSS tokenizer integration |
| [4278194d9620](https://github.com/LadybirdBrowser/ladybird/commit/4278194d962044dba9d24ec5ff80ab911b405a47) | 07:49:00 | LibWeb/CSS: Port the CSS Tokenizer to Rust | 16 | Deferred | Message/files | native integration candidate; native build/binding integration; css/; native CSS tokenizer integration |
| [8b09a8e56892](https://github.com/LadybirdBrowser/ladybird/commit/8b09a8e56892b579111e7bca0b2bcdaef55c8844) | 07:49:00 | LibWeb/CSS: Add missing spec comment to consume_string_token() | 1 | Not selected (tooling/docs) | Detailed | Upstream CSS tokenizer comments |
| [30043210e383](https://github.com/LadybirdBrowser/ladybird/commit/30043210e38354c041cfb63bb9934fbde471a5b4) | 07:49:00 | LibWeb/CSS: Stop using a define for the replacement character | 1 | Deferred | Message/files | css/ |
| [47c82b38d0e9](https://github.com/LadybirdBrowser/ladybird/commit/47c82b38d0e968d1f8b9e4f6cbe10d87c5401bac) | 06:43:19 | LibJS: Range-check enum-typed bytecode fields in the validator | 3 | Deferred | Message/files | libjs/ |
| [2782fa1559e2](https://github.com/LadybirdBrowser/ladybird/commit/2782fa1559e2ed9c21285efa571f514a92955138) | 06:43:19 | LibJS: Tighten the bytecode validator's argument operand bound | 5 | Deferred | Message/files | libjs/ |
| [306060b44830](https://github.com/LadybirdBrowser/ladybird/commit/306060b44830cd892ae25dbb541cbccf30bb1951) | 06:43:19 | LibJS: Add negative tests for the bytecode validator | 2 | Deferred | Message/files | libjs/; native integration candidate |
| [d3ca680a622c](https://github.com/LadybirdBrowser/ladybird/commit/d3ca680a622ca0b9110a3f4ff7bf49f62ae6e2a7) | 06:43:19 | LibJS: Validate basic blocks, exception handlers, and source map | 3 | Deferred | Message/files | libjs/ |
| [0b8fbc03ef7b](https://github.com/LadybirdBrowser/ladybird/commit/0b8fbc03ef7b88f50ec1929e26dff97411411821) | 06:43:19 | LibJS: Add per-field bytecode validation generated from Bytecode.def | 3 | Deferred | Message/files | libjs/ |
| [d4ed65842931](https://github.com/LadybirdBrowser/ladybird/commit/d4ed658429316c02e5b388ec0a644e775eca44f9) | 06:43:19 | LibJS: Add bytecode validator scaffolding driven from Bytecode.def | 10 | Deferred | Message/files | libjs/ |

### 2026-05-02

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [65b09cc4e3bc](https://github.com/LadybirdBrowser/ladybird/commit/65b09cc4e3bc0f15a119538cdf7a876a1ce3ec39) | 18:24:47 | LibJS: Store AlreadyResolved bit on the resolve function itself | 5 | Deferred | Detailed | libjs/promise_intrinsics.v; libjs/native_function.v; libjs/function_object.v |
| [9c6e81405861](https://github.com/LadybirdBrowser/ladybird/commit/9c6e8140586141f78ea6b7d0a19eb3cf3b6d8e4f) | 13:52:44 | CI: Introduce build of new CI Docker image | 3 | Not selected (tooling/docs) | Message/files | — |

### 2026-05-01

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [5f6a91b38aff](https://github.com/LadybirdBrowser/ladybird/commit/5f6a91b38aff8b270f846236fbb0bb7c95ba143e) | 17:41:12 | LibJS: Add fast path to TypedArraySpeciesCreate for default species | 6 | Already covered | Detailed | libjs/typed_array_species.v; libjs/typed_array_subarray.v; libjs/typed_array_initialization.v; libjs/typed_array_transform.v; libjs/typed_array_slice.v |
| [130c3cbb5a61](https://github.com/LadybirdBrowser/ladybird/commit/130c3cbb5a61a2a74f77e74b87a51ee081df9708) | 16:46:14 | LibWeb: Don't cancel animations if element is display none is animated | 7 | Already covered | Detailed | css/style_computer.v; css/dom_css_bridge.v; dom/element.v; dom/node.v; animations/display_none_throttling.v |
| [73d57be72d5b](https://github.com/LadybirdBrowser/ladybird/commit/73d57be72d5bcde1c455ffe36ed78929ab256f85) | 16:46:14 | LibWeb: Make `has_inclusive_ancestor_with_display_none` const | 2 | Deferred | Message/files | dom/ |
| [8e433ed742b1](https://github.com/LadybirdBrowser/ladybird/commit/8e433ed742b1b9c3fd1da7d016464ec618fe1e73) | 16:46:14 | LibWeb: Implement custom `display` interpolation | 5 | Deferred | Message/files | css/ |
| [2203c0d6aac6](https://github.com/LadybirdBrowser/ladybird/commit/2203c0d6aac605a81cb19fbeec85e8be59258384) | 16:46:14 | LibWeb: Always store `display` as `DisplayStyleValue` | 6 | Already covered | Detailed | css/style_values_core.v; css/misc_values.v |
| [c84c944f202c](https://github.com/LadybirdBrowser/ladybird/commit/c84c944f202cc5e9648484234bbec3041a366cca) | 16:46:14 | LibWeb: Implement reification of `DisplayStyleValue` | 6 | Already covered | Detailed | css/more_style_values.v; css/style_values_core.v |
| [1e8cc6bead3b](https://github.com/LadybirdBrowser/ladybird/commit/1e8cc6bead3b3e6fc6a35b85985e15ecb29c0ea3) | 16:46:14 | LibWeb: Treat `display: math` as `display: inline math` | 5 | Deferred | Message/files | css/ |
| [a36936301f6c](https://github.com/LadybirdBrowser/ladybird/commit/a36936301f6c31cab6b32a735f786711e3fee22e) | 16:46:14 | Tests: Import `display: none` animation tests | 6 | Skipped tests | Message/files | — |
| [e7fe3fc5a31b](https://github.com/LadybirdBrowser/ladybird/commit/e7fe3fc5a31bd473ac23d8094547a60de0e5504e) | 15:42:24 | CI: Bump dawidd6/action-download-artifact from 20 to 21 | 1 | Not selected (tooling/docs) | Message/files | — |

### 2026-04-30

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [a6499b621e67](https://github.com/LadybirdBrowser/ladybird/commit/a6499b621e67d8b3210d5f635533f5ab653ae4a3) | 19:26:25 | LibWeb: Restrict ShadowRoot layout update to node when setting innerHTML | 3 | Already covered | Detailed | dom/shadow_mutation_misc.v |
| [60e81938dbbf](https://github.com/LadybirdBrowser/ladybird/commit/60e81938dbbf94981b172781845c03bba04dc91b) | 19:15:24 | LibCore: Remove EventSwift.h | 1 | Deferred | Message/files | native platform integration |
| [daea7ee340ec](https://github.com/LadybirdBrowser/ladybird/commit/daea7ee340ec26ee5cc72f6163b92d9627082e4c) | 19:15:24 | LibCore: Remove NetworkResponse | 2 | Deferred | Message/files | native platform integration |
| [3658fbe814fe](https://github.com/LadybirdBrowser/ladybird/commit/3658fbe814fec1bb3df7e5c9f9de66fa6e4545bc) | 19:15:24 | AK+Meta: Remove unused debug macros | 2 | Deferred | Message/files | native containers/utilities; generator/build workflow |
| [23a3ce1f2f55](https://github.com/LadybirdBrowser/ladybird/commit/23a3ce1f2f55cbb6527701998b417f0c5fab577f) | 19:15:24 | LibCore+LibIPC: Remove SharedSingleProducerCircularQueue | 8 | Deferred | Message/files | native containers/utilities; native platform integration; native host IPC; generator/build workflow |
| [f32bcbc5c975](https://github.com/LadybirdBrowser/ladybird/commit/f32bcbc5c97593e7e43394a8f0f9a17a6e03aa19) | 19:15:24 | LibGfx: Remove BooleanDecoder | 5 | Deferred | Message/files | native containers/utilities; platform/; painting/; generator/build workflow |
| [3d1140e998f0](https://github.com/LadybirdBrowser/ladybird/commit/3d1140e998f07c9d19fe4fb9e1499d0f200d1c50) | 19:14:03 | WebContent: Schedule a frame when WebDriver waits for the next paint | 1 | Deferred | Detailed | webdriver/client_screenshot.v; html/traversable_navigable.v; page/page.v |
| [d78930e3bbf9](https://github.com/LadybirdBrowser/ladybird/commit/d78930e3bbf971dde47c3bf11b235b2e0d400740) | 19:14:03 | LibWeb: Schedule a frame when ResizeObserver starts observing | 3 | Already covered | Detailed | resizeobserver/resize_observer.v |
| [a5d170348695](https://github.com/LadybirdBrowser/ladybird/commit/a5d170348695b6dfe8493a8ec9b6b538a9b947ee) | 19:14:03 | LibWeb: Schedule a frame when IntersectionObserver starts observing | 3 | Already covered | Detailed | intersectionobserver/intersection_observer.v |
| [d1fc4b4234b2](https://github.com/LadybirdBrowser/ladybird/commit/d1fc4b4234b21e001ae13d2fb9e0ad243d4b366b) | 18:50:28 | LibWeb: Route presentational hints through the CSS cascade | 67 | Already covered | Detailed | css/computed_interpolation.v |
| [297b1af9bfc5](https://github.com/LadybirdBrowser/ladybird/commit/297b1af9bfc50e02faf32eaab03f9813381bbaad) | 18:50:28 | LibWeb: Extract per-declaration cascade loop into a reusable helper | 2 | Deferred | Message/files | css/ |
| [d6c6c2036bf1](https://github.com/LadybirdBrowser/ladybird/commit/d6c6c2036bf156fc2fd9d5bec137793f9e0f5c58) | 18:50:28 | Tests/LibWeb: Import WPT presentational hint tests | 5 | Skipped tests | Message/files | — |
| [4182952090f2](https://github.com/LadybirdBrowser/ladybird/commit/4182952090f24ee6e32f1ab47963eb607cb8614b) | 18:22:54 | LibJS: Replace PromiseResolvingFunction closure with a Kind enum | 4 | Deferred | Detailed | libjs/promise_intrinsics.v; libjs/native_function.v; libjs/function_object.v |
| [2171563daf34](https://github.com/LadybirdBrowser/ladybird/commit/2171563daf34b94bdcebe943e9869506cb641e2d) | 16:44:34 | LibJS: Avoid function envs for lexical-this arrows | 11 | Deferred | Detailed | libjs/ecmascript_function.v; libjs/function_environment_reuse.v; libjs/ast.v |
| [7f0ae9bd4c3a](https://github.com/LadybirdBrowser/ladybird/commit/7f0ae9bd4c3a554af941bbe2b16cbeb60e868aea) | 15:34:25 | LibWeb: Derive inline flex/grid baselines from the first child line | 3 | Already covered | Detailed | layout/formatting_context_helpers.v |
| [74e2dac929b9](https://github.com/LadybirdBrowser/ladybird/commit/74e2dac929b904c850c14bdfe223b50c45b10949) | 14:25:52 | LibJS: Avoid ropes for short flat string concatenations | 3 | Already covered | Detailed | libjs/primitive_string.v |
| [d74aa418f783](https://github.com/LadybirdBrowser/ladybird/commit/d74aa418f783da08285e7c22bc57fd117d11287f) | 14:20:10 | LibWeb: Position list marker to the right of right-to-left text | 8 | Already covered | Detailed | layout/block_formatting_context.v |
| [3189949c1371](https://github.com/LadybirdBrowser/ladybird/commit/3189949c1371bf29b3fcebdce1d562432616ba04) | 14:11:49 | LibJS: Propagate errors from AdjustDateDurationRecord invocations | 3 | Deferred | Detailed | libjs/PORT_STATUS.md |
| [ec0833764bcc](https://github.com/LadybirdBrowser/ladybird/commit/ec0833764bccbd7c799e0451d232f3bf1ae3235f) | 13:39:23 | Tests: Test JS typed array view cache edge cases | 3 | Skipped tests | Message/files | — |
| [1ab23e67e98b](https://github.com/LadybirdBrowser/ladybird/commit/1ab23e67e98bcb2f1df4d18d98c8561107da215f) | 13:39:23 | LibJS: Use an intrusive list for cached typed array views | 4 | Already covered | Detailed | libjs/typed_array.v; libjs/array_buffer_object.v |
| [73c4b77f6842](https://github.com/LadybirdBrowser/ladybird/commit/73c4b77f68429b69b605d43de82bec48177e32d8) | 13:20:22 | LibWeb/HTML: Support `align` attributes on table sections and rows | 7 | Deferred | Message/files | html/ |
| [0b4cea5b29de](https://github.com/LadybirdBrowser/ladybird/commit/0b4cea5b29dec43093ea5d463df63ef6ace6280b) | 12:31:28 | LibWeb: Coalesce safe :has() child-list invalidations | 5 | Deferred | Message/files | css/ |
| [4bba63839e53](https://github.com/LadybirdBrowser/ladybird/commit/4bba63839e534af20285e51237f2d28759554f85) | 12:20:39 | LibGC: Do not inadvertently resurrect stale pointers in sanitizer builds | 2 | Deferred | Message/files | native allocation/lifetime owners |
| [6830b60e7594](https://github.com/LadybirdBrowser/ladybird/commit/6830b60e7594f424ba9af00e610a7a2d38688bf9) | 12:18:11 | LibWeb: Push fetch body chunks directly into the byte stream controller | 5 | Already covered | Detailed | fetch/runtime.v; fetch/runtime_operations.v |
| [78cae26d9abb](https://github.com/LadybirdBrowser/ladybird/commit/78cae26d9abb5e66629c9b1719aeb829a095e361) | 10:34:29 | LibWeb: Allow partial selection and hit testing of ligatures | 3 | Already covered | Detailed | painting/paintable.v; layout/viewport_paint_bridge.v; layout/paint_transport.v |
| [4919363a3753](https://github.com/LadybirdBrowser/ladybird/commit/4919363a375314b4ae0e4477705b67096d52527d) | 10:30:16 | LibWeb: Move rarely-used `UsedValues` properties behind a lazy pointer | 3 | Deferred | Message/files | layout/ |
| [a94235b815f3](https://github.com/LadybirdBrowser/ladybird/commit/a94235b815f370018d46485810142a147c9ef10b) | 08:10:25 | Devcontainer: Fixes for fedora | 1 | Not selected (tooling/docs) | Message/files | — |
| [2e37e8a8a8f0](https://github.com/LadybirdBrowser/ladybird/commit/2e37e8a8a8f0a09c565f6d95e23670f2118a201b) | 08:10:25 | Devcontainer: Install CMake from Kitware repo | 1 | Not selected (tooling/docs) | Message/files | — |
| [44503ddd82a0](https://github.com/LadybirdBrowser/ladybird/commit/44503ddd82a02e9de8b58770b9419e1d38858efb) | 08:10:25 | Devcontainer: Install rust via devcontainer feature | 4 | Not selected (tooling/docs) | Message/files | — |
| [3ea71b19ab09](https://github.com/LadybirdBrowser/ladybird/commit/3ea71b19ab095e830daa80c6d3e992964a8fdbe1) | 08:08:51 | LibJS: Fix call_raw_native lowering on x86_64 Mach-O | 1 | Deferred | Message/files | libjs/ |
| [e12096bb9266](https://github.com/LadybirdBrowser/ladybird/commit/e12096bb926609bb24d0873eee64e19cee25df15) | 07:32:22 | Meta: Add a target-version declaration to ruff | 1 | Not selected (tooling/docs) | Message/files | — |
| [b5db4da66889](https://github.com/LadybirdBrowser/ladybird/commit/b5db4da66889dfbe825889f5ec96ca47b2ad2ba7) | 07:32:22 | Meta: Avoid match statements in generate_libwasm_spec_test.py | 1 | Not selected (tooling/docs) | Message/files | — |
| [8f7a4754fe16](https://github.com/LadybirdBrowser/ladybird/commit/8f7a4754fe16e2ebd646fa7794a242210d31642a) | 07:32:22 | Meta: Change the Token.component_value() check to 'is not None' | 1 | Not selected (tooling/docs) | Message/files | — |
| [c5060fb6cf16](https://github.com/LadybirdBrowser/ladybird/commit/c5060fb6cf16c907591c1e827dc923a07d0a2ad1) | 07:32:22 | Meta: Forward reference the return type for Token static constructors | 1 | Not selected (tooling/docs) | Message/files | — |
| [cce3b035321a](https://github.com/LadybirdBrowser/ladybird/commit/cce3b035321a11e8d11f6db1afc72b84910eb388) | 07:32:22 | Meta: Don't use union operator syntax in generators | 4 | Not selected (tooling/docs) | Message/files | — |
| [ccaaefbf27c9](https://github.com/LadybirdBrowser/ladybird/commit/ccaaefbf27c944274e440a2cbf6725fd17aafc1a) | 07:32:22 | LibWeb+Meta: Don't require the custom ident blacklist parameter | 4 | Deferred | Message/files | css/; generator/build workflow |
| [d253d53b2955](https://github.com/LadybirdBrowser/ladybird/commit/d253d53b2955baf425155a894bef7e4d91a55301) | 07:32:22 | Meta: Add typing to some lists in CSSGrammar | 1 | Not selected (tooling/docs) | Message/files | — |
| [0b96209a1e96](https://github.com/LadybirdBrowser/ladybird/commit/0b96209a1e96753bb16eb1f87231e1caa4d76fa0) | 07:32:22 | Meta: Avoid match statements in CSS generators | 2 | Not selected (tooling/docs) | Message/files | — |
| [f7499105dd92](https://github.com/LadybirdBrowser/ladybird/commit/f7499105dd92d82cd836365d09c1076f554a4410) | 05:46:12 | LibWeb: Implement inline PDF viewing using the bundled pdf.js viewer | 4 | Existing partial | Detailed | dom/pdf_document_loading.v; dom/shadow_mutation_misc.v |
| [ff57727f736a](https://github.com/LadybirdBrowser/ladybird/commit/ff57727f736a5cf03914c3c75b47c37c1f77ba8c) | 05:46:12 | LibURL: Give resource:// URLs a tuple origin | 2 | Already covered | Detailed | url/url_record.v; url/origin.v |
| [1454e90c9362](https://github.com/LadybirdBrowser/ladybird/commit/1454e90c9362ecf414563b82ecc5006dd6b032fb) | 05:46:12 | Meta: Add vcpkg overlay port for pdf.js 5.6.205 | 7 | Deferred | Message/files | native integration candidate; generator/build workflow; browserapp/; V/UI2 host integration |
| [b31a0f396b9e](https://github.com/LadybirdBrowser/ladybird/commit/b31a0f396b9e4edb80354a9c5735e3d31f6d1a44) | 03:44:11 | Meta: Compile with `-ftrivial-auto-var-init=zero` | 1 | Not selected (tooling/docs) | Message/files | — |
| [a538d2b16005](https://github.com/LadybirdBrowser/ladybird/commit/a538d2b160051f058a5319eca343a8e34fddd198) | 02:55:31 | Revert "LibWeb: Have speculative HTML parser populate the preload map" | 4 | Reverted in window | Detailed | html/speculative_html_parser.v; html/preload_entry.v; html/html_link_element.v |

### 2026-04-29

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [59ae7d934a63](https://github.com/LadybirdBrowser/ladybird/commit/59ae7d934a633d964d0f50d0f554f6016b12d420) | 22:24:04 | LibWeb: Skip unchanged :has() mutation fanout | 5 | Deferred | Message/files | css/ |
| [d5dd64cf972c](https://github.com/LadybirdBrowser/ladybird/commit/d5dd64cf972c9757703e4aa249696b71b94bbe91) | 22:24:04 | LibWeb: Move :has() mutation invalidation out of StyleScope | 3 | Deferred | Message/files | css/ |
| [bc9dc70b3635](https://github.com/LadybirdBrowser/ladybird/commit/bc9dc70b36357d09767f3d8853f800cc6fa64ee3) | 22:24:04 | LibWeb: Add focused tests for :has() mutation invalidation | 7 | Skipped tests | Message/files | — |
| [c919f1c28fc7](https://github.com/LadybirdBrowser/ladybird/commit/c919f1c28fc786fdb05da751a3c3daee900855ad) | 22:24:04 | LibWebView: Add style invalidation counter dump option | 8 | Deferred | Message/files | css/; dom/; browserapp/; V/UI2 host integration; native process integration |
| [f785e13ae98e](https://github.com/LadybirdBrowser/ladybird/commit/f785e13ae98ef0a94b9abd6f9de4f4cae574eacb) | 18:54:53 | LibWeb: Schedule rendering updates on demand | 12 | Existing partial | Detailed | dom/document.v; dom/inline_state.v; dom/node.v; html/window_context.v; html/traversable_navigable.v; see source review/candidates |
| [1aeb08025038](https://github.com/LadybirdBrowser/ladybird/commit/1aeb08025038b8810118a4871c2894de54960dac) | 18:28:15 | LibCompress: Treat LZW decoding errors as end of stream | 7 | Deferred | Detailed | platform/image_codec_plugin.v; chromium/image_decode.v |
| [d8ad66d95d04](https://github.com/LadybirdBrowser/ladybird/commit/d8ad66d95d04281468c07d204d3dee0ac1f4a4f6) | 18:28:15 | Tests/LibWeb: Dispatch TestRendered event when `reftest-wait` is present | 1 | Skipped tests | Message/files | — |
| [71b0aaa461de](https://github.com/LadybirdBrowser/ladybird/commit/71b0aaa461dec4cae5db8767bdf7f4b21fe03181) | 18:28:15 | AK: Simplify BigEndianInputBitStream::read_bits() | 1 | Deferred | Message/files | native containers/utilities |
| [3ffc75961d29](https://github.com/LadybirdBrowser/ladybird/commit/3ffc75961d29187de56dac48843ec40df6969482) | 18:28:15 | LibCompress: Mark right Lzw constructors as explicit | 1 | Deferred | Message/files | native codec integration |
| [9ee690ba0e74](https://github.com/LadybirdBrowser/ladybird/commit/9ee690ba0e740cf35069c011a07fce635301405d) | 18:28:15 | AK: Remove unused #includes from BitStream.h | 3 | Deferred | Message/files | native containers/utilities; native codec integration; platform/; painting/ |
| [f242bee7f399](https://github.com/LadybirdBrowser/ladybird/commit/f242bee7f39902d2bcc8d0cc3bbfb751444a886d) | 16:28:09 | Meta: Replace GenerateNamedCharacterReferences with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [7a7b838ed515](https://github.com/LadybirdBrowser/ladybird/commit/7a7b838ed51585c2dc34fd57843f0c5cc7b69bf3) | 16:28:09 | Meta: Replace GenerateAriaRoles with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [b88cbb1b740b](https://github.com/LadybirdBrowser/ladybird/commit/b88cbb1b740b9789877d32de021151a35e65a388) | 13:59:22 | LibWeb: Have speculative HTML parser populate the preload map | 4 | Reverted in window | Detailed | html/speculative_html_parser.v; html/preload_entry.v; html/html_link_element.v |
| [09aefc2cd516](https://github.com/LadybirdBrowser/ladybird/commit/09aefc2cd516b1c29f8e0e385909b47c932b1bdb) | 13:47:23 | LibWeb: Move embedded content style invalidation into a helper | 5 | Deferred | Message/files | native build/binding integration; css/; html/ |
| [007dc28d16a3](https://github.com/LadybirdBrowser/ladybird/commit/007dc28d16a3785ce30f87ddfc493a3c2bf09da7) | 13:47:23 | LibWeb: Move shadow root style invalidation into the helper | 3 | Deferred | Message/files | css/; dom/ |
| [b0bb2bd0a828](https://github.com/LadybirdBrowser/ladybird/commit/b0bb2bd0a828d24c1fa54ce08f214768f6c5dc6c) | 13:47:23 | LibWeb: Move active state invalidation into the helper | 3 | Deferred | Message/files | css/; dom/ |
| [ca08d5a901c7](https://github.com/LadybirdBrowser/ladybird/commit/ca08d5a901c7cba26e978028ecf345abdc8fc2bb) | 13:47:23 | LibWeb: Move custom state set invalidation into the helper | 3 | Deferred | Message/files | css/; html/ |
| [83dfed14ad51](https://github.com/LadybirdBrowser/ladybird/commit/83dfed14ad510de98a4f36e5ed6ddb5443c5f4b3) | 13:47:23 | LibWeb: Move input open style invalidation into the helper | 3 | Deferred | Message/files | css/; html/ |
| [c93dad760091](https://github.com/LadybirdBrowser/ladybird/commit/c93dad7600919e8ee057eb0c4d2c75bed534f62b) | 13:47:23 | LibWeb: Move element state style invalidation into a helper | 7 | Deferred | Message/files | native build/binding integration; css/; html/ |
| [79c32f88d291](https://github.com/LadybirdBrowser/ladybird/commit/79c32f88d2914b0992aad571f25d763e0b9a9177) | 13:47:23 | LibWeb: Move pending :has() invalidation into the helper | 3 | Deferred | Message/files | css/; dom/ |
| [b8c246956688](https://github.com/LadybirdBrowser/ladybird/commit/b8c2469566887b9e17007053f3a4cc68e2f26916) | 13:47:23 | LibWeb: Move media query style invalidation into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [0a938fdd5106](https://github.com/LadybirdBrowser/ladybird/commit/0a938fdd5106d9e19efeaf68fe78dc8a94363439) | 13:47:23 | LibWeb: Move slot style propagation into the helper | 3 | Deferred | Message/files | css/; dom/ |
| [98b13da3b431](https://github.com/LadybirdBrowser/ladybird/commit/98b13da3b431b5197424e001606b832278edb188) | 13:47:23 | LibWeb: Move adopted stylesheet invalidation into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [c191d51af1bb](https://github.com/LadybirdBrowser/ladybird/commit/c191d51af1bbc306c2056d7246d3e51beca2da96) | 13:47:23 | LibWeb: Move slotted style invalidation into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [bc0059cfd522](https://github.com/LadybirdBrowser/ladybird/commit/bc0059cfd5225ec507273686f1ad52091c9f357a) | 13:47:23 | LibWeb: Move text directionality invalidation into the helper | 3 | Deferred | Message/files | css/; dom/ |
| [1ba3ec6ae72a](https://github.com/LadybirdBrowser/ladybird/commit/1ba3ec6ae72ad13c4911a48c5dda90f147a1da41) | 13:47:23 | LibWeb: Move part style invalidation into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [b0effb31675f](https://github.com/LadybirdBrowser/ladybird/commit/b0effb31675fa0008192909462c58ee6d00eb81b) | 13:47:23 | LibWeb: Move language style invalidation into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [3d8fa1ed2619](https://github.com/LadybirdBrowser/ladybird/commit/3d8fa1ed261914e03741df47d3f9174ed4e28228) | 13:47:23 | LibWeb: Move node style invalidation into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [61a18d91d6a3](https://github.com/LadybirdBrowser/ladybird/commit/61a18d91d6a368051ed90551bc6814aa2fd03c2e) | 13:47:23 | LibWeb: Move pseudo-class state invalidation into a helper | 5 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [6069bcdcc733](https://github.com/LadybirdBrowser/ladybird/commit/6069bcdcc733af960938a3a5d743905a5abd9ac0) | 13:47:23 | LibWeb: Move StyleInvalidator into CSS invalidation | 7 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [4b3abc695851](https://github.com/LadybirdBrowser/ladybird/commit/4b3abc695851cd4e54340f674f4c7575ac7eb50e) | 13:47:23 | LibWeb: Move invalidation set matching into a helper | 8 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [d7f5939e46ce](https://github.com/LadybirdBrowser/ladybird/commit/d7f5939e46ced94692f6e383209634db66d15f17) | 13:47:23 | LibWeb: Move custom element state invalidation into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [7c401b051bb9](https://github.com/LadybirdBrowser/ladybird/commit/7c401b051bb9684fabeeebe72eb058a675955ec7) | 13:47:23 | LibWeb: Move checked-state invalidation into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; html/ |
| [84f414022667](https://github.com/LadybirdBrowser/ladybird/commit/84f4140226672b48469c4d51760004c959d6b13f) | 13:47:23 | LibWeb: Move hyperlink style invalidation into a helper | 5 | Deferred | Message/files | native build/binding integration; css/; html/; svg/ |
| [eeab3671c208](https://github.com/LadybirdBrowser/ladybird/commit/eeab3671c2083bd636a5eb6b13cb71d1d517850f) | 13:47:23 | LibWeb: Move attribute style invalidation into a helper | 5 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [85e33738f515](https://github.com/LadybirdBrowser/ladybird/commit/85e33738f5153ada3deaf70b278cc37f6c7c7089) | 13:47:23 | LibWeb: Move :has() element invalidation into the helper | 5 | Deferred | Message/files | css/; dom/ |
| [95eb41092cb0](https://github.com/LadybirdBrowser/ladybird/commit/95eb41092cb0d3b0235683f5925910d9b88023f2) | 13:47:23 | LibWeb: Move structural mutation invalidation into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [e4e3c46837e6](https://github.com/LadybirdBrowser/ladybird/commit/e4e3c46837e613f923e6016765a5faa494849551) | 13:47:23 | LibWeb: Move :has() mutation scheduling into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [ea64c5e147fa](https://github.com/LadybirdBrowser/ladybird/commit/ea64c5e147fa948005036507a68c25c50a5920ea) | 13:47:23 | LibWeb: Move :has() mutation checks into a helper | 4 | Deferred | Message/files | native build/binding integration; css/; dom/ |
| [c9cac66677c5](https://github.com/LadybirdBrowser/ladybird/commit/c9cac66677c5a3ddfd8f35c71e4289fda14124b1) | 13:47:23 | Tests: Expand style invalidation coverage | 32 | Skipped tests | Message/files | — |
| [39c997b102a3](https://github.com/LadybirdBrowser/ladybird/commit/39c997b102a375cfa7db8649ca79b2a2c76fbd63) | 12:23:53 | Meta: Use `consume_specific` in Python CSS Grammar tokenizer | 1 | Not selected (tooling/docs) | Message/files | — |
| [6cd7425a4b41](https://github.com/LadybirdBrowser/ladybird/commit/6cd7425a4b41bc74aff2f8a6970d0931df3e34a3) | 11:24:00 | Meta: Port GenerateWindowOrWorkerInterfaces to Python | 4 | Not selected (tooling/docs) | Message/files | — |
| [6fc06afc817b](https://github.com/LadybirdBrowser/ladybird/commit/6fc06afc817b7b6438d56188316fb776f4cf442c) | 11:24:00 | Meta: Add a Python WebIDL parser | 1 | Not selected (tooling/docs) | Message/files | — |
| [af5290b41b07](https://github.com/LadybirdBrowser/ladybird/commit/af5290b41b0788f5aef3bd57fc697824256948fc) | 11:24:00 | Meta: Extend the python lexer with some more APIs | 1 | Not selected (tooling/docs) | Message/files | — |
| [4a9deb3afabb](https://github.com/LadybirdBrowser/ladybird/commit/4a9deb3afabb158bb395a62b139f58aba9f4a11c) | 11:24:00 | Meta: Combine Lexer's consume_specific_char and consume_specific_string | 2 | Not selected (tooling/docs) | Message/files | — |
| [66c10ed1906b](https://github.com/LadybirdBrowser/ladybird/commit/66c10ed1906b0c2f29fde3304f7751477ab71a76) | 10:42:57 | LibWeb: Generate `&lt;font-weight-absolute&gt; parsing | 2 | Deferred | Message/files | css/ |
| [0d75d66f2ec6](https://github.com/LadybirdBrowser/ladybird/commit/0d75d66f2ec66824a64e08f0bfec6dcfde9d0b5b) | 10:42:57 | Meta: Handle bracketed range notations in CSS value grammar | 4 | Not selected (tooling/docs) | Message/files | — |
| [521beb5a96fb](https://github.com/LadybirdBrowser/ladybird/commit/521beb5a96fb08f0094301282c90c2a625fc76df) | 10:42:57 | Meta: Implement code generation for CSS keyword values | 4 | Not selected (tooling/docs) | Message/files | — |
| [9a3f2b23a13a](https://github.com/LadybirdBrowser/ladybird/commit/9a3f2b23a13a9546fbe1ca79268aa8acac1b3ff7) | 10:42:57 | LibWeb: Add method to parse specific CSS keyword | 6 | Already covered | Detailed | css/parser_value_logic.v; css/parser_rules_selectors.v |
| [44ad7e30b47b](https://github.com/LadybirdBrowser/ladybird/commit/44ad7e30b47be20788e53a9f22f22987c90a289a) | 10:42:57 | LibWeb: Generate `&lt;symbol&gt;` parsing | 4 | Deferred | Message/files | css/; generator/build workflow |
| [dd9f0b883812](https://github.com/LadybirdBrowser/ladybird/commit/dd9f0b88381208f08092c898d76a73ac2ad1a35d) | 10:42:57 | Meta: Implement code generation for CSS custom ident value blacklists | 4 | Not selected (tooling/docs) | Message/files | — |
| [09418e8c7785](https://github.com/LadybirdBrowser/ladybird/commit/09418e8c7785e7902f54c7bcc5114371a757f1a1) | 10:42:57 | Meta: Implement CSS value type parsing code generation | 10 | Not selected (tooling/docs) | Message/files | — |
| [8849435d6f23](https://github.com/LadybirdBrowser/ladybird/commit/8849435d6f2354dafe206f54e92bc77d15fc331b) | 10:42:57 | Meta+LibWeb: Initial scaffolding for CSS value type parsing code gen | 6 | Deferred | Message/files | native integration candidate; native build/binding integration; css/; generator/build workflow |
| [324ed5de0d2f](https://github.com/LadybirdBrowser/ladybird/commit/324ed5de0d2f0b5802a17a29468b1c468a79f47f) | 07:34:24 | LibWeb: Use an `OrderedHashMap` for pending :has() invalidations | 2 | Deferred | Message/files | css/ |
| [ba23d6a8ca17](https://github.com/LadybirdBrowser/ladybird/commit/ba23d6a8ca178442a43ef064b16fa2fd1b5ed7f6) | 02:54:11 | LibWeb: Fix abspos containing block for split inline ancestors | 3 | Deferred | Message/files | layout/ |
| [fc931c93a912](https://github.com/LadybirdBrowser/ladybird/commit/fc931c93a91237fb49216717ad04114d6b362626) | 02:54:11 | Tests: Cover abspos CB for inline-relative with block descendant | 2 | Skipped tests | Message/files | — |
| [329a26307d39](https://github.com/LadybirdBrowser/ladybird/commit/329a26307d39dcbb75c79195f0ba5b91ec614785) | 02:54:11 | LibWeb: Skip ::slotted matching for re-slotted slot elements | 2 | Deferred | Message/files | css/ |
| [21a1f4069163](https://github.com/LadybirdBrowser/ladybird/commit/21a1f40691637511e4ce54a0fe310cf117f0f2ae) | 02:54:11 | Tests: Cover ::slotted matching against re-slotted slot elements | 2 | Skipped tests | Message/files | — |
| [e9ed125bbe80](https://github.com/LadybirdBrowser/ladybird/commit/e9ed125bbe80aa642d440a34791dff9522802685) | 02:53:14 | LibWeb: Don't fan sibling structural invalidation into descendants | 5 | Deferred | Message/files | dom/ |
| [5e2474e8c995](https://github.com/LadybirdBrowser/ladybird/commit/5e2474e8c995efafe38a952e4d3ee1a22f124677) | 02:53:14 | Tests: Cover sibling structural invalidation fanout | 2 | Skipped tests | Message/files | — |
| [8f3992526db5](https://github.com/LadybirdBrowser/ladybird/commit/8f3992526db52e087e4ecd85d262f6b5c6d6523e) | 02:34:07 | LibWeb: Avoid unnecessary scrollbar allocation during hit testing | 1 | Already covered | Detailed | layout/viewport_paint_bridge.v |
| [e495db44d575](https://github.com/LadybirdBrowser/ladybird/commit/e495db44d575c60b3a81dd18927493adcf404cf8) | 02:33:35 | LibWeb: Notify only affected layout nodes when a CSS image loads | 6 | Existing partial | Detailed | layout/node.v |
| [d9f93013c992](https://github.com/LadybirdBrowser/ladybird/commit/d9f93013c99219f99ed9ff2c98db31de3d3e1260) | 02:33:35 | LibWeb: Make `ImageStyleValue::Client` work with const ImageStyleValues | 2 | Already covered | Detailed | css/image_color_values.v |
| [4762c4fa5ce6](https://github.com/LadybirdBrowser/ladybird/commit/4762c4fa5ce688c63b5518f3f955ecf50d00c89d) | 02:12:44 | LibWeb: Add incremental HTML parsing | 25 | Existing partial | Detailed | html/incremental_document_parser.v; html/html_parser_fragment.v; dom/shadow_mutation_misc.v; html/html_tokenizer.v |
| [01fa8a27ac68](https://github.com/LadybirdBrowser/ladybird/commit/01fa8a27ac681db5d3ac6d094399276180f08a25) | 02:12:44 | LibWeb: Extract HTMLParser::run_until_completion() | 2 | Already covered | Detailed | html/html_parser.v; html/incremental_document_parser.v |
| [f499edefae5e](https://github.com/LadybirdBrowser/ladybird/commit/f499edefae5e68c6576f3e8b690e4ba42636d385) | 02:12:44 | LibWeb: Track whether HTMLParser is script-created | 5 | Already covered | Detailed | html/html_parser.v; html/html_parser_fragment.v; dom/document.v |
| [c8368882b8c3](https://github.com/LadybirdBrowser/ladybird/commit/c8368882b8c3be447cd0771dd629a267e0406c5d) | 02:12:44 | LibWeb: Allow tokenizer to run out of characters mid-tokenization | 2 | Already covered | Detailed | html/html_tokenizer.v |
| [c439f810f260](https://github.com/LadybirdBrowser/ladybird/commit/c439f810f26082f7a5965a9a4adf4439eabb35e8) | 02:12:44 | LibWeb: Track input stream closed state in HTMLTokenizer | 2 | Already covered | Detailed | html/html_tokenizer.v; html/html_parser.v |
| [9375499e52ab](https://github.com/LadybirdBrowser/ladybird/commit/9375499e52aba924e39dc34645d3ebd7ff7b5882) | 02:12:44 | LibTextCodec: Add streaming decoder | 4 | Translated partially | Detailed | encoding/text_decoder.v; encoding/text_decoder_stream.v; html/body_text_stream.v |

### 2026-04-28

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [c61066c0ae41](https://github.com/LadybirdBrowser/ladybird/commit/c61066c0ae415aeace5d8e108e3fe25371623c22) | 23:07:11 | LibIPC: Dont VERIFY when encoding placeholder TransportHandles | 1 | Deferred | Message/files | native host IPC |
| [14c9b261f907](https://github.com/LadybirdBrowser/ladybird/commit/14c9b261f90707bbbe52cbaff3e6e80d859de572) | 20:54:47 | AK: Disallow constructing a JsonValue from a ByteString | 1 | Deferred | Message/files | native containers/utilities |
| [8664eac047ef](https://github.com/LadybirdBrowser/ladybird/commit/8664eac047ef3336c39843666043a1571ac2475a) | 20:54:47 | AK: Protect AK's JSON parser against invalid UTF-8 | 3 | Deferred | Detailed | libjs/json_parse.v |
| [d48db4e88149](https://github.com/LadybirdBrowser/ladybird/commit/d48db4e881491a9a006b9ff76d0a824af8515da0) | 17:17:09 | LibWeb: Implement TextDecoderStream | 11 | Existing partial | Detailed | encoding/text_decoder_stream.v; encoding/text_decoder.v; html/body_text_stream.v; html/blob_text_stream.v |
| [e629e6a3235e](https://github.com/LadybirdBrowser/ladybird/commit/e629e6a3235e60e72d5657faf45804f086468797) | 17:17:09 | LibWeb: Extract TextDecoderCommon mixin into its own files | 8 | Already covered | Detailed | encoding/text_decoder.v; encoding/text_decoder_stream.v |
| [57d9668bcaf0](https://github.com/LadybirdBrowser/ladybird/commit/57d9668bcaf03deabb507398b494dac1b7b41d9e) | 17:06:29 | LibWeb: Don't treat first @media rule evaluation as a flip | 2 | Deferred | Message/files | css/ |
| [f10f651e4969](https://github.com/LadybirdBrowser/ladybird/commit/f10f651e496997c40aff5578c46aa8901c883b2b) | 17:06:29 | LibWeb: Don't treat first media-query evaluation as a flip | 6 | Deferred | Message/files | css/; dom/ |
| [3b098c08eaed](https://github.com/LadybirdBrowser/ladybird/commit/3b098c08eaed55d5f35884dceae98b9c76d11e18) | 17:06:29 | Tests: Cover media-query first-evaluation invalidation behavior | 6 | Skipped tests | Message/files | — |
| [f5bb5d079732](https://github.com/LadybirdBrowser/ladybird/commit/f5bb5d079732063dd9d468c47daaaff1b345e9e3) | 14:14:44 | LibWeb: Don't tear down an active effect saveLayer during culling check | 5 | Deferred | Message/files | painting/ |
| [ce5d0bdfc7a6](https://github.com/LadybirdBrowser/ladybird/commit/ce5d0bdfc7a607224fe8c206fe2c8597de4cf081) | 13:34:49 | LibWeb: Narrow :has descendant invalidation fanout | 29 | Deferred | Message/files | css/; dom/ |
| [356a369aa624](https://github.com/LadybirdBrowser/ladybird/commit/356a369aa624cffa55c3ef793856d97dcd595ee8) | 13:34:49 | LibWeb: Avoid descendant recomputes for same-parent moves | 5 | Deferred | Message/files | css/; dom/ |
| [11d9d4a7a598](https://github.com/LadybirdBrowser/ladybird/commit/11d9d4a7a598339f93ccde7579e44dd22ac52438) | 13:34:49 | LibWeb: Match attribute invalidation by presence and recent removal | 5 | Deferred | Message/files | dom/ |
| [9fae2bcff9eb](https://github.com/LadybirdBrowser/ladybird/commit/9fae2bcff9eb6bcc255fb8372ffbf3cd60c26085) | 13:34:49 | LibWeb: Avoid unrelated structural :has invalidation | 7 | Deferred | Message/files | css/; dom/ |
| [bacfbb4d9782](https://github.com/LadybirdBrowser/ladybird/commit/bacfbb4d9782a0f8e2f4bee6a5f517958e098a6e) | 13:34:49 | Tests: Cover structural style invalidation edge cases | 25 | Skipped tests | Message/files | — |
| [caad205467c5](https://github.com/LadybirdBrowser/ladybird/commit/caad205467c5a3d15c77adb072ca069006a86141) | 11:07:52 | LibWeb: Share singleton constructed stylesheet rule caches | 7 | Already covered | Detailed | css/cssom_rules.v; css/style_scope_cache.v |
| [eed76b361997](https://github.com/LadybirdBrowser/ladybird/commit/eed76b3619976ea4adf3b6df67a1c3165f9b5aa7) | 11:07:52 | LibWeb: Track rule scope outside MatchingRule | 5 | Deferred | Message/files | css/; dom/ |
| [b8e5f07eede0](https://github.com/LadybirdBrowser/ladybird/commit/b8e5f07eede09733add1ae35ad6dd1bee2e21225) | 07:49:50 | LibWeb: Keep rule caches for CSSOM declaration changes | 6 | Already covered | Detailed | css/style_declarations.v; css/cssom_rules.v |
| [118802b3f036](https://github.com/LadybirdBrowser/ladybird/commit/118802b3f036de29ac8f6c13af067fe366a48f6b) | 07:49:50 | LibWeb: Scope media rule cache invalidation | 6 | Deferred | Message/files | dom/ |

### 2026-04-27

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [09d0278561a7](https://github.com/LadybirdBrowser/ladybird/commit/09d0278561a705442f97cbabd033aab6302ef12f) | 22:15:30 | LibWeb/CSS: Don't track @font-face rules as critical subresources | 6 | Already covered | Detailed | css/font_face_values.v |
| [70b74d3f17aa](https://github.com/LadybirdBrowser/ladybird/commit/70b74d3f17aa9a8a61c555b4083e8c76d944b6c4) | 21:54:24 | UI/Gtk: Fix wheel scroll position on Wayland | 1 | Deferred | Message/files | browserapp/; V/UI2 host integration |
| [b6ffd51d1ca0](https://github.com/LadybirdBrowser/ladybird/commit/b6ffd51d1ca0497aca8ee55a83a361a7ea5c73b7) | 19:44:56 | LibWeb: Pause tokenizer at a CR right before the insertion point | 6 | Already covered | Detailed | html/html_tokenizer.v |
| [aad66085b365](https://github.com/LadybirdBrowser/ladybird/commit/aad66085b36510a92b878f336e619d073393c4b2) | 18:58:54 | LibWeb: Remove unused m_skip_event_loop_processing_steps flag | 2 | Already covered | Detailed | html/event_loop.v |
| [b3ecb3c6da8c](https://github.com/LadybirdBrowser/ladybird/commit/b3ecb3c6da8cd1023f158d105208765e9b5b1eb0) | 17:06:01 | LibWeb/CSS: Implement stroke-dasharray interpolation | 3 | Already covered | Detailed | css/computed_interpolation.v |
| [737691c43aef](https://github.com/LadybirdBrowser/ladybird/commit/737691c43aef0de729b5a310e86dbbf12eee9259) | 16:02:49 | LibWeb: Keep worker startup reachable until script load completes | 12 | Existing partial | Detailed | html/environments.v; html/workers.v; worker/web_worker_client.v |
| [c44c36416ef3](https://github.com/LadybirdBrowser/ladybird/commit/c44c36416ef316cac8739c39dea7ac42904b5b97) | 16:02:19 | LibWeb: Preserve old insertion points across reentrant scripts | 5 | Already covered | Detailed | html/html_tokenizer.v; html/html_parser.v; html/html_parser_modes.v; html/html_parser_foreign.v |
| [c9fa97190586](https://github.com/LadybirdBrowser/ladybird/commit/c9fa971905862fcb2340397b4e64e2361a12ab1e) | 15:24:13 | LibWeb: Don't strand a fresh navigation behind a sync history step | 3 | Already covered | Detailed | html/traversable_navigable.v |
| [e5b9dbbe966e](https://github.com/LadybirdBrowser/ladybird/commit/e5b9dbbe966ecfb59efc311e6f406aa4a75be96c) | 15:24:13 | LibWeb: Run inform_the_navigation_api_about_aborting inline | 1 | Already covered | Detailed | html/navigable.v |
| [d1d739b53324](https://github.com/LadybirdBrowser/ladybird/commit/d1d739b53324594f0d58bf7c608a2ebc704aa415) | 14:22:11 | LibWeb: Clear stale layout descendants for skipped subtrees | 9 | Already covered | Detailed | layout/document_tree_builder.v |
| [97b6ea8bbe65](https://github.com/LadybirdBrowser/ladybird/commit/97b6ea8bbe65bae0de4f99d06f7b983a7fae629e) | 14:22:11 | LibWeb: Honor skipped children in shadow-including traversal | 1 | Already covered | Detailed | dom/node.v |
| [df481377fdf2](https://github.com/LadybirdBrowser/ladybird/commit/df481377fdf2d0cd1d729d019a9cb11bde1eb2a8) | 13:38:48 | LibGfx: Add the mimalloc allocator shim to liblagom-gfx.so | 1 | Deferred | Message/files | platform/; painting/ |
| [38ef7e018002](https://github.com/LadybirdBrowser/ladybird/commit/38ef7e018002ec3794a2aa9b695b29feb58f205f) | 12:03:39 | LibWeb: Guard MiddleButtonScrollHandler destructor against stale layout | 1 | Existing partial | Detailed | page/middle_button_scroll.v; page/event_handler.v |
| [37130e730011](https://github.com/LadybirdBrowser/ladybird/commit/37130e73001186c18fda58ba88e33b71e755306e) | 08:30:57 | LibWeb: Don't apply connect-src to top-level navigation | 3 | Already covered | Detailed | contentsecuritypolicy/directive_operations.v |
| [73812e12d2f3](https://github.com/LadybirdBrowser/ladybird/commit/73812e12d2f3f1b4ccc2187ec9f81d0c7b47cd01) | 06:39:37 | LibJS: Fast path Array.prototype.indexOf on packed arrays | 2 | Translated | Detailed | libjs/collection_intrinsics.v; libjs/array_search_reads.v; libjs/array_object.v; libjs/interpreter.v |
| [e65e85cb8ca1](https://github.com/LadybirdBrowser/ladybird/commit/e65e85cb8ca171d071d99cd055bc5f03166626d9) | 06:04:11 | LibJS: Materialize arguments object for shorthand `{ arguments }` | 4 | Translated | Detailed | libjs/arguments_elision.v; libjs/arguments_object.v; libjs/register_bindings.v; libjs/scope_collector.v |
| [c1bc0cdfa939](https://github.com/LadybirdBrowser/ladybird/commit/c1bc0cdfa93901b9114ae6a13612162f4fb869fc) | 06:04:11 | LibJS: Allocate local variable indices in source order | 14 | Translated | Detailed | libjs/scope_collector.v; libjs/register_bindings.v |
| [010deec5784c](https://github.com/LadybirdBrowser/ladybird/commit/010deec5784cb1dc16bb98b52e244bb1d1d906df) | 06:04:11 | LibJS: Build functions_to_initialize in source order | 8 | Translated partially | Detailed | libjs/bytecode_generator.v; libjs/scope_collector.v; libjs/ecmascript_function.v; libjs/script_evaluation.v; libjs/module_execution.v; see source review/candidates |
| [30394ece8d39](https://github.com/LadybirdBrowser/ladybird/commit/30394ece8d396c4568980ba2dfbb3a1130c1392c) | 06:04:11 | LibJS: Use natural source positions for parser-synthesized identifiers | 43 | Already covered | Detailed | libjs/parser.v; libjs/expressions.v; libjs/declarations.v; libjs/PORT_STATUS.md |
| [cec0be6f3dd1](https://github.com/LadybirdBrowser/ladybird/commit/cec0be6f3dd1b009084877963b5ae1060fce569b) | 06:04:11 | LibJS: Replace in_property_key_context flag with explicit consume helper | 5 | Already covered | Detailed | libjs/parser.v; libjs/expressions.v; libjs/declarations.v |
| [53fa1b19f127](https://github.com/LadybirdBrowser/ladybird/commit/53fa1b19f1279d59b63d0f067c2669260ee4b4c8) | 01:04:07 | LibWeb: Make external SVG script fetches async | 5 | Translated partially | Detailed | html/svg_script_element.v; html/html_parser.v; html/html_parser_foreign.v; dom/document.v |

### 2026-04-26

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [057fb2b0c556](https://github.com/LadybirdBrowser/ladybird/commit/057fb2b0c556eea8d6747a7fa2185044dc036abe) | 22:44:42 | LibWeb: Run unloading cleanup steps during document unload | 1 | Already covered | Detailed | dom/document.v |
| [141063e91d5f](https://github.com/LadybirdBrowser/ladybird/commit/141063e91d5f4392cd633f8a38c7f8ad9201370a) | 19:51:52 | LibJS: Precompile top-level IIFEs off-thread | 5 | Deferred | Message/files | libjs/ |
| [4a7dc45b3f00](https://github.com/LadybirdBrowser/ladybird/commit/4a7dc45b3f008018db791750b109e2634f36f598) | 19:51:52 | LibWeb+LibJS: Compile fetched top-level JS off-thread | 12 | Deferred | Message/files | libjs/; html/ |
| [0d120019df62](https://github.com/LadybirdBrowser/ladybird/commit/0d120019df622f805d7211742b8f5af56cadc3ab) | 19:51:52 | LibJS: Resolve VM constants during executable creation | 5 | Deferred | Message/files | libjs/ |
| [56625c13d74c](https://github.com/LadybirdBrowser/ladybird/commit/56625c13d74ceaf950d884f224ccce0721b3f401) | 19:51:52 | LibJS: Defer function data materialization | 4 | Deferred | Message/files | libjs/ |
| [63d6ef10262d](https://github.com/LadybirdBrowser/ladybird/commit/63d6ef10262d776e9bd9f62474b0df9deea29c28) | 19:51:52 | LibJS: Track nested function ids during Rust parsing | 5 | Deferred | Message/files | libjs/ |
| [70ac025effb0](https://github.com/LadybirdBrowser/ladybird/commit/70ac025effb045d546a32d8877a881ed8f0d805e) | 16:48:29 | LibWeb: Implement the speculative HTML parser | 19 | Existing partial | Detailed | html/speculative_html_parser.v; html/html_parser.v; html/html_parser_modes.v; html/preload_entry.v; html/html_link_element.v; see source review/candidates |
| [0749a65a78ea](https://github.com/LadybirdBrowser/ladybird/commit/0749a65a78eab9219c8a2c276743bc987d6687a2) | 16:33:15 | LibWeb: Delay document load event for image-set() candidate fetches | 1 | Deferred | Message/files | css/ |
| [03d1b3735443](https://github.com/LadybirdBrowser/ladybird/commit/03d1b3735443767f874fd584ad646185e7756bad) | 15:59:52 | RequestServer: Pre-resolve preconnect handles via our DNS resolver | 2 | Deferred | Detailed | requestserver/curl_request.v; requestserver/curl_connection.v; loader/resource_loader.v; html/html_link_element.v |
| [6f4096a4ca71](https://github.com/LadybirdBrowser/ladybird/commit/6f4096a4ca711c1d277d6ca5fe0355bad74732c2) | 15:59:52 | LibDNS: Run getaddrinfo on a thread pool to avoid event-loop freezes | 5 | Deferred | Detailed | requestserver/curl_request.v; requestserver/curl_connection.v; browsernet/cancellable_transport.h |
| [f310c222cb9e](https://github.com/LadybirdBrowser/ladybird/commit/f310c222cb9e23c797ce86a0cba3e58c62637aad) | 15:59:52 | LibDNS: Honor negative-cache hits for completed lookups | 1 | Deferred | Detailed | requestserver/curl_request.v; requestserver/curl_connection.v; loader/resource_loader.v |
| [072a3bdb90af](https://github.com/LadybirdBrowser/ladybird/commit/072a3bdb90af9af7f48839c02551cb10de7ae26e) | 15:59:52 | RequestServer: Add diagnostic wire-activity logging | 8 | Deferred | Message/files | native containers/utilities; native integration candidate; native resolver integration; browserapp/; V/UI2 host integration; see source review/candidates |
| [7beac5521068](https://github.com/LadybirdBrowser/ladybird/commit/7beac5521068dd7f3dfd8d46c5cd57c7d6c5ab09) | 15:50:58 | LibWeb/Bindings: Pass exact typed array types through WebIDL bindings | 18 | Deferred | Message/files | encoding/; geometry/; html/; webaudio/; generator/build workflow |
| [54244f9e4a7b](https://github.com/LadybirdBrowser/ladybird/commit/54244f9e4a7b8d2cee754f91991aaf2f7fa5172d) | 15:49:19 | LibWeb: Re-evaluate picture source set on source mutations | 4 | Translated | Detailed | dom/element.v; html/document_elements.v; html/event_loop.v; dom/node.v; html/html_image_element.v |
| [6bb037aec741](https://github.com/LadybirdBrowser/ladybird/commit/6bb037aec741acc7ecb2d095f8a84ffa586a845d) | 14:14:43 | LibWeb: Skip backward sibling invalidation when no child needs it | 6 | Deferred | Message/files | dom/ |
| [08dd93a8e04f](https://github.com/LadybirdBrowser/ladybird/commit/08dd93a8e04f63aa2eb4dd04a8e39924e3447166) | 14:14:43 | LibWeb: Count previous-sibling visits during style invalidation | 3 | Deferred | Message/files | dom/; internals/ |
| [4780d25df5a9](https://github.com/LadybirdBrowser/ladybird/commit/4780d25df5a973d0b693f8517f1f6ce0c4a47fd2) | 11:29:56 | AsmIntGen: Avoid aarch64 helper-call bridge moves | 3 | Deferred | Message/files | libjs/ |
| [f90710e5717b](https://github.com/LadybirdBrowser/ladybird/commit/f90710e5717b121f3c6dcdfb06857d145bc39ac3) | 11:29:56 | AsmIntGen: Bias the allocator toward cheap x86_64 encodings | 2 | Deferred | Message/files | libjs/ |
| [928a9dfbf727](https://github.com/LadybirdBrowser/ladybird/commit/928a9dfbf7274458e387205c77c95ed55f1c1bc2) | 11:29:56 | LibJS+AsmIntGen: Retire the positional t0..t8 / ft0..ft3 DSL aliases | 5 | Deferred | Message/files | libjs/ |
| [3950e434cb99](https://github.com/LadybirdBrowser/ladybird/commit/3950e434cb99055951cddb151bf3040581de6091) | 11:29:56 | LibJS: Migrate the asm-managed Call handler to named DSL temporaries | 1 | Deferred | Message/files | libjs/ |
| [e8cd0ef7b8f4](https://github.com/LadybirdBrowser/ladybird/commit/e8cd0ef7b8f4904f21f3298600bcb0fcad3ba26a) | 11:29:56 | LibJS: Migrate ObjectPropertyIteratorNext to named DSL temporaries | 1 | Deferred | Message/files | libjs/ |
| [d930f135d218](https://github.com/LadybirdBrowser/ladybird/commit/d930f135d218a5d5828276edfd3475ffd9a3657b) | 11:29:56 | LibJS: Migrate GetByValue to named DSL temporaries | 1 | Deferred | Message/files | libjs/ |
| [5015715c9d4a](https://github.com/LadybirdBrowser/ladybird/commit/5015715c9d4aa851ed44c5440a4ce6c367321a53) | 11:29:56 | LibJS: Migrate PutByValue to named DSL temporaries | 1 | Deferred | Message/files | libjs/ |
| [f816e43fbb48](https://github.com/LadybirdBrowser/ladybird/commit/f816e43fbb48fc40be497d3732a812c82c0cbde5) | 11:29:56 | LibJS: Migrate string builtins and the utf16-code-unit load macro | 1 | Deferred | Message/files | libjs/ |
| [f0db84b1aeef](https://github.com/LadybirdBrowser/ladybird/commit/f0db84b1aeef7bbc5bbe5a36e98e0af1b69686a1) | 11:29:56 | LibJS: Migrate GetLength, GetGlobal, SetGlobal to named DSL temporaries | 1 | Deferred | Message/files | libjs/ |
| [85e6930806a9](https://github.com/LadybirdBrowser/ladybird/commit/85e6930806a94e413a3156b2560853e6c8dc0f85) | 11:29:56 | LibJS: Migrate GetById and PutById to named DSL temporaries | 1 | Deferred | Message/files | libjs/ |
| [8259a229d536](https://github.com/LadybirdBrowser/ladybird/commit/8259a229d536851bebbf18efc0b0523555ab3e1a) | 11:29:56 | LibJS: Migrate validate_callee_builtin and Math builtins | 1 | Deferred | Message/files | libjs/ |
| [9e6a2055753b](https://github.com/LadybirdBrowser/ladybird/commit/9e6a2055753b59d4932855b8c1ea3b4da6cc4795) | 11:29:56 | LibJS: Migrate Div and Mod handlers to named DSL temporaries | 3 | Deferred | Message/files | libjs/ |
| [a124af2abbd3](https://github.com/LadybirdBrowser/ladybird/commit/a124af2abbd32d17c4d532fbfb6a810ec32775e8) | 11:29:56 | LibJS: Migrate walk_env_chain and the binding handlers | 1 | Deferred | Message/files | libjs/ |
| [bb23e784dcf1](https://github.com/LadybirdBrowser/ladybird/commit/bb23e784dcf19e8623b93811b63c2151fbfe5428) | 11:29:56 | LibJS: Migrate bitwise/UnaryPlus path and coerce_to_int32s macro | 1 | Deferred | Message/files | libjs/ |
| [3a9661aa22ab](https://github.com/LadybirdBrowser/ladybird/commit/3a9661aa22abdcf00207dbf0c4144fe832ec299b) | 11:29:56 | LibJS: Migrate equality handlers and their core macros | 1 | Deferred | Message/files | libjs/ |
| [86476e80e079](https://github.com/LadybirdBrowser/ladybird/commit/86476e80e0791cc57fc5d6d47696590da8fca3c3) | 11:29:56 | LibJS: Migrate Add/Sub/Mul, comparisons, and their core macros | 1 | Deferred | Message/files | libjs/ |
| [123616d8efa3](https://github.com/LadybirdBrowser/ladybird/commit/123616d8efa38efd3db87b0fd98ed8feaa820e6b) | 11:29:56 | LibJS: Migrate scratch-using helper macros to macro-local temps | 1 | Deferred | Message/files | libjs/ |
| [a19ae4497757](https://github.com/LadybirdBrowser/ladybird/commit/a19ae44977573a37f6aa02eb26029132f41e44f3) | 11:29:56 | LibJS: Migrate PostfixIncrement/PostfixDecrement/UnaryMinus/ToInt32 | 1 | Deferred | Message/files | libjs/ |
| [7fcaace5e849](https://github.com/LadybirdBrowser/ladybird/commit/7fcaace5e849b0351782ae74f2c1a4c45b5d4f57) | 11:29:56 | LibJS: Migrate ThrowIf*/BitwiseNot/Shift* to named DSL temporaries | 1 | Deferred | Message/files | libjs/ |
| [ddc5b995e5d5](https://github.com/LadybirdBrowser/ladybird/commit/ddc5b995e5d592746ad95bcc9195df8f46834480) | 11:29:56 | LibJS: Migrate Increment/Decrement/Not/Return/End and friends | 1 | Deferred | Message/files | libjs/ |
| [979094827999](https://github.com/LadybirdBrowser/ladybird/commit/979094827999f0b83f449273a16f8f33548152b9) | 11:29:56 | LibJS: Migrate JumpIf/JumpTrue/JumpFalse to named DSL temporaries | 1 | Deferred | Message/files | libjs/ |
| [3d5b5602b4d3](https://github.com/LadybirdBrowser/ladybird/commit/3d5b5602b4d3050f4cac6e576ec7ab71a849d897) | 11:29:56 | LibJS: Migrate simple jump handlers to named DSL temporaries | 1 | Deferred | Message/files | libjs/ |
| [f1f7039d1049](https://github.com/LadybirdBrowser/ladybird/commit/f1f7039d1049d4795aa9b54fca6f7c37719f0a50) | 11:29:56 | LibJS: Migrate Mov/Mov2/Mov3 handlers to named DSL temporaries | 1 | Deferred | Message/files | libjs/ |
| [197ed3de2426](https://github.com/LadybirdBrowser/ladybird/commit/197ed3de24263b69cd5852def03aef1b942379e4) | 11:29:56 | AsmIntGen: Add register allocator for named DSL temporaries | 5 | Deferred | Message/files | libjs/ |
| [63b356e38a9f](https://github.com/LadybirdBrowser/ladybird/commit/63b356e38a9f9bd90d695cf38f3237973b1b1279) | 11:29:56 | AsmIntGen: Accept `temp` and `ftemp` declarations in the DSL | 4 | Deferred | Message/files | libjs/ |
| [90bc456305c4](https://github.com/LadybirdBrowser/ladybird/commit/90bc456305c47d96b18455800372b3d11748d1fb) | 11:29:56 | AsmIntGen: Reserve aarch64 codegen scratch outside the DSL temp pool | 2 | Deferred | Message/files | libjs/ |
| [f1afb0134582](https://github.com/LadybirdBrowser/ladybird/commit/f1afb013458275bcd77cccfa40e1f52e129a3965) | 11:29:56 | AsmIntGen: Add InstructionInfo metadata table | 2 | Deferred | Message/files | libjs/ |
| [b1ccab81adac](https://github.com/LadybirdBrowser/ladybird/commit/b1ccab81adac20b249ebbcbc54abd292bb467ac1) | 08:44:45 | LibWeb: Replace spin_until in HTMLParser::handle_text with async resume | 6 | Already covered | Detailed | html/html_parser.v; html/html_parser_modes.v; html/html_parser_fragment.v; dom/document.v |
| [13c81b4636f5](https://github.com/LadybirdBrowser/ladybird/commit/13c81b4636f57bb28832ed763b15328b6599c1a1) | 08:40:58 | Tests: Split CI-timing-out structural-* stress tests by mode | 42 | Skipped tests | Message/files | — |
| [89e5deb7b982](https://github.com/LadybirdBrowser/ladybird/commit/89e5deb7b9829e264b6efcec0786af88d1d0a794) | 08:40:58 | LibWeb: Centralize style scope lookup for invalidation | 6 | Deferred | Message/files | dom/; layout/ |
| [89c0b124e46c](https://github.com/LadybirdBrowser/ladybird/commit/89c0b124e46c368ec7339c7a0782f68744bf8e6c) | 08:40:58 | Tests: Report invalidation counters without PASS/FAIL judgment | 4 | Skipped tests | Message/files | — |
| [2ff002b0bb40](https://github.com/LadybirdBrowser/ladybird/commit/2ff002b0bb404afd857ab23426b3fa5c989c7ce9) | 08:40:58 | LibWeb: Invalidate dir=auto descendant styles on text mutation | 3 | Already covered | Detailed | dom/character_nodes.v |
| [ecd5c7d82ed1](https://github.com/LadybirdBrowser/ladybird/commit/ecd5c7d82ed1ccde684780f562838019ef596e26) | 08:40:58 | LibWeb: Recompute dir=auto ancestor style on character data mutation | 1 | Already covered | Detailed | dom/character_nodes.v |
| [5ff832081d65](https://github.com/LadybirdBrowser/ladybird/commit/5ff832081d658c58c180561f0ed2e2c3b9448d2d) | 08:40:58 | LibWeb: Make :dir() and :lang() invalidation cross shadow boundaries | 4 | Deferred | Message/files | dom/ |
| [43f20214849e](https://github.com/LadybirdBrowser/ladybird/commit/43f20214849e6ae79b7e343417817a1c563f013c) | 08:40:58 | LibWeb: Recompute shadow part style when exportparts changes | 2 | Already covered | Detailed | dom/element.v |
| [48c4a254a6da](https://github.com/LadybirdBrowser/ladybird/commit/48c4a254a6da831a9edb202bc8f66e104a410326) | 08:40:58 | LibWeb: Recompute style when an element's part attribute changes | 3 | Already covered | Detailed | dom/element.v |
| [996080eeea0e](https://github.com/LadybirdBrowser/ladybird/commit/996080eeea0eba07a3df783b913ba3a728c2cbb7) | 08:40:58 | LibWeb: Recompute style for slottables when slot assignment changes | 9 | Already covered | Detailed | dom/shadow_mutation_misc.v |
| [09c0caf9862e](https://github.com/LadybirdBrowser/ladybird/commit/09c0caf9862e38cecf19d2adcb4f003fe2e1e2e7) | 08:40:58 | LibWeb: Build invalidation sets from ::slotted() simple selectors | 5 | Deferred | Message/files | css/ |
| [7d6f77bdf36e](https://github.com/LadybirdBrowser/ladybird/commit/7d6f77bdf36eb51c46b27a31e38718906596a5da) | 08:40:58 | LibWeb: Recompute style for descendants when dir/lang changes | 2 | Already covered | Detailed | dom/element.v |
| [3cbe6bc89a02](https://github.com/LadybirdBrowser/ladybird/commit/3cbe6bc89a02cc7ce7ec1ca309dfc320c4ecd051) | 08:40:58 | LibWeb: Schedule attribute :has() walks on outer scopes too | 6 | Deferred | Message/files | dom/ |
| [fead65d9b2ef](https://github.com/LadybirdBrowser/ladybird/commit/fead65d9b2ef36ca5a9b9b511445e80fcb5b5580) | 08:40:58 | LibWeb: Recurse into ::slotted() args when collecting :has() metadata | 4 | Deferred | Message/files | css/ |
| [85a9239fafdf](https://github.com/LadybirdBrowser/ladybird/commit/85a9239fafdf868e936397e62b34e8139b279bf9) | 08:40:58 | LibWeb: Make :has() invalidation reach ::slotted/:host rules | 5 | Deferred | Message/files | css/ |
| [60113a3be2ee](https://github.com/LadybirdBrowser/ladybird/commit/60113a3be2eec034dfaafd8a731d1e49fe4c81ef) | 08:40:58 | LibWeb: Schedule attribute :has() walks on enclosing shadow scopes | 4 | Deferred | Message/files | dom/ |
| [bc4ff9038aa7](https://github.com/LadybirdBrowser/ladybird/commit/bc4ff9038aa7f3e4f6fd618c832499b367811b81) | 08:40:58 | LibWeb: Schedule :has() walks on enclosing shadow scopes for inserts | 7 | Deferred | Message/files | dom/ |
| [b8573eba6fb3](https://github.com/LadybirdBrowser/ladybird/commit/b8573eba6fb30697aa811c2450d05d5a8b68a40b) | 08:40:58 | LibWeb: Use document scope for invalidation in user-agent shadow trees | 7 | Deferred | Message/files | dom/ |
| [5461b44d040f](https://github.com/LadybirdBrowser/ladybird/commit/5461b44d040f0250d79cd862382310524335100b) | 08:40:58 | LibWeb: Invalidate shadow subtree on host attribute change | 2 | Deferred | Message/files | dom/ |
| [5268b5a5b7ac](https://github.com/LadybirdBrowser/ladybird/commit/5268b5a5b7acf97825d40cb95bca255f2892dace) | 08:40:58 | LibWeb: Run :has() invalidation when character data is inserted | 5 | Deferred | Message/files | dom/ |
| [5904a21a565a](https://github.com/LadybirdBrowser/ladybird/commit/5904a21a565a7c6f8dc77e618190b697bed4c19d) | 08:40:58 | LibWeb: Clear pseudo-element style data when no rule matches | 11 | Translated | Detailed | css/computed_interpolation.v; css/style_computer.v |
| [89aadba4d20a](https://github.com/LadybirdBrowser/ladybird/commit/89aadba4d20ab778811d49b53614d33da87b543c) | 08:40:58 | Tests: Add structural style invalidation matrix | 31 | Skipped tests | Message/files | — |
| [428a12dc2511](https://github.com/LadybirdBrowser/ladybird/commit/428a12dc2511628c1d5977378adff88ac3794ae3) | 08:40:58 | Tests: Add style-attribute no-op invalidation counters test | 2 | Skipped tests | Message/files | — |
| [efb669677a6d](https://github.com/LadybirdBrowser/ladybird/commit/efb669677a6d0567fd35b878de749803efe9e323) | 08:40:58 | Tests: Add inserted-subtree style computation test | 2 | Skipped tests | Message/files | — |
| [d1ec38524adc](https://github.com/LadybirdBrowser/ladybird/commit/d1ec38524adc643cba0156a6c8aa0e0d22427c92) | 08:40:58 | Tests: Add child-state pseudo-class invalidation matrix | 2 | Skipped tests | Message/files | — |
| [dd702d8bebad](https://github.com/LadybirdBrowser/ladybird/commit/dd702d8bebad643c92280ecfa73acab05ebdf4e6) | 08:40:58 | Tests: Add child-change no-op invalidation counters test | 2 | Skipped tests | Message/files | — |
| [a870475f2ba6](https://github.com/LadybirdBrowser/ladybird/commit/a870475f2ba689c8088e8afb80ed532ce0b1b8a9) | 08:40:58 | LibWeb: Expose style recomputation counters through Internals | 4 | Deferred | Message/files | dom/; internals/ |

### 2026-04-25

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [7ecc89bd60d1](https://github.com/LadybirdBrowser/ladybird/commit/7ecc89bd60d11b12c8db91719b1c26c89d4e3c3e) | 23:26:44 | js: Expose a synchronous gc() function in the REPL and script global | 1 | Deferred | Message/files | native utility/CLI integration |
| [cf86a50430a0](https://github.com/LadybirdBrowser/ladybird/commit/cf86a50430a0731ffd03a048a4b536d5637ca6d4) | 23:26:13 | LibWeb: Deduplicate some fragment hit testing code | 1 | Deferred | Message/files | painting/ |
| [b27c6d68e8f3](https://github.com/LadybirdBrowser/ladybird/commit/b27c6d68e8f3dd406e46a506e64e32b8cd451f83) | 15:06:28 | LibWeb: Dedup @font-face fetches by source URL | 3 | Already covered | Detailed | css/font_face_values.v |
| [d90c5b295a0a](https://github.com/LadybirdBrowser/ladybird/commit/d90c5b295a0a1bd03a83ec4428c1b9cd28fe0509) | 15:06:28 | LibWeb: Honor text argument of FontFaceSet.load() / .check() | 3 | Already covered | Detailed | css/font_face_values.v |
| [db9c3b88f4f4](https://github.com/LadybirdBrowser/ladybird/commit/db9c3b88f4f4ee763043a661277ac4b9620d83f6) | 15:06:28 | LibIDL: Allow quoted-string defaults with whitespace in IDL parameters | 1 | Deferred | Message/files | native binding integration |
| [8c49029bb76a](https://github.com/LadybirdBrowser/ladybird/commit/8c49029bb76a9aee9e5d1aa659d789c00a36f972) | 15:06:28 | LibGfx+LibWeb: Only trigger @font-face loads from text shaping | 5 | Already covered | Detailed | layout/document_tree_builder.v; layout/text_node_chunks.v |
| [acabf765c1f1](https://github.com/LadybirdBrowser/ladybird/commit/acabf765c1f1d7ea788338a5975e6584fa24906d) | 15:06:28 | LibWeb+LibGfx: Defer @font-face fetches until a codepoint renders | 6 | Already covered | Detailed | css/font_face_values.v |
| [0de26af387f7](https://github.com/LadybirdBrowser/ladybird/commit/0de26af387f7041faf8afccddf3721ed7fda4c24) | 15:06:28 | Tests/LibWeb: Add tests for @font-face load behavior | 9 | Skipped tests | Message/files | — |
| [f916b3e11f69](https://github.com/LadybirdBrowser/ladybird/commit/f916b3e11f69b79644f3f1d1e2adba22b637c571) | 13:45:12 | LibWeb: Skip layout update in handle_mousemove when not needed | 1 | Deferred | Detailed | page/event_handler.v; page/event_entry_points.v |
| [4f54b1631519](https://github.com/LadybirdBrowser/ladybird/commit/4f54b16315196053b0472c543c576a608dd0fa2e) | 12:54:18 | LibWeb: Preserve non-ASCII characters in canvas text preparation | 3 | Already covered | Detailed | html/canvas_rendering_algorithms.v; html/canvas_rendering_context_2d.v |
| [792a8c3a9c81](https://github.com/LadybirdBrowser/ladybird/commit/792a8c3a9c81b2931600876de831565d94edd753) | 12:54:10 | LibWeb: Accept image/avif as a supported image MIME type | 1 | Already covered | Detailed | platform/supported_image_types.v; html/supported_image_types.v; html/html_image_element.v; css/image_color_values.v |
| [0105d56e6c53](https://github.com/LadybirdBrowser/ladybird/commit/0105d56e6c5324a39749a1db24ee704196991bcc) | 12:54:10 | Tests: Add CSS image-set resolution reftest | 4 | Skipped tests | Message/files | — |
| [a226d778e657](https://github.com/LadybirdBrowser/ladybird/commit/a226d778e65771378046824cf280dca901d4ebd5) | 12:54:10 | LibWeb: Visit abstract list-style images | 1 | Existing partial | Detailed | layout/node.v |
| [c1fcb7dc3ee2](https://github.com/LadybirdBrowser/ladybird/commit/c1fcb7dc3ee2c970c0cf4a2e4a9a6ceca76a8b53) | 12:54:10 | Tests: Add CSS image-set background reftest | 2 | Skipped tests | Message/files | — |
| [61d79a1e47a2](https://github.com/LadybirdBrowser/ladybird/commit/61d79a1e47a215be993b5e31c5cf0dfbd8ac58f9) | 12:54:10 | LibWeb: Parse CSS image-set() | 18 | Existing partial | Detailed | css/parser_value_logic.v; v/parser_rules_selectors.v; css/image_color_values.v |
| [30f37d691cf1](https://github.com/LadybirdBrowser/ladybird/commit/30f37d691cf1a27bdff0115a1bc6e42f9268212a) | 12:54:10 | LibWeb: Share supported image MIME type list | 4 | Already covered | Detailed | platform/supported_image_types.v; html/supported_image_types.v; html/html_image_element.v; css/image_color_values.v |
| [9a275155c9f4](https://github.com/LadybirdBrowser/ladybird/commit/9a275155c9f48874b0ea9cf2d36781e3649755d8) | 12:54:10 | Tests: Import CSS image-set parsing WPT | 2 | Skipped tests | Message/files | — |
| [30f8e7f80cad](https://github.com/LadybirdBrowser/ladybird/commit/30f8e7f80cad5264e3c9a26fb5b62441d7abbcac) | 12:46:12 | LibWeb: Include non-auto cross margins in auto-margin resolution | 3 | Deferred | Message/files | layout/ |
| [2ed386801247](https://github.com/LadybirdBrowser/ladybird/commit/2ed38680124737f53b184046394823898268004a) | 10:02:49 | Meta: Replace GenerateCSSPropertyID with a python generator | 5 | Not selected (tooling/docs) | Message/files | — |
| [3580e2506c69](https://github.com/LadybirdBrowser/ladybird/commit/3580e2506c69c43f856af64de04dbb697a112211) | 10:02:49 | Meta: Replace GenerateCSSStyleProperties with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [d3d124b1d867](https://github.com/LadybirdBrowser/ladybird/commit/d3d124b1d867331eec2fe2b8e9a6395737aea594) | 10:02:49 | Meta: Replace GenerateCSSNumericFactoryMethods with a python generator | 6 | Not selected (tooling/docs) | Message/files | — |
| [399341c3de26](https://github.com/LadybirdBrowser/ladybird/commit/399341c3de267f5d2d6e51a204c57302b72db806) | 10:02:49 | Meta: Replace GenerateCSSPseudoElement with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [353846fe79a1](https://github.com/LadybirdBrowser/ladybird/commit/353846fe79a1435fb7918b4561829c85cc61df41) | 10:02:49 | Meta: Replace GenerateCSSMathFunctions with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [143f1bc34d5f](https://github.com/LadybirdBrowser/ladybird/commit/143f1bc34d5f88dfa03bb95f2810bff760d5fef5) | 10:02:49 | Meta: Replace GenerateCSSDescriptors with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [5fbf6f6801a6](https://github.com/LadybirdBrowser/ladybird/commit/5fbf6f6801a63692af62404c4542bcceaf43f8f2) | 10:02:49 | Meta: Replace GenerateCSSUnits with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [f2ead8b52066](https://github.com/LadybirdBrowser/ladybird/commit/f2ead8b52066949e8a65c41c19cd0ab042e0b63b) | 10:02:49 | Meta: Replace GenerateCSSMediaFeatureID with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [91022151d656](https://github.com/LadybirdBrowser/ladybird/commit/91022151d6560fd8518deb922ed74124d5650374) | 10:02:49 | Meta: Replace GenerateCSSPseudoClass with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [f7898d2c8b02](https://github.com/LadybirdBrowser/ladybird/commit/f7898d2c8b027f47b8e9ecf91e4015242e5e531f) | 10:02:49 | Meta: Replace GenerateCSSTransformFunctions with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [f9dc467cae53](https://github.com/LadybirdBrowser/ladybird/commit/f9dc467cae5328fbafc338d7f6652df8e1f22a91) | 10:02:49 | Meta: Replace GenerateCSSKeyword with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [f6a3ff388b3e](https://github.com/LadybirdBrowser/ladybird/commit/f6a3ff388b3e56615d04b257a2873b88dd111777) | 10:02:49 | Meta: Replace GenerateCSSEnvironmentVariable with a python generator | 4 | Not selected (tooling/docs) | Message/files | — |
| [4de5f3056b4f](https://github.com/LadybirdBrowser/ladybird/commit/4de5f3056b4f74fac80441d1299bf1a16e6acd02) | 10:02:49 | Meta: Replace GenerateCSSEnums with a python generator | 5 | Not selected (tooling/docs) | Message/files | — |
| [b6299144288f](https://github.com/LadybirdBrowser/ladybird/commit/b6299144288febe3f7580a504368002135b6e257) | 08:53:51 | LibWeb: Make TransferArrayBuffer zero-copy | 5 | Existing partial | Detailed | streams/queue.v; streams/readable_controller_operations.v; libjs/array_buffer_object.v; libjs/array_buffer_operations.v; libjs/data_block.v |
| [59bf30f17fe6](https://github.com/LadybirdBrowser/ladybird/commit/59bf30f17fe61b1d15563b1022335f92dae9b913) | 06:49:04 | LibWeb: Add AVIF and WebP to the Accept header for images | 3 | Already covered | Detailed | fetch/runtime.v |
| [49834ef78298](https://github.com/LadybirdBrowser/ladybird/commit/49834ef782980e80e40f80f49824384b629ee681) | 06:49:04 | Tests: Add test server endpoint that records the last request's headers | 1 | Skipped tests | Message/files | — |
| [eef11001ec3f](https://github.com/LadybirdBrowser/ladybird/commit/eef11001ec3ff4b3aed9f84ed00b6e3e32234fcd) | 06:47:47 | LibWeb: Avoid ref-count churn when diffing computed styles | 3 | Already covered | Detailed | css/borrowed_invalidation_values.v |
| [5d38e37a530f](https://github.com/LadybirdBrowser/ladybird/commit/5d38e37a530fe87eccfe86c080fc02b5a2c3be11) | 06:47:15 | UI/AppKit: Add missing AutocompleteRowModel text field initializer | 1 | Deferred | Message/files | browserapp/; V/UI2 host integration |
| [c66cab7e6b95](https://github.com/LadybirdBrowser/ladybird/commit/c66cab7e6b955b56d3c4964f1c540d27f17e21ad) | 04:21:36 | AK: Hide tentative HashTable bucket from iterators across ensure() | 2 | Deferred | Message/files | native containers/utilities |
| [0b9636fadfc9](https://github.com/LadybirdBrowser/ladybird/commit/0b9636fadfc9817149998c317a3d608049de55c5) | 04:11:18 | LibJS: Only cache TypedArray data pointers for owned buffers | 6 | Already covered | Detailed | libjs/typed_array.v; libjs/array_buffer_object.v |

### 2026-04-24

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [5d69c6d2b7eb](https://github.com/LadybirdBrowser/ladybird/commit/5d69c6d2b7eb7be60a30a6447db1648efa93d9f1) | 18:19:38 | LibWeb: Filter by font width before weight in font matching | 4 | Already covered | Detailed | css/font_face_values.v |
| [2ff967fd6fc0](https://github.com/LadybirdBrowser/ladybird/commit/2ff967fd6fc05404c022851b7bbdc3dae650d21b) | 18:19:38 | LibWeb: Track declared font width on `@font-face` rules | 4 | Already covered | Detailed | css/font_face_values.v |
| [5cefb14707f4](https://github.com/LadybirdBrowser/ladybird/commit/5cefb14707f46ea745e160eeffbc3edb9d452164) | 18:19:38 | LibWeb: Switch font to loading in `FontFace::load()` | 1 | Already covered | Detailed | css/font_face_values.v |
| [fdbdb0ecd283](https://github.com/LadybirdBrowser/ladybird/commit/fdbdb0ecd2837d10ff350363d820c23af7a074f0) | 18:17:23 | LibWebView+UI: Show an error page when we cannot sanitize a URL | 7 | Deferred | Detailed | V/UI2 browser navigation boundary (not fully mapped) |
| [83eda625d598](https://github.com/LadybirdBrowser/ladybird/commit/83eda625d59876d6f4590fce8d43392f438c00b0) | 18:17:23 | LibWebView: Remove new tab page URL from sanitize_urls API | 4 | Deferred | Detailed | V/UI2 browser settings/navigation boundary (not fully mapped) |
| [cc6e048bd6cd](https://github.com/LadybirdBrowser/ladybird/commit/cc6e048bd6cd4ea040d62fdf67d928d75ffb6f7e) | 18:08:29 | LibWeb+LibIDL: Remove support for #import directives during parsing | 527 | Deferred | Message/files | native binding integration; animations/; css/; clipboard/; compression/; see source review/candidates |
| [ba741994dd18](https://github.com/LadybirdBrowser/ladybird/commit/ba741994dd188820fb72d812207b389d256347a1) | 18:08:29 | LibIDL: Resolve parsed interfaces post parsing | 3 | Deferred | Message/files | native binding integration; generator/build workflow |
| [a153732a6471](https://github.com/LadybirdBrowser/ladybird/commit/a153732a64718740c44fa95cf3689f840192fc8b) | 18:08:29 | LibWeb: Parse support IDL files when generating bindings | 6 | Deferred | Message/files | native binding integration; native build/binding integration; generator/build workflow |
| [5f3812eccadd](https://github.com/LadybirdBrowser/ladybird/commit/5f3812eccaddcf0a8dbcda14e6c26f93b431be9d) | 18:08:29 | LibIDL: Drop unused imported module state | 2 | Deferred | Message/files | native binding integration |
| [0e55b0f87e1c](https://github.com/LadybirdBrowser/ladybird/commit/0e55b0f87e1cd622286e4d1541aa40ff7f755069) | 18:08:29 | LibWeb/Bindings: Derive includes from IDL references | 3 | Deferred | Message/files | native binding integration; generator/build workflow |
| [535b8f5b9be4](https://github.com/LadybirdBrowser/ladybird/commit/535b8f5b9be444235e721aa8a13ed7c883a542c3) | 18:08:29 | LibWeb/Bindings: Qualify generated C++ type names | 6 | Deferred | Message/files | native binding integration; domurl/; generator/build workflow |
| [4178ec0af4f3](https://github.com/LadybirdBrowser/ladybird/commit/4178ec0af4f357d154bccbd927e2c6621d3b06a0) | 18:08:29 | LibWeb/WebGL: Remove Extensions interface | 31 | Deferred | Message/files | native build/binding integration; webgl/; generator/build workflow |
| [83427086fa2a](https://github.com/LadybirdBrowser/ladybird/commit/83427086fa2afa0ba68db37602d0956d6fc64e39) | 18:08:29 | LibWeb/Bindings: Use IDL context to determine 'is platform object' | 2 | Not selected (tooling/docs) | Message/files | — |
| [83f4e0304565](https://github.com/LadybirdBrowser/ladybird/commit/83f4e0304565cf595d991ac1b1d7d45a0b68a08d) | 18:08:29 | LibWeb/Bindings: Batch BindingsGenerator over all IDL files | 2 | Not selected (tooling/docs) | Message/files | — |
| [1193409f64e2](https://github.com/LadybirdBrowser/ladybird/commit/1193409f64e28741db1b1819583533141423ba85) | 17:27:26 | LibWeb: Wait for CompletelyAvailable state before resolving img.decode() | 3 | Already covered | Detailed | html/html_image_element.v |
| [cd6672eee0d7](https://github.com/LadybirdBrowser/ladybird/commit/cd6672eee0d77aea973db247b4bb8563bf9f8906) | 17:08:28 | LibWeb: Fix min-content collapsing to 0 with min-width: 0 descendant | 3 | Deferred | Message/files | layout/ |
| [c0e520463ef6](https://github.com/LadybirdBrowser/ladybird/commit/c0e520463ef6e08629f35ff71837068e882642fb) | 16:59:01 | LibJS: Invalidate prototype chains via per-shape child lists | 3 | Deferred | Detailed | libjs/object.v; libjs/realm.v |
| [9a6f5f86405c](https://github.com/LadybirdBrowser/ladybird/commit/9a6f5f86405cf9ebdeb04bc09ea4362772882316) | 16:58:48 | LibWeb: Avoid realm lookup when rejected promises list is empty | 1 | Already covered | Detailed | html/universal_global_scope.v |
| [5a3845b33008](https://github.com/LadybirdBrowser/ladybird/commit/5a3845b33008ced618539c1c4fb733a5d9fcda68) | 16:58:48 | LibWeb: Cache Document's decoded-SVG status in a bool member | 2 | Existing partial | Detailed | dom/document.v |
| [12d9aaebb3d7](https://github.com/LadybirdBrowser/ladybird/commit/12d9aaebb3d7b691734f6b367e26404326f5bf4d) | 16:36:23 | LibJS: Remove `gc` from the global object | 6 | Already covered | Detailed | libjs/realm.v; libjs/global_numeric_functions.v; libjs/collection_intrinsics.v |
| [b1501dcb4504](https://github.com/LadybirdBrowser/ladybird/commit/b1501dcb4504eb9de53da0a3d8e4c5668f82ea9d) | 16:25:29 | LibWeb: Avoid copying custom property maps in StyleComputer | 1 | Already covered | Detailed | css/computed_interpolation.v |
| [aa0aaddbde43](https://github.com/LadybirdBrowser/ladybird/commit/aa0aaddbde431f01adc6d1b7893df46e41f9d2cd) | 14:42:15 | LibWeb: Avoid redundant `matches()` calls during hover invalidation | 1 | Deferred | Message/files | dom/ |
| [f5abfedce787](https://github.com/LadybirdBrowser/ladybird/commit/f5abfedce7874d0f0f386a56fd2f7810134c3ce1) | 12:25:57 | Meta: Add clang-22 to the list of clang candidate compilers | 1 | Not selected (tooling/docs) | Message/files | — |
| [bfead0cb20c3](https://github.com/LadybirdBrowser/ladybird/commit/bfead0cb20c3bca6cec8a6f536fc8b6376992fc8) | 10:54:11 | LibGfx: Cache ASCII font resolution in FontCascadeList | 2 | Existing partial | Detailed | platform/font_plugin.v; layout/text_node_chunks.v |
| [6b7fb4b273de](https://github.com/LadybirdBrowser/ladybird/commit/6b7fb4b273de2f51aa09b2cbb9d0de19e4aceece) | 06:34:54 | LibWeb: Replace `ViewFunctionStyleValue` with `FunctionStyleValue` | 9 | Deferred | Message/files | native build/binding integration; css/ |
| [6aeaf69cd345](https://github.com/LadybirdBrowser/ladybird/commit/6aeaf69cd345732d17c5038bf8ab25af13bed41e) | 06:34:54 | LibWeb: Replace `ScrollFunctionStyleValue` with `FunctionStyleValue` | 10 | Deferred | Message/files | native build/binding integration; css/ |
| [4faab1aa5743](https://github.com/LadybirdBrowser/ladybird/commit/4faab1aa57435db087579cb24fefd88df12b9475) | 06:34:54 | LibWeb: Replace `FitContentSV` with `KeywordSV` and `FunctionSV` | 15 | Deferred | Message/files | native build/binding integration; css/ |
| [3bfebf862bf7](https://github.com/LadybirdBrowser/ladybird/commit/3bfebf862bf7705402c3ac2938404350fd6d07f6) | 06:34:54 | LibWeb: Replace `AddFunctionStyleValue` with `FunctionStyleValue` | 9 | Deferred | Message/files | native build/binding integration; css/; mathml/ |
| [c846b289a960](https://github.com/LadybirdBrowser/ladybird/commit/c846b289a960974476bc9c32d47062335f777a34) | 06:34:54 | LibWeb: Replace `FontVariantAlternatesFunctionSV` with `FunctionSV` | 10 | Deferred | Message/files | native build/binding integration; css/ |
| [c558d67ba988](https://github.com/LadybirdBrowser/ladybird/commit/c558d67ba9886a12ac5fa7db600f764d1ded7765) | 06:34:54 | LibWeb: Add generic `FunctionStyleValue` | 7 | Deferred | Message/files | native build/binding integration; css/ |
| [5da72570b810](https://github.com/LadybirdBrowser/ladybird/commit/5da72570b81047507bb57b6d2cc4de5796e0c155) | 05:58:34 | LibWeb: Harden UA event handlers on range and number inputs | 7 | Already covered | Detailed | html/html_input_element.v |
| [6222f2f59df3](https://github.com/LadybirdBrowser/ladybird/commit/6222f2f59df30446b9aa9fa75256fcd43ba39925) | 03:24:41 | Devcontainer: Update vcpkg cache feature for new vcpkg script location | 1 | Not selected (tooling/docs) | Message/files | — |
| [309ca11236a9](https://github.com/LadybirdBrowser/ladybird/commit/309ca11236a954725d8e6fc37b365a113963ff1a) | 02:33:08 | Meta: Pin highway version 1.4.0 | 2 | Not selected (tooling/docs) | Message/files | — |
| [63378e5c3e1b](https://github.com/LadybirdBrowser/ladybird/commit/63378e5c3e1b2ffe05405246959f6e8d53e9d786) | 02:33:08 | CMake: Add overlay port for highway 1.4.0 | 3 | Not selected (tooling/docs) | Message/files | — |
| [946f39df886c](https://github.com/LadybirdBrowser/ladybird/commit/946f39df886ce7393420a0f7a4b3b5a2ad392e10) | 02:07:40 | CI: Build Gtk UI in Linux Sanitizer presets | 1 | Not selected (tooling/docs) | Message/files | — |
| [a942da16ce2d](https://github.com/LadybirdBrowser/ladybird/commit/a942da16ce2d34a1650db696c34bc7657991f763) | 02:07:40 | CI+Devcontainer: Add Gtk UI dependencies to the CI and Devcontainer | 3 | Not selected (tooling/docs) | Message/files | — |

## Detailed source reviews

These 104 records retain the actual source and native review depth. “Already covered” is limited to the stated owner/caller evidence. Any representation difference, missing integration, limited search or unreviewed portion remains visible.

### LibJS/native utilities

#### 5538d62c9eae — LibJS: Store pending completion on generator instead of CompletionCell

Source: [5538d62c9eae](https://github.com/LadybirdBrowser/ladybird/commit/5538d62c9eaeb50c37de18e86ad91d7a631c359a). **Existing partial.**

**Review depth:** Upstream message/files and selected native synchronous-generator/frame and async-generator guard review.

**Native owner/candidate:** libjs/generator_execution.v; libjs/execution_context.v; libjs/ecmascript_function.v

**Evidence:** Synchronous generator resume stores kind/value directly in the resumed frame and has no per-resume CompletionCell allocation. Native async-generator execution is explicitly rejected by call_body, so the source's async-generator owner portion remains deferred.

#### 65b09cc4e3bc — LibJS: Store AlreadyResolved bit on the resolve function itself

Source: [65b09cc4e3bc](https://github.com/LadybirdBrowser/ladybird/commit/65b09cc4e3bc0f15a119538cdf7a876a1ce3ec39). **Deferred.**

**Review depth:** Full upstream production diff and native Promise/NativeFunction/frame-owner review.

**Native owner/candidate:** libjs/promise_intrinsics.v; libjs/native_function.v; libjs/function_object.v

**Evidence:** Native resolving closures still share PromiseResolvingState. Moving the bit onto one resolving function needs a specialized native function/frame/retention owner and a paired reject reference; no safe representation-only transplant was established. Existing resolving semantics are retained.

#### 5f6a91b38aff — LibJS: Add fast path to TypedArraySpeciesCreate for default species

Source: [5f6a91b38aff](https://github.com/LadybirdBrowser/ladybird/commit/5f6a91b38aff8b270f846236fbb0bb7c95ba143e). **Already covered.**

**Review depth:** Full upstream production diff plus native species factory, subarray and initialization-owner review.

**Native owner/candidate:** libjs/typed_array_species.v; libjs/typed_array_subarray.v; libjs/typed_array_initialization.v; libjs/typed_array_transform.v; libjs/typed_array_slice.v

**Evidence:** Default intrinsic species uses direct native factories; custom constructors retain typed_array_create. Subarray factory re-enters initialize_typed_array_from_array_buffer after species lookup, checking live detach/resize/length state. Shared length validation already present.

#### 4182952090f2 — LibJS: Replace PromiseResolvingFunction closure with a Kind enum

Source: [4182952090f2](https://github.com/LadybirdBrowser/ladybird/commit/4182952090f24ee6e32f1ab47963eb607cb8614b). **Deferred.**

**Review depth:** Upstream message/files and native Promise/NativeFunction owner review; no complete source-body equivalence claim.

**Native owner/candidate:** libjs/promise_intrinsics.v; libjs/native_function.v; libjs/function_object.v

**Evidence:** Replacing captured resolving closures with Kind dispatch requires the same specialized native callable/frame ownership work as 65b09. Native closures are not claimed absent or already optimized.

#### 2171563daf34 — LibJS: Avoid function envs for lexical-this arrows

Source: [2171563daf34](https://github.com/LadybirdBrowser/ladybird/commit/2171563daf34b94bdcebe943e9869506cb641e2d). **Deferred.**

**Review depth:** Upstream message/files and native function-call/environment allocation and reuse review.

**Native owner/candidate:** libjs/ecmascript_function.v; libjs/function_environment_reuse.v; libjs/ast.v

**Evidence:** Native calls obtain a function environment and set lexical-this status for arrows; safe frame reuse exists. Full lexical-this environment elision requires changing call/frame planning and capture ownership, not copying the assembly-call flag.

#### 74e2dac929b9 — LibJS: Avoid ropes for short flat string concatenations

Source: [74e2dac929b9](https://github.com/LadybirdBrowser/ladybird/commit/74e2dac929b904c850c14bdfe223b50c45b10949). **Already covered.**

**Review depth:** Full upstream production diff and native string storage/concatenation review.

**Native owner/candidate:** libjs/primitive_string.v

**Evidence:** Native strings concatenate flat UTF-16 storage directly and do not allocate an intermediate RopeString. Its representation avoids the source short-rope churn; no equivalent timing or UTF-8 rope implementation claim.

#### 3189949c1371 — LibJS: Propagate errors from AdjustDateDurationRecord invocations

Source: [3189949c1371](https://github.com/LadybirdBrowser/ladybird/commit/3189949c1371bf29b3fcebdce1d562432616ba04). **Deferred.**

**Review depth:** Full upstream production diff and limited native owner/status search.

**Native owner/candidate:** libjs/PORT_STATUS.md

**Evidence:** Matching Temporal.Duration round/total and AdjustDateDurationRecord native owners were not found in the inspected paths; port status marks Temporal incomplete. The source's two TRY error-propagation changes need those owners before translation.

#### 1ab23e67e98b — LibJS: Use an intrusive list for cached typed array views

Source: [1ab23e67e98b](https://github.com/LadybirdBrowser/ladybird/commit/1ab23e67e98bcb2f1df4d18d98c8561107da215f). **Already covered.**

**Review depth:** Selected upstream cached-view list/finalizer hunks plus native typed-array and buffer representation review.

**Native owner/candidate:** libjs/typed_array.v; libjs/array_buffer_object.v

**Evidence:** Native typed arrays do not maintain the upstream per-buffer cached-pointer view registry. Reads resolve the current buffer, so there is no corresponding weak-hash-set allocation to replace with an intrusive list. No GC layout or performance parity claim.

#### 8664eac047ef — AK: Protect AK's JSON parser against invalid UTF-8

Source: [8664eac047ef](https://github.com/LadybirdBrowser/ladybird/commit/8664eac047ef3336c39843666043a1571ac2475a). **Deferred.**

**Review depth:** Full upstream AK parser patch and selected native JSON boundary review.

**Native owner/candidate:** libjs/json_parse.v

**Evidence:** Native LibJS JSON.parse uses a strict UTF-16 grammar rather than the upstream AK byte-string parser. Shared external byte-JSON parsing uses distinct dependency owners; no matching AK UTF-8 construction boundary was established. Do not conflate JS UTF-16 JSON parsing with external UTF-8 validation.

#### 73812e12d2f3 — LibJS: Fast path Array.prototype.indexOf on packed arrays

Source: [73812e12d2f3](https://github.com/LadybirdBrowser/ladybird/commit/73812e12d2f3f1b4ccc2187ec9f81d0c7b47cd01). **Translated.**

**Review depth:** Full selected upstream production diff and native owner/caller review, with independent exact replay/refetch review.

**Native owner/candidate:** libjs/collection_intrinsics.v; libjs/array_search_reads.v; libjs/array_object.v; libjs/interpreter.v

**Evidence:** Dense native property-vector scan checks live post-coercion length and every key/data descriptor, rejects exotic providers and resumes generic lookup at first mismatch. Preserves two budget charges and diagnostics. No measured speedup or full IndexedProperties storage-tier migration.

#### e65e85cb8ca1 — LibJS: Materialize arguments object for shorthand `{ arguments }`

Source: [e65e85cb8ca1](https://github.com/LadybirdBrowser/ladybird/commit/e65e85cb8ca171d071d99cd055bc5f03166626d9). **Translated.**

**Review depth:** Full selected upstream production diff and native owner/caller review, with independent exact replay/refetch review.

**Native owner/candidate:** libjs/arguments_elision.v; libjs/arguments_object.v; libjs/register_bindings.v; libjs/scope_collector.v

**Evidence:** Implicit arguments-object locals now prevent elision even when shorthand references bypass parser flags. Central guard reaches both allocation and register planning; existing arrow, parameter and hoisted-name guards remain.

#### c1bc0cdfa939 — LibJS: Allocate local variable indices in source order

Source: [c1bc0cdfa939](https://github.com/LadybirdBrowser/ladybird/commit/c1bc0cdfa93901b9114ae6a13612162f4fb869fc). **Translated.**

**Review depth:** Full selected upstream production diff and native owner/caller review, with independent exact replay/refetch review.

**Native owner/candidate:** libjs/scope_collector.v; libjs/register_bindings.v

**Evidence:** First-reference local allocation was already covered through insertion-ordered native maps. Remove the remaining alphabetical sort of vars_to_initialize, preserving declaration insertion order in that list and var_names. Scope metadata ordering only; no separate runtime global-property ordering result.

#### 010deec5784c — LibJS: Build functions_to_initialize in source order

Source: [010deec5784c](https://github.com/LadybirdBrowser/ladybird/commit/010deec5784cb1dc16bb98b52e244bb1d1d906df). **Translated partially.**

**Review depth:** Full selected upstream production diff and native owner/caller review, with independent exact replay/refetch review.

**Native owner/candidate:** libjs/bytecode_generator.v; libjs/scope_collector.v; libjs/ecmascript_function.v; libjs/script_evaluation.v; libjs/module_execution.v; libjs/block_functions.v

**Evidence:** Native metadata already retained last declarations in source order, but bytecode emitted every duplicate. Now mark all declaration IDs initialized, then emit last-name survivors in source order. Broader global-property creation order and eval-owner migration remain deferred; global_bindings collection/instantiation remains unchanged.

#### 30394ece8d39 — LibJS: Use natural source positions for parser-synthesized identifiers

Source: [30394ece8d39](https://github.com/LadybirdBrowser/ladybird/commit/30394ece8d396c4568980ba2dfbb3a1130c1392c). **Already covered.**

**Review depth:** Upstream message/files plus selected native parser token-position owners and existing port-status mapping.

**Native owner/candidate:** libjs/parser.v; libjs/expressions.v; libjs/declarations.v; libjs/PORT_STATUS.md

**Evidence:** Native selected property-key/member/binding/spread parse paths already retain their natural token positions; the explicit native frontend inventory maps this source. This is selected-owner evidence, not a fresh full Rust parser-diff review.

#### cec0be6f3dd1 — LibJS: Replace in_property_key_context flag with explicit consume helper

Source: [cec0be6f3dd1](https://github.com/LadybirdBrowser/ladybird/commit/cec0be6f3dd1b009084877963b5ae1060fce569b). **Already covered.**

**Review depth:** Full upstream production diff plus native parser/property-key/argument-owner review.

**Native owner/candidate:** libjs/parser.v; libjs/expressions.v; libjs/declarations.v

**Evidence:** Native consume_property_key_token suppresses only literal property-name tokens. Computed-key expressions retain ordinary consume and arguments/eval checks; broad in_property_key_context flag is absent from the native path.

#### 0b9636fadfc9 — LibJS: Only cache TypedArray data pointers for owned buffers

Source: [0b9636fadfc9](https://github.com/LadybirdBrowser/ladybird/commit/0b9636fadfc9817149998c317a3d608049de55c5). **Already covered.**

**Review depth:** Full upstream production diff and selected native typed-array access/record review.

**Native owner/candidate:** libjs/typed_array.v; libjs/array_buffer_object.v

**Evidence:** Native TypedArray has no cached raw backing-data pointer: element access re-reads viewed_buffer and live bounds. The source stale-pointer cache hazard is avoided by this representation; full WebAssembly memory growth parity is not claimed.

#### c0e520463ef6 — LibJS: Invalidate prototype chains via per-shape child lists

Source: [c0e520463ef6](https://github.com/LadybirdBrowser/ladybird/commit/c0e520463ef6e08629f35ff71837068e882642fb). **Deferred.**

**Review depth:** Upstream message/files and selected native object/property representation review.

**Native owner/candidate:** libjs/object.v; libjs/realm.v

**Evidence:** No verified counterpart to the upstream GC prototype-Shape child graph and transition-owned weak lists was established in the inspected native property representation. Do not transplant realm/Shape invalidation machinery into native ordinary property vectors without mapping its cache owners.

#### 12d9aaebb3d7 — LibJS: Remove `gc` from the global object

Source: [12d9aaebb3d7](https://github.com/LadybirdBrowser/ladybird/commit/12d9aaebb3d7b691734f6b367e26404326f5bf4d). **Already covered.**

**Review depth:** Upstream message/files plus native global installation/name search.

**Native owner/candidate:** libjs/realm.v; libjs/global_numeric_functions.v; libjs/collection_intrinsics.v

**Evidence:** The inspected native default-global installation has no gc function. Production gc name hits are Unicode General_Category aliases, not a global callable. Upstream test-runner-only additions are skipped.

### DOM/HTML/fetch

#### 2222654db4ca — LibWeb: Skip update_layout in IntersectionObserver internal lookups

Source: [2222654db4ca](https://github.com/LadybirdBrowser/ladybird/commit/2222654db4ca5a316e079cb6e8de94a769e0a372). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** dom/document.v; dom/element.v; dom/intersection_observer_algorithms.v; intersectionobserver/intersection_observer.v

**Evidence:** Document observation updates refresh geometry once, targets use bounding_client_rect_assuming_layout_clean(), the intersection algorithm accepts that rectangle and uses clean ancestor bounds, and root-bounds lookup also uses the clean helper.

**Boundary:** Coverage is the native geometry update boundary; no browser runtime result claimed.

#### a6499b621e67 — LibWeb: Restrict ShadowRoot layout update to node when setting innerHTML

Source: [a6499b621e67](https://github.com/LadybirdBrowser/ladybird/commit/a6499b621e67d8b3210d5f635533f5ab653ae4a3). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** dom/shadow_mutation_misc.v

**Evidence:** ShadowRoot.set_inner_html performs parsing/replacement, style invalidation, and connected-node set_needs_layout_tree_update(true, .shadow_root_set_inner_html), without requesting a whole-document layout rebuild.

#### 3d1140e998f0 — WebContent: Schedule a frame when WebDriver waits for the next paint

Source: [3d1140e998f0](https://github.com/LadybirdBrowser/ladybird/commit/3d1140e998f07c9d19fe4fb9e1499d0f200d1c50). **Deferred.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** webdriver/client_screenshot.v; html/traversable_navigable.v; page/page.v

**Evidence:** Native WebDriver has screenshot routes and framebuffer/PNG helpers; traversable screenshot queuing already requests a frame.

**Boundary:** No native WebContent WebDriver take-screenshot endpoint registering the upstream next-animation-frame callback was found. Adding a detached helper would not wire the requested behavior.

#### d78930e3bbf9 — LibWeb: Schedule a frame when ResizeObserver starts observing

Source: [d78930e3bbf9](https://github.com/LadybirdBrowser/ladybird/commit/d78930e3bbf971dde47c3bf11b235b2e0d400740). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** resizeobserver/resize_observer.v

**Evidence:** observe() registers its target then calls target.element.document().request_frame().

#### a5d170348695 — LibWeb: Schedule a frame when IntersectionObserver starts observing

Source: [a5d170348695](https://github.com/LadybirdBrowser/ladybird/commit/a5d170348695b6dfe8493a8ec9b6b538a9b947ee). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** intersectionobserver/intersection_observer.v

**Evidence:** observe() appends and registers the target then requests a frame from the associated document.

#### 6830b60e7594 — LibWeb: Push fetch body chunks directly into the byte stream controller

Source: [6830b60e7594](https://github.com/LadybirdBrowser/ladybird/commit/6830b60e7594f424ba9af00e610a7a2d38688bf9). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** fetch/runtime.v; fetch/runtime_operations.v

**Evidence:** FetchedDataReceiver installs a no-op pull algorithm, bounds MIME sniffing storage, retains body bytes only when caching is enabled, and delivers pending bytes directly to readable_byte_stream_controller_enqueue_native_bytes. Completion waits for delivery, checks readable/canceled state, and then closes/finalizes.

**Boundary:** Native later batching replaces upstream immediate per-chunk delivery but preserves the direct byte-controller/no-pull-promise model. Throughput was not measured.

#### f7499105dd92 — LibWeb: Implement inline PDF viewing using the bundled pdf.js viewer

Source: [f7499105dd92](https://github.com/LadybirdBrowser/ladybird/commit/f7499105dd92d82cd836365d09c1076f554a4410). **Existing partial.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** dom/pdf_document_loading.v; dom/shadow_mutation_misc.v

**Evidence:** Native PDF loading selects the bundled PDF.js viewer, resource origin, ladybirdviewerready/ladybirdpdf event handshake, source response payload, and readiness-gated parsing.

**Boundary:** The payload is InlinePDFResponse, a native host object; no production caller establishing a JavaScript Fetch::Response wrapper/reader was found. End-to-end PDF.js integration is deferred.

#### a538d2b16005 — Revert "LibWeb: Have speculative HTML parser populate the preload map"

Source: [a538d2b16005](https://github.com/LadybirdBrowser/ladybird/commit/a538d2b160051f058a5319eca343a8e34fddd198). **Reverted in window.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/speculative_html_parser.v; html/preload_entry.v; html/html_link_element.v

**Evidence:** This commit reverts b88cbb1b740b9789877d32de021151a35e65a388. Both full production diffs were reviewed as a cancelling pair; native speculative fetching does not populate the preload map.

**Boundary:** Existing explicit link preload infrastructure is retained; the revert does not justify deleting that separate behavior.

#### f785e13ae98e — LibWeb: Schedule rendering updates on demand

Source: [f785e13ae98e](https://github.com/LadybirdBrowser/ladybird/commit/f785e13ae98ef0a94b9abd6f9de4f4cae574eacb). **Existing partial.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** dom/document.v; dom/inline_state.v; dom/node.v; html/window_context.v; html/traversable_navigable.v; html/event_loop.v; page/page_client.v; page/page_client_runtime.v; page/page_entry_points.v; document/frame_request.v; main.v

**Evidence:** The native tree/style/repaint, readiness, fullscreen, render blocker, CSS import, view transition, rAF, screenshot, and media paths request frames. Page callbacks reach the embedding browser wake; the HTML event loop coalesces rendering requests.

**Boundary:** The native shell uses its own rendering-opportunity/wake scheduler, not upstream WebContent's exact single-shot timer and FPS-ceiling implementation. Full service input/clock equivalence was not established, so no whole-source parity claim.

#### b88cbb1b740b — LibWeb: Have speculative HTML parser populate the preload map

Source: [b88cbb1b740b](https://github.com/LadybirdBrowser/ladybird/commit/b88cbb1b740b9789877d32de021151a35e65a388). **Reverted in window.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/speculative_html_parser.v; html/preload_entry.v; html/html_link_element.v

**Evidence:** Upstream addition was reverted by a538d2b160051f058a5319eca343a8e34fddd198 within this window after reported WPT regressions. Native speculative fetch dispatch does not add speculative entries to the preload map.

**Boundary:** No reintroduction of the reverted speculative-map behavior.

#### 4762c4fa5ce6 — LibWeb: Add incremental HTML parsing

Source: [4762c4fa5ce6](https://github.com/LadybirdBrowser/ladybird/commit/4762c4fa5ce688c63b5518f3f955ecf50d00c89d). **Existing partial.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/incremental_document_parser.v; html/html_parser_fragment.v; dom/shadow_mutation_misc.v; html/html_tokenizer.v

**Evidence:** IncrementalDocumentParser includes sniff-byte wait, streaming decode, parser identity/abort checks, chunk feeding, stream close, completion, and script-readiness gating.

**Boundary:** The only production constructor call found wraps already-buffered bytes in Body.from_bytes; load_html_document still receives response_body and notes the buffering limitation. Live navigation body streaming remains deferred.

#### 01fa8a27ac68 — LibWeb: Extract HTMLParser::run_until_completion()

Source: [01fa8a27ac68](https://github.com/LadybirdBrowser/ladybird/commit/01fa8a27ac681db5d3ac6d094399276180f08a25). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/html_parser.v; html/incremental_document_parser.v

**Evidence:** run_until_completion() is an explicit entry to the native run loop; EOF invokes the parser-end/completion path. IncrementalDocumentParser calls it when the input stream closes.

**Boundary:** Native completion is EOF-driven rather than the upstream stored post-parse closure representation.

#### f499edefae5e — LibWeb: Track whether HTMLParser is script-created

Source: [f499edefae5e](https://github.com/LadybirdBrowser/ladybird/commit/f499edefae5e68c6576f3e8b690e4ba42636d385). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/html_parser.v; html/html_parser_fragment.v; dom/document.v

**Evidence:** create_for_scripting sets script_created on an open-stream parser; non-script document/text parsers do not. The DOM parser adapter carries is_script_created, and Document.close returns for non-script-created parsers.

#### c8368882b8c3 — LibWeb: Allow tokenizer to run out of characters mid-tokenization

Source: [c8368882b8c3](https://github.com/LadybirdBrowser/ladybird/commit/c8368882b8c3be447cd0771dd629a267e0406c5d). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/html_tokenizer.v

**Evidence:** can_run_out_of_characters() covers an active insertion point or open stream. Named-reference matching and consume_next_if_match() use it so partial network chunks pause instead of committing a mismatch.

#### c439f810f260 — LibWeb: Track input stream closed state in HTMLTokenizer

Source: [c439f810f260](https://github.com/LadybirdBrowser/ladybird/commit/c439f810f26082f7a5965a9a4adf4439eabb35e8). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/html_tokenizer.v; html/html_parser.v

**Evidence:** Tokenizer constructors distinguish closed string input from open streams, expose append/close/query operations, close on inserted EOF, and pause instead of emitting EOF while an open stream lacks input.

#### b6ffd51d1ca0 — LibWeb: Pause tokenizer at a CR right before the insertion point

Source: [b6ffd51d1ca0](https://github.com/LadybirdBrowser/ladybird/commit/b6ffd51d1ca0497aca8ee55a83a361a7ea5c73b7). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/html_tokenizer.v

**Evidence:** should_pause_before_next_input_character() handles a CR immediately before the insertion point and an open network chunk ending in CR.

#### aad66085b365 — LibWeb: Remove unused m_skip_event_loop_processing_steps flag

Source: [aad66085b365](https://github.com/LadybirdBrowser/ladybird/commit/aad66085b36510a92b878f336e619d073393c4b2). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/event_loop.v

**Evidence:** The unused skip_event_loop_processing_steps field/guard is absent; process() begins real scheduling work after the distinct execution_paused check.

#### 737691c43aef — LibWeb: Keep worker startup reachable until script load completes

Source: [737691c43aef](https://github.com/LadybirdBrowser/ladybird/commit/737691c43aef0de729b5a310e86dbbf12eee9259). **Existing partial.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/environments.v; html/workers.v; worker/web_worker_client.v

**Evidence:** Environment startup-root storage and WorkerAgentParent keep/release methods exist, including release on script success/failure, close, and terminate.

**Boundary:** The client exposes failure/close hooks but no success completion bridge, and the parent completion methods have no production callers. Upstream IPC success/failure/close transport integration is deferred.

#### c44c36416ef3 — LibWeb: Preserve old insertion points across reentrant scripts

Source: [c44c36416ef3](https://github.com/LadybirdBrowser/ladybird/commit/c44c36416ef316cac8739c39dea7ac42904b5b97). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/html_tokenizer.v; html/html_parser.v; html/html_parser_modes.v; html/html_parser_foreign.v

**Evidence:** Tokenizer old_insertion_points is a stack; saved offsets are adjusted after inserted input, restored by pop, and not discarded while active. Normal, foreign, and resumed script paths save/restore through these methods.

#### c9fa97190586 — LibWeb: Don't strand a fresh navigation behind a sync history step

Source: [c9fa97190586](https://github.com/LadybirdBrowser/ladybird/commit/c9fa971905862fcb2340397b4e64e2361a12ab1e). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/traversable_navigable.v

**Evidence:** ApplyHistoryStepState.start detects a synchronous navigation during an ongoing fresh navigation and avoids turning that entry into a traversal that strands it.

#### e5b9dbbe966e — LibWeb: Run inform_the_navigation_api_about_aborting inline

Source: [e5b9dbbe966e](https://github.com/LadybirdBrowser/ladybird/commit/e5b9dbbe966ecfb59efc311e6f406aa4a75be96c). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/navigable.v

**Evidence:** inform_the_navigation_api_about_aborting() runs the active window Navigation abort loop inline without introducing a navigation task.

#### 97b6ea8bbe65 — LibWeb: Honor skipped children in shadow-including traversal

Source: [97b6ea8bbe65](https://github.com/LadybirdBrowser/ladybird/commit/97b6ea8bbe65bae0de4f99d06f7b983a7fae629e). **Already covered.**

**Review depth:** Complete upstream production diff; native inclusive/descendant traversal and visit wrappers reviewed

**Native owner/candidate:** dom/node.v

**Evidence:** for_each_shadow_including_inclusive_descendant stores the callback decision, propagates Break, and returns Continue immediately for SkipChildrenAndContinue before visiting either shadow or light descendants. Descendant recursion and visit wrappers use that implementation.

#### 37130e730011 — LibWeb: Don't apply connect-src to top-level navigation

Source: [37130e730011](https://github.com/LadybirdBrowser/ladybird/commit/37130e73001186c18fda58ba88e33b71e755306e). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** contentsecuritypolicy/directive_operations.v

**Evidence:** get_the_effective_directive_for_request() returns none for document destinations while frame/iframe retain frame-src and absent destinations retain connect-src.

#### 53fa1b19f127 — LibWeb: Make external SVG script fetches async

Source: [53fa1b19f127](https://github.com/LadybirdBrowser/ladybird/commit/53fa1b19f1279d59b63d0f067c2669260ee4b4c8). **Translated partially.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/svg_script_element.v; html/html_parser.v; html/html_parser_foreign.v; dom/document.v

**Evidence:** Manifest b7176fb9df9d54021d01ba9bc0c4219ed063900a replaces early load-delay release with defer in non-parser external completion and parser-blocking SVG execution. Native SVG pending-script readiness and parser-inserted-before-insertion handling were already present.

**Boundary:** The upstream transport change is not fully translated: native fetching remains a synchronous host callback invoked by a queued networking task. Only the missing lifetime slice is changed.

#### 057fb2b0c556 — LibWeb: Run unloading cleanup steps during document unload

Source: [057fb2b0c556](https://github.com/LadybirdBrowser/ladybird/commit/057fb2b0c556eea8d6747a7fa2185044dc036abe). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** dom/document.v

**Evidence:** unload_with_replacement() performs run_unloading_cleanup_steps() after decrementing the event-loop termination counter and before destruction; cleanup has the native lifecycle hook and fullscreen fallback.

#### 70ac025effb0 — LibWeb: Implement the speculative HTML parser

Source: [70ac025effb0](https://github.com/LadybirdBrowser/ladybird/commit/70ac025effb045d546a32d8877a881ed8f0d805e). **Existing partial.**

**Review depth:** Source message and complete changed-file inventory; selected full production patches for SpeculativeHTMLParser, PreloadEntry, and Fetching; native scanner, lifecycle, storage, and caller searches

**Native owner/candidate:** html/speculative_html_parser.v; html/html_parser.v; html/html_parser_modes.v; html/preload_entry.v; html/html_link_element.v; fetch/runtime.v

**Evidence:** Native scanner tracks base URLs, template/foreign skips, token text state, and script/link/image request construction. Parser pause/resume controls scanner lifecycle. Explicit preload storage and consumer algorithms exist.

**Boundary:** No production callers of set_speculative_fetch_hook() or consume_a_preloaded_resource() were found. The fetch transport/client hookup and generic preload dedup integration are deferred; native shell has other tokenized preload paths.

#### 54244f9e4a7b — LibWeb: Re-evaluate picture source set on source mutations

Source: [54244f9e4a7b](https://github.com/LadybirdBrowser/ladybird/commit/54244f9e4a7b8d2cee754f91991aaf2f7fa5172d). **Translated.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** dom/element.v; html/document_elements.v; html/event_loop.v; dom/node.v; html/html_image_element.v

**Evidence:** Existing HTML source mutation helpers had no production callers. Manifest 156df6f51e5523f42ddcb12ed2aeff2e86757d4d connects the generic DOM mutation paths to HTML image model updates through an init-installed callback, preserving subtree-root rules and following-sibling targeting, HTML namespace checks, compatibility wrappers, and target-document retained allocation ownership.

**Boundary:** Native image transport and rendering retain their existing embedding boundaries; no runtime parity claim.

#### b1ccab81adac — LibWeb: Replace spin_until in HTMLParser::handle_text with async resume

Source: [b1ccab81adac](https://github.com/LadybirdBrowser/ladybird/commit/b1ccab81adac20b249ebbcbc54abd292bb467ac1). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/html_parser.v; html/html_parser_modes.v; html/html_parser_fragment.v; dom/document.v

**Evidence:** Parser-blocking script handling sets pause and schedules a coalesced progress task. Resume performs a microtask checkpoint, checks script/style readiness and document generation, executes at nesting level zero, restores insertion points, and resumes parsing. Document.close/parser-end progress use the native adapter.

**Boundary:** Native additional generation/reentrancy guards and EOF-driven completion are retained.

#### 4f54b1631519 — LibWeb: Preserve non-ASCII characters in canvas text preparation

Source: [4f54b1631519](https://github.com/LadybirdBrowser/ladybird/commit/4f54b16315196053b0472c543c576a608dd0fa2e). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/canvas_rendering_algorithms.v; html/canvas_rendering_context_2d.v

**Evidence:** Canvas prepare_text delegates to the offscreen implementation, which replaces only ASCII whitespace using string operations and preserves other UTF-8 content before shaping.

**Boundary:** The native string representation avoids the upstream code-point-to-byte truncation.

#### b6299144288f — LibWeb: Make TransferArrayBuffer zero-copy

Source: [b6299144288f](https://github.com/LadybirdBrowser/ladybird/commit/b6299144288febe3f7580a504368002135b6e257). **Existing partial.**

**Review depth:** Complete upstream production diff; native stream buffer owner/callers and LibJS ArrayBuffer/DataBlock representations reviewed

**Native owner/candidate:** streams/queue.v; streams/readable_controller_operations.v; libjs/array_buffer_object.v; libjs/array_buffer_operations.v; libjs/data_block.v

**Evidence:** Native stream transfer_array_buffer moves its owned byte slice then clears/detaches the source; byte-controller enqueue also retains the backing slice instead of copying. LibJS detach_and_take_data_block checks the detach key before moving its DataBlock.

**Boundary:** The LibJS helper has no production callers and does not establish upstream's copy fallback for unowned fixed host storage. Native streams do not accept general JS ArrayBuffer/Wasm views at this boundary, so detach-key/WebAssembly exception propagation through streams remains deferred. No broad zero-copy JS stream claim.

#### 59bf30f17fe6 — LibWeb: Add AVIF and WebP to the Accept header for images

Source: [59bf30f17fe6](https://github.com/LadybirdBrowser/ladybird/commit/59bf30f17fe61b1d15563b1022335f92dae9b913). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** fetch/runtime.v

**Evidence:** The image destination default Accept header already includes image/avif and image/webp alongside PNG, SVG, image/* and */*.

#### 1193409f64e2 — LibWeb: Wait for CompletelyAvailable state before resolving img.decode()

Source: [1193409f64e2](https://github.com/LadybirdBrowser/ladybird/commit/1193409f64e28741db1b1819583533141423ba85). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/html_image_element.v

**Evidence:** decode() success goes through the same BatchingDispatcher queue used by shared image-request completion, after which activity, request identity, and broken-state guards precede queued promise resolution. The completion callback sets CompletelyAvailable and upgrades the request.

#### 9a6f5f86405c — LibWeb: Avoid realm lookup when rejected promises list is empty

Source: [9a6f5f86405c](https://github.com/LadybirdBrowser/ladybird/commit/9a6f5f86405cf9ebdeb04bc09ea4362772882316). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/universal_global_scope.v

**Evidence:** notify_about_rejected_promises() returns for an empty cloned rejected-promise list before settings_object_of_realm(scope.realm).

#### 5a3845b33008 — LibWeb: Cache Document's decoded-SVG status in a bool member

Source: [5a3845b33008](https://github.com/LadybirdBrowser/ladybird/commit/5a3845b33008ced618539c1c4fb733a5d9fcda68). **Existing partial.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** dom/document.v

**Evidence:** is_decoded_svg() already returns the stored is_svg_document boolean without an expensive PageClient lookup.

**Boundary:** No production assignment to is_svg_document was found. The constructor/cache-population side of upstream decoded-SVG identity is not established; this cannot be reported as full decoded-SVG integration.

#### 5da72570b810 — LibWeb: Harden UA event handlers on range and number inputs

Source: [5da72570b810](https://github.com/LadybirdBrowser/ladybird/commit/5da72570b81047507bb57b6d2cc4de5796e0c155). **Already covered.**

**Review depth:** Complete upstream production diff; native owner and affected caller paths reviewed

**Native owner/candidate:** html/html_input_element.v

**Evidence:** UA handlers validate keyboard/wheel/mouse/pointer event kinds, guard control type, step=any, non-finite coordinates, nonpositive range width, and inverted bounds; fallible step operations return safely.

### CSS/layout/painting

#### 130c3cbb5a61 — LibWeb: Don't cancel animations if element is display none is animated

Source: [130c3cbb5a61](https://github.com/LadybirdBrowser/ladybird/commit/130c3cbb5a61a2a74f77e74b87a51ee081df9708). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/style_computer.v; css/dom_css_bridge.v; dom/element.v; dom/node.v; animations/display_none_throttling.v

**Evidence:** css/style_computer.v computes underlying nonanimated display before play/cancel; css/dom_css_bridge.v publishes the nonanimated bit; dom/element.v and dom/node.v consume it for own/ancestor display-none cancellation; animations/display_none_throttling.v queries the target state.

**Boundary:** Native has additional SVG/display-animation throttling logic; no claim that every later native policy equals the upstream source.

#### 2203c0d6aac6 — LibWeb: Always store `display` as `DisplayStyleValue`

Source: [2203c0d6aac6](https://github.com/LadybirdBrowser/ladybird/commit/2203c0d6aac605a81cb19fbeec85e8be59258384). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/style_values_core.v; css/misc_values.v

**Evidence:** CSSKeywordValue.to_style_value dispatch in css/style_values_core.v converts display keywords to DisplayStyleValue, excluding CSS-wide keywords; computed display uses the typed representation; css/misc_values.v supplies from_keyword.

#### c84c944f202c — LibWeb: Implement reification of `DisplayStyleValue`

Source: [c84c944f202c](https://github.com/LadybirdBrowser/ladybird/commit/c84c944f202cc5e9648484234bbec3041a366cca). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/more_style_values.v; css/style_values_core.v

**Evidence:** DisplayStyleValue.reify in css/more_style_values.v calls Display.to_keyword, returning a keyword when representable and a general CSSStyleValue otherwise; css/style_values_core.v dispatches it.

#### d1fc4b4234b2 — LibWeb: Route presentational hints through the CSS cascade

Source: [d1fc4b4234b2](https://github.com/LadybirdBrowser/ladybird/commit/d1fc4b4234b21e001ae13d2fb9e0ad243d4b366b). **Already covered.**

**Review depth:** Selected upstream production patches and targeted native owner/caller review; not a complete source diff review; tests excluded

**Native owner/candidate:** css/computed_interpolation.v

**Evidence:** css/computed_interpolation.v collects presentational hints and applies them through apply_property_list_to_cascade under author_presentational_hint, between user and normal author declarations.

**Boundary:** Reviewed core cascade/origin patches and native owner, not every HTML presentational-hint conversion in this large source.

#### 7f0ae9bd4c3a — LibWeb: Derive inline flex/grid baselines from the first child line

Source: [7f0ae9bd4c3a](https://github.com/LadybirdBrowser/ladybird/commit/7f0ae9bd4c3a554af941bbe2b16cbeb60e868aea). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** layout/formatting_context_helpers.v

**Evidence:** layout/formatting_context_helpers.v chooses first baseline for an auto-baseline inline flex/grid and propagates the chosen baseline set into recursive child selection, including first nonempty child line boxes.

**Boundary:** Native baseline-source/first-last implementation is more developed; retain that ownership instead of copying the older special-case branch.

#### d74aa418f783 — LibWeb: Position list marker to the right of right-to-left text

Source: [d74aa418f783](https://github.com/LadybirdBrowser/ladybird/commit/d74aa418f783da08285e7c22bc57fd117d11287f). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** layout/block_formatting_context.v

**Evidence:** layout/block_formatting_context.v records both float intrusion boundaries before children, places RTL outside markers at the right edge, and subsequently adjusts marker block position to the first-line baseline.

**Boundary:** Inspected the outside-marker owner/caller path. Native inside markers use a different inline representation; no new inside-marker behavior claimed.

#### 78cae26d9abb — LibWeb: Allow partial selection and hit testing of ligatures

Source: [78cae26d9abb](https://github.com/LadybirdBrowser/ladybird/commit/78cae26d9abb5e66629c9b1719aeb829a095e361). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** painting/paintable.v; layout/viewport_paint_bridge.v; layout/paint_transport.v

**Evidence:** painting/paintable.v has GlyphRunClusterIterator, proportional code-unit cluster splitting for range_rect and grapheme splitting for index_in_node_for_point. Active layout callers in layout/viewport_paint_bridge.v and layout/paint_transport.v retain/use shaped glyph runs.

**Boundary:** Compact standalone GlyphMetric fallback remains separate; the reviewed retained-run path covers source behavior.

#### 9a3f2b23a13a — LibWeb: Add method to parse specific CSS keyword

Source: [9a3f2b23a13a](https://github.com/LadybirdBrowser/ladybird/commit/9a3f2b23a13a9546fbe1ca79268aa8acac1b3ff7). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/parser_value_logic.v; css/parser_rules_selectors.v

**Evidence:** css/parser_value_logic.v parses a single expected keyword transactionally and historical-forms by peeking the exact identifier; css/parser_rules_selectors.v range bound peeks specifically for infinite, otherwise the integer parser rejects an unexpected keyword.

**Boundary:** No generic helper was added because the relevant native parser branches already avoid consume-and-ignore behavior.

#### 8f3992526db5 — LibWeb: Avoid unnecessary scrollbar allocation during hit testing

Source: [8f3992526db5](https://github.com/LadybirdBrowser/ladybird/commit/8f3992526db52e087e4ecd85d262f6b5c6d6523e). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** layout/viewport_paint_bridge.v

**Evidence:** layout/viewport_paint_bridge.v hit testing exits before geometry work if no overlay/widget exists, then checks retained resizer and scroll-axis widget state in priority order.

**Boundary:** No profiling or runtime claim.

#### e495db44d575 — LibWeb: Notify only affected layout nodes when a CSS image loads

Source: [e495db44d575](https://github.com/LadybirdBrowser/ladybird/commit/e495db44d575c60b3a81dd18927493adcf404cf8). **Existing partial.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** layout/node.v

**Evidence:** layout/node.v rebuilds per-image observers when applying style, registers new identities before unregistering old ones, updates only affected owner paint commands and the propagated body-background root, and explicitly clears observers when layout bindings are removed.

**Boundary:** Notification behavior is present. Upstream GC/weak-lifetime semantics do not map to the strong native owner references plus explicit teardown; no claim of complete lifetime parity.

#### d9f93013c992 — LibWeb: Make `ImageStyleValue::Client` work with const ImageStyleValues

Source: [d9f93013c992](https://github.com/LadybirdBrowser/ladybird/commit/d9f93013c99219f99ed9ff2c98db31de3d3e1260). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/image_color_values.v

**Evidence:** css/image_color_values.v register_client/unregister_client/notify_clients use value receivers backed by shared mutable client_state_; const-style values can already manage observation identity in native V.

#### caad205467c5 — LibWeb: Share singleton constructed stylesheet rule caches

Source: [caad205467c5](https://github.com/LadybirdBrowser/ladybird/commit/caad205467c5a3d15c77adb072ca069006a86141). **Already covered.**

**Review depth:** Selected upstream production patches and targeted native owner/caller review; not a complete source diff review; tests excluded

**Native owner/candidate:** css/cssom_rules.v; css/style_scope_cache.v

**Evidence:** css/cssom_rules.v owns shared style cache invalidation; css/style_scope_cache.v reuses the cache only for one constructed author sheet on an eligible shadow scope, with guard checks for user sheets/quirks/font policy.

**Boundary:** Reviewed cache/core patches and native eligibility/invalidation paths, not every patch in this large source. Native eligibility is deliberately narrower.

#### b8e5f07eede0 — LibWeb: Keep rule caches for CSSOM declaration changes

Source: [b8e5f07eede0](https://github.com/LadybirdBrowser/ladybird/commit/b8e5f07eede09733add1ae35ad6dd1bee2e21225). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/style_declarations.v; css/cssom_rules.v

**Evidence:** css/style_declarations.v uses invalidate-owning-element-style without rule-cache destruction for style/nested declarations; keyframe changes retain the full path. css/cssom_rules.v invalidates owner and shadow consumers with the supplied cache policy.

#### 09d0278561a7 — LibWeb/CSS: Don't track @font-face rules as critical subresources

Source: [09d0278561a7](https://github.com/LadybirdBrowser/ladybird/commit/09d0278561a705442f97cbabd033aab6302ef12f). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/font_face_values.v

**Evidence:** CSSRule.set_parent_style_sheet only treats imports as critical subresources; CSSFontFaceRule.set_parent_style_sheet in css/font_face_values.v explicitly stores the sheet for URL resolution without critical-resource accounting.

#### b3ecb3c6da8c — LibWeb/CSS: Implement stroke-dasharray interpolation

Source: [b3ecb3c6da8c](https://github.com/LadybirdBrowser/ladybird/commit/b3ecb3c6da8cd1023f158d105208765e9b5b1eb0). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/computed_interpolation.v

**Evidence:** css/computed_interpolation.v stroke_dasharray uses repeatable-list interpolation and discrete fallback when either operand is a non-list/none value.

#### d1d739b53324 — LibWeb: Clear stale layout descendants for skipped subtrees

Source: [d1d739b53324](https://github.com/LadybirdBrowser/ladybird/commit/d1d739b53324594f0d58bf7c608a2ebc704aa415). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** layout/document_tree_builder.v

**Evidence:** layout/document_tree_builder.v clears stale layout/paintable bindings in skipped subtrees while retaining resource-parent ancestry guards; hidden-content traversal also considers shadow descendants and assigned slottables.

#### 38ef7e018002 — LibWeb: Guard MiddleButtonScrollHandler destructor against stale layout

Source: [38ef7e018002](https://github.com/LadybirdBrowser/ladybird/commit/38ef7e018002ec3794a2aa9b695b29feb58f205f). **Existing partial.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** page/middle_button_scroll.v; page/event_handler.v

**Evidence:** page/middle_button_scroll.v close checks closed/layout_is_up_to_date_ before recording repaint. page/event_handler.v installs that state and calls close when clearing the handler.

**Boundary:** These native fields are state snapshots and repaint counters; the exact upstream document-paintable/destructor boundary is not established. No additional boolean-only patch presented as browser integration.

#### 2ff002b0bb40 — LibWeb: Invalidate dir=auto descendant styles on text mutation

Source: [2ff002b0bb40](https://github.com/LadybirdBrowser/ladybird/commit/2ff002b0bb404afd857ab23426b3fa5c989c7ce9). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** dom/character_nodes.v

**Evidence:** dom/character_nodes.v invalidates descendant elements under a dir=auto ancestor and schedules observing style scopes/:has directionality work after text replacement.

#### ecd5c7d82ed1 — LibWeb: Recompute dir=auto ancestor style on character data mutation

Source: [ecd5c7d82ed1](https://github.com/LadybirdBrowser/ladybird/commit/ecd5c7d82ed1ccde684780f562838019ef596e26). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** dom/character_nodes.v

**Evidence:** dom/character_nodes.v marks affected auto-direction ancestors and descendants, publishes pending :dir/:empty features to observing scopes and schedules related ancestor :has invalidation.

#### 43f20214849e — LibWeb: Recompute shadow part style when exportparts changes

Source: [43f20214849e](https://github.com/LadybirdBrowser/ladybird/commit/43f20214849e6ae79b7e343417817a1c563f013c). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** dom/element.v

**Evidence:** dom/element.v exportparts mutation walks the element's shadow subtree and marks descendants with part names for style recomputation.

#### 48c4a254a6da — LibWeb: Recompute style when an element's part attribute changes

Source: [48c4a254a6da](https://github.com/LadybirdBrowser/ladybird/commit/48c4a254a6da831a9edb202bc8f66e104a410326). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** dom/element.v

**Evidence:** dom/element.v part mutation updates cached DOM token state and marks the element for style recomputation.

#### 996080eeea0e — LibWeb: Recompute style for slottables when slot assignment changes

Source: [996080eeea0e](https://github.com/LadybirdBrowser/ladybird/commit/996080eeea0eba07a3df783b913ba3a728c2cbb7). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** dom/shadow_mutation_misc.v

**Evidence:** dom/shadow_mutation_misc.v marks old/new changed slottable assignments for style, preserves a newer assignment when removing an old slot, and avoids redundant work for unchanged assignments.

#### 7d6f77bdf36e — LibWeb: Recompute style for descendants when dir/lang changes

Source: [7d6f77bdf36e](https://github.com/LadybirdBrowser/ladybird/commit/7d6f77bdf36eb51c46b27a31e38718906596a5da). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** dom/element.v

**Evidence:** dom/element.v publish_language_and_directionality visits inclusive shadow descendants, publishes language changes and dirties direction/language styles; dir/lang attribute branches call it.

#### 5904a21a565a — LibWeb: Clear pseudo-element style data when no rule matches

Source: [5904a21a565a](https://github.com/LadybirdBrowser/ladybird/commit/5904a21a565a7c6f8dc77e618190b697bed4c19d). **Translated.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/computed_interpolation.v; css/style_computer.v

**Evidence:** Clear pseudo custom-property state on create-pseudo computation returning none in css/computed_interpolation.v and on the candidate-cache bypass in css/style_computer.v. Native CascadedProperties is transient scratch. Exact two-file manifest 81ca2113d41c4fa1f425b2ccc057b55dcced95c8; original/result blobs independently fetched and replayed. Root independently reviewed and approved.

**Boundary:** Ordinary computed-style queries keep their normal computation path. No runtime or test claim.

#### b27c6d68e8f3 — LibWeb: Dedup @font-face fetches by source URL

Source: [b27c6d68e8f3](https://github.com/LadybirdBrowser/ladybird/commit/b27c6d68e8f3dd406e46a506e64e32b8cd451f83). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/font_face_values.v

**Evidence:** FontComputer.load_font_face in css/font_face_values.v caches by the complete ordered source URL/modifier list; repeat requests subscribe to the existing FontLoader. subscribe dispatches immediately after completion or queues callbacks; font_did_load_or_fail publishes all queued completions.

**Boundary:** Native cache key is stricter than the older first-URL key; no duplicate cache added.

#### d90c5b295a0a — LibWeb: Honor text argument of FontFaceSet.load() / .check()

Source: [d90c5b295a0a](https://github.com/LadybirdBrowser/ladybird/commit/d90c5b295a0a1bd03a83ec4428c1b9cd28fe0509). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/font_face_values.v

**Evidence:** FontFaceSet.find_matching_font_faces in css/font_face_values.v filters by text runes and unicode ranges; public load/check default text is a space and pass it to the matcher.

**Boundary:** Font shorthand matching has separate native TODOs outside this source change.

#### 8c49029bb76a — LibGfx+LibWeb: Only trigger @font-face loads from text shaping

Source: [8c49029bb76a](https://github.com/LadybirdBrowser/ladybird/commit/8c49029bb76a9aee9e5d1aa659d789c00a36f972). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** layout/document_tree_builder.v; layout/text_node_chunks.v

**Evidence:** FontCascadeList.font_for_code_point probes with trigger_pending_loads false and exposes a distinct shaping entry point with true; layout/document_tree_builder.v and layout/text_node_chunks.v resolve pending faces on actual text/shaping paths.

**Boundary:** Native has later font-display/cascade-generation policies; claim is scoped to the reviewed text-layout and probe owners, not every unrelated canvas path.

#### acabf765c1f1 — LibWeb+LibGfx: Defer @font-face fetches until a codepoint renders

Source: [acabf765c1f1](https://github.com/LadybirdBrowser/ladybird/commit/acabf765c1f1d7ea788338a5975e6584fa24906d). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/font_face_values.v

**Evidence:** CSSFontFace connection/register paths in css/font_face_values.v register without eager fetch; unloaded URL faces appear as pending cascade entries. Text shaping resolves relevant pending ranges. FontFaceSet clears an environment-pending ready state when the loading list is empty.

**Boundary:** Native defers URL faces more broadly and keeps pending references for font-display; the obsolete source remove-on-first-probe representation was not copied.

#### f916b3e11f69 — LibWeb: Skip layout update in handle_mousemove when not needed

Source: [f916b3e11f69](https://github.com/LadybirdBrowser/ladybird/commit/f916b3e11f69b79644f3f1d1e2adba22b637c571). **Deferred.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** page/event_handler.v; page/event_entry_points.v

**Evidence:** page/event_handler.v handle_mousemove has no equivalent unconditional update_layout call to move; node-backed handling dispatches pointer events, while selection/autoscroll support in page/event_entry_points.v is a different owner model.

**Boundary:** Did not establish an equivalent live layout-consumption gate for autoscroll/selection. A change needs active browser event/selection wiring review, not a no-op conditional around this helper.

#### a226d778e657 — LibWeb: Visit abstract list-style images

Source: [a226d778e657](https://github.com/LadybirdBrowser/ladybird/commit/a226d778e65771378046824cf280dca901d4ebd5). **Existing partial.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** layout/node.v

**Evidence:** layout/node.v stores list_style_image_ as optional css.StyleValue, including ImageSetStyleValue; materialization and observation work with the abstract stored image instead of a plain URL-only cast.

**Boundary:** Native value ownership and explicit observer cleanup do not expose the same tracing visitor hook; GC reachability parity was not established.

#### 61d79a1e47a2 — LibWeb: Parse CSS image-set()

Source: [61d79a1e47a2](https://github.com/LadybirdBrowser/ladybird/commit/61d79a1e47a215be993b5e31c5cf0dfbd8ac58f9). **Existing partial.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/parser_value_logic.v; v/parser_rules_selectors.v; css/image_color_values.v

**Evidence:** css/parser_value_logic.v parses standard and prefixed image-set with URL/string candidates, resolution/type descriptors, nested-image-set rejection and attr-taint rejection. ComponentValue recursively carries taint through substitution in parser_core.v/parser_rules_selectors.v. css/image_color_values.v owns abstract image-set selection/loading.

**Boundary:** Parser and native image-set owners are present. Full layout-node calculation-context propagation/abstract-image resource tracing of the upstream introduction was not established by this targeted review; no fresh end-to-end image-set claim.

#### eef11001ec3f — LibWeb: Avoid ref-count churn when diffing computed styles

Source: [eef11001ec3f](https://github.com/LadybirdBrowser/ladybird/commit/eef11001ec3ff4b3aed9f84ed00b6e3e32234fcd). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/borrowed_invalidation_values.v

**Evidence:** compute_property_invalidation receives optional pointers to dom.StyleValue; css/borrowed_invalidation_values.v preserves identity/borrowed scalar comparison without converting whole values for each property.

**Boundary:** No native/C++ refcount-performance equivalence measured.

#### 5d69c6d2b7eb — LibWeb: Filter by font width before weight in font matching

Source: [5d69c6d2b7eb](https://github.com/LadybirdBrowser/ladybird/commit/5d69c6d2b7eb7be60a30a6447db1648efa93d9f1). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/font_face_values.v

**Evidence:** css/font_face_values.v matches width buckets for author faces and platform typefaces, filters desired width before weight/slope ordering, then builds the matching cascade.

**Boundary:** Native platform fallback policy differs in broader scope; source width-before-weight behavior is already present.

#### 2ff967fd6fc0 — LibWeb: Track declared font width on `@font-face` rules

Source: [2ff967fd6fc0](https://github.com/LadybirdBrowser/ladybird/commit/2ff967fd6fc05404c022851b7bbdc3dae650d21b). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/font_face_values.v

**Evidence:** css/font_face_values.v stores cached_width_, parses declared stretch/width, keys registration and lookup by declared width, and updates that width through the descriptor setter.

**Boundary:** Review covers stored width and matching/register key paths; no blanket equivalence claim for every descriptor mutation.

#### 5cefb14707f4 — LibWeb: Switch font to loading in `FontFace::load()`

Source: [5cefb14707f4](https://github.com/LadybirdBrowser/ladybird/commit/5cefb14707f46ea745e160eeffbc3edb9d452164). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/font_face_values.v

**Evidence:** FontFaceObject.begin_url_load in css/font_face_values.v changes status to loading, switches each containing FontFaceSet when its loading list is empty and appends the face; both load entry points use the shared helper.

#### b1501dcb4504 — LibWeb: Avoid copying custom property maps in StyleComputer

Source: [b1501dcb4504](https://github.com/LadybirdBrowser/ladybird/commit/b1501dcb4504eb9de53da0a3d8e4c5668f82ea9d). **Already covered.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** css/computed_interpolation.v

**Evidence:** custom_property_own_values_differ in css/computed_interpolation.v directly compares borrowed own_values maps or their lengths; the C++ conditional temporary-map copy shape is absent.

#### bfead0cb20c3 — LibGfx: Cache ASCII font resolution in FontCascadeList

Source: [bfead0cb20c3](https://github.com/LadybirdBrowser/ladybird/commit/bfead0cb20c3bca6cec8a6f536fc8b6376992fc8). **Existing partial.**

**Review depth:** Complete upstream production diff and targeted native owner/caller review; tests excluded

**Native owner/candidate:** platform/font_plugin.v; layout/text_node_chunks.v

**Evidence:** platform/font_plugin.v/harfbuzz.c.v already cache ASCII glyph coverage for stable system-font instances and invalidate with font retirement generation. CSS cascade lookup plus layout/text_node_chunks.v still choose fonts through live pending-face/generation and glyph coverage checks.

**Boundary:** No append-only cascade invariant: public mutable fonts/pending faces, synchronous author-font completion, fallback/synthetic caps and system-font retirement prevent copying upstream's unversioned pointer cache safely. Direct cascade-result caching deferred.

### encoding/network/misc

#### e2f0c340d499 — LibWeb: Remove some outdated #import related FIXMEs

Source: [e2f0c340d499](https://github.com/LadybirdBrowser/ladybird/commit/e2f0c340d4993ab15c75494e8e777abb35f3e27d). **Not selected (tooling/docs).**

**Review depth:** Full upstream production diff

**Native owner/candidate:** Upstream IDL comments

**Evidence:** The changed IDL files only remove stale commented-out imports and FIXMEs; declarations remain unchanged.

#### 8b09a8e56892 — LibWeb/CSS: Add missing spec comment to consume_string_token()

Source: [8b09a8e56892](https://github.com/LadybirdBrowser/ladybird/commit/8b09a8e56892b579111e7bca0b2bcdaef55c8844). **Not selected (tooling/docs).**

**Review depth:** Full upstream production diff

**Native owner/candidate:** Upstream CSS tokenizer comments

**Evidence:** Only an explicit brace around the existing single return and a spec comment are added; no new native production behavior selected.

#### ff57727f736a — LibURL: Give resource:// URLs a tuple origin

Source: [ff57727f736a](https://github.com/LadybirdBrowser/ladybird/commit/ff57727f736a5cf03914c3c75b47c37c1f77ba8c). **Already covered.**

**Review depth:** Full upstream production diff and native URL origin owner review

**Native owner/candidate:** url/url_record.v; url/origin.v

**Evidence:** URL.origin already gives resource URLs an empty-host tuple origin with no port and leaves file-origin policy separate.

**Boundary:** This finding is the inspected URL-record origin behavior, not a browser-wide security-policy audit.

#### 1aeb08025038 — LibCompress: Treat LZW decoding errors as end of stream

Source: [1aeb08025038](https://github.com/LadybirdBrowser/ladybird/commit/1aeb08025038b8810118a4871c2894de54960dac). **Deferred.**

**Review depth:** Full upstream production diff; native image-codec boundary and limited lower-decoder search

**Native owner/candidate:** platform/image_codec_plugin.v; chromium/image_decode.v

**Evidence:** The source changes LibCompress LZW error termination. Native ImageCodecPlugin delegates decoding to installed host hooks; inspected browser image code carries decode identity/policy, not the source LZW loop.

**Boundary:** A matching GIF/TIFF/LZW implementation owner was not established. Do not add an unused helper or claim decoder/runtime equivalence from this boundary review.

#### 9375499e52ab — LibTextCodec: Add streaming decoder

Source: [9375499e52ab](https://github.com/LadybirdBrowser/ladybird/commit/9375499e52aba924e39dc34645d3ebd7ff7b5882). **Translated partially.**

**Review depth:** Full upstream production diff; native common/stream/caller and pinned V iconv-owner review

**Native owner/candidate:** encoding/text_decoder.v; encoding/text_decoder_stream.v; html/body_text_stream.v

**Evidence:** Added the upstream-derived incomplete-tail scans for Big5, EUC-JP and EUC-KR to the existing common incremental decode path. Complete prefixes retain the existing decoder/error path; final flush consumes retained input. Native UTF-8/UTF-16/Shift_JIS/GB18030 owners are preserved. Exact edits replay uniquely and output blob was refetched; root independently reviewed the three scans and pending-input/flush/reset behavior.

**Boundary:** ISO-2022-JP requires retained shift state. General LibTextCodec wrapper and incremental HTML-parser integration remain deferred; platform iconv mappings and malformed-input fallback are unchanged. No runtime/performance claim.

#### d48db4e88149 — LibWeb: Implement TextDecoderStream

Source: [d48db4e88149](https://github.com/LadybirdBrowser/ladybird/commit/d48db4e881491a9a006b9ff76d0a824af8515da0). **Existing partial.**

**Review depth:** Full upstream production diff; native stream/common owner and body-stream caller review

**Native owner/candidate:** encoding/text_decoder_stream.v; encoding/text_decoder.v; html/body_text_stream.v; html/blob_text_stream.v

**Evidence:** The native TextDecoderStream model already has constructor label validation, common options, incremental decode/flush and output queuing. The native Fetch/Blob UTF-8 text path creates a real streams.TransformStream around decode_chunk/flush.

**Boundary:** The general JS-exposed TextDecoderStream constructor, arbitrary BufferSource conversion and realm/prototype binding were not established by the inspected callers. Do not equate this model plus UTF-8 body adapter with the whole source binding.

#### e629e6a3235e — LibWeb: Extract TextDecoderCommon mixin into its own files

Source: [e629e6a3235e](https://github.com/LadybirdBrowser/ladybird/commit/e629e6a3235e60e72d5657faf45804f086468797). **Already covered.**

**Review depth:** Full upstream production diff and native shared-owner review

**Native owner/candidate:** encoding/text_decoder.v; encoding/text_decoder_stream.v

**Evidence:** TextDecoderCommonMixin already owns encoding, fatal, ignore-BOM, BOM-seen and incremental decoder state. Both native TextDecoder and TextDecoderStream embed that owner and use its getter/decode/reset operations.

**Boundary:** Native bool fatal representation is equivalent for the inspected option contract; this does not assert all Encoding API/browser binding parity.

#### 03d1b3735443 — RequestServer: Pre-resolve preconnect handles via our DNS resolver

Source: [03d1b3735443](https://github.com/LadybirdBrowser/ladybird/commit/03d1b3735443767f874fd584ad646185e7756bad). **Deferred.**

**Review depth:** Full upstream production diff; selected native request/connection and preconnect-owner review

**Native owner/candidate:** requestserver/curl_request.v; requestserver/curl_connection.v; loader/resource_loader.v; html/html_link_element.v

**Evidence:** Native asynchronous CurlRequest/CurlConnection exists, but uses OS/libcurl resolution. The inspected preconnect surfaces are a connection-preparation policy and host hook, rather than the source Request state machine carrying DNS results into CURLOPT_RESOLVE.

**Boundary:** Implementing source pre-resolution requires an owned DNS/result/Connect-mode boundary and caller integration; do not claim native networking is absent.

#### 6f4096a4ca71 — LibDNS: Run getaddrinfo on a thread pool to avoid event-loop freezes

Source: [6f4096a4ca71](https://github.com/LadybirdBrowser/ladybird/commit/6f4096a4ca711c1d277d6ca5fe0355bad74732c2). **Deferred.**

**Review depth:** Commit message and selected upstream Resolver hunks; selected native request/connection owner review

**Native owner/candidate:** requestserver/curl_request.v; requestserver/curl_connection.v; browsernet/cancellable_transport.h

**Evidence:** Source work moves getaddrinfo onto a coalesced thread-pool resolver and fans out promises, with A/AAAA race handling. Native curl transport and cancellation adapters exist at a different resolver boundary.

**Boundary:** No matched PendingSystemResolution owner was established; DNS worker/coalescing/result delivery migration remains deferred. Full large upstream patch was not read line-by-line.

#### f310c222cb9e — LibDNS: Honor negative-cache hits for completed lookups

Source: [f310c222cb9e](https://github.com/LadybirdBrowser/ladybird/commit/f310c222cb9e23c797ce86a0cba3e58c62637aad). **Deferred.**

**Review depth:** Full upstream production diff; selected native request/connection owner review

**Native owner/candidate:** requestserver/curl_request.v; requestserver/curl_connection.v; loader/resource_loader.v

**Evidence:** The source negative-cache predicate belongs to LibDNS LookupResult/Resolver state. The inspected native transport retains OS/libcurl resolution and does not expose a matching completed-lookup per-record-type cache contract.

**Boundary:** A native DNS owner/cache integration is needed before porting this predicate; no claim about libcurl's own internal negative-cache behavior.

#### 792a8c3a9c81 — LibWeb: Accept image/avif as a supported image MIME type

Source: [792a8c3a9c81](https://github.com/LadybirdBrowser/ladybird/commit/792a8c3a9c81b2931600876de831565d94edd753). **Already covered.**

**Review depth:** Full upstream production diff; shared MIME helper and HTML/CSS caller review

**Native owner/candidate:** platform/supported_image_types.v; html/supported_image_types.v; html/html_image_element.v; css/image_color_values.v

**Evidence:** The shared native supported-image MIME list already includes image/avif, and picture/source plus image-set candidates use it.

**Boundary:** MIME admission only; actual AVIF backend availability and decoding were not executed.

#### 30f37d691cf1 — LibWeb: Share supported image MIME type list

Source: [30f37d691cf1](https://github.com/LadybirdBrowser/ladybird/commit/30f37d691cf1a27bdff0115a1bc6e42f9268212a). **Already covered.**

**Review depth:** Full upstream production diff; shared MIME helper and HTML/CSS caller review

**Native owner/candidate:** platform/supported_image_types.v; html/supported_image_types.v; html/html_image_element.v; css/image_color_values.v

**Evidence:** HTML delegates is_supported_image_type to the same platform helper used by CSS image-set. The source's shared-list behavior already exists.

**Boundary:** The native helper also strips parameters and normalizes case; deriving availability from registered decoders remains outside this source.

#### fdbdb0ecd283 — LibWebView+UI: Show an error page when we cannot sanitize a URL

Source: [fdbdb0ecd283](https://github.com/LadybirdBrowser/ladybird/commit/fdbdb0ecd2837d10ff350363d820c23af7a074f0). **Deferred.**

**Review depth:** Full upstream production diff and limited native URL-entry-point search

**Native owner/candidate:** V/UI2 browser navigation boundary (not fully mapped)

**Evidence:** Source adds navigation-error rendering and integrates failed URL sanitization into AppKit/Qt entry points. No exact native V/UI2 entry-point mapping was established in this review.

**Boundary:** Requires native V/UI2 navigation/error flow review; do not copy upstream AppKit/Qt UI code into Vox.

#### 83eda625d598 — LibWebView: Remove new tab page URL from sanitize_urls API

Source: [83eda625d598](https://github.com/LadybirdBrowser/ladybird/commit/83eda625d59876d6f4590fce8d43392f438c00b0). **Deferred.**

**Review depth:** Full upstream production diff and limited native URL-entry-point search

**Native owner/candidate:** V/UI2 browser settings/navigation boundary (not fully mapped)

**Evidence:** Source moves new-tab fallback ownership into LibWebView Application settings and removes the explicit sanitize_urls parameter.

**Boundary:** No matching native caller/API contract was established; keep settings ownership migration deferred.

## Additional screened migration and refactor records

The following 36 CSS/parser migration and helper-extraction sources remain **Message/files**, not Detailed. These notes preserve the screening decision and deferred scope; they do not upgrade it to a full production-diff or native-equivalence review.

| Source | Screening decision | Deferred scope |
| --- | --- | --- |
| [355fb6b8252c](https://github.com/LadybirdBrowser/ladybird/commit/355fb6b8252cca1b3b1ff948a926a988a1226af6) | Rust tokenizer/FFI migration or adjacent C++ tokenizer cleanup. Native V parser/tokenizer stays its own implementation. | No tokenizer performance equivalence or source-level behavior coverage claim. |
| [46d0d241e6fe](https://github.com/LadybirdBrowser/ladybird/commit/46d0d241e6fed57b9bc8991649b157ef12eb4098) | Rust tokenizer/FFI migration or adjacent C++ tokenizer cleanup. Native V parser/tokenizer stays its own implementation. | No tokenizer performance equivalence or source-level behavior coverage claim. |
| [d7bfbe3ee1df](https://github.com/LadybirdBrowser/ladybird/commit/d7bfbe3ee1dfbc1d6e585375462e17f70d82bc33) | Rust tokenizer/FFI migration or adjacent C++ tokenizer cleanup. Native V parser/tokenizer stays its own implementation. | No tokenizer performance equivalence or source-level behavior coverage claim. |
| [5e29a2a4199f](https://github.com/LadybirdBrowser/ladybird/commit/5e29a2a4199ff457afb05722b195fe159ea0467c) | Rust tokenizer/FFI migration or adjacent C++ tokenizer cleanup. Native V parser/tokenizer stays its own implementation. | No tokenizer performance equivalence or source-level behavior coverage claim. |
| [305d3eeb8051](https://github.com/LadybirdBrowser/ladybird/commit/305d3eeb8051c8b4e9b07d3d15c32b46fbf84044) | Rust tokenizer/FFI migration or adjacent C++ tokenizer cleanup. Native V parser/tokenizer stays its own implementation. | No tokenizer performance equivalence or source-level behavior coverage claim. |
| [77cdbd278d14](https://github.com/LadybirdBrowser/ladybird/commit/77cdbd278d146c7f30462c8aada6bdb8d672886c) | Rust tokenizer/FFI migration or adjacent C++ tokenizer cleanup. Native V parser/tokenizer stays its own implementation. | No tokenizer performance equivalence or source-level behavior coverage claim. |
| [b02d96220c9c](https://github.com/LadybirdBrowser/ladybird/commit/b02d96220c9c866d183df249a41c90c73e6755c2) | Rust tokenizer/FFI migration or adjacent C++ tokenizer cleanup. Native V parser/tokenizer stays its own implementation. | No tokenizer performance equivalence or source-level behavior coverage claim. |
| [4278194d9620](https://github.com/LadybirdBrowser/ladybird/commit/4278194d962044dba9d24ec5ff80ab911b405a47) | Rust tokenizer/FFI migration or adjacent C++ tokenizer cleanup. Native V parser/tokenizer stays its own implementation. | No tokenizer performance equivalence or source-level behavior coverage claim. |
| [30043210e383](https://github.com/LadybirdBrowser/ladybird/commit/30043210e38354c041cfb63bb9934fbde471a5b4) | Rust tokenizer/FFI migration or adjacent C++ tokenizer cleanup. Native V parser/tokenizer stays its own implementation. | No tokenizer performance equivalence or source-level behavior coverage claim. |
| [d5dd64cf972c](https://github.com/LadybirdBrowser/ladybird/commit/d5dd64cf972c9757703e4aa249696b71b94bbe91) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [c919f1c28fc7](https://github.com/LadybirdBrowser/ladybird/commit/c919f1c28fc786fdb05da751a3c3daee900855ad) | Diagnostic/style-invalidation counter and dump plumbing not selected as a production behavior port. | No test/internals instrumentation was added; tests excluded per user. |
| [09aefc2cd516](https://github.com/LadybirdBrowser/ladybird/commit/09aefc2cd516b1c29f8e0e385909b47c932b1bdb) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [007dc28d16a3](https://github.com/LadybirdBrowser/ladybird/commit/007dc28d16a3785ce30f87ddfc493a3c2bf09da7) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [83dfed14ad51](https://github.com/LadybirdBrowser/ladybird/commit/83dfed14ad510de98a4f36e5ed6ddb5443c5f4b3) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [c93dad760091](https://github.com/LadybirdBrowser/ladybird/commit/c93dad7600919e8ee057eb0c4d2c75bed534f62b) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [b8c246956688](https://github.com/LadybirdBrowser/ladybird/commit/b8c2469566887b9e17007053f3a4cc68e2f26916) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [0a938fdd5106](https://github.com/LadybirdBrowser/ladybird/commit/0a938fdd5106d9e19efeaf68fe78dc8a94363439) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [98b13da3b431](https://github.com/LadybirdBrowser/ladybird/commit/98b13da3b431b5197424e001606b832278edb188) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [c191d51af1bb](https://github.com/LadybirdBrowser/ladybird/commit/c191d51af1bbc306c2056d7246d3e51beca2da96) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [bc0059cfd522](https://github.com/LadybirdBrowser/ladybird/commit/bc0059cfd5225ec507273686f1ad52091c9f357a) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [1ba3ec6ae72a](https://github.com/LadybirdBrowser/ladybird/commit/1ba3ec6ae72ad13c4911a48c5dda90f147a1da41) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [b0effb31675f](https://github.com/LadybirdBrowser/ladybird/commit/b0effb31675fa0008192909462c58ee6d00eb81b) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [3d8fa1ed2619](https://github.com/LadybirdBrowser/ladybird/commit/3d8fa1ed261914e03741df47d3f9174ed4e28228) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [6069bcdcc733](https://github.com/LadybirdBrowser/ladybird/commit/6069bcdcc733af960938a3a5d743905a5abd9ac0) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [84f414022667](https://github.com/LadybirdBrowser/ladybird/commit/84f4140226672b48469c4d51760004c959d6b13f) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [eeab3671c208](https://github.com/LadybirdBrowser/ladybird/commit/eeab3671c2083bd636a5eb6b13cb71d1d517850f) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [66c10ed1906b](https://github.com/LadybirdBrowser/ladybird/commit/66c10ed1906b0c2f29fde3304f7751477ab71a76) | C++ CSS value-type parser generation scaffolding/migration was not selected for the native V implementation. | No generated font-weight parser equivalence claim. |
| [8849435d6f23](https://github.com/LadybirdBrowser/ladybird/commit/8849435d6f2354dafe206f54e92bc77d15fc331b) | C++ CSS value-type parser generation scaffolding/migration was not selected for the native V implementation. | No generated font-weight parser equivalence claim. |
| [08dd93a8e04f](https://github.com/LadybirdBrowser/ladybird/commit/08dd93a8e04f63aa2eb4dd04a8e39924e3447166) | Diagnostic/style-invalidation counter and dump plumbing not selected as a production behavior port. | No test/internals instrumentation was added; tests excluded per user. |
| [89e5deb7b982](https://github.com/LadybirdBrowser/ladybird/commit/89e5deb7b9829e264b6efcec0786af88d1d0a794) | Upstream CSS invalidation ownership/helper refactor or scope-lookup consolidation. Native invalidation owners/callers were inspected for the separate functional fixes above. | No behavior-changing port selected solely from a C++ namespace/file move. Source-specific equivalence is not asserted. |
| [a870475f2ba6](https://github.com/LadybirdBrowser/ladybird/commit/a870475f2ba689c8088e8afb80ed532ce0b1b8a9) | Diagnostic/style-invalidation counter and dump plumbing not selected as a production behavior port. | No test/internals instrumentation was added; tests excluded per user. |
| [6b7fb4b273de](https://github.com/LadybirdBrowser/ladybird/commit/6b7fb4b273de2f51aa09b2cbb9d0de19e4aceece) | Generic FunctionStyleValue migration screened. Native parser and style values already use generic FunctionStyleValue at inspected callers. | Complete migration equivalence across scroll/view/add/font-feature consumers was not established. |
| [6aeaf69cd345](https://github.com/LadybirdBrowser/ladybird/commit/6aeaf69cd345732d17c5038bf8ab25af13bed41e) | Generic FunctionStyleValue migration screened. Native parser and style values already use generic FunctionStyleValue at inspected callers. | Complete migration equivalence across scroll/view/add/font-feature consumers was not established. |
| [3bfebf862bf7](https://github.com/LadybirdBrowser/ladybird/commit/3bfebf862bf7705402c3ac2938404350fd6d07f6) | Generic FunctionStyleValue migration screened. Native parser and style values already use generic FunctionStyleValue at inspected callers. | Complete migration equivalence across scroll/view/add/font-feature consumers was not established. |
| [c846b289a960](https://github.com/LadybirdBrowser/ladybird/commit/c846b289a960974476bc9c32d47062335f777a34) | Generic FunctionStyleValue migration screened. Native parser and style values already use generic FunctionStyleValue at inspected callers. | Complete migration equivalence across scroll/view/add/font-feature consumers was not established. |
| [c558d67ba988](https://github.com/LadybirdBrowser/ladybird/commit/c558d67ba9886a12ac5fa7db600f764d1ded7765) | Generic FunctionStyleValue migration screened. Native parser and style values already use generic FunctionStyleValue at inspected callers. | Complete migration equivalence across scroll/view/add/font-feature consumers was not established. |

## Continuation

The next older ten-day window is **April 14–23, 2026 UTC**, with inclusive start `2026-04-14T00:00:00Z` and exclusive end `2026-04-24T00:00:00Z`.

Deferred entries remain a review queue. They are not presented as unsupported or missing native subsystems without the source-specific evidence recorded above.
