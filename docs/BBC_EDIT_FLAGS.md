# BBC compact DOM edit tracking, 15 December 2026

The live six-second https://www.bbc.com/ trace through HTTP proxy
127.0.0.1:52610 recorded 2006 childNodes queries and 2766 initial
element states. [Direct child serialization](BBC_CHILD_REPLY_EXPERIMENTS.md)
and [text prefetch](BBC_SINGLE_TEXT_NAVIGATION.md) were previously
rejected. This experiment measures the JavaScript registration step
after a native reply. The live executable SHA-256 was
52726c1da85351212e487db4c6417500586b4e79105c7b3a29cd6f27ff63ecb8.
The capture reached complete readiness and 83 headlines. Browser and
guard exited zero.

Commit 1d11bc23b shares getter and setter functions for the five internal
edit flags in one realm. Previously each tracked state allocated ten
closures. A WeakMap now records null for untouched states. An existing
flag value, including false, or the first write allocates a private
record. The pending set still receives the state on a truthy write.
The internal accessors now use their receiver, so a borrowed accessor
operates on the receiving tracked state. The existing journal drain
and native replay protocol are unchanged. The same-binary control sets
`VOX_RETAIN_EDIT_CLOSURES=1`.

## Focused checks

The staged compiler used `-memory-limit 10G -cc clang -w -enable-globals
-d vox_sparse_ttf -d vox_ui2 -skip-running` and the production module
path on compact/pending_iteration_test.v with default GC and
`-prealloc -gc none`. Each binary ran with the control set to 0 and 1.
Tests cover initial values, independent edits, repeat registration,
descriptor flags, cancellation, replay, created and removed elements,
canvas state and avoiding enumeration of clean states. Compiler and
test exits were zero under 12 GiB compilation and 3 GiB runtime guards.

A temporary preallocated JavaScriptCore test initialized the pending
bootstrap and timed the calling thread in instructions across one
evaluation. It registered 3500 div states through the elements proxy,
marked every hundredth state textContentDirty and asserted 35 pending
records. Fresh process counts in order were control 89902812, updated
70810396 and 70482606, control 89884673. Median instructions fell
21.41% in this isolated loop. All compilers, tests and guards exited
zero. Test source SHA-256 was
08c8c8761276def8c124d1e41b755f2c381826febc74463630259f1bcda18a05.

## Browser protocol

The private native cache and eight-worker proxy prefetch supplied
tools/page_archive.py. An initial consistency check exited 1 because
the preliminary HTML used to discover links differed from the final
captured HTML. No browser comparison used the preliminary page.
The final capture sealed 536 responses including the malformed
Freight URL's 404. tools/bbc_replay_clock.py verified the sealed
archive and prepared one fixture for all browser comparisons (exit 0).
Original author scripts ran on original-origin SOCKS/TLS replay with
no forwarding. [Fixed Date amplifies timer traffic](BBC_TIMER_WAKEUPS.md).

Fresh processes, private profiles and caches, 1024×768 document at
2× and two seconds of settlement were used throughout. OS filesystem
and shader caches were retained. Exclusive coalition counts include
startup, window or target setup, owned services and exited helpers
through document PNG encoding. Individual exited identities are
unavailable. Vox ends before file write, Brave brackets CDP delivery
and Firefox brackets WebDriver delivery. Audits, teardown, replay,
GPU execution and external services are excluded.

Guarded tools/bbc_three_browser_instructions.py --pilot-only counted
Vox 16531971968, Brave 158.1.100.62 14065564606–14083801231 and Firefox
162.0 48982205846. Trials, driver and guard exited zero. Firefox
reported no separate kernel status. Each pilot supplied its own pixel
reference. The audits passed with 83 headlines and body text SHA-256
b6db480c5b18a9ca8c3cd738a96f7f9c1cdf588739e87338871ff7411c8e74d5.
Vox decoded three visible images versus two in each peer and reported
Arial unavailable for BBCReithSans-fallback. Live and replay Vox audits
reported a CORS error for dotcom-bootstrap.js.

## Matched production comparison

The shared 33-unit `-prod -parallel-cc` build started at 89fc1dc6b
in the dirty checkout and verified unchanged build inputs at 1d11bc23b.
Under a shared publication lease the memory guard ran
`tools/bbc_browser_instructions.py --repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`
with the fixed archive, private PID registry and pilot Vox and Brave
PNGs as expected references. A run_trial wrapper set the old edit
tracking switch only for control launches. The driver pinned inputs
and checked identities throughout. Fresh control, Vox and Brave trials
alternated with reverse order.

The wrapper enabled edit flag, console, timer and object callback
diagnostics only during runtime library discovery and validation.
All four diagnostic launches passed with exact pixels and exit 0.
They logged JavaScriptCore object callbacks and timer dispatch, with
initialized JavaScriptCore contexts. Discovery counted 16844176931
control, 16876977460 updated. Validation counted 16649607676 control,
16945383358 updated. At the 3000-state checkpoint the updated runs
had allocated 18 and 19 flag records respectively. This checkpoint
counts first allocations up to that point. Diagnostic counts include
logging and are separate from the uninstrumented attempts below.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16485908207 | 16407672120 | 14536626755 | 14563011465 |
| 2 | 16470304499 | 16400680036 | 14059879846 | 14083250179 |
| 3 | 16660989585 | 16612660530 | 14119628057 | 14144748433 |
| 4 | 16639480363 | 16442904753 | 14026457532 | 14056499448 |
| 5 | 16432342216 | 16626746045 | 14148405142 | 14174258311 |
| 6 | 16690913727 | 16627924779 | 14163845528 | 14182477139 |
| 7 | 16691453296 | 16762553123 | 14092776226 | 14118284582 |
| Median | 16639480363 | 16612660530 | 14119628057 | 14144748433 |

The median fell 0.16% (26819833 instructions). Rounds 1–4 and 6
improved, while 5 and 7 regressed. Paired changes ranged from -1.18%
to +1.18%. The 18-CPU host's one-minute load ranged from 35.54 to
67.50 between 04:29:35 and 04:31:55 MSK. The isolated result and
reduction in per-state allocations justify retaining the change, but
the full-page difference is within run variation. No live render-time
improvement was established.

All 21 browser processes and trials exited zero, with matching content
and exact per-engine pixels. The Vox and Brave reference PNGs differed
by 2413676 of 3145728 pixels. The median Vox count exceeded Brave's
median lower endpoint by 17.66%. The conservative ratio was
16762553123 / 14026457532 = 1.19507, failing the 0.90 target. The
paired driver and guard exited 1. The pilot and paired guards adopted
20 and 81 processes without adoption errors, with peak RSS of
2491105280 and 873447424 bytes respectively.

A fresh six-second live proxy capture using the measured executable
recorded 83 headlines, complete readiness, JavaScriptCore callback and
timer execution, 2006 child-list queries, 2766 initial element states
and 18 flag records at the 3000-state checkpoint. The browser and
guard exited zero. Live captures establish use of the path only.

## Screenshot checks

Guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh`
passed seven default cases exactly and canvas-text within tolerance
(2033 different pixels). Three upstream comparisons failed, inline-node
(6106), ordered-list (2345) and text-decorations (9976). The control
produced byte-identical actual PNGs for all four nonexact cases.
Both scripts and guards exited 1.

The same driver matched svg-image-source-switch-same-size exactly
before rejecting a relative SVG input path (script and guard exit 1).
With full paths for nested inputs the other ten cases matched exactly
(script and guard exit 0). They covered SVG and HTML paint server ID
collisions, gradient stop moveBefore, addition, color animation and
offset changes, gradient transform and href updates, hidden inherited
style changes and gradient removal from defs. The production executable
hash stayed unchanged.

## Pinned SHA-256 values

| Input | SHA-256 |
|---|---|
| Original HTML | dcdcbefd27afd6fc9a73edc934caaf63ce14c4b94918bf1044a4306101958b60 |
| Pilot Vox | 52726c1da85351212e487db4c6417500586b4e79105c7b3a29cd6f27ff63ecb8 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | 6f7f5c784901c57233f1e3f18012e4921ab670954cf2d3e1a0d5886b964c1312 |
| Build inputs | f6695b34a3deff8d77157d6f5d8278631add6c50836cfcf9ebbe147b46f997b9 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | 4a19a1be70f5aa591a341125229c0bfe7ff8d4df2a3238c816c2490d571a5a6d |
| refs/inputs.json | c1f326db90f83e8d1bafb5eb5a5f60381383751eec35c4da0ce98b359e60ec17 |
| paired/inputs.json | 11d1c8f7f866fd1b3d286b719688be94fa9178f4ea3406d018941545e6a6f11a |
| paired/runtime-libraries.json | 016a7de362e67ae60e0dfb1930f68089d35f99c8a8aff9d399bdec0b8fccbe50 |
| refs/vox-0/document.png | 80bb56c6290af906fa6284eed80c61c8971260976f731a2bae0bd97e99a14c85 |
| refs/brave-0/document.png | b7f74803b2be7fa9cbe1e5527e20846508ca456dfb0e4c14ea4519654c3997fb |
| refs/firefox-0/document.png | 9d05d6297dfafa1ad8b09e76073d76c29ab2f382c83dc1a5aeb5f632f93f1f14 |
| after/document.png | 288762abde164d8eb570b94e827514aa1a5b2eea9fa6807b9e1031185971b18c |
