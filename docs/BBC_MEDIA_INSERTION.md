# BBC inline media rule insertion, 14 December 2026

## CSS component

Commit 8ea1b10cb reuses media matches during consecutive CSSOM insertions
on inline stylesheets. Existing matches must cover the previous structural
generation. New conditional groups require the same document and environment.
The next full traversal rebuilds the candidate list.

The median cost of inserting BBC's rules fell **25.37%** from 401394014.5
to 299549219.5 thread instructions. This isolates insertion in a non-production
CSS test. It does not measure page speed or establish a browser win.

| Pair | Full media traversal | Incremental |
| --- | ---: | ---: |
| 1 | 403789875 | 298197342 |
| 2 | 401720843 | 299544083 |
| 3 | 402783819 | 299641262 |
| 4 | 402571923 | 298423471 |
| 5 | 400130030 | 299554356 |
| 6 | 401067186 | 299590996 |
| 7 | 400643140 | 299225666 |
| 8 | 400668339 | 299638634 |

A temporary probe built with V 0.5.3 4f0af06, -memory-limit 10G,
-enable-globals -d vox_ui2 -gc none used a fresh about:blank document
at 1024×768. It attached an empty stylesheet to a style element and added
the document as owner. It split the first data-styled block on `/*!sc*/`
before counting, then trimmed entries, skipped empty and data-styled
markers and called insert_rule at the end of the list. The probe checked
evaluation of the media rules after counting. It accepted 696 rules,
including 345 media groups. The first control had 43 active groups.
VOX_DISABLE_INCREMENTAL_MEDIA_INSERT=1 selected full traversal with the
same fresh-list parser on both arms. Control ran first in odd pairs.
All processes and the guard exited zero at 15:34 MSK on 18 CPUs with
one-minute load 288.61. Hashes checked around every process were

- HTML via HTTP proxy 127.0.0.1:52610 `aaa47f1ecd5d75a3df9c491cb4fc9d57dba492928301577c0efaad84346503a9`
- Probe before adding the diagnostic log `0ffb92e9ff4dc3df8eb18166b5338578910d37a474a4d6437f3a246d63eb343a`

The 3 GiB guard and V compiler exited zero for
css/media_evaluation_memo_test.v with default GC and -gc none, and
css/media_evaluation_candidates_test.v with default GC. Both runs of
css/style_sheet_invalidation_test.v exited 1 on the same assertion at
line 181 for section:has(*), including with incremental insertion disabled.
That test creates no media queries and makes no CSSOM insertions.

## Published flex build, before 8ea1b10cb

This comparison measures cumulative exclusive macOS coalition CPU
instructions, including startup, native target setup, owned services
and exited helpers through PNG encoding in Vox and the delivery brackets
in Brave (CDP) and Firefox (WebDriver). It excludes the following audits,
teardown, replay server, GPU execution and outside services. It measures
the entire capture workflow. Vox selected JavaScriptCore. A separate
live diagnostic on the same executable recorded bootstrap evaluation,
script execution and replacement of the 696 rules.

The first fetched HTML changed on refetch. An attempt to freeze the
original without its HTTP Date header also failed. Both preparation
guards exited 1. A fresh proxied response with its headers had identical
styled CSS and all 566 linked resources in common. page_archive.py and
bbc_replay_clock.py sealed 580 responses including the malformed Freight
font URL's 404 and fixed Date to the document response time (guard exit 0).
All engines received the same scripts via local replay, with fresh private
profiles, OS caches retained, 1024×768 at 2× and two seconds of settlement.
References are per engine and do not establish cross-engine pixel equality.

At 15:37 MSK the initial pilot rejected NO_PROXY and no_proxy before Vox
launched. Brave used 14402322018–14415611859 and Firefox used
46939412300–46948552228, both exit 0. Driver and guard exited 1.
The corrected tools/bbc_three_browser_instructions.py invocation removed
all eight upper and lower case proxy variables and passed --archive,
--output and --memory-guard-registry matching the guard's --adopt-pids-from.
Round 0 pins references. Odd measured rounds run Vox, Brave, Firefox
and even rounds reverse the order.

| Input | SHA-256 |
| --- | --- |
| Fixed manifest | caa9cc45c156f90a50a393e0a993330da2339dcc7f2eb97efd418d2442b96aa3 |
| Vox 0.1.9 dirty 0ffaf57e4, verified fd1565abf, -prod 33 parallel units | 9489a9a5efec2304f161192e39c46f594d8d5b66b5867a0e2fc27474b4e2f8f5 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Firefox 162.0 | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Pinned dylib entries as sorted Python JSON | dc39ff34467d03ddc297917e42696e7ccff3d71a8ed82389a3859fc9ddb39b7f |
| Vox pilot | f8afb84e787567f5f948b9da47dce3418dd7026f88bd54d808778d08488cbc3a |
| Brave pilot | 95785859ad105ef5b03fa44812f63c92b0b578a48d5bcae27d005a519e91642c |
| Firefox pilot | 30bca8e097ecab6856aba1c15b0dc7224f446d9ac98220a31a1d481bc93bbc3c |

| Round | Vox | Brave lower | Brave upper | Firefox lower | Firefox upper |
| --- | ---: | ---: | ---: | ---: | ---: |
| 0 | 21802597054 | 14297445539 | 14305194335 | 46080472832 | 46080536707 |
| 1 | 21797955976 | 14308952771 | 14325689001 | 45395469116 | 45395528049 |
| 2 | 21265366335 | 14351839009 | 14362365610 | 45152245101 | 45175690874 |
| 3 | 21675134013 | 14374657643 | 14392919786 | 46649948948 | 46652091719 |
| 4 | 21807575599 | 14315969368 | 14322254959 | 45209115135 | 45214761349 |
| 5 | 21595395549 | 14115108654 | 14123879382 | 47296142668 | 47307592721 |

Firefox round 6 failed the ownership audit before the screenshot.
A plugin-container belonged to coalition 755 while the measured Firefox
coalition was 116701. No retry. From 15:37 to 15:42 all 19 browser
exits were zero. Driver and guard exited 1 with 133 adopted processes,
no adoption error and peak sampled RSS 2501918720 bytes. The 18 successful
captures passed the 87-headline audit with equal body text and each
measured PNG matched its own pilot. Median Vox was 21675134013, Brave
14315969368–14325689001 and Firefox 45395469116–45395528049. Maximum
Vox divided by minimum Brave was 1.545. These five rounds cannot
establish acceptance.

## Production test of 8ea1b10cb

**Keep incremental insertion opt-in.** The median increased 0.67%
from 21717358956 to 21863613886. Five of seven pairs regressed.
The worst candidate divided by best control was 1.039. The small
difference and variable controls leave the cause uncertain. The
experiment has no demonstrated end-to-end gain. The full traversal
control used the same fresh-list parser, which remains enabled.

Brave's median was 14391590488–14419471992. The candidate would need
34.18% fewer instructions to reach the lower median. Maximum candidate
divided by minimum Brave was 1.563 and the conservative 10% gate failed.
All 21 measured launches exited zero and passed the content and exact
per-engine PNG checks against the earlier pilots. Vox and Brave differed
on 2423953 of 3145728 pixels. Neither cross-browser rendering parity nor
a live wall-clock speedup is established.

| Pair | Full traversal | Incremental | Brave lower | Brave upper |
| --- | ---: | ---: | ---: | ---: |
| 1 | 21838663940 | 22223697170 | 14730569512 | 14738968423 |
| 2 | 21906222443 | 21863613886 | 14237091800 | 14265762978 |
| 3 | 21416102138 | 21848490805 | 14742721174 | 14744084958 |
| 4 | 21717358956 | 21791763908 | 14300790917 | 14305152755 |
| 5 | 21864743390 | 22247194796 | 14862203804 | 14883053433 |
| 6 | 21543466375 | 21918675720 | 14391590488 | 14419471992 |
| 7 | 21510352362 | 21468501451 | 14386049614 | 14387086908 |

The dirty df546b195 production build verified against e127bff98 used
-prod and 33 parallel C units, SHA-256
`d95e473ffc4004b8e1a48c3dcc2bdadf6addfc9977e89effd3e15484c28d0d5a`.
Runtime library manifest SHA-256 was
`9e3f1dd5f86d083072c6b24bcd2f41a99ac357aa7e104bc1746681b5a3f3008a`.
Two separate traced launches per Vox arm for discovery and validation
exited zero. VOX_STYLE_WORK_DIAGNOSTICS=1 reported 358 incremental groups
on each candidate and none on controls. A separate six-second live BBC
proxy capture with JavaScriptCore on the same hash exited zero with
350 incremental groups, 696 coalesced rules and an encoded document.

The same replay, browser references, guard registry and launch scope
applied. tools/bbc_browser_instructions.py ran with --repeat 7 --timeout 60,
--expected-vox and --expected-brave set to the earlier pilot PNGs and
--control-vox-app Build/v/Vox.app. A wrapper set the above diagnostics
only for runtime discovery and validation and injected
VOX_DISABLE_INCREMENTAL_MEDIA_INSERT=1 only for control. Order was
control, candidate, Brave in odd rounds and reversed in even rounds.
The 18-CPU host had one-minute load 39.85–101.05 during measured
launches from 15:43 to 15:46 MSK. Driver and guard exited 1 for the
failed performance gate, with 79 processes adopted, no adoption errors
and peak sampled RSS 854409216 bytes.

Both guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh
runs exited 1 with the same three upstream differences as the
[earlier checks](BBC_CSS_REPLAY_INSTRUCTIONS.md). Inline-node differed
by 6106 pixels, ordered-list by 2345 and text-decorations by 9976.
All 11 actual PNGs were byte-identical between arms.

After measurement the switch was changed to VOX_INCREMENTAL_MEDIA_INSERT=1
to request the experiment. Full traversal is the source default.
css/media_evaluation_memo_test.v and the 3 GiB guard exited zero with
the new default under default GC and the opt-in under -gc none.
The measured binary predates this switch change.
