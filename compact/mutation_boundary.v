@[has_globals]
module main

import browserjs
import os
import dom
import platform

// Native host APIs use the same pending-state handoff as compact queries.
// Console output and navigation remain queued for the task owner. A replay
// failure rejects the host operation instead of letting it read stale DOM.
fn flush_compact_dom_mutations(document &dom.Document, runtime &browserjs.Runtime) ! {
	if runtime.engine == .libjs { return }
	state := runtime.evaluate_host_temporary_text('__ladybirdFinalize(true)')!
	defer { state.finish() }
	mut messages := []string{}
	apply_javascript_runtime_state(document, state.value, runtime, mut messages)
	if messages.len != 0 { return error(messages.join('\n')) }
}

// Native attribute writes that only settled reactions, because the facade
// had nothing to publish (tests and diagnostics).
__global compact_settled_attribute_writes u64

// flush_compact_dom_mutations() when the facade has nothing pending: its
// snapshot would be empty, so only the reactions it settles remain.
fn settle_compact_dom_mutation_reactions(document &dom.Document, runtime &browserjs.Runtime) ! {
	if runtime.engine == .libjs { return }
	compact_settled_attribute_writes++
	mut messages := []string{}
	settle_compact_dom_reactions(document, runtime, mut messages) or {
		messages << 'JavaScript DOM synchronization: ${err.msg()}'
	}
	if messages.len != 0 { return error(messages.join('\n')) }
}

// Reactions may reenter JavaScript and enqueue another compact batch. Settle
// those writes before the next native read or paint, without consuming logs or
// repeatedly replaying canvas transport. Each batch is detached before replay.
fn settle_compact_dom_reactions(document &dom.Document, runtime &browserjs.Runtime,
	mut messages []string) ! {
	mut owner := unsafe { &dom.Document(document) }
	if !owner.has_pending_custom_element_reactions() { return }
	mut storage := document.native_storage()
	mut scope := if storage != unsafe { nil } {
		storage.enter_nested()
	} else {
		platform.RetainedArenaScope{}
	}
	persistent := platform.enter_persistent_if(storage == unsafe { nil } && platform.transient_arena_entered())
	defer {
		platform.leave_persistent(persistent)
		scope.finish()
	}
	for {
		owner.invoke_custom_element_reactions()
		state := runtime.evaluate_host_temporary_text('__ladybirdTakePendingDOMMutations()')!
		if state.value == 'null' {
			state.finish()
			return
		}
		result := replay_compact_dom_snapshot(document, state.value, runtime, mut messages)
		result.workspace.finish()
		state.finish()
	}
}

struct CompactDOMTaskCommit {
	navigation ?string
}

struct CompactDOMTaskOutput {
	logs     []string
	navigate string
}

const retain_empty_task_snapshots = os.getenv('VOX_RETAIN_EMPTY_TASK_SNAPSHOTS') == '1'
const empty_task_diagnostics = os.getenv('VOX_EMPTY_TASK_DIAGNOSTICS') == '1'

// Observe task output after reactions settle: a reentrant navigation supersedes
// the earlier request, and its logs must be collected before the realm retires.
// VOX_CONSOLE_DIAGNOSTICS=1: print page console messages as each task's
// output is committed (they are otherwise only shown by the smoke check).
const compact_console_diagnostics = os.getenv('VOX_CONSOLE_DIAGNOSTICS') != ''

fn apply_compact_dom_task(document &dom.Document, encoded string, runtime &browserjs.Runtime,
	mut messages []string) !CompactDOMTaskCommit {
	// Diagnostics and navigation outlive the caller's frame scratch, just as
	// values installed by native query replay do.
	mut storage := document.native_storage()
	mut scope := if storage != unsafe { nil } {
		storage.enter_nested()
	} else {
		platform.RetainedArenaScope{}
	}
	persistent := platform.enter_persistent_if(storage == unsafe { nil } && platform.transient_arena_entered())
	defer {
		platform.leave_persistent(persistent)
		scope.finish()
	}
	first_message := messages.len
	defer {
		if compact_console_diagnostics {
			for entry in messages[first_message..] { eprintln('VOX_CONSOLE ${entry.limit(2000)}') }
		}
	}
	apply_javascript_runtime_state(document, encoded, runtime, mut messages)
	state := runtime.evaluate_host_temporary_text('__ladybirdTakeTaskOutput()')!
	defer { state.finish() }
	if !retain_empty_task_snapshots && state.value == '{"logs":[],"navigate":""}' {
		return CompactDOMTaskCommit{}
	}
	output := compact_decode_query[CompactDOMTaskOutput](state.value)!
	for entry in output.logs { messages << entry.clone() }
	return CompactDOMTaskCommit{
		navigation: if output.navigate != '' { ?string(output.navigate.clone()) } else { none }
	}
}

// The task owner consumes output once. Capturing a batch never clears edits
// produced by native callbacks while that batch is being replayed.
fn commit_compact_dom_task(document &dom.Document, runtime &browserjs.Runtime,
	mut messages []string) !CompactDOMTaskCommit {
	if runtime.engine == .libjs {
		mut owner := unsafe { &browserjs.Runtime(runtime) }
		messages << owner.take_libjs_messages()
		return CompactDOMTaskCommit{}
	}
	source := if retain_empty_task_snapshots { '__ladybirdFinalize()' } else { '__ladybirdFinalize(false,true)' }
	state := runtime.evaluate_host_temporary_text(source)!
	defer { state.finish() }
	return apply_compact_dom_task(document, state.value, runtime, mut messages)
}
