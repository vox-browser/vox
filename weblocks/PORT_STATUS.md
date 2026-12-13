# WebLocks port status

| Upstream implementation | V translation |
| --- | --- |
| `AbstractOperations.cpp` | `web_locks.v` |
| `Lock.cpp` | `web_locks.v` |
| `LockManager.cpp` | `web_locks.v` |
| `LockRequest.cpp` | `web_locks.v` |
| `NavigatorLocks.cpp` | `web_locks.v` |
| `Bindings/Rust/src/web_locks/lock_table.rs` | `shared_lock_table.v` |
| `Bindings/Rust/src/web_locks/agent.rs` | local request/lock ownership and notices in `web_locks.v` |

The translated task model keeps the lock task queue distinct from callback
event-loop tasks. Focused tests cover validation, exclusive and shared ordering,
`ifAvailable`, lock stealing, abort signals, state snapshots, callback rejection,
and the per-environment `NavigatorLocks` identity contract.

The process-wide table follows Ladybird
[`9f3d7339b237`](https://github.com/LadybirdBrowser/ladybird/commit/9f3d7339b237c7fea13a932626c1416ba4995f66).
It arbitrates by the actual Storage API origin key. Requests and queries from
opaque origins reject with `SecurityError`; file origins follow the Storage
API's existing shared-file-origin rule. Each environment retains its own
`LockManager` identity, promises, abort signals and callbacks. A grant or theft
only writes a numeric notice for that manager, which consumes it from its own
task pump. Same-origin queries include other managers' held and pending entries.

All shared records, resource names, client IDs and keys use the C allocator.
The shared table never retains a pointer to a V-managed promise, callback,
signal, environment or worker arena. Snapshot conversion into caller-owned
arrays and strings happens after the mutex is released. This also applies when
the first use happens on a worker with preallocation enabled. The small native
header provides only the process mutex and uses `VOX_NATIVE_STATE` for split C
builds; lock policy remains in V.

An embedding can create an agent ID with `create_lock_agent()`, associate its
environments through `LockEnvironment.agent_id`, and call
`terminate_lock_agent()` from the worker's owner thread. Termination removes all
of that agent's entries before granting remaining requests and refuses later
registrations under the terminated ID. A document can call its manager's
`terminate_remaining_locks_and_requests()` without ending other environments of
the same agent. With no supplied agent ID, the standalone environment owns a
distinct agent.

`shared_lock_table_test.v` covers shared arbitration and snapshots, FIFO/shared
ordering, origin partitioning, opaque-origin rejection, owner-local theft
delivery, abort/grant races, agent termination and a departed worker whose
creating arena has been released. The latter can be run with `-prealloc -gc
none` and `VOX_ARENA_POISON=1` to make retained worker pointers fail visibly.

This remains the existing typed Web Locks model: it does not install browser
JavaScript bindings, wrapper-world promise realms, native event-loop wakeups or
document/worker lifecycle hooks. Its embedding must schedule the task pump and
call the termination entry points. It establishes process-local arbitration;
separate browser processes do not share this table. No live-site or WPT pass is
implied by these model regressions.
