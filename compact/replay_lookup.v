module main

import browserjs
import dom
import platform
import x.json2

struct CompactReplaySnapshot {
	state map[string]json2.Any
	workspace platform.ThreadScratchScope
}

// Replay consumes the JSON containers synchronously. String values installed
// into DOM/control records, diagnostics or navigation keep the document owner.
// Attribute names read directly from map keys are copied by the write boundary.
fn retain_compact_replay_strings(value json2.Any) json2.Any {
	match value {
		string { return json2.Any(value.clone()) }
		[]json2.Any {
			mut items := unsafe { value }
			for index in 0 .. items.len { items[index] = retain_compact_replay_strings(items[index]) }
			return json2.Any(items)
		}
		map[string]json2.Any {
			mut fields := unsafe { value }
			for key, item in fields { fields[key] = retain_compact_replay_strings(item) }
			return json2.Any(fields)
		}
		else { return value }
	}
}

fn compact_query_replay_snapshot(document &dom.Document, encoded string,
	mut messages []string) ?CompactReplaySnapshot {
	$if prealloc {
		if document.native_storage() != unsafe { nil } {
			work := platform.begin_thread_scratch('compact query replay snapshot')
			value := json2.decode[json2.Any](compact_replay_json_text(encoded)) or {
				work.leave()
				messages << 'JavaScript bridge result: ${err.msg()}'
				work.finish()
				return none
			}
			work.leave()
			if value !is map[string]json2.Any {
				work.finish()
				return none
			}
			retained := retain_compact_replay_strings(value)
			return CompactReplaySnapshot{state: retained as map[string]json2.Any, workspace: work}
		}
	}
	state := javascript_replay_state(encoded, mut messages) or { return none }
	return CompactReplaySnapshot{state: state}
}

fn javascript_replay_state(encoded string, mut messages []string) ?map[string]json2.Any {
	value := json2.decode[json2.Any](compact_replay_json_text(encoded)) or {
		messages << 'JavaScript bridge result: ${err.msg()}'
		return none
	}
	if value !is map[string]json2.Any { return none }
	return value as map[string]json2.Any
}

fn compact_replay_node_keys(value json2.Any, mut keys map[string]bool) {
	if value !is map[string]json2.Any { return }
	state := value as map[string]json2.Any
	if key := json_string_property(state, 'bridgeKey') {
		if key != '' { keys[key] = true }
	}
	if children := state['children'] {
		if children is []json2.Any {
			for child in children as []json2.Any { compact_replay_node_keys(child, mut keys) }
		}
	}
}

fn compact_replay_element_keys(state map[string]json2.Any) []string {
	mut keys := map[string]bool{}
	if elements := state['elements'] {
		if elements is map[string]json2.Any {
			for key, value in elements as map[string]json2.Any {
				if key != '' { keys[key] = true }
				compact_replay_node_keys(value, mut keys)
			}
		}
	}
	if operations := state['operations'] {
		if operations is []json2.Any {
			for value in operations as []json2.Any {
				if value !is map[string]json2.Any { continue }
				operation := value as map[string]json2.Any
				for property in ['target', 'reference', 'endTarget', 'child'] {
					if key := json_string_property(operation, property) {
						if key != '' { keys[key] = true }
					}
				}
				if child := operation['child'] { compact_replay_node_keys(child, mut keys) }
			}
		}
	}
	return keys.keys()
}

struct CompactDOMReplayResult {
	elements map[string]&dom.Element
	navigation ?string
	workspace platform.ThreadScratchScope
}

fn compact_replay_element_tables(document &dom.Document, state map[string]json2.Any,
	runtime &browserjs.Runtime) (map[string]&dom.Element, map[string]&dom.Element, platform.ThreadScratchScope) {
	workspace := if document.native_storage() != unsafe { nil } {
		platform.begin_thread_scratch('compact replay element tables')
	} else {
		platform.ThreadScratchScope{}
	}
	// Queries return the original provider bindings. Replay uses its own map
	// so newly created nodes and legacy index fallbacks stay local to the batch.
	elements := runtime.canvas_elements_for_keys(compact_replay_element_keys(state))
	replay_elements := elements.clone()
	workspace.leave()
	return elements, replay_elements, workspace
}

// Queries and native host/task boundaries replay through this one owner. The
// caller may register materialized element identities before settling reactions.
fn replay_compact_dom_snapshot(document &dom.Document, encoded string,
	runtime &browserjs.Runtime, mut messages []string) CompactDOMReplayResult {
	mut storage := document.native_storage()
	mut owner := platform.RetainedArenaScope{}
	if storage != unsafe { nil } { owner = storage.enter_nested() }
	persistent := platform.enter_persistent_if(storage == unsafe { nil } && platform.transient_arena_entered())
	defer { platform.leave_persistent(persistent); owner.finish() }
	// Apply the default view settings even on an empty handoff. The caller
	// still settles reactions and consumes output after any reentrant work.
	if encoded == '{}' {
		if empty_task_diagnostics { eprintln('Vox compact task: empty snapshot') }
		mut elements := map[string]&dom.Element{}
		apply_decoded_javascript_state_with_bindings(document, {}, mut elements, mut messages)
		return CompactDOMReplayResult{}
	}
	replay := compact_query_replay_snapshot(document, encoded, mut messages) or {
		return CompactDOMReplayResult{}
	}
	defer { replay.workspace.finish() }
	state := replay.state
	note_compact_replay_effects(state, runtime)
	elements, mut replay_elements, workspace := compact_replay_element_tables(document, state, runtime)
	navigation := apply_decoded_javascript_state_with_bindings(document, state, mut replay_elements, mut messages)
	return CompactDOMReplayResult{elements: elements, navigation: navigation, workspace: workspace}
}

fn apply_javascript_runtime_state(document &dom.Document, encoded string,
	runtime &browserjs.Runtime, mut messages []string) ?string {
	result := replay_compact_dom_snapshot(document, encoded, runtime, mut messages)
	result.workspace.finish()
	settle_compact_dom_reactions(document, runtime, mut messages) or {
		messages << 'JavaScript DOM synchronization: ${err.msg()}'
	}
	return result.navigation
}

fn note_compact_replay_effects(state map[string]json2.Any, runtime &browserjs.Runtime) {
	mut has_effects := json_bool_property(state, 'bodyHTMLDirty') || json_bool_property(state, 'bodyTextDirty')
	if elements := state['elements'] {
		if elements is map[string]json2.Any { has_effects = has_effects || elements.len > 0 }
	}
	if operations := state['operations'] {
		if operations is []json2.Any { has_effects = has_effects || operations.len > 0 }
	}
	if has_effects {
		mut mutable_runtime := unsafe { &browserjs.Runtime(runtime) }
		mutable_runtime.mark_document_replay_effects()
	}
}
