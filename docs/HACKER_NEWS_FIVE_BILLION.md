# Hacker News item 50812260, 14 December 2026

The **5,000,000,000 instruction target remains unverified** for the
1,392-comment page. The parser change alone saved 421,281,391 retired
CPU instructions (7.45%) from launch through the first ready viewport PNG.
That left 231,908,419 instructions above the target in one pilot.

| Pilot on the same executable | Retired CPU instructions |
| --- | ---: |
| Control | 5,653,189,810 |
| Parser change | 5,231,908,419 |

The [previous seven-round series](HACKER_NEWS_SIX_BILLION.md) remains
the latest verified comparison, with a median of 5,642,428,268.

The later upvote and decoder changes passed their focused tests.
The shared worker superseded multiple builds after other source inputs
changed during compilation. No launch using the old executable can
establish the combined result. The follow-up requires a stable production
bundle containing all three commits, with all seven default upper bounds
at or below five billion. Use `VOX_RETAIN_PARSER_WORK=1` on the same
binary as the control for all three changes. Run control, default Vox
and Brave in odd rounds and reverse the order in even rounds. Full layout
remains deferred and costs substantially more than the first viewport.

## Pilot verification

On an 18-CPU macOS 27.2 host, the reference pair ran at 10:20:24–10:20:29 UTC
with one-minute loads of 15.33–16.10. The parser pilot ran at
10:24:57–10:25:03 UTC at 20.93–22.05 with peak sampled RSS 440,614,912
bytes. It ran default then control. Both Vox runs matched the reference
pixels and all 1,392 ordered row IDs and text. The row audit split at
1,000 rows. JavaScriptCore initialized with no script diagnostics.
The guards adopted the browser roots. Browser, driver and guard exits
were zero. Both production builds used V `-prod -parallel-cc`, 33 C units.
Vox was 0.1.9 and Brave 158.1.100.62 reported Chrome/158.0.8127.108.
The pilot Vox app digest was
`7ea854cd7ba88dd048e4d4ff580843bc930be1253919739a80e236b55904791c`.
Reference Vox and Brave app digests were
`bb4a8de99c0e8018c9c73858516d6e6f8420a8c329e64417812620685f7931b3`
and `621546af2c7de87fda6c22b6a2228e1f455d121b0215dec68ee69dd25c5d92e3`.
Brave executable SHA-256 was
`a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3`.

Both receipts verified the same build inputs before and after compilation
within each build. The reference input digest was
`77075b9ca3f80ace4b207e2131642fb4211be3f1bc715b69c222dc243a655760`.
The pilot used the working tree at `25fe43da1`, before the parser commit,
with verified digest
`afa21cc96535ddc4e2de4ac54170e3f07fdc26e423d3d431740af7090212dcaf`.
Stage diagnostics confirmed that Vox laid out an initial 13 rows before
painting the viewport. Row text and identity checks cover deferred rows
but do not measure their eventual geometry. These frozen-page observations
do not establish live-site latency.

The worker marked the following receipts as superseded after the pilot.
Each build exited zero but failed the stable-input requirement.

* `20261214-132604-7b01c14c`, `20261214-132754-8c447b81`
* `20261214-132943-a447e70c`, `20261214-133159-d7d3e0ef`
* `20261214-133429-9375d0f2`, `20261214-133723-d54b90a1`

At 11:26 UTC the worker was preparing V for `20261214-141629-a841f255`.
Another build input, `css/font_face_values.v`, changed during that step.
The one-minute host load exceeded 260. The wait for a new bundle ended
before launching a browser, so there is no combined pilot or seven-round
series for these changes.

## Changes and checks

An isolated `v -profile` run on the archived HTML parsed 1,392 rows. It
recorded 980,961 calls to `HTMLTokenizer.next_code_point`, 47,797 to
`StackOfOpenElements.contains`, 992,407 to `same_element` and 2,285,860
to `utf8_decode_rune`. Counts include the standalone harness. The harness
called `html.parse_document_with_url`, queried `tr.comtr` and finalized
the document. Profiling, stage tracing and JS sampling were confined to
diagnostic runs. With the changes the same probe still found 1,392
rows. Of 89,208 calls to the tag scanner, 7,260 fell back to the full
tokenizer. Character reads fell to 79,233, `contains` calls to 27,956
and `same_element` calls to 114,676. The new input path called
`utf8.decode_rune_at` 2,025 times. The probe retained 45 calls to
the builtin rune decoder outside that path.

* `73a2ec197` recognizes literal single-line tags in closed input. It
  validates the entire tag before committing, keeps source positions
  and duplicate-attribute handling, and falls back to the tokenizer for
  other syntax, including references. It also avoids preparing empty text
  runs before tags and searches the open element stack from the current
  node for active formatting elements.
* `6fc0123d0` extends HN's lazy numbered names to upvote links. The page
  has 1,390 of them. Initial script state can omit their element records
  while named access still resolves the same DOM elements.
* `80ecc1ae5` fills the tokenizer's rune buffer directly for ASCII in large
  inputs. Other characters go through the UTF-8 decoder after the same
  surrogate normalization.

V 0.5.3 `4f0af06` compiled the probe with
`v -memory-limit 10G -enable-globals -cc clang -gc none -w -profile "$job/profile.txt" -profile-no-inline -o "$job/parser" tools/hn_parse_probe.v`.
The temporary probe and other job files were removed after verification.
The same compiler flags without profiling built
`html/parser_simple_tag_test.v`, `html/html_parser_test.v` and
`html/tokenizer_input_runes_test.v` as separate executables. The discussion
suite used `VOX_CHROME_TEST_FILE=site_optimizations/discussion_layout_test.v sh tools/test_address_bar.sh -b c -memory-limit 10G -cc clang -gc none -w -o "$job/disctest"`.
The 2 new tag tests, 58 parser tests, decoding test and 9 discussion
tests passed, as did 137 focused and 322 broader Python benchmark checks.
The 12 GiB build guard and 3 GiB test guards exited zero.

## Earlier observations

The original production reference, receipt `20261214-131523-32af72c3`,
used 5,631,057,862 instructions in Vox and 11,949,349,006–11,955,756,654
in Brave. Its separate deep jump used 41,333,451,253 instructions.
Vox executable SHA-256 was
`509fd7faeb4d47c4e7cef31bee65106f635586dfc6bcacb566466496a8bc3396`.
The first parser pilot used 5,231,908,419 versus 5,653,189,810 for
control. From parser setup through HTML parsing the process deltas were
2,072,024,314 versus 2,498,081,556. A separate diagnostic used
9,382,914,603 with six sampled hn.js frames. Both used receipt
`20261214-132248-78873b16`, executable
`fd88e0017c5aac5023388c372a8adc29ae19af65da9ee0c215dff10d87da5996`.

A separate temporary token comparison checked `next_tree_token(.no)`
against `next_token()` over the archived page and combinations of tag,
attribute and closing syntax. All 761,704 page tokens and 1,877 generated
tokens agreed, including attribute positions, source offsets, position
history and the last start tag. This standalone check compares tokens.
The browser checks cover tree construction and script execution.

## Comparison protocol

The [previous measurement](HACKER_NEWS_SIX_BILLION.md) used an earlier
snapshot. This series began with a fresh
`python3 tools/page_archive.py capture 'https://news.ycombinator.com/item?id=50812260' --output "$job/page"`.
HTML SHA-256 was
`69f5989949f15da8609b793c936330088dcc20d1d04c3072fcc484a17b9ca6bb`.
The [five subresources](HACKER_NEWS_PROGRESSIVE_LAYOUT.md#measurement)
kept their digests. The archived six responses were replayed under the
original HTTPS origin through the local proxy and private CA. All six
hashes were checked on each launch. OS file and shader caches were
retained. Processes, private profiles and HTTP caches were fresh, ambient
proxies removed, author scripts enabled, viewport 1024 × 768 CSS pixels
at 2×, no extra settling. Vox used `MallocSpaceEfficient=1`,
`VOX_CAPTURE_READY_SELECTOR=tr.comtr` and `--js-engine=javascriptcore`.

The temporary driver used `tools/hacker_news_launch_pilot.py`'s
`prepare_capture` and `tools/hacker_news_browser_instructions.py`'s
`run_browser` with launch scope and capture ownership checks. Each
exclusive macOS coalition accumulated retired CPU instructions from
creation, including startup, native host setup, exited helpers and owned
services. Individual exited identities are unavailable. The endpoints
include document PNG encoding. Vox used its offscreen host through
`capture_document_encoded`. Brave used the test display away from the
pointer, with blank target setup, resizing, readiness polling and bounds
around base64 delivery through CDP. GPU execution, outside services,
the replay server, PNG file output, row audits and teardown are outside
the counts. The comparisons use the Brave lower bounds.

The reference launches for this snapshot preceded the code changes.
These hashes were pinned for every subsequent top-of-page comparison.
The two references differ at 1,660 of 3,145,728 pixels, maximum channel
error 153, with differences confined to a 75 × 260 pixel rectangle at
(1523, 191). Each browser had to match its own reference exactly.

| PNG | SHA-256 |
| --- | --- |
| Vox | `d810ea21d33722213ee9cc9d79193e126741eea63b7d3beffdb7f363a0e37070` |
| Brave | `97df11916aa052ed3c8b284810be830433309953bda0125dd22524ae7fddb43c` |
| Vox at 100,000 CSS pixels | `872a8b4798177874b0532cf76ae892c98316e7af7cb0be0d1d749c4eda92f14b` |

The driver held a shared bundle lease and checked 71 pinned inputs
before and after each Vox pilot launch. The reference pair used 1,124
inputs and the deep reference used 69. Across runs these included both
apps, native libraries, tools, archive, CA and references. App digests
hash Python JSON serialization of sorted absolute file path and SHA-256
pairs. The driver and memory guard shared a private PID registry through
`memory_guard_registry` and `--adopt-pids-from`. The command pattern was
`sh tools/run_v_tool.sh run_memory_bounded --lock "$job/$n.lock" --report "$job/$n.json" --adopt-pids-from "$job/$n-pids.json" -- python3 -u "$job/m.py" "$n" 1 vox,control`.
