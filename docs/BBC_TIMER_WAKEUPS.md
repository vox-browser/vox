# BBC one-shot timer wakeups, 14 December 2026

## Diagnosis

The initial six-second live proxy capture logged 456 HTML timer tasks.
The instrumented original reference replay logged 3426 even though it
settled for only two seconds. A separate diagnostic archive wrapped the
two timer installation functions and counted callbacks by source and
requested delay. A sample on the page recorded 2649 requests at 250 ms
and 1105 at 100 ms from the same debounce function. It checks elapsed
wall time and reschedules. The replay fixes Date, so this workload
amplifies repeated timer work. The diagnostic script was excluded from
the references and every comparison.

## Change

Commit bada90a35 uses one macOS main-thread wakeup for positive one-shot
HTML timers whose completion only queues a task. A descending list keeps
the oldest equal deadline at the end. Each delivery checks monotonic
deadlines and takes only timers due at its start. Tasks still execute
individually and check cancellation. Activity roots and generation
checks stay with the original timers. Zero delays, intervals, worker
threads and arbitrary timeout completion functions retain their clocks.

## Protocol

HTTP proxy 127.0.0.1:52610 supplied the homepage and resources. Private
native cache plus eight-worker prefetch fed tools/page_archive.py and
tools/bbc_replay_clock.py. The sealed 574 responses included the
malformed Freight font URL's 404. Both engines ran original author
scripts with Date fixed to the response time, through original-origin
SOCKS/TLS replay with no forwarding. Each trial started a fresh process
with empty private profile and cache, a 1024×768 document at 2× and
two seconds of settlement. Filesystem and shader caches were retained.

The exclusive coalition scope starts at launch and includes startup,
native target setup, exited helpers and owned services through encoded
document PNG before file write in Vox and the CDP delivery bracket in
Brave. It excludes replay, audits, teardown, GPU execution and outside
services. The results measure instructions over the whole workflow.

The original guarded tools/bbc_browser_instructions.py --capture-reference
--repeat 1 pilot used load-stage, thread, layout and timing diagnostics
on Vox. It recorded 28593960225 instructions for Vox and
14302733708–14304926680 for Brave. Both pilot browsers, driver and
guard exited zero. These counts are excluded from the medians.

| Input | SHA-256 |
| --- | --- |
| Original HTML | 6288b536259450622b42184e9a095fa0f7b0d45f5e9f33900a3b9d4294d27b8d |
| Fixed manifest | e6848790bb6a21999b5e4a0e7abdd25bcd3445636286b9d20b94127fbfc740f1 |
| Vox pilot | c2bdf7c8d27ae861f41fabd3b34ce2f5a5941ba1d44d5ea0a30bcbb51e8a65d5 |
| Vox reference | 3e7e4e909b543a21c1310a28adcd2569b11ba23a0a979edab4e011cd42a213b2 |
| Brave reference | 885a342acca8247c5e13d5ef091afd3485a424eeecd9b6caac7e75f862cdffef |
| Brave 158.1.100.62 | a60f555df42e93cda2adf1c22779554cf872e87b61d6e78d9e388670997067a3 |
| Vox comparison | 76cd1d0fdcd6ab0cc8835e285ce3606b316172a119ad9ff5883335e93aec3647 |
| Build inputs | c30740d95763fcf1a0d018db369e5159886eff864afad2cf308aa846de100bc8 |

Both Vox builds used -prod with 33 parallel C units. The comparison
build from dirty ab71dba62 verified at bada90a35. The driver held a
shared bundle lease, checked input hashes throughout and ran under the
12 GiB guard with matching --adopt-pids-from and --memory-guard-registry.
It used --archive, --output, --timeout 65, --control-vox-app Build/v/Vox.app,
--repeat 7 and --expected-vox and --expected-brave with the pilot PNGs.
A Python wrapper around run_trial set VOX_SEPARATE_TASK_CLOCKS=1 on
control launches only. Odd rounds ran control, default, Brave. Even
rounds reversed the order.

Separate discovery and verification launches enabled
VOX_TASK_CLOCK_DIAGNOSTICS=1. JavaScriptCore initialized and ran page
scripts. Before PNG capture, 169 wakeups delivered 3722 timeouts in
discovery and 162 delivered 3416 in verification. No control reported
shared delivery.

## Matched launches

Benchmark inputs
abd8b427ab6597da65fd2f6867a481382b5fca18e4f3b1b9f0e4a70b133524e2.
Runtime-library manifest
61dd26e511230700e65a32414a2fcbc421cebc3787a83803a5ac0a86897d0afe.

| Control | Shared | Brave lower | Brave upper |
| ---: | ---: | ---: | ---: |
| 19283521757 | 18566934951 | 14716884114 | 14718632225 |
| 18698248695 | 18438393733 | 14203742264 | 14229031105 |
| 18807602381 | 18441047096 | unavailable | unavailable |
| 18722981723 | 18547032457 | 14103942797 | 14105672231 |
| 18668971977 | 18941795006 | 14255119863 | 14284275323 |
| 18917883959 | 18635470861 | 14290834189 | 14296829228 |
| 18776972514 | 19146857245 | 14394355586 | 14407134451 |

Across seven rounds, Vox medians were 18776972514 with independent clocks and
18566934951 with shared wakeups, a decrease of 210037563 instructions
(1.12%). Five pairs improved. Rounds five and seven regressed. Maximum
shared divided by minimum control was 1.02560. The median difference is
small relative to run variation. It does not establish a 10% gain.

Brave's second capture differed from its original reference by 240
pixels. Its third launch failed the ownership audit because a private
helper was outside the exclusive coalition. No valid count or final
kernel status was available for that launch. Neither trial was replaced.
The six available intervals including the mismatched capture had
diagnostic medians 14272977026–14290552275. Highest Vox divided by
lowest observed Brave lower was 1.35755. The cohort is invalid for
acceptance and Vox still used more instructions on every measured pair.

All 14 Vox launches and the four discovery and verification launches
exited zero and matched the original Vox PNG and content. Six Brave
kernel statuses were zero. The driver marked Brave rounds two and three
failed and all other trials successful. Driver and guard exited 1.
The guard adopted 75 processes without errors and sampled a peak
847888384 bytes. The 18-CPU host had one-minute load 8.50–11.09
at 17:56:29–17:58:30 MSK.

Content audits matched 86 headlines and body SHA-256
b6093f6bbf63a0093497705b70e8e7f09fa755fe598c74ee1757b808c4b67ea1.
The two browser references differed at 2426392 of 3145728 pixels.
Vox decoded three visible images and Brave two. Vox reported Arial
unavailable for BBCReithSans-fallback and the NGAS dotcom-bootstrap.js
request failed CORS on replay and live.

## Separate checks

A guarded tools/bbc_three_browser_instructions.py --pilot-only trial
on the same binary and fixture measured Vox 18168589546, Brave
14274403541–14304134452 and Firefox 162.0 through WebDriver PNG delivery
45774299919–45803103066. All three content audits passed and browser,
driver and guard exits were zero. Vox matched its reference. Brave
differed by 36353 pixels. The first pixel_diff process exited 141 when
its output pipe closed. Comparing the same saved PNGs with complete
output exited zero and confirmed the difference. Firefox had two
visible decoded images. Its executable was
6276704ebccb2fad0fc4b2d8d6e16b892aa7f87650826c46677c2624dcd99f6c
and its pilot PNG was
b740ff250ef5808d3206e017d75072a76bd5d04f2b491d43c244c76b2aa1f4bb.
This single pilot does not enter the medians.

A fresh 1024×768 at 2× six-second private profile capture through
VOX_PROXY=http://127.0.0.1:52610 on the measured executable reached
complete with 86 headlines and 119 images. JavaScriptCore ran scripts.
The trace logged 457 HTML timer tasks, with 36 shared wakeups delivering
412 one-shot completions. The browser and guard exited zero. This
confirms live eligibility only. Live responses and timing were not
held constant.

V 0.5.3 4f0af06 compiled focused tests with -memory-limit 10G
-enable-globals -d vox_ui2 -w, repository and Build/v/modules on the
module path and -skip-running -o CHECK. The three new platform tests
passed with default GC and -prealloc -gc none, seven native timer tests
passed with default GC and the HTML back-forward cache freeze and thaw
test passed with -prealloc -gc none. Both scheduling modes ran under
3 GiB guards. Compilers, tests and guards exited zero.

Guarded SCREENSHOT_REUSE_PRODUCTION=1 sh compare_screenshots.sh on
the measured build matched seven upstream references. Differences were
inline-node (6106 pixels), ordered-list (2345), text-decorations (9976)
and canvas-text (2033). The same four cases with independent timers
produced byte-identical actual PNGs. Both comparisons and guards exited 1.
