# BBC sibling invalidation, 14 December 2026

Vox used 2.19% fewer median instructions in four matched control pairs.
Brave still used fewer instructions in all seven browser pairs. Vox's
median was 25,142,132,658 against 14,354,505,340–14,376,338,467 for
Brave. The highest Vox count divided by the lowest Brave lower bound
was 1.844. Drawing level requires about 42.9% fewer instructions.
A Brave pixel mismatch makes the comparison diagnostic only.

## What changed

A body child insertion marked the entire existing application wrapper
for style recomputation. The direct and propagated dirty flags were
distinguished with VOX_STYLE_DIRTY_BACKTRACE=div and main in separate
diagnostic launches. For selectors like `.group > div:last-of-type a`,
Vox recorded the positional dependency while walking ancestors, even
where the required parent could never match in the current tree.
317c4d8ae checks a simple parent class or tag before recording it.
Parent class changes still activate the rule, and a later sibling
insertion can then change the descendant's computed color.

A separate VOX_STYLE_PASS_DIAGNOSTICS=1 replay showed the 2,382-element
recalculation disappear. Two large passes remained, for 2,322 and 2,044
elements. The traces tied them to CSSOM insertion and deletion respectively.
A live HTTP proxy capture at 1024 × 768 also avoided that third large pass,
with a complete document, loaded fonts, 86 headlines and 117 images.
This was a functional check only.

## Same-binary controls

On the production binary verified at 317c4d8ae, only controls set
VOX_RETAIN_UNQUALIFIED_STRUCTURAL_DEPENDENCIES=1. The median dropped
2.19% from 25140417806.5 to 24589584600.5 instructions. The third pair
regressed by 391301412 instructions. The ranges overlap.

| Pair | Order | Control | Candidate |
| --- | --- | ---: | ---: |
| 1 | Control first | 25716188188 | 24639026667 |
| 2 | Candidate first | 24732415775 | 24219327010 |
| 3 | Control first | 24649566165 | 25040867577 |
| 4 | Candidate first | 25548419838 | 24540142534 |

## Fresh launch through encoded document PNG

The next shared production receipt included concurrent Hacker News
changes. This comparison is separate from the same-executable controls.
Vox ran first in odd pairs. No attempts were removed.

| Pair | Vox | Brave lower | Brave upper |
| --- | ---: | ---: | ---: |
| 1 | 25142132658 | 14354505340 | 14376338467 |
| 2 | 25228242719 | 14390921820 | 14420872615 |
| 3 | 24178249355 | 14116064379 | 14149649934 |
| 4 | 25322979270 | 14279823700 | 14280119284 |
| 5 | 26033666816 | 14385842453 | 14391210017 |
| 6 | 24351344665 | 14253315974 | 14281817811 |
| 7 | 24478823676 | 14376951542 | 14377112390 |

The [previous workflow](BBC_GENERATED_CONTENT_INSTRUCTIONS.md) used a
new 349-response archive fetched through the proxy. It preserved HTTPS
origins through local SOCKS replay with the page clock fixed to the
response date. An optional resource returned HTTP 404 during preparation.
Both engines used empty private profiles and caches, retained OS caches,
enabled author scripts, 1024 × 768 CSS pixels at 2× and two seconds of
settlement. Native exclusive coalition totals include startup, window
setup, exited helpers and allowed services. Vox ends before PNG file
write. Brave includes bracketed CDP delivery. External services, GPU work,
the proxy, post-capture audits and teardown are excluded.

All 22 measured captures passed the document and content checks.
All Vox PNGs matched the pre-change Vox pilot. Brave differed from
its own pilot on 332035 pixels in pair 2 and matched in the other six.
Both engines reported 86 headlines. Vox showed three decoded images
against two in Brave. JavaScriptCore initialized and ran page scripts.
The BBC bootstrap CORS error and two unavailable local Arial fallbacks
remain. Cross-engine rendering parity is unverified.

Both production receipts used 33 parallel C units and V -prod. The
control receipt recorded a dirty checkout. The driver used
bbc_browser_instructions.prepare_capture with --capture-reference
--timeout 65 and bbc_three_browser_instructions.measure. Each cohort
used run_memory_bounded with a shared --adopt-pids-from and
--memory-guard-registry path. On 18 CPUs, the control series started
at 11:04 MSK with one-minute loads 9.72–10.31, 16 adopted processes
and 811991040 bytes peak observed RSS. The comparison
ran at 11:06 MSK on the dirty cf6a080d0 receipt with loads 10.81–15.78,
57 adopted processes and 922058752 bytes peak RSS. Browser, driver and
guard exits were zero with no adoption errors.

Focused tests with V 0.5.3 f61b770 and -memory-limit 10G -enable-globals
passed for structural_parent_test.v (default and -gc none),
selector_borrowed_general_test.v and structural_mutation_invalidation_test.v.
The first focused run exposed an unhandled fast matcher before correction.
Two diagnostic build attempts failed on a concurrent unresolved min call.
The managed rebuild succeeded after that file changed to math.min.

SHA-256 fingerprints were verified before and after launches. Inventory
hashes cover sorted JSON fingerprints of browser bundles, libraries,
tools and services outside the job directory.

| Input | SHA-256 |
| --- | --- |
| Control and candidate Vox | e055c0e18141a5cd36e4d3342ee7129998837b4741e496d5369b2a48a138d19c |
| Control inventory | cccbe6f97ff92b9a0e3cd92329772d059a0f70b24f8a27dc5fae99bbc718c0dd |
| Comparison Vox | f3091bed3df7c2bbbfbd05e6db05e7248cbb76e0343eeed2ff9365c2dac6645d |
| Comparison inventory | ce2829086efd5d28840544e5841e40dd34377852acec8cc76296a7089503e6e0 |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Manifest | b2d293fc636f94544ed8a363e05b7d16a2fa44482a5e6a75abdd567937d6f1f9 |
| Homepage | 5af74c5164ae60dde20b4b8d9988edaed2b7e6d4483c8589012066445c3c259f |
| Vox pilot | 9f40cba949378b4e76b4ce844d5384fcae3d7a0663e49c0c9bbee393cea9ccbf |
| Brave pilot | 9d8df0438d8d2b4496eaf3cc8cb384fa1b39869d32f6380d2561560314059a14 |
