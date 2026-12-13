# Ladybird inventory: 2026-04-14 through 2026-04-23

## Scope and provenance

This is the next ten-day window immediately preceding the April 24–May 3 batch. It covers Ladybird committer timestamps from `2026-04-14T00:00:00Z` inclusive to `2026-04-24T00:00:00Z` exclusive. Author dates were not used to assign commits to days.

Vox native source was pinned to [663df6b3183f8ba59b846d2309e88f6415ac08b0](https://github.com/vox-browser/vox/commit/663df6b3183f8ba59b846d2309e88f6415ac08b0), the head of [PR #88](https://github.com/vox-browser/vox/pull/88) and base of this stacked batch. Its tree is `fb08e4640fb4306bbe4d057bc791750438be3a14`. The inventory contains **352 distinct upstream commits** and **2,379 changed-file entries**, including upstream test paths.

The GitHub default-branch commit listing used `per_page=100`. Pages 1–4 contained **100, 100, 100 and 52 commits**; pages 5 and 6 were empty. Complete commit-detail file lists were retrieved for every source. Two sources required additional changed-file pages:

- [fd44da682969](https://github.com/LadybirdBrowser/ladybird/commit/fd44da68296960ce859af5230e5f3c133fbd9adc), one bindings header and implementation per IDL: **637 files**, pages **100, 100, 100, 100, 100, 100 and 37**.
- [c3fb1be321e4](https://github.com/LadybirdBrowser/ladybird/commit/c3fb1be321e4d0d7779374a258c05fc58bdb3258), removal of the GN build system: **181 files**, pages **100 and 81**.

No duplicate source SHA or duplicate per-source path remains. Each source timestamp is inside the window, and the sum of its changed-file line counts agrees with the commit-detail total. These are inventory completeness checks; they are not behavior tests.

- Commit listing endpoint: `https://api.github.com/repos/LadybirdBrowser/ladybird/commits?since=2026-04-14T00:00:00Z&until=2026-04-23T23:59:59Z&per_page=100&page={page}`.
- Per-source detail endpoint: `https://api.github.com/repos/LadybirdBrowser/ladybird/commits/{full_sha}?per_page=100&page={page}`.
- Newest included commit: [3cf24872c477](https://github.com/LadybirdBrowser/ladybird/commit/3cf24872c4772aad3cf6ab93da2d69df6d04d317) at `2026-04-23T20:37:06Z`.
- Oldest included commit: [df0fdee2a0ad](https://github.com/LadybirdBrowser/ladybird/commit/df0fdee2a0addc3785d79934726c47fa80f22883) at `2026-04-14T06:14:43Z`.
- Compact source-list provenance blob preserved in Vox: `5198212c62b733dd6495d921cf9bb412b1e8af9a`.
- Complete source metadata and changed-file inventory blob preserved in Vox: `7a423fdf36e350ce2258b0c4173ed692af8c7948`.
- Complete metadata SHA-256: `6cbaa6e0e525e20cfb107591e5ffff4d4c9510e3017fdf945ce61a4fa331e59e`.

Every commit message and complete changed-file inventory was screened. The **123 sources marked Detailed** received the narrower review recorded below: **113 full upstream production-diff reviews**, **7 selected production-patch reviews**, and **3 message/files plus selected native-owner reviews**. Tests were excluded from production-diff review. Native inspection depth varies and is stated for each source; a full upstream patch review does not imply complete native integration review. The other **229 rows** received message and file-path screening only. This document does not claim a line-by-line review or native implementation mapping for every upstream commit.

**9 upstream sources receive new production changes in 10 native files**, through 9 focused translations. Source-specific implementation boundaries are recorded below. One change affects token diagnostics only.

## Dispositions

| Disposition | Sources | Meaning |
| --- | ---: | --- |
| Translated | 9 | Production behavior or diagnostics adapted to the inspected native owner and callers; source-specific boundaries remain in the detailed notes. |
| Already covered | 77 | The inspected native owner already has the relevant behavior, or its representation avoids the specific upstream defect. This is bounded evidence, not whole-subsystem parity. |
| Existing partial | 20 | Relevant native behavior exists, but owner/caller or representation work remains unresolved; no new implementation for this source. |
| Deferred | 128 | Retained for follow-up. Message/files-only rows have no established exact native mapping; detailed rows record the specific unresolved work. |
| Skipped tests | 22 | Test paths, test harnesses or explicitly test-only diagnostics; skipped at the user's request. |
| Not selected (tooling/docs) | 96 | Build, generator, CI, documentation or nonfunctional cleanup changes; no native production behavior selected. Generator-only rows do not claim generated behavior is irrelevant or equivalent. |

### Coverage by committer day

| UTC day | Commits |
| --- | ---: |
| 2026-04-14 | 41 |
| 2026-04-15 | 36 |
| 2026-04-16 | 41 |
| 2026-04-17 | 41 |
| 2026-04-18 | 19 |
| 2026-04-19 | 12 |
| 2026-04-20 | 30 |
| 2026-04-21 | 19 |
| 2026-04-22 | 73 |
| 2026-04-23 | 40 |
| **Total** | **352** |

### Review depth

| Review category | Sources | Meaning |
| --- | ---: | --- |
| Full production diff | 113 | All upstream production changes were read; the native inspection boundary is recorded individually. Tests were excluded. |
| Selected production patches | 7 | Specific upstream production hunks/files and the stated native owners were reviewed; the rest of the source diff is not claimed reviewed. |
| Message/native-owner | 3 | Commit message and complete paths plus selected native implementation/status evidence; no complete upstream diff review. |
| Message/files | 229 | Commit message and complete changed-file inventory screened; exact native mapping and production-diff equivalence are not established. |

## Selected translations and implementation boundaries

| Translation | Upstream source | Native files | Result and boundary |
| --- | --- | --- | --- |
| LibJS: Shift simple packed and holey arrays through native storage | [bfbc3352b52b](https://github.com/LadybirdBrowser/ladybird/commit/bfbc3352b52bfc2e509624c8cfd426e9690ca4f7) | `libjs/array_shift.v` | Adapt packed and holey shift fast paths to the native property vector. Require writable length and default indexed data descriptors; holey arrays also require extensibility and an ordinary index-free prototype chain. Compact and renumber indices while preserving named properties and generic fallback. The native representation requires per-property key adjustment rather than the upstream Value-array memmove. Budget accounting matches the generic loop; insufficient-budget cases retain its partial mutations. No runtime or performance measurement. |
| CSS: Restrict dimension-percentage parsing to its resolution dimension | [ca1b433d275d](https://github.com/LadybirdBrowser/ladybird/commit/ca1b433d275d25dc4c8cd989ef15aaf526de253f) | `css/parser_value_logic.v` | Only probe a dimension-percentage grammar when the selected property resolves percentages against that dimension, retaining plain-dimension fallback and transactional token consumption. The shared native numeric-property dispatcher replaces four upstream call-site gates. No parser API or broad numeric-range migration is included. |
| CSS: Clamp bounded color filters during absolutization | [fc5dae8615df](https://github.com/LadybirdBrowser/ladybird/commit/fc5dae8615df86002501963745cda53e422952a7) | `css/parser_value_logic.v`; `css/more_style_values.v` | Clamp grayscale, invert, opacity and sepia amounts to [0,1] after resolving their computed value, and remove their parser-specific computed clamp so the filter owner enforces the bound. Literal parse-time validation remains intact; brightness, contrast and saturate retain their nonnegative unbounded ranges. The explicit computed clamp also covers filter values constructed outside the CSS parser. |
| CSS: Skip unstyled descendants in animation inheritance updates | [06ee7bc532b1](https://github.com/LadybirdBrowser/ladybird/commit/06ee7bc532b10082eb7eae4ddf0e941ae69709aa) | `css/style_computer.v` | Skip an unstyled descendant and its subtree before entering inherited-style refresh or its full-cascade fallbacks during animation updates. Native cascaded properties are temporary scratch; retained computed-property presence identifies whether the element has completed its initial style computation. The regular recursive style update remains responsible for new descendants. |
| CSS: Enable variable-font technology support | [75ae9abe7a01](https://github.com/LadybirdBrowser/ladybird/commit/75ae9abe7a0197eb2d79a7e46c72cdadbbe4ba53) | `css/font_face_values.v` | Recognize tech(variations) as supported so variable-font sources and font-tech support queries reach the existing native variation-axis implementation. Reviewed the native FontComputer/PlatformFont axis handoff, per-face supported-axis clamping and hb_font_set_variations. This updates capability reporting, without claiming complete variable-font descriptor behavior or a new runtime rendering result. |
| CSS: Use clamped numeric values in token diagnostics | [dbe0cb4b1d17](https://github.com/LadybirdBrowser/ladybird/commit/dbe0cb4b1d17456ed7a8c0f2bda10bf53d191924) | `css/parser_core.v` | Read number_value() when formatting a Number token's diagnostic string, matching the existing dimension and percentage diagnostics and the parser's finite numeric range. This is a diagnostic-only translation; number parsing and clamping behavior were already present. |
| HTML: Compare form supported names directly in tree order | [e63af74dda21](https://github.com/LadybirdBrowser/ladybird/commit/e63af74dda214b5148c1be60df488e0d2f74bad6) | `html/html_form_element.v` | Use the upstream TreeNode::is_before preorder walk and pointer identity when sorting names from different form-associated elements, avoiding compare_document_position's ancestor arrays and attribute handling. Retain source and age ordering for names on the same element. Native Node.is_preceding still delegates to compare_document_position. The source's allocation-free preorder algorithm is inlined at the form comparator; no broader Node API migration or measured speedup is claimed. |
| HTML: Detach video tracks before clearing selectedness | [938c254d6fd7](https://github.com/LadybirdBrowser/ladybird/commit/938c254d6fd75a29289502ad35c379f648ab3b95) | `html/media_tracks.v` | Clear the removed VideoTrack's list reference before deselecting it, avoiding change notifications and playback-selection callbacks on its former list during bulk removal. The other source hunk is already covered: queued video-track change tasks capture the original list in HTMLMediaElement.add_video_track. The production bulk-removal caller resets playback before removal and clears selected_video_track afterwards; list natural-dimension updates remain intact. |
| DOM: Share cached selectors across matches and closest | [d629cc379a8e](https://github.com/LadybirdBrowser/ladybird/commit/d629cc379a8eb55234e5d45424f82acb32ebf512) | `dom/element.v`; `css/dom_query.v` | Use the existing retained document selector cache for fallback matches() and closest(), and apply its named-namespace rejection to the already-cached checked CSS matcher. All query entry points reuse native parsed syntax while preserving live matching scope and results. Native CSS already caches parsed selector plans; the direct checked matches path is retained, and the newer 2048-entry DOM cache bound is preserved. This completes the remaining shared-cache/namespace slice rather than replacing the native owner graph. closest retains its existing optional-return error contract; no new IDL/runtime or measured performance parity claim. |

No tests or fixtures were added, modified or run, as requested. Source review and exact implementation-blob replay establish intended source contents, not runtime behavior or measured performance. Compiler validation and its result are recorded separately in the [batch audit](LADYBIRD_2026-04-14_2026-04-23.md).

## Complete commit ledger

Times below are UTC committer times within the day's heading. **Files** counts all changed paths, including tests. **Message/files** means message plus complete changed-file inventory only; **Detailed** means an individual record appears in the detailed review section. Native owner hints on message/files-only rows are candidates, not evidence of an inspected or absent implementation.

### 2026-04-23

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [3cf24872c477](https://github.com/LadybirdBrowser/ladybird/commit/3cf24872c4772aad3cf6ab93da2d69df6d04d317) | 20:37:06 | LibWeb: Fix crash removing link stylesheet nested in a shadow tree | 3 | Already covered | Detailed | dom/document.v; css/dom_css_bridge.v; html/html_link_element.v |
| [bd4ef4b95a2e](https://github.com/LadybirdBrowser/ladybird/commit/bd4ef4b95a2e8f60689352b6d9e01a6988e0113b) | 20:12:13 | LibIDL: Resolve JSON interface types via context | 3 | Not selected (tooling/docs) | Message/files | — |
| [e8c221bed4ee](https://github.com/LadybirdBrowser/ladybird/commit/e8c221bed4eef2e2c920fce81c996a74cd45ed7b) | 20:12:13 | LibWeb/Bindings: Resolve inherited interfaces via IDL context | 1 | Not selected (tooling/docs) | Message/files | — |
| [64736db9e44b](https://github.com/LadybirdBrowser/ladybird/commit/64736db9e44b6cdb9c86a279f2d877b09b7a380d) | 20:12:13 | LibWeb/EncryptedMediaExtensions: Move EME dictionaries out of Bindings | 8 | Deferred | Message/files | Native integration candidate |
| [0cf991e205a7](https://github.com/LadybirdBrowser/ladybird/commit/0cf991e205a7351131c0a20449d05651b59dd467) | 20:12:13 | LibWeb/Crypto: Move WebCrypto dictionaries into Crypto namespace | 6 | Deferred | Message/files | Native integration candidate |
| [bfbc3352b52b](https://github.com/LadybirdBrowser/ladybird/commit/bfbc3352b52bfc2e509624c8cfd426e9690ca4f7) | 19:47:21 | LibJS: Extend Array.prototype.shift() fast path to holey arrays | 2 | Translated | Detailed | libjs/array_shift.v; libjs/array_object.v; libjs/object_checked.v; libjs/interpreter.v; libjs/property_lookup.v; libjs/prototype_lookup.v |
| [ad7177eccb85](https://github.com/LadybirdBrowser/ladybird/commit/ad7177eccb85fc02f01f44b2a46e42d1403e307f) | 19:47:21 | LibJS: Use memmove in Object::indexed_take_first() | 1 | Deferred | Detailed | libjs/array_object.v; libjs/array_shift.v |
| [3d3b02b9c09e](https://github.com/LadybirdBrowser/ladybird/commit/3d3b02b9c09e363a80b781e130a96d569efcf370) | 19:43:01 | LibJS: Use the real globalThis value | 3 | Already covered | Detailed | libjs/realm.v; libjs/global_environment.v |
| [36e6323d1f22](https://github.com/LadybirdBrowser/ladybird/commit/36e6323d1f2248a21f5b1a69790c1a06f1d97cd9) | 17:50:01 | Meta: Ignore log files | 1 | Not selected (tooling/docs) | Message/files | — |
| [107f55581d9f](https://github.com/LadybirdBrowser/ladybird/commit/107f55581d9f6ae7a8679478b386093b4bd25f74) | 16:48:56 | LibTest: Make the testrunner show a nice progress bar test-web-style | 1 | Skipped tests | Message/files | — |
| [909013b97221](https://github.com/LadybirdBrowser/ladybird/commit/909013b97221bb2af53e54f642b3e78b986d5e89) | 16:48:56 | LibWeb+LibTest: Move the progress bar/status printing stuff to LibTest | 3 | Skipped tests | Message/files | — |
| [ce7b69ff313f](https://github.com/LadybirdBrowser/ladybird/commit/ce7b69ff313fccd2e22e1ef86ec6dd15539c67e7) | 16:36:08 | Meta: Move utility scripts to a subfolder | 17 | Not selected (tooling/docs) | Message/files | — |
| [59d320a1d34b](https://github.com/LadybirdBrowser/ladybird/commit/59d320a1d34bb7cbe0410c367bd8b6f1561cf2ab) | 16:36:08 | Meta: Remove configure-clangd.sh | 2 | Not selected (tooling/docs) | Message/files | — |
| [f30f959f68a6](https://github.com/LadybirdBrowser/ladybird/commit/f30f959f68a61b2d0365cd9026f3170fb740bbeb) | 15:32:08 | Meta: Thread `-j` through the vcpkg-reaching subcommands | 1 | Not selected (tooling/docs) | Message/files | — |
| [928a5247ff30](https://github.com/LadybirdBrowser/ladybird/commit/928a5247ff309b9f1be4464b810d18b5c7d6612d) | 14:45:22 | LibWeb: Narrow stylesheet add/remove invalidation | 44 | Already covered | Detailed | css/cssom_rules.v; css/style_sheet_invalidation.v |
| [cfa75e6eb432](https://github.com/LadybirdBrowser/ladybird/commit/cfa75e6eb4323d3b6ae7bbc78c1945563ed88e4c) | 14:45:22 | LibWeb: Invalidate stylesheet owners when disabled state changes | 6 | Already covered | Detailed | css/cssom_rules.v |
| [a0dc0c61f4e1](https://github.com/LadybirdBrowser/ladybird/commit/a0dc0c61f4e1389bc1dd822052c36ac690d9ce58) | 14:45:22 | LibWeb: Scope broad shadow-root stylesheet invalidation | 11 | Already covered | Detailed | css/cssom_rules.v; css/style_sheet_invalidation.v |
| [4e9276521109](https://github.com/LadybirdBrowser/ladybird/commit/4e92765211095ab6a96a9b528ecfb593ee6deeb5) | 14:45:22 | LibWeb: Narrow @keyframes insertRule() invalidation | 15 | Already covered | Detailed | css/style_sheet_invalidation.v |
| [b6559d384697](https://github.com/LadybirdBrowser/ladybird/commit/b6559d384697bede5de8f0e159395ffa78c6ee5d) | 14:45:22 | LibWeb: Narrow inline stylesheet insertRule() invalidation | 10 | Already covered | Detailed | css/style_sheet_invalidation.v |
| [73aafc2adeb0](https://github.com/LadybirdBrowser/ladybird/commit/73aafc2adeb0d95a4a4e9cbbf7e3a77c03058747) | 14:45:22 | LibWeb: Expose full-style-invalidation counter through Internals | 3 | Skipped tests | Message/files | — |
| [e29281893ac1](https://github.com/LadybirdBrowser/ladybird/commit/e29281893ac116a7fd9e2740d5cf1d9674ca4573) | 14:45:22 | LibWeb: Preserve pending style-update flags across document adoption | 3 | Already covered | Detailed | dom/node.v |
| [cfa24d336790](https://github.com/LadybirdBrowser/ladybird/commit/cfa24d33679043e46b425e3c0b62025e6af1e2cd) | 13:42:07 | LibIPC: Return a StringView for IPC message names | 2 | Not selected (tooling/docs) | Message/files | — |
| [373db4e15700](https://github.com/LadybirdBrowser/ladybird/commit/373db4e1570048641a2d102d4ed2bcc990b23475) | 13:42:07 | LibIPC: Inline some generated if statements / function calls | 1 | Not selected (tooling/docs) | Message/files | — |
| [90d53c0d12df](https://github.com/LadybirdBrowser/ladybird/commit/90d53c0d12dfb39bb20853a395f95aa76802d7a5) | 13:42:07 | LibIPC: Generate zero-argument IPC message handlers with less code | 1 | Not selected (tooling/docs) | Message/files | — |
| [e9515a310946](https://github.com/LadybirdBrowser/ladybird/commit/e9515a31094670fb148e3e720a953e2b2eb4a5b5) | 13:42:07 | LibIPC: Use snake cased message names for IPC message handlers | 1 | Not selected (tooling/docs) | Message/files | — |
| [6567b715731e](https://github.com/LadybirdBrowser/ladybird/commit/6567b715731e7d5844e85dea95127cbe6a9a0cbf) | 13:42:07 | LibIPC: Format constructors to be more readable | 1 | Not selected (tooling/docs) | Message/files | — |
| [fff7598ea905](https://github.com/LadybirdBrowser/ladybird/commit/fff7598ea905538cdbdd00cc404766ec36417396) | 13:42:07 | LibIPC: Remove needless virtual destructor overrides | 1 | Not selected (tooling/docs) | Message/files | — |
| [899de41e04c0](https://github.com/LadybirdBrowser/ladybird/commit/899de41e04c0249ac917b50884fa15b990a7d83d) | 13:42:07 | LibIPC: Remove some superfluous whitespace from generated IPC defintions | 1 | Not selected (tooling/docs) | Message/files | — |
| [464a3296b9f9](https://github.com/LadybirdBrowser/ladybird/commit/464a3296b9f9a9c1c514aef63a319a24bcea6883) | 13:42:07 | LibIPC: Bump opening braces for functions to a new line | 1 | Not selected (tooling/docs) | Message/files | — |
| [b483445072d4](https://github.com/LadybirdBrowser/ladybird/commit/b483445072d429caca9c88d07441316e9473f239) | 11:31:19 | Meta: Replace IPCMagicLinter with a python linter | 6 | Not selected (tooling/docs) | Message/files | — |
| [922b81127986](https://github.com/LadybirdBrowser/ladybird/commit/922b81127986c3b6fefc8ae5cd121f51e2ada2a0) | 11:31:19 | Meta: Replace IPCCompiler with a python generator | 7 | Not selected (tooling/docs) | Message/files | — |
| [3f73528cad04](https://github.com/LadybirdBrowser/ladybird/commit/3f73528cad041322fcf44a3f5c23c993011d46be) | 11:31:19 | Meta: Move linter helpers to a subdirectory | 15 | Not selected (tooling/docs) | Message/files | — |
| [5c34c7f5548c](https://github.com/LadybirdBrowser/ladybird/commit/5c34c7f5548c29cff6458b5d7372b16deca2994c) | 11:31:19 | Meta: Move python code generators to a subdirectory | 15 | Not selected (tooling/docs) | Message/files | — |
| [b0acc18f9bbc](https://github.com/LadybirdBrowser/ladybird/commit/b0acc18f9bbc5b900c1edb51096687de16ecbee1) | 08:23:02 | LibWeb: Clamp limited grid item contributions by fixed max tracks | 4 | Already covered | Detailed | layout/grid_formatting_context.v |
| [64938e257af3](https://github.com/LadybirdBrowser/ladybird/commit/64938e257af36e77a809f955ddb86cc93e40f204) | 05:07:49 | LibWeb: Move Document XPath methods to mixin | 1 | Deferred | Message/files | dom/ |
| [5a97dba495e9](https://github.com/LadybirdBrowser/ladybird/commit/5a97dba495e9c3420e5ed80d7e26084ab6537ed7) | 05:07:49 | LibWeb: Model Function as a callback type | 4 | Deferred | Message/files | html/ |
| [23e30067a0e4](https://github.com/LadybirdBrowser/ladybird/commit/23e30067a0e4ca7c52875fdedd2dae40277f2b14) | 05:07:49 | LibIDL: Avoid mutating typedefs during resolution | 1 | Not selected (tooling/docs) | Message/files | — |
| [04b3537b8fe6](https://github.com/LadybirdBrowser/ladybird/commit/04b3537b8fe6ca5ea8c5a7cb270c2acde70638c3) | 05:07:49 | LibWeb/Bindings: Use qualified namespace for WindowProxy in code gen | 1 | Not selected (tooling/docs) | Message/files | — |
| [f25bfd747aba](https://github.com/LadybirdBrowser/ladybird/commit/f25bfd747aba75da4bd72ec634642b83445cdd08) | 05:07:49 | LibIDL: Make parser return modules instead of interfaces | 7 | Not selected (tooling/docs) | Message/files | — |
| [43aecd3f9066](https://github.com/LadybirdBrowser/ladybird/commit/43aecd3f90661c6f040678c949dddc6e7326fd19) | 00:14:01 | LibJS: Skip property-table key marking for non-dictionary shapes | 1 | Deferred | Message/files | libjs/ |

### 2026-04-22

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [d52080968dd9](https://github.com/LadybirdBrowser/ladybird/commit/d52080968dd907db3fd40508b06310e5b917ace7) | 20:38:16 | LibWeb: Initialize WebGL viewport on macOS IOSurface surface allocation | 1 | Already covered | Detailed | webgl/service_darwin.v |
| [3c7b3a0fe2e5](https://github.com/LadybirdBrowser/ladybird/commit/3c7b3a0fe2e535869f106cf6b1f16fe87ae9135a) | 20:38:16 | LibWeb: Implement WEBGL_debug_renderer_info extension | 7 | Already covered | Detailed | webgl/extensions.v; webgl/context_operations.v |
| [eb9432fcb89d](https://github.com/LadybirdBrowser/ladybird/commit/eb9432fcb89d4763d1fab0a4f5916c96281b66a4) | 20:34:54 | LibJS: Preserve source positions in bytecode source maps | 31 | Existing partial | Detailed | libjs/executable.v; libjs/bytecode_generator.v; libjs/lexer.v; libjs/parser.v |
| [a94f9aa4c7e3](https://github.com/LadybirdBrowser/ladybird/commit/a94f9aa4c7e375e19769dc4f045908db8294ea9c) | 18:59:00 | LibWeb: Filter non-inheriting registered custom properties on inherit | 13 | Already covered | Detailed | css/properties_data.v; dom/element.v; css/computed_interpolation.v; dom/document.v |
| [11c75a2ffbb3](https://github.com/LadybirdBrowser/ladybird/commit/11c75a2ffbb33b45d55ea743c1ad4c509d4bfe51) | 18:59:00 | LibWeb: Fix @keyframes resolution for slotted elements | 12 | Already covered | Detailed | css/properties_data.v; css/computed_interpolation.v |
| [654e1efaccf0](https://github.com/LadybirdBrowser/ladybird/commit/654e1efaccf0ae687c47d4f87f85cea7cbd970a3) | 18:59:00 | LibWeb: Refresh CascadedProperties source on same-priority replacement | 1 | Already covered | Detailed | css/properties_data.v |
| [e4800b2498a2](https://github.com/LadybirdBrowser/ladybird/commit/e4800b2498a2a4e808b21761a7b9916cd27f6fbc) | 18:59:00 | LibWeb: Parse @keyframes name as logical string, not token text | 3 | Already covered | Detailed | css/parser_rules_selectors.v |
| [a941b8a2a1b6](https://github.com/LadybirdBrowser/ladybird/commit/a941b8a2a1b6ef717480cc8cbb71be58863a99df) | 18:59:00 | LibWeb: Skip font/image activation while a stylesheet is disabled | 1 | Existing partial | Detailed | css/cssom_rules.v |
| [0bfe4677ae2d](https://github.com/LadybirdBrowser/ladybird/commit/0bfe4677ae2d1ade9583dda30fb086d5c62dcd87) | 18:27:41 | LibWeb: Verify whitespace font has the glyph in font_for_space() | 5 | Already covered | Detailed | layout/text_node_chunks.v |
| [1f46651af528](https://github.com/LadybirdBrowser/ladybird/commit/1f46651af528b32ba28adb14d701aa4ffbe2930f) | 17:12:54 | LibJS: Reuse cached UTF-16 in Array.prototype.sort's string comparator | 1 | Already covered | Detailed | libjs/array_sort.v; libjs/value_operations.v; libjs/utf16_utils.v |
| [eb4038fa8300](https://github.com/LadybirdBrowser/ladybird/commit/eb4038fa83009451d2ad9a1eda4cd6bcdf613958) | 17:12:54 | AK: Fix Utf16View::operator&lt;=&gt; code-unit ordering on little-endian | 2 | Already covered | Detailed | libjs/utf16_utils.v |
| [1a806e1b8e74](https://github.com/LadybirdBrowser/ladybird/commit/1a806e1b8e746cc390a45c03788dc0b69143dc2b) | 15:22:08 | Meta: Lint internal Ladybird pages | 1 | Not selected (tooling/docs) | Message/files | — |
| [e1f731a514a6](https://github.com/LadybirdBrowser/ladybird/commit/e1f731a514a6fd2d2a18e3fb6a84e314d852048d) | 15:22:08 | Base: Format internal Ladybird pages with prettier | 7 | Not selected (tooling/docs) | Message/files | — |
| [6d063e2aa49d](https://github.com/LadybirdBrowser/ladybird/commit/6d063e2aa49d7751c86ba57b6722d0158a40df13) | 15:22:08 | Base: Add about:bookmarks to about:about | 1 | Deferred | Message/files | Native integration candidate |
| [d8825c89afc9](https://github.com/LadybirdBrowser/ladybird/commit/d8825c89afc952dab9092fd178578977e39fe282) | 14:35:07 | LibWeb: Use caption content width for inline layout in table captions | 5 | Already covered | Detailed | layout/table_formatting_context.v |
| [6f3833e8577c](https://github.com/LadybirdBrowser/ladybird/commit/6f3833e8577cc15a9cd4e344ce6e8729c18f5e8c) | 14:35:07 | test-web: Inject JS wait script into layout tests | 1 | Skipped tests | Message/files | — |
| [0e98fdccd566](https://github.com/LadybirdBrowser/ladybird/commit/0e98fdccd5663b1f3f43e8d915f86500edcdb182) | 14:30:41 | LibWeb/HTML: Fix ruby parse error check for rp/rt | 1 | Existing partial | Detailed | html/html_parser_modes.v |
| [71d1b92eb421](https://github.com/LadybirdBrowser/ladybird/commit/71d1b92eb42194851537b3c8bb7232033bc9103b) | 13:27:40 | Meta: Pass ladybird.py `-j` argument through to vcpkg | 1 | Not selected (tooling/docs) | Message/files | — |
| [eab793568699](https://github.com/LadybirdBrowser/ladybird/commit/eab7935686995a1d678606d50531dad332c117f4) | 13:24:12 | LibWeb: Explicitly pass calculation context when parsing | 9 | Deferred | Message/files | css/ |
| [76250ba14208](https://github.com/LadybirdBrowser/ladybird/commit/76250ba142083a307428ca21330dd20bac669d81) | 13:24:12 | LibWeb: Validate literal numeric values at parse time | 12 | Existing partial | Detailed | css/parser_value_logic.v |
| [ca1b433d275d](https://github.com/LadybirdBrowser/ladybird/commit/ca1b433d275d25dc4c8cd989ef15aaf526de253f) | 13:24:12 | LibWeb: Restrict CSS dimension-percentage mix parsing | 1 | Translated | Detailed | css/parser_value_logic.v; css/property_calculation_metadata.v |
| [76caf4d0419b](https://github.com/LadybirdBrowser/ladybird/commit/76caf4d0419b500812888b46ffc0284e717f1da2) | 13:24:12 | LibWeb: Deduplicate dimension literal parsing | 1 | Deferred | Message/files | css/ |
| [aa9f2ed83ff5](https://github.com/LadybirdBrowser/ladybird/commit/aa9f2ed83ff59cee02ab211ee0c23f2abe9eaf1b) | 13:24:12 | LibWeb: Rename `AcceptedTypeRange` to `NumericRange` | 6 | Deferred | Message/files | css/ |
| [18c43bed39e2](https://github.com/LadybirdBrowser/ladybird/commit/18c43bed39e23254dc31fe018fa1c072dd083d86) | 13:24:12 | LibWeb: Add missing bounds for numeric types | 1 | Existing partial | Detailed | css/property_calculation_metadata.v |
| [fc5dae8615df](https://github.com/LadybirdBrowser/ladybird/commit/fc5dae8615df86002501963745cda53e422952a7) | 13:24:12 | LibWeb: Clamp calculated values in FiltervalueListSV `::absolutized()` | 2 | Translated | Detailed | css/more_style_values.v; css/parser_value_logic.v |
| [83ed7e741922](https://github.com/LadybirdBrowser/ladybird/commit/83ed7e741922060dc46b20e7a039c9449b4ca681) | 13:24:12 | LibWeb: Add spec comments for `<filter-value-list>` parsing | 1 | Not selected (tooling/docs) | Message/files | — |
| [8a7332b7b906](https://github.com/LadybirdBrowser/ladybird/commit/8a7332b7b9061e098d8574cfedf13c6011661e48) | 13:24:12 | LibWeb: Add `OpacityValueStyleValue` | 18 | Deferred | Message/files | css/ |
| [d6dbabdf0e7c](https://github.com/LadybirdBrowser/ladybird/commit/d6dbabdf0e7c63bf944a9e63cbe20258d6ee5e61) | 13:24:12 | LibWeb: Clamp CSS numeric token values to `float` range | 3 | Already covered | Detailed | css/parser_core.v |
| [dbe0cb4b1d17](https://github.com/LadybirdBrowser/ladybird/commit/dbe0cb4b1d17456ed7a8c0f2bda10bf53d191924) | 13:24:12 | LibWeb: Use `number_value()` for Number token debug string | 1 | Translated | Detailed | css/parser_core.v |
| [cbf6e4454d59](https://github.com/LadybirdBrowser/ladybird/commit/cbf6e4454d5932b2e6d2010d81c60329da7b4a5e) | 13:24:12 | LibWeb: Remove `Token::number()` | 7 | Deferred | Message/files | css/ |
| [da5e002db18b](https://github.com/LadybirdBrowser/ladybird/commit/da5e002db18ba5dab2bb9341dfe4c5e93ae9578a) | 13:15:29 | LibWeb: Keep select button text in sync with the selected option | 5 | Already covered | Detailed | html/html_select_element.v; html/select_option_elements.v |
| [884a0140aa76](https://github.com/LadybirdBrowser/ladybird/commit/884a0140aa76f2fc0d5c94c79254b7f11cd38d3c) | 13:08:39 | LibCore: Allow zero-size AnonymousBuffer creation | 4 | Deferred | Detailed | webgl/shared_command_buffer.v |
| [1b5f85da1e46](https://github.com/LadybirdBrowser/ladybird/commit/1b5f85da1e469a3edad27986313d3f5e58d476a5) | 13:08:39 | Tests/LibCore: Add some basic AnonymousBuffer tests | 2 | Skipped tests | Message/files | — |
| [f434ddc01f70](https://github.com/LadybirdBrowser/ladybird/commit/f434ddc01f7059af3bb5296a55b75da913243a9d) | 13:05:49 | LibWeb/HTML: Implement HTMLOptionElement moving steps | 2 | Already covered | Detailed | html/select_option_elements.v |
| [6d02296eb5d4](https://github.com/LadybirdBrowser/ladybird/commit/6d02296eb5d451875dcb916ae84a2988ae91bd31) | 13:05:49 | LibWeb: Pass better information to node moving/removing steps | 34 | Existing partial | Detailed | dom/node.v; dom/element.v; html/select_option_elements.v |
| [a5e1c33743d1](https://github.com/LadybirdBrowser/ladybird/commit/a5e1c33743d1f35f3cea8a2fb418a1ca747918d2) | 12:27:45 | LibWeb: Parse srcdoc documents synchronously during activation | 3 | Already covered | Detailed | dom/shadow_mutation_misc.v; dom/inline_state.v; html/navigable.v; html/traversable_navigable.v |
| [732063aca9ac](https://github.com/LadybirdBrowser/ladybird/commit/732063aca9ac19cf7c3cdbf965f5e79e21049596) | 12:20:33 | LibGfx: Skip copying font data when loading fallback typeface | 1 | Deferred | Detailed | platform/harfbuzz.c.v; platform/system_font_matching.v |
| [131014427c56](https://github.com/LadybirdBrowser/ladybird/commit/131014427c5660b2992a5c249d2b71c22471bbba) | 12:02:15 | LibWebView: Add bookmark import/export to about:bookmarks | 6 | Deferred | Message/files | browserapp/; browserui/ |
| [22c1b7258800](https://github.com/LadybirdBrowser/ladybird/commit/22c1b72588009d2a27e366159e5ac11432b60345) | 11:34:18 | LibWeb: Prevent dragstart after a prevented mousedown or dragstart | 4 | Already covered | Detailed | page/event_handler.v |
| [ccd9bdac56c2](https://github.com/LadybirdBrowser/ladybird/commit/ccd9bdac56c2a1696c3f76bf06e077141489c12a) | 11:34:18 | Tests: Make each drag-and-drop-element.html subtest stateless | 2 | Skipped tests | Message/files | — |
| [a6b9548b9358](https://github.com/LadybirdBrowser/ladybird/commit/a6b9548b9358ac8366d113e8740a1412441ad38e) | 11:32:07 | AK: Switch AllocatingMemoryStream to a singly-linked chunk list | 2 | Deferred | Detailed | requestserver/curl_request.v; streams/queue.v |
| [f0765e80f383](https://github.com/LadybirdBrowser/ladybird/commit/f0765e80f383d080901c84dc51986c749b90454d) | 11:32:07 | RequestServer: Avoid O(N^2) copy when draining response buffer | 1 | Deferred | Detailed | requestserver/curl_request.v |
| [612c61cc165e](https://github.com/LadybirdBrowser/ladybird/commit/612c61cc165e1069a86d2da4c0f00e1e9107cb91) | 11:32:07 | AK: Add AllocatingMemoryStream::peek_some_contiguous() | 2 | Deferred | Detailed | requestserver/curl_request.v; streams/queue.v |
| [25254d5a200a](https://github.com/LadybirdBrowser/ladybird/commit/25254d5a200ab436314b1e834c2b87506debb7f2) | 11:26:01 | LibWeb/Bindings: Move parsed IDL entities into Context | 9 | Not selected (tooling/docs) | Message/files | — |
| [442a0e2e64de](https://github.com/LadybirdBrowser/ladybird/commit/442a0e2e64deb284322770cef350dc01dbc39d77) | 11:26:01 | LibIDL+LibWeb: Move IDL interface dump into LibIDL | 3 | Not selected (tooling/docs) | Message/files | — |
| [db41fde06a3b](https://github.com/LadybirdBrowser/ladybird/commit/db41fde06a3bdd3c878268aaec8029389cb03bd1) | 11:26:01 | LibWeb/Bindings: Factor write_if_changed into standalone function | 1 | Not selected (tooling/docs) | Message/files | — |
| [31a4093c8645](https://github.com/LadybirdBrowser/ladybird/commit/31a4093c8645d847004b49217e44c78dacf1d1ec) | 11:26:01 | LibWeb/Bindings: Factor out function for generating depfiles | 1 | Not selected (tooling/docs) | Message/files | — |
| [0ec82fac38b1](https://github.com/LadybirdBrowser/ladybird/commit/0ec82fac38b1577cf302e475c4b56c12c75eead6) | 11:26:01 | LibWeb/Bindings: Convert file paths over to ByteString | 1 | Not selected (tooling/docs) | Message/files | — |
| [ab6f8d67e96e](https://github.com/LadybirdBrowser/ladybird/commit/ab6f8d67e96e17d66533d4c071dc6f825d46bdfb) | 11:05:19 | Meta: Update flatpak commit for Skia | 1 | Not selected (tooling/docs) | Message/files | — |
| [882bd57b83ec](https://github.com/LadybirdBrowser/ladybird/commit/882bd57b83ec3c4c3094c68a85fa521fb63abaf9) | 10:52:56 | LibWeb: Drop unnecessary `ColorFunctionStyleValue` constructor | 4 | Deferred | Message/files | css/ |
| [8d4f8a2d7fff](https://github.com/LadybirdBrowser/ladybird/commit/8d4f8a2d7fffb0fdf27cfdfd7165a2e275db9eec) | 10:52:56 | LibWeb: Route lch()/oklch() through unified `ColorFunctionStyleValue` | 6 | Deferred | Message/files | css/ |
| [43ba21a45b55](https://github.com/LadybirdBrowser/ladybird/commit/43ba21a45b55ca75bd1bf4493e80a864e53a25ab) | 10:52:56 | LibWeb: Route lab()/oklab() through unified `ColorFunctionStyleValue` | 6 | Deferred | Message/files | css/ |
| [e358cf1f0de2](https://github.com/LadybirdBrowser/ladybird/commit/e358cf1f0de2d14046e1cbbb5bf6069fab610faf) | 10:52:56 | LibWeb: Route hwb() through unified `ColorFunctionStyleValue` | 6 | Deferred | Message/files | css/ |
| [ebe12a87669b](https://github.com/LadybirdBrowser/ladybird/commit/ebe12a87669b8859406c09b9278c85c19244e1cf) | 10:52:56 | LibWeb: Route hsl()/hsla() through unified `ColorFunctionStyleValue` | 6 | Deferred | Message/files | css/ |
| [9ea880dcf062](https://github.com/LadybirdBrowser/ladybird/commit/9ea880dcf06298f69ed1f74b65180cc0697fc69c) | 10:52:56 | LibWeb: Route rgb()/rgba() through unified `ColorFunctionStyleValue` | 11 | Deferred | Message/files | css/ |
| [53a0991ff519](https://github.com/LadybirdBrowser/ladybird/commit/53a0991ff519fd43ec9d732ffb63b69cbe7e9ad3) | 10:52:56 | LibWeb: Remove `LightDark` and `ColorMix` from the ColorType enum | 9 | Deferred | Message/files | css/ |
| [e4c29811be65](https://github.com/LadybirdBrowser/ladybird/commit/e4c29811be6547b008910933625783dd0eb92c43) | 10:52:56 | LibWeb: Generalize ColorFunctionStyleValue to cover every color space | 7 | Deferred | Message/files | css/ |
| [06ee7bc532b1](https://github.com/LadybirdBrowser/ladybird/commit/06ee7bc532b10082eb7eae4ddf0e941ae69709aa) | 08:14:47 | LibWeb: Skip unstyled descendants in animation updates | 2 | Translated | Detailed | css/style_computer.v |
| [f426f021ef2c](https://github.com/LadybirdBrowser/ladybird/commit/f426f021ef2cc2ca78ba02c7595eae7bc0b2fb71) | 00:48:42 | Meta: Don't use enum.StrEnum for GUI framework | 2 | Not selected (tooling/docs) | Message/files | — |
| [296216714ac1](https://github.com/LadybirdBrowser/ladybird/commit/296216714ac1136cf04029f517926a1800fec769) | 00:11:24 | LibWeb: Handle object-fit in VideoPaintable | 3 | Deferred | Message/files | painting/ |
| [51aae8b3b09e](https://github.com/LadybirdBrowser/ladybird/commit/51aae8b3b09e9184187c53e42ba797ad6729c122) | 00:11:24 | LibGfx: Allow creation of ImmutableBitmaps from const Bitmaps | 2 | Deferred | Detailed | painting/image_paintable.v; painting/video_paintable.v |
| [a2bd655b1a0f](https://github.com/LadybirdBrowser/ladybird/commit/a2bd655b1a0fd5a0fdcdf7cef9a7c9ca6cabe413) | 00:11:24 | LibWeb: Use CSSPixelFraction to calculate painted image sizes | 2 | Existing partial | Detailed | painting/replaced_element_common.v |
| [b20312efd43c](https://github.com/LadybirdBrowser/ladybird/commit/b20312efd43c6e4625383fd90e5ffa9cbfff40d3) | 00:11:24 | LibWeb: Factor out replaced element sizing to its own file | 4 | Already covered | Detailed | painting/replaced_element_common.v; painting/image_paintable.v; painting/video_paintable.v |
| [04cc5bced9b9](https://github.com/LadybirdBrowser/ladybird/commit/04cc5bced9b90e8cdc2e19fb1799067a29392938) | 00:11:24 | LibWeb: Update video elements' natural dimensions during playback | 17 | Already covered | Detailed | html/media_elements.v; html/html_media_element.v; html/media_tracks.v; layout/special_boxes.v; layout/video_paint_facts.v; painting/video_paintable.v |
| [938c254d6fd7](https://github.com/LadybirdBrowser/ladybird/commit/938c254d6fd75a29289502ad35c379f648ab3b95) | 00:11:24 | LibWeb: Remove VideoTrack's list reference when it is removed from it | 2 | Translated | Detailed | html/media_tracks.v; html/html_media_element.v |
| [2420e87be98e](https://github.com/LadybirdBrowser/ladybird/commit/2420e87be98ee42641fe2b2389830633b08391ad) | 00:11:24 | LibWeb: Simplify video element's first poster representation condition | 1 | Already covered | Detailed | html/media_elements.v |
| [f3d3c1f421cc](https://github.com/LadybirdBrowser/ladybird/commit/f3d3c1f421ccf2da58266af3d3d069e52310923a) | 00:11:24 | LibWeb: Don't clear video posters before the fetch and decode complete | 1 | Existing partial | Detailed | html/media_elements.v |
| [c198df4967d1](https://github.com/LadybirdBrowser/ladybird/commit/c198df4967d1ea3222d8abebaa0723f275e3a1dd) | 00:11:24 | Tests: Add a simple video element screenshot test | 2 | Skipped tests | Message/files | — |
| [08faa83340f9](https://github.com/LadybirdBrowser/ladybird/commit/08faa83340f90130ca91a6bf307125802a8989fb) | 00:11:24 | LibMedia+LibWeb: Add an initial Starting state to PlaybackManager | 13 | Existing partial | Detailed | html/html_media_element.v; media/playback.v |
| [e1e752cc28aa](https://github.com/LadybirdBrowser/ladybird/commit/e1e752cc28aaf012bd41617594b4dbbdd04fe57b) | 00:11:24 | LibMedia+LibWeb: Indicate playback states' available data with an enum | 10 | Existing partial | Detailed | html/html_media_element.v; media/playback.v |
| [bedcccbdb9ed](https://github.com/LadybirdBrowser/ladybird/commit/bedcccbdb9edd163cec6ced6e14b0b9a1f09d5a5) | 00:11:24 | LibMedia: Simplify starting/stopping buffering | 2 | Deferred | Message/files | media/ |
| [9494f4e8c5c7](https://github.com/LadybirdBrowser/ladybird/commit/9494f4e8c5c7930d3de7f51db2c3eb9d45a53ba6) | 00:11:24 | LibWeb: Relayout video elements when setting the initial size | 2 | Already covered | Detailed | html/html_media_element.v; html/media_elements.v |
| [29d966751184](https://github.com/LadybirdBrowser/ladybird/commit/29d9667511846e3f7a6b47520129b94315a3bdb9) | 00:11:24 | LibWeb: Always close remote media resource streams on a request error | 1 | Deferred | Detailed | html/html_media_element.v |

### 2026-04-21

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [973d3da0e78f](https://github.com/LadybirdBrowser/ladybird/commit/973d3da0e78f926239a2fb59d5a11b31a044ed33) | 22:41:29 | LibWeb: Correct the MediaCapture bindings include paths | 6 | Not selected (tooling/docs) | Message/files | — |
| [e5d615cb11cf](https://github.com/LadybirdBrowser/ladybird/commit/e5d615cb11cfdcdbcc6094135c3f9fcb6078250b) | 21:47:05 | LibWeb: Implement autofocus candidate processing | 19 | Already covered | Detailed | dom/document.v; dom/element.v; html/event_loop.v |
| [baefb51902b0](https://github.com/LadybirdBrowser/ladybird/commit/baefb51902b02625bacc4b1c399413e9e469b6f7) | 21:40:46 | LibWeb: Add Media Capture and Stream APIs | 35 | Existing partial | Detailed | mediacapture/media_capture.v |
| [d388502a3a67](https://github.com/LadybirdBrowser/ladybird/commit/d388502a3a670b57ad157ea749d93811aa7c364f) | 21:40:46 | LibWeb: Add placeholders for mic/camera perms | 2 | Already covered | Detailed | dom/document.v |
| [736ee40db043](https://github.com/LadybirdBrowser/ladybird/commit/736ee40db0433768fa88b185ee0c1e13ad5fba4f) | 18:01:41 | test-web: Dont leak captured fds when a helper process dies | 2 | Skipped tests | Message/files | — |
| [06a7723ee39b](https://github.com/LadybirdBrowser/ladybird/commit/06a7723ee39b484a2588f12ea0d34eebb953ba56) | 16:39:00 | LibWeb: Convert early return into assertions | 1 | Deferred | Message/files | dom/ |
| [67e3b2d44611](https://github.com/LadybirdBrowser/ladybird/commit/67e3b2d44611a56ee9b3da5ed6fa206aa894f158) | 16:39:00 | LibWeb: Recompute inherited style even if there is no layout node | 2 | Already covered | Detailed | css/style_computer.v; dom/element.v |
| [059a5a245aa4](https://github.com/LadybirdBrowser/ladybird/commit/059a5a245aa42ecfd6aec7919ff7d5d1811c56a8) | 16:39:00 | Tests/LibWeb: Add regression test for stale inherited style | 2 | Skipped tests | Message/files | — |
| [df34c626d8a7](https://github.com/LadybirdBrowser/ladybird/commit/df34c626d8a75472d83612879272a6e83e1d19d1) | 16:09:29 | AK: Avoid UAF for consecutive `SinglyLinkedList` removals | 2 | Existing partial | Detailed | streams/queue.v; streams/readable_byte.v; libjs/vm.v |
| [75ae9abe7a01](https://github.com/LadybirdBrowser/ladybird/commit/75ae9abe7a0197eb2d79a7e46c72cdadbbe4ba53) | 14:40:43 | LibGfx: Re-enable tech(variations) font support | 2 | Translated | Detailed | css/font_face_values.v; css/parser_value_logic.v; platform/variable_font.v; platform/harfbuzz.c.v |
| [7685a5e14afd](https://github.com/LadybirdBrowser/ladybird/commit/7685a5e14afdde450f5e49586646e583ce9cb4ec) | 14:36:38 | LibRegex: Inline \w and \d ranges in legacy positive char classes | 2 | Already covered | Detailed | libjs/regex_compile_class.v; libjs/regex_compile_simple.v; libjs/regex_character_class.v |
| [8c4870f207b6](https://github.com/LadybirdBrowser/ladybird/commit/8c4870f207b6576fccf82eaed40dd955eb6b129e) | 13:45:41 | RequestServer: Disable curl socket notifiers when no longer needed | 1 | Already covered | Detailed | requestserver/curl_connection.v; requestserver/curl_bridge.h |
| [6171cb7bbf8d](https://github.com/LadybirdBrowser/ladybird/commit/6171cb7bbf8d9c5c23c4bb87e54896d5cd3141aa) | 13:02:54 | LibWeb: Override HTMLFormElement::is_supported_property_name() | 2 | Already covered | Detailed | html/html_form_element.v |
| [e63af74dda21](https://github.com/LadybirdBrowser/ladybird/commit/e63af74dda214b5148c1be60df488e0d2f74bad6) | 13:02:54 | LibWeb: Use tree order in HTMLFormElement::supported_property_names() | 1 | Translated | Detailed | html/html_form_element.v; dom/collections_ranges.v; dom/node.v |
| [bf414f5d8f80](https://github.com/LadybirdBrowser/ladybird/commit/bf414f5d8f80370133605f7bccdaf77e5732511c) | 13:02:54 | LibWeb: Simplify result in HTMLFormElement::supported_property_names() | 1 | Already covered | Detailed | html/html_form_element.v |
| [51758f3022bb](https://github.com/LadybirdBrowser/ladybird/commit/51758f3022bb07052fe953db813331e794f5d629) | 11:59:55 | LibJS: Make bytecode register allocator O(1) | 47 | Already covered | Detailed | libjs/bytecode_generator.v |
| [06796f5f7fa0](https://github.com/LadybirdBrowser/ladybird/commit/06796f5f7fa00424e8fd1d97eb914d0e21214667) | 10:59:11 | LibURL+LibWeb+LibWebView: Convert about:version to a proper WebUI | 15 | Deferred | Message/files | url/; browserapp/; browserui/; page/; browserapp/ |
| [5c835157c649](https://github.com/LadybirdBrowser/ladybird/commit/5c835157c64970303f3116b45ae1b1a309fbffa8) | 10:56:32 | Documentation+Meta: Remove references to nonexistent Toolchain directory | 6 | Not selected (tooling/docs) | Message/files | — |
| [fd44da682969](https://github.com/LadybirdBrowser/ladybird/commit/fd44da68296960ce859af5230e5f3c133fbd9adc) | 05:36:13 | LibWeb/Bindings: Emit one bindings header and cpp per IDL | 637 | Not selected (tooling/docs) | Message/files | — |

### 2026-04-20

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [f7c932f50ed7](https://github.com/LadybirdBrowser/ladybird/commit/f7c932f50ed76ac2dc8758733fcba34bb978980c) | 22:41:42 | Meta: Add option to select GUI Framework to ladybird.py | 4 | Not selected (tooling/docs) | Message/files | — |
| [c16d5ebe0ed4](https://github.com/LadybirdBrowser/ladybird/commit/c16d5ebe0ed42817fca2db1b038034c07006a9c2) | 22:41:42 | CMake: Set VCPKG_MANIFEST_FEATURES as a cache variable | 1 | Not selected (tooling/docs) | Message/files | — |
| [8cee6ba5a032](https://github.com/LadybirdBrowser/ladybird/commit/8cee6ba5a032dd1cd89395c738ae90c25c7f4379) | 22:41:29 | Meta: Remove a Qt option related from RequestServer's CMakeLists | 1 | Not selected (tooling/docs) | Message/files | — |
| [61c6b9230ae2](https://github.com/LadybirdBrowser/ladybird/commit/61c6b9230ae2a85aeff455b2cdd33c0003fcf3bb) | 22:41:29 | Meta: Add the check-style target unconditionally | 1 | Not selected (tooling/docs) | Message/files | — |
| [e39a8719fdeb](https://github.com/LadybirdBrowser/ladybird/commit/e39a8719fdebebe20c11e7f242f104759886cf30) | 22:41:29 | Meta: Move most dependency checks to check_for_dependencies.cmake | 20 | Not selected (tooling/docs) | Message/files | — |
| [8721dbe0946e](https://github.com/LadybirdBrowser/ladybird/commit/8721dbe0946e098128ef8f954861084ae9b79f29) | 22:41:29 | Meta: Remove unused git-patch.cmake | 1 | Not selected (tooling/docs) | Message/files | — |
| [942786d26305](https://github.com/LadybirdBrowser/ladybird/commit/942786d26305519990f0e1b5014aa37241605918) | 22:41:29 | Meta+LibWeb: Pull a vcpkg Angle port change to remove an include hack | 2 | Not selected (tooling/docs) | Message/files | — |
| [2536690aa6eb](https://github.com/LadybirdBrowser/ladybird/commit/2536690aa6ebdf410dbd73f88423ac51a4f0b52a) | 22:41:29 | Meta: Remove a global link to Threads::Threads | 1 | Not selected (tooling/docs) | Message/files | — |
| [26a62dd8d293](https://github.com/LadybirdBrowser/ladybird/commit/26a62dd8d293f61886cada9f57d34b0be05f9daa) | 22:41:29 | Meta: Remove ladybird_option | 3 | Not selected (tooling/docs) | Message/files | — |
| [3ac8098888be](https://github.com/LadybirdBrowser/ladybird/commit/3ac8098888be0f72ef917001d2d5cf4b251befa1) | 22:41:29 | Meta: Add NetBSD CMake presets file | 1 | Not selected (tooling/docs) | Message/files | — |
| [61c9e819bb78](https://github.com/LadybirdBrowser/ladybird/commit/61c9e819bb788a022f78013c1499e58b5d4917e1) | 22:41:29 | Meta: Replace the Android BuildLagomTools.sh script with Python code | 5 | Not selected (tooling/docs) | Message/files | — |
| [1ea9c00f7c8a](https://github.com/LadybirdBrowser/ladybird/commit/1ea9c00f7c8abb371aa1c96f951fc707a44d3c51) | 21:45:58 | Utilities: Mark unused variable with maybe_unused | 1 | Not selected (tooling/docs) | Message/files | — |
| [d7a8dd668dd4](https://github.com/LadybirdBrowser/ladybird/commit/d7a8dd668dd4858a5d63bb99ef656285f45a2ca6) | 21:45:58 | LibGfx: Remove unused globals | 1 | Not selected (tooling/docs) | Message/files | — |
| [3ca76a42ecd1](https://github.com/LadybirdBrowser/ladybird/commit/3ca76a42ecd1ea3088ec1646daed5c6e6a3d20ea) | 18:26:40 | test-web: Break live display and terminal code out of main.cpp | 6 | Skipped tests | Message/files | — |
| [e8ca424b1390](https://github.com/LadybirdBrowser/ladybird/commit/e8ca424b1390271693e8afa4c356ae37e58eef74) | 18:26:40 | test-web: Compensate live display for short terminals | 1 | Skipped tests | Message/files | — |
| [7279917b5b5f](https://github.com/LadybirdBrowser/ladybird/commit/7279917b5b5fe34f7333c3f025fa560a78b0d063) | 18:26:40 | test-web: Remove deferred warnings | 3 | Skipped tests | Message/files | — |
| [b1d708dd16a1](https://github.com/LadybirdBrowser/ladybird/commit/b1d708dd16a1e648992b34ed8091b242be0d3299) | 17:17:06 | Meta: Move BuildVcpkg script to the Meta directory | 5 | Not selected (tooling/docs) | Message/files | — |
| [66cc1ef20b84](https://github.com/LadybirdBrowser/ladybird/commit/66cc1ef20b84eb955bf44618c64f9a0693ae166a) | 17:17:06 | Meta: Use find_compiler.sh in fuzzer builder script | 3 | Not selected (tooling/docs) | Message/files | — |
| [5d461d3fb0b9](https://github.com/LadybirdBrowser/ladybird/commit/5d461d3fb0b9f9cfb60403e954b8806b991e7312) | 16:22:16 | CI: Point lld at the explicitly installed version | 1 | Not selected (tooling/docs) | Message/files | — |
| [7a5b1d9de17c](https://github.com/LadybirdBrowser/ladybird/commit/7a5b1d9de17ccf81deec57b8ca8a5d611aa43b5f) | 11:20:41 | LibWeb: Delay generic :has() sibling scans until sibling roots | 7 | Already covered | Detailed | css/selectors.v; css/style_scope_cache.v |
| [85ff13870f54](https://github.com/LadybirdBrowser/ladybird/commit/85ff13870f544dc3f6d8ff23742b0060fe5e6010) | 11:20:41 | LibWeb: Stop :has() invalidation walk when out of :has() scope | 30 | Already covered | Detailed | css/selectors.v; css/style_scope_cache.v; dom/node.v |
| [029b4998e538](https://github.com/LadybirdBrowser/ladybird/commit/029b4998e538572eeb89ad4c407f3ef7b9172e06) | 11:20:41 | LibWeb: Skip useless sibling scans in generic :has() walks | 6 | Already covered | Detailed | css/style_scope_cache.v; dom/node.v |
| [e1d62eaf8551](https://github.com/LadybirdBrowser/ladybird/commit/e1d62eaf855153513b820d3a7663ac953cff7137) | 11:20:41 | LibWeb: Bucket :has() invalidation metadata by feature | 9 | Deferred | Message/files | css/; dom/ |
| [55ebd8a58982](https://github.com/LadybirdBrowser/ladybird/commit/55ebd8a58982e603dbe2cde45f1e505bd0776266) | 11:20:41 | LibWeb: Ignore invalidation rule order when merging plans | 3 | Already covered | Detailed | css/invalidation_plan_union.v |
| [04fd26a02bb3](https://github.com/LadybirdBrowser/ladybird/commit/04fd26a02bb3bb810a13a3e32c94c21cd0f0d145) | 11:20:41 | LibWeb: Fast-path simple descendant compound :has() | 1 | Already covered | Detailed | css/selectors.v; css/static_has_descendants.v |
| [b20bbbc6b3e3](https://github.com/LadybirdBrowser/ladybird/commit/b20bbbc6b3e37bff7710410fc7f8561a09c6382e) | 11:20:41 | LibWeb: Fast-path simple child-tag :has() matching | 1 | Deferred | Detailed | css/selectors.v; css/static_has_descendants.v |
| [97e2b0500428](https://github.com/LadybirdBrowser/ladybird/commit/97e2b05004285ccbaeff0a6cf08e49dc2c0a7fd4) | 11:20:41 | LibWeb: Merge equivalent style invalidation plans | 6 | Already covered | Detailed | css/invalidation_plan_union.v; dom/shadow_mutation_misc.v |
| [a72fae8d3690](https://github.com/LadybirdBrowser/ladybird/commit/a72fae8d369084473b8f13ca3b8fd3b1d703a4fc) | 11:20:41 | LibWeb: Add test-only counters for :has() invalidation work | 20 | Skipped tests | Message/files | — |
| [e5d4c5cce8f6](https://github.com/LadybirdBrowser/ladybird/commit/e5d4c5cce8f64b2b39de9583d43f2a4257fa4e49) | 09:23:34 | LibJS: Check TDZ state in asm environment calls | 2 | Already covered | Detailed | libjs/native_dynamic_dispatch.v; libjs/binding_hints.v; libjs/declarative_environment.v; libjs/native_binding_read.v |
| [d8aee7f1e6d5](https://github.com/LadybirdBrowser/ladybird/commit/d8aee7f1e6d59b958833425067086defa00b7f4c) | 07:43:08 | LibJS: Refresh TypedArray cached data pointers on shared memory grow | 5 | Already covered | Detailed | libjs/typed_array.v; webassembly/memory.v |

### 2026-04-19

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [ea22c19ab32d](https://github.com/LadybirdBrowser/ladybird/commit/ea22c19ab32dd878175974c7790cb28a60204816) | 20:53:59 | Base: Improve about:version and about:processes | 2 | Deferred | Message/files | Native integration candidate |
| [d629cc379a8e](https://github.com/LadybirdBrowser/ladybird/commit/d629cc379a8eb55234e5d45424f82acb32ebf512) | 19:32:55 | LibWeb: Cache parsed selectors in Element.matches() and .closest() | 4 | Translated | Detailed | dom/document.v; dom/element.v; css/dom_query.v |
| [726ddf0b924e](https://github.com/LadybirdBrowser/ladybird/commit/726ddf0b924e5a4cd011b78d3690cc01a292e2ce) | 14:06:25 | LibGfx: Move yuv crate binding declarations to a separate module file | 2 | Deferred | Message/files | platform/; imageraster/; color/ |
| [706011bd9bea](https://github.com/LadybirdBrowser/ladybird/commit/706011bd9beaa4b39e9115d71161366257847a70) | 13:57:47 | LibWeb: Respect image response MIME type over .svg URL suffix | 3 | Already covered | Detailed | html/shared_resource_request.v |
| [1af8cc471df3](https://github.com/LadybirdBrowser/ladybird/commit/1af8cc471df388b9713969d3e5fd8e252ae88a20) | 11:35:36 | LibWeb: Validate JWK key pair consistency for OKP importKey | 4 | Already covered | Detailed | webcrypto/ed25519.v; webcrypto/ed448.v; webcrypto/exchange_curves.v; webcrypto/native_edwards.c.v |
| [32af84b698fe](https://github.com/LadybirdBrowser/ladybird/commit/32af84b698fe729a714ed0976d82fd8b03de691d) | 11:35:36 | LibWeb: Validate JWK key length for OKP importKey | 7 | Already covered | Detailed | webcrypto/ed25519.v; webcrypto/ed448.v; webcrypto/exchange_curves.v; webcrypto/native_edwards.c.v |
| [00e9396cfe1d](https://github.com/LadybirdBrowser/ladybird/commit/00e9396cfe1dadb24ba6464a45ba7e311e2f6d2b) | 11:35:36 | LibWeb: Fix Ed448 raw key length check in importKey | 4 | Already covered | Detailed | webcrypto/ed448.v |
| [1c5907d87fbc](https://github.com/LadybirdBrowser/ladybird/commit/1c5907d87fbc9e53eb6ec23a2ee3d78479da0e73) | 11:11:48 | LibWeb: Correct initiator origin logic for new top level traversables | 3 | Existing partial | Detailed | html/traversable_navigable.v |
| [10ce84793154](https://github.com/LadybirdBrowser/ladybird/commit/10ce847931549b91d9a7fc8085a43b9403bf0b8d) | 08:39:26 | LibJS+LibUnicode: Use LibUnicode as appropriate for lexing JavaScript | 6 | Already covered | Detailed | libjs/lexer.v; libjs/unicode_properties.v |
| [11719369e834](https://github.com/LadybirdBrowser/ladybird/commit/11719369e834ecf83840be77456fac6fd5a077d3) | 08:39:26 | LibRegex+LibUnicode: Migrate Unicode Rust FFI methods to LibUnicode | 13 | Deferred | Message/files | libregex/; vunicode/ |
| [46912fce8d0a](https://github.com/LadybirdBrowser/ladybird/commit/46912fce8d0ab00f54f073b87a6b65989d97c521) | 08:39:26 | LibUnicode: Hide the Unicode allocator override behind a feature | 4 | Deferred | Message/files | vunicode/ |
| [94b29821a147](https://github.com/LadybirdBrowser/ladybird/commit/94b29821a1477744dab9b4d75c85283f245e3058) | 08:38:32 | LibWeb/HTML: Remove duplicate area tag in XMLSerializer | 1 | Already covered | Detailed | html/xml_serializer.v |

### 2026-04-18

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [14dc9e8ca2ce](https://github.com/LadybirdBrowser/ladybird/commit/14dc9e8ca2cefe79243933a1d9a4483cdbfe06af) | 23:31:37 | LibHTTP: Short-circuit CacheIndex eviction when under its size limit | 2 | Deferred | Detailed | http/cache.v; requestserver/response_cache.v; compact/content_cache.v |
| [d8b28a68cc69](https://github.com/LadybirdBrowser/ladybird/commit/d8b28a68cc699b0d77602307154df3680bbf244d) | 23:31:37 | LibHTTP: Replace loaded cache entries in CacheIndex | 3 | Deferred | Detailed | http/cache.v; requestserver/response_cache.v; compact/content_cache.v |
| [e1d35d7da920](https://github.com/LadybirdBrowser/ladybird/commit/e1d35d7da92092f9fad20c18195b17d418666c2f) | 21:46:20 | LibWeb+LibGfx: Decompress WOFF2 fonts off the main thread | 8 | Deferred | Message/files | css/; platform/; imageraster/; color/ |
| [e955f5d5e20e](https://github.com/LadybirdBrowser/ladybird/commit/e955f5d5e20e276063ba3e7095a5f6af8b5c5544) | 12:22:49 | LibGfx: Reformat rust module | 1 | Not selected (tooling/docs) | Message/files | — |
| [f26cb2475171](https://github.com/LadybirdBrowser/ladybird/commit/f26cb2475171487266e6205f16efcb77bc965b6f) | 12:05:47 | Rust: Add a config file for rustfmt | 25 | Not selected (tooling/docs) | Message/files | — |
| [5d965d6d3762](https://github.com/LadybirdBrowser/ladybird/commit/5d965d6d3762570444bf2aaac21b8632a9277af7) | 06:56:25 | LibWeb/CSS: Simplify parse_as_pseudo_element_selector() | 2 | Deferred | Detailed | css/selectors.v |
| [102ce69c8ddd](https://github.com/LadybirdBrowser/ladybird/commit/102ce69c8ddddf3f95364af555c05556130c8718) | 06:25:00 | LibGfx/LibMedia: Override transfer characteristics to sRGB in LibGfx | 2 | Deferred | Message/files | platform/; imageraster/; color/; media/ |
| [e42d9efcb6c9](https://github.com/LadybirdBrowser/ladybird/commit/e42d9efcb6c9b2e16d7ec51d46c8521bb347696f) | 06:25:00 | LibMedia: Remove reserved values from CICP enums | 3 | Deferred | Message/files | platform/; imageraster/; color/; media/ |
| [3cfe1f7542ef](https://github.com/LadybirdBrowser/ladybird/commit/3cfe1f7542ef89fad4bc01010a6ca81a779dcd2d) | 06:25:00 | LibGfx: Implement YUV-&gt;RGBA color conversion for CPU painting | 11 | Deferred | Message/files | platform/; imageraster/; color/ |
| [f434b56ffa53](https://github.com/LadybirdBrowser/ladybird/commit/f434b56ffa537f48bcdfb540d1bca15d08b0793c) | 06:25:00 | LibGfx: Upload YUV data to Skia eagerly when creating ImmutableBitmaps | 2 | Deferred | Message/files | platform/; imageraster/; color/ |
| [8504706ade4e](https://github.com/LadybirdBrowser/ladybird/commit/8504706ade4e4a69b32482fc94327c1be49b78ab) | 06:25:00 | LibGfx: Store and use a ColorSpace instance for YUV bitmaps | 1 | Deferred | Message/files | platform/; imageraster/; color/ |
| [8cacc92ecea7](https://github.com/LadybirdBrowser/ladybird/commit/8cacc92ecea7e2f5a63a2d2f475d16996c14d988) | 06:25:00 | LibGfx: Allow creation of ColorSpace from YUV CICP | 2 | Deferred | Message/files | platform/; imageraster/; color/ |
| [a798462d73d2](https://github.com/LadybirdBrowser/ladybird/commit/a798462d73d2375493f1f215bd744c23c3ab8db3) | 06:25:00 | LibGfx: Implement more primaries and transfer functions into ColorSpace | 1 | Deferred | Message/files | platform/; imageraster/; color/ |
| [38784eabbf0e](https://github.com/LadybirdBrowser/ladybird/commit/38784eabbf0ee1937525c5ac9f7453013e39d819) | 06:25:00 | LibGfx: Fix some clang-tidy warnings in ColorSpace | 2 | Not selected (tooling/docs) | Message/files | — |
| [936b9d0f81b4](https://github.com/LadybirdBrowser/ladybird/commit/936b9d0f81b4c32dff41ef457f85a14d78309861) | 06:25:00 | LibGfx: Implement some more YUV color spaces that Skia supports | 1 | Deferred | Message/files | platform/; imageraster/; color/ |
| [c47971e5635b](https://github.com/LadybirdBrowser/ladybird/commit/c47971e5635ba0a503ebee00b4e8df994d9f8fd6) | 06:25:00 | LibGfx: Stop storing SkYUVAPixmaps in YUVData | 4 | Deferred | Message/files | platform/; imageraster/; color/; media/ |
| [f704294ae868](https://github.com/LadybirdBrowser/ladybird/commit/f704294ae868165ac08c0025583e58d36f74ec3a) | 06:25:00 | LibGfx: Treat HLG transfer characteristics as sRGB | 1 | Deferred | Message/files | platform/; imageraster/; color/ |
| [47237a119de3](https://github.com/LadybirdBrowser/ladybird/commit/47237a119de31a4e1ff96d4650721c5a81dbd061) | 06:25:00 | LibGfx: Set painting surfaces' color spaces to sRGB | 1 | Deferred | Message/files | platform/; imageraster/; color/ |
| [7c5d264977cb](https://github.com/LadybirdBrowser/ladybird/commit/7c5d264977cb62e32a06044c39c6de7ae60a0e7f) | 06:25:00 | LibGfx: Fix some clang-tidy warnings in ImmutableBitmap.cpp | 2 | Not selected (tooling/docs) | Message/files | — |

### 2026-04-17

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [f8288a14cc8c](https://github.com/LadybirdBrowser/ladybird/commit/f8288a14cc8cc6676ce5d904cd4e73afdfc44cd5) | 19:48:30 | LibWeb/BindingsGenerator: Simplify weird dictionary member assignment | 1 | Not selected (tooling/docs) | Message/files | — |
| [e9f8b6b035c3](https://github.com/LadybirdBrowser/ladybird/commit/e9f8b6b035c3f7ad54e5f4c10a128bc1744f3203) | 19:48:30 | LibWeb/Bindings: Add all integral types to idl_type_name_to_cpp_type | 1 | Not selected (tooling/docs) | Message/files | — |
| [6321f092963d](https://github.com/LadybirdBrowser/ladybird/commit/6321f092963d1a58390b3d7fec9da743a4b66681) | 19:48:30 | LibWeb/Bindings: Remove some stray return statements | 1 | Not selected (tooling/docs) | Message/files | — |
| [3cd283523267](https://github.com/LadybirdBrowser/ladybird/commit/3cd283523267a0a58502a4d7968acb81475327c0) | 19:48:30 | LibWeb/Bindings: Use more any_of in generate_union_to_cpp | 1 | Not selected (tooling/docs) | Message/files | — |
| [d5727168f27b](https://github.com/LadybirdBrowser/ladybird/commit/d5727168f27b54afced884393c525345ece03e7b) | 19:48:30 | LibWeb/Bindings: Remove dead else in branch in generate_to_string | 1 | Not selected (tooling/docs) | Message/files | — |
| [f172bf6818b1](https://github.com/LadybirdBrowser/ladybird/commit/f172bf6818b12b7eb0a0937a058d30d7ca12aeaf) | 19:48:30 | LibWeb/Bindings: Simplify LegacyNullToEmptyString handling | 1 | Not selected (tooling/docs) | Message/files | — |
| [f4372de6e81a](https://github.com/LadybirdBrowser/ladybird/commit/f4372de6e81a87925066d4d1cb01759e0ada5c2c) | 17:01:35 | LibWeb/DOM: Collapse ranges before DOM mutations | 1 | Already covered | Detailed | dom/collections_ranges.v |
| [8233200bc39f](https://github.com/LadybirdBrowser/ladybird/commit/8233200bc39fca88f67852d0b1cd201622bae9ee) | 16:52:12 | LibWeb: Chain wheel scrolling past iframe limits | 5 | Existing partial | Detailed | compact/internals_wheel.v; scroll/wheel_input.v; page/event_entry_points.v; page/event_handler.v |
| [dfeb1e6b98f5](https://github.com/LadybirdBrowser/ladybird/commit/dfeb1e6b98f56ed414acab69c437b9f1b8750eff) | 16:50:59 | UI/Qt: Adjust color of autocomplete title and header rows | 1 | Deferred | Message/files | browserapp/; browserui/ |
| [6c99bf74eaad](https://github.com/LadybirdBrowser/ladybird/commit/6c99bf74eaaddfcf69b26df792eee6113e1c167e) | 15:17:56 | Documentation: Add GTK UI build prerequisites and style guide | 2 | Not selected (tooling/docs) | Message/files | — |
| [0a00a5d61a8b](https://github.com/LadybirdBrowser/ladybird/commit/0a00a5d61a8b341eaafb5633756b220caefb88c2) | 15:17:56 | UI/Gtk: Add browser window, tabs, menus, and dialogs | 20 | Deferred | Message/files | browserapp/; browserui/ |
| [2573aff09038](https://github.com/LadybirdBrowser/ladybird/commit/2573aff0903849569575a249f95ab6fe879076f0) | 15:17:56 | UI/Gtk: Add input events and WebContentView | 8 | Deferred | Message/files | browserapp/; browserui/ |
| [e8be4a88d990](https://github.com/LadybirdBrowser/ladybird/commit/e8be4a88d9901577529bd3dca52c6bc8153c86cd) | 15:17:56 | UI/Gtk: Add GLib event loop integration and application entry point | 7 | Deferred | Message/files | browserapp/; browserui/ |
| [1bf03c21d1d7](https://github.com/LadybirdBrowser/ladybird/commit/1bf03c21d1d79ecbc5cd6efa224da90faf512491) | 15:17:56 | CMake: Add GTK4 as a GUI framework option | 4 | Not selected (tooling/docs) | Message/files | — |
| [3b4449a7d573](https://github.com/LadybirdBrowser/ladybird/commit/3b4449a7d573f3307561ccf575db215c274616fb) | 15:17:56 | Meta: Enable wayland in gtk overlay port | 2 | Not selected (tooling/docs) | Message/files | — |
| [1a61ca4b2083](https://github.com/LadybirdBrowser/ladybird/commit/1a61ca4b2083bb4f478391110e67eb9d7c5ac36b) | 15:17:56 | Meta: Add gtk overlay port | 3 | Not selected (tooling/docs) | Message/files | — |
| [f9218e9e63bf](https://github.com/LadybirdBrowser/ladybird/commit/f9218e9e63bf537e4d646e311d05d782ad4ec21c) | 15:17:56 | Meta: Add wayland and wayland-protocols overlay ports | 6 | Not selected (tooling/docs) | Message/files | — |
| [04a1c4310e29](https://github.com/LadybirdBrowser/ladybird/commit/04a1c4310e29b08197ffe0839cde3c1e163addfc) | 15:17:56 | Meta: Exclude GTK feature-gated vcpkg deps from flatpak check | 1 | Not selected (tooling/docs) | Message/files | — |
| [43b68f6f7635](https://github.com/LadybirdBrowser/ladybird/commit/43b68f6f763544680a96fb66a5136a01fe741b8b) | 15:17:56 | Meta: Fix check-flatpak.py when GIT_DIR is set | 1 | Not selected (tooling/docs) | Message/files | — |
| [33725b494b5a](https://github.com/LadybirdBrowser/ladybird/commit/33725b494b5ad84775d13170d3e5b67086a1d836) | 14:50:07 | LibWeb/Bindings: Factor generate_union_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [20b1fe22d1f7](https://github.com/LadybirdBrowser/ladybird/commit/20b1fe22d1f78824426b12e39c3baba944fd0bb4) | 14:50:07 | LibWeb/Bindings: Factor generate_sequence_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [1532ac155124](https://github.com/LadybirdBrowser/ladybird/commit/1532ac15512480fd07daf5664a426f6ec655a3c3) | 14:50:07 | LibWeb/Bindings: Factor generate_callback_function_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [6e5db85facbc](https://github.com/LadybirdBrowser/ladybird/commit/6e5db85facbc3c760e432d91094cb243087dcfc6) | 14:50:07 | LibWeb/Bindings: Factor generate_enum_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [de472d345408](https://github.com/LadybirdBrowser/ladybird/commit/de472d345408f6137bd8887d7619673415a2a43a) | 14:50:07 | LibWeb/Bindings: Factor generate_record_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [6e21df0138fb](https://github.com/LadybirdBrowser/ladybird/commit/6e21df0138fb1e828da7a1e760b1f8033bcc34b4) | 14:50:07 | LibWeb/Bindings: Factor out generate_any_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [3b2df8eefb9f](https://github.com/LadybirdBrowser/ladybird/commit/3b2df8eefb9fffd7daed74da9c997d9ce2b37a8b) | 14:50:07 | LibWeb/Bindings: Factor generate_array_buffer_view_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [d0e07d05f7f4](https://github.com/LadybirdBrowser/ladybird/commit/d0e07d05f7f49bcfe2b713e3d0d6620a5046590a) | 14:50:07 | LibWeb/Bindings: Factor generate_callback_interface_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [2f184f00ec56](https://github.com/LadybirdBrowser/ladybird/commit/2f184f00ec567df4d0e78464dea5d06f5c034c74) | 14:50:07 | LibWeb/Bindings: Factor generate_buffer_source_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [241c5e182f0e](https://github.com/LadybirdBrowser/ladybird/commit/241c5e182f0e965bdde5fced941bec3f74f3260f) | 14:50:07 | LibWeb/Bindings: Name is_javascript_builtin in terms of BufferSource | 1 | Not selected (tooling/docs) | Message/files | — |
| [3a6d4ec77ae5](https://github.com/LadybirdBrowser/ladybird/commit/3a6d4ec77ae5dac0267fd8d4f0dbdaaa28c53b08) | 14:50:07 | LibWeb/Bindings: Factor generate_floating_point_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [ca524a0a0c48](https://github.com/LadybirdBrowser/ladybird/commit/ca524a0a0c4871d0f1fe89fee8d6b31bb484fcd1) | 14:50:07 | LibWeb/Bindings: Factor generate_platform_object_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [536052c3c8bf](https://github.com/LadybirdBrowser/ladybird/commit/536052c3c8bfb59bcde22b0dddbbad14f399cb1a) | 14:50:07 | LibWeb/Bindings: Factor generate_promise_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [69fb476e76db](https://github.com/LadybirdBrowser/ladybird/commit/69fb476e76dbd342ace25b751711906842d15dfa) | 14:50:07 | LibWeb/Bindings: Factor generate_object_to_cpp into function | 1 | Not selected (tooling/docs) | Message/files | — |
| [431e8a7b8147](https://github.com/LadybirdBrowser/ladybird/commit/431e8a7b81479b9ea6673ec180738336d0b56553) | 14:50:07 | LibWeb/Bindings: Remove uneeded File/MediaSource special cases | 1 | Not selected (tooling/docs) | Message/files | — |
| [bc01fc328060](https://github.com/LadybirdBrowser/ladybird/commit/bc01fc32806057426afcd34fc4751ed7ded87001) | 14:23:15 | LibWeb: Use pre-cached specificity when sorting matching CSS rules | 1 | Already covered | Detailed | css/style_scope_cache.v |
| [0317007ee10b](https://github.com/LadybirdBrowser/ladybird/commit/0317007ee10bed8649af872a618a20be960bb9c9) | 14:22:56 | AK: Make short ASCII string literals compile-time constants | 8 | Deferred | Message/files | native utility integration |
| [7c1d35979093](https://github.com/LadybirdBrowser/ladybird/commit/7c1d359790933a33096dee9b3cce776fa85e3097) | 13:13:18 | LibWeb: Clean-up more input state after running each test | 4 | Skipped tests | Message/files | — |
| [71d92c729883](https://github.com/LadybirdBrowser/ladybird/commit/71d92c72988375e7b6bd73b561379900093c3586) | 06:06:24 | UI/AppKit: Restore focus when activating a tab | 6 | Deferred | Message/files | browserapp/; browserui/ |
| [1572429541d8](https://github.com/LadybirdBrowser/ladybird/commit/1572429541d80a1c51fcd4d34c5681a6a9518706) | 06:06:24 | UI/Qt: Restore focus when activating a tab | 1 | Deferred | Message/files | browserapp/; browserui/ |
| [294a0efe2a18](https://github.com/LadybirdBrowser/ladybird/commit/294a0efe2a18714b08e51f01a12c8836935b6428) | 06:03:26 | LibWeb: Mark ellipsized fragments as hidden rather than removing them | 4 | Already covered | Detailed | layout/inline_formatting_context.v; layout/line_box.v; layout/line_box_equality.v |
| [8caca053a3b9](https://github.com/LadybirdBrowser/ladybird/commit/8caca053a3b9252ad29c8ca96364641b7ed18ca9) | 06:02:30 | LibWeb: Avoid IntersectionObserver registration lookups | 7 | Already covered | Detailed | intersectionobserver/intersection_observer.v |

### 2026-04-16

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [9694134f3201](https://github.com/LadybirdBrowser/ladybird/commit/9694134f3201a09c9d7021f4520396c2bd148dd2) | 23:31:32 | LibWeb: Stop emitting custom element reactions in attribute getters | 1 | Existing partial | Detailed | dom/element.v; browserjs/attribute_value_query.v; compact/attribute_value_query.v; compact/mutation_boundary.v |
| [caac0eea043e](https://github.com/LadybirdBrowser/ladybird/commit/caac0eea043e3e1844b55900816cedeeb53af59d) | 22:39:04 | LibGfx: Map imported Linux dmabuf backing stores read-only | 1 | Deferred | Message/files | platform/; imageraster/; color/ |
| [f168423c18b8](https://github.com/LadybirdBrowser/ladybird/commit/f168423c18b896136a1fe81f9ae9c16b52a66386) | 21:42:22 | CI: Allow dependabot to update the Rust toolchain | 1 | Not selected (tooling/docs) | Message/files | — |
| [e1a12bcbcb01](https://github.com/LadybirdBrowser/ladybird/commit/e1a12bcbcb014068804813784b305211a32ac214) | 21:42:22 | Meta: Pin Rust toolchain version | 1 | Not selected (tooling/docs) | Message/files | — |
| [530f6fb05cbd](https://github.com/LadybirdBrowser/ladybird/commit/530f6fb05cbd9487cd53d1d57289dac6d8ba8d2f) | 20:44:41 | LibJS: Fold nested Rust match conditionals | 2 | Not selected (tooling/docs) | Message/files | — |
| [f5b78e700cd3](https://github.com/LadybirdBrowser/ladybird/commit/f5b78e700cd31075283373b420b95552bcb619f3) | 20:44:41 | LibRegex: Collapse named backreference guard | 1 | Not selected (tooling/docs) | Message/files | — |
| [0755c7d1806c](https://github.com/LadybirdBrowser/ladybird/commit/0755c7d1806c7ee36d3dd4a80e42add7a91dfed0) | 20:44:41 | LibUnicode: Remove redundant month casts | 1 | Not selected (tooling/docs) | Message/files | — |
| [3844edaaedca](https://github.com/LadybirdBrowser/ladybird/commit/3844edaaedcaa0260e7c07d9c0f0a00580df8e79) | 20:08:27 | AK: Avoid overflow in Duration::to_time_units() with fraction near 1 | 2 | Deferred | Detailed | platform/timer.v; html/time_ranges.v; animations/time_value.v |
| [affbe61da083](https://github.com/LadybirdBrowser/ladybird/commit/affbe61da08342a53259da80da5ba1552a90b45a) | 20:08:27 | AK: Simplify Duration::from_time_units and handle remainder overflow | 2 | Deferred | Detailed | platform/timer.v; html/time_ranges.v; animations/time_value.v |
| [586da4e6106b](https://github.com/LadybirdBrowser/ladybird/commit/586da4e6106bca3235cfaacd5f21628e40346898) | 19:01:28 | LibWebView: Add a "Search with &lt;engine&gt;" autocomplete row | 4 | Deferred | Message/files | browserapp/; browserui/ |
| [bb9f789eae7a](https://github.com/LadybirdBrowser/ladybird/commit/bb9f789eae7ae3abef6a64c9dfe9a17aa24c5153) | 19:01:28 | UI/Qt: Show rich, history-backed address bar autocomplete | 6 | Deferred | Message/files | browserapp/; browserui/ |
| [ed34a4ba8ad2](https://github.com/LadybirdBrowser/ladybird/commit/ed34a4ba8ad2b05618a0a32e306acc6cdd181678) | 19:01:28 | LibWebView: Ignore duplicate URL change notifications | 1 | Deferred | Message/files | browserapp/; browserui/ |
| [c249f0324b22](https://github.com/LadybirdBrowser/ladybird/commit/c249f0324b2219bff86a0dcf22c55e7536e83da0) | 19:01:28 | LibWebView: Let Settings clear browsing history | 6 | Deferred | Message/files | browserapp/; browserui/ |
| [1802a05bc270](https://github.com/LadybirdBrowser/ladybird/commit/1802a05bc2704c22c3db7ea39a012257d65e0644) | 19:01:28 | UI/AppKit: Show rich autocomplete suggestion rows | 6 | Deferred | Message/files | browserapp/; browserui/ |
| [4121b7c0d0bd](https://github.com/LadybirdBrowser/ladybird/commit/4121b7c0d0bdf5699386a413c884d2311a26b9e5) | 19:01:28 | UI/AppKit: Show autocomplete in a child window | 3 | Deferred | Message/files | browserapp/; browserui/ |
| [66e0035c9ec9](https://github.com/LadybirdBrowser/ladybird/commit/66e0035c9ec9df5bdb0d16a249a3ee58a2d94058) | 19:01:28 | LibWebView: Structure autocomplete suggestions | 8 | Deferred | Message/files | browserapp/; browserui/ |
| [87b6703054c0](https://github.com/LadybirdBrowser/ladybird/commit/87b6703054c03a53e6b4319556d2e50caa4f523c) | 19:01:28 | LibWebView: Persist page metadata in history | 6 | Deferred | Message/files | browserapp/; browserui/ |
| [fe2cab9270f5](https://github.com/LadybirdBrowser/ladybird/commit/fe2cab9270f596362297c18b0889c08b8d9aaa6e) | 19:01:28 | LibWebView: Add history-backed location autocomplete | 12 | Deferred | Message/files | browserapp/; browserui/ |
| [54f14609f4ea](https://github.com/LadybirdBrowser/ladybird/commit/54f14609f4ea07cc727fca42828c41def52b9234) | 19:01:28 | LibWebView: Add a SQL history store | 8 | Deferred | Message/files | browserapp/; browserui/; native utility integration |
| [2b470983015f](https://github.com/LadybirdBrowser/ladybird/commit/2b470983015f5661e19c550803b383544ef60624) | 13:52:22 | LibWeb/CSS: Un-deprecate TokenStream::peek_token() | 1 | Deferred | Detailed | css/parser_core.v; css/parser_value_logic.v |
| [1f8a8870c30f](https://github.com/LadybirdBrowser/ladybird/commit/1f8a8870c30fec0b051ec4d1accf3790b1ad157d) | 13:52:22 | LibWeb/CSS: Replace trivial peek_token() users with next_token() | 3 | Deferred | Message/files | css/ |
| [f93882961985](https://github.com/LadybirdBrowser/ladybird/commit/f93882961985c5af91f16aeeffe7ca0d88a2d2ed) | 13:52:22 | LibWeb/CSS: Remove a couple of deprecated TokenStream methods | 1 | Deferred | Detailed | css/parser_core.v; css/parser_rules_selectors.v |
| [e7e0a481444d](https://github.com/LadybirdBrowser/ladybird/commit/e7e0a481444db33a9cdb0d49828c2a83ba3ef564) | 13:52:22 | LibWeb/CSS: Stop reconsuming tokens in an+b parsing | 1 | Deferred | Message/files | css/ |
| [d7c2524311cc](https://github.com/LadybirdBrowser/ladybird/commit/d7c2524311cc0fc3a5d099c3d204ee666c130589) | 13:52:22 | LibWeb: Stop reconsuming tokens to parse shorthands | 1 | Deferred | Message/files | css/ |
| [b661c1711796](https://github.com/LadybirdBrowser/ladybird/commit/b661c17117964f236a90d3f20a1949dc80881045) | 13:52:22 | LibWeb/CSS: Stop reconsuming tokens in parse_simple_selector() | 1 | Deferred | Message/files | css/ |
| [7eabbfaa4b11](https://github.com/LadybirdBrowser/ladybird/commit/7eabbfaa4b11d2ac48c4acedd5b89a50b003aaeb) | 13:52:22 | LibWeb/CSS: Use Transaction for checking tokens' substitution presence | 1 | Deferred | Message/files | css/ |
| [1239ebad297b](https://github.com/LadybirdBrowser/ladybird/commit/1239ebad297bcfde0fc8cb0dc388821ef3bf464b) | 13:52:22 | LibWeb/CSS: Use transaction for attribute selector match-type parsing | 1 | Deferred | Message/files | css/ |
| [3681452386e1](https://github.com/LadybirdBrowser/ladybird/commit/3681452386e1c1ebeec56df34b44db77ac029807) | 13:52:22 | LibWeb/CSS: Stop reconsuming tokens in convert_to_keyframes_rule() | 1 | Deferred | Message/files | css/ |
| [3342d880e81d](https://github.com/LadybirdBrowser/ladybird/commit/3342d880e81d0931e7fb6302d072ef9ab229edea) | 13:52:22 | LibWeb/CSS: Use a transaction for simple comma-separated list parsing | 1 | Already covered | Detailed | css/parser_value_logic.v |
| [71c457c36e33](https://github.com/LadybirdBrowser/ladybird/commit/71c457c36e33c68ce3ef24d49ab8ae56e731bef7) | 12:53:32 | LibWeb: Clean up mouse-down state after running each test | 1 | Skipped tests | Message/files | — |
| [354a20217cb6](https://github.com/LadybirdBrowser/ladybird/commit/354a20217cb61db6cd2510f2cde19ffb5702fef2) | 10:38:38 | LibWeb: Handle null active document in destroy_the_child_navigable | 2 | Existing partial | Detailed | html/embedded_content_elements.v; html/child_navigable.v |
| [4575d23b1e90](https://github.com/LadybirdBrowser/ladybird/commit/4575d23b1e905b140d8097937292fbe9e03a81cc) | 10:06:10 | LibGfx: Preserve out-of-range components in HSL to sRGB conversion | 4 | Already covered | Detailed | css/color_interpolation.v; css/value_type_color.v |
| [176e1a5a7c4f](https://github.com/LadybirdBrowser/ladybird/commit/176e1a5a7c4f3417daacf1ab2150945ae43c8a14) | 10:06:10 | LibWeb: Don't clamp LCH/OKLCH chroma max value during serialization | 3 | Already covered | Detailed | css/image_color_values.v |
| [49fa4d702d48](https://github.com/LadybirdBrowser/ladybird/commit/49fa4d702d4823a800757db795da5d19e7b8b180) | 10:06:10 | LibWeb: Apply `color-mix()` alpha multiplier in the absolutized path | 2 | Already covered | Detailed | css/image_color_values.v |
| [094acbdcf1f9](https://github.com/LadybirdBrowser/ladybird/commit/094acbdcf1f9afaaffc0d7433cf8a0beeb64bc00) | 10:06:10 | LibWeb: Default `color-mix()` interpolation method to Oklab | 2 | Already covered | Detailed | css/image_color_values.v |
| [d8e150421fe0](https://github.com/LadybirdBrowser/ladybird/commit/d8e150421fe05e9f65e1a2885d89683751b84d48) | 10:06:10 | LibWeb: Align color interpolation with the css-color specification | 12 | Deferred | Message/files | css/ |
| [1a2ee46efea3](https://github.com/LadybirdBrowser/ladybird/commit/1a2ee46efea3170f42b138127676130b82444621) | 10:06:10 | LibGfx: Add color space conversions needed for CSS color interpolation | 2 | Deferred | Message/files | platform/; imageraster/; color/ |
| [2777db589851](https://github.com/LadybirdBrowser/ladybird/commit/2777db589851f8056f6b67deae7429bc757574ab) | 10:06:10 | LibGfx: Update color conversion functions to follow spec provided code | 1 | Deferred | Message/files | platform/; imageraster/; color/ |
| [8542c1ee7cc2](https://github.com/LadybirdBrowser/ladybird/commit/8542c1ee7cc2bd1b5a56a380ec0bd0bbb7966ff5) | 10:06:10 | LibGfx: Use double precision in HSV to sRGB conversion | 1 | Deferred | Message/files | platform/; imageraster/; color/ |
| [f36812550c01](https://github.com/LadybirdBrowser/ladybird/commit/f36812550c01a707116e4347fb84ee0744fa1ac8) | 10:06:10 | LibGfx: Perform color space conversions with float precision | 5 | Deferred | Message/files | platform/; imageraster/; color/ |
| [e330d5b9aba6](https://github.com/LadybirdBrowser/ladybird/commit/e330d5b9aba62d335b296489dfd987fcb20d1427) | 06:26:34 | LibWeb: Make Node::is_connected() O(1) via a cached flag | 5 | Already covered | Detailed | dom/node.v; dom/element.v |

### 2026-04-15

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [c3fb1be321e4](https://github.com/LadybirdBrowser/ladybird/commit/c3fb1be321e4d0d7779374a258c05fc58bdb3258) | 22:54:19 | Everywhere: Remove GN build system | 181 | Deferred | Message/files | Native integration candidate |
| [b2e0a2515a75](https://github.com/LadybirdBrowser/ladybird/commit/b2e0a2515a75d0ad1014f9974994f8d0a95583b4) | 22:08:02 | LibGfx: Ensure sk_image is available in ::export_to_byte_buffer() | 1 | Deferred | Message/files | platform/; imageraster/; color/ |
| [7669854ddc42](https://github.com/LadybirdBrowser/ladybird/commit/7669854ddc421d6d9ce41e6ab454aacccbc27f07) | 22:08:02 | LibGfx: Remove unused include from PainterSkia | 1 | Not selected (tooling/docs) | Message/files | — |
| [83e0122d119b](https://github.com/LadybirdBrowser/ladybird/commit/83e0122d119bdcad1e7596feb99aebbb4d18f551) | 20:43:24 | LibWeb: Skip 401 retry for non-credential-based auth schemes | 1 | Deferred | Detailed | fetch/ |
| [4a460b1ddaf5](https://github.com/LadybirdBrowser/ladybird/commit/4a460b1ddaf5c435915e0a14a1c3e1a7c8e34391) | 19:49:40 | LibWeb: Apply calculated vertical-align offsets in LineBuilder | 3 | Already covered | Detailed | layout/line_builder.v |
| [c35c29993a11](https://github.com/LadybirdBrowser/ladybird/commit/c35c29993a11eaa223ccb87d00d061795d02d8bb) | 19:12:01 | UI/Qt: Pass new tab page URL when creating a new window | 1 | Deferred | Message/files | browserapp/; browserui/ |
| [331815f32771](https://github.com/LadybirdBrowser/ladybird/commit/331815f3277179ab2f4a5eaf98177c226cc54ebc) | 17:37:43 | LibWeb: Enable middle mouse autoscroll on middle mouse clicks | 3 | Deferred | Message/files | Native integration candidate |
| [778402640a53](https://github.com/LadybirdBrowser/ladybird/commit/778402640a53a2dfb2a35098d55db1a17bc329f3) | 15:09:50 | test-web: Add run date and "copy run command" button to results header | 3 | Skipped tests | Message/files | — |
| [1af74d1a7cc0](https://github.com/LadybirdBrowser/ladybird/commit/1af74d1a7cc0b7cc8b721ed333ecd8c44b27a504) | 15:09:50 | test-web: Capture all browser and helper process output | 5 | Skipped tests | Message/files | — |
| [3e4338f339c7](https://github.com/LadybirdBrowser/ladybird/commit/3e4338f339c7b67f2f357e89d659911cc9015105) | 15:09:50 | LibWebView: Replace ProcessManager mutex with thread affinity assertions | 2 | Deferred | Message/files | browserapp/; browserui/ |
| [f8618915cbe8](https://github.com/LadybirdBrowser/ladybird/commit/f8618915cbe89bf58ef1081a155a5d2bd7aed81f) | 15:09:50 | test-web: Move convert_ansi_to_html to CaptureFile.cpp | 3 | Skipped tests | Message/files | — |
| [be7266326cb4](https://github.com/LadybirdBrowser/ladybird/commit/be7266326cb418b22ed30651cffc20b107c2254f) | 15:09:50 | test-web: Consolidate output capture handling | 7 | Skipped tests | Message/files | — |
| [8b550f2a8b59](https://github.com/LadybirdBrowser/ladybird/commit/8b550f2a8b59922e4437220dbf54f1009cca402b) | 15:09:50 | test-web: Remove --debug-timeouts | 5 | Skipped tests | Message/files | — |
| [08dbbf24c284](https://github.com/LadybirdBrowser/ladybird/commit/08dbbf24c284613d16b5743dced843919f095d40) | 14:42:15 | LibWeb/CSS: Tokenize custom property values when substituting var() | 4 | Already covered | Detailed | css/parser_rules_selectors.v |
| [7f2ff6df4e84](https://github.com/LadybirdBrowser/ladybird/commit/7f2ff6df4e8454be7e12f451824c1cef7dbb5f80) | 14:42:15 | LibWeb/CSS: Tokenize PercentageStyleValues properly | 2 | Already covered | Detailed | css/style_values_core.v |
| [583fa475fb15](https://github.com/LadybirdBrowser/ladybird/commit/583fa475fb1504fc837012f6fbacdc97fe05baf6) | 13:57:48 | LibJS: Call RawNativeFunction directly from asm Call | 12 | Deferred | Message/files | libjs/ |
| [0d9be0fedac3](https://github.com/LadybirdBrowser/ladybird/commit/0d9be0fedac3a00358a588afe8ad4981e1a8fb92) | 13:57:48 | LibJS: Move arguments [[ParameterMap]] to Shape | 6 | Deferred | Message/files | libjs/ |
| [8a9d5ee1a126](https://github.com/LadybirdBrowser/ladybird/commit/8a9d5ee1a126823dc73bdfa81725e54fde0e47f4) | 13:57:48 | LibJS: Separate raw and capturing native functions | 9 | Deferred | Message/files | libjs/; html/ |
| [fadea5334364](https://github.com/LadybirdBrowser/ladybird/commit/fadea533436488498aa6c6a426123f8c686b1eac) | 12:18:23 | CI: Bump actions/github-script from 8 to 9 | 1 | Not selected (tooling/docs) | Message/files | — |
| [8a547a3f3179](https://github.com/LadybirdBrowser/ladybird/commit/8a547a3f3179390da843f47bd309cedef20bcf32) | 10:07:38 | LibWeb: Clear counter style cache when `CSSCounterStyleRule` modified | 5 | Already covered | Detailed | css/counter_values.v |
| [a1cc560caa1e](https://github.com/LadybirdBrowser/ladybird/commit/a1cc560caa1eecc4588ca68112add2ce7ecca4be) | 10:07:38 | LibWeb: Add `CSSStyleSheet::for_each_owning_style_scope` | 2 | Already covered | Detailed | css/cssom_rules.v; css/counter_values.v |
| [8d2995c785b8](https://github.com/LadybirdBrowser/ladybird/commit/8d2995c785b83ae3ff300124baa0ab3ffbcf0277) | 10:07:38 | LibWeb: Apply correct invalidations when effective counter style changes | 7 | Already covered | Detailed | css/computed_interpolation.v; css/style_computer.v |
| [8b69e2fc81ff](https://github.com/LadybirdBrowser/ladybird/commit/8b69e2fc81ff5a8b30bab0e08f5c22d29335ca1b) | 10:07:38 | LibWeb: Simplify `compute_property_invalidation` | 2 | Already covered | Detailed | css/computed_interpolation.v |
| [2313460ab612](https://github.com/LadybirdBrowser/ladybird/commit/2313460ab612b6d276e5cf66cbcb7e21c6ef0963) | 10:07:38 | LibWeb: Make null `content` on `ComputedValues` more explicit | 2 | Already covered | Detailed | css/computed_values.v; css/computed_interpolation.v |
| [595848b0fa5c](https://github.com/LadybirdBrowser/ladybird/commit/595848b0fa5cc63c5a3a974427e95ef364bbb4ba) | 10:07:38 | LibWeb: Implement `CounterStyle::equals` | 3 | Already covered | Detailed | css/counter_values.v |
| [64ccb9a0153f](https://github.com/LadybirdBrowser/ladybird/commit/64ccb9a0153f656c006fdcf05897004eeaf7c833) | 10:07:38 | LibWeb: Make `@counter-style` tree-scoped | 21 | Deferred | Message/files | css/; layout/; dom/ |
| [fedd1f8d55f4](https://github.com/LadybirdBrowser/ladybird/commit/fedd1f8d55f48de2fb21ef2f0e86a12be1dd2bff) | 10:07:38 | LibWeb: Add method to get style scope from layout node | 2 | Already covered | Detailed | layout/node.v |
| [b9e9c4e65552](https://github.com/LadybirdBrowser/ladybird/commit/b9e9c4e655521a83fd7f9ad8f026a3fd728df63e) | 10:07:38 | LibWeb: Remove outdated FIXME in counter style registration | 1 | Not selected (tooling/docs) | Message/files | — |
| [8d117725e595](https://github.com/LadybirdBrowser/ladybird/commit/8d117725e595d60565782830d655ede3d8380441) | 10:07:38 | LibWeb: Add helper method to dereference global tree-scoped references | 2 | Already covered | Detailed | css/counter_values.v |
| [028951bf7d7d](https://github.com/LadybirdBrowser/ladybird/commit/028951bf7d7dccb2a2e7336dfb08266cd43fc8ad) | 09:26:53 | LibWeb: Derive SVG clipPath bounds from descendants' geometry | 12 | Existing partial | Detailed | layout/typed_paint_adapter.v |
| [af3c72a92a43](https://github.com/LadybirdBrowser/ladybird/commit/af3c72a92a435a2db8346d6d3ee783636364b07b) | 09:26:53 | LibGfx: Add BoundingBox::has_no_points for none vs zero-area rect | 1 | Already covered | Detailed | layout/typed_paint_adapter.v |
| [59a860249b9d](https://github.com/LadybirdBrowser/ladybird/commit/59a860249b9dee07a61f62843bbda8031feecfa0) | 09:23:09 | Tests: Add a CSS Tokenizer test suite | 35 | Skipped tests | Message/files | — |
| [5385d90e3c03](https://github.com/LadybirdBrowser/ladybird/commit/5385d90e3c031e0e79e7f44d3c4d9c4f4ec7eba9) | 09:23:09 | LibWeb/CSS: Output more details in Token::to_debug_string() | 1 | Deferred | Message/files | css/ |
| [d54305eb06ee](https://github.com/LadybirdBrowser/ladybird/commit/d54305eb06eee191e7ba3b21e5f2a8293a9e7afb) | 09:23:09 | LibWeb/CSS: Ensure at-keyword name is consumed before input_since() | 1 | Already covered | Detailed | css/parser_core.v |
| [76f0416b7566](https://github.com/LadybirdBrowser/ladybird/commit/76f0416b756652fc3f48c9583eeb1e105c4647ea) | 06:04:02 | LibWeb: Resolve keywords in basic shape position at compute time | 13 | Already covered | Detailed | css/parser_value_logic.v; css/more_style_values.v |
| [21a81d92704f](https://github.com/LadybirdBrowser/ladybird/commit/21a81d92704fff51af1ac56bcf54e5c146545ac5) | 06:04:02 | LibWeb: Reimport basic shape position serialization WPT tests | 17 | Skipped tests | Message/files | — |

### 2026-04-14

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [4b1ecbc9df6d](https://github.com/LadybirdBrowser/ladybird/commit/4b1ecbc9df6d862109a3e284d3a70c26b764459d) | 22:12:31 | LibJS+LibUnicode: Update icu4x's calendar module to 2.2.0 | 6 | Deferred | Message/files | libjs/; vunicode/ |
| [0e8e4f14c824](https://github.com/LadybirdBrowser/ladybird/commit/0e8e4f14c82489bf81e63d8f180f998b33926c2a) | 21:56:26 | LibGfx: Fall back when dmabuf modifiers are unsupported | 1 | Deferred | Message/files | platform/; imageraster/; color/ |
| [86428018892f](https://github.com/LadybirdBrowser/ladybird/commit/86428018892f9f82bb45cd38b23693d3b1bb07f4) | 21:01:36 | LibWeb: Set fragment scripting mode from the context document | 13 | Existing partial | Detailed | html/html_parser_fragment.v |
| [290db9d69038](https://github.com/LadybirdBrowser/ladybird/commit/290db9d69038809628247a7f52cd821d17210f95) | 21:01:36 | LibWeb: Set iframe sandbox flags before child navigable creation | 1 | Already covered | Detailed | html/embedded_content_elements.v |
| [04211d5a5101](https://github.com/LadybirdBrowser/ladybird/commit/04211d5a5101d3b62db60b286acfee713094736d) | 21:01:36 | LibWeb: Propogate sandbox flags when creating a new browsing context | 1 | Already covered | Detailed | html/window_context.v |
| [9a4e731746db](https://github.com/LadybirdBrowser/ladybird/commit/9a4e731746db7af02748d17194642089fe60b6ed) | 19:49:08 | LibGfx+LibWeb: Add Linux dmabuf backing stores to SharedImage | 5 | Deferred | Message/files | painting/; platform/; imageraster/; color/ |
| [0fdafaaf48c0](https://github.com/LadybirdBrowser/ladybird/commit/0fdafaaf48c0e7bd4933808aca3d2123457e225a) | 19:49:08 | LibGfx: Make create_shared_vulkan_image() accept modifiers as a span | 3 | Deferred | Message/files | webgl/; platform/; imageraster/; color/ |
| [d093edbe6db1](https://github.com/LadybirdBrowser/ladybird/commit/d093edbe6db1575f1bb11c5eee18d6476eec722f) | 19:49:08 | LibGfx: Make VulkanImage::get_dma_buf_fd() const | 2 | Deferred | Message/files | platform/; imageraster/; color/ |
| [de14978046fb](https://github.com/LadybirdBrowser/ladybird/commit/de14978046fbd1fa403492dcf1d154fc49a71b84) | 16:43:28 | LibWeb: Implement cross process BroadcastChannel delivery | 26 | Existing partial | Detailed | html/broadcast_channel.v; worker/web_worker_client.v |
| [74591fe83724](https://github.com/LadybirdBrowser/ladybird/commit/74591fe837243965175b31b6f1c4914d17466de3) | 16:43:28 | LibWeb: Add PID field to WebWorkerClient | 1 | Already covered | Detailed | worker/web_worker_client.v |
| [98ca5e06357e](https://github.com/LadybirdBrowser/ladybird/commit/98ca5e06357e9a8b32d8a66b87b3f41bff9cc216) | 16:43:28 | LibWeb: Make StorageKey serializable over IPC | 2 | Existing partial | Detailed | storageapi/storage_models.v; storageapi/legacy_storage_key_codec.v |
| [aca463883fbc](https://github.com/LadybirdBrowser/ladybird/commit/aca463883fbc996b8cc33465a392916a7aab5507) | 16:31:26 | CI: Install libtool in setup action | 1 | Not selected (tooling/docs) | Message/files | — |
| [908219afd4d7](https://github.com/LadybirdBrowser/ladybird/commit/908219afd4d7cc04e2831000a633382a5a9172be) | 16:31:26 | CI: Use dearmored key for LLVM repo in setup action | 1 | Not selected (tooling/docs) | Message/files | — |
| [6904389746fe](https://github.com/LadybirdBrowser/ladybird/commit/6904389746fef0114e9b917125faad33d564f4dc) | 14:55:45 | CI: Remove stray comma from webhook payload in web-benchmarks.yml | 1 | Not selected (tooling/docs) | Message/files | — |
| [f498cfcfd0c7](https://github.com/LadybirdBrowser/ladybird/commit/f498cfcfd0c7a913153a27d46c4b3b01c8ff4ca2) | 13:34:29 | CI: Trigger web-benchmarks workflow on push to `master` | 1 | Not selected (tooling/docs) | Message/files | — |
| [236c0b41a509](https://github.com/LadybirdBrowser/ladybird/commit/236c0b41a5096a59e729704995610a960b18e124) | 11:00:48 | CI: Use the correct MacOS path in web-benchmarks job | 1 | Not selected (tooling/docs) | Message/files | — |
| [23fea4208c4f](https://github.com/LadybirdBrowser/ladybird/commit/23fea4208c4fced6923583649f8ac3f0ef3b5b7a) | 10:37:12 | LibJS: Pair-load asm global Realm metadata | 2 | Deferred | Message/files | libjs/ |
| [b6c7f6c0c42b](https://github.com/LadybirdBrowser/ladybird/commit/b6c7f6c0c42b308da5fca2de35ae5be2eddd23fe) | 10:37:12 | LibJS: Cache Executable constants for asm Call | 4 | Deferred | Message/files | libjs/ |
| [5761f6bc54a4](https://github.com/LadybirdBrowser/ladybird/commit/5761f6bc54a4488682a90c1bacf8dafdfd4ef03a) | 10:37:12 | LibJS: Pair-load PropertyNameIterator index counters | 1 | Deferred | Message/files | libjs/ |
| [3005945b3841](https://github.com/LadybirdBrowser/ladybird/commit/3005945b384188c3961ab37dfc2c1c21c20690cb) | 10:37:12 | LibJS: Pair-load PropertyNameIterator shape metadata | 1 | Deferred | Message/files | libjs/ |
| [8dcb2b95ec23](https://github.com/LadybirdBrowser/ladybird/commit/8dcb2b95ec23166c83935cf613b40bd573206837) | 10:37:12 | LibJS: Pair-load asm environment coordinates | 1 | Deferred | Message/files | libjs/ |
| [acbbb2d72632](https://github.com/LadybirdBrowser/ladybird/commit/acbbb2d7263265ec481f2233d645e4c38369a5a7) | 10:37:12 | LibJS: Pair-load property IC lookup metadata | 1 | Deferred | Message/files | libjs/ |
| [335c278b8fb7](https://github.com/LadybirdBrowser/ladybird/commit/335c278b8fb768936af7932bfa2cbe9c913f1973) | 10:37:12 | LibJS: Pair-load property IC shape metadata | 1 | Deferred | Message/files | libjs/ |
| [75eb3a28ce82](https://github.com/LadybirdBrowser/ladybird/commit/75eb3a28ce82dee995df561e8c3fedcae4194ac1) | 10:37:12 | LibJS: Pair-load asm Return resume metadata | 1 | Deferred | Message/files | libjs/ |
| [58aa725afb93](https://github.com/LadybirdBrowser/ladybird/commit/58aa725afb937c1710846b94ecc420a71887783d) | 10:37:12 | LibJS: Reuse executable state in asm Call | 1 | Deferred | Message/files | libjs/ |
| [517812647a5b](https://github.com/LadybirdBrowser/ladybird/commit/517812647a5b33ba65f9048fb946a421b6c68126) | 10:37:12 | LibJS: Pack asm Call shared-data metadata | 7 | Deferred | Message/files | libjs/ |
| [50c497c59bfd](https://github.com/LadybirdBrowser/ladybird/commit/50c497c59bfd4c5632ef7f9a4e001b88f8c5c438) | 10:37:12 | LibJS: Use precomputed asm Call frame counts | 2 | Deferred | Message/files | libjs/ |
| [fffc16b2f68b](https://github.com/LadybirdBrowser/ladybird/commit/fffc16b2f68b15bffb6f02dd7b1210f24132421b) | 10:37:12 | LibJS: Trust inline-call bytecode in asm Call | 1 | Deferred | Message/files | libjs/ |
| [44deea24fef7](https://github.com/LadybirdBrowser/ladybird/commit/44deea24fef7483c6495209c2be8760e55fe07c3) | 10:37:12 | LibJS: Pair-load asm Call stack bounds | 1 | Deferred | Message/files | libjs/ |
| [fa931612e1c1](https://github.com/LadybirdBrowser/ladybird/commit/fa931612e1c1e8e80d34bf58ad7bd743c1f15006) | 10:37:12 | LibJS: Pair-store the asm Call frame setup | 3 | Deferred | Message/files | libjs/ |
| [fcbbc6a4b85a](https://github.com/LadybirdBrowser/ladybird/commit/fcbbc6a4b85a56a0c6dc2eab150c612e361c41b2) | 10:37:12 | LibJS: Add paired stores to the AsmInt DSL | 4 | Deferred | Message/files | libjs/ |
| [8ae173f4fd87](https://github.com/LadybirdBrowser/ladybird/commit/8ae173f4fd87e1bb243fac6c40d55e4daa2961b0) | 10:37:12 | LibJS: Use paired loads in the asm Call fast path | 1 | Deferred | Message/files | libjs/ |
| [ce753047b005](https://github.com/LadybirdBrowser/ladybird/commit/ce753047b005a038539311e5f6d80c9fadc80088) | 10:37:12 | LibJS: Add verifiable paired loads to the AsmInt DSL | 4 | Deferred | Message/files | libjs/ |
| [8c7c46f8ec74](https://github.com/LadybirdBrowser/ladybird/commit/8c7c46f8ec745929ee6a851fb52efe95df717375) | 06:14:43 | LibJS: Inline asm interpreter JS Call fast path | 4 | Deferred | Message/files | libjs/ |
| [7a01a64087ec](https://github.com/LadybirdBrowser/ladybird/commit/7a01a64087ec7a01a3c8548bfacc1a606737ae34) | 06:14:43 | LibJS: Expose asmint Call offset metadata | 1 | Deferred | Message/files | libjs/ |
| [4405c520421e](https://github.com/LadybirdBrowser/ladybird/commit/4405c520421e1fa8ecb7f4033f6f69921da5fa44) | 06:14:43 | LibJS: Zero-extend 32-bit AArch64 asm immediates | 1 | Deferred | Message/files | libjs/ |
| [960a36db5384](https://github.com/LadybirdBrowser/ladybird/commit/960a36db53846658dabbf684238dbe4ae6112e4d) | 06:14:43 | LibJS: Lower zero store immediates to zero registers on AArch64 | 1 | Deferred | Message/files | libjs/ |
| [87797e916151](https://github.com/LadybirdBrowser/ladybird/commit/87797e91615116c4ea4df43c480cc61d5105037b) | 06:14:43 | LibJS: Use tbz and tbnz for single-bit asm branches | 1 | Deferred | Message/files | libjs/ |
| [12a916d14ab4](https://github.com/LadybirdBrowser/ladybird/commit/12a916d14ab490d4602e8cf472f52e304192b3e7) | 06:14:43 | LibJS: Handle AsmInt returns without C++ helpers | 4 | Deferred | Message/files | libjs/ |
| [b1dab18e42ac](https://github.com/LadybirdBrowser/ladybird/commit/b1dab18e42ac29c87f723bbf149db9e30f7cde5b) | 06:14:43 | LibJS: Teach AsmIntGen helper primitives | 4 | Deferred | Message/files | libjs/ |
| [df0fdee2a0ad](https://github.com/LadybirdBrowser/ladybird/commit/df0fdee2a0addc3785d79934726c47fa80f22883) | 06:14:43 | LibJS: Cache JS-to-JS inline call eligibility | 8 | Deferred | Message/files | libjs/ |

## Detailed source reviews

Each record states the upstream review depth separately from the inspected native evidence. The selected patch and message/native-owner records deliberately make narrower claims than the full production-diff records.

### 3cf24872c477 — LibWeb: Fix crash removing link stylesheet nested in a shadow tree

**Source:** [3cf24872c4772aad3cf6ab93da2d69df6d04d317](https://github.com/LadybirdBrowser/ladybird/commit/3cf24872c4772aad3cf6ab93da2d69df6d04d317). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** dom/document.v: HTMLLinkElement.remove_linked_style_sheet consumes linked_style_sheet_scope_; css/dom_css_bridge.v records actual scope on insertion; html/html_link_element.v removal callers use the helper.

Stylesheet removal already uses its recorded owner scope, including nested shadow trees, instead of deriving it from the removed node old root.

### bfbc3352b52b — LibJS: Extend Array.prototype.shift() fast path to holey arrays

**Source:** [bfbc3352b52bfc2e509624c8cfd426e9690ca4f7](https://github.com/LadybirdBrowser/ladybird/commit/bfbc3352b52bfc2e509624c8cfd426e9690ca4f7). **Disposition:** Translated. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibJS/Runtime/ArrayPrototype.cpp`.

**Inspected native paths:** `libjs/array_shift.v`; `libjs/array_object.v`; `libjs/object_checked.v`; `libjs/interpreter.v`; `libjs/property_lookup.v`; `libjs/prototype_lookup.v`.

Native property-vector fast path now qualifies packed/holey arrays, preserves named keys and exact execution-budget charges, and keeps insufficient-budget partial mutations on the generic path. Independent review passed; no measured speedup.

### ad7177eccb85 — LibJS: Use memmove in Object::indexed_take_first()

**Source:** [ad7177eccb85fc02f01f44b2a46e42d1403e307f](https://github.com/LadybirdBrowser/ladybird/commit/ad7177eccb85fc02f01f44b2a46e42d1403e307f). **Disposition:** Deferred. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibJS/Runtime/Object.cpp`.

**Inspected native paths:** `libjs/array_object.v`; `libjs/array_shift.v`.

Upstream memmoves a contiguous Value array. Native OwnProperty vectors require numeric-key adjustment; the separate fixed indexed-storage migration is deferred. The bfbc source uses compaction and key adjustment instead.

### 3d3b02b9c09e — LibJS: Use the real globalThis value

**Source:** [3d3b02b9c09e363a80b781e130a96d569efcf370](https://github.com/LadybirdBrowser/ladybird/commit/3d3b02b9c09e363a80b781e130a96d569efcf370). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibJS/Runtime/GlobalObject.cpp`.

**Inspected native paths:** `libjs/realm.v`; `libjs/global_environment.v`.

Default globalThis already uses global_environment_record().global_this_value, including host-provided global-this identity.

### 928a5247ff30 — LibWeb: Narrow stylesheet add/remove invalidation

**Source:** [928a5247ff309b9f1be4464b810d18b5c7d6612d](https://github.com/LadybirdBrowser/ladybird/commit/928a5247ff309b9f1be4464b810d18b5c7d6612d). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/cssom_rules.v: stylesheet_requires_broad_add_or_remove_invalidation, StyleSheetList.add_sheet/remove_sheet; css/style_sheet_invalidation.v: style_sheet_slot_or_ancestor_needs_style_update.

Sheet add/remove uses targeted selector invalidation with broad-rule fallbacks, and slot/ancestor dirtying reaches flattened assignees. Host-side effects remain represented for shadow owners.

### cfa75e6eb432 — LibWeb: Invalidate stylesheet owners when disabled state changes

**Source:** [cfa75e6eb4323d3b6ae7bbc78c1945563ed88e4c](https://github.com/LadybirdBrowser/ladybird/commit/cfa75e6eb4323d3b6ae7bbc78c1945563ed88e4c). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/cssom_rules.v: CSSStyleSheet.set_disabled and invalidate_owners_with_previous_effects.

The CSSStyleSheet setter snapshots prior effects, refreshes fonts/media, and invalidates owners using previous effects after toggling disabled.

### a0dc0c61f4e1 — LibWeb: Scope broad shadow-root stylesheet invalidation

**Source:** [a0dc0c61f4e1389bc1dd822052c36ac690d9ce58](https://github.com/LadybirdBrowser/ladybird/commit/a0dc0c61f4e1389bc1dd822052c36ac690d9ce58). **Disposition:** Already covered. **Review depth:** Selected production patches.

**Native evidence:** css/cssom_rules.v: invalidate_style_for_style_sheet_owners, delete_rule, replace_sync; css/style_sheet_invalidation.v: determine_shadow_root_style_sheet_effects.

Selected owner invalidation and effect-snapshot patches match native previous/new shadow effect handling; deletion/replacement retain the prior sheet's effects.

### 4e9276521109 — LibWeb: Narrow @keyframes insertRule() invalidation

**Source:** [4e92765211095ab6a96a9b528ecfb593ee6deeb5](https://github.com/LadybirdBrowser/ladybird/commit/4e92765211095ab6a96a9b528ecfb593ee6deeb5). **Disposition:** Already covered. **Review depth:** Message/native-owner.

**Native evidence:** css/style_sheet_invalidation.v: invalidate_elements_affected_by_inserted_keyframes_rule and invalidate_root_for_keyframes_rule_change.

Native keyframe insertion invalidation is already scoped to animation-name consumers and shadow host effects. Full upstream diff not claimed.

### b6559d384697 — LibWeb: Narrow inline stylesheet insertRule() invalidation

**Source:** [b6559d384697bede5de8f0e159395ffa78c6ee5d](https://github.com/LadybirdBrowser/ladybird/commit/b6559d384697bede5de8f0e159395ffa78c6ee5d). **Disposition:** Already covered. **Review depth:** Selected production patches.

**Native evidence:** css/style_sheet_invalidation.v: extend_style_sheet_invalidation_set_with_style_rule, invalidate_root_for_style_sheet_change and invalidate_owners_for_inserted_style_rule.

Selected inserted-style-rule invalidation code matches native primary/anchor plans, pseudo-only and trailing-universal selectors, and shadow host escape handling.

### e29281893ac1 — LibWeb: Preserve pending style-update flags across document adoption

**Source:** [e29281893ac116a7fd9e2740d5cf1d9674ca4573](https://github.com/LadybirdBrowser/ladybird/commit/e29281893ac116a7fd9e2740d5cf1d9674ca4573). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** dom/node.v: Node.set_document snapshots dirty bits, updates Element.doc_, refreshes own style flag and marks child dirtiness in new ancestry.

Document adoption already preserves node/subtree/child dirty bits and propagates dirtiness through new parent/shadow-host ancestry.

### b0acc18f9bbc — LibWeb: Clamp limited grid item contributions by fixed max tracks

**Source:** [b0acc18f9bbc5b900c1edb51096687de16ecbee1](https://github.com/LadybirdBrowser/ladybird/commit/b0acc18f9bbc5b900c1edb51096687de16ecbee1). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** layout/grid_formatting_context.v: grid_fixed_max_track_size_limit and grid_limited_content_contribution.

Fixed and resolvable fit-content maxima limit min/max intrinsic contributions only when every spanned track supplies a bound; row/column container maxima are distinguished.

### d52080968dd9 — LibWeb: Initialize WebGL viewport on macOS IOSurface surface allocation

**Source:** [d52080968dd907db3fd40508b06310e5b917ace7](https://github.com/LadybirdBrowser/ladybird/commit/d52080968dd907db3fd40508b06310e5b917ace7). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** webgl/service_darwin.v: metal_service_vox_egl_allocate_surface sets viewport width/height after resize.

Native Metal surface resize already updates the context viewport. Source EGL IOSurface implementation is a different backend.

### 3c7b3a0fe2e5 — LibWeb: Implement WEBGL_debug_renderer_info extension

**Source:** [3c7b3a0fe2e535869f106cf6b1f16fe87ae9135a](https://github.com/LadybirdBrowser/ladybird/commit/3c7b3a0fe2e535869f106cf6b1f16fe87ae9135a). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** webgl/extensions.v: WEBGL_debug_renderer_info registration/factory; webgl/context_operations.v: get_parameter returns native vendor/renderer only for enabled extension, otherwise INVALID_ENUM.

Debug renderer extension descriptor, typed object/constants and enabled-extension guard already exist.

### eb9432fcb89d — LibJS: Preserve source positions in bytecode source maps

**Source:** [eb9432fcb89d4763d1fab0a4f5916c96281b66a4](https://github.com/LadybirdBrowser/ladybird/commit/eb9432fcb89d4763d1fab0a4f5916c96281b66a4). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibJS/Bytecode/Executable.cpp`; `Libraries/LibJS/Bytecode/Executable.h`; `Libraries/LibJS/Runtime/VM.cpp`; `Libraries/LibJS/Rust/src/bytecode/basic_block.rs`; `Libraries/LibJS/Rust/src/bytecode/codegen.rs`; `Libraries/LibJS/Rust/src/bytecode/ffi.rs`; `Libraries/LibJS/Rust/src/bytecode/generator.rs`; `Libraries/LibJS/Rust/src/lexer.rs`; `Libraries/LibJS/RustIntegration.cpp`; `Libraries/LibJS/SourceRange.h`.

**Inspected native paths:** `libjs/executable.v`; `libjs/bytecode_generator.v`; `libjs/lexer.v`; `libjs/parser.v`.

Source maps already retain full starting Position and use it directly; new_at_offset already corrects the initial column. SourceCodeRange lacks an end Position and coalescing compares starts only; broader complete-range migration remains deferred.

### a94f9aa4c7e3 — LibWeb: Filter non-inheriting registered custom properties on inherit

**Source:** [a94f9aa4c7e375e19769dc4f045908db8294ea9c](https://github.com/LadybirdBrowser/ladybird/commit/a94f9aa4c7e375e19769dc4f045908db8294ea9c). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/properties_data.v: CustomPropertyData.inheritable; dom/element.v: CSSCustomPropertyData_.inheritable; css/computed_interpolation.v: inheritable_custom_property_data; dom/document.v: did_change_custom_property_registrations.

Both native custom-property data owners filter non-inheriting registrations and cache by destination document identity plus registration generation; style computation uses filtered parent views and registration changes invalidate style.

### 11c75a2ffbb3 — LibWeb: Fix @keyframes resolution for slotted elements

**Source:** [11c75a2ffbb33b45d55ea743c1ad4c509d4bfe51](https://github.com/LadybirdBrowser/ladybird/commit/11c75a2ffbb33b45d55ea743c1ad4c509d4bfe51). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/properties_data.v: source_shadow_root; css/computed_interpolation.v: resolve_animation_keyframes and process_animation_definitions.

Winning animation-name declarations retain source shadow scope; keyframes resolve there before element/document scopes, and existing animation effects refresh their keyframe sets.

### 654e1efaccf0 — LibWeb: Refresh CascadedProperties source on same-priority replacement

**Source:** [654e1efaccf0ae687c47d4f87f85cea7cbd970a3](https://github.com/LadybirdBrowser/ladybird/commit/654e1efaccf0ae687c47d4f87f85cea7cbd970a3). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/properties_data.v: CascadedProperties.set_property.

Same-priority cascaded replacements refresh both declaration source and shadow-root provenance alongside cascade ordering.

### e4800b2498a2 — LibWeb: Parse @keyframes name as logical string, not token text

**Source:** [e4800b2498a2a4e808b21761a7b9916cd27f6fbc](https://github.com/LadybirdBrowser/ladybird/commit/e4800b2498a2a4e808b21761a7b9916cd27f6fbc). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/parser_rules_selectors.v: convert_to_keyframes_rule.

Keyframes parsing stores string_value/ident rather than serialized token text, retaining logical quoted and escaped names.

### a941b8a2a1b6 — LibWeb: Skip font/image activation while a stylesheet is disabled

**Source:** [a941b8a2a1b6ef717480cc8cbb71be58863a99df](https://github.com/LadybirdBrowser/ladybird/commit/a941b8a2a1b6ef717480cc8cbb71be58863a99df). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** css/cssom_rules.v: add_owning_document_or_shadow_root, set_disabled, load_pending_image_resources.

Disabled-sheet guards, media-cache reset and font activation/unloading already exist. Pending image activation remains a documented native boundary: load_pending_image_resources clears pending values without the upstream fetch resource owner.

### 0bfe4677ae2d — LibWeb: Verify whitespace font has the glyph in font_for_space()

**Source:** [0bfe4677ae2d1ade9583dda30fb086d5c62dcd87](https://github.com/LadybirdBrowser/ladybird/commit/0bfe4677ae2d1ade9583dda30fb086d5c62dcd87). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** layout/text_node_chunks.v: TextNodeChunkIterator.font_for_space.

Whitespace selection checks each surrounding face's glyph coverage and falls back to the actual whitespace code point; the newer Chromium rendering policy is preserved.

### 1f46651af528 — LibJS: Reuse cached UTF-16 in Array.prototype.sort's string comparator

**Source:** [1f46651af528b32ba28adb14d701aa4ffbe2930f](https://github.com/LadybirdBrowser/ladybird/commit/1f46651af528b32ba28adb14d701aa4ffbe2930f). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibJS/Runtime/Array.cpp`.

**Inspected native paths:** `libjs/array_sort.v`; `libjs/value_operations.v`; `libjs/utf16_utils.v`.

Sort compares retained UTF-16 strings. to_primitive_string returns the original PrimitiveString for string values, preserving cached storage and conversion order.

### eb4038fa8300 — AK: Fix Utf16View::operator&lt;=&gt; code-unit ordering on little-endian

**Source:** [eb4038fa83009451d2ad9a1eda4cd6bcdf613958](https://github.com/LadybirdBrowser/ladybird/commit/eb4038fa83009451d2ad9a1eda4cd6bcdf613958). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `AK/Utf16View.h`.

**Inspected native paths:** `libjs/utf16_utils.v`.

Utf16String.&lt; compares numeric u16 units and then lengths, not byte-wise memcmp. Equality's memcmp is unrelated.

### d8825c89afc9 — LibWeb: Use caption content width for inline layout in table captions

**Source:** [d8825c89afc952dab9092fd178578977e39fe282](https://github.com/LadybirdBrowser/ladybird/commit/d8825c89afc952dab9092fd178578977e39fe282). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** layout/table_formatting_context.v: layout_table_captions.

Caption layout computes its used width and inner available space before running the independent formatting context, then resolves auto height and content offsets.

### 0e98fdccd566 — LibWeb/HTML: Fix ruby parse error check for rp/rt

**Source:** [0e98fdccd5663b1f3f43e8d915f86500edcdb182](https://github.com/LadybirdBrowser/ladybird/commit/0e98fdccd5663b1f3f43e8d915f86500edcdb182). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** html/html_parser_modes.v: rp/rt branch; parser owner search found no matching log_parse_error/parse_errors facility.

Ruby rp/rt construction already does implied end tags/insertion but lacks the source parse-error logging predicate. This diagnostic-only change needs a missing diagnostics owner, not a tree-construction change.

### 76250ba14208 — LibWeb: Validate literal numeric values at parse time

**Source:** [76250ba142083a307428ca21330dd20bac669d81](https://github.com/LadybirdBrowser/ladybird/commit/76250ba142083a307428ca21330dd20bac669d81). **Disposition:** Existing partial. **Review depth:** Selected production patches.

**Native evidence:** css/parser_value_logic.v: parse_border_radius_value, parse_border_radius_lp_list, parse_overflow_clip_margin_value, parse_first_property_accepting_numeric_type.

Selected caller/API patches show the larger explicit NumericRange migration. Native border-radius and overflow-clip-margin already call nonnegative parsers; other callers still use existing post-parse metadata validation rather than the new universal range-argument API.

### ca1b433d275d — LibWeb: Restrict CSS dimension-percentage mix parsing

**Source:** [ca1b433d275d25dc4c8cd989ef15aaf526de253f](https://github.com/LadybirdBrowser/ladybird/commit/ca1b433d275d25dc4c8cd989ef15aaf526de253f). **Disposition:** Translated. **Review depth:** Full production diff.

**Native evidence:** css/parser_value_logic.v: parse_first_property_accepting_numeric_type; property_calculation_metadata.v: property_resolves_percentages_relative_to.

The shared numeric-property dispatcher now probes a dimension-percentage grammar only for the property's percentage resolution dimension.

### 18c43bed39e2 — LibWeb: Add missing bounds for numeric types

**Source:** [18c43bed39e23254dc31fe018fa1c072dd083d86](https://github.com/LadybirdBrowser/ladybird/commit/18c43bed39e23254dc31fe018fa1c072dd083d86). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** css/property_calculation_metadata.v: property_accepted_type_ranges and property_accepts_*; tools/generate_css_calculation_metadata.py.

Native signed literal acceptance and token caps exist, but the generated accepted-range table lacks explicit font-variation-settings number, math-depth integer and transition-delay time entries. A coherent regeneration preserving later native extensions remains deferred.

### fc5dae8615df — LibWeb: Clamp calculated values in FiltervalueListSV `::absolutized()`

**Source:** [fc5dae8615df86002501963745cda53e422952a7](https://github.com/LadybirdBrowser/ladybird/commit/fc5dae8615df86002501963745cda53e422952a7). **Disposition:** Translated. **Review depth:** Full production diff.

**Native evidence:** css/more_style_values.v: FilterValueListStyleValue.absolutized; css/parser_value_logic.v: calculation_context and parse_filter_operation.

The filter value owner now clamps computed grayscale/invert/opacity/sepia amounts to [0,1]; their parser-only clamp is removed. Literal rejection and other filter ranges remain intact.

### d6dbabdf0e7c — LibWeb: Clamp CSS numeric token values to `float` range

**Source:** [d6dbabdf0e7c63bf944a9e63cbe20258d6ee5e61](https://github.com/LadybirdBrowser/ladybird/commit/d6dbabdf0e7c63bf944a9e63cbe20258d6ee5e61). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/parser_core.v: clamp_to_single_precision and Token numeric accessors.

Number, dimension and percentage accessors clamp to the finite f32 range while preserving f64 storage.

### dbe0cb4b1d17 — LibWeb: Use `number_value()` for Number token debug string

**Source:** [dbe0cb4b1d17456ed7a8c0f2bda10bf53d191924](https://github.com/LadybirdBrowser/ladybird/commit/dbe0cb4b1d17456ed7a8c0f2bda10bf53d191924). **Disposition:** Translated. **Review depth:** Full production diff.

**Native evidence:** css/parser_core.v: Token.to_debug_string and Token.number_value.

Diagnostic-only change: Number token formatting now calls the existing clamped number_value accessor, consistent with Percentage and Dimension diagnostics.

### da5e002db18b — LibWeb: Keep select button text in sync with the selected option

**Source:** [da5e002db18ba5dab2bb9341dfe4c5e93ae9578a](https://github.com/LadybirdBrowser/ladybird/commit/da5e002db18ba5dab2bb9341dfe4c5e93ae9578a). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/html_select_element.v: clone_selected_option_into_select_button and setters/notifications/UI creation; html/select_option_elements.v: html_select_element_update_selectedness unconditionally updates selected content and button text.

Selection changes already synchronize fallback button text, including exactly one selected option.

### 884a0140aa76 — LibCore: Allow zero-size AnonymousBuffer creation

**Source:** [884a0140aa76f2fc0d5c94c79254b7f11cd38d3c](https://github.com/LadybirdBrowser/ladybird/commit/884a0140aa76f2fc0d5c94c79254b7f11cd38d3c). **Disposition:** Deferred. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibCore/AnonymousBuffer.cpp`; `Libraries/LibCore/AnonymousBufferWindows.cpp`; `Services/WebContent/ConnectionFromClient.cpp`.

**Inspected native paths:** `webgl/shared_command_buffer.v`.

The complete POSIX/Windows anonymous-buffer and WebContent page-info production changes were reviewed. Vox's WebGL shared command buffer uses a V byte array with a fixed header, not an mmap/CreateFileMapping-backed Core::AnonymousBuffer. No generic anonymous-buffer or WebContent IPC page-info owner was found in the native V source; applying zero-size allowances to the WebGL protocol would be a different change.

### f434ddc01f70 — LibWeb/HTML: Implement HTMLOptionElement moving steps

**Source:** [f434ddc01f7059af3bb5296a55b75da913243a9d](https://github.com/LadybirdBrowser/ladybird/commit/f434ddc01f7059af3bb5296a55b75da913243a9d). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/select_option_elements.v: registered html_option_node_moved_from -&gt; html_option_element_moved_from -&gt; update_nearest_select.

Native option moving lifecycle already recomputes its nearest select owner.

### 6d02296eb5d4 — LibWeb: Pass better information to node moving/removing steps

**Source:** [6d02296eb5d451875dcb916ae84a2988ae91bd31](https://github.com/LadybirdBrowser/ladybird/commit/6d02296eb5d451875dcb916ae84a2988ae91bd31). **Disposition:** Existing partial. **Review depth:** Selected production patches.

**Native evidence:** dom/node.v: NodeIsSubtreeRoot and remove/move context; dom/element.v: contextual lifecycle hooks; html lifecycle callbacks. Reviewed core DOM/Element and selected HTML production patches, not every subclass declaration.

Reviewed core passes root/descendant context and original parent through moving/removing steps, including newer picture mutation work. Large source subclass migration was not exhaustively mapped; no full subclass parity claim.

### a5e1c33743d1 — LibWeb: Parse srcdoc documents synchronously during activation

**Source:** [a5e1c33743d1f35f3cea8a2fb418a1ca747918d2](https://github.com/LadybirdBrowser/ladybird/commit/a5e1c33743d1f35f3cea8a2fb418a1ca747918d2). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** dom/shadow_mutation_misc.v: load_html_document deferred completed-body parser; dom/inline_state.v: set_ready_to_run_scripts clears then invokes callback; html/navigable.v: activate_history_entry; html/traversable_navigable.v: commit_change_job_after_potential_unloads.

In-memory HTML including srcdoc defers parsing until ready-to-run-scripts; activation invokes the callback synchronously within native history commit. Covers source parser/activation ordering through native architecture, without unrelated HTTP/navigation parity claim.

### 732063aca9ac — LibGfx: Skip copying font data when loading fallback typeface

**Source:** [732063aca9ac19cf7c3cdbf965f5e79e21049596](https://github.com/LadybirdBrowser/ladybird/commit/732063aca9ac19cf7c3cdbf965f5e79e21049596). **Disposition:** Deferred. **Review depth:** Full production diff.

**Native evidence:** platform/harfbuzz.c.v and platform/system_font_matching.v.

The optimization is specific to retaining a Skia stream on TypefaceSkia. Native font bytes and HarfBuzz face lifetimes use different owners; no matching Skia stream is available to transfer.

### 22c1b7258800 — LibWeb: Prevent dragstart after a prevented mousedown or dragstart

**Source:** [22c1b72588009d2a27e366159e5ac11432b60345](https://github.com/LadybirdBrowser/ladybird/commit/22c1b72588009d2a27e366159e5ac11432b60345). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** page/event_handler.v: mousedown_target_is_drag_candidate_, mousedown/dragstart/mousemove/mouseup/reset and macOS control-click context-menu gate.

Drag candidacy already follows successful primary non-context-menu mousedown; canceled dragstart/reset clear the flag.

### a6b9548b9358 — AK: Switch AllocatingMemoryStream to a singly-linked chunk list

**Source:** [a6b9548b9358ac8366d113e8740a1412441ad38e](https://github.com/LadybirdBrowser/ladybird/commit/a6b9548b9358ac8366d113e8740a1412441ad38e). **Disposition:** Deferred. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `AK/MemoryStream.cpp`; `AK/MemoryStream.h`.

**Inspected native paths:** `requestserver/curl_request.v`; `streams/queue.v`.

The full allocating-memory-stream linked-chunk rewrite was reviewed. Native CurlRequest delivers each borrowed libcurl chunk directly to FetchedDataReceiver, while Streams' value queue already uses a head/tail linked list. Neither is the upstream general byte-stream owner with peek/discard/offset_of and a RequestServer IPC drain queue; that owner migration remains deferred.

### f0765e80f383 — RequestServer: Avoid O(N^2) copy when draining response buffer

**Source:** [f0765e80f383d080901c84dc51986c749b90454d](https://github.com/LadybirdBrowser/ladybird/commit/f0765e80f383d080901c84dc51986c749b90454d). **Disposition:** Deferred. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Services/RequestServer/Request.cpp`.

**Inspected native paths:** `requestserver/curl_request.v`.

The full RequestServer drain change was reviewed, including partial writes, EAGAIN, background revalidation and cache writes. Native CurlRequest passes each received chunk to its Fetch receiver and has no response-buffer/client-pipe drain loop or RequestServer cache-writer state machine. The targeted quadratic whole-queue copy is not present at this boundary; implementing the upstream IPC/cache drain owner is deferred.

### 612c61cc165e — AK: Add AllocatingMemoryStream::peek_some_contiguous()

**Source:** [612c61cc165e1069a86d2da4c0f00e1e9107cb91](https://github.com/LadybirdBrowser/ladybird/commit/612c61cc165e1069a86d2da4c0f00e1e9107cb91). **Disposition:** Deferred. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `AK/MemoryStream.cpp`; `AK/MemoryStream.h`.

**Inspected native paths:** `requestserver/curl_request.v`; `streams/queue.v`.

The complete contiguous-peek API patch was reviewed. No native AllocatingMemoryStream/FixedMemoryStream owner or next_read_range API exists. The in-process CurlRequest receiver already receives the current borrowed chunk, and the native Streams value queue is not a contiguous byte-storage abstraction. A new generic stream API without a matching caller is deferred.

### 06ee7bc532b1 — LibWeb: Skip unstyled descendants in animation updates

**Source:** [06ee7bc532b10082eb7eae4ddf0e941ae69709aa](https://github.com/LadybirdBrowser/ladybird/commit/06ee7bc532b10082eb7eae4ddf0e941ae69709aa). **Disposition:** Translated. **Review depth:** Full production diff.

**Native evidence:** css/style_computer.v: recompute_inherited_style_for_animated_descendants and recompute_inherited_style_with_invalidation.

The animation inheritance traversal skips unstyled descendants before calling inherited refresh, including its full-cascade fallback paths. Native retained computed-property presence replaces upstream's persistent cascaded-property presence check.

### 51aae8b3b09e — LibGfx: Allow creation of ImmutableBitmaps from const Bitmaps

**Source:** [51aae8b3b09e9184187c53e42ba797ad6729c122](https://github.com/LadybirdBrowser/ladybird/commit/51aae8b3b09e9184187c53e42ba797ad6729c122). **Disposition:** Deferred. **Review depth:** Full production diff.

**Native evidence:** painting/image_paintable.v and painting/video_paintable.v: native image painting owners; no matching SkBitmap const-reference ownership API.

This is a C++ const-reference/SkBitmap ownership migration. Vox's immutable image resources and native painting model do not share that Skia API.

### a2bd655b1a0f — LibWeb: Use CSSPixelFraction to calculate painted image sizes

**Source:** [a2bd655b1a0fd5a0fdcdf7cef9a7c9ca6cabe413](https://github.com/LadybirdBrowser/ladybird/commit/a2bd655b1a0fd5a0fdcdf7cef9a7c9ca6cabe413). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** painting/replaced_element_common.v: get_replaced_box_painting_rect and chromium_object_fit_size.

Shared replaced-element painting already rejects empty sizes and preserves native CSS-pixel geometry, with newer Chromium integer ratio sizing. The ordinary path still uses f64 ratio/scale arithmetic rather than an exact CSSPixelFraction migration.

### b20312efd43c — LibWeb: Factor out replaced element sizing to its own file

**Source:** [b20312efd43c6e4625383fd90e5ffa9cbfff40d3](https://github.com/LadybirdBrowser/ladybird/commit/b20312efd43c6e4625383fd90e5ffa9cbfff40d3). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** painting/replaced_element_common.v; painting/image_paintable.v; painting/video_paintable.v.

Image and video paintables share replaced-element object-fit/object-position helpers; the helper extraction is already native.

### 04cc5bced9b9 — LibWeb: Update video elements' natural dimensions during playback

**Source:** [04cc5bced9b90e8cdc2e19fb1799067a29392938](https://github.com/LadybirdBrowser/ladybird/commit/04cc5bced9b90e8cdc2e19fb1799067a29392938). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/media_elements.v: intrinsic/natural dimensions and poster publication; html/html_media_element.v: ready/paused/poster/time/track/frame/forget update hooks; html/media_tracks.v: list notifications; layout/special_boxes.v: VideoBox natural size; layout/video_paint_facts.v and painting/video_paintable.v: source-size fallback.

Separate resource/represented element dimensions already drive resize events, poster/frame switches, layout invalidation, selected-track/frame updates and clearing. Layout/paint use correct sizes, including intrinsic fallback without a current frame.

### 938c254d6fd7 — LibWeb: Remove VideoTrack's list reference when it is removed from it

**Source:** [938c254d6fd75a29289502ad35c379f648ab3b95](https://github.com/LadybirdBrowser/ladybird/commit/938c254d6fd75a29289502ad35c379f648ab3b95). **Disposition:** Translated. **Review depth:** Full production diff.

**Native evidence:** html/media_tracks.v: VideoTrackList.remove_all_tracks and VideoTrack.set_selected; html/html_media_element.v: forget_media_resource_specific_tracks resets playback before removal and clears selected track afterwards; add_video_track captures the original list for queued change.

Detach removed VideoTrack from its list before clearing selectedness, preventing callbacks/events on its former list during bulk removal. The queued-change capture source hunk was already covered.

### 2420e87be98e — LibWeb: Simplify video element's first poster representation condition

**Source:** [2420e87be98ee42641fe2b2389830633b08391ad](https://github.com/LadybirdBrowser/ladybird/commit/2420e87be98ee42641fe2b2389830633b08391ad). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/media_elements.v: HTMLVideoElementModel.current_representation.

Video representation already checks HAVE_NOTHING or an empty video-track list without redundant HAVE_METADATA comparison.

### f3d3c1f421cc — LibWeb: Don't clear video posters before the fetch and decode complete

**Source:** [f3d3c1f421ccf2da58266af3d3d069e52310923a](https://github.com/LadybirdBrowser/ladybird/commit/f3d3c1f421ccf2da58266af3d3d069e52310923a). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** html/media_elements.v: determine_element_poster_frame, generation checks, complete-body/decode callbacks and cleanup.

Poster fetch/decode already retains old frame until completion with generation guards, then finalizes controller/delayer; absent/invalid/failing requests clear. Source weak-GC capture has no equivalent native ownership, so full lifetime parity is not claimed.

### 08faa83340f9 — LibMedia+LibWeb: Add an initial Starting state to PlaybackManager

**Source:** [08faa83340f90130ca91a6bf307125802a8989fb](https://github.com/LadybirdBrowser/ladybird/commit/08faa83340f90130ca91a6bf307125802a8989fb). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** html/html_media_element.v: start hook, on_metadata_parsed, update_ready_state and playback_has_future_data_; media/playback.v: native decoder metadata/status/frame polling.

HTML already starts playback hook after track selections, but ready-state input remains future-data boolean/host status. No LibMedia Starting owner or explicit None data state exists; first-frame guarantee needs platform playback boundary.

### e1e752cc28aa — LibMedia+LibWeb: Indicate playback states' available data with an enum

**Source:** [e1e752cc28aaf012bd41617594b4dbbdd04fe57b](https://github.com/LadybirdBrowser/ladybird/commit/e1e752cc28aaf012bd41617594b4dbbdd04fe57b). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** html/html_media_element.v: update_ready_state buffered ranges/boolean; media/playback.v: native buffering status supplies on_playback_manager_state_change.

Current/future decisions are represented by native playback_has_future_data_ with host callbacks. Source state-handler enum migration has no class graph counterpart; enum alone cannot establish later None/Starting behavior.

### 9494f4e8c5c7 — LibWeb: Relayout video elements when setting the initial size

**Source:** [9494f4e8c5c7930d3de7f51db2c3eb9d45a53ba6](https://github.com/LadybirdBrowser/ladybird/commit/9494f4e8c5c7930d3de7f51db2c3eb9d45a53ba6). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/html_media_element.v: add_video_track/set_selected_video_track; html/media_elements.v: set_intrinsic_video_dimensions -&gt; update_natural_dimensions -&gt; html_video_element_natural_dimensions_changed.

Newer natural-dimension tracking already invalidates layout when initial selected-track metadata changes element dimensions.

### 29d966751184 — LibWeb: Always close remote media resource streams on a request error

**Source:** [29d9667511846e3f7a6b47520129b94315a3bdb9](https://github.com/LadybirdBrowser/ladybird/commit/29d9667511846e3f7a6b47520129b94315a3bdb9). **Disposition:** Deferred. **Review depth:** Full production diff.

**Native evidence:** html/html_media_element.v: MediaResourceResponse, load_remote_resource and interrupted-fetch steps; no source stream-close owner.

Native media fetch returns buffered MediaResourceResponse and has no matching asynchronous remote stream to close on failure. Requires transport owner migration.

### e5d615cb11cf — LibWeb: Implement autofocus candidate processing

**Source:** [e5d615cb11cfdcdbcc6094135c3f9fcb6078250b](https://github.com/LadybirdBrowser/ladybird/commit/e5d615cb11cfdcdbcc6094135c3f9fcb6078250b). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** dom/document.v: take_autofocus_candidate_to_focus; dom/element.v: inserted candidate registration with sandbox/allow-focus; html/event_loop.v: focus flush before resize steps invokes FocusManager.

Autofocus already handles processed/focus/target state, active top navigable, style blocking and ancestor target filters, connected focusability and rendering-loop flushing.

### baefb51902b0 — LibWeb: Add Media Capture and Stream APIs

**Source:** [baefb51902b02625bacc4b1c399413e9e469b6f7](https://github.com/LadybirdBrowser/ladybird/commit/baefb51902b02625bacc4b1c399413e9e469b6f7). **Disposition:** Existing partial. **Review depth:** Message/native-owner.

**Native evidence:** mediacapture/media_capture.v: MediaCaptureEnvironment, enumeration/get-user-media queues, run_get_user_media_task, capture hooks and stream membership. Source message and native owners only.

MediaStream/tracks, MediaDevices promise/constraint and injected environment owners exist. Platform device cache, permission and capture integration remain explicit host boundaries; no full API/platform parity claim.

### d388502a3a67 — LibWeb: Add placeholders for mic/camera perms

**Source:** [d388502a3a670b57ad157ea749d93811aa7c364f](https://github.com/LadybirdBrowser/ladybird/commit/d388502a3a670b57ad157ea749d93811aa7c364f). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** dom/document.v: PolicyControlledFeature variants and is_allowed_to_use_feature cases.

Camera/microphone feature placeholders already exist and return true, matching this source placeholder only; no complete permissions-policy claim.

### 67e3b2d44611 — LibWeb: Recompute inherited style even if there is no layout node

**Source:** [67e3b2d44611a56ee9b3da5ed6fa206aa894f158](https://github.com/LadybirdBrowser/ladybird/commit/67e3b2d44611a56ee9b3da5ed6fa206aa894f158). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/style_computer.v: recompute_inherited_style_with_invalidation; dom/element.v: recompute_inherited_style bridge.

Inherited computed values are refreshed even without a layout node, with layout application conditional at the end.

### df34c626d8a7 — AK: Avoid UAF for consecutive `SinglyLinkedList` removals

**Source:** [df34c626d8a75472d83612879272a6e83e1d19d1](https://github.com/LadybirdBrowser/ladybird/commit/df34c626d8a75472d83612879272a6e83e1d19d1). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `AK/SinglyLinkedList.h`.

**Inspected native paths:** `streams/queue.v`; `streams/readable_byte.v`; `libjs/vm.v`.

The complete SinglyLinkedList removal patch was reviewed. Native Streams queues remove only the head and do not expose a returned middle-removal iterator with previous-node state. Native LibJS supplies the FinalizationRegistry cleanup-job interface/queue, but no corresponding record-list remove_by_token/unregister owner was found. The specific AK iterator lifetime and full FinalizationRegistry record-owner translation remain deferred; existing head removal does not share the dangling-previous-link defect.

### 75ae9abe7a01 — LibGfx: Re-enable tech(variations) font support

**Source:** [75ae9abe7a0197eb2d79a7e46c72cdadbbe4ba53](https://github.com/LadybirdBrowser/ladybird/commit/75ae9abe7a0197eb2d79a7e46c72cdadbbe4ba53). **Disposition:** Translated. **Review depth:** Full production diff.

**Native evidence:** css/font_face_values.v: font_tech_is_supported, PlatformFont.font_for_rendering; css/parser_value_logic.v: parse_font_tech; platform/variable_font.v: source_variations; platform/harfbuzz.c.v: scaled_harfbuzz_font_with_tracking.

Enable tech(variations) capability reporting so accepted sources and supports queries reach existing variable-font shaping. No new runtime rendering result or complete descriptor parity claimed.

### 7685a5e14afd — LibRegex: Inline \w and \d ranges in legacy positive char classes

**Source:** [7685a5e14afdde450f5e49586646e583ce9cb4ec](https://github.com/LadybirdBrowser/ladybird/commit/7685a5e14afdde450f5e49586646e583ce9cb4ec). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibRegex/Rust/src/compiler.rs`.

**Inspected native paths:** `libjs/regex_compile_class.v`; `libjs/regex_compile_simple.v`; `libjs/regex_character_class.v`.

Legacy digit/word classes already inline ASCII ranges, with Unicode/Unicode-sets and ignore-case complement guards; simple classes emit one sorted CharClass instruction.

### 8c4870f207b6 — RequestServer: Disable curl socket notifiers when no longer needed

**Source:** [8c4870f207b6576fccf82eaed40dd955eb6b129e](https://github.com/LadybirdBrowser/ladybird/commit/8c4870f207b6576fccf82eaed40dd955eb6b129e). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Services/RequestServer/ConnectionFromClient.cpp`.

**Inspected native paths:** `requestserver/curl_connection.v`; `requestserver/curl_bridge.h`.

The full socket-notifier source patch and native callback/platform adapters were reviewed. curl_socket_callback recomputes the complete IN/OUT interest mask on every callback and calls vox_curl_socket_set_enabled. The macOS bridge suspends each absent direction and masks pending events; the Linux bridge destroys the old source and recreates it only for the requested mask. Removed sockets also drop their stored flags. Native behavior already addresses stale direction notifications.

### 6171cb7bbf8d — LibWeb: Override HTMLFormElement::is_supported_property_name()

**Source:** [6171cb7bbf8d9c5c23c4bb87e54896d5cd3141aa](https://github.com/LadybirdBrowser/ladybird/commit/6171cb7bbf8d9c5c23c4bb87e54896d5cd3141aa). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/html_form_element.v: is_supported_property_name.

Form membership already scans associated element IDs/names and past names directly without building/sorting supported names.

### e63af74dda21 — LibWeb: Use tree order in HTMLFormElement::supported_property_names()

**Source:** [e63af74dda214b5148c1be60df488e0d2f74bad6](https://github.com/LadybirdBrowser/ladybird/commit/e63af74dda214b5148c1be60df488e0d2f74bad6). **Disposition:** Translated. **Review depth:** Full production diff.

**Native evidence:** html/html_form_element.v: form_supported_name_less_than; dom/collections_ranges.v: Node.is_preceding; dom/node.v: compare_document_position/next_in_pre_order. Full upstream TreeNode.h is_before helper read (blob d5a4fc4c483d6be059c5311e8e46195a56cb0).

Inline the upstream preorder identity walk in the form supported-name comparator, avoiding compare_document_position ancestor arrays and attribute handling. Preserve same-element source/age ordering. No measured speedup claim.

### bf414f5d8f80 — LibWeb: Simplify result in HTMLFormElement::supported_property_names()

**Source:** [bf414f5d8f80370133605f7bccdaf77e5732511c](https://github.com/LadybirdBrowser/ladybird/commit/bf414f5d8f80370133605f7bccdaf77e5732511c). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/html_form_element.v: supported_property_names.

Native supported names already use the final string array; no intermediate hash-table-values copy remains.

### 51758f3022bb — LibJS: Make bytecode register allocator O(1)

**Source:** [51758f3022bb07052fe953db813331e794f5d629](https://github.com/LadybirdBrowser/ladybird/commit/51758f3022bb07052fe953db813331e794f5d629). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibJS/Rust/src/bytecode/generator.rs`.

**Inspected native paths:** `libjs/bytecode_generator.v`.

Native temporary allocation is a constant-time register-count increment with existing statement-range reuse. There is no minimum-number free-pool scan. Rust ScopedOperand ownership migration is not claimed.

### 7a5b1d9de17c — LibWeb: Delay generic :has() sibling scans until sibling roots

**Source:** [7a5b1d9de17ccf81deec57b8ca8a5d611aa43b5f](https://github.com/LadybirdBrowser/ladybird/commit/7a5b1d9de17ccf81deec57b8ca8a5d611aa43b5f). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/selectors.v: matches_relative_selector and part selector handling; css/style_scope_cache.v: invalidate_style_of_elements_affected_by_has.

Native relative-selector traversal marks sibling roots and generic invalidation delays sibling scans accordingly; part-bearing selector handling preserves retargeting semantics.

### 85ff13870f54 — LibWeb: Stop :has() invalidation walk when out of :has() scope

**Source:** [85ff13870f544dc3f6d8ff23742b0060fe5e6010](https://github.com/LadybirdBrowser/ladybird/commit/85ff13870f544dc3f6d8ff23742b0060fe5e6010). **Disposition:** Already covered. **Review depth:** Selected production patches.

**Native evidence:** css/selectors.v: inside_has_argument_match markers; css/style_scope_cache.v: has_scope_ancestors; dom/node.v: child-list invalidation scheduling.

Selected scope-marker and invalidation-walk changes are present: ancestor walking stops outside observed has scope and DOM child-list scheduling starts from the parent.

### 029b4998e538 — LibWeb: Skip useless sibling scans in generic :has() walks

**Source:** [029b4998e538572eeb89ad4c407f3ef7b9172e06](https://github.com/LadybirdBrowser/ladybird/commit/029b4998e538572eeb89ad4c407f3ef7b9172e06). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/style_scope_cache.v: selector insights and should_scan_ancestor_siblings; dom/node.v: scope bridge.

Style-scope selector insights record whether has relatives contain sibling combinators, and the generic walk skips sibling scans when none exist.

### 55ebd8a58982 — LibWeb: Ignore invalidation rule order when merging plans

**Source:** [55ebd8a58982e603dbe2cde45f1e505bd0776266](https://github.com/LadybirdBrowser/ladybird/commit/55ebd8a58982e603dbe2cde45f1e505bd0776266). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/invalidation_plan_union.v: InvalidationRuleMatches and invalidation_plans_equal.

Plan equality ignores rule order while distinguishing duplicate entries, with a word-sized match bitmap and overflow storage.

### 04fd26a02bb3 — LibWeb: Fast-path simple descendant compound :has()

**Source:** [04fd26a02bb3bb810a13a3e32c94c21cd0f0d145](https://github.com/LadybirdBrowser/ladybird/commit/04fd26a02bb3bb810a13a3e32c94c21cd0f0d145). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/selectors.v: static_has_descendant_compound dispatch; css/static_has_descendants.v: static_has_descendant_compound and has_static_matching_descendant.

The native static has descendant compound path handles supported simple compounds and retains the general relative-selector fallback and metadata collection.

### b20bbbc6b3e3 — LibWeb: Fast-path simple child-tag :has() matching

**Source:** [b20bbbc6b3e37bff7710410fc7f8561a09c6382e](https://github.com/LadybirdBrowser/ladybird/commit/b20bbbc6b3e37bff7710410fc7f8561a09c6382e). **Disposition:** Deferred. **Review depth:** Full production diff.

**Native evidence:** css/selectors.v: matches_relative_selector immediate_child branch; css/static_has_descendants.v: static_has_descendant_compound requires a descendant combinator.

The native immediate-child relative selector branch retains the general matcher and recursion. Its simple direct-child tag specialization is not implemented; the existing static compound fast path only accepts the descendant combinator. Correct behavior is retained without this performance specialization.

### 97e2b0500428 — LibWeb: Merge equivalent style invalidation plans

**Source:** [97e2b05004285ccbaeff0a6cf08e49dc2c0a7fd4](https://github.com/LadybirdBrowser/ladybird/commit/97e2b05004285ccbaeff0a6cf08e49dc2c0a7fd4). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/invalidation_plan_union.v; dom/shadow_mutation_misc.v: add_pending_invalidation and apply_invalidation_plan.

Native CSS invalidation sets/plans compare structurally and union matching payloads; DOM pending/active descendant invalidations reject duplicate value records. Newer unordered comparison and storage ownership remain intact.

### e5d4c5cce8f6 — LibJS: Check TDZ state in asm environment calls

**Source:** [e5d4c5cce8f64b2b39de9583d43f2a4257fa4e49](https://github.com/LadybirdBrowser/ladybird/commit/e5d4c5cce8f64b2b39de9583d43f2a4257fa4e49). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibJS/Bytecode/AsmInterpreter/asmint.asm`.

**Inspected native paths:** `libjs/native_dynamic_dispatch.v`; `libjs/binding_hints.v`; `libjs/declarative_environment.v`; `libjs/native_binding_read.v`.

Cached callee reads call get_binding_value_direct, which checks initialized and throws ReferenceError. Direct native binding reads also reject uninitialized bindings before reading values.

### d8aee7f1e6d5 — LibJS: Refresh TypedArray cached data pointers on shared memory grow

**Source:** [d8aee7f1e6d59b958833425067086defa00b7f4c](https://github.com/LadybirdBrowser/ladybird/commit/d8aee7f1e6d59b958833425067086defa00b7f4c). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibJS/Runtime/ArrayBuffer.cpp`; `Libraries/LibJS/Runtime/ArrayBuffer.h`; `Libraries/LibWeb/WebAssembly/Memory.cpp`.

**Inspected native paths:** `libjs/typed_array.v`; `webassembly/memory.v`.

Native typed arrays retain the viewed buffer and offset, not the upstream cached raw m_data pointer. Reads/writes check and access the live buffer; WebAssembly refresh increments generation and refreshes buffer objects. No new shared-memory runtime result.

### d629cc379a8e — LibWeb: Cache parsed selectors in Element.matches() and .closest()

**Source:** [d629cc379a8eb55234e5d45424f82acb32ebf512](https://github.com/LadybirdBrowser/ladybird/commit/d629cc379a8eb55234e5d45424f82acb32ebf512). **Disposition:** Translated. **Review depth:** Full production diff.

**Native evidence:** dom/document.v: selector_query_for and bounded retained storage; dom/element.v: matches/closest; css/dom_query.v: DocumentSelectorQueryState.parse/query_plan and dom_selector_query_matches_checked, recursive named-namespace plan flag.

Reuse retained Document selector wrappers in closest/fallback matches; keep checked CSS matcher fast path and apply shared named-namespace rejection. Native CSS AST/query plans were already cached: scope is removing repeated opaque DOM wrapper parsing/allocation. Preserve newer 2048-entry bound and closest optional-return error contract. No IDL/runtime or measured performance parity claim.

### 706011bd9bea — LibWeb: Respect image response MIME type over .svg URL suffix

**Source:** [706011bd9beaa4b39e9115d71161366257847a70](https://github.com/LadybirdBrowser/ladybird/commit/706011bd9beaa4b39e9115d71161366257847a70). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/shared_resource_request.v: shared_resource_effective_image_mime_type and handle_successful_fetch.

SVG filename suffix only supplies MIME when the response MIME is empty, preserving explicit non-SVG response types.

### 1af8cc471df3 — LibWeb: Validate JWK key pair consistency for OKP importKey

**Source:** [1af8cc471df388b9713969d3e5fd8e252ae88a20](https://github.com/LadybirdBrowser/ladybird/commit/1af8cc471df388b9713969d3e5fd8e252ae88a20). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibWeb/Crypto/CryptoAlgorithms.cpp`.

**Inspected native paths:** `webcrypto/ed25519.v`; `webcrypto/ed448.v`; `webcrypto/exchange_curves.v`; `webcrypto/native_edwards.c.v`.

The complete four-curve JWK consistency patch and native import owners were reviewed. import_ed25519_jwk, import_ed448_jwk and import_exchange_jwk decode x and d, derive the public key from the private bytes via native_edwards_public, and reject mismatches with DataError before constructing the private CryptoKey. This covers Ed25519, Ed448, X25519 and X448 at the existing native crypto boundary; no new crypto-runtime result is claimed.

### 32af84b698fe — LibWeb: Validate JWK key length for OKP importKey

**Source:** [32af84b698fe729a714ed0976d82fd8b03de691d](https://github.com/LadybirdBrowser/ladybird/commit/32af84b698fe729a714ed0976d82fd8b03de691d). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibWeb/Crypto/CryptoAlgorithms.cpp`.

**Inspected native paths:** `webcrypto/ed25519.v`; `webcrypto/ed448.v`; `webcrypto/exchange_curves.v`; `webcrypto/native_edwards.c.v`.

The complete JWK key-length patch was reviewed. Both x and d are decoded and length checked in each native import owner: 32 bytes for Ed25519/X25519, 57 for Ed448 and 56 for X448 through exchange_key_size. Public-only JWK imports use the same x validation; malformed base64 errors propagate before key construction.

### 00e9396cfe1d — LibWeb: Fix Ed448 raw key length check in importKey

**Source:** [00e9396cfe1dadb24ba6464a45ba7e311e2f6d2b](https://github.com/LadybirdBrowser/ladybird/commit/00e9396cfe1dadb24ba6464a45ba7e311e2f6d2b). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibWeb/Crypto/CryptoAlgorithms.cpp`.

**Inspected native paths:** `webcrypto/ed448.v`.

The complete Ed448 raw-key-size correction was reviewed. import_ed448_key's raw branch already requires exactly 57 bytes (456 bits) and rejects 56-byte values, matching the corrected upstream check.

### 1c5907d87fbc — LibWeb: Correct initiator origin logic for new top level traversables

**Source:** [1c5907d87fbc9e53eb6ec23a2ee3d78479da0e73](https://github.com/LadybirdBrowser/ladybird/commit/1c5907d87fbc9e53eb6ec23a2ee3d78479da0e73). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** html/traversable_navigable.v: create_a_new_top_level_traversable(target_name) and initial document state.

Native top-level creation has no opener parameter and defaults initiator origin to none. No-opener subset is covered, but opener-origin case lacks caller/owner graph.

### 10ce84793154 — LibJS+LibUnicode: Use LibUnicode as appropriate for lexing JavaScript

**Source:** [10ce847931549b91d9a7fc8085a43b9403bf0b8d](https://github.com/LadybirdBrowser/ladybird/commit/10ce847931549b91d9a7fc8085a43b9403bf0b8d). **Disposition:** Already covered. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Cargo.lock`; `Libraries/LibJS/Rust/Cargo.toml`; `Libraries/LibJS/Rust/src/lexer.rs`; `Libraries/LibUnicode/CharacterTypes.cpp`; `Libraries/LibUnicode/Rust/src/character_types.rs`.

**Inspected native paths:** `libjs/lexer.v`; `libjs/unicode_properties.v`.

Identifier helpers already query vunicode ID_Start/ID_Continue rather than XID properties, with ECMAScript dollar/underscore/joiner handling. Whitespace explicitly covers the required separator set with separate line handling. Rust FFI plumbing is not a native gap.

### 94b29821a147 — LibWeb/HTML: Remove duplicate area tag in XMLSerializer

**Source:** [94b29821a1477744dab9b4d75c85283f245e3058](https://github.com/LadybirdBrowser/ladybird/commit/94b29821a1477744dab9b4d75c85283f245e3058). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/xml_serializer.v: xml_void_elements and serializer lookup.

XML serializer void-element table already contains area only once.

### 14dc9e8ca2ce — LibHTTP: Short-circuit CacheIndex eviction when under its size limit

**Source:** [14dc9e8ca2cefe79243933a1d9a4483cdbfe06af](https://github.com/LadybirdBrowser/ladybird/commit/14dc9e8ca2cefe79243933a1d9a4483cdbfe06af). **Disposition:** Deferred. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibHTTP/Cache/CacheIndex.cpp`; `Libraries/LibHTTP/Cache/CacheIndex.h`.

**Inspected native paths:** `http/cache.v`; `requestserver/response_cache.v`; `compact/content_cache.v`.

SQL CacheIndex total-size, DELETE RETURNING and eviction bookkeeping lack a matching native row/loaded-entry owner. Native HTTP owns policy and requestserver exposes an embedding cache provider; the browser content cache is distinct.

### d8b28a68cc69 — LibHTTP: Replace loaded cache entries in CacheIndex

**Source:** [d8b28a68cc699b0d77602307154df3680bbf244d](https://github.com/LadybirdBrowser/ladybird/commit/d8b28a68cc699b0d77602307154df3680bbf244d). **Disposition:** Deferred. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `Libraries/LibHTTP/Cache/CacheIndex.cpp`.

**Inspected native paths:** `http/cache.v`; `requestserver/response_cache.v`; `compact/content_cache.v`.

Replacing loaded vary-key Entries alongside SQL INSERT OR REPLACE requires a CacheIndex plus m_entries vector that native caching does not have.

### 5d965d6d3762 — LibWeb/CSS: Simplify parse_as_pseudo_element_selector()

**Source:** [5d965d6d3762570444bf2aaac21b8632a9277af7](https://github.com/LadybirdBrowser/ladybird/commit/5d965d6d3762570444bf2aaac21b8632a9277af7). **Disposition:** Deferred. **Review depth:** Full production diff.

**Native evidence:** css/selectors.v: parse_pseudo_element_selector and simple selector parsing.

Native selector parsing uses its own string/simple-selector owner; no matching public parse_as_pseudo_element_selector API exists for the upstream refactor. A dedicated native parser entrypoint would require caller mapping rather than a direct mechanical patch.

### f4372de6e81a — LibWeb/DOM: Collapse ranges before DOM mutations

**Source:** [f4372de6e81a87925066d4d1cb01759e0ada5c2c](https://github.com/LadybirdBrowser/ladybird/commit/f4372de6e81a87925066d4d1cb01759e0ada5c2c). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** dom/collections_ranges.v: Range.extract and Range.delete_contents call set_start/set_end at new boundary before replace_data/remove operations.

Extraction and deletion already collapse the live Range before mutations, retaining original endpoints and contained-node snapshots.

### 8233200bc39f — LibWeb: Chain wheel scrolling past iframe limits

**Source:** [8233200bc39fca88f67852d0b1cd201622bae9ee](https://github.com/LadybirdBrowser/ladybird/commit/8233200bc39fca88f67852d0b1cd201622bae9ee). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** compact/internals_wheel.v: nested hit testing, delta/overscroll and navigable.container; scroll/wheel_input.v: containing-block/viewport and before-after scroll comparison; page/event_entry_points.v: dispatch_event_to_nested_navigable placeholder; page/event_handler.v: cancellation/accepted handling.

Compact wheel internals already traverse iframe containers and compare actual scrolling; browser default scrolling returns accepted if no progress. Live nested dispatcher remains a placeholder, so full nested EventHandler routing is deferred.

### bc01fc328060 — LibWeb: Use pre-cached specificity when sorting matching CSS rules

**Source:** [bc01fc32806057426afcd34fc4751ed7ded87001](https://github.com/LadybirdBrowser/ladybird/commit/bc01fc32806057426afcd34fc4751ed7ded87001). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/style_scope_cache.v: matching_rule_less_than and sort_matching_rules.

Matching-rule sorting reads each rule's stored specificity; newer scope proximity ordering remains intact.

### 294a0efe2a18 — LibWeb: Mark ellipsized fragments as hidden rather than removing them

**Source:** [294a0efe2a18714b08e51f01a12c8836935b6428](https://github.com/LadybirdBrowser/ladybird/commit/294a0efe2a18714b08e51f01a12c8836935b6428). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** layout/inline_formatting_context.v: ellipsis paths; layout/line_box.v: is_fully_truncated; layout/line_box_equality.v.

Ellipsis marks later fragments fully truncated rather than deleting them, retaining stable fragment indices and hiding them in downstream layout/paint handling.

### 8caca053a3b9 — LibWeb: Avoid IntersectionObserver registration lookups

**Source:** [8caca053a3b9252ad29c8ca96364641b7ed18ca9](https://github.com/LadybirdBrowser/ladybird/commit/8caca053a3b9252ad29c8ca96364641b7ed18ca9). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** intersectionobserver/intersection_observer.v: ObservationTarget previous threshold/intersection state, observe/unobserve/disconnect, DOM observation bridge snapshots and indexed update_target_state.

Observation state already resides per target; bridge updates by index rather than target-state search. Bridge snapshots remain, so no full allocation/performance equivalence claim.

### 9694134f3201 — LibWeb: Stop emitting custom element reactions in attribute getters

**Source:** [9694134f3201a09c9d7021f4520396c2bd148dd2](https://github.com/LadybirdBrowser/ladybird/commit/9694134f3201a09c9d7021f4520396c2bd148dd2). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** dom/element.v: get_attribute/get_attribute_ns; browserjs/attribute_value_query.v: host getter; compact/attribute_value_query.v: attribute_value settles reactions; compact/mutation_boundary.v: settlement invokes pending reactions and replays reentrant writes.

Native storage getters do not create CEReactions stack frames and source C++ bindings generator is unused. Compact direct reads do settle pending reactions for mutation synchronization; broad getter parity requires separate boundary review. No unsafe settlement removal made.

### 3844edaaedca — AK: Avoid overflow in Duration::to_time_units() with fraction near 1

**Source:** [3844edaaedcaa0260e7c07d9c0f0a00580df8e79](https://github.com/LadybirdBrowser/ladybird/commit/3844edaaedcaa0260e7c07d9c0f0a00580df8e79). **Disposition:** Deferred. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `AK/Time.cpp`.

**Inspected native paths:** `platform/timer.v`; `html/time_ranges.v`; `animations/time_value.v`.

The complete to_time_units overflow fix was reviewed. A native-source search found no AK::Duration rational numerator/denominator conversion owner or equivalent to_time_units operation. Existing platform timers, HTML time ranges and animation times use different time representations. Porting only the arithmetic into an unused utility would not repair an existing native caller, so this source is deferred.

### affbe61da083 — AK: Simplify Duration::from_time_units and handle remainder overflow

**Source:** [affbe61da08342a53259da80da5ba1552a90b45a](https://github.com/LadybirdBrowser/ladybird/commit/affbe61da08342a53259da80da5ba1552a90b45a). **Disposition:** Deferred. **Review depth:** Full production diff.

**Reviewed upstream production paths:** `AK/Time.cpp`.

**Inspected native paths:** `platform/timer.v`; `html/time_ranges.v`; `animations/time_value.v`.

The complete from_time_units change was reviewed, including overflow saturation, negative-remainder normalization and nanosecond rounding. No native AK::Duration rational time-unit conversion owner or from_time_units caller was found. Existing timer/media/animation time representations require a separate mapping before this source can be translated.

### 2b470983015f — LibWeb/CSS: Un-deprecate TokenStream::peek_token()

**Source:** [2b470983015f5661e19c550803b383544ef60624](https://github.com/LadybirdBrowser/ladybird/commit/2b470983015f5661e19c550803b383544ef60624). **Disposition:** Deferred. **Review depth:** Full production diff.

**Native evidence:** css/parser_core.v; css/parser_value_logic.v.

C++ TokenStream deprecation/signature cleanup does not map directly to the native ParserTokenStream/ComponentValueStream APIs; preserve native cursor ownership.

### f93882961985 — LibWeb/CSS: Remove a couple of deprecated TokenStream methods

**Source:** [f93882961985c5af91f16aeeffe7ca0d88a2d2ed](https://github.com/LadybirdBrowser/ladybird/commit/f93882961985c5af91f16aeeffe7ca0d88a2d2ed). **Disposition:** Deferred. **Review depth:** Full production diff.

**Native evidence:** css/parser_core.v and css/parser_rules_selectors.v.

Removal of C++ current-token/reconsume APIs is a parser API cleanup; native stream methods/callers remain independently owned.

### 3342d880e81d — LibWeb/CSS: Use a transaction for simple comma-separated list parsing

**Source:** [3342d880e81d0931e7fb6302d072ef9ab229edea](https://github.com/LadybirdBrowser/ladybird/commit/3342d880e81d0931e7fb6302d072ef9ab229edea). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/parser_value_logic.v: parse_simple_comma_separated_value_list.

Simple comma-separated property lists parse a cloned stream and publish token advancement only on success.

### 354a20217cb6 — LibWeb: Handle null active document in destroy_the_child_navigable

**Source:** [354a20217cb61db6cd2510f2cde19ffb5702fef2](https://github.com/LadybirdBrowser/ladybird/commit/354a20217cb61db6cd2510f2cde19ffb5702fef2). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** html/embedded_content_elements.v: NavigableContainerModel.destroy_the_child_navigable and parse-end cleanup; html/child_navigable.v creation owner.

Child teardown guards none and clears child/load-delay state without dereferencing absent active document. Upstream asynchronous destruction graph is not fully represented, so no full teardown equivalence claim.

### 4575d23b1e90 — LibGfx: Preserve out-of-range components in HSL to sRGB conversion

**Source:** [4575d23b1e905b140d8097937292fbe9e03a81cc](https://github.com/LadybirdBrowser/ladybird/commit/4575d23b1e905b140d8097937292fbe9e03a81cc). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/color_interpolation.v: ci_hsl_to_srgb; css/value_type_color.v: Color.from_hsla.

Low-level interpolation HSL-to-sRGB conversion preserves out-of-range saturation/lightness; the concrete 8-bit Color constructor clamps those inputs.

### 176e1a5a7c4f — LibWeb: Don't clamp LCH/OKLCH chroma max value during serialization

**Source:** [176e1a5a7c4f3417daacf1ab2150945ae43c8a14](https://github.com/LadybirdBrowser/ladybird/commit/176e1a5a7c4f3417daacf1ab2150945ae43c8a14). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/image_color_values.v: LCHColorStyleValue.serialize and OKLCHColorStyleValue.serialize.

LCH/OKLCH serialization clamps chroma only at zero and imposes no maximum.

### 49fa4d702d48 — LibWeb: Apply `color-mix()` alpha multiplier in the absolutized path

**Source:** [49fa4d702d4823a800757db795da5d19e7b8b180](https://github.com/LadybirdBrowser/ladybird/commit/49fa4d702d4823a800757db795da5d19e7b8b180). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/image_color_values.v: ColorMixStyleValue.to_color and absolutized.

Both direct and computed color-mix paths multiply interpolated component alpha before constructing the resulting style value.

### 094acbdcf1f9 — LibWeb: Default `color-mix()` interpolation method to Oklab

**Source:** [094acbdcf1f9afaaffc0d7433cf8a0beeb64bc00](https://github.com/LadybirdBrowser/ladybird/commit/094acbdcf1f9afaaffc0d7433cf8a0beeb64bc00). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/image_color_values.v: ColorMixStyleValue.to_color and absolutized.

Both color-mix paths explicitly default omitted interpolation space to Oklab.

### e330d5b9aba6 — LibWeb: Make Node::is_connected() O(1) via a cached flag

**Source:** [e330d5b9aba62d335b296489dfd987fcb20d1427](https://github.com/LadybirdBrowser/ladybird/commit/e330d5b9aba62d335b296489dfd987fcb20d1427). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** dom/node.v: is_connected, inserted/removed flags; dom/element.v: set_shadow_root and insertion/removal callbacks update connectivity before style-related callbacks.

Connectivity is already cached and refreshed on insertion/removal/shadow-root changes. Preserve newer temporary document-fragment handling.

### 83e0122d119b — LibWeb: Skip 401 retry for non-credential-based auth schemes

**Source:** [83e0122d119bdcad1e7596feb99aebbb4d18f551](https://github.com/LadybirdBrowser/ladybird/commit/83e0122d119bdcad1e7596feb99aebbb4d18f551). **Disposition:** Deferred. **Review depth:** Full production diff.

**Native evidence:** Production search for WWW-Authenticate, authentication retries and credential-prompt callbacks found no equivalent fetch owner.

No matching native 401 Basic/Digest credential-prompt/retry owner exists; adding it requires the missing HTTP-authentication flow.

### 4a460b1ddaf5 — LibWeb: Apply calculated vertical-align offsets in LineBuilder

**Source:** [4a460b1ddaf5c435915e0a14a1c3e1a7c8e34391](https://github.com/LadybirdBrowser/ladybird/commit/4a460b1ddaf5c435915e0a14a1c3e1a7c8e34391). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** layout/line_builder.v: update_last_line vertical-align baseline, offset and bottom calculations.

LineBuilder resolves all length-percentage vertical-align values through to_px, including calculated values, using the fragment's line height at offset and bottom calculations.

### 08dbbf24c284 — LibWeb/CSS: Tokenize custom property values when substituting var()

**Source:** [08dbbf24c284613d16b5743dced843919f095d40](https://github.com/LadybirdBrowser/ladybird/commit/08dbbf24c284613d16b5743dced843919f095d40). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/parser_rules_selectors.v: computed_custom_property_tokens_for_substitution.

Custom-property substitution tokenizes typed values and handles guaranteed-invalid values, with separate retained fast paths for already-substituted tokens and typed URL/image values.

### 7f2ff6df4e84 — LibWeb/CSS: Tokenize PercentageStyleValues properly

**Source:** [7f2ff6df4e8454be7e12f451824c1cef7dbb5f80](https://github.com/LadybirdBrowser/ladybird/commit/7f2ff6df4e8454be7e12f451824c1cef7dbb5f80). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/style_values_core.v: DimensionStyleValue.tokenize and reify.

PercentageStyleValue tokenization emits a percentage token; other dimension values emit dimension tokens with their native unit name.

### 8a547a3f3179 — LibWeb: Clear counter style cache when `CSSCounterStyleRule` modified

**Source:** [8a547a3f3179390da843f47bd309cedef20bcf32](https://github.com/LadybirdBrowser/ladybird/commit/8a547a3f3179390da843f47bd309cedef20bcf32). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/counter_values.v: CSSCounterStyleRule setters and clear_caches.

Counter-style setters clear their owning scopes' caches and invalidate style; parent-sheet changes clear both old and new owners.

### a1cc560caa1e — LibWeb: Add `CSSStyleSheet::for_each_owning_style_scope`

**Source:** [a1cc560caa1eecc4588ca68112add2ce7ecca4be](https://github.com/LadybirdBrowser/ladybird/commit/a1cc560caa1eecc4588ca68112add2ce7ecca4be). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/cssom_rules.v: for_each_owning_style_scope; css/counter_values.v: clear_caches.

CSSStyleSheet exposes owning style scopes and counter-cache users consume this abstraction.

### 8d2995c785b8 — LibWeb: Apply correct invalidations when effective counter style changes

**Source:** [8d2995c785b83ae3ff300124baa0ab3ffbcf0277](https://github.com/LadybirdBrowser/ladybird/commit/8d2995c785b83ae3ff300124baa0ab3ffbcf0277). **Disposition:** Already covered. **Review depth:** Selected production patches.

**Native evidence:** css/computed_interpolation.v: content counter_style_dependencies; css/style_computer.v: compute_required_invalidation and counter_style_options_equal.

Selected dependency tracking and invalidation patches have native counterparts for generated content/alt text and list-style types; dependency equality can trigger invalidation despite unchanged property values.

### 8b69e2fc81ff — LibWeb: Simplify `compute_property_invalidation`

**Source:** [8b69e2fc81ff5a8b30bab0e08f5c22d29335ca1b](https://github.com/LadybirdBrowser/ladybird/commit/8b69e2fc81ff5a8b30bab0e08f5c22d29335ca1b). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/computed_interpolation.v: compute_property_invalidation.

The native property invalidation path already exits for equal values and invalidates layout for changed counter properties; no C++ ValueComparingRefPtr type migration applies.

### 2313460ab612 — LibWeb: Make null `content` on `ComputedValues` more explicit

**Source:** [2313460ab612b6d276e5cf66cbcb7e21c6ef0963](https://github.com/LadybirdBrowser/ladybird/commit/2313460ab612b6d276e5cf66cbcb7e21c6ef0963). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/computed_values.v: set_content and computed_content_storage_; css/computed_interpolation.v: ContentData.

Computed content uses optional retained storage, with distinct absent/normal/none states and setter/getter handling.

### 595848b0fa5c — LibWeb: Implement `CounterStyle::equals`

**Source:** [595848b0fa5cc63c5a3a974427e95ef364bbb4ba](https://github.com/LadybirdBrowser/ladybird/commit/595848b0fa5cc63c5a3a974427e95ef364bbb4ba). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/counter_values.v: CounterStyle.equals.

CounterStyle.equals compares name, algorithm, signs, prefix/suffix, range, pad and fallback by value.

### fedd1f8d55f4 — LibWeb: Add method to get style scope from layout node

**Source:** [fedd1f8d55f48de2fb21ef2f0e86a12be1dd2bff](https://github.com/LadybirdBrowser/ladybird/commit/fedd1f8d55f48de2fb21ef2f0e86a12be1dd2bff). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** layout/node.v: NodeWithStyle.style_scope.

Layout style scopes resolve through the actual DOM node, pseudo generator, styled parent or document fallback.

### 8d117725e595 — LibWeb: Add helper method to dereference global tree-scoped references

**Source:** [8d117725e595d60565782830d655ede3d8380441](https://github.com/LadybirdBrowser/ladybird/commit/8d117725e595d60565782830d655ede3d8380441). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/counter_values.v: parent_style_scope_for_global_tree_scoped_reference and build_registered_counter_styles_for_scope.

Native parent-style-scope resolution follows shadow hosts and document-style-sheet scopes, supplying the global tree-scoped lookup used by counter styles.

### 028951bf7d7d — LibWeb: Derive SVG clipPath bounds from descendants' geometry

**Source:** [028951bf7d7dccb2a2e7336dfb08266cd43fc8ad](https://github.com/LadybirdBrowser/ladybird/commit/028951bf7d7dccb2a2e7336dfb08266cd43fc8ad). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** layout/typed_paint_adapter.v: collect_svg_clip_path_components_in, svg_clip_child_transform_to_page and svg_url_clip_path_for_box.

Native clipping already unions visible descendant geometry with transforms and distinguishes absent bounds, but this review does not establish the source's full SVGPathPaintable transformed hit-test owner migration; no replacement of newer native clipping adapters was made.

### af3c72a92a43 — LibGfx: Add BoundingBox::has_no_points for none vs zero-area rect

**Source:** [af3c72a92a435a2db8346d6d3ee783636364b07b](https://github.com/LadybirdBrowser/ladybird/commit/af3c72a92a435a2db8346d6d3ee783636364b07b). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** layout/typed_paint_adapter.v: SVGClipPathCollection and collect_svg_clip_path_components_in.

The native clip-path collection uses a separate has_bounds flag, so a zero-area point rectangle is distinct from no geometry.

### d54305eb06ee — LibWeb/CSS: Ensure at-keyword name is consumed before input_since()

**Source:** [d54305eb06eee191e7ba3b21e5f2a8293a9e7afb](https://github.com/LadybirdBrowser/ladybird/commit/d54305eb06eee191e7ba3b21e5f2a8293a9e7afb). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/parser_core.v: Tokenizer.consume_a_token.

The at-keyword name is consumed into a local before capturing input_since(start_byte_offset).

### 76f0416b7566 — LibWeb: Resolve keywords in basic shape position at compute time

**Source:** [76f0416b756652fc3f48c9583eeb1e105c4647ea](https://github.com/LadybirdBrowser/ladybird/commit/76f0416b756652fc3f48c9583eeb1e105c4647ea). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** css/parser_value_logic.v: basic-shape position parsing; css/more_style_values.v: EdgeStyleValue.absolutized and PositionStyleValue.absolutized.

Basic-shape parsing retains parsed position values; keyword resolution is performed by computed edge/position absolutization. No parser call to PositionStyleValue.with_resolved_keywords remains.

### 86428018892f — LibWeb: Set fragment scripting mode from the context document

**Source:** [86428018892f9f82bb45cd38b23693d3b1bb07f4](https://github.com/LadybirdBrowser/ladybird/commit/86428018892f9f82bb45cd38b23693d3b1bb07f4). **Disposition:** Existing partial. **Review depth:** Selected production patches.

**Native evidence:** html/html_parser_fragment.v: embedder scripting mode, disabled/inert/fragment selection and noscript tokenizer state; native ParserScriptingMode owner.

Fragment parsing already derives scripting mode from context/caller and applies noscript tokenizer behavior. Broader XML/XHR/Range factories were not exhaustively mapped.

### 290db9d69038 — LibWeb: Set iframe sandbox flags before child navigable creation

**Source:** [290db9d69038809628247a7f52cd821d17210f95](https://github.com/LadybirdBrowser/ladybird/commit/290db9d69038809628247a7f52cd821d17210f95). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/embedded_content_elements.v: HTMLIFrameElementModel.post_connection ordering.

Iframe post-connection already parses sandbox and sets creation flags before creating the child navigable.

### 04211d5a5101 — LibWeb: Propogate sandbox flags when creating a new browsing context

**Source:** [04211d5a5101d3b62db60b286acfee713094736d](https://github.com/LadybirdBrowser/ladybird/commit/04211d5a5101d3b62db60b286acfee713094736d). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** html/window_context.v: BrowsingContextModel.create_a_new_browsing_context_and_document.

Initial document creation already gets embedder sandbox flags before origin calculation and publishes active sandbox flags.

### de14978046fb — LibWeb: Implement cross process BroadcastChannel delivery

**Source:** [de14978046fbd1fa403492dcf1d154fc49a71b84](https://github.com/LadybirdBrowser/ladybird/commit/de14978046fbd1fa403492dcf1d154fc49a71b84). **Disposition:** Existing partial. **Review depth:** Message/native-owner.

**Native evidence:** html/broadcast_channel.v: local repository, forwarder and source-channel exclusion; worker/web_worker_client.v: post/broadcast callbacks and PID. Source message and native owners only; full source patch not reviewed.

Typed local BroadcastChannel delivery, serialized messages, IDs, partition checks and forwarding hooks exist. Real cross-process transport for this large IPC change is not established by hooks alone.

### 74591fe83724 — LibWeb: Add PID field to WebWorkerClient

**Source:** [74591fe837243965175b31b6f1c4914d17466de3](https://github.com/LadybirdBrowser/ladybird/commit/74591fe837243965175b31b6f1c4914d17466de3). **Disposition:** Already covered. **Review depth:** Full production diff.

**Native evidence:** worker/web_worker_client.v: pid_int defaults to -1 with getter/setter.

Worker client already stores and exposes process ID.

### 98ca5e06357e — LibWeb: Make StorageKey serializable over IPC

**Source:** [98ca5e06357e9a8b32d8a66b87b3f41bff9cc216](https://github.com/LadybirdBrowser/ladybird/commit/98ca5e06357e9a8b32d8a66b87b3f41bff9cc216). **Disposition:** Existing partial. **Review depth:** Full production diff.

**Native evidence:** storageapi/storage_models.v: typed StorageKey origin/equality and lookup string; storageapi/legacy_storage_key_codec.v: explicit legacy-owner warning.

Typed StorageKey owns liburl.Origin but lacks source IPC serialization. Only codec is explicitly legacy/untyped and must not count as a typed-origin IPC port.

## Continuation

The next older ten-day window is **April 4–13, 2026 UTC**: `2026-04-04T00:00:00Z` inclusive through `2026-04-14T00:00:00Z` exclusive. This window is not included in this batch.
