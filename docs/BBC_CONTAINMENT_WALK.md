# BBC paint containment walks, 15 December 2026

A six-second live proxy capture found 3493 style construction calls.
Many instrumented substage medians clustered near 62000 instructions,
including short operations. Timing instrumentation contributes to these
figures. A separate seven-second sample at 1 ms intervals found repeated
map insertions in chromium_contained_fragment_adjustment. Both live
captures used production executable SHA-256
89c1c30040d9c3305511669efdc07371b367f6fb2ff0b2ebd30e34c8c692dd1d,
loaded 83 headlines and exited zero, as did the sampler and guards.

Commit ac6f45cf2 uses Brent's constant-space cycle check on layout
parents, following the existing paint offset implementation. A cycle
still discards the adjustment. The list of paint containment origins
and its outside-in rounding are unchanged. The control switch is
`VOX_RETAIN_CONTAINMENT_MAP=1`.

## Focused checks

The production compiler and module path built
`layout/chromium_contained_image_paint_test.v` with
`-enable-globals -memory-limit 10G -cc clang -w -d vox_sparse_ttf -skip-running`
in default GC and `-prealloc -gc none`. Each binary then ran with
the control switch set to 0 and 1. Tests include background and clip
movement, nested snapping, a self-loop and a cycle of length three
after a noncyclic prefix. All compilers, tests and guards exited zero.
Compilation used 12 GiB guards and test execution used 3 GiB guards.

A temporary preallocated test built with those flags placed 14 nested
divs between an absolutely positioned paint container at (10.25,20.25)
and a child. After one warmup, each fresh process measured the calling
thread across 20000 walks within one coordinate session. All accumulated
x offsets were -5000. Counts in order were control 637044425, candidate
203282174 and 202930350, control 634093852. The median fell 68.04%
in this loop. Build, test and guard exits were zero. Source SHA-256 was
1be705238e2409d473f294d34c5850be9e5e2abe75b0235ae9f544541e2d411b.

## Protocol and pilots

HTTP proxy 127.0.0.1:52610 supplied live https://www.bbc.com/ and
eight-worker prefetch. The private native cache had no page file.
Reading it failed, then the separately prefetched HTML lacked the HTTP
Date needed by tools/bbc_replay_clock.py (both guards exited 1).
Letting tools/page_archive.py fetch the HTML through the proxy retained
all 536 response body hashes, including the malformed Freight font
request's 404. Sealing and clock preparation exited zero.

Author scripts ran on original-origin SOCKS/TLS replay without
forwarding. [Fixed Date amplifies timer work](BBC_TIMER_WAKEUPS.md).
Each launch used an empty private cache and profile, a 1024×768 document
at 2× and two seconds to settle. OS filesystem and shader caches stayed
warm. Exclusive coalition counters include startup, window and target
setup, owned services and exited helpers through PNG encoding. Individual
exited identities are unavailable. Vox ends before file write, Brave
brackets CDP delivery and Firefox brackets WebDriver delivery. Audits,
teardown, proxy, GPU execution and outside services are excluded.

In the first guarded tools/bbc_three_browser_instructions.py --pilot-only
attempt, Vox rejected ambient proxy variables before launch. Brave counted
13961886968–13969875890 and Firefox 48234258461–48251893907. Both trials
exited zero, driver and guard 1. With ambient proxy variables cleared,
Vox counted 16614906408, Brave 158.1.100.62 counted 14195618037 and
Firefox 162.0 counted 47324894758–47338976375. All trials, driver and
guard exited zero. Firefox reports a trial exit without a separate
kernel status. The successful pilot supplied the per-engine references.
All three passed with 83 headlines and body text SHA-256
567dc7983875f79667eb1c742955438a77a9916abb13fa6ff4999275ea956af1.
Vox decoded three visible images versus two in each peer. Vox reported
Arial unavailable for BBCReithSans-fallback.

## Production comparison

The shared 33-unit `-prod -parallel-cc` build began at c90cc826c
in the dirty checkout and verified identical build inputs at ac6f45cf2.
Under a shared publication lease the guarded driver used
`tools/bbc_browser_instructions.py --repeat 7 --timeout 90 --control-vox-app Build/v/Vox.app`,
the fixed archive and pilot PNGs as expected references. A run_trial
wrapper set the control switch only for control launches and
`VOX_CONTAINMENT_WALK_DIAGNOSTICS=1` only during runtime library
discovery and validation. The driver pinned files and checked identities
throughout. Fresh control, Vox and Brave launches alternated with the
reverse order. The results below include every attempt.

Discovery and validation passed with exact pixels, exit 0 and an
initialized JavaScriptCore context in all four launches. Discovery
counted 16944554123 control and 16831475768 candidate. Validation
counted 16937488081 and 16925217650. The new walk visited 56158 nodes
in 3596 calls and 62310 nodes in 3990 calls, maximum 22 in each run.
The map control logged no new walks. These diagnostic totals include
different logging costs and are excluded from the comparison. A separate
live sample showed JSEvaluateScript and JSObjectCallAsFunction on the
JavaScriptCore stack. The replay reported a CORS error for
dotcom-bootstrap.js, so script behavior differs from a fully working site.

| Round | Control | Vox | Brave lower | Brave upper |
|---|---:|---:|---:|---:|
| 1 | 16529409932 | 16786309759 | 14404355983 | 14410374765 |
| 2 | 16553310830 | 16850156887 | 14338155038 | 14360278989 |
| 3 | 16692873114 | 16584242381 | 14269155665 | 14272902302 |
| 4 | 16637115324 | 16561401057 | 14179410123 | 14180408552 |
| 5 | 16570580580 | 16716820522 | 13932911210 | 13939796233 |
| 6 | 16910269321 | 16592593211 | 13973027477 | 13979549038 |
| 7 | 17190443335 | 16682903349 | 14022941576 | 14034423078 |
| Median | 16637115324 | 16682903349 | 14179410123 | 14180408552 |

Vox used fewer instructions than control in rounds 3, 4, 6 and 7,
and more in 1, 2 and 5. Its median rose 0.28%. The paired changes
ranged from -2.95% to +1.79%. The 18-CPU host's one-minute load
ranged from 23.85 to 87.86 between 04:16:04 and 04:18:32 MSK.
I retained the change for its isolated improvement and elimination
of per-walk map storage. No full-page instruction or timing improvement
is established.

Vox exceeded Brave's median lower endpoint by 17.66%. The conservative
ratio 16850156887 / 13932911210 = 1.20938 fails the 0.90 gate.
All kernel exits were zero and all content checks passed. Brave round
1 alone failed pixel validation (trial exit 1). The audit was identical
to its pilot. The 70996 differing pixels were confined to the left
photo at x=32, y=882, width 472 and height 266 device pixels with
maximum channel difference 15/255. This matches the [previous
failure](BBC_PENDING_FONT_VISIBILITY.md) in size, location and count.
The cause remains unresolved. No retries or reference changes.
The Vox and Brave references differ by 2413676 of 3145728 pixels.
The driver and guard exited 1. The first pilot, corrected pilot and
paired guards adopted 18, 20 and 79 processes without adoption errors,
with peak RSS of 2478735360, 2472525824 and 932233216 bytes.

Two concurrent six-second live checks after the cohort used the same
leased executable and HTTP proxy, each with a fresh cache and profile.
Both reached complete readiness with 83 headlines and initialized
JavaScriptCore. One recorded 9198 walks over 143727 nodes. The other
logged a successful JavaScriptCore object callback and direct timer
dispatch. Both browsers and guards exited zero. These checks provide
execution evidence only.

## Screenshot checks

Guarded `SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh`
passed seven cases exactly and canvas-text within tolerance (2033
different pixels). Three upstream comparisons failed, inline-node
(6106), ordered-list (2345) and text-decorations (9976). The map
control produced byte-identical actual PNGs for all four nonexact
cases. Both scripts and their guards exited 1. The production executable
digest stayed unchanged.

## Pinned SHA-256 values

| Input | SHA-256 |
|---|---|
| Original HTML | be7d98261a4ccd684cb8a85d6fd82ffcd8b3835c1a4a2d4fa8531d604598486f |
| Pilot Vox | 951fc3f5771df164afc68727e002e8be1939555f496bb449b579653eae0d0e57 |
| Pilot Brave Browser | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Pilot firefox | 6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c |
| Matched Vox | c1a3398fcf497c68444976aca79a8144b87341cb33636edacb86f4f77bf18cfa |
| Build inputs | 28350e77c60affbb10009a1d25273236467b2c8ca1ab9dd231560ad2203beeb4 |
| V compiler | c84f56f453bc5f36c56d6215043f0c41f91b2fd76eb44da4361e402c1a2bd736 |
| fixed/manifest.json | 455845383175ba10af96dd9af4bd54331275c0422bd20d5ddab3219b4803f6a1 |
| tri/inputs.json | d36c306d668f049f3a3112e4e58db61931c453a1b58e6b05a70e320841b16722 |
| refs/inputs.json | f3f2c9ec9946e94bea91cd09abc906a8c2fe097df9e449a1624fabebc5c2ea3c |
| paired/inputs.json | db9be8be63e669f563eef0e5b72e0294b1b2ce23e8d6b2b5202d7639d7fde53f |
| paired/runtime-libraries.json | bf6c48ea4c5364bbd8ffe66cefb36d8464afec5e10860f4dfee29c9c04e51c3a |
| refs/vox-0/document.png | ee5160d15205dae0a16093f55089e400ce09cb099ae6584690a587981eceb9e8 |
| refs/brave-0/document.png | b7f74803b2be7fa9cbe1e5527e20846508ca456dfb0e4c14ea4519654c3997fb |
| refs/firefox-0/document.png | 9d05d6297dfafa1ad8b09e76073d76c29ab2f382c83dc1a5aeb5f632f93f1f14 |
| after/document.png | 0ab4fcf41200d84f8f7e5a5370af1325189ab3f5ea55bbc80d49e650dcdc7ded |
