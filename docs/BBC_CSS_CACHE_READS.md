# BBC CSS cache reads, 28 December 2026

A six-second live https://www.bbc.com/ screenshot through HTTP proxy
127.0.0.1:52996 used the published -prod -parallel-cc build (33 units,
dirty 612f921f4, executable SHA-256
e25567bca46d6b931c903dece522c943b1388c71c362ff33b38cbf169939fba3).
The diagnostic used a private profile and cache, JavaScript enabled,
1024 × 852 window requested at 2×, VOX_PROFILE_INSTRUCTIONS=1 and
sample PID 30 2. Browser and memory guard exited 0. The log recorded
17 attach_layout checkpoints. Samples showed computed_layout_cache
under position, writing_mode, contain, appearance, isolation and
continue_value. Sampling identifies callers without measuring their call counts.

The shipped ARM64 position and writing mode getters both saved registers
and called the cache helper. An inline hint still placed the definition
in production C unit 7 and the getters in unit 8. A direct pointer read
with a fallback function still saved registers. Commit e492bc2b3 reads
the same cache and returns the original field defaults for unresolved
styles. The focused test compares all six defaults against the shared
cache and checks writes and copy-on-write isolation.

## Diagnostic instruction counts

Temporary clang -O2 -mllvm -inline-threshold=75 drivers used the V-emitted
position and writing mode getter bodies, minimal structs matching the
observed field offsets and a separate non-inlined model of the old
helper. Both getters were invoked indirectly on one cached style for
one million pairs per row with a process RUSAGE_INFO_V4 delta. Each run
checked the uncached defaults before measurement and the sum afterward.
Each column is a separate process. Compare within a column. All driver,
compiler and 3 GiB runtime guard exits were zero.

| Policy | Fallback call experiment | Direct defaults |
|---|---:|---:|
| Control | 27106990 | 27006743 |
| Candidate | 27089848 | 17018185 |
| Candidate | 27238927 | 17158744 |
| Control | 27362484 | 27012680 |
| Control | 27214737 | 27006617 |
| Candidate | 27085705 | 17020026 |
| Candidate | 27158684 | 17006717 |
| Control | 27324255 | 27043189 |

Direct defaults reduced the loop median from 27009711.5 to 17019105.5
instructions (36.99%). The host was heavily loaded. This measures two
getters in isolation. It cannot establish page-level savings.

The staged V compiler (SHA-256
6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5)
used -memory-limit 10G -enable-globals -cc clang -w -skip-running
on css/computed_layout_cache_test.v. Final default GC and -gc none
test binaries passed under separate 3 GiB guards. Compiler, test and
guard exits were zero. The earlier -prod -parallel-cc test invocation
covered only the discarded inline hint.

The shared worker superseded the inline experiment and was still building. The final code
still needs production disassembly, screenshot checks and matched proxy
launch trials. The [last browser cohort](BBC_WOFF2_FOLLOWUP.md)
predates this change.
