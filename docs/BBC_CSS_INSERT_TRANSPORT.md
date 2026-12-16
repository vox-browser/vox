# BBC CSS rule insertion, 15 December 2026

Commit 243c37fe3 removes the inner JSON request for style sheet and
grouping rule insertions. The existing query carries the receiver key
and the converted unsigned index followed by a space and the complete
CSS string. Both forms use the same pending DOM replay, stylesheet
lookup, origin checks, CSS parser, ownership and exception translation.
The same-binary control sets `VOX_RETAIN_NESTED_SHEET_INSERT=1`.

## Validation

The first build routed the integer result through element conversion
and failed CSSOM tests. The corrected call requests a raw result.
The staged V compiler used `-memory-limit 10G -enable-globals -cc clang
-d vox_ui2 -w -skip-running` with the production module path. Compiler
jobs used a 12 GiB guard and test processes 3 GiB.

The full compact/link_sheet_test.v file compiled with default GC and
with `-prealloc -gc none`. Both modes with both transports exited 1
at the existing line 126 assertion. The error listener expects a null
sheet for an invalid MIME type. html/html_link_element.v explicitly
keeps an empty sheet on a failed connected link. The preceding
cross-origin assertions passed. Neither the load policy nor the
assertion was changed.

A separate preallocated build selected `-run-only
'test_compact_*,test_link_sheet_and_rule_bindings_survive_retiring_query_scratch'`.
Both transports passed with compiler, runtime and guard exits zero.
The candidate dispatched 11 direct insertions. Checks include nested
rules, quotes, non-ASCII selectors, invalid and maximum indexes,
exceptions, retained ownership, live updates and rehydration.

## Isolated operation

A temporary preallocated test split the archived data-styled style
element at `/*!sc*/`, trimmed whitespace and omitted empty and
data-styled metadata entries. It passed 678 strings to JavaScriptCore
before measuring. Calling-thread counters covered a script inserting
each string in order, catching failures and advancing the index on
success. Each fresh process inserted 676 rules and checked the live
length afterward. The test did not compare individual exceptions.
Control, updated, updated and control counts were 538777091, 455119306,
454890757 and 536061833. Median instructions fell 15.3% for this loop.
Compiler, process and guard exits were zero. Test source SHA-256 was
5cc57404b105efb3d975c4758bb8ce3aa7461b4fab452206fb87bcc0395cbbe5
and rule array SHA-256 was
f9d826c42fa62c2712e31ef276d4d9b57839413d69611942ebf3d40c4a687e43.

## Browser workload

A six-second live capture of https://www.bbc.com/ via HTTP proxy
127.0.0.1:52610 logged 750 stylesheet queries. The private resource
cache and eight-worker proxy prefetch fed `tools/page_archive.py capture`
and `tools/bbc_replay_clock.py` with 536 responses, including the
malformed Freight font URL's 404. Original-origin SOCKS/TLS replay
kept author scripts with [fixed Date](BBC_TIMER_WAKEUPS.md) and no
forwarding. This amplifies timer work. Each launch used a fresh process,
private profile and cache with OS filesystem and shader caches retained,
a 1024×768 document at 2× and two seconds to settle.

Exclusive coalition instructions run from launch through document PNG
encoding including startup, target setup, owned services and exited helpers.
Individual exited identities are unavailable. Vox ends before file write.
Brave brackets CDP delivery and Firefox brackets WebDriver delivery.
Replay, audits, teardown, GPU execution and outside services are excluded.

The guarded `tools/bbc_three_browser_instructions.py --pilot-only` pilot
measured Vox 16781153539, Brave 158.1.100.62 14620739457–14622838057
and Firefox 162.0 49160733084–49166657525. Firefox only ran in this
pilot. All three passed with 83 headlines and body text SHA-256
31c2f020f7854d44a2587b9d6a2021f30b57afe0a532a1ab1652c24feec7da80.
Vox decoded three visible images and its peers two. Browser, driver
and guard exits were zero. Each engine supplied its own reference.

## Matched browser runs

The 33-unit `-prod -parallel-cc` build started at 446213dfa and verified
at 243c37fe3 with identical build inputs. A publication lease pinned it
for `tools/bbc_browser_instructions.py --repeat 7 --timeout 90` with the
same app as control and the pilot PNGs. Discovery confirmed an initialized
JavaScriptCore context and current-global dispatch. Both discovery and
validation recorded 732 direct insertions and 18 other stylesheet calls
on Vox and 750 generic calls on control. The four instrumented launches
exited zero with exact pixels. Discovery counted 27710944251 Vox and
24801793373 control. Validation counted 25507163006 and 26144259227.
These diagnostic launches are excluded from the unprofiled rounds.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 17237829160 | 17171328626 | 14415822994 | 14416303931 |
| 2 | 17023568254 | 16880548238 | 14208988291 | 14232860398 |
| 3 | 16889318636 | 16867002121 | 14113395392 | 14116425841 |
| 4 | 16747031779 | 17335403079 | 14186970524 | 14210748490 |
| 5 | 17102130377 | 17081410217 | 14113430515 | 14125161427 |
| 6 | 17150138445 | 16797982649 | 14131928829 | 14142440395 |
| 7 | 17050209882 | 16896272412 | 14192467942 | 14208922168 |
| Median | 17050209882 | 16896272412 | 14186970524 | 14208922168 |

All 21 measured launches exited zero with exact content and per-engine
pixels. The browser references differed at 2416760 pixels. Vox used
fewer instructions than control in six rounds and regressed in round 4.
The median fell 0.90%, with a worst updated over best control ratio of
1.03513. Variation and host contention limit attribution. Vox still
used 19.10% more instructions than Brave's median lower bound. Highest
Vox over lowest Brave was 1.22829. Both 0.90 gates failed and the
comparison driver and guard exited 1. These are launch through capture
counts. No live rendering time improvement is established.

The 18-CPU host had one-minute load averages of 18.71–24.50 from
02:56:23 to 02:58:51 MSK. Each 12 GiB guard shared the driver PID
registry. Pilot and comparison adopted 21 and 79 PIDs with no adoption
errors and sampled peak RSS of 2472214528 and 931823616 bytes.
The initial and updated six-second live proxy checks used the pilot
and matched Vox builds respectively. Both reached complete readiness
with 83 headlines and browser and guard exits zero. The updated build
used the direct path 732 times on the live page.

## Screenshot checks

Guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh` matched
all 11 selected SVG reftests exactly, with script and guard exits zero.
They covered same-size image replacement, two paint-server ID collisions,
gradient stop addition, moveBefore, animation and offset, gradient transform
and href changes, hidden inherited style and removal from defs.

The default suite passed seven exact cases and canvas-text within tolerance
(2033 differing pixels). The failures were inline-node (6106), ordered-list
(2345) and text-decorations (9976). All four nonexact PNGs were byte-identical
to a separate control run. Both scripts and guards exited 1. No references
or tolerances changed.

## Pinned SHA-256 values

| Input | SHA-256 |
|---|---|
| Original HTML | e196211c806ccbc41812a5777b07753c0c7ef881beff1e9a44ac0059af939e66 |
| Pilot Vox | affebbd2b0de79df1f5fa2cb861ebb94e14ad1db4c63fe1ad06ce11be2fe631a |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | ec55ba91c35781a7c19b0d9829469e7003a3b8e13c54bb959a638eed09dfb4e7 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | 24cda2059fa27360025f61eb16d99eb1fd858f8b391af8c7ce57afe6637a3177 |
| tri/inputs.json | 6e9bd6649a9fffcc069d9772609e4c99319045ca8f4f06081236b54f9624d6c2 |
| paired/inputs.json | a6bc07a7f6ca552ea594ee789d8eca9fddbf0d39f20e5d2fe5d841b6b8fb34dc |
| paired/runtime-libraries.json | 4964dfaf0031ceeeba15e6803f0e8e538e1f616494ee28bf9a81f1edcd026036 |
| tri/vox-0/document.png | 5afd0c6676c3a954d8d1d886a7eb0fd7fb74d2adc0eba635ccdfcd570467b646 |
| tri/brave-0/document.png | 89b66f9a90aa03c7832ce3b4a069e220e6a47fa6d084a2ee93c238dc07986cad |
| tri/firefox-0/document.png | 03b0658573fd5ae53e00916c5bfc0bf73de0b95b43388a36088745c02dcfcbc0 |
| after/document.png | 37751c4ba87def478958248b3247590b27a2390d9ab5b183f3aabb5f70d753a8 |
