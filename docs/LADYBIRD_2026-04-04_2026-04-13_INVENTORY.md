# Ladybird inventory: 2026-04-04 through 2026-04-13

## Scope and provenance

This is the next ten-day window immediately preceding the April 14–23 batch. It covers Ladybird committer timestamps from `2026-04-04T00:00:00Z` inclusive to `2026-04-14T00:00:00Z` exclusive. Author dates were not used to assign commits to days.

Vox native source was pinned to [ac1aa1c4defb3b85d610b866aa93d83e34f2e249](https://github.com/vox-browser/vox/commit/ac1aa1c4defb3b85d610b866aa93d83e34f2e249), the head of [PR #89](https://github.com/vox-browser/vox/pull/89) and base of this stacked batch. Its tree is `51dd739caef6a05cbc170ec655379e9910f69cdd`. The inventory contains **207 distinct upstream commits** and **1,659 changed-file entries**, including upstream test paths.

The GitHub default-branch commit listing used `per_page=100`. Pages 1–3 contained **100, 100 and 7 commits**; pages 4 and 5 were empty. Complete commit-detail file lists were retrieved for every source. Three sources required additional changed-file pages:

- [3a08f7b95f86](https://github.com/LadybirdBrowser/ladybird/commit/3a08f7b95f86ec02e40f84cad56956bd7530f594), LibJS: Drop dead entry GetLexicalEnvironment loads: **135 files**, pages **100, 35**.
- [eb8943cd55b9](https://github.com/LadybirdBrowser/ladybird/commit/eb8943cd55b9d5d6f40c860806584fd1df2ac456), Tests: Remove imported WPT tests that have been deleted upstream: **139 files**, pages **100, 39**.
- [504a8e6d1d34](https://github.com/LadybirdBrowser/ladybird/commit/504a8e6d1d34020d49235e0e0c5457b92a301885), Tests: Resync imported WPT tests: **306 files**, pages **100, 100, 100, 6**.

No duplicate source SHA or duplicate per-source path remains. Every source timestamp is inside the window, and the sums of file additions and deletions agree with the commit-detail totals. These are inventory completeness checks; they are not behavior tests.

- Commit listing endpoint: `https://api.github.com/repos/LadybirdBrowser/ladybird/commits?since=2026-04-04T00:00:00Z&until=2026-04-13T23:59:59Z&per_page=100&page={page}`.
- Per-source detail endpoint: `https://api.github.com/repos/LadybirdBrowser/ladybird/commits/{full_sha}?per_page=100&page={page}`.
- Newest included commit: [4ad800b5944f](https://github.com/LadybirdBrowser/ladybird/commit/4ad800b5944f7bb0a5ecd2b7da26a753d8ff0be6) at `2026-04-13T23:43:13Z`.
- Oldest included commit: [666ce0f85436](https://github.com/LadybirdBrowser/ladybird/commit/666ce0f854361ab698f54a7e7b4a02bf7787d52c) at `2026-04-04T01:13:15Z`.
- Compact source-list provenance blob preserved in Vox: `3ee70250f3046fc1495fdec5de6221576b09bdf1`.
- Complete source metadata and changed-file inventory blob preserved in Vox: `a344073f55d1aa63358b04c14d399e03a76dfc45`.
- Complete metadata SHA-256: `c8bbdfa75d6ab60d29450aa4b182379e75f1612ef0b6590a5dd8b5e1ea14d946`.

Every commit message and complete changed-file inventory was screened. The **143 sources marked Detailed** received the narrower review recorded below: **121 full upstream production-diff reviews**, **9 selected production-patch reviews**, and **13 message/files plus selected native-owner reviews**. Tests were excluded from production-diff review. Native inspection depth varies and is stated for each source; a full upstream patch review does not imply complete native integration review. The other **64 rows** received message and file-path screening only. This document does not claim line-by-line review or native implementation equivalence for every source.

**12 upstream sources receive new production changes in 21 native V files**, through 11 focused implementation commits. Source-specific partial translations and native implementation boundaries are recorded below. One focused change adds a delimiter-query invariant guard only; it does not change valid-query behavior.

## Dispositions

| Disposition | Sources | Meaning |
| --- | ---: | --- |
| Translated | 8 | Source behavior or diagnostics adapted to the inspected native owner and callers; bounded evidence does not establish whole-subsystem parity. |
| Partially translated | 4 | A useful native slice is implemented; specific upstream owner/caller or backend work remains outside this batch. |
| Already covered | 55 | The inspected native owner already has the relevant behavior, or its representation avoids the specific defect. |
| Existing partial | 34 | Relevant native behavior exists but unresolved owner/caller or representation work remains; no new implementation for this source. |
| Deferred | 66 | Retained for follow-up. Message/files-only rows have no established exact native mapping; detailed rows state the unresolved work. |
| Skipped tests | 17 | Test paths, harnesses or explicitly test-only diagnostics; skipped at the user’s request. |
| Not selected (tooling/docs) | 23 | Build, generator, CI, documentation or nonfunctional cleanup; no native production behavior selected. Generator rows do not claim generated behavior is irrelevant or equivalent. |

### Coverage by committer day

| UTC day | Commits |
| --- | ---: |
| 2026-04-04 | 20 |
| 2026-04-05 | 19 |
| 2026-04-06 | 3 |
| 2026-04-07 | 3 |
| 2026-04-08 | 58 |
| 2026-04-09 | 33 |
| 2026-04-10 | 28 |
| 2026-04-11 | 6 |
| 2026-04-12 | 16 |
| 2026-04-13 | 21 |
| **Total** | **207** |

### Review depth

| Review category | Sources | Meaning |
| --- | ---: | --- |
| Full production diff | 121 | All upstream production changes were read; native inspection boundaries are recorded individually. Tests excluded. |
| Selected production patches | 9 | Only the named production hunks/files and native owners were reviewed; no complete source-diff review is claimed. |
| Message/native-owner | 13 | Message and complete paths plus selected native implementation/status evidence; no complete upstream diff review. |
| Message/files | 64 | Message and complete changed-file inventory screened; exact native mapping and production equivalence are not established. |

## Selected translations and implementation boundaries

| Translation | Upstream sources | Native files | Result and boundary |
| --- | --- | --- | --- |
| LibJS: Give native DOMException wrappers error data and tracebacks | [57130908b35d](https://github.com/LadybirdBrowser/ladybird/commit/57130908b35d3a1d18fdbb1f7152d6d9bf46c568) | `libjs/error_object.v`; `libjsdom/dom_exceptions.v`; `libjsdom/host.v`; `browserjs/runtime.v`; `libjs/object.v` | **Partially translated.** Attach shared ErrorData to native LibJS DOMException wrappers, enabling Error.isError and inherited stack access, and preserve native names/messages in side-effect-free exception reports. Native V/LibJS wrapper and diagnostic paths only. Existing actual Error kind classification, prototype accessors, wrapper identity and newTarget remain intact. JSC-backed DOMException internals, broader WebContent console protocol and ErrorInformation owner changes remain outside this slice. Native diagnostic name/message are retained snapshots of immutable DOMException fields. |
| LibJS: Share interned names across binding patterns and catch parameters | [c7969858d319](https://github.com/LadybirdBrowser/ladybird/commit/c7969858d3197b67b03327d41a24d0e1f1aa9117) | `libjs/declarations.v`; `libjs/statements.v` | **Translated.** Reuse immutable ParserNames storage in binding-pattern keys, aliases, bound-name records, and catch parameters, removing repeated UTF-16 copies. Native V translation uses the existing per-parse ParserNames interner rather than introducing Rust shared-string types. Ordinary variable and using declarations already intern names. Catch validation retains shared names; scope flags and reserved-word validation are preserved. No benchmark or runtime result is claimed. |
| CSS: Preserve identifier boundaries before open-parenthesis tokens | [a55fc0f40363](https://github.com/LadybirdBrowser/ladybird/commit/a55fc0f4036394e739a70dfaed75dca8eb5071d3) | `css/primitives_extra.v` | **Translated.** Use the actual OpenParen token kind when deciding whether serialized component values need an intervening comment. Preserves the existing parenthesized-block case and all other token-pair rules. |
| Canvas: Apply context-specific parsing restrictions to fonts and colors | [1fdcea2b7bb5](https://github.com/LadybirdBrowser/ladybird/commit/1fdcea2b7bb5a7133e5aba6b4b1731c4383bbb0b); [4fcb82143b66](https://github.com/LadybirdBrowser/ladybird/commit/4fcb82143b6692a9b73b0b56ff0f72ec8c8a601b) | `css/css.v`; `css/parser_value_logic.v`; `html/canvas_text_drawing_styles.v`; `html/canvas_fill_stroke_styles.v`; `html/canvas_rendering_algorithms.v` | **Translated.** Reject random() in font, fill/stroke and shadow-color setters; reject tree-counting functions in offscreen fonts and generic canvas colors while keeping them permitted for element-backed font parsing. Completes the existing canvas-generic parser path already used by gradient stops, letter spacing and filters. Retains existing color resolution and assignment behavior. The element-backed constructor is the only production caller supplying CanvasState.font_resolution_document; it therefore selects the on-screen font grammar. Broader font computation/element resolution remains separate. |
| Canvas: Preserve small-caps font features in the font cascade | [f72cab149242](https://github.com/LadybirdBrowser/ladybird/commit/f72cab1492420246f2e669ad682a014e291328f6) | `html/canvas_text_drawing_styles.v`; `css/font_face_values.v` | **Translated.** Pass the font shorthand's small-caps variant through native FontFeatureData and distinguish caps variants in the computed-font cache. Native drawing state already retains the parsed font-variant shorthand; this connects its caps setting to the existing document font-computer/shaping path. The shared ComputedFontCacheKey.id() now includes font_variant_caps so normal and small-caps requests cannot reuse each other's cascade; both canvas and computed-style callers use this owner. Worker font-source support and computed font normalization remain separate. |
| Canvas: Serialize stored font values through the font shorthand | [3342fc897f63](https://github.com/LadybirdBrowser/ladybird/commit/3342fc897f638e5f4e49d42d4d89da0ad59cbdb1) | `html/canvas_text_drawing_styles.v`; `html/offscreen_canvas.v` | **Partially translated.** Return the structured font shorthand serialization from the live on-screen and offscreen canvas font getters instead of retaining author spelling. Translates the serializer dispatch through a shared helper used by CanvasTextDrawingStyles and the live OffscreenCanvasRenderingContext2D getter; CanvasRenderingContext2D and browser bindings delegate to that getter. Native state still stores the declared font shorthand; computed font normalization, forcing line-height to normal, and connected/disconnected element inheritance from the separate 20fb7e64/7d159167/8bd1b383/c0b23c21 series remain deferred. The initial unset state retains 10px sans-serif. |
| CSS: Honor the accepted flex range during interpolation | [e376310a70a5](https://github.com/LadybirdBrowser/ladybird/commit/e376310a70a52154339132713b854b8f49fd85b0) | `css/computed_interpolation.v` | **Translated.** Retain flex ranges in interpolation contexts and pass them to the existing FlexStyleValue interpolation path. Completes the range handling omitted from the existing native flex interpolation. The only Flex unit is fr; additive composition and grid calculated-flex storage already exist. No broader animation or layout parity claim. |
| CSS: Reject delimiter queries for dedicated punctuation tokens | [77308d8a5ef4](https://github.com/LadybirdBrowser/ladybird/commit/77308d8a5ef4f03cdd2ecfbd04e30e3b7b5c7e76) | `css/parser_core.v` | **Translated.** Assert when ComponentValue.is_delim is incorrectly queried for a punctuation mark with its own token kind. Diagnostic/invariant guard only. All production is_delim call arguments were inspected; the OpenParen misuse was removed in the preceding focused translation. No behavior change is claimed for valid token queries. |
| HTML: Start queued MessagePort deliveries after peer disconnection | [02911253dd54](https://github.com/LadybirdBrowser/ladybird/commit/02911253dd54c6f33d9fe9e10859ce7b2443c0ae) | `html/message_port.v` | **Partially translated.** Enable the native port queue independently of peer entanglement, so already-received messages survive a disconnected peer or transport-free transfer receipt. Native transfer_steps and transfer_receiving_steps already preserve pending incoming records and invalidate old scheduled tasks. This slice starts delivery of those records without requiring a live peer. The detached guard, receiving realm task owner and worker idle-transfer restriction remain. Upstream Mach/socket handoff flags, pending transport shutdown and outgoing transport-queue migration are not implemented by this in-process owner. |
| Page: Suppress drag initiation for Ctrl-modified mouse presses | [57e711978d5a](https://github.com/LadybirdBrowser/ladybird/commit/57e711978d5ae3f7874c807ad747197a11dc647c) | `page/event_handler.v` | **Translated.** Record primary-button drag eligibility only when Ctrl was not pressed at mouse-down, including non-macOS platforms. The native drag-candidate bool already retains mouse-down eligibility until tracking is cleared; no extra modifier field is required. Existing macOS context-menu and selection rules remain. No drag behavior or performance runtime was executed. |
| HTML: Close the unloading global’s IndexedDB connections | [55262fb6a3de](https://github.com/LadybirdBrowser/ladybird/commit/55262fb6a3de06794c70b7875f03656072b3f60c) | `html/window_or_worker_global_scope.v`; `html/window_context.v` | **Partially translated.** Request ordinary close for the unloading global’s IndexedDB connections, matching the existing global context identity and preserving other globals. The lazy cached factory identifies this global without creating storage during teardown. Database and connection snapshots allow close to mutate association lists; close allocations use persistent storage. Idle connections close immediately, while existing non-forced close semantics leave active transactions intact and mark those connections close-pending. Existing document-associated database task ownership can drop completion tasks after document destruction, so completion of every in-flight connection is not claimed. Native weak references and physical GC-driven finalization are separate deferred sources (c64d27665326 and 61b9be47ce12). |

No tests or fixtures were added, modified or run, as requested. Source review and exact implementation-blob replay establish intended source contents, not runtime behavior or measured performance. Compiler validation is recorded separately in the [batch audit](LADYBIRD_2026-04-04_2026-04-13.md).

## Complete commit ledger

Times below are UTC committer times within each day. **Files** counts all changed paths, including tests. **Message/files** means message plus complete changed-file inventory only; **Detailed** means an individual record appears in the detailed review section. Native owner hints on message/files-only rows are candidates, not evidence of an inspected or absent implementation.

### 2026-04-13

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [4ad800b5944f](https://github.com/LadybirdBrowser/ladybird/commit/4ad800b5944f7bb0a5ecd2b7da26a753d8ff0be6) | 23:43:13 | RequestServer: Use correct request map for stale-while-revalidate cookie | 9 | Existing partial | Detailed | requestserver/curl_request.v; requestserver/curl_connection.v; requestserver/response_cache.v |
| [09e829972183](https://github.com/LadybirdBrowser/ladybird/commit/09e829972183345904c4e4ee9df7a36b15ed59f2) | 23:43:13 | RequestServer: Move Request::Type enum to its own file | 4 | Not selected (tooling/docs) | Detailed | requestserver/curl_request.v; requestserver/curl_connection.v |
| [649b7fa32ddc](https://github.com/LadybirdBrowser/ladybird/commit/649b7fa32ddcd5b093ff7e155669acee4116fddb) | 21:30:54 | LibWeb/Bindings: Remove support for [ExplicitNull] extended attribute | 1 | Not selected (tooling/docs) | Message/files | Native integration candidate |
| [f317debd98ed](https://github.com/LadybirdBrowser/ladybird/commit/f317debd98ed37df3b44e307f87298d5a567b2b8) | 21:30:54 | LibWeb: Distinguish omitted and null Animation timeline arguments | 5 | Existing partial | Detailed | animations/animation.v; animations/animatable.v |
| [392e0958363f](https://github.com/LadybirdBrowser/ladybird/commit/392e0958363f0ff21cf032831e3c13ca33ecc074) | 21:30:54 | LibWeb: Remove uneeded ExceptionOr for Animation constructor | 3 | Already covered | Detailed | animations/animation.v; animations/animatable.v |
| [bf15cabbc0d9](https://github.com/LadybirdBrowser/ladybird/commit/bf15cabbc0d938d99e8aca99eb6b15a0f19cf25c) | 19:26:48 | LibJS: Remove Utf16String.h | 1 | Not selected (tooling/docs) | Detailed | libjs/utf16_utils.v |
| [de10db6da3c5](https://github.com/LadybirdBrowser/ladybird/commit/de10db6da3c5547c8b96614cb15d27bc69c3ae4a) | 17:24:43 | LibWeb: Remove unused `interpolate_length_percentage{_auto}` methods | 2 | Deferred | Detailed | css/computed_interpolation.v |
| [1e36ccad0d9e](https://github.com/LadybirdBrowser/ladybird/commit/1e36ccad0d9e5b7ce566820ecd49b47dc6fbd2f3) | 17:24:43 | LibWeb: Remove unused `PercentageOr` classes | 9 | Deferred | Detailed | css/css.v; css/parser_value_logic.v |
| [d25f86da668a](https://github.com/LadybirdBrowser/ladybird/commit/d25f86da668a164c46002f44ce1b5a53f5f260e3) | 17:24:43 | LibWeb: Remove unused `CSS::Parser::Dimension` | 3 | Deferred | Detailed | css/parser_value_logic.v; css/css.v |
| [79893b9cef97](https://github.com/LadybirdBrowser/ladybird/commit/79893b9cef97818118103fda3591e41ec14b5b84) | 17:01:45 | LibWeb+LibWebView+WebContent: Add a setting to control autoscrolling | 14 | Deferred | Message/files | Native integration candidate |
| [6cf4fa80a74d](https://github.com/LadybirdBrowser/ladybird/commit/6cf4fa80a74d41fa8d1c01aee3f48bb8e6113f50) | 17:01:45 | LibWebView: Use screaming case for settings constants | 1 | Not selected (tooling/docs) | Message/files | Native platform/process owner candidate |
| [1931636ac30f](https://github.com/LadybirdBrowser/ladybird/commit/1931636ac30f88ecaa657f523c1b1725c764e01a) | 17:01:45 | LibWeb: Support auto-scrolling contains when the middle mouse is pressed | 8 | Existing partial | Detailed | page/middle_button_scroll.v; page/event_handler.v; page/event_entry_points.v |
| [60a68a725b2a](https://github.com/LadybirdBrowser/ladybird/commit/60a68a725b2adb4d310e0e1307fc124cf2067e5a) | 17:01:45 | LibWeb: Make AutoScrollHandler's auto_scroll_paintable helper public | 2 | Already covered | Detailed | page/auto_scroll.v |
| [c301a2196059](https://github.com/LadybirdBrowser/ladybird/commit/c301a219605943662cbef6701c72e238e78d0829) | 16:29:43 | LibJS: Skip preserving zero-argument call callees | 11 | Already covered | Detailed | libjs/bytecode_generator.v; libjs/optional_chain_execution.v; libjs/local_operands.v |
| [3a08f7b95f86](https://github.com/LadybirdBrowser/ladybird/commit/3a08f7b95f86ec02e40f84cad56956bd7530f594) | 16:29:43 | LibJS: Drop dead entry GetLexicalEnvironment loads | 135 | Already covered | Detailed | libjs/instruction.v; libjs/bytecode_generator.v; libjs/interpreter.v |
| [88d4d1b1a61e](https://github.com/LadybirdBrowser/ladybird/commit/88d4d1b1a61e6df8ac5ab1b22ec54c30fe8001bc) | 16:29:43 | LibWeb: Use VM helpers for execution context access | 6 | Existing partial | Detailed | libjs/vm.v; html/event_loop.v; html/scripting_runtime.v; libjsdom/inline_event_handlers.v |
| [9af5508aef96](https://github.com/LadybirdBrowser/ladybird/commit/9af5508aef9695e536ee50830e0da5f1dfa8fe2c) | 16:29:43 | LibJS: Split inline frames from execution context stack | 6 | Existing partial | Detailed | libjs/vm.v; libjs/interpreter.v |
| [2ca7dfa64920](https://github.com/LadybirdBrowser/ladybird/commit/2ca7dfa64920289374f6f526cfcb3b991dccedb9) | 16:29:43 | LibJS: Move bytecode interpreter state to VM | 37 | Existing partial | Detailed | libjs/vm.v; libjs/interpreter.v |
| [ff5273084d1a](https://github.com/LadybirdBrowser/ladybird/commit/ff5273084d1a5fe36e90ec6438a6e5b3887c1b99) | 10:26:14 | LibWeb: Serialize external content surface clears | 1 | Deferred | Detailed | html/rendering_thread.v; painting/display_list.v |
| [149ac3e67468](https://github.com/LadybirdBrowser/ladybird/commit/149ac3e67468dc60f608dd44a11c92bd1cf150a4) | 10:00:52 | LibFileSystem: Preserve copy flags when recursing into directories | 1 | Deferred | Detailed | Native integration candidate |
| [482e5e770fda](https://github.com/LadybirdBrowser/ladybird/commit/482e5e770fdaf539c96ee86f9ed41c4e17ed064c) | 07:57:01 | LibWeb: Let flexbox stretch auto-width text inputs | 7 | Already covered | Detailed | html/html_input_element.v; layout/special_boxes.v; layout/flex_formatting_context.v |

### 2026-04-12

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [46fcf51bf7df](https://github.com/LadybirdBrowser/ladybird/commit/46fcf51bf7df212d9f1ed34e9e499f6ab70c017f) | 19:18:33 | LibGfx: Move VulkanImage into a separate file | 8 | Not selected (tooling/docs) | Message/files | Native graphics/ownership migration candidate |
| [38ca54f36a98](https://github.com/LadybirdBrowser/ladybird/commit/38ca54f36a98876040a23e359a20fb1418de9286) | 19:18:33 | Meta+LibGfx: Rename USE_VULKAN_IMAGES to USE_VULKAN_DMABUF_IMAGES | 8 | Not selected (tooling/docs) | Message/files | Native integration candidate |
| [3e18136a8cec](https://github.com/LadybirdBrowser/ladybird/commit/3e18136a8cec95f5e74efa53c4b654c06f741307) | 17:15:50 | LibJS: Add a String.fromCharCode builtin opcode | 11 | Existing partial | Detailed | libjs/string_code_units.v; libjs/instruction.v; libjs/bytecode_generator.v |
| [ce8f92cf6a7a](https://github.com/LadybirdBrowser/ladybird/commit/ce8f92cf6a7a88b4e164448dc476c395110dc896) | 17:15:50 | LibJS: Reuse cached ASCII strings for substrings | 2 | Already covered | Detailed | libjs/primitive_string.v; libjs/string_slicing.v; libjs/string_character_access.v |
| [7bc40bd54a24](https://github.com/LadybirdBrowser/ladybird/commit/7bc40bd54a24f5991f06a0220a3729046499a45e) | 17:15:50 | LibJS: Add a charAt builtin bytecode fast path | 10 | Existing partial | Detailed | libjs/string_character_access.v; libjs/instruction.v; libjs/bytecode_generator.v |
| [d31750a43c97](https://github.com/LadybirdBrowser/ladybird/commit/d31750a43c975823afe51f6c9b3bdc5a00725654) | 17:15:50 | LibJS: Add a charCodeAt builtin bytecode fast path | 7 | Existing partial | Detailed | libjs/string_code_units.v; libjs/string_character_access.v; libjs/instruction.v; libjs/bytecode_generator.v |
| [7ffe01cee392](https://github.com/LadybirdBrowser/ladybird/commit/7ffe01cee3924a12f827d5c4af180e02a1034715) | 17:15:50 | LibJS: Split builtin call bytecode opcodes | 5 | Deferred | Detailed | libjs/instruction.v; libjs/bytecode_generator.v |
| [9db0ebe14543](https://github.com/LadybirdBrowser/ladybird/commit/9db0ebe145434a88b3dc03a1a2cd37e22d00c982) | 16:13:09 | LibWeb: Order connectedMoveCallback before adoptedCallback | 3 | Already covered | Detailed | html/name_tables.v; html/custom_element_registry.v; libjsdom/custom_elements.v; browserjs/custom_element_registry_binding.v |
| [8fb2c48e92bf](https://github.com/LadybirdBrowser/ladybird/commit/8fb2c48e92bfaf981a0c2954d7bea8d7f45d7d36) | 16:13:09 | Tests/LibWeb: Import a CustomElementRegistry WPT test | 2 | Skipped tests | Message/files | — |
| [a1ae402bb90c](https://github.com/LadybirdBrowser/ladybird/commit/a1ae402bb90c616d652b4f305c81c593a696e09d) | 15:36:51 | LibJS: Make folded non-decimal prefix parsing UTF-8-safe | 3 | Already covered | Detailed | libjs/value_operations.v; libjs/big_int.v |
| [ce365e651310](https://github.com/LadybirdBrowser/ladybird/commit/ce365e6513108c7dbd97d2d1da2acd7142e94f51) | 14:08:07 | LibWebView: Support process exit handling on Windows | 1 | Deferred | Message/files | Native platform/process owner candidate |
| [e3c2393d964e](https://github.com/LadybirdBrowser/ladybird/commit/e3c2393d964e06394fcabeca1e92812e0ce9770e) | 14:08:07 | UI/Qt: Implement register_process for Qt Windows event loop | 2 | Deferred | Message/files | V/UI2 application owner candidate |
| [4cb7743915b0](https://github.com/LadybirdBrowser/ladybird/commit/4cb7743915b0a297bc43b98ca5201f8861b04d3b) | 14:08:07 | LibCore: Expose register_process and implement for Windows event loop | 5 | Deferred | Message/files | Native platform/process owner candidate |
| [433ff624b859](https://github.com/LadybirdBrowser/ladybird/commit/433ff624b859508dd7a25604844ba83eea30112c) | 14:08:07 | LibWebView: Abstract process exit monitoring into ProcessMonitor | 5 | Deferred | Message/files | Native platform/process owner candidate |
| [16f5a909dd95](https://github.com/LadybirdBrowser/ladybird/commit/16f5a909dd95a4f84aa90acd0be1561334efe2ac) | 11:34:56 | LibWebView: Add last_modified timestamp to bookmark items | 2 | Deferred | Message/files | V/UI2 bookmark owner candidate |
| [ddef4660464e](https://github.com/LadybirdBrowser/ladybird/commit/ddef4660464e0e76f603219fe1758e5321afe777) | 11:34:56 | LibWebView: Add date_added timestamp to bookmark items | 2 | Deferred | Message/files | V/UI2 bookmark owner candidate |

### 2026-04-11

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [ba59640ab27e](https://github.com/LadybirdBrowser/ladybird/commit/ba59640ab27e1c39c053eb3a0b0965a7904ce7db) | 16:43:48 | LibRegex: Avoid hitting backtrack limit for bounded grouped repetitions | 2 | Already covered | Detailed | libjs/regex_compile.v; libjs/regex_vm_repeat.v |
| [6534a58b3c94](https://github.com/LadybirdBrowser/ladybird/commit/6534a58b3c9446b62b8f096e45118b82339194ad) | 16:28:56 | LibWeb: Maintain precision for large `valueAsNumber` time inputs | 2 | Already covered | Detailed | html/html_input_element.v |
| [e2e401d0e07a](https://github.com/LadybirdBrowser/ladybird/commit/e2e401d0e07ab77069512ef612f41432ed6532f7) | 16:28:56 | LibJS+LibWeb: Avoid out of range time values in `<input>` value strings | 4 | Already covered | Detailed | html/html_input_element.v; libjs/date.v |
| [e1e73d485a43](https://github.com/LadybirdBrowser/ladybird/commit/e1e73d485a43bf02f9a6d4e98babf230cf3dab87) | 14:38:29 | LibWeb: Left-align the video progress bar | 1 | Already covered | Detailed | html/media_controls.css; html/media_elements.v |
| [0f4575e7d087](https://github.com/LadybirdBrowser/ladybird/commit/0f4575e7d087b0338024860458db40b9712ad9ab) | 14:03:26 | LibWeb: Clear stale layout state for inactive documents | 7 | Already covered | Detailed | dom/document.v; dom/node.v; dom/element.v |
| [7bb13cf74bb5](https://github.com/LadybirdBrowser/ladybird/commit/7bb13cf74bb5b34b8c2cb762df0ee3d1336fd1aa) | 12:31:34 | Meta: Update flatpak commit for Skia | 1 | Not selected (tooling/docs) | Message/files | — |

### 2026-04-10

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [0969a5cd9aa2](https://github.com/LadybirdBrowser/ladybird/commit/0969a5cd9aa28d868165fe7e0f58f85d053ae464) | 22:35:36 | LibJS: Use Substring for legacy regexp statics | 6 | Deferred | Detailed | libjs/regexp_constructor.v; libjs/primitive_string.v |
| [8b8136b480e9](https://github.com/LadybirdBrowser/ladybird/commit/8b8136b480e9f23a4a02fdb6d146bc132b5f064e) | 22:35:36 | LibJS: Use Substring in Intl.Segmenter | 8 | Deferred | Detailed | libjs/realm.v; libjs/primitive_string.v |
| [a9bedc5a8d83](https://github.com/LadybirdBrowser/ladybird/commit/a9bedc5a8d83572ced106c836907de1d637217f0) | 22:35:36 | LibJS: Use Substring for string slices | 5 | Existing partial | Detailed | libjs/string_slicing.v; libjs/primitive_string.v |
| [f6f791969d26](https://github.com/LadybirdBrowser/ladybird/commit/f6f791969d267bae91699c0175cf1f63e8e78b50) | 22:35:36 | LibJS: Use Substring for regexp results | 5 | Existing partial | Detailed | libjs/regexp_object.v; libjs/regexp_split.v; libjs/primitive_string.v |
| [11822504146b](https://github.com/LadybirdBrowser/ladybird/commit/11822504146bf64559b8d83b2940aedaee157d12) | 22:35:36 | LibJS: Add deferred PrimitiveString substrings | 4 | Deferred | Detailed | libjs/primitive_string.v |
| [5ab536b33c78](https://github.com/LadybirdBrowser/ladybird/commit/5ab536b33c78d5a2415b02459b821895cb8b1508) | 20:30:08 | Tests: Remove the timeout between steps in media source tests | 2 | Skipped tests | Message/files | — |
| [acd4ea91296e](https://github.com/LadybirdBrowser/ladybird/commit/acd4ea91296e8cdd89d8b35631de574432ff850d) | 20:21:07 | LibMedia: Ensure that Matroska seeks after a get_frames() call fails | 1 | Deferred | Detailed | media/playback.v; native/include/native_ffmpeg_playback_darwin.h; native/include/native_media_linux.h |
| [b7c85373368a](https://github.com/LadybirdBrowser/ladybird/commit/b7c85373368adc1876870322901a8a398c99c522) | 20:21:07 | LibWeb: Invert the order of sink toggling when selecting video tracks | 1 | Existing partial | Detailed | html/html_media_element.v; media/playback.v |
| [ab9776955f59](https://github.com/LadybirdBrowser/ladybird/commit/ab9776955f599d3c4d0bb293c9e78678aa27ff84) | 20:21:07 | LibMedia: Allow audio tracks to be enabled without a mixing sink | 8 | Existing partial | Detailed | html/html_media_element.v; html/media_tracks.v; media/playback.v |
| [bece3c360d6e](https://github.com/LadybirdBrowser/ladybird/commit/bece3c360d6e77ee85ef4dfd92558e8f62d1e01c) | 20:21:07 | LibWeb: Update the ready state after enabling tracks | 1 | Already covered | Detailed | html/html_media_element.v |
| [c8382bb46537](https://github.com/LadybirdBrowser/ladybird/commit/c8382bb465376888bf8cf22c680b2f14c2b38f5d) | 20:21:07 | LibMedia+Tests: Start PlaybackManager in the Paused state again | 4 | Existing partial | Detailed | html/html_media_element.v; media/playback.v; native/include/native_media_linux.h; native/include/native_media_darwin.h |
| [ac70eb601f95](https://github.com/LadybirdBrowser/ladybird/commit/ac70eb601f95801f5fa0d57bc52fd386b9a49f41) | 20:21:07 | LibWeb: Throttle media elements' time marches on ready state updates | 1 | Already covered | Detailed | html/html_media_element.v |
| [c11dc9fae996](https://github.com/LadybirdBrowser/ladybird/commit/c11dc9fae996398a4aeddf79ae791c04596131ee) | 20:21:07 | LibWeb: Prevent reentrancy in HTMLMediaElement::set_ready_state() | 1 | Already covered | Detailed | html/html_media_element.v |
| [2d00a28f0889](https://github.com/LadybirdBrowser/ladybird/commit/2d00a28f0889258bd2c1daade71c357bab49112a) | 20:21:07 | Tests: Simplify the HTMLMediaElement-load-after-decode-error.html test | 2 | Skipped tests | Message/files | — |
| [d8cff1838a0b](https://github.com/LadybirdBrowser/ladybird/commit/d8cff1838a0bfb763104f3a51bc836984d8bfafe) | 20:21:07 | LibMedia: Don't suspend data providers if the manager isn't suspended | 1 | Deferred | Detailed | media/playback.v; native/include/native_media_darwin.h; native/include/native_media_linux.h |
| [e96759859e98](https://github.com/LadybirdBrowser/ladybird/commit/e96759859e980f55027a232317054c890fb9aecf) | 20:21:07 | LibMedia: Simplify SeekingStateHandler's logic | 1 | Deferred | Detailed | html/html_media_element.v; media/playback.v |
| [973b91915347](https://github.com/LadybirdBrowser/ladybird/commit/973b919153477692d46e30b16b4216f0951d3128) | 14:00:58 | LibWeb/CSS: Only serialize a space before combinators that need it | 1 | Deferred | Detailed | css/selectors.v |
| [f32ba2b1a5af](https://github.com/LadybirdBrowser/ladybird/commit/f32ba2b1a5afbc001b9bd21e7a76a75ab8b3cd62) | 14:00:58 | LibWeb/CSS: Use Selector's methods to query its pseudo-elements | 1 | Already covered | Detailed | css/style_scope_cache.v; css/selectors.v |
| [62527c191702](https://github.com/LadybirdBrowser/ladybird/commit/62527c19170269a9d75de037f0ba5baf09c1f693) | 14:00:58 | LibWeb/CSS: Separate pseudo-class and pseudo-element parsing code | 4 | Deferred | Detailed | css/selectors.v; css/parser_rules_selectors.v |
| [77308d8a5ef4](https://github.com/LadybirdBrowser/ladybird/commit/77308d8a5ef4f03cdd2ecfbd04e30e3b7b5c7e76) | 14:00:58 | LibWeb/CSS: VERIFY() that we don't call is_delim() incorrectly | 2 | Translated | Detailed | css/parser_core.v; css/primitives_extra.v |
| [a55fc0f40363](https://github.com/LadybirdBrowser/ladybird/commit/a55fc0f4036394e739a70dfaed75dca8eb5071d3) | 14:00:58 | LibWeb/CSS: Check for OpenParen token, not '(' Delim | 1 | Translated | Detailed | css/primitives_extra.v; css/parser_core.v |
| [a997bb954696](https://github.com/LadybirdBrowser/ladybird/commit/a997bb9546962723d756286fdffcd631ff662f52) | 14:00:58 | LibWeb/CSS: Remove Optional from parse_compound_selector() return type | 2 | Deferred | Detailed | css/selectors.v |
| [879ac36e455c](https://github.com/LadybirdBrowser/ladybird/commit/879ac36e455cb9ecd65651cee027ddb770dade30) | 13:12:53 | LibJS: Cache stable for-in iteration at bytecode sites | 27 | Existing partial | Detailed | libjs/property_name_iterator.v; libjs/object.v; libjs/array_object.v |
| [114eeddea1e8](https://github.com/LadybirdBrowser/ladybird/commit/114eeddea1e8739221534f8e04640cf3fae4b0bc) | 13:12:53 | AsmIntGen: Avoid clobbering r11 in store_operand | 1 | Deferred | Detailed | libjs/interpreter.v |
| [f79401bf9c20](https://github.com/LadybirdBrowser/ladybird/commit/f79401bf9c20f1a5fa1624354e569dbc5215b00b) | 11:26:05 | CI: Change vcpkg cache key to depend on vcpkg.json | 1 | Not selected (tooling/docs) | Message/files | — |
| [9524d92a9f22](https://github.com/LadybirdBrowser/ladybird/commit/9524d92a9f228e5594483aca27bcd5d67bee5957) | 11:26:05 | CI: Remove quotes from cache keys | 1 | Not selected (tooling/docs) | Message/files | — |
| [a2fc4c1e10b4](https://github.com/LadybirdBrowser/ladybird/commit/a2fc4c1e10b4882e8aaaa188b11ead2c4a2b6b2c) | 11:26:05 | CI: Remove always-true conditions from cache actions | 2 | Not selected (tooling/docs) | Message/files | — |
| [cb852a7e19ca](https://github.com/LadybirdBrowser/ladybird/commit/cb852a7e19ca92fcc0e5ee617373c5ced2543ef5) | 09:08:28 | LibWeb: Don't fast seek when seeking media to its current position | 1 | Already covered | Detailed | html/html_media_element.v |

### 2026-04-09

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [a8144a2608c4](https://github.com/LadybirdBrowser/ladybird/commit/a8144a2608c42a0f4db0ce7c2e2ca958d45570a5) | 22:02:53 | LibWeb: Use null-document task when checking is unloading is canceled | 1 | Already covered | Detailed | html/traversable_navigable.v |
| [919dba87b953](https://github.com/LadybirdBrowser/ladybird/commit/919dba87b95311ac05bf78b004a871cb5e66658d) | 20:41:49 | LibWeb: Support calculated `<flex>` values | 4 | Already covered | Detailed | css/parser_value_logic.v; css/grid_values.v; css/style_values_core.v |
| [8d4e1a97cf49](https://github.com/LadybirdBrowser/ladybird/commit/8d4e1a97cf49af4898faa000643bd42c9784352e) | 20:41:49 | LibWeb: Remove unused `is_computationally_independent` methods | 2 | Deferred | Message/files | css native owner candidate |
| [281028944ee5](https://github.com/LadybirdBrowser/ladybird/commit/281028944ee550f9aa1dc4ff4931423e3b7c3cae) | 20:41:49 | LibWeb: Store `GridTrackSize::m_value` as a `StyleValue` | 6 | Existing partial | Detailed | css/grid_values.v; css/computed_interpolation.v |
| [21ffc8e1febf](https://github.com/LadybirdBrowser/ladybird/commit/21ffc8e1febfe7e9b69134b3d07a9e8bb702254a) | 20:41:49 | LibWeb: Implement composition for `FlexStyleValue` | 1 | Already covered | Detailed | css/computed_interpolation.v |
| [e376310a70a5](https://github.com/LadybirdBrowser/ladybird/commit/e376310a70a52154339132713b854b8f49fd85b0) | 20:41:49 | LibWeb: Implement interpolation for `FlexStyleValue` | 1 | Translated | Detailed | css/computed_interpolation.v |
| [f4e7e193daa4](https://github.com/LadybirdBrowser/ladybird/commit/f4e7e193daa4c1a611529125182f24e367cc7d7a) | 20:41:49 | LibWeb: Implement composition for `FitContentStyleValue` | 3 | Already covered | Detailed | css/computed_interpolation.v; css/css.v |
| [af17641b0a16](https://github.com/LadybirdBrowser/ladybird/commit/af17641b0a16dc9829105a685e5ec6a9c9cc0a48) | 20:41:49 | LibWeb: Implement interpolation for `FitContentStyleValue` | 4 | Already covered | Detailed | css/computed_interpolation.v; css/css.v |
| [c6de8def49e6](https://github.com/LadybirdBrowser/ladybird/commit/c6de8def49e6fe012f8bf79115ade87bcbef864d) | 20:41:49 | LibWeb: Add `Size::from_style_value` method | 3 | Already covered | Detailed | css/css.v; css/computed_interpolation.v |
| [06b22d620de8](https://github.com/LadybirdBrowser/ladybird/commit/06b22d620de8947c93f4707717a3fca32067bfd4) | 20:41:49 | LibWeb: Add `Flex::from_style_value` method | 2 | Already covered | Detailed | css/grid_values.v; css/css.v |
| [5807d201b7f2](https://github.com/LadybirdBrowser/ladybird/commit/5807d201b7f2b17a063c4338d6e6073920db49a1) | 20:41:49 | LibWeb: Implement absolutization of `FitContentStyleValue` | 6 | Already covered | Detailed | css/grid_values.v; css/style_values_core.v; css/css.v |
| [aa7c30b7a9ce](https://github.com/LadybirdBrowser/ladybird/commit/aa7c30b7a9ced42a7ce1faf2e57f0153485c701a) | 20:41:49 | LibWeb: Store `fit-content()` argument as `StyleValue` | 4 | Already covered | Detailed | css/parser_value_logic.v; css/style_values_core.v; css/css.v |
| [2d3c705c17b2](https://github.com/LadybirdBrowser/ladybird/commit/2d3c705c17b2750bc4de585ac42473d6fb603abe) | 20:41:49 | LibWeb: Split `FitContentStyleValue` into an implementation file | 3 | Deferred | Detailed | css/style_values_core.v; css/css.v |
| [4c1e2222dfdf](https://github.com/LadybirdBrowser/ladybird/commit/4c1e2222dfdf87302492dfc53a26dd2b95ae5aed) | 18:06:42 | LibJS: Fast-path safe writes into holey array holes | 3 | Existing partial | Detailed | libjs/array_object.v; libjs/object.v |
| [036819da2213](https://github.com/LadybirdBrowser/ladybird/commit/036819da221396445c1f293d00c31b1ff0566966) | 18:06:42 | LibJS: Grow indexed elements more aggressively | 1 | Deferred | Detailed | libjs/object.v; libjs/array_object.v |
| [da1c9431613b](https://github.com/LadybirdBrowser/ladybird/commit/da1c9431613b0afe6c7dd397a1821baa2ece04b0) | 18:06:42 | LibJS: Make holey array lengths lazy | 4 | Already covered | Detailed | libjs/array_object.v; libjs/object.v |
| [02911253dd54](https://github.com/LadybirdBrowser/ladybird/commit/02911253dd54c6f33d9fe9e10859ce7b2443c0ae) | 17:59:16 | LibWeb+LibIPC: Preserve MessagePort queue state across transfer | 8 | Partially translated | Detailed | html/message_port.v; browserjs/message_port_transfer_jsc.c.v |
| [3a8d4d902fb7](https://github.com/LadybirdBrowser/ladybird/commit/3a8d4d902fb71c16435a3260d357cf358692d83f) | 17:50:38 | LibWeb: Use promise reactions instead of spin_until in FileReader | 1 | Already covered | Detailed | fileapi/file_reader_stream_operation.v; fileapi/file_reader.v; html/file_reader_operations.v |
| [fd4d594856b0](https://github.com/LadybirdBrowser/ladybird/commit/fd4d594856b0e51079778b2633441e902b067274) | 17:50:38 | LibWeb: Default FileReader mime type to application/octet-string | 4 | Already covered | Detailed | fileapi/file_reader.v |
| [ffbbc7f49a8f](https://github.com/LadybirdBrowser/ladybird/commit/ffbbc7f49a8f338a30c900c8ff7da63506052855) | 15:47:47 | LibIPC: Remove send timeout from Mach port transport | 1 | Deferred | Message/files | Native IPC transport candidate |
| [11f82ee3b77a](https://github.com/LadybirdBrowser/ladybird/commit/11f82ee3b77a34c39621f3eb0a441684f95cf25d) | 15:00:10 | LibWebView: Support multiple --debug-process arguments | 3 | Deferred | Message/files | Native platform/process owner candidate |
| [9b21701c78e1](https://github.com/LadybirdBrowser/ladybird/commit/9b21701c78e1e7233f5daea27fb7b35a13b81056) | 14:52:10 | LibWebView: Add a `--screenshot-delay` option | 2 | Deferred | Message/files | Native platform/process owner candidate |
| [b544e42809e3](https://github.com/LadybirdBrowser/ladybird/commit/b544e42809e384b4ab715c147891db875ec855ef) | 14:08:06 | LibWebView+UI: Add an about:bookmarks page to manage bookmarks | 20 | Deferred | Message/files | V/UI2 bookmark owner candidate |
| [cd76622452f5](https://github.com/LadybirdBrowser/ladybird/commit/cd76622452f5cac1dd12386ba04d9b4f41bb16ee) | 14:08:06 | UI/Qt: Close all open bookmark menus when the bookmarks change | 1 | Deferred | Message/files | V/UI2 bookmark owner candidate |
| [8e8cff91f690](https://github.com/LadybirdBrowser/ladybird/commit/8e8cff91f690e71abf427fca476008001dbc64a9) | 14:08:06 | LibWebView: Add a method to serialize bookmark items to JSON | 2 | Deferred | Message/files | V/UI2 bookmark owner candidate |
| [efbd60bc2151](https://github.com/LadybirdBrowser/ladybird/commit/efbd60bc2151578d9b734d3171581f213d2bff93) | 14:08:06 | LibWebView: Add a method to move a bookmark item | 2 | Deferred | Message/files | V/UI2 bookmark owner candidate |
| [6bf2279dfefd](https://github.com/LadybirdBrowser/ladybird/commit/6bf2279dfefd2344e3a5eef238a430ee0cbf4ecd) | 14:08:06 | Base: Extract some about:settings CSS classes to a common file | 3 | Not selected (tooling/docs) | Message/files | V/UI2 application owner candidate |
| [2f3199adbf38](https://github.com/LadybirdBrowser/ladybird/commit/2f3199adbf38ca3a20b984eaa1c73c7778dbf5d3) | 14:08:06 | LibURL+LibWeb: Add a helper to check if a URL is a WebUI URL | 2 | Deferred | Message/files | html native owner candidate |
| [39d7abee2fee](https://github.com/LadybirdBrowser/ladybird/commit/39d7abee2feea0ea07d9f1bf6352ca6afc23c0a6) | 14:08:06 | LibWeb: Do not initiate selections when ctrl is pressed on macOS | 1 | Already covered | Detailed | page/event_entry_points.v; page/event_handler.v |
| [57e711978d5a](https://github.com/LadybirdBrowser/ladybird/commit/57e711978d5ae3f7874c807ad747197a11dc647c) | 14:08:06 | LibWeb: Do not initiate drag-and-drop when ctrl is pressed | 2 | Translated | Detailed | page/event_handler.v; page/dom_pointer_events.v |
| [fd0f3adcb5ab](https://github.com/LadybirdBrowser/ladybird/commit/fd0f3adcb5ab3c4315e5160d87c3e6202bfb50cb) | 14:05:09 | LibWeb: Remove steps to set a cache request's initiator and destination | 1 | Already covered | Detailed | serviceworker/cache_storage.v |
| [094e4bacf824](https://github.com/LadybirdBrowser/ladybird/commit/094e4bacf8241dd3bb6975d5122d649d8cc3bdd8) | 12:33:40 | LibWeb: Deduplicate gap_to_px | 5 | Deferred | Detailed | layout/flex_formatting_context.v; layout/grid_formatting_context.v; css/computed_interpolation.v |
| [d1cd39101740](https://github.com/LadybirdBrowser/ladybird/commit/d1cd391017404ed1adf44f1d5a83af6522efbcb2) | 12:33:40 | LibWeb: Deduplicate inline_axis functions | 3 | Deferred | Detailed | layout/overflow.v; layout/flex_formatting_context.v; css/css.v |

### 2026-04-08

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [75af441bffb1](https://github.com/LadybirdBrowser/ladybird/commit/75af441bffb1eea53407b35690d4a7b08d899ea9) | 23:18:59 | Everywhere: Replace SharedBackingStore with Gfx::SharedImage | 26 | Deferred | Message/files | painting native owner candidate |
| [19a5c719cab9](https://github.com/LadybirdBrowser/ladybird/commit/19a5c719cab97a0e64ec606b8722c81068d1822b) | 21:13:22 | Tests: Skip indexeddb-gc-closes-unreachable-connection for now | 1 | Skipped tests | Message/files | — |
| [57130908b35d](https://github.com/LadybirdBrowser/ladybird/commit/57130908b35d3a1d18fdbb1f7152d6d9bf46c568) | 18:33:53 | LibJS+LibWeb: Make DOMException hold an [[ErrorData]] slot | 24 | Partially translated | Detailed | libjs/error_object.v; libjs/object.v; libjsdom/dom_exceptions.v; libjsdom/host.v; browserjs/runtime.v |
| [bdd9c98d4411](https://github.com/LadybirdBrowser/ladybird/commit/bdd9c98d44116fca7933adc52318f0a73a6014bb) | 18:19:05 | LibIPC: Move Windows handle serialization into TransportSocketWindows | 7 | Deferred | Message/files | Native IPC transport candidate |
| [94eed3d7084d](https://github.com/LadybirdBrowser/ladybird/commit/94eed3d7084d99e03c3820fe1cb68854c44d3465) | 15:22:44 | CI: Bump dawidd6/action-download-artifact from 19 to 20 | 1 | Not selected (tooling/docs) | Message/files | — |
| [f9933624258d](https://github.com/LadybirdBrowser/ladybird/commit/f9933624258dc944d183e49a624322d9f1d09db1) | 14:53:02 | LibWeb/CSS: Reject trailing tokens inside :host() pseudo-class | 2 | Already covered | Detailed | css/selectors.v |
| [8cd4a19bb0a3](https://github.com/LadybirdBrowser/ladybird/commit/8cd4a19bb0a31f64adf16cdbd171f4cd28d36220) | 14:53:02 | LibWeb/CSS: Parse combinators and compound-selectors separately | 2 | Deferred | Detailed | css/selectors.v |
| [68aa529a1850](https://github.com/LadybirdBrowser/ladybird/commit/68aa529a1850a16e7bc316d317bfe2a93623db14) | 14:53:02 | Tests: Add a test for combinators inside pseudo selectors | 2 | Skipped tests | Message/files | — |
| [c7969858d319](https://github.com/LadybirdBrowser/ladybird/commit/c7969858d3197b67b03327d41a24d0e1f1aa9117) | 14:41:25 | LibJS: Use SharedUtf16String in pattern_bound_names | 3 | Translated | Detailed | libjs/parser_names.v; libjs/declarations.v; libjs/statements.v; libjs/ast.v |
| [1fbf2023c838](https://github.com/LadybirdBrowser/ladybird/commit/1fbf2023c83882543e82bde4b264a496d8afa09d) | 14:41:25 | LibJS: Expand lexer identifier cache to all identifiers | 1 | Already covered | Detailed | libjs/parser_names.v |
| [36fe4d4af32f](https://github.com/LadybirdBrowser/ladybird/commit/36fe4d4af32f88937bf81aec9712a1ce1476a7cd) | 14:41:25 | LibJS: Avoid alloc in ScopeRecord::variable() on cache hit | 1 | Already covered | Detailed | libjs/scope_collector.v; libjs/parser_names.v |
| [1d5e976fbba0](https://github.com/LadybirdBrowser/ladybird/commit/1d5e976fbba02e40637283d27a179b323cb115f9) | 14:41:25 | LibJS: Use SharedUtf16String keys in identifier_groups | 1 | Existing partial | Detailed | libjs/scope_collector.v; libjs/parser_names.v |
| [d566a81b5cd4](https://github.com/LadybirdBrowser/ladybird/commit/d566a81b5cd4b8730e31ab2eabe9de0012932dc9) | 14:41:25 | LibJS: Remove redundant name param from register_identifier | 4 | Existing partial | Detailed | libjs/scope_collector.v; libjs/declarations.v; libjs/statements.v |
| [6e33d36eb57e](https://github.com/LadybirdBrowser/ladybird/commit/6e33d36eb57e29a5e5dce19d939f74b1c323f57a) | 14:41:25 | LibJS: Cache common identifier spellings in the lexer | 10 | Existing partial | Detailed | libjs/parser_names.v; libjs/lexer.v; libjs/scope_collector.v |
| [42b93a85fe64](https://github.com/LadybirdBrowser/ladybird/commit/42b93a85fe64491cd6542b0e932ac7cae6b99690) | 13:31:43 | LibWeb: Remove fallbacks for computing style on disconnected elements | 2 | Deferred | Detailed | css/css.v; css/style_computer.v; css/computed_interpolation.v |
| [8bd1b383ea67](https://github.com/LadybirdBrowser/ladybird/commit/8bd1b383ea67014dbdb4907dd39ca7f15e80b351) | 13:31:43 | LibWeb: Use correct inherited font size when canvas is not connected | 4 | Existing partial | Detailed | html/canvas_text_drawing_styles.v; css/computed_interpolation.v |
| [c0b23c212467](https://github.com/LadybirdBrowser/ladybird/commit/c0b23c2124673390aa53668736df224e122d0cca) | 13:31:43 | LibWeb: Ensure canvas style is updated before absolutizing canvas font | 5 | Deferred | Detailed | html/canvas_text_drawing_styles.v; html/canvas_state.v; html/canvas_rendering_context_2d.v |
| [f72cab149242](https://github.com/LadybirdBrowser/ladybird/commit/f72cab1492420246f2e669ad682a014e291328f6) | 13:31:43 | LibWeb: Respect `font-variant` when setting canvas font | 4 | Translated | Detailed | html/canvas_text_drawing_styles.v; css/font_face_values.v; css/font_key_scratch.v; css/computed_interpolation.v |
| [2b0f94fb6f5c](https://github.com/LadybirdBrowser/ladybird/commit/2b0f94fb6f5c1d6a4a9bd77977813ed3817a86ea) | 13:31:43 | LibWeb: Remove unused method declaration | 1 | Deferred | Message/files | css native owner candidate |
| [df73c0e9b56e](https://github.com/LadybirdBrowser/ladybird/commit/df73c0e9b56e3c3c564187631d4f85029413d29f) | 13:31:43 | LibWeb: Don't unnecessarily absolutize style value | 2 | Already covered | Detailed | css/computed_interpolation.v |
| [20fb7e64bf6e](https://github.com/LadybirdBrowser/ladybird/commit/20fb7e64bf6e29bed579dd73b079cb5ee6eeb340) | 13:31:43 | LibWeb: Store computed canvas context font value | 5 | Deferred | Detailed | html/canvas_text_drawing_styles.v; html/canvas_state.v; css/computed_interpolation.v |
| [7d15916754c1](https://github.com/LadybirdBrowser/ladybird/commit/7d15916754c1d17385bc4536a271ccfb4cb1399f) | 13:31:43 | LibWeb: Use correct LRC for absolutizing canvas font values | 6 | Deferred | Detailed | html/canvas_text_drawing_styles.v; html/canvas_state.v; html/canvas_rendering_context_2d.v |
| [4fcb82143b66](https://github.com/LadybirdBrowser/ladybird/commit/4fcb82143b6692a9b73b0b56ff0f72ec8c8a601b) | 13:31:43 | LibWeb: Disallow tree counting functions in most canvas context setters | 4 | Translated | Detailed | css/parser_value_logic.v; html/canvas_text_drawing_styles.v; html/canvas_fill_stroke_styles.v; html/canvas_rendering_algorithms.v |
| [1fdcea2b7bb5](https://github.com/LadybirdBrowser/ladybird/commit/1fdcea2b7bb5a7133e5aba6b4b1731c4383bbb0b) | 13:31:43 | LibWeb: Disallow `random()` in canvas context value setters | 10 | Translated | Detailed | css/css.v; css/parser_value_logic.v; html/canvas_text_drawing_styles.v; html/canvas_fill_stroke_styles.v; html/canvas_rendering_algorithms.v; html/canvas_gradient.v |
| [3342fc897f63](https://github.com/LadybirdBrowser/ladybird/commit/3342fc897f638e5f4e49d42d4d89da0ad59cbdb1) | 13:31:43 | LibWeb: Serialize `CanvasTextDrawingStyles::font` correctly | 20 | Partially translated | Detailed | html/canvas_text_drawing_styles.v; css/more_style_values.v; html/offscreen_canvas.v; html/canvas_rendering_algorithms.v; browserjs/canvas_host.v |
| [d4978136e8fe](https://github.com/LadybirdBrowser/ladybird/commit/d4978136e8fe6f0b12108b0163da6ce3d77622c4) | 13:31:43 | LibWeb: Remove old comment in `CanvasTextDrawingStyles::set_font` | 1 | Already covered | Detailed | html/canvas_text_drawing_styles.v |
| [27a00f19c5b3](https://github.com/LadybirdBrowser/ladybird/commit/27a00f19c5b397ed507ea40350517854ff6043f0) | 13:31:43 | LibWeb: Update correct value for canvas stroke style setter | 3 | Already covered | Detailed | html/canvas_fill_stroke_styles.v |
| [58801f40c375](https://github.com/LadybirdBrowser/ladybird/commit/58801f40c375e04dd6537619ffe5890abc61872f) | 13:31:43 | Tests: Import a bunch of canvas context font tests | 77 | Skipped tests | Message/files | — |
| [80517124a441](https://github.com/LadybirdBrowser/ladybird/commit/80517124a441cf668a27734e2df5aa597f13ab25) | 13:24:39 | CI: Make input variables to cache actions mandatory | 2 | Not selected (tooling/docs) | Message/files | — |
| [b2e169efc60d](https://github.com/LadybirdBrowser/ladybird/commit/b2e169efc60dcd55712e7789469d91392e718b96) | 13:24:39 | CI: Remove non-existent `download_cache_path` from web benchmarks job | 1 | Not selected (tooling/docs) | Message/files | — |
| [27c4a2e43992](https://github.com/LadybirdBrowser/ladybird/commit/27c4a2e43992f0803f36e94160b48d1c20eef59f) | 13:24:39 | CI: Always pass in `toolchain` to cache actions | 2 | Not selected (tooling/docs) | Message/files | — |
| [3003930c8d01](https://github.com/LadybirdBrowser/ladybird/commit/3003930c8d013f311c0df2c68be802f7ba6dc310) | 13:24:39 | CI: Remove `runner_labels` from custom cache actions | 6 | Not selected (tooling/docs) | Message/files | — |
| [84a977d5f091](https://github.com/LadybirdBrowser/ladybird/commit/84a977d5f091cb81a8ac757f513f8b5141cae509) | 13:24:39 | CI: Remove `ccache_version` input from `cache-restore` action | 1 | Not selected (tooling/docs) | Message/files | — |
| [9518e314c5ec](https://github.com/LadybirdBrowser/ladybird/commit/9518e314c5ecc655fadbe1a02527364b8408b394) | 11:48:38 | LibJS: Handle null console client in group() and group_collapsed() | 1 | Deferred | Detailed | libjsdom/host.v; html/workers.v |
| [afc0f8b49524](https://github.com/LadybirdBrowser/ladybird/commit/afc0f8b49524bbfa00e0f4c6bae8df9851e938fd) | 11:31:54 | LibRegex: Use Unicode ID_Start/ID_Continue for named group names | 4 | Already covered | Detailed | libjs/regex_unicode_property_names.v; libjs/regex_parser_escape.v |
| [554891b033ef](https://github.com/LadybirdBrowser/ladybird/commit/554891b033efddb2fece08b27b68fe3f688dacdb) | 11:30:10 | Documentation: Replace 'default' CMake preset with 'Release' | 1 | Not selected (tooling/docs) | Message/files | — |
| [84e0b7d36f26](https://github.com/LadybirdBrowser/ladybird/commit/84e0b7d36f2620189807e7a3304a4ecfdceb4d68) | 11:03:39 | LibWeb: Increment the fetch generation when cancelling media fetch | 2 | Existing partial | Detailed | html/html_media_element.v; media/playback.v |
| [6a46bcaf35cd](https://github.com/LadybirdBrowser/ladybird/commit/6a46bcaf35cdbdf8ec4a08d1ce39b71869a2dc72) | 11:03:39 | LibWeb: Remove an unused capture in the media data request callback | 1 | Deferred | Detailed | html/html_media_element.v |
| [a19c40aac5ef](https://github.com/LadybirdBrowser/ladybird/commit/a19c40aac5efefb5f2cfd2e4977c7333053271fb) | 11:03:39 | LibWeb: Move closing of incremental media streams to the fetch cancel | 1 | Deferred | Detailed | html/html_media_element.v; media/playback.v |
| [8208d6f3c5a2](https://github.com/LadybirdBrowser/ladybird/commit/8208d6f3c5a2d95fae4bc2951d128e1b4bf6040c) | 11:03:39 | LibMedia: Ignore unknown track types in FFmpegDemuxer | 3 | Already covered | Detailed | native/include/native_ffmpeg_playback_darwin.h; native/include/native_media_linux.h |
| [243465391a0d](https://github.com/LadybirdBrowser/ladybird/commit/243465391a0d36f4ff8c53a51d2c9321ee111037) | 10:59:57 | LibWeb: Cache hardcoded counter styles | 1 | Deferred | Detailed | css/counter_values.v |
| [67e4633638f5](https://github.com/LadybirdBrowser/ladybird/commit/67e4633638f500283fc5951ac76c43c3ffe3a3be) | 09:37:05 | LibWeb/CSS: Make SelectorEngine more compatible with AbstractElement | 1 | Deferred | Detailed | css/selectors.v; dom/shadow_mutation_misc.v |
| [73e602f921e8](https://github.com/LadybirdBrowser/ladybird/commit/73e602f921e808ee2327520e845ca2fe1fdb5612) | 09:37:05 | LibWeb/CSS: Rename internal `matches()` functions | 1 | Deferred | Detailed | css/selectors.v |
| [f11207fee1a1](https://github.com/LadybirdBrowser/ladybird/commit/f11207fee1a1615aefdc579ba84d8980b1417516) | 09:37:05 | LibWeb/CSS: Pass AbstractElement to SelectorEngine::matches | 8 | Deferred | Detailed | css/selectors.v; css/style_scope_cache.v; dom/shadow_mutation_misc.v |
| [43f0b2845d17](https://github.com/LadybirdBrowser/ladybird/commit/43f0b2845d179598044d776bfc3708514a25fa2e) | 09:37:05 | LibWeb/CSS: Rename Selector::pseudo_element() to target_pseudo_element() | 3 | Already covered | Detailed | css/selectors.v; css/style_scope_cache.v |
| [492cfc58d9e4](https://github.com/LadybirdBrowser/ladybird/commit/492cfc58d9e4e7edc19caa7401706460b3d5fa19) | 09:37:05 | LibWeb/CSS: Add flags for element-backed & tree-abiding pseudo-elements | 3 | Deferred | Detailed | css/selectors.v |
| [b23aa385467a](https://github.com/LadybirdBrowser/ladybird/commit/b23aa385467ac8198383d1bb9235fc9ed3294889) | 07:57:53 | AK: Adopt mimalloc v2 as main allocator | 27 | Deferred | Message/files | libjs native owner candidate |
| [648ececa622a](https://github.com/LadybirdBrowser/ladybird/commit/648ececa622ad04884c6199e79dd6c02a79e2260) | 03:10:40 | LibWeb: Remove unused `ran_media_element_task` variable | 2 | Already covered | Detailed | html/html_media_element.v |
| [d4e084117635](https://github.com/LadybirdBrowser/ladybird/commit/d4e08411763597152a78e8e3dc6382fe912deb6a) | 02:49:51 | Meta: Update flatpak commit for Skia | 1 | Not selected (tooling/docs) | Message/files | — |
| [c0c3b2473d67](https://github.com/LadybirdBrowser/ladybird/commit/c0c3b2473d67508abea19a3ebf87ce2a53e6135e) | 02:08:30 | LibWeb: Don't allocate nested DisplayList for `background-clip: text` | 1 | Deferred | Message/files | painting native owner candidate |
| [a62931784037](https://github.com/LadybirdBrowser/ladybird/commit/a62931784037aac7c9f32471d67b9a56ff0186ba) | 01:27:50 | Base: Use native light dismiss for settings dialogs | 1 | Deferred | Message/files | V/UI2 application owner candidate |
| [48c3dda3fe4f](https://github.com/LadybirdBrowser/ladybird/commit/48c3dda3fe4f303e52bcc879bb08c47da3114921) | 01:03:38 | Tests: Delete the database when indexeddb-commit-error-event-order ends | 1 | Skipped tests | Message/files | — |
| [55262fb6a3de](https://github.com/LadybirdBrowser/ladybird/commit/55262fb6a3de06794c70b7875f03656072b3f60c) | 01:03:38 | LibWeb: Close IDB connections when the page is destroyed | 3 | Partially translated | Detailed | html/window_or_worker_global_scope.v; html/window_context.v; indexeddb/database.v; indexeddb/algorithm_operations.v; indexeddb/internal_operations.v; browserjs/indexed_db_binding_jsc.c.v; html/event_loop.v; indexeddb/transaction.v |
| [61b9be47ce12](https://github.com/LadybirdBrowser/ladybird/commit/61b9be47ce12db7e9f59876cb5a4bb17487e6fd8) | 01:03:38 | LibWeb: Open waiting IDB connections when the previous one is GCed | 4 | Deferred | Detailed | indexeddb/database.v; indexeddb/internal_operations.v; indexeddb/global_context.v |
| [ed8ba673de2c](https://github.com/LadybirdBrowser/ladybird/commit/ed8ba673de2c41f040728c6572f990120542ee44) | 01:03:38 | LibWeb: Add internals.gcAsync() to run collection with an emptier stack | 3 | Skipped tests | Message/files | Native integration candidate |
| [c64d27665326](https://github.com/LadybirdBrowser/ladybird/commit/c64d276653264ab153a9d9a8d148c92036863545) | 01:03:38 | LibWeb: Make IDB connections weakly-referenced by their database | 2 | Deferred | Detailed | indexeddb/database.v; indexeddb/internal_operations.v |
| [41bf133d3cf6](https://github.com/LadybirdBrowser/ladybird/commit/41bf133d3cf65a16b1e148f6d12cb88307508257) | 01:03:38 | LibWeb: Dissociate IndexedDB connections after they've been closed | 2 | Already covered | Detailed | indexeddb/database.v; indexeddb/internal_operations.v |
| [4735908d4173](https://github.com/LadybirdBrowser/ladybird/commit/4735908d41734badbfdf0cd971fb375c7cbdc671) | 00:41:29 | LibWeb: Make ViewportPaintable::visual_context_tree() return reference | 4 | Deferred | Detailed | layout/typed_paint_adapter.v; painting/display_list.v |

### 2026-04-07

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [d9eec0d204aa](https://github.com/LadybirdBrowser/ladybird/commit/d9eec0d204aabb7029a5ee48da04d68fdf47eea3) | 13:09:43 | LibWeb: Replace ScrollStateSnapshotByDisplayList with a plain snapshot | 7 | Deferred | Message/files | html native owner candidate |
| [ad2ee4fe7ac8](https://github.com/LadybirdBrowser/ladybird/commit/ad2ee4fe7ac883a5c99d6590014616dbc1a3fb64) | 13:09:43 | LibWeb: Rasterize each Navigable independently on its own thread | 8 | Deferred | Message/files | html native owner candidate |
| [115531eef1cb](https://github.com/LadybirdBrowser/ladybird/commit/115531eef1cbaf7d26a71f58abd64496b6104eb5) | 13:09:43 | LibWeb: Sort update-the-rendering docs per HTML spec | 3 | Already covered | Detailed | html/event_loop.v; dom/document.v; html/window_context.v |

### 2026-04-06

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [199fcaa0e8cd](https://github.com/LadybirdBrowser/ladybird/commit/199fcaa0e8cddfaf674c8c63967a46203f9ec32c) | 22:50:31 | Tests: Skip flaky sizes attribute parsing tests for now | 1 | Skipped tests | Message/files | — |
| [af03e07f90bd](https://github.com/LadybirdBrowser/ladybird/commit/af03e07f90bd119367241f7ca6998dbb79dc877b) | 10:35:12 | LibWeb: Clamp replaced element min/max sizes in the content box space | 11 | Already covered | Detailed | layout/replaced_sizing.v |
| [a5dd857380f3](https://github.com/LadybirdBrowser/ladybird/commit/a5dd857380f3a129e6c8df3e5dc4095a51a6ddf5) | 10:07:45 | LibWeb: Fix XML processing instruction placement | 3 | Already covered | Detailed | dom/document.v; html/xml_parser.v; xmlcompat/parser.v |

### 2026-04-05

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [a2e735b94c88](https://github.com/LadybirdBrowser/ladybird/commit/a2e735b94c88676b3fc95c820825124eb1a10bb5) | 21:38:38 | LibWeb: Fire unhandled dedicated worker exceptions on the parent global | 12 | Already covered | Detailed | html/window_or_worker_global_scope.v; html/workers.v; page/worker_reporting_boundary.v; browserjs/worker_agent_runtime_jsc.c.v |
| [e15b1a33cbb8](https://github.com/LadybirdBrowser/ladybird/commit/e15b1a33cbb81c0c19074a11d206a2e82c90bea7) | 20:01:18 | LibWeb: Parse sizes media conditions per HTML | 8 | Existing partial | Detailed | css/parser_value_logic.v; css/media_queries.v; css/css.v; html/source_set.v |
| [f1625f42751b](https://github.com/LadybirdBrowser/ladybird/commit/f1625f42751b07202668740bb81450d787de219d) | 20:01:18 | LibWeb: Import sizes attribute WPT coverage | 10 | Skipped tests | Message/files | — |
| [ae94b2e1a60f](https://github.com/LadybirdBrowser/ladybird/commit/ae94b2e1a60f1dfcca9f3a26f8d028f4a6bac174) | 18:15:24 | LibWeb: Remove debug log for unimplemented Navigator.maxTouchPoints | 1 | Already covered | Detailed | html/navigator.v |
| [cfe7ddc80588](https://github.com/LadybirdBrowser/ladybird/commit/cfe7ddc80588bbca526bd2ba9433ba6fb40d7e4e) | 15:34:42 | LibWeb: Add support for handling drag-and-drop events of DOM elements | 6 | Existing partial | Detailed | page/drag_and_drop.v; page/event_handler.v; page/dom_pointer_events.v |
| [b7076c366d5f](https://github.com/LadybirdBrowser/ladybird/commit/b7076c366d5fb0aea2c04aacfe3d1b63eed4b58d) | 15:34:42 | LibWeb: Work around a spec bug regarding cancelling dragenter events | 5 | Existing partial | Detailed | page/drag_and_drop.v; page/event_handler.v |
| [dafb5cbe0504](https://github.com/LadybirdBrowser/ladybird/commit/dafb5cbe0504d2a1917d46f95ce295855fbd9aa8) | 15:34:42 | LibWeb: Add a method to traverse inclusive ancestors by type | 1 | Deferred | Detailed | dom/node.v; page/drag_and_drop.v |
| [3d2a2ebaa9e7](https://github.com/LadybirdBrowser/ladybird/commit/3d2a2ebaa9e739416494d8b07f03ff49e175dfd6) | 15:34:42 | LibWeb: Add missing include to DragAndDropEventHandler.h | 1 | Not selected (tooling/docs) | Detailed | page/drag_and_drop.v |
| [b5678c00bdce](https://github.com/LadybirdBrowser/ladybird/commit/b5678c00bdceb693edae99d1aa65337b6fe99dc3) | 14:17:29 | Meta: Disallow PR descriptions entirely generated by AI | 1 | Not selected (tooling/docs) | Message/files | — |
| [bb0f244667dd](https://github.com/LadybirdBrowser/ladybird/commit/bb0f244667dd90d7babde27bd952deeee6e91e42) | 11:57:58 | LibWeb: Remove ShadowRealm HTML integration | 71 | Existing partial | Detailed | html/workers.v; html/scripting_runtime.v; libjs/realm.v |
| [f27bc38aa7c8](https://github.com/LadybirdBrowser/ladybird/commit/f27bc38aa7c8db70ca9e40dccdf1fda6c7e98182) | 11:57:58 | Everywhere: Remove ShadowRealm support | 57 | Existing partial | Detailed | html/workers.v; libjs/realm.v |
| [e2e3c7fcdf4f](https://github.com/LadybirdBrowser/ladybird/commit/e2e3c7fcdf4ff33f2f982a4bddec008426b3c744) | 10:34:28 | LibWeb: Rebuild counter style cache lazily | 8 | Already covered | Detailed | css/counter_values.v; css/style_scope_cache.v |
| [0b5ef8fa22a6](https://github.com/LadybirdBrowser/ladybird/commit/0b5ef8fa22a603af2114d6ce3bb856ef5e576975) | 10:34:28 | LibWeb: Invalidate styles after constructable sheet updates | 5 | Already covered | Detailed | css/cssom_rules.v; css/adopted_style_sheets.v |
| [1bfcf49ffe42](https://github.com/LadybirdBrowser/ladybird/commit/1bfcf49ffe42f38f80051100f4f847a7b1b117de) | 08:42:32 | LibWeb: Honor reversed axes for flex overflow | 7 | Existing partial | Detailed | layout/overflow.v; layout/flex_formatting_context.v |
| [91e7218c2271](https://github.com/LadybirdBrowser/ladybird/commit/91e7218c22712c86b0a4f20ef36094a3f3d7e3d8) | 07:52:25 | LibWeb/HTML: Enforce CORS-mode fetch when fetching Worker script | 4 | Already covered | Detailed | html/scripting_fetching.v; html/worker_constructor_csp.v; browserjs/worker_script_fetcher.v |
| [c1f29993cf06](https://github.com/LadybirdBrowser/ladybird/commit/c1f29993cf065c98c7ad9cf6531b76e6a387ab54) | 07:52:25 | Tests/LibWeb: Run two cross origin fetching Worker tests from WPT server | 1 | Skipped tests | Message/files | — |
| [2c728abd9fb7](https://github.com/LadybirdBrowser/ladybird/commit/2c728abd9fb710140410c3da93879ab2d7400cb6) | 07:19:37 | Tests: Use wider test string in FontFace arraybuffer matching test | 1 | Skipped tests | Message/files | — |
| [7f4600f0e92b](https://github.com/LadybirdBrowser/ladybird/commit/7f4600f0e92bf4fd7f7630f79af1233b44282e4a) | 00:09:39 | LibWeb: Apply newTarget prototype in legacy factory constructors | 6 | Deferred | Detailed | bindings/audio_constructor.v; bindings/image_constructor.v; bindings/option_constructor.v; bindings/intrinsics.v; libjsdom/html_element_interfaces.v |
| [85765ccb5c9b](https://github.com/LadybirdBrowser/ladybird/commit/85765ccb5c9b9cd6cb5e5a003b0c84e9785ab968) | 00:09:39 | LibWeb: Factor newTarget prototype setup into WebIDL helper | 2 | Existing partial | Detailed | bindings/intrinsics.v; bindings/interface_object.v |

### 2026-04-04

| Commit | Time | Upstream title | Files | Disposition | Review | Native owner or candidate |
| --- | --- | --- | ---: | --- | --- | --- |
| [5b584fde1d07](https://github.com/LadybirdBrowser/ladybird/commit/5b584fde1d0794e25d24a96070fe671a5e11bd48) | 22:13:35 | LibWeb: Register JS-created FontFace objects for font matching | 10 | Existing partial | Detailed | css/font_face_values.v; css/font_face_precedence.v |
| [d0b1482e8037](https://github.com/LadybirdBrowser/ladybird/commit/d0b1482e8037047627d52d98a2bf012b169baf3e) | 22:13:35 | LibWeb: Consolidate OwnFontFaceKey and FontFaceKey into a single type | 2 | Already covered | Detailed | css/font_face_values.v |
| [333df3b399ca](https://github.com/LadybirdBrowser/ladybird/commit/333df3b399cabc270c09ee030d2e8743dc00bcc9) | 22:13:35 | LibWeb: Cache parsed font descriptors on FontFace objects | 2 | Existing partial | Detailed | css/font_face_values.v |
| [9526dfbef3b7](https://github.com/LadybirdBrowser/ladybird/commit/9526dfbef3b758f929bcb4c7c9356dd8ee521835) | 22:03:22 | LibWeb: Use fragment extents for orthogonal inline widths | 9 | Existing partial | Detailed | layout/line_box.v; layout/inline_formatting_context.v; layout/intrinsic_sizing.v; layout/formatting_context_helpers.v |
| [eb8943cd55b9](https://github.com/LadybirdBrowser/ladybird/commit/eb8943cd55b9d5d6f40c860806584fd1df2ac456) | 21:36:58 | Tests: Remove imported WPT tests that have been deleted upstream | 139 | Skipped tests | Message/files | — |
| [504a8e6d1d34](https://github.com/LadybirdBrowser/ladybird/commit/504a8e6d1d34020d49235e0e0c5457b92a301885) | 21:36:58 | Tests: Resync imported WPT tests | 306 | Skipped tests | Message/files | — |
| [dda3cb99b7e1](https://github.com/LadybirdBrowser/ladybird/commit/dda3cb99b7e14c6bda50241695c049ee6882f259) | 21:36:58 | Tests: Remove `background-image` workaround from imported WPT tests | 15 | Skipped tests | Message/files | — |
| [b11f30b32eff](https://github.com/LadybirdBrowser/ladybird/commit/b11f30b32eff7c5e7baf6e84d0a432975631486d) | 15:54:18 | LibWeb: Implement Navigator.getBattery more to spec & mark experimental | 2 | Existing partial | Detailed | html/navigator.v; libjsdom/navigator.v |
| [22dc7808aeba](https://github.com/LadybirdBrowser/ladybird/commit/22dc7808aebae08b3dde117419a19005d8be60cb) | 14:23:06 | UI/AppKit: Handle cmd+left mouse clicks on bookmarks | 2 | Deferred | Message/files | V/UI2 bookmark owner candidate |
| [f69ed86da663](https://github.com/LadybirdBrowser/ladybird/commit/f69ed86da6639df807c267dc9d2ec8e47d8c9a60) | 14:23:06 | UI/AppKit: Rename a couple bookmarks bar fields to match Qt | 3 | Not selected (tooling/docs) | Message/files | V/UI2 bookmark owner candidate |
| [0b36c867f991](https://github.com/LadybirdBrowser/ladybird/commit/0b36c867f991efaca667006b359433a5f3fe8e26) | 14:23:06 | UI/Qt: Handle middle and ctrl+left mouse clicks on bookmarks | 2 | Deferred | Message/files | V/UI2 bookmark owner candidate |
| [6e75c40233a6](https://github.com/LadybirdBrowser/ladybird/commit/6e75c40233a6fe3f0c3c9ea832bb769bf0c9f3c1) | 14:23:06 | UI/Qt: Reorganize bookmark bar mouse event handling a bit | 3 | Not selected (tooling/docs) | Message/files | V/UI2 bookmark owner candidate |
| [c4c9ed2bb3bc](https://github.com/LadybirdBrowser/ladybird/commit/c4c9ed2bb3bc6f27c94830f364b95b659c1e981f) | 14:23:06 | LibWebView: Add bookmark context menu items to open/copy bookmark URLs | 2 | Deferred | Message/files | V/UI2 bookmark owner candidate |
| [9450fcb2b086](https://github.com/LadybirdBrowser/ladybird/commit/9450fcb2b086c045417d8d42389393093fe2d18a) | 12:35:50 | LibWeb: Fix grid abspos descendant placement | 14 | Already covered | Detailed | layout/grid_formatting_context.v; layout/grid_abspos_axis.v; layout/absolute_positioning.v |
| [e2e8c044465e](https://github.com/LadybirdBrowser/ladybird/commit/e2e8c044465e01a1fdcb699707612e715b29f7e3) | 12:35:50 | LibWeb: Add grid abspos descendant regression test | 2 | Skipped tests | Message/files | — |
| [6994463b1c9f](https://github.com/LadybirdBrowser/ladybird/commit/6994463b1c9f1a4e08ae6a2084326788f71cf124) | 12:35:50 | LibWeb: Rerun row sizing for auto-height grids | 5 | Existing partial | Detailed | layout/grid_cyclic_percentages.v; layout/grid_formatting_context.v |
| [f84edd81730e](https://github.com/LadybirdBrowser/ladybird/commit/f84edd81730e06bbbe40eee2e629f018b509e192) | 10:12:00 | LibRegex: Fix legacy backreference fallback digit 8 or 9 | 2 | Already covered | Detailed | libjs/regex_parser_escape.v |
| [54757e358662](https://github.com/LadybirdBrowser/ladybird/commit/54757e3586623a53c28aee1768dc124b1e02956f) | 09:30:55 | LibWeb: Don't force replace history handling for iframe src changes | 5 | Already covered | Detailed | html/embedded_content_elements.v; html/legacy_elements.v; html/navigable.v |
| [0914cd07c32c](https://github.com/LadybirdBrowser/ladybird/commit/0914cd07c32c57209e285e768af451facb46ec08) | 09:30:55 | LibWeb: Add internals.dumpSessionHistory() for navigation testing | 3 | Skipped tests | Message/files | Native integration candidate |
| [666ce0f85436](https://github.com/LadybirdBrowser/ladybird/commit/666ce0f854361ab698f54a7e7b4a02bf7787d52c) | 01:13:15 | LibMedia: Deal with tracks being toggled during seeks properly | 6 | Deferred | Detailed | html/html_media_element.v; html/media_tracks.v; media/playback.v |

## Detailed source reviews

### [4ad800b5944f](https://github.com/LadybirdBrowser/ladybird/commit/4ad800b5944f7bb0a5ecd2b7da26a753d8ff0be6) — RequestServer: Use correct request map for stale-while-revalidate cookie

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 9 total; 7 non-test paths.
- **Upstream production paths:** `Libraries/LibRequests/RequestClient.cpp`; `Libraries/LibRequests/RequestClient.h`; `Services/RequestServer/ConnectionFromClient.cpp`; `Services/RequestServer/ConnectionFromClient.h`; `Services/RequestServer/Request.cpp`; `Services/RequestServer/RequestClient.ipc`; `Services/RequestServer/RequestServer.ipc`.
- **Native evidence:** `requestserver/curl_request.v`; `requestserver/curl_connection.v`; `requestserver/response_cache.v`.

Read all seven production patches. Native CurlRequest synchronously obtains a Cookie header for its own request before inserting it into the single connection requests_ map. The optional native response-cache provider is a lookup boundary; the upstream RequestServer IPC state machine and separate background-revalidation map are not translated. The exact wrong-map cookie reply defect is absent from this adapter, but SWR/IPC owner migration remains deferred.

### [09e829972183](https://github.com/LadybirdBrowser/ladybird/commit/09e829972183345904c4e4ee9df7a36b15ed59f2) — RequestServer: Move Request::Type enum to its own file

- **Disposition:** Not selected (tooling/docs).
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 4 non-test paths.
- **Upstream production paths:** `Services/RequestServer/ConnectionFromClient.cpp`; `Services/RequestServer/Request.cpp`; `Services/RequestServer/Request.h`; `Services/RequestServer/RequestType.h`.
- **Native evidence:** `requestserver/curl_request.v`; `requestserver/curl_connection.v`.

Read all four production patches. Upstream only moves and renames the Fetch/Connect/BackgroundRevalidation enum for the subsequent IPC cookie routing change. Native curl request ownership has no corresponding enum or dual IPC maps; no independent native behavior change selected.

### [f317debd98ed](https://github.com/LadybirdBrowser/ladybird/commit/f317debd98ed37df3b44e307f87298d5a567b2b8) — LibWeb: Distinguish omitted and null Animation timeline arguments

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 5 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Animations/Animatable.cpp`; `Libraries/LibWeb/Animations/Animation.cpp`; `Libraries/LibWeb/Animations/Animation.idl`.
- **Native evidence:** `animations/animation.v`; `animations/animatable.v`.

construct_animation already chooses the default timeline only when argument_count < 2, and internal animation creation passes its explicit timeline directly. The generic construct_impl has no Realm/argument-count owner; binding integration is not claimed by the uncalled native helper. No edit.

### [392e0958363f](https://github.com/LadybirdBrowser/ladybird/commit/392e0958363f0ff21cf032831e3c13ca33ecc074) — LibWeb: Remove uneeded ExceptionOr for Animation constructor

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Animations/Animatable.cpp`; `Libraries/LibWeb/Animations/Animation.cpp`; `Libraries/LibWeb/Animations/Animation.h`.
- **Native evidence:** `animations/animation.v`; `animations/animatable.v`.

Native create/construct_impl already return Animation pointers directly, without an exception-result wrapper. Internal animation creation is already direct.

### [bf15cabbc0d9](https://github.com/LadybirdBrowser/ladybird/commit/bf15cabbc0d938d99e8aca99eb6b15a0f19cf25c) — LibJS: Remove Utf16String.h

- **Disposition:** Not selected (tooling/docs).
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Runtime/Utf16String.h`.
- **Native evidence:** `libjs/utf16_utils.v`.

Upstream removes an unused C++ UTF-16 header. Vox retains an actively used native Utf16String representation; there is no corresponding dead header to remove. No production behavior change selected.

### [de10db6da3c5](https://github.com/LadybirdBrowser/ladybird/commit/de10db6da3c5547c8b96614cb15d27bc69c3ae4a) — LibWeb: Remove unused `interpolate_length_percentage{_auto}` methods

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Interpolation.cpp`; `Libraries/LibWeb/CSS/Interpolation.h`.
- **Native evidence:** `css/computed_interpolation.v`.

The native LengthPercentage interpolation helpers remain used by size/grid and other structured interpolation paths. The source removes unused C++ helpers after an ownership migration; deleting still-used V helpers would regress that path.

### [1e36ccad0d9e](https://github.com/LadybirdBrowser/ladybird/commit/1e36ccad0d9e5b7ce566820ecd49b47dc6fbd2f3) — LibWeb: Remove unused `PercentageOr` classes

- **Disposition:** Deferred.
- **Review depth:** Selected production patches.
- **Changed files:** 9 total; 9 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Angle.cpp`; `Libraries/LibWeb/CSS/Angle.h`; `Libraries/LibWeb/CSS/Frequency.cpp`; `Libraries/LibWeb/CSS/Frequency.h`; `Libraries/LibWeb/CSS/Parser/Parser.h`; `Libraries/LibWeb/CSS/Parser/ValueParsing.cpp`; `Libraries/LibWeb/CSS/PercentageOr.h`; `Libraries/LibWeb/CSS/Time.cpp`; `Libraries/LibWeb/CSS/Time.h`.
- **Native evidence:** `css/css.v`; `css/parser_value_logic.v`.

V still exposes AnglePercentage/FrequencyPercentage/TimePercentage/NumberPercentage and associated native conversions. The C++ PercentageOr cleanup depends on its different completed StyleValue migration; no mechanical deletion.

### [d25f86da668a](https://github.com/LadybirdBrowser/ladybird/commit/d25f86da668a164c46002f44ce1b5a53f5f260e3) — LibWeb: Remove unused `CSS::Parser::Dimension`

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Parser/Dimension.h`; `Libraries/LibWeb/CSS/Parser/Parser.h`; `Libraries/LibWeb/CSS/Parser/ValueParsing.cpp`.
- **Native evidence:** `css/parser_value_logic.v`; `css/css.v`.

Native parse_dimension and Dimension adapters remain in the current parser API. The upstream unused-C++-class deletion is deferred pending a full native caller/API cleanup, without changing accepted grammar.

### [1931636ac30f](https://github.com/LadybirdBrowser/ladybird/commit/1931636ac30f88ecaa657f523c1b1725c764e01a) — LibWeb: Support auto-scrolling contains when the middle mouse is pressed

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 8 total; 8 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CMakeLists.txt`; `Libraries/LibWeb/Forward.h`; `Libraries/LibWeb/Page/EventHandler.cpp`; `Libraries/LibWeb/Page/EventHandler.h`; `Libraries/LibWeb/Page/MiddleButtonScrollHandler.cpp`; `Libraries/LibWeb/Page/MiddleButtonScrollHandler.h`; `Libraries/LibWeb/Painting/PaintableBox.cpp`; `Libraries/LibWeb/Painting/PaintableBox.h`.
- **Native evidence:** `page/middle_button_scroll.v`; `page/event_handler.v`; `page/event_entry_points.v`.

Native middle-button handler already retains origin/fractional delta, uses the 15px dead zone and capped 16ms scrolling, and suppresses clicks after scrolling. Scrollable ancestor selection uses InputTarget snapshots and returns ScrollTick to its embedder; the source live paintable traversal, viewport indicator recording and actual timer/scroll publication are not all represented. Preserve newer native dead-zone and teardown rules.

### [60a68a725b2a](https://github.com/LadybirdBrowser/ladybird/commit/60a68a725b2adb4d310e0e1307fc124cf2067e5a) — LibWeb: Make AutoScrollHandler's auto_scroll_paintable helper public

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Page/AutoScrollHandler.cpp`; `Libraries/LibWeb/Page/AutoScrollHandler.h`.
- **Native evidence:** `page/auto_scroll.v`.

Public AutoScrollHandler.auto_scroll_layout_node already resolves the document scrolling element to its viewport layout node and other elements to their committed node, requiring paintables. This is the native shared-owner equivalent of exposing auto_scroll_paintable; no C++ visibility edit applies.

### [c301a2196059](https://github.com/LadybirdBrowser/ladybird/commit/c301a219605943662cbef6701c72e238e78d0829) — LibJS: Skip preserving zero-argument call callees

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 11 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Rust/src/bytecode/codegen.rs`.
- **Native evidence:** `libjs/bytecode_generator.v`; `libjs/optional_chain_execution.v`; `libjs/local_operands.v`.

Native call generation passes arguments_might_contain_assignment(arguments) into retained-reference handling. Empty arguments return false, so call_reference_retained uses the existing local operand without a preservation move. Assignment-capable arguments retain the safeguard.

### [3a08f7b95f86](https://github.com/LadybirdBrowser/ladybird/commit/3a08f7b95f86ec02e40f84cad56956bd7530f594) — LibJS: Drop dead entry GetLexicalEnvironment loads

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 135 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Rust/src/bytecode/generator.rs`; `Libraries/LibJS/Rust/src/lib.rs`.
- **Native evidence:** `libjs/instruction.v`; `libjs/bytecode_generator.v`; `libjs/interpreter.v`.

Native bytecode has no GetLexicalEnvironment opcode or synthetic entry load. Execution frames hold lexical environments directly, avoiding the specific redundant operation removed upstream. This is representation-level equivalence for this removal, not whole-bytecode parity.

### [88d4d1b1a61e](https://github.com/LadybirdBrowser/ladybird/commit/88d4d1b1a61e6df8ac5ab1b22ec54c30fe8001bc) — LibWeb: Use VM helpers for execution context access

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 6 total; 6 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Bindings/MainThreadVM.cpp`; `Libraries/LibWeb/DOM/EventTarget.cpp`; `Libraries/LibWeb/HTML/ErrorInformation.cpp`; `Libraries/LibWeb/HTML/EventLoop/EventLoop.cpp`; `Libraries/LibWeb/HTML/Parser/HTMLParser.cpp`; `Libraries/LibWeb/HTML/Scripting/Environments.cpp`.
- **Native evidence:** `libjs/vm.v`; `html/event_loop.v`; `html/scripting_runtime.v`; `libjsdom/inline_event_handlers.v`.

Native VM execution-context helpers and event-loop empty-context checks already exist, including the running-context check. HTML uses a separate ScriptingRealm facade. Inspected VM/event-loop/script/event-handler paths; no complete migration of the upstream C++ callers is claimed.

### [9af5508aef96](https://github.com/LadybirdBrowser/ladybird/commit/9af5508aef9695e536ee50830e0da5f1dfa8fe2c) — LibJS: Split inline frames from execution context stack

- **Disposition:** Existing partial.
- **Review depth:** Selected production patches.
- **Changed files:** 6 total; 5 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Bytecode/Interpreter.cpp`; `Libraries/LibJS/Runtime/AsyncGenerator.cpp`; `Libraries/LibJS/Runtime/ExecutionContext.h`; `Libraries/LibJS/Runtime/VM.cpp`; `Libraries/LibJS/Runtime/VM.h`.
- **Native evidence:** `libjs/vm.v`; `libjs/interpreter.v`.

Reviewed selected upstream VM.cpp, ExecutionContext.h and Interpreter.cpp patches. Native VM already has a running context, previous_running chain, traversal, save/restore and GC roots. Upstream inline-frame calling ABI is distinct; VM.h/AsyncGenerator integration was not fully reviewed or translated.

### [2ca7dfa64920](https://github.com/LadybirdBrowser/ladybird/commit/2ca7dfa64920289374f6f526cfcb3b991dccedb9) — LibJS: Move bytecode interpreter state to VM

- **Disposition:** Existing partial.
- **Review depth:** Selected production patches.
- **Changed files:** 37 total; 36 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/AsmIntGen/src/codegen_aarch64.rs`; `Libraries/LibJS/AsmIntGen/src/codegen_x86_64.rs`; `Libraries/LibJS/AsmIntGen/src/main.rs`; `Libraries/LibJS/Bytecode/AsmInterpreter/AsmInterpreter.cpp`; `Libraries/LibJS/Bytecode/AsmInterpreter/AsmInterpreter.h`; `Libraries/LibJS/Bytecode/AsmInterpreter/gen_asm_offsets.cpp`; `Libraries/LibJS/Bytecode/Debug.h`; `Libraries/LibJS/Bytecode/Interpreter.cpp`; `Libraries/LibJS/Bytecode/Interpreter.h`; `Libraries/LibJS/Contrib/Test262/262Object.cpp`; `Libraries/LibJS/Forward.h`; `Libraries/LibJS/Runtime/AbstractOperations.cpp`; `Libraries/LibJS/Runtime/AsyncFunctionDriverWrapper.h`; `Libraries/LibJS/Runtime/AsyncGenerator.cpp`; `Libraries/LibJS/Runtime/AsyncGenerator.h`; `Libraries/LibJS/Runtime/ECMAScriptFunctionObject.cpp`; `Libraries/LibJS/Runtime/ECMAScriptFunctionObject.h`; `Libraries/LibJS/Runtime/ExecutionContext.h`; `Libraries/LibJS/Runtime/GeneratorObject.cpp`; `Libraries/LibJS/Runtime/GeneratorObject.h`; `Libraries/LibJS/Runtime/NativeFunction.cpp`; `Libraries/LibJS/Runtime/NativeJavaScriptBackedFunction.cpp`; `Libraries/LibJS/Runtime/VM.cpp`; `Libraries/LibJS/Runtime/VM.h`; `Libraries/LibJS/SourceTextModule.cpp`; `Libraries/LibTest/JavaScriptTestRunner.h`; `Libraries/LibTest/JavaScriptTestRunnerMain.cpp`; `Libraries/LibWeb/HTML/Scripting/ClassicScript.cpp`; `Meta/Lagom/Fuzzers/FuzzJs.cpp`; `Meta/Lagom/Fuzzers/FuzzilliJs.cpp`; `Meta/generate-libjs-bytecode-def-derived.py`; `Services/WebContent/main.cpp`; `UI/Android/src/main/cpp/WebContentService.cpp`; `Utilities/js.cpp`; `Utilities/test262-runner.cpp`; `Utilities/wasm.cpp`.
- **Native evidence:** `libjs/vm.v`; `libjs/interpreter.v`.

Reviewed upstream VM.h/VM.cpp and removed Interpreter.h. Native VM already owns interpreter execution state and run helpers, but the 32-file upstream change also migrates C++/Rust/assembly glue. That ABI and all its callers were not translated or declared equivalent.

### [ff5273084d1a](https://github.com/LadybirdBrowser/ladybird/commit/ff5273084d1a5fe36e90ec6438a6e5b3887c1b99) — LibWeb: Serialize external content surface clears

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/RenderingThread.cpp`.
- **Native evidence:** `html/rendering_thread.v`; `painting/display_list.v`.

The source locks a shared Skia Ganesh backend around an external backing-store clear. Native RenderingSurface.clear_transparent updates the command model, with actual execution supplied by embedder hooks; it does not own the source Skia context or lock. Backend synchronization migration is not claimed.

### [149ac3e67468](https://github.com/LadybirdBrowser/ladybird/commit/149ac3e67468dc60f608dd44a11c92bd1cf150a4) — LibFileSystem: Preserve copy flags when recursing into directories

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibFileSystem/FileSystem.cpp`.
- **Native evidence:** No exact translated owner identified; search boundary is stated below.

Read the complete one-line production fix: recursive copy_directory receives the caller's link_mode and preserve_mode. Searched native V production sources for copy_file_or_directory, copy_directory, LinkMode and PreserveMode and found no matching translated filesystem owner. A future directory-copy owner must preserve both flags recursively; no broad OS/filesystem parity claim.

### [482e5e770fda](https://github.com/LadybirdBrowser/ladybird/commit/482e5e770fdaf539c96ee86f9ed41c4e17ed064c) — LibWeb: Let flexbox stretch auto-width text inputs

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 7 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLInputElement.cpp`.
- **Native evidence:** `html/html_input_element.v`; `layout/special_boxes.v`; `layout/flex_formatting_context.v`.

V leaves text-input computed width:auto intact. The size attribute is resolved as intrinsic auto-content metrics in text_input_auto_content_box_size, rather than rewritten to a definite style width, preserving flex stretching eligibility.

### [3e18136a8cec](https://github.com/LadybirdBrowser/ladybird/commit/3e18136a8cec95f5e74efa53c4b654c06f741307) — LibJS: Add a String.fromCharCode builtin opcode

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 11 total; 9 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Bytecode/AsmInterpreter/AsmInterpreter.cpp`; `Libraries/LibJS/Bytecode/AsmInterpreter/asmint.asm`; `Libraries/LibJS/Bytecode/AsmInterpreter/gen_asm_offsets.cpp`; `Libraries/LibJS/Bytecode/Builtins.h`; `Libraries/LibJS/Bytecode/Bytecode.def`; `Libraries/LibJS/Bytecode/Interpreter.cpp`; `Libraries/LibJS/Runtime/StringConstructor.cpp`; `Libraries/LibJS/Runtime/StringConstructor.h`; `Libraries/LibJS/Rust/src/bytecode/codegen.rs`.
- **Native evidence:** `libjs/string_code_units.v`; `libjs/instruction.v`; `libjs/bytecode_generator.v`.

Native String.fromCharCode already performs ToUint16 conversion and uses string caching. Native Instruction/call generation do not include the upstream dedicated builtin opcode or assembly callee-identity guards. Existing semantics do not establish the new fast path.

### [ce8f92cf6a7a](https://github.com/LadybirdBrowser/ladybird/commit/ce8f92cf6a7a88b4e164448dc476c395110dc896) — LibJS: Reuse cached ASCII strings for substrings

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Runtime/PrimitiveString.cpp`.
- **Native evidence:** `libjs/primitive_string.v`; `libjs/string_slicing.v`; `libjs/string_character_access.v`.

Native create_string reuses empty and single-code-unit ASCII strings. Inspected native indexing/slicing results use this factory, so the cached-result benefit already exists. Deferred Substring storage is a separate representation change and is not claimed present.

### [7bc40bd54a24](https://github.com/LadybirdBrowser/ladybird/commit/7bc40bd54a24f5991f06a0220a3729046499a45e) — LibJS: Add a charAt builtin bytecode fast path

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 10 total; 8 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Bytecode/AsmInterpreter/AsmInterpreter.cpp`; `Libraries/LibJS/Bytecode/AsmInterpreter/asmint.asm`; `Libraries/LibJS/Bytecode/AsmInterpreter/gen_asm_offsets.cpp`; `Libraries/LibJS/Bytecode/Builtins.h`; `Libraries/LibJS/Bytecode/Bytecode.def`; `Libraries/LibJS/Bytecode/Interpreter.cpp`; `Libraries/LibJS/Runtime/StringPrototype.cpp`; `Libraries/LibJS/Rust/src/bytecode/codegen.rs`.
- **Native evidence:** `libjs/string_character_access.v`; `libjs/instruction.v`; `libjs/bytecode_generator.v`.

Native charAt semantics and cached single-code-unit creation exist. The upstream dedicated opcode, intrinsic-identity guards and assembly dispatch are absent from the native instruction ABI; no incompatible bytecode fast path was copied.

### [d31750a43c97](https://github.com/LadybirdBrowser/ladybird/commit/d31750a43c975823afe51f6c9b3bdc5a00725654) — LibJS: Add a charCodeAt builtin bytecode fast path

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 7 total; 7 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Bytecode/AsmInterpreter/asmint.asm`; `Libraries/LibJS/Bytecode/AsmInterpreter/gen_asm_offsets.cpp`; `Libraries/LibJS/Bytecode/Builtins.h`; `Libraries/LibJS/Bytecode/Bytecode.def`; `Libraries/LibJS/Bytecode/Interpreter.cpp`; `Libraries/LibJS/Runtime/StringPrototype.cpp`; `Libraries/LibJS/Rust/src/bytecode/codegen.rs`.
- **Native evidence:** `libjs/string_code_units.v`; `libjs/string_character_access.v`; `libjs/instruction.v`; `libjs/bytecode_generator.v`.

Native charCodeAt already handles numeric conversion, range checks and code-unit access. The new upstream specialized bytecode/assembly path requires coordinated native instruction and cache-ABI changes and remains unimplemented.

### [7ffe01cee392](https://github.com/LadybirdBrowser/ladybird/commit/7ffe01cee3924a12f827d5c4af180e02a1034715) — LibJS: Split builtin call bytecode opcodes

- **Disposition:** Deferred.
- **Review depth:** Selected production patches.
- **Changed files:** 5 total; 5 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Bytecode/AsmInterpreter/AsmInterpreter.cpp`; `Libraries/LibJS/Bytecode/AsmInterpreter/asmint.asm`; `Libraries/LibJS/Bytecode/Bytecode.def`; `Libraries/LibJS/Bytecode/Interpreter.cpp`; `Libraries/LibJS/Rust/src/bytecode/codegen.rs`.
- **Native evidence:** `libjs/instruction.v`; `libjs/bytecode_generator.v`.

Reviewed selected Bytecode.def and Rust code-generator patches. Native instructions use generic calls and different C/native-tier integration. The specialized builtin family needs coordinated encoding, dispatch, guards and cache compatibility; no isolated opcode edit was selected.

### [9db0ebe14543](https://github.com/LadybirdBrowser/ladybird/commit/9db0ebe145434a88b3dc03a1a2cd37e22d00c982) — LibWeb: Order connectedMoveCallback before adoptedCallback

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/CustomElements/CustomElementDefinition.h`; `Libraries/LibWeb/HTML/CustomElements/CustomElementRegistry.cpp`.
- **Native evidence:** `html/name_tables.v`; `html/custom_element_registry.v`; `libjsdom/custom_elements.v`; `browserjs/custom_element_registry_binding.v`.

Native lifecycle name order, LibJS getter traversal and JavaScriptCore metadata retrieval already put connectedMoveCallback before adoptedCallback. The registration owner retains this ordering.

### [a1ae402bb90c](https://github.com/LadybirdBrowser/ladybird/commit/a1ae402bb90c616d652b4f305c81c593a696e09d) — LibJS: Make folded non-decimal prefix parsing UTF-8-safe

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Rust/src/bytecode/codegen.rs`.
- **Native evidence:** `libjs/value_operations.v`; `libjs/big_int.v`.

Native numeric-prefix parsing slices only after an ASCII-prefix match; BigInt validates UTF-16 digits. It does not use the Rust split_at operation that can panic on a multibyte UTF-8 boundary. Empty prefixed literals remain invalid.

### [ba59640ab27e](https://github.com/LadybirdBrowser/ladybird/commit/ba59640ab27e1c39c053eb3a0b0965a7904ce7db) — LibRegex: Avoid hitting backtrack limit for bounded grouped repetitions

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibRegex/Rust/src/compiler.rs`.
- **Native evidence:** `libjs/regex_compile.v`; `libjs/regex_vm_repeat.v`.

Native compilation already distinguishes zero-width repeated bodies, emits counted optional repetitions and guards progress for empty matches. Native repeat execution maintains counters/backtracking, addressing the inspected bounded-group regression mechanism.

### [6534a58b3c94](https://github.com/LadybirdBrowser/ladybird/commit/6534a58b3c9446b62b8f096e45118b82339194ad) — LibWeb: Maintain precision for large `valueAsNumber` time inputs

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLInputElement.cpp`.
- **Native evidence:** `html/html_input_element.v`.

numeric_input_string(time) already takes fmod(value,86400000) before deriving hours/minutes/seconds/milliseconds, correcting negative remainders before narrowing. Large finite input avoids whole-value integer conversion.

### [e2e401d0e07a](https://github.com/LadybirdBrowser/ladybird/commit/e2e401d0e07ab77069512ef612f41432ed6532f7) — LibJS+LibWeb: Avoid out of range time values in `<input>` value strings

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Runtime/Date.h`; `Libraries/LibWeb/HTML/HTMLInputElement.cpp`.
- **Native evidence:** `html/html_input_element.v`; `libjs/date.v`.

Native input conversions already check the maximum supported date range before week/datetime-local conversion; LibJS has its existing Date range helpers. The mixed source is also reviewed by the DOM owner; no duplicate change is needed. Additional dom review: The native max_ecmascript_time_value constant is 8.64e15; week and datetime-local serialization already reject NaN, infinity and out-of-range magnitude before calendar conversion. A LibJS constant is unnecessary for this existing local native owner.

### [e1e73d485a43](https://github.com/LadybirdBrowser/ladybird/commit/e1e73d485a43bf02f9a6d4e98babf230cf3dab87) — LibWeb: Left-align the video progress bar

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/MediaControls.css`.
- **Native evidence:** `html/media_controls.css`; `html/media_elements.v`.

The embedded media-controls stylesheet already sets text-align:left on the containing control root, inherited by the timeline and its fill. Preserve the newer timeline-track/buffered-range structure.

### [0f4575e7d087](https://github.com/LadybirdBrowser/ladybird/commit/0f4575e7d087b0338024860458db40b9712ad9ab) — LibWeb: Clear stale layout state for inactive documents

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 7 total; 6 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/DOM/Document.cpp`; `Libraries/LibWeb/DOM/Document.h`; `Libraries/LibWeb/DOM/Element.cpp`; `Libraries/LibWeb/DOM/Element.h`; `Libraries/LibWeb/DOM/Node.cpp`; `Libraries/LibWeb/DOM/Node.h`.
- **Native evidence:** `dom/document.v`; `dom/node.v`; `dom/element.v`.

Document clearing already walks inclusive descendants, clears native layout/paintable references and pseudo layout nodes, and runs before tree teardown in destruction and inactive-document transitions. The newer explicit retains_layout_while_inactive exception and native retired-tree cleanup remain.

### [0969a5cd9aa2](https://github.com/LadybirdBrowser/ladybird/commit/0969a5cd9aa28d868165fe7e0f58f85d053ae464) — LibJS: Use Substring for legacy regexp statics

- **Disposition:** Deferred.
- **Review depth:** Selected production patches.
- **Changed files:** 6 total; 5 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Runtime/RegExpConstructor.cpp`; `Libraries/LibJS/Runtime/RegExpConstructor.h`; `Libraries/LibJS/Runtime/RegExpLegacyStaticProperties.cpp`; `Libraries/LibJS/Runtime/RegExpLegacyStaticProperties.h`; `Libraries/LibJS/Runtime/RegExpPrototype.cpp`.
- **Native evidence:** `libjs/regexp_constructor.v`; `libjs/primitive_string.v`.

Reviewed upstream RegExpLegacyStaticProperties.h and native constructor/string owners. The native constructor lacks this legacy-static-properties owner, and strings use flat UTF-16 storage. Lazy substring-backed legacy statics require these owners first.

### [8b8136b480e9](https://github.com/LadybirdBrowser/ladybird/commit/8b8136b480e9f23a4a02fdb6d146bc132b5f064e) — LibJS: Use Substring in Intl.Segmenter

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 8 total; 7 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Runtime/Intl/SegmentIteratorPrototype.cpp`; `Libraries/LibJS/Runtime/Intl/Segmenter.cpp`; `Libraries/LibJS/Runtime/Intl/Segmenter.h`; `Libraries/LibJS/Runtime/Intl/SegmenterPrototype.cpp`; `Libraries/LibJS/Runtime/Intl/Segments.cpp`; `Libraries/LibJS/Runtime/Intl/Segments.h`; `Libraries/LibJS/Runtime/Intl/SegmentsPrototype.cpp`.
- **Native evidence:** `libjs/realm.v`; `libjs/primitive_string.v`.

No native Intl.Segmenter implementation was found in the inspected intrinsic/module owner search. The seven production patches also rely on deferred Substring storage, while native PrimitiveString is flat UTF-16. No equivalent owner was available for a bounded port.

### [a9bedc5a8d83](https://github.com/LadybirdBrowser/ladybird/commit/a9bedc5a8d83572ced106c836907de1d637217f0) — LibJS: Use Substring for string slices

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 5 total; 4 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Runtime/PrimitiveString.cpp`; `Libraries/LibJS/Runtime/PrimitiveString.h`; `Libraries/LibJS/Runtime/StringObject.cpp`; `Libraries/LibJS/Runtime/StringPrototype.cpp`.
- **Native evidence:** `libjs/string_slicing.v`; `libjs/primitive_string.v`.

Native slice/substring helpers return flat UTF-16 through create_string, including empty/ASCII caching. The upstream optimization introduces lazy Substring ownership. That representation and GC/lifetime integration remain outside the batch; no performance equivalence is claimed.

### [f6f791969d26](https://github.com/LadybirdBrowser/ladybird/commit/f6f791969d267bae91699c0175cf1f63e8e78b50) — LibJS: Use Substring for regexp results

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 5 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Runtime/PrimitiveString.cpp`; `Libraries/LibJS/Runtime/RegExpPrototype.cpp`.
- **Native evidence:** `libjs/regexp_object.v`; `libjs/regexp_split.v`; `libjs/primitive_string.v`.

Native RegExp captures/split results produce UTF-16 strings through the native factory. They use copied flat storage rather than the upstream deferred Substring optimization; its lazy owner depends on the separate PrimitiveString migration.

### [11822504146b](https://github.com/LadybirdBrowser/ladybird/commit/11822504146bf64559b8d83b2940aedaee157d12) — LibJS: Add deferred PrimitiveString substrings

- **Disposition:** Deferred.
- **Review depth:** Selected production patches.
- **Changed files:** 4 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Runtime/PrimitiveString.cpp`; `Libraries/LibJS/Runtime/PrimitiveString.h`.
- **Native evidence:** `libjs/primitive_string.v`.

Reviewed upstream PrimitiveString.h and the native owner. Native PrimitiveString exposes flat UTF-16 to many direct consumers. Deferred spans need coordinated ownership, GC, hashing/caching and consumer changes; the full upstream source was not reviewed or translated.

### [acd4ea91296e](https://github.com/LadybirdBrowser/ladybird/commit/acd4ea91296e8cdd89d8b35631de574432ff850d) — LibMedia: Ensure that Matroska seeks after a get_frames() call fails

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibMedia/Containers/Matroska/Reader.cpp`.
- **Native evidence:** `media/playback.v`; `native/include/native_ffmpeg_playback_darwin.h`; `native/include/native_media_linux.h`.

Read the complete Matroska SampleIterator::get_frames error-guard patch. Vox's media hooks delegate demuxing to platform engines or the FFmpeg WebM adapter and have no translated Matroska SampleIterator/last_timestamp owner. Clearing failed-frame seek state requires that owner migration; a superficial HTML state change would not implement it.

### [b7c85373368a](https://github.com/LadybirdBrowser/ladybird/commit/b7c85373368adc1876870322901a8a398c99c522) — LibWeb: Invert the order of sink toggling when selecting video tracks

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLMediaElement.cpp`.
- **Native evidence:** `html/html_media_element.v`; `media/playback.v`.

The HTML owner clears external frame content and assigns a new selected track before calling one native set_video_track hook. Vox does not own the upstream per-track displaying-video-sink create/remove manager here; ordering of two manager sink operations cannot be translated into this single native callback without backend ownership work.

### [ab9776955f59](https://github.com/LadybirdBrowser/ladybird/commit/ab9776955f599d3c4d0bb293c9e78678aa27ff84) — LibMedia: Allow audio tracks to be enabled without a mixing sink

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 8 total; 5 non-test paths.
- **Upstream production paths:** `Libraries/LibMedia/PlaybackManager.cpp`; `Libraries/LibMedia/PlaybackManager.h`; `Libraries/LibMedia/PlaybackStates/PlaybackStateHandler.cpp`; `Libraries/LibMedia/PlaybackStates/SeekingStateHandler.h`; `Libraries/LibMedia/PlaybackStates/SuspendedStateHandler.h`.
- **Native evidence:** `html/html_media_element.v`; `html/media_tracks.v`; `media/playback.v`.

Read all five production files, excluding three test paths. Native AudioTrack already retains enabled state independently of an optional playback callback, but there is no translated PlaybackManager AudioTrackData, mixing sink, provider or playback-state handler. The source's headless provider buffering/seek behavior is not established by the HTML flag; retain the underlying provider integration as follow-up.

### [bece3c360d6e](https://github.com/LadybirdBrowser/ladybird/commit/bece3c360d6e77ee85ef4dfd92558e8f62d1e01c) — LibWeb: Update the ready state after enabling tracks

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLMediaElement.cpp`.
- **Native evidence:** `html/html_media_element.v`.

on_metadata_parsed selects audio/video tracks, starts the native playback manager when present, then calls update_ready_state. Buffered range readiness therefore observes the selected tracks; the newer explicit manager-start ordering remains.

### [c8382bb46537](https://github.com/LadybirdBrowser/ladybird/commit/c8382bb465376888bf8cf22c680b2f14c2b38f5d) — LibMedia+Tests: Start PlaybackManager in the Paused state again

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibMedia/PlaybackManager.cpp`.
- **Native evidence:** `html/html_media_element.v`; `media/playback.v`; `native/include/native_media_linux.h`; `native/include/native_media_darwin.h`.

Read all production changes in PlaybackManager.cpp, excluding tests. Native HTML starts paused, Linux opens its GStreamer pipeline in GST_STATE_PAUSED, and buffering is reported from platform playback state. The source's PlaybackManager handler creation and track-buffering set transitions have no direct translated owner; startup evidence does not establish full buffering-state equivalence.

### [ac70eb601f95](https://github.com/LadybirdBrowser/ladybird/commit/ac70eb601f95801f5fa0d57bc52fd386b9a49f41) — LibWeb: Throttle media elements' time marches on ready state updates

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLMediaElement.cpp`.
- **Native evidence:** `html/html_media_element.v`.

The older eager ready-state call inside time_marches_on is absent. Native timeupdate queuing is throttled, while the newer current-playback-position observer queues buffer monitoring independently. Reintroducing the older coupling would regress the newer ownership/scheduling design.

### [c11dc9fae996](https://github.com/LadybirdBrowser/ladybird/commit/c11dc9fae996398a4aeddf79ae791c04596131ee) — LibWeb: Prevent reentrancy in HTMLMediaElement::set_ready_state()

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLMediaElement.cpp`.
- **Native evidence:** `html/html_media_element.v`.

set_ready_state captures old_state and publishes ready_state_ before event/autoplay/time_marches_on work. Transition decisions use old_state and the deferred cleanup no longer assigns readiness, preventing nested transition work from observing the stale state.

### [d8cff1838a0b](https://github.com/LadybirdBrowser/ladybird/commit/d8cff1838a0bfb763104f3a51bc836984d8bfafe) — LibMedia: Don't suspend data providers if the manager isn't suspended

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibMedia/PlaybackStates/SuspendedStateHandler.h`.
- **Native evidence:** `media/playback.v`; `native/include/native_media_darwin.h`; `native/include/native_media_linux.h`.

Read the complete SuspendedStateHandler production patch. It weakly retains the manager across track-seek callbacks and suspends providers only in the appropriate current state. Vox delegates those provider operations to AVFoundation/GStreamer; no native SuspendedStateHandler or provider-seek callback owner exists to receive this patch directly. Preserve as owner/lifetime follow-up.

### [e96759859e98](https://github.com/LadybirdBrowser/ladybird/commit/e96759859e980f55027a232317054c890fb9aecf) — LibMedia: Simplify SeekingStateHandler's logic

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibMedia/PlaybackStates/SeekingStateHandler.h`.
- **Native evidence:** `html/html_media_element.v`; `media/playback.v`.

Read the complete SeekingStateHandler production patch, including completion with no enabled tracks. Native HTML invokes a single optional playback seek hook; there is no translated pair of pending audio/video seek sets or provider callback coordinator. The upstream loop reorganization cannot be copied into the hook boundary without implementing that state owner.

### [973b91915347](https://github.com/LadybirdBrowser/ladybird/commit/973b919153477692d46e30b16b4216f0951d3128) — LibWeb/CSS: Only serialize a space before combinators that need it

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Selector.cpp`.
- **Native evidence:** `css/selectors.v`.

Source is explicitly behavior-neutral for its current combinators, preparing for an invisible pseudo-element combinator. Native serialization has the existing unconditional separator and has no invisible combinator; retain it until that selector representation is introduced.

### [f32ba2b1a5af](https://github.com/LadybirdBrowser/ladybird/commit/f32ba2b1a5afbc001b9bd21e7a76a75ab8b3cd62) — LibWeb/CSS: Use Selector's methods to query its pseudo-elements

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/StyleScope.cpp`.
- **Native evidence:** `css/style_scope_cache.v`; `css/selectors.v`.

Native rule matching obtains the target pseudo-element from selector.target_pseudo_element and uses is_slotted/has_part_pseudo_element. No designated-initializer or C++ iteration rewrite is needed.

### [62527c191702](https://github.com/LadybirdBrowser/ladybird/commit/62527c19170269a9d75de037f0ba5baf09c1f693) — LibWeb/CSS: Separate pseudo-class and pseudo-element parsing code

- **Disposition:** Deferred.
- **Review depth:** Message/native-owner.
- **Changed files:** 4 total; 4 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Parser/Parser.h`; `Libraries/LibWeb/CSS/Parser/SelectorParsing.cpp`; `Libraries/LibWeb/CSS/Selector.cpp`; `Libraries/LibWeb/CSS/Selector.h`.
- **Native evidence:** `css/selectors.v`; `css/parser_rules_selectors.v`.

Native text-based selector parsing already separates pseudo-class and pseudo-element helpers. The larger C++ token-parser reorganization is not a drop-in V translation; preserving current namespace/part/slotted validation takes precedence over matching source file structure.

### [77308d8a5ef4](https://github.com/LadybirdBrowser/ladybird/commit/77308d8a5ef4f03cdd2ecfbd04e30e3b7b5c7e76) — LibWeb/CSS: VERIFY() that we don't call is_delim() incorrectly

- **Disposition:** Translated.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Parser/ComponentValue.cpp`; `Libraries/LibWeb/CSS/Parser/ComponentValue.h`.
- **Native evidence:** `css/parser_core.v`; `css/primitives_extra.v`.

Adds the dedicated-punctuation is_delim invariant after the OpenParen serialization call was fixed. Every production literal is_delim argument was scanned; no remaining punctuation misuse was found. Diagnostic guard only, no behavior claim for valid queries.

### [a55fc0f40363](https://github.com/LadybirdBrowser/ladybird/commit/a55fc0f4036394e739a70dfaed75dca8eb5071d3) — LibWeb/CSS: Check for OpenParen token, not '(' Delim

- **Disposition:** Translated.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Serialize.cpp`.
- **Native evidence:** `css/primitives_extra.v`; `css/parser_core.v`.

Identifier serialization now recognizes TokenType.open_paren rather than querying a delimiter that tokenization cannot emit. Existing parenthesized-block and other token-pair separation rules are preserved.

### [a997bb954696](https://github.com/LadybirdBrowser/ladybird/commit/a997bb9546962723d756286fdffcd631ff662f52) — LibWeb/CSS: Remove Optional from parse_compound_selector() return type

- **Disposition:** Deferred.
- **Review depth:** Message/native-owner.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Parser/Parser.h`; `Libraries/LibWeb/CSS/Parser/SelectorParsing.cpp`.
- **Native evidence:** `css/selectors.v`.

Native compound parsing returns arrays/invalid-selector records, not the C++ nested Optional/ParseErrorOr signature. No behavioral fix is implied by deleting that source wrapper; native error-contract migration is deferred.

### [879ac36e455c](https://github.com/LadybirdBrowser/ladybird/commit/879ac36e455cb9ecd65651cee027ddb770dade30) — LibJS: Cache stable for-in iteration at bytecode sites

- **Disposition:** Existing partial.
- **Review depth:** Selected production patches.
- **Changed files:** 27 total; 17 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Bytecode/AsmInterpreter/AsmInterpreter.cpp`; `Libraries/LibJS/Bytecode/AsmInterpreter/asmint.asm`; `Libraries/LibJS/Bytecode/AsmInterpreter/gen_asm_offsets.cpp`; `Libraries/LibJS/Bytecode/Bytecode.def`; `Libraries/LibJS/Bytecode/Executable.cpp`; `Libraries/LibJS/Bytecode/Executable.h`; `Libraries/LibJS/Bytecode/Interpreter.cpp`; `Libraries/LibJS/Bytecode/PropertyNameIterator.cpp`; `Libraries/LibJS/Bytecode/PropertyNameIterator.h`; `Libraries/LibJS/BytecodeDef/src/lib.rs`; `Libraries/LibJS/CMakeLists.txt`; `Libraries/LibJS/Runtime/Object.cpp`; `Libraries/LibJS/Rust/src/bytecode/codegen.rs`; `Libraries/LibJS/Rust/src/bytecode/ffi.rs`; `Libraries/LibJS/Rust/src/bytecode/generator.rs`; `Libraries/LibJS/RustIntegration.cpp`; `Meta/generate-libjs-bytecode-def-derived.py`.
- **Native evidence:** `libjs/property_name_iterator.v`; `libjs/object.v`; `libjs/array_object.v`.

Reviewed upstream PropertyNameIterator.h and RuntimeObject.cpp. Native for-in rechecks descriptors and tracks visited keys including nonenumerable shadowing; own_property_keys includes virtual array length. Per-site enumeration caching and its invalidation guards remain unimplemented.

### [114eeddea1e8](https://github.com/LadybirdBrowser/ladybird/commit/114eeddea1e8739221534f8e04640cf3fae4b0bc) — AsmIntGen: Avoid clobbering r11 in store_operand

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/AsmIntGen/src/codegen_x86_64.rs`.
- **Native evidence:** `libjs/interpreter.v`.

The source adjusts register allocation in upstream AsmIntGen. Vox uses a different V/C execution owner, with no matching r11 assignment or isolated equivalent change in the inspected path.

### [cb852a7e19ca](https://github.com/LadybirdBrowser/ladybird/commit/cb852a7e19ca92fcc0e5ee617373c5ced2543ef5) — LibWeb: Don't fast seek when seeking media to its current position

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLMediaElement.cpp`.
- **Native evidence:** `html/html_media_element.v`.

Approximate seeks choose fast_before only for target<live position and fast_after only for target>live position; equality retains accurate mode after target clamping.

### [a8144a2608c4](https://github.com/LadybirdBrowser/ladybird/commit/a8144a2608c42a0f4db0ce7c2e2ca958d45570a5) — LibWeb: Use null-document task when checking is unloading is canceled

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/TraversableNavigable.cpp`.
- **Native evidence:** `html/traversable_navigable.v`.

CheckUnloadingCanceledState.start_document_tasks already queues navigation tasks with no document association, checks destroyed/fully-active state inside the task and decrements the completion counter even when skipping inactive documents.

### [919dba87b953](https://github.com/LadybirdBrowser/ladybird/commit/919dba87b95311ac05bf78b004a871cb5e66658d) — LibWeb: Support calculated `<flex>` values

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Parser/ValueParsing.cpp`.
- **Native evidence:** `css/parser_value_logic.v`; `css/grid_values.v`; `css/style_values_core.v`.

parse_flex_value already accepts calculated flex, grid breadth retains CalculatedStyleValue, and numeric calculation nodes represent Flex separately from Length. Negative literal flex is rejected; mixed length/flex dimensional incompatibility remains enforced.

### [281028944ee5](https://github.com/LadybirdBrowser/ladybird/commit/281028944ee550f9aa1dc4ff4931423e3b7c3cae) — LibWeb: Store `GridTrackSize::m_value` as a `StyleValue`

- **Disposition:** Existing partial.
- **Review depth:** Message/native-owner.
- **Changed files:** 6 total; 6 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/GridTrackSize.cpp`; `Libraries/LibWeb/CSS/GridTrackSize.h`; `Libraries/LibWeb/CSS/Interpolation.cpp`; `Libraries/LibWeb/CSS/Parser/Parser.h`; `Libraries/LibWeb/CSS/Parser/ValueParsing.cpp`; `Libraries/LibWeb/Layout/GridFormattingContext.cpp`.
- **Native evidence:** `css/grid_values.v`; `css/computed_interpolation.v`.

Native GridSize retains Size/Flex/CalculatedStyleValue with calculated-flex absolutization and specialized grid interpolation. The broad generic StyleValue owner conversion is not reproduced; functional leaf support is present but representation parity is not claimed.

### [21ffc8e1febf](https://github.com/LadybirdBrowser/ladybird/commit/21ffc8e1febfe7e9b69134b3d07a9e8bb702254a) — LibWeb: Implement composition for `FlexStyleValue`

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Interpolation.cpp`.
- **Native evidence:** `css/computed_interpolation.v`.

FlexStyleValue additive composition already sums compatible native flex values; fr is the native Flex unit. No change needed.

### [e376310a70a5](https://github.com/LadybirdBrowser/ladybird/commit/e376310a70a52154339132713b854b8f49fd85b0) — LibWeb: Implement interpolation for `FlexStyleValue`

- **Disposition:** Translated.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Interpolation.cpp`.
- **Native evidence:** `css/computed_interpolation.v`.

The existing flex interpolation discarded accepted ranges. Adds flex to InterpolableValueType, copies .flex property ranges into interpolation contexts, and passes the optional range to interpolate_raw.

### [f4e7e193daa4](https://github.com/LadybirdBrowser/ladybird/commit/f4e7e193daa4c1a611529125182f24e367cc7d7a) — LibWeb: Implement composition for `FitContentStyleValue`

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Interpolation.cpp`.
- **Native evidence:** `css/computed_interpolation.v`; `css/css.v`.

Native Size fit-content composition unwraps both length-percentage arguments, composes them, and wraps the result; the separate C++ FitContentStyleValue class is represented by native Size/FunctionStyleValue.

### [af17641b0a16](https://github.com/LadybirdBrowser/ladybird/commit/af17641b0a16dc9829105a685e5ec6a9c9cc0a48) — LibWeb: Implement interpolation for `FitContentStyleValue`

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Interpolation.cpp`; `Libraries/LibWeb/CSS/StyleValues/FitContentStyleValue.h`.
- **Native evidence:** `css/computed_interpolation.v`; `css/css.v`.

Native fit-content Size interpolation already requires both arguments and delegates to LengthPercentage interpolation; absent arguments remain non-interpolable in that path.

### [c6de8def49e6](https://github.com/LadybirdBrowser/ladybird/commit/c6de8def49e6fe012f8bf79115ade87bcbef864d) — LibWeb: Add `Size::from_style_value` method

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/ComputedProperties.cpp`; `Libraries/LibWeb/CSS/Size.cpp`; `Libraries/LibWeb/CSS/Size.h`.
- **Native evidence:** `css/css.v`; `css/computed_interpolation.v`.

Size.from_style_value already maps keywords, fit-content, calculated, percentage, length and newer anchor/calc-size native cases. Preserve the newer branches rather than replacing them with the older C++ helper.

### [06b22d620de8](https://github.com/LadybirdBrowser/ladybird/commit/06b22d620de8947c93f4707717a3fca32067bfd4) — LibWeb: Add `Flex::from_style_value` method

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Flex.cpp`; `Libraries/LibWeb/CSS/Flex.h`.
- **Native evidence:** `css/grid_values.v`; `css/css.v`.

Native GridSize conversion/absolutization directly recognizes Flex and resolves calculated flex; it does not need a separate Flex.from_style_value wrapper for the source operation.

### [5807d201b7f2](https://github.com/LadybirdBrowser/ladybird/commit/5807d201b7f2b17a063c4338d6e6073920db49a1) — LibWeb: Implement absolutization of `FitContentStyleValue`

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 6 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/StyleValues/FitContentStyleValue.cpp`; `Libraries/LibWeb/CSS/StyleValues/FitContentStyleValue.h`.
- **Native evidence:** `css/grid_values.v`; `css/style_values_core.v`; `css/css.v`.

Native grid Size fit-content arguments already pass through absolutize_length_percentage; generic function-style values retain their structured argument. No dedicated upstream class file is required.

### [aa7c30b7a9ce](https://github.com/LadybirdBrowser/ladybird/commit/aa7c30b7a9ced42a7ce1faf2e57f0153485c701a) — LibWeb: Store `fit-content()` argument as `StyleValue`

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 4 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/CSSStyleProperties.cpp`; `Libraries/LibWeb/CSS/Parser/ValueParsing.cpp`; `Libraries/LibWeb/CSS/StyleValues/FitContentStyleValue.cpp`; `Libraries/LibWeb/CSS/StyleValues/FitContentStyleValue.h`.
- **Native evidence:** `css/parser_value_logic.v`; `css/style_values_core.v`; `css/css.v`.

Native fit-content parsing retains a structured FunctionStyleValue argument and Size converts it to LengthPercentage when needed, preserving calculated inputs instead of serializing/reparsing scalar text.

### [2d3c705c17b2](https://github.com/LadybirdBrowser/ladybird/commit/2d3c705c17b2750bc4de585ac42473d6fb603abe) — LibWeb: Split `FitContentStyleValue` into an implementation file

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CMakeLists.txt`; `Libraries/LibWeb/CSS/StyleValues/FitContentStyleValue.cpp`; `Libraries/LibWeb/CSS/StyleValues/FitContentStyleValue.h`.
- **Native evidence:** `css/style_values_core.v`; `css/css.v`.

C++ header/implementation/CMake split only. V module implementation and structured function/Size ownership do not share that file boundary.

### [4c1e2222dfdf](https://github.com/LadybirdBrowser/ladybird/commit/4c1e2222dfdf87302492dfc53a26dd2b95ae5aed) — LibJS: Fast-path safe writes into holey array holes

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Bytecode/AsmInterpreter/AsmInterpreter.cpp`; `Libraries/LibJS/Bytecode/AsmInterpreter/asmint.asm`.
- **Native evidence:** `libjs/array_object.v`; `libjs/object.v`.

Native indexed writes use checked property operations and preserve prototype/extensibility rules. Upstream accelerates holey-array writes in an assembly/indexed-storage owner that differs from the native representation. Existing semantic support does not claim that fast path.

### [036819da2213](https://github.com/LadybirdBrowser/ladybird/commit/036819da221396445c1f293d00c31b1ff0566966) — LibJS: Grow indexed elements more aggressively

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Runtime/Object.cpp`.
- **Native evidence:** `libjs/object.v`; `libjs/array_object.v`.

The 50-percent growth policy belongs to an upstream contiguous indexed-Value vector. Native storage uses OwnProperty records and the V allocator, with no equivalent independent capacity knob. A storage migration would exceed this source-local change.

### [da1c9431613b](https://github.com/LadybirdBrowser/ladybird/commit/da1c9431613b0afe6c7dd397a1821baa2ece04b0) — LibJS: Make holey array lengths lazy

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Bytecode/AsmInterpreter/asmint.asm`; `Libraries/LibJS/Runtime/Object.cpp`; `Libraries/LibJS/Runtime/Object.h`.
- **Native evidence:** `libjs/array_object.v`; `libjs/object.v`.

Native ArrayObject stores length separately from actual OwnProperty entries. Creating/growing sparse arrays does not materialize holes, so lazy length behavior exists by representation. Upstream storage thresholds and assembly details are not claimed equivalent.

### [02911253dd54](https://github.com/LadybirdBrowser/ladybird/commit/02911253dd54c6f33d9fe9e10859ce7b2443c0ae) — LibWeb+LibIPC: Preserve MessagePort queue state across transfer

- **Disposition:** Partially translated.
- **Review depth:** Full production diff.
- **Changed files:** 8 total; 6 non-test paths.
- **Upstream production paths:** `Libraries/LibIPC/TransportMachPort.cpp`; `Libraries/LibIPC/TransportMachPort.h`; `Libraries/LibIPC/TransportSocket.cpp`; `Libraries/LibIPC/TransportSocket.h`; `Libraries/LibWeb/HTML/MessagePort.cpp`; `Libraries/LibWeb/HTML/MessagePort.h`.
- **Native evidence:** `html/message_port.v`; `browserjs/message_port_transfer_jsc.c.v`.

Port start now enables retained incoming deliveries even without an entangled peer, and enable schedules the native queue directly. Existing transfer snapshots and generation invalidation preserve incoming records and suppress stale old-endpoint tasks. Mach/socket handoff flags, deferred shutdown and outgoing transport queues remain outside this in-process owner; idle-only worker transfer restriction stays intact.

### [3a8d4d902fb7](https://github.com/LadybirdBrowser/ladybird/commit/3a8d4d902fb71c16435a3260d357cf358692d83f) — LibWeb: Use promise reactions instead of spin_until in FileReader

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/FileAPI/FileReader.cpp`.
- **Native evidence:** `fileapi/file_reader_stream_operation.v`; `fileapi/file_reader.v`; `html/file_reader_operations.v`.

ReadOperationState already reacts to stream read promises, stores accumulated bytes/progress timing, queues owning global FileReading tasks and suppresses stale aborted generations. No spin_until loop remains in the native FileReader read owner.

### [fd4d594856b0](https://github.com/LadybirdBrowser/ladybird/commit/fd4d594856b0e51079778b2633441e902b067274) — LibWeb: Default FileReader mime type to application/octet-string

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/FileAPI/FileReader.cpp`.
- **Native evidence:** `fileapi/file_reader.v`.

blob_package_data(data_url) already substitutes application/octet-stream for missing or empty MIME types and encodes the data URL with the existing URL owner. The commit subject says octet-string but its production literal is octet-stream.

### [39d7abee2fee](https://github.com/LadybirdBrowser/ladybird/commit/39d7abee2feea0ea07d9f1bf6352ca6afc23c0a6) — LibWeb: Do not initiate selections when ctrl is pressed on macOS

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Page/EventHandler.cpp`.
- **Native evidence:** `page/event_entry_points.v`; `page/event_handler.v`.

run_mousedown_default_actions already returns for Ctrl-modified macOS primary presses; handle_mousedown_with_button_and_modifiers also identifies that gesture as a context-menu trigger.

### [57e711978d5a](https://github.com/LadybirdBrowser/ladybird/commit/57e711978d5ae3f7874c807ad747197a11dc647c) — LibWeb: Do not initiate drag-and-drop when ctrl is pressed

- **Disposition:** Translated.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Page/EventHandler.cpp`; `Libraries/LibWeb/Page/EventHandler.h`.
- **Native evidence:** `page/event_handler.v`; `page/dom_pointer_events.v`.

The retained drag-candidate bool now requires Ctrl to be clear at primary-button mouse-down on every platform. The bool retains the original press decision across modifier changes and is cleared by existing tracking reset. This covers native handler eligibility; full DOM drag source/DragEvent ownership is a separate partial source (cfe7ddc80588).

### [fd0f3adcb5ab](https://github.com/LadybirdBrowser/ladybird/commit/fd0f3adcb5ab3c4315e5160d87c3e6202bfb50cb) — LibWeb: Remove steps to set a cache request's initiator and destination

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/ServiceWorker/Cache.cpp`.
- **Native evidence:** `serviceworker/cache_storage.v`.

Cache.add_all clones each caller request and passes it to its fetch host without overwriting initiator type or destination, already matching the removed steps. Its existing synchronous fetch-host boundary is unchanged.

### [094e4bacf824](https://github.com/LadybirdBrowser/ladybird/commit/094e4bacf8241dd3bb6975d5122d649d8cc3bdd8) — LibWeb: Deduplicate gap_to_px

- **Disposition:** Deferred.
- **Review depth:** Message/native-owner.
- **Changed files:** 5 total; 5 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Forward.h`; `Libraries/LibWeb/Layout/FlexFormattingContext.cpp`; `Libraries/LibWeb/Layout/FormattingContext.cpp`; `Libraries/LibWeb/Layout/FormattingContext.h`; `Libraries/LibWeb/Layout/GridFormattingContext.cpp`.
- **Native evidence:** `layout/flex_formatting_context.v`; `layout/grid_formatting_context.v`; `css/computed_interpolation.v`.

Source deduplicates C++ gap helpers. Native layout already has its own computed-gap and layout-resolution paths; no behavioral gap established from message/native-owner review.

### [d1cd39101740](https://github.com/LadybirdBrowser/ladybird/commit/d1cd391017404ed1adf44f1d5a83af6522efbcb2) — LibWeb: Deduplicate inline_axis functions

- **Disposition:** Deferred.
- **Review depth:** Message/native-owner.
- **Changed files:** 3 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/ComputedValues.h`; `Libraries/LibWeb/Layout/FlexFormattingContext.cpp`; `Libraries/LibWeb/Layout/LayoutState.cpp`.
- **Native evidence:** `layout/overflow.v`; `layout/flex_formatting_context.v`; `css/css.v`.

Source consolidates C++ inline-axis helpers. Native overflow/flex axis helpers include newer effective-flex-direction and writing-mode behavior; no mechanical owner move attempted.

### [57130908b35d](https://github.com/LadybirdBrowser/ladybird/commit/57130908b35d3a1d18fdbb1f7152d6d9bf46c568) — LibJS+LibWeb: Make DOMException hold an [[ErrorData]] slot

- **Disposition:** Partially translated.
- **Review depth:** Full production diff.
- **Changed files:** 24 total; 18 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/CMakeLists.txt`; `Libraries/LibJS/Console.cpp`; `Libraries/LibJS/Console.h`; `Libraries/LibJS/Forward.h`; `Libraries/LibJS/Runtime/Error.cpp`; `Libraries/LibJS/Runtime/Error.h`; `Libraries/LibJS/Runtime/ErrorConstructor.cpp`; `Libraries/LibJS/Runtime/ErrorData.cpp`; `Libraries/LibJS/Runtime/ErrorData.h`; `Libraries/LibJS/Runtime/ErrorPrototype.cpp`; `Libraries/LibJS/Runtime/Object.h`; `Libraries/LibJS/Runtime/ObjectPrototype.cpp`; `Libraries/LibWeb/HTML/ErrorInformation.cpp`; `Libraries/LibWeb/HTML/Scripting/ExceptionReporter.cpp`; `Libraries/LibWeb/WebIDL/DOMException.cpp`; `Libraries/LibWeb/WebIDL/DOMException.h`; `Services/WebContent/DevToolsConsoleClient.cpp`; `Services/WebContent/DevToolsConsoleClient.h`.
- **Native evidence:** `libjs/error_object.v`; `libjs/object.v`; `libjsdom/dom_exceptions.v`; `libjsdom/host.v`; `browserjs/runtime.v`.

New LibJS DOMException wrappers receive own ErrorData with captured traceback, realm and immutable host name/message while retaining DOMException prototype/accessors and wrapper identity. Persistent allocation and deep-copied native fields preserve lifetime. Slot-based Error.isError and Object.prototype.toString branding is retained; native Error-only printing excludes host errors. Diagnostics consume native host payloads. JavaScriptCore internals, upstream ErrorInformation and WebContent console protocol are outside this slice. Independent review read all upstream production files and checked factory lifetime, branding, accessors and diagnostic callers; the native Error-only printer predicate was corrected to exclude host ErrorData while Error.isError retains slot-based branding.

### [f9933624258d](https://github.com/LadybirdBrowser/ladybird/commit/f9933624258dc944d183e49a624322d9f1d09db1) — LibWeb/CSS: Reject trailing tokens inside :host() pseudo-class

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Parser/SelectorParsing.cpp`.
- **Native evidence:** `css/selectors.v`.

The :host() branch validates the entire trimmed argument with selector_text_is_valid_compound; multiple compounds or any invalid trailing simple token are rejected before the argument list is built.

### [8cd4a19bb0a3](https://github.com/LadybirdBrowser/ladybird/commit/8cd4a19bb0a31f64adf16cdbd171f4cd28d36220) — LibWeb/CSS: Parse combinators and compound-selectors separately

- **Disposition:** Deferred.
- **Review depth:** Message/native-owner.
- **Changed files:** 2 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Parser/SelectorParsing.cpp`.
- **Native evidence:** `css/selectors.v`.

Native complex-selector parsing and full compound validation use a distinct string-scanning owner; the upstream TokenStream combinator/compound split is not directly applicable. The :host trailing-token behavior was separately fully reviewed.

### [c7969858d319](https://github.com/LadybirdBrowser/ladybird/commit/c7969858d3197b67b03327d41a24d0e1f1aa9117) — LibJS: Use SharedUtf16String in pattern_bound_names

- **Disposition:** Translated.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Rust/src/parser.rs`; `Libraries/LibJS/Rust/src/parser/declarations.rs`; `Libraries/LibJS/Rust/src/parser/statements.rs`.
- **Native evidence:** `libjs/parser_names.v`; `libjs/declarations.v`; `libjs/statements.v`; `libjs/ast.v`.

New translation reuses ParserNames for binding-pattern names/aliases and simple catch parameters. BoundName/catch records share immutable Utf16String storage with identifiers instead of cloning code units. Ordinary variable/using declarations already intern names. Scope flags, source ranges and reserved-word checks are retained; no benchmark result is claimed. Independent source/owner review confirmed shared storage survives interner growth, changed consumers only read names, cached scope keys match prior conversions and existing variable/using declaration interning covers the remaining source hunks.

### [1fbf2023c838](https://github.com/LadybirdBrowser/ladybird/commit/1fbf2023c83882543e82bde4b264a496d8afa09d) — LibJS: Expand lexer identifier cache to all identifiers

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Rust/src/lexer.rs`.
- **Native evidence:** `libjs/parser_names.v`.

The native per-parse interner accepts UTF-16 identifiers of all lengths/code units with open-addressed lookup. It has no upstream small-ASCII cache restriction to expand. Token decoding remains separate.

### [36fe4d4af32f](https://github.com/LadybirdBrowser/ladybird/commit/36fe4d4af32f88937bf81aec9712a1ce1476a7cd) — LibJS: Avoid alloc in ScopeRecord::variable() on cache hit

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Rust/src/scope_collector.rs`.
- **Native evidence:** `libjs/scope_collector.v`; `libjs/parser_names.v`.

Native ScopeCollector.variable checks existing map values before inserting; common declaration/identifier paths reuse the interner UTF-8 key. The insertion-only allocation benefit relevant to this source is already present.

### [1d5e976fbba0](https://github.com/LadybirdBrowser/ladybird/commit/1d5e976fbba02e40637283d27a179b323cb115f9) — LibJS: Use SharedUtf16String keys in identifier_groups

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Rust/src/scope_collector.rs`.
- **Native evidence:** `libjs/scope_collector.v`; `libjs/parser_names.v`.

Common native identifier-group paths use register_identifier_key with interned UTF-8 keys. Compatibility paths still accept UTF-16 and convert it. Hot-path sharing exists, but not every registration caller avoids conversion.

### [d566a81b5cd4](https://github.com/LadybirdBrowser/ladybird/commit/d566a81b5cd4b8730e31ab2eabe9de0012932dc9) — LibJS: Remove redundant name param from register_identifier

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 4 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Rust/src/parser/declarations.rs`; `Libraries/LibJS/Rust/src/parser/expressions.rs`; `Libraries/LibJS/Rust/src/parser/statements.rs`; `Libraries/LibJS/Rust/src/scope_collector.rs`.
- **Native evidence:** `libjs/scope_collector.v`; `libjs/declarations.v`; `libjs/statements.v`.

Native hot paths use register_identifier_key without rebuilding names. Compatibility register_identifier still accepts explicit UTF-16 and converts it. The broader Rust signature cleanup is not applied mechanically; the selected binding/catch feature removes copies in additional callers.

### [6e33d36eb57e](https://github.com/LadybirdBrowser/ladybird/commit/6e33d36eb57e29a5e5dce19d939f74b1c323f57a) — LibJS: Cache common identifier spellings in the lexer

- **Disposition:** Existing partial.
- **Review depth:** Selected production patches.
- **Changed files:** 10 total; 10 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Rust/src/ast.rs`; `Libraries/LibJS/Rust/src/bytecode/codegen.rs`; `Libraries/LibJS/Rust/src/lexer.rs`; `Libraries/LibJS/Rust/src/lib.rs`; `Libraries/LibJS/Rust/src/parser.rs`; `Libraries/LibJS/Rust/src/parser/declarations.rs`; `Libraries/LibJS/Rust/src/parser/expressions.rs`; `Libraries/LibJS/Rust/src/parser/statements.rs`; `Libraries/LibJS/Rust/src/scope_collector.rs`; `Libraries/LibJS/Rust/src/token.rs`.
- **Native evidence:** `libjs/parser_names.v`; `libjs/lexer.v`; `libjs/scope_collector.v`.

Reviewed upstream lexer.rs, token.rs and scope_collector.rs. ParserNames shares native code units/UTF-8 keys after decoding, including non-ASCII names. Escaped-identifier decoding can still allocate in the lexer; the complete upstream shared-token representation is not present or claimed equivalent.

### [42b93a85fe64](https://github.com/LadybirdBrowser/ladybird/commit/42b93a85fe64491cd6542b0e932ac7cae6b99690) — LibWeb: Remove fallbacks for computing style on disconnected elements

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Length.cpp`; `Libraries/LibWeb/CSS/StyleComputer.cpp`.
- **Native evidence:** `css/css.v`; `css/style_computer.v`; `css/computed_interpolation.v`.

Source removes defensive disconnected-document fallbacks after an upstream owner invariant. V still uses optional computed style/document/navigable boundaries in reduced embeddings; removing these guards without that invariant would be unsafe.

### [8bd1b383ea67](https://github.com/LadybirdBrowser/ladybird/commit/8bd1b383ea67014dbdb4907dd39ca7f15e80b351) — LibWeb: Use correct inherited font size when canvas is not connected

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/StyleComputer.cpp`; `Libraries/LibWeb/CSS/StyleComputer.h`; `Libraries/LibWeb/HTML/Canvas/CanvasTextDrawingStyles.cpp`.
- **Native evidence:** `html/canvas_text_drawing_styles.v`; `css/computed_interpolation.v`.

DrawingState defaults to a 10px font, but set_font still resolves with document/default LengthResolutionContext and has no caller-supplied initial-font-size override for relative/keyword inheritance. Correct 10px disconnected inheritance remains a coordinated font-computation follow-up.

### [c0b23c212467](https://github.com/LadybirdBrowser/ladybird/commit/c0b23c2124673390aa53668736df224e122d0cca) — LibWeb: Ensure canvas style is updated before absolutizing canvas font

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 5 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/Canvas/CanvasTextDrawingStyles.cpp`.
- **Native evidence:** `html/canvas_text_drawing_styles.v`; `html/canvas_state.v`; `html/canvas_rendering_context_2d.v`.

CanvasState retains a document, not the connected HTMLCanvasElement computation owner. A faithful update-style-before-font-absolutization port requires that element owner and the computed-font series; no shallow document-wide style update was substituted.

### [f72cab149242](https://github.com/LadybirdBrowser/ladybird/commit/f72cab1492420246f2e669ad682a014e291328f6) — LibWeb: Respect `font-variant` when setting canvas font

- **Disposition:** Translated.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/Canvas/CanvasTextDrawingStyles.cpp`.
- **Native evidence:** `html/canvas_text_drawing_styles.v`; `css/font_face_values.v`; `css/font_key_scratch.v`; `css/computed_interpolation.v`.

Native state already stores the font-variant shorthand. The new helper reads its small-caps setting and passes FontFeatureData to the existing document FontComputer cascade/shaping path. ComputedFontCacheKey.id() gains the native caps discriminator required to prevent normal/small-caps cascade collisions for both canvas and computed-style callers. Worker font-source and computed-value normalization remain separate.

### [df73c0e9b56e](https://github.com/LadybirdBrowser/ladybird/commit/df73c0e9b56e3c3c564187631d4f85029413d29f) — LibWeb: Don't unnecessarily absolutize style value

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/StyleComputer.cpp`; `Libraries/LibWeb/CSS/StyleComputer.h`.
- **Native evidence:** `css/computed_interpolation.v`.

compute_font_feature_tag_value_list already consumes its absolutized value and ignores the retained compatibility context argument; it does not repeat absolutization. No signature-only cleanup needed.

### [20fb7e64bf6e](https://github.com/LadybirdBrowser/ladybird/commit/20fb7e64bf6e29bed579dd73b079cb5ee6eeb340) — LibWeb: Store computed canvas context font value

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 5 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/Canvas/CanvasTextDrawingStyles.cpp`.
- **Native evidence:** `html/canvas_text_drawing_styles.v`; `html/canvas_state.v`; `css/computed_interpolation.v`.

Canvas still retains the declared shorthand and a separately resolved size. Full computed font storage, relative weight/style/size inheritance, and line-height normalization require a coordinated element/document/worker computation owner. The getter dispatch is translated separately with this limitation explicit.

### [7d15916754c1](https://github.com/LadybirdBrowser/ladybird/commit/7d15916754c1d17385bc4536a271ccfb4cb1399f) — LibWeb: Use correct LRC for absolutizing canvas font values

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 6 total; 6 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/Canvas/CanvasTextDrawingStyles.cpp`; `Libraries/LibWeb/HTML/CanvasRenderingContext2D.cpp`; `Libraries/LibWeb/HTML/HTMLCanvasElement.cpp`; `Libraries/LibWeb/HTML/HTMLCanvasElement.h`; `Libraries/LibWeb/HTML/OffscreenCanvas.cpp`; `Libraries/LibWeb/HTML/OffscreenCanvas.h`.
- **Native evidence:** `html/canvas_text_drawing_styles.v`; `html/canvas_state.v`; `html/canvas_rendering_context_2d.v`.

On-screen state currently retains its document, while the source computation uses connected element style or dedicated 10px offscreen/disconnected metrics plus abstract-element tree counting. That complete computation context is deferred; no claim of relative-font parity.

### [4fcb82143b66](https://github.com/LadybirdBrowser/ladybird/commit/4fcb82143b6692a9b73b0b56ff0f72ec8c8a601b) — LibWeb: Disallow tree counting functions in most canvas context setters

- **Disposition:** Translated.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Parser/Parser.cpp`; `Libraries/LibWeb/HTML/Canvas/CanvasTextDrawingStyles.cpp`.
- **Native evidence:** `css/parser_value_logic.v`; `html/canvas_text_drawing_styles.v`; `html/canvas_fill_stroke_styles.v`; `html/canvas_rendering_algorithms.v`.

Generic canvas parsing already rejects tree-counting functions. The new wiring applies that context to offscreen fonts/fill/stroke/shadow colors and preserves tree-counting acceptance only for element-backed font grammar. Resolving accepted on-screen tree-counting font values remains a separate native computation limitation.

### [1fdcea2b7bb5](https://github.com/LadybirdBrowser/ladybird/commit/1fdcea2b7bb5a7133e5aba6b4b1731c4383bbb0b) — LibWeb: Disallow `random()` in canvas context value setters

- **Disposition:** Translated.
- **Review depth:** Full production diff.
- **Changed files:** 10 total; 8 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Parser/Parser.cpp`; `Libraries/LibWeb/CSS/Parser/Parser.h`; `Libraries/LibWeb/CSS/Parser/ValueParsing.cpp`; `Libraries/LibWeb/HTML/Canvas/CanvasFillStrokeStyles.cpp`; `Libraries/LibWeb/HTML/Canvas/CanvasTextDrawingStyles.cpp`; `Libraries/LibWeb/HTML/CanvasGradient.cpp`; `Libraries/LibWeb/HTML/CanvasRenderingContext2D.cpp`; `Libraries/LibWeb/HTML/OffscreenCanvasRenderingContext2D.cpp`.
- **Native evidence:** `css/css.v`; `css/parser_value_logic.v`; `html/canvas_text_drawing_styles.v`; `html/canvas_fill_stroke_styles.v`; `html/canvas_rendering_algorithms.v`; `html/canvas_gradient.v`.

Adds the on-screen font context to the random() prohibition and wires missing font/fill/stroke/shadow setter paths through canvas-specific parsing. Gradient stops, letter spacing and filters already used the generic path. Color resolution and rejected-assignment behavior remain unchanged.

### [3342fc897f63](https://github.com/LadybirdBrowser/ladybird/commit/3342fc897f638e5f4e49d42d4d89da0ad59cbdb1) — LibWeb: Serialize `CanvasTextDrawingStyles::font` correctly

- **Disposition:** Partially translated.
- **Review depth:** Full production diff.
- **Changed files:** 20 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/Canvas/CanvasTextDrawingStyles.cpp`.
- **Native evidence:** `html/canvas_text_drawing_styles.v`; `css/more_style_values.v`; `html/offscreen_canvas.v`; `html/canvas_rendering_algorithms.v`; `browserjs/canvas_host.v`.

The shared font serializer helper serves CanvasTextDrawingStyles and the live OffscreenCanvasRenderingContext2D getter; the on-screen context and browser bindings delegate to this path. It uses resolved-value font shorthand serialization with the initial default fallback preserved. Native state still contains declared values: computed normalization, forcing line-height normal, and connected/disconnected inheritance are explicitly deferred to the companion font-computation series.

### [d4978136e8fe](https://github.com/LadybirdBrowser/ladybird/commit/d4978136e8fe6f0b12108b0163da6ce3d77622c4) — LibWeb: Remove old comment in `CanvasTextDrawingStyles::set_font`

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/Canvas/CanvasTextDrawingStyles.cpp`.
- **Native evidence:** `html/canvas_text_drawing_styles.v`.

The obsolete upstream comment is absent in native code. Current native resolution comments describe its document-based path; no edit needed.

### [27a00f19c5b3](https://github.com/LadybirdBrowser/ladybird/commit/27a00f19c5b397ed507ea40350517854ff6043f0) — LibWeb: Update correct value for canvas stroke style setter

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/Canvas/CanvasFillStrokeStyles.cpp`.
- **Native evidence:** `html/canvas_fill_stroke_styles.v`.

set_stroke_style already assigns drawing_state.stroke_style for all string/gradient/pattern alternatives, leaving fill_style untouched.

### [9518e314c5ec](https://github.com/LadybirdBrowser/ladybird/commit/9518e314c5ecc655fadbe1a02527364b8408b394) — LibJS: Handle null console client in group() and group_collapsed()

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibJS/Console.cpp`.
- **Native evidence:** `libjsdom/host.v`; `html/workers.v`.

Upstream guards a null client in Console grouping. Native DOM console hooks and WorkerDebugConsoleClient are different owners; no matching Console formatter/client-group implementation was found. No speculative guard was added to unrelated logging.

### [afc0f8b49524](https://github.com/LadybirdBrowser/ladybird/commit/afc0f8b49524bbfa00e0f4c6bae8df9851e938fd) — LibRegex: Use Unicode ID_Start/ID_Continue for named group names

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibRegex/Rust/src/parser.rs`; `Libraries/LibRegex/Rust/src/unicode_ffi.rs`; `Libraries/LibRegex/RustRegex.cpp`.
- **Native evidence:** `libjs/regex_unicode_property_names.v`; `libjs/regex_parser_escape.v`.

Native named-capture checks already use Unicode ID_Start/ID_Continue plus ECMAScript dollar/underscore and join-control allowances. The inspected RegExp identifier path includes the Unicode membership behavior added upstream.

### [84e0b7d36f26](https://github.com/LadybirdBrowser/ladybird/commit/84e0b7d36f2620189807e7a3304a4ecfdceb4d68) — LibWeb: Increment the fetch generation when cancelling media fetch

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLMediaElement.cpp`.
- **Native evidence:** `html/html_media_element.v`; `media/playback.v`.

Native cancel_the_fetching_process already increments the resource generation, and decoder/interrupted-fetch paths call it. However the source unsupported-format callback is owned by a RemoteFetchData/PlaybackManager bridge absent from this HTML adapter; host reset still cancels outstanding metadata completions. No broader asynchronous unsupported-format race guarantee is claimed.

### [6a46bcaf35cd](https://github.com/LadybirdBrowser/ladybird/commit/6a46bcaf35cdbdf8ec4a08d1ce39b71869a2dc72) — LibWeb: Remove an unused capture in the media data request callback

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLMediaElement.cpp`.
- **Native evidence:** `html/html_media_element.v`.

This removes a C++ RemoteFetchData lambda reference capture. Native fetch hooks and range-restart callbacks have no corresponding incremental stream/captured RemoteFetchData field; no faithful independent V edit is needed without that transport-owner migration.

### [a19c40aac5ef](https://github.com/LadybirdBrowser/ladybird/commit/a19c40aac5efefb5f2cfd2e4977c7333053271fb) — LibWeb: Move closing of incremental media streams to the fetch cancel

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLMediaElement.cpp`.
- **Native evidence:** `html/html_media_element.v`; `media/playback.v`.

The native HTML owner has no IncrementallyPopulatedStream/RemoteFetchData to close. Transport and decoder cancellation are delegated to playback/fetch host hooks; importing stream.close locally would fabricate an absent owner. Keep the shared cancellation-generation behavior and defer the stream-owner integration.

### [8208d6f3c5a2](https://github.com/LadybirdBrowser/ladybird/commit/8208d6f3c5a2d95fae4bc2951d128e1b4bf6040c) — LibMedia: Ignore unknown track types in FFmpegDemuxer

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibMedia/FFmpeg/FFmpegDemuxer.cpp`.
- **Native evidence:** `native/include/native_ffmpeg_playback_darwin.h`; `native/include/native_media_linux.h`.

Read the entire production guard, excluding tests, and inspected native stream selection. The native FFmpeg WebM adapter explicitly asks av_find_best_stream for AUDIO and VIDEO and checks its result; it does not index a fixed preferred-track array with an unrecognized media-type enum. Linux delegates track handling to GStreamer. The specific out-of-bounds mechanism is avoided; this is not full LibMedia demuxer parity.

### [243465391a0d](https://github.com/LadybirdBrowser/ladybird/commit/243465391a0d36f4ff8c53a51d2c9321ee111037) — LibWeb: Cache hardcoded counter styles

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/CounterStyle.cpp`.
- **Native evidence:** `css/counter_values.v`.

Source caches immutable CounterStyle objects. V returns public-mutable CounterStyle records with mutable nested arrays; simply sharing a global cached value would change aliasing/lifetime guarantees. Read-only owner and persistent allocation design is required before reusing these defaults.

### [67e4633638f5](https://github.com/LadybirdBrowser/ladybird/commit/67e4633638f500283fc5951ac76c43c3ffe3a3be) — LibWeb/CSS: Make SelectorEngine more compatible with AbstractElement

- **Disposition:** Deferred.
- **Review depth:** Message/native-owner.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/SelectorEngine.cpp`.
- **Native evidence:** `css/selectors.v`; `dom/shadow_mutation_misc.v`.

The source migrates the full selector engine to AbstractElement semantics. Native matching still accepts concrete Element plus explicit pseudo/scope parameters; the broad pseudo-element owner conversion is deferred, preserving existing part/slotted and invalidation work.

### [73e602f921e8](https://github.com/LadybirdBrowser/ladybird/commit/73e602f921e808ee2327520e845ca2fe1fdb5612) — LibWeb/CSS: Rename internal `matches()` functions

- **Disposition:** Deferred.
- **Review depth:** Message/native-owner.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/SelectorEngine.cpp`.
- **Native evidence:** `css/selectors.v`.

C++ internal matcher rename only. Native helpers already have distinct names such as matches_selector_at and matches_simple; no behavior change is needed.

### [f11207fee1a1](https://github.com/LadybirdBrowser/ladybird/commit/f11207fee1a1615aefdc579ba84d8980b1417516) — LibWeb/CSS: Pass AbstractElement to SelectorEngine::matches

- **Disposition:** Deferred.
- **Review depth:** Message/native-owner.
- **Changed files:** 8 total; 8 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/SelectorEngine.cpp`; `Libraries/LibWeb/CSS/SelectorEngine.h`; `Libraries/LibWeb/CSS/StyleComputer.cpp`; `Libraries/LibWeb/DOM/AbstractElement.cpp`; `Libraries/LibWeb/DOM/AbstractElement.h`; `Libraries/LibWeb/DOM/Document.cpp`; `Libraries/LibWeb/DOM/Element.cpp`; `Libraries/LibWeb/DOM/ParentNode.cpp`.
- **Native evidence:** `css/selectors.v`; `css/style_scope_cache.v`; `dom/shadow_mutation_misc.v`.

Passing AbstractElement throughout upstream matching requires the larger matcher/pseudo-element owner conversion. Native concrete-element matching with explicit pseudo arguments is preserved.

### [43f0b2845d17](https://github.com/LadybirdBrowser/ladybird/commit/43f0b2845d179598044d776bfc3708514a25fa2e) — LibWeb/CSS: Rename Selector::pseudo_element() to target_pseudo_element()

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Selector.cpp`; `Libraries/LibWeb/CSS/Selector.h`; `Libraries/LibWeb/CSS/SelectorEngine.cpp`.
- **Native evidence:** `css/selectors.v`; `css/style_scope_cache.v`.

Native Selector.target_pseudo_element already names the final target and is consumed by rule matching/serialization; existing part/slotted behavior is retained.

### [492cfc58d9e4](https://github.com/LadybirdBrowser/ladybird/commit/492cfc58d9e4e7edc19caa7401706460b3d5fa19) — LibWeb/CSS: Add flags for element-backed & tree-abiding pseudo-elements

- **Disposition:** Deferred.
- **Review depth:** Message/native-owner.
- **Changed files:** 3 total; 3 non-test paths.
- **Upstream production paths:** `Documentation/CSSGeneratedFiles.md`; `Libraries/LibWeb/CSS/PseudoElements.json`; `Meta/Lagom/Tools/CodeGenerators/LibWeb/GenerateCSSPseudoElement.cpp`.
- **Native evidence:** `css/selectors.v`.

The new element-backed/tree-abiding source flags support the broader pseudo-element selector representation. Native target-pseudo and explicit part/slotted paths do not yet expose that full metadata model; no isolated unused flag introduced.

### [648ececa622a](https://github.com/LadybirdBrowser/ladybird/commit/648ececa622ad04884c6199e79dd6c02a79e2260) — LibWeb: Remove unused `ran_media_element_task` variable

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/HTMLMediaElement.cpp`.
- **Native evidence:** `html/html_media_element.v`.

The native media source failure path has no escaping ran_media_element_task local/capture. Existing queued tasks and failure handling therefore already avoid the removed C++ variable lifetime.

### [55262fb6a3de](https://github.com/LadybirdBrowser/ladybird/commit/55262fb6a3de06794c70b7875f03656072b3f60c) — LibWeb: Close IDB connections when the page is destroyed

- **Disposition:** Partially translated.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/DOM/Document.cpp`; `Libraries/LibWeb/HTML/WindowOrWorkerGlobalScope.cpp`; `Libraries/LibWeb/HTML/WindowOrWorkerGlobalScope.h`.
- **Native evidence:** `html/window_or_worker_global_scope.v`; `html/window_context.v`; `indexeddb/database.v`; `indexeddb/algorithm_operations.v`; `indexeddb/internal_operations.v`; `browserjs/indexed_db_binding_jsc.c.v`; `html/event_loop.v`; `indexeddb/transaction.v`.

Added unloading cleanup that snapshots registered databases and connection lists, matches the cached factory’s global context identity, skips close-pending connections, and requests non-forced close under persistent allocation. Idle connections close immediately; active transactions remain intact and their connections become close-pending. Existing database tasks are associated with the document and may be discarded after destruction, so physical completion of every active/committing connection is outside this slice; no abort or task-owner lifecycle redesign is claimed. Physical GC/weak-reference handling remains separate.

### [61b9be47ce12](https://github.com/LadybirdBrowser/ladybird/commit/61b9be47ce12db7e9f59876cb5a4bb17487e6fd8) — LibWeb: Open waiting IDB connections when the previous one is GCed

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/IndexedDB/IDBDatabase.cpp`; `Libraries/LibWeb/IndexedDB/IDBDatabase.h`.
- **Native evidence:** `indexeddb/database.v`; `indexeddb/internal_operations.v`; `indexeddb/global_context.v`.

Native IDBDatabase has explicit close/transaction completion and strong associated-connection lists, but no physical collector finalizer/post-GC task callback. Adding the C++ finalize logic without weak ownership and GC notification would not implement this source safely.

### [c64d27665326](https://github.com/LadybirdBrowser/ladybird/commit/c64d276653264ab153a9d9a8d148c92036863545) — LibWeb: Make IDB connections weakly-referenced by their database

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/IndexedDB/Internal/Database.cpp`; `Libraries/LibWeb/IndexedDB/Internal/Database.h`.
- **Native evidence:** `indexeddb/database.v`; `indexeddb/internal_operations.v`.

Associated connections and pending waits are native strong arrays. Replacing them with raw addresses would create dangling pointers under current allocation owners; a real weak reference/liveness registry must precede this GC ownership migration.

### [41bf133d3cf6](https://github.com/LadybirdBrowser/ladybird/commit/41bf133d3cf65a16b1e148f6d12cb88307508257) — LibWeb: Dissociate IndexedDB connections after they've been closed

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/IndexedDB/Internal/Algorithms.cpp`; `Libraries/LibWeb/IndexedDB/Internal/Database.h`.
- **Native evidence:** `indexeddb/database.v`; `indexeddb/internal_operations.v`.

IDBDatabase.finish_close already snapshots closed object-store names, marks closed, dissociates itself and checks pending connection waits. Native connection counters are updated by dissociate.

### [4735908d4173](https://github.com/LadybirdBrowser/ladybird/commit/4735908d41734badbfdf0cd971fb375c7cbdc671) — LibWeb: Make ViewportPaintable::visual_context_tree() return reference

- **Disposition:** Deferred.
- **Review depth:** Message/native-owner.
- **Changed files:** 4 total; 4 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/DOM/Document.cpp`; `Libraries/LibWeb/Painting/Paintable.cpp`; `Libraries/LibWeb/Painting/PaintableBox.cpp`; `Libraries/LibWeb/Painting/ViewportPaintable.h`.
- **Native evidence:** `layout/typed_paint_adapter.v`; `painting/display_list.v`.

C++ reference-return lifetime cleanup for ViewportPaintable visual-context trees has no matching pointer-return API in the native retained paint adapter. Native ownership migration remains separate.

### [115531eef1cb](https://github.com/LadybirdBrowser/ladybird/commit/115531eef1cbaf7d26a71f58abd64496b6104eb5) — LibWeb: Sort update-the-rendering docs per HTML spec

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/DOM/Document.cpp`; `Libraries/LibWeb/HTML/EventLoop/EventLoop.cpp`; `Libraries/LibWeb/HTML/EventLoop/EventLoop.h`.
- **Native evidence:** `html/event_loop.v`; `dom/document.v`; `html/window_context.v`.

Native EventLoop already lazily sorts registered documents by visiting container documents before children; register and Document.set_navigable invalidate the cache. This matches the actual upstream DFS implementation. Neither implementation independently reorders sibling containers by shadow-tree order beyond its existing registration sequence, so full sibling-order conformance is not asserted.

### [af03e07f90bd](https://github.com/LadybirdBrowser/ladybird/commit/af03e07f90bd119367241f7ca6998dbb79dc877b) — LibWeb: Clamp replaced element min/max sizes in the content box space

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 11 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Layout/FormattingContext.cpp`.
- **Native evidence:** `layout/replaced_sizing.v`.

Native replaced_axis_constraints resolves min/max constraints through resolve_replaced_content_size before comparisons; both per-axis clamps and the aspect-ratio constraint table use content-box measurements and preserve newer block-axis intrinsic rerun behavior.

### [a5dd857380f3](https://github.com/LadybirdBrowser/ladybird/commit/a5dd857380f3a129e6c8df3e5dc4095a51a6ddf5) — LibWeb: Fix XML processing instruction placement

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 3 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/DOM/Document.cpp`; `Libraries/LibXML/Parser/Parser.cpp`.
- **Native evidence:** `dom/document.v`; `html/xml_parser.v`; `xmlcompat/parser.v`.

Document.is_child_allowed already admits processing-instruction children. The current XML adapter publishes PI nodes in document child order and consumes the entire DTD/internal subset as inert markup, so subset PIs cannot leak into the DOM.

### [a2e735b94c88](https://github.com/LadybirdBrowser/ladybird/commit/a2e735b94c88676b3fc95c820825124eb1a10bb5) — LibWeb: Fire unhandled dedicated worker exceptions on the parent global

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 12 total; 8 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/WindowOrWorkerGlobalScope.cpp`; `Libraries/LibWeb/HTML/WorkerAgentParent.cpp`; `Libraries/LibWeb/Page/Page.h`; `Libraries/LibWeb/Worker/WebWorkerClient.cpp`; `Libraries/LibWeb/Worker/WebWorkerClient.h`; `Libraries/LibWeb/Worker/WebWorkerClient.ipc`; `Services/WebWorker/PageHost.cpp`; `Services/WebWorker/PageHost.h`.
- **Native evidence:** `html/window_or_worker_global_scope.v`; `html/workers.v`; `page/worker_reporting_boundary.v`; `browserjs/worker_agent_runtime_jsc.c.v`.

Unhandled dedicated-worker exceptions already forward metadata to WorkerAgentParent, queue the outside global DOM-manipulation task, dispatch a cancelable error with null error payload and report on the parent global only if uncanceled. Native worker runtime and page reporting paths retain this route.

### [e15b1a33cbb8](https://github.com/LadybirdBrowser/ladybird/commit/e15b1a33cbb81c0c19074a11d206a2e82c90bea7) — LibWeb: Parse sizes media conditions per HTML

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 8 total; 4 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/Parser/MediaParsing.cpp`; `Libraries/LibWeb/CSS/Parser/Parser.cpp`; `Libraries/LibWeb/CSS/StyleValues/CalculatedStyleValue.cpp`; `Libraries/LibWeb/CSS/StyleValues/CalculatedStyleValue.h`.
- **Native evidence:** `css/parser_value_logic.v`; `css/media_queries.v`; `css/css.v`; `html/source_set.v`.

Native sizes uses restricted media conditions evaluated as two-valued booleans, rejects invalid general-enclosed components, handles raw lengths, and exposes resolve_raw_length. The source rejects all non-finite raw results whereas the current native source-size guard rejects infinity but permits NaN for later top-level censoring; no semantic reversal without newer-owner evidence. Full source parity is not claimed.

### [ae94b2e1a60f](https://github.com/LadybirdBrowser/ladybird/commit/ae94b2e1a60f1dfcca9f3a26f8d028f4a6bac174) — LibWeb: Remove debug log for unimplemented Navigator.maxTouchPoints

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/Navigator.cpp`.
- **Native evidence:** `html/navigator.v`.

Navigator.max_touch_points already returns zero without logging. Actual touch-device reporting remains outside this removed diagnostic.

### [cfe7ddc80588](https://github.com/LadybirdBrowser/ladybird/commit/cfe7ddc80588bbca526bd2ba9433ba6fb40d7e4e) — LibWeb: Add support for handling drag-and-drop events of DOM elements

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 6 total; 4 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Page/DragAndDropEventHandler.cpp`; `Libraries/LibWeb/Page/DragAndDropEventHandler.h`; `Libraries/LibWeb/Page/EventHandler.cpp`; `Libraries/LibWeb/Page/EventHandler.h`.
- **Native evidence:** `page/drag_and_drop.v`; `page/event_handler.v`; `page/dom_pointer_events.v`.

The native owner retains drag-state/drop-effect bookkeeping and a 5px non-DOM InputTarget threshold, but its DragDispatch records/cancellation inputs do not implement the source DOM DragEvent dispatch, draggable ancestor/source-node ownership and URI payload construction. Live DOM pointer moves return through ordinary pointer dispatch; a coordinated drag data/DOM bridge is required.

### [b7076c366d5f](https://github.com/LadybirdBrowser/ladybird/commit/b7076c366d5fb0aea2c04aacfe3d1b63eed4b58d) — LibWeb: Work around a spec bug regarding cancelling dragenter events

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 5 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Page/DragAndDropEventHandler.cpp`; `Libraries/LibWeb/Page/DragAndDropEventHandler.h`; `Libraries/LibWeb/Page/EventHandler.cpp`.
- **Native evidence:** `page/drag_and_drop.v`; `page/event_handler.v`.

Native handle_drag_move already chooses the new DragTarget independently of dragenter cancellation. Its target is an adapter record rather than a DOM Node, so the source element/first-element-ancestor resolution and actual event dispatch remain part of the deferred DOM drag bridge.

### [dafb5cbe0504](https://github.com/LadybirdBrowser/ladybird/commit/dafb5cbe0504d2a1917d46f95ce295855fbd9aa8) — LibWeb: Add a method to traverse inclusive ancestors by type

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/TreeNode.h`.
- **Native evidence:** `dom/node.v`; `page/drag_and_drop.v`.

The source adds a generic C++ inclusive-ancestor-by-type helper solely to support the draggable ancestor walk. V retains typed casts and explicit parent traversal; introducing an unused generic helper would not supply the missing DOM drag consumer.

### [3d2a2ebaa9e7](https://github.com/LadybirdBrowser/ladybird/commit/3d2a2ebaa9e739416494d8b07f03ff49e175dfd6) — LibWeb: Add missing include to DragAndDropEventHandler.h

- **Disposition:** Not selected (tooling/docs).
- **Review depth:** Full production diff.
- **Changed files:** 1 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Page/DragAndDropEventHandler.h`.
- **Native evidence:** `page/drag_and_drop.v`.

C++ RefPtr include-only build correction; the native V drag owner has no header include graph to repair.

### [bb0f244667dd](https://github.com/LadybirdBrowser/ladybird/commit/bb0f244667dd90d7babde27bd952deeee6e91e42) — LibWeb: Remove ShadowRealm HTML integration

- **Disposition:** Existing partial.
- **Review depth:** Message/native-owner.
- **Changed files:** 71 total; 71 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Animations/Animation.cpp`; `Libraries/LibWeb/Bindings/AudioConstructor.cpp`; `Libraries/LibWeb/Bindings/ImageConstructor.cpp`; `Libraries/LibWeb/Bindings/Intrinsics.cpp`; `Libraries/LibWeb/Bindings/MainThreadVM.cpp`; `Libraries/LibWeb/Bindings/MainThreadVM.h`; `Libraries/LibWeb/Bindings/OptionConstructor.cpp`; `Libraries/LibWeb/Bindings/SyntheticHostDefined.cpp`; `Libraries/LibWeb/Bindings/SyntheticHostDefined.h`; `Libraries/LibWeb/CMakeLists.txt`; `Libraries/LibWeb/CSS/CSSStyleSheet.cpp`; `Libraries/LibWeb/ContentSecurityPolicy/PolicyList.cpp`; `Libraries/LibWeb/ContentSecurityPolicy/Violation.cpp`; `Libraries/LibWeb/CredentialManagement/PasswordCredential.cpp`; `Libraries/LibWeb/DOM/Document.cpp`; `Libraries/LibWeb/DOM/Node.cpp`; `Libraries/LibWeb/DOM/Text.cpp`; `Libraries/LibWeb/DOMURL/DOMURL.cpp`; `Libraries/LibWeb/Fetch/Fetching/Fetching.cpp`; `Libraries/LibWeb/Fetch/Response.cpp`; `Libraries/LibWeb/FileAPI/BlobURLStore.cpp`; `Libraries/LibWeb/Forward.h`; `Libraries/LibWeb/Gamepad/GamepadHapticActuator.cpp`; `Libraries/LibWeb/Gamepad/NavigatorGamepad.cpp`; `Libraries/LibWeb/HTML/CrossOrigin/AbstractOperations.cpp`; `Libraries/LibWeb/HTML/CrossOrigin/CrossOriginPropertyDescriptorMap.h`; `Libraries/LibWeb/HTML/EventLoop/EventLoop.cpp`; `Libraries/LibWeb/HTML/EventLoop/EventLoop.h`; `Libraries/LibWeb/HTML/HTMLScriptElement.cpp`; `Libraries/LibWeb/HTML/Navigable.cpp`; `Libraries/LibWeb/HTML/Navigation.cpp`; `Libraries/LibWeb/HTML/Navigator.cpp`; `Libraries/LibWeb/HTML/Scripting/ClassicScript.cpp`; `Libraries/LibWeb/HTML/Scripting/ClassicScript.h`; `Libraries/LibWeb/HTML/Scripting/Environments.cpp`; `Libraries/LibWeb/HTML/Scripting/Environments.h`; `Libraries/LibWeb/HTML/Scripting/Fetching.cpp`; `Libraries/LibWeb/HTML/Scripting/Fetching.h`; `Libraries/LibWeb/HTML/Scripting/ModuleScript.cpp`; `Libraries/LibWeb/HTML/Scripting/ModuleScript.h`; `Libraries/LibWeb/HTML/Scripting/Script.cpp`; `Libraries/LibWeb/HTML/Scripting/Script.h`; `Libraries/LibWeb/HTML/Scripting/SyntheticRealmSettings.cpp`; `Libraries/LibWeb/HTML/Scripting/SyntheticRealmSettings.h`; `Libraries/LibWeb/HTML/Scripting/TemporaryExecutionContext.cpp`; `Libraries/LibWeb/HTML/Scripting/TemporaryExecutionContext.h`; `Libraries/LibWeb/HTML/SharedWorker.cpp`; `Libraries/LibWeb/HTML/StructuredSerialize.cpp`; `Libraries/LibWeb/HTML/Window.cpp`; `Libraries/LibWeb/HTML/WindowOrWorkerGlobalScope.cpp`; `Libraries/LibWeb/HTML/WindowProxy.cpp`; `Libraries/LibWeb/HTML/Worker.cpp`; `Libraries/LibWeb/HTML/WorkerGlobalScope.cpp`; `Libraries/LibWeb/HighResolutionTime/Performance.cpp`; `Libraries/LibWeb/HighResolutionTime/TimeOrigin.cpp`; `Libraries/LibWeb/Page/Page.cpp`; `Libraries/LibWeb/ResizeObserver/ResizeObserver.cpp`; `Libraries/LibWeb/SVG/SVGScriptElement.cpp`; `Libraries/LibWeb/UserTiming/PerformanceMark.cpp`; `Libraries/LibWeb/WebAudio/AudioContext.cpp`; `Libraries/LibWeb/WebAudio/BaseAudioContext.cpp`; `Libraries/LibWeb/WebDriver/ExecuteScript.cpp`; `Libraries/LibWeb/WebIDL/AbstractOperations.cpp`; `Libraries/LibWeb/WebIDL/CallbackType.cpp`; `Libraries/LibWeb/WebIDL/CallbackType.h`; `Libraries/LibWeb/WebSockets/WebSocket.cpp`; `Libraries/LibWeb/XHR/XMLHttpRequest.cpp`; `Meta/Lagom/Tools/CodeGenerators/LibWeb/BindingsGenerator/IDLGenerators.cpp`; `Meta/Lagom/Tools/CodeGenerators/LibWeb/GenerateWindowOrWorkerInterfaces.cpp`; `Services/WebContent/PageClient.cpp`; `Services/WebContent/WebContentConsoleClient.cpp`.
- **Native evidence:** `html/workers.v`; `html/scripting_runtime.v`; `libjs/realm.v`.

Root reviewed message/files and native owners only; the DOM ledger separately records selected callbacks. No active LibJS ShadowRealm intrinsic was found, but HTML retains an unexposed ShadowRealmGlobalScope and separate ScriptingRealm facade. This does not establish complete removal; cleanup remains deferred.

### [f27bc38aa7c8](https://github.com/LadybirdBrowser/ladybird/commit/f27bc38aa7c8db70ca9e40dccdf1fda6c7e98182) — Everywhere: Remove ShadowRealm support

- **Disposition:** Existing partial.
- **Review depth:** Message/native-owner.
- **Changed files:** 57 total; 32 non-test paths.
- **Upstream production paths:** `Libraries/LibIDL/ExposedTo.cpp`; `Libraries/LibIDL/ExposedTo.h`; `Libraries/LibJS/CMakeLists.txt`; `Libraries/LibJS/Forward.h`; `Libraries/LibJS/Print.cpp`; `Libraries/LibJS/Runtime/ErrorTypes.h`; `Libraries/LibJS/Runtime/FunctionPrototype.cpp`; `Libraries/LibJS/Runtime/GlobalObject.cpp`; `Libraries/LibJS/Runtime/Intrinsics.cpp`; `Libraries/LibJS/Runtime/ShadowRealm.cpp`; `Libraries/LibJS/Runtime/ShadowRealm.h`; `Libraries/LibJS/Runtime/ShadowRealmConstructor.cpp`; `Libraries/LibJS/Runtime/ShadowRealmConstructor.h`; `Libraries/LibJS/Runtime/ShadowRealmPrototype.cpp`; `Libraries/LibJS/Runtime/ShadowRealmPrototype.h`; `Libraries/LibJS/Runtime/VM.cpp`; `Libraries/LibJS/Runtime/VM.h`; `Libraries/LibJS/Runtime/WrappedFunction.cpp`; `Libraries/LibJS/Runtime/WrappedFunction.h`; `Libraries/LibJS/RustIntegration.cpp`; `Libraries/LibJS/RustIntegration.h`; `Libraries/LibWeb/Bindings/MainThreadVM.cpp`; `Libraries/LibWeb/CMakeLists.txt`; `Libraries/LibWeb/ContentSecurityPolicy/PolicyList.cpp`; `Libraries/LibWeb/ContentSecurityPolicy/Violation.cpp`; `Libraries/LibWeb/HTML/ShadowRealmGlobalScope.cpp`; `Libraries/LibWeb/HTML/ShadowRealmGlobalScope.h`; `Libraries/LibWeb/HTML/ShadowRealmGlobalScope.idl`; `Libraries/LibWeb/idl_files.cmake`; `Meta/CMake/libweb_generators.cmake`; `Meta/Lagom/Tools/CodeGenerators/LibWeb/GenerateWindowOrWorkerInterfaces.cpp`; `Meta/gn/secondary/Userland/Libraries/LibJS/BUILD.gn`.
- **Native evidence:** `html/workers.v`; `libjs/realm.v`.

Message/files and native-owner review found no active LibJS ShadowRealm intrinsic, but HTML retains an unexposed ShadowRealmGlobalScope record. The broad upstream removal was not read line by line or applied across all native owners.

### [e2e3c7fcdf4f](https://github.com/LadybirdBrowser/ladybird/commit/e2e3c7fcdf4ff33f2f982a4bddec008426b3c744) — LibWeb: Rebuild counter style cache lazily

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 8 total; 4 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/StyleScope.cpp`; `Libraries/LibWeb/CSS/StyleScope.h`; `Libraries/LibWeb/DOM/Document.cpp`; `Libraries/LibWeb/DOM/Document.h`.
- **Native evidence:** `css/counter_values.v`; `css/style_scope_cache.v`.

Native rule-cache invalidation dirties the counter cache; first registered_counter_styles_for_scope lookup rebuilds it, including user stylesheets. Scope inheritance and newer layer behavior are retained.

### [0b5ef8fa22a6](https://github.com/LadybirdBrowser/ladybird/commit/0b5ef8fa22a603af2114d6ce3bb856ef5e576975) — LibWeb: Invalidate styles after constructable sheet updates

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 5 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/CSSStyleSheet.cpp`; `Libraries/LibWeb/CSS/CSSStyleSheet.h`; `Libraries/LibWeb/DOM/StyleInvalidationReason.h`.
- **Native evidence:** `css/cssom_rules.v`; `css/adopted_style_sheets.v`.

replace/replace_sync reparent new rules then invalidate stylesheet owners, and set_disabled invalidates owners only on a changed flag. Native owner invalidation includes adopted documents and shadow roots plus newer previous-sheet-effects accounting.

### [1bfcf49ffe42](https://github.com/LadybirdBrowser/ladybird/commit/1bfcf49ffe42f38f80051100f4f847a7b1b117de) — LibWeb: Honor reversed axes for flex overflow

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 7 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Layout/FlexFormattingContext.cpp`; `Libraries/LibWeb/Layout/LayoutState.cpp`.
- **Native evidence:** `layout/overflow.v`; `layout/flex_formatting_context.v`.

Native flex line placement and overflow already use writing-mode/direction/effective flex axis reversal with directional padding/clipping. Its reverse unreachable-edge checks use native content-box >= boundaries, differing from this source strict padding-box comparisons; that integrated overflow behavior is retained rather than regressed by an older mechanical replacement.

### [91e7218c2271](https://github.com/LadybirdBrowser/ladybird/commit/91e7218c22712c86b0a4f20ef36094a3f3d7e3d8) — LibWeb/HTML: Enforce CORS-mode fetch when fetching Worker script

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 4 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/Scripting/Fetching.cpp`.
- **Native evidence:** `html/scripting_fetching.v`; `html/worker_constructor_csp.v`; `browserjs/worker_script_fetcher.v`.

fetch_classic_worker_script already builds same_origin mode and same_origin credentials requests. Native worker-constructor/fetch paths retain same-origin enforcement rather than upstream no-CORS workaround.

### [7f4600f0e92b](https://github.com/LadybirdBrowser/ladybird/commit/7f4600f0e92bf4fd7f7630f79af1233b44282e4a) — LibWeb: Apply newTarget prototype in legacy factory constructors

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 6 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Bindings/AudioConstructor.cpp`; `Libraries/LibWeb/Bindings/ImageConstructor.cpp`; `Libraries/LibWeb/Bindings/OptionConstructor.cpp`.
- **Native evidence:** `bindings/audio_constructor.v`; `bindings/image_constructor.v`; `bindings/option_constructor.v`; `bindings/intrinsics.v`; `libjsdom/html_element_interfaces.v`.

Legacy constructor adapters return DOM element records and accept no actual newTarget function/realm input. The separate PlatformObject prototype helper is not the same as the runtime DOM wrapper. Faithful inherited-prototype/error ordering requires wiring actual native constructor callbacks and wrapper realm identities, not attaching a synthetic prototype to the DOM record.

### [85765ccb5c9b](https://github.com/LadybirdBrowser/ladybird/commit/85765ccb5c9b9cd6cb5e5a003b0c84e9785ab968) — LibWeb: Factor newTarget prototype setup into WebIDL helper

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/WebIDL/AbstractOperations.h`; `Meta/Lagom/Tools/CodeGenerators/LibWeb/BindingsGenerator/IDLGenerators.cpp`.
- **Native evidence:** `bindings/intrinsics.v`; `bindings/interface_object.v`.

bindings.set_prototype_from_new_target already selects the supplied PlatformObject prototype or interface fallback in the target realm and preserves custom wrappers. It receives pre-extracted prototype/realm inputs and does not itself execute JS Get(newTarget,prototype)/GetFunctionRealm; legacy constructor integration remains deferred.

### [5b584fde1d07](https://github.com/LadybirdBrowser/ladybird/commit/5b584fde1d0794e25d24a96070fe671a5e11bd48) — LibWeb: Register JS-created FontFace objects for font matching

- **Disposition:** Existing partial.
- **Review depth:** Selected production patches.
- **Changed files:** 10 total; 7 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/CSSStyleSheet.cpp`; `Libraries/LibWeb/CSS/CSSStyleSheet.h`; `Libraries/LibWeb/CSS/FontComputer.cpp`; `Libraries/LibWeb/CSS/FontComputer.h`; `Libraries/LibWeb/CSS/FontFace.cpp`; `Libraries/LibWeb/CSS/FontFace.h`; `Libraries/LibWeb/CSS/FontFaceSet.cpp`.
- **Native evidence:** `css/font_face_values.v`; `css/font_face_precedence.v`.

Reviewed registration, loading, FontFaceSet and descriptor-mutation paths: native register/unregister hooks and loaded face matching already exist and preserve newer precedence/invalidation. Full C++ GC/loader-to-face owner migration is not asserted from the selected review; parsed_font_face still has native descriptor/worker limitations.

### [d0b1482e8037](https://github.com/LadybirdBrowser/ladybird/commit/d0b1482e8037047627d52d98a2bf012b169baf3e) — LibWeb: Consolidate OwnFontFaceKey and FontFaceKey into a single type

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/FontComputer.cpp`; `Libraries/LibWeb/CSS/FontComputer.h`.
- **Native evidence:** `css/font_face_values.v`.

Native FontFaceKey owns its family string and id() folds family case; lookup/storage use native string identities. The compatibility OwnFontFaceKey type remains, but there is no upstream borrowed FlyString pointer hazard to translate.

### [333df3b399ca](https://github.com/LadybirdBrowser/ladybird/commit/333df3b399cabc270c09ee030d2e8743dc00bcc9) — LibWeb: Cache parsed font descriptors on FontFace objects

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/CSS/FontFace.cpp`; `Libraries/LibWeb/CSS/FontFace.h`.
- **Native evidence:** `css/font_face_values.v`.

Native FontFace caches slope, width and unicode ranges, but parsed_font_face still reparses the weight string and retains other descriptor limitations. The complete source cached-weight and setter computation conversion remains deferred.

### [9526dfbef3b7](https://github.com/LadybirdBrowser/ladybird/commit/9526dfbef3b758f929bcb4c7c9356dd8ee521835) — LibWeb: Use fragment extents for orthogonal inline widths

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 9 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Layout/BlockFormattingContext.cpp`; `Libraries/LibWeb/Layout/FormattingContext.cpp`; `Libraries/LibWeb/Layout/FormattingContext.h`.
- **Native evidence:** `layout/line_box.v`; `layout/inline_formatting_context.v`; `layout/intrinsic_sizing.v`; `layout/formatting_context_helpers.v`.

Native line fragments carry writing-mode-aware physical geometry, but source greatest_child_width/float-aware measurement is not represented by the same owner. Full orthogonal inline shrink-to-fit/float integration remains a follow-up, with no width-parity claim from existing fragment geometry.

### [b11f30b32eff](https://github.com/LadybirdBrowser/ladybird/commit/b11f30b32eff7c5e7baf6e84d0a432975631486d) — LibWeb: Implement Navigator.getBattery more to spec & mark experimental

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/Navigator.cpp`; `Libraries/LibWeb/HTML/Navigator.idl`.
- **Native evidence:** `html/navigator.v`; `libjsdom/navigator.v`.

The native cached NavigatorBatteryPromise record already uses NotAllowedError rather than TypeError. It remains an unsupported capability record without a live BatteryManager/permission result or full experimental WebIDL exposure machinery; no API-completeness claim is made.

### [9450fcb2b086](https://github.com/LadybirdBrowser/ladybird/commit/9450fcb2b086c045417d8d42389393093fe2d18a) — LibWeb: Fix grid abspos descendant placement

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 14 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Layout/GridFormattingContext.cpp`.
- **Native evidence:** `layout/grid_formatting_context.v`; `layout/grid_abspos_axis.v`; `layout/absolute_positioning.v`.

Native descendant traversal reads each abspos child own grid placement; grid_abspos_axis_bounds resolves mixed auto edges against padding and explicit lines, and direct versus nested static-position behavior remains distinct. Newer reversed/subgrid paths are preserved.

### [6994463b1c9f](https://github.com/LadybirdBrowser/ladybird/commit/6994463b1c9f1a4e08ae6a2084326788f71cf124) — LibWeb: Rerun row sizing for auto-height grids

- **Disposition:** Existing partial.
- **Review depth:** Full production diff.
- **Changed files:** 5 total; 2 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/Layout/GridFormattingContext.cpp`; `Libraries/LibWeb/Layout/GridFormattingContext.h`.
- **Native evidence:** `layout/grid_cyclic_percentages.v`; `layout/grid_formatting_context.v`.

Native second-phase cyclic percentage resolution preserves intrinsic automatic height and replaces newly definite fixed tracks. It does not reproduce the source full reset/rebuild of row gaps, all mutable track sizing and complete item remeasurement; that larger row owner conversion remains deferred.

### [f84edd81730e](https://github.com/LadybirdBrowser/ladybird/commit/f84edd81730e06bbbe40eee2e629f018b509e192) — LibRegex: Fix legacy backreference fallback digit 8 or 9

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 2 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibRegex/Rust/src/parser.rs`.
- **Native evidence:** `libjs/regex_parser_escape.v`.

The native legacy escape fallback treats decimal 8/9 as literals when they are not valid backreferences and uses octal handling for the remaining legacy digits. The source-specific behavior already exists in the inspected parser.

### [54757e358662](https://github.com/LadybirdBrowser/ladybird/commit/54757e3586623a53c28aee1768dc124b1e02956f) — LibWeb: Don't force replace history handling for iframe src changes

- **Disposition:** Already covered.
- **Review depth:** Full production diff.
- **Changed files:** 5 total; 1 non-test paths.
- **Upstream production paths:** `Libraries/LibWeb/HTML/NavigableContainer.cpp`.
- **Native evidence:** `html/embedded_content_elements.v`; `html/legacy_elements.v`; `html/navigable.v`.

NavigableContainerModel sets replace_history only for initial insertion while the initial document is incomplete. Attribute-driven iframe/frame src changes keep automatic history handling, leaving the navigation algorithm to decide replacement.

### [666ce0f85436](https://github.com/LadybirdBrowser/ladybird/commit/666ce0f854361ab698f54a7e7b4a02bf7787d52c) — LibMedia: Deal with tracks being toggled during seeks properly

- **Disposition:** Deferred.
- **Review depth:** Full production diff.
- **Changed files:** 6 total; 3 non-test paths.
- **Upstream production paths:** `Libraries/LibMedia/PlaybackManager.cpp`; `Libraries/LibMedia/PlaybackStates/PlaybackStateHandler.h`; `Libraries/LibMedia/PlaybackStates/SeekingStateHandler.h`.
- **Native evidence:** `html/html_media_element.v`; `html/media_tracks.v`; `media/playback.v`.

Read all three production patches, excluding three tests. Upstream tracks pending seeks by track identity, starts seeks when tracks are enabled, removes disabled tracks from completion accounting and clears their provider callbacks. Native HTML tracks selection and invokes optional sink hooks, while provider lifecycle is delegated to platform media engines. No native SeekingStateHandler pending-set owner exists; translating only notifications would not resolve the source's callback race.

## Continuation

Next older ten-day window: **March 25–April 3, 2026 UTC**. Keep the stack on this batch until its base is merged, and continue to preserve newer native behavior while reviewing older sources.
