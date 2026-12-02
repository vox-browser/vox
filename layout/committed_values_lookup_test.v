module layout

import platform

fn test_committed_values_lookup_prefers_current_index_and_checks_node_identity() {
	mut state := LayoutState.new()
	mut node := &NodeWithStyle{
		layout_index_: 3
		previous_layout_index_: 19
	}
	other := &NodeWithStyle{}
	mut current := state.used_values_store.allocate(3)
	current.node_ = node
	mut previous := state.used_values_store.allocate(19)
	previous.node_ = node

	current_lookup := committed_values_lookup(state, node)
	assert voidptr(current_lookup.values) == voidptr(current)
	assert current_lookup.index == 3
	assert !current_lookup.conflict

	current.node_ = other
	previous_lookup := committed_values_lookup(state, node)
	assert voidptr(previous_lookup.values) == voidptr(previous)
	assert previous_lookup.index == 19
	assert !previous_lookup.conflict

	node.previous_layout_index_ = 31
	conflict := committed_values_lookup(state, node)
	assert conflict.values == unsafe { nil }
	assert conflict.conflict

	node.set_layout_index(30)
	miss := committed_values_lookup(state, node)
	assert miss.values == unsafe { nil }
	assert !miss.conflict
}

fn test_committed_values_lookup_does_not_advance_the_allocation_cursor() {
	$if !prealloc { return }
	mut state := LayoutState.new()
	node := &NodeWithStyle{
		layout_index_: 3
		previous_layout_index_: 19
	}
	mut previous := state.used_values_store.allocate(19)
	previous.node_ = node
	mut workspace := platform.new_arena('committed values lookup test')
	defer { workspace.release() }
	entry := workspace.enter()
	defer { workspace.leave(entry) }
	before := workspace.usage().used
	for _ in 0 .. 1024 {
		lookup := committed_values_lookup(state, node)
		assert voidptr(lookup.values) == voidptr(previous)
	}
	assert workspace.usage().used == before
}
