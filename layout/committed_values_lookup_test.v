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

fn test_restore_carries_records_from_matching_previous_slot_after_reindex() {
	mut previous := LayoutState.new()
	mut state := LayoutState.new()
	state.pass_serial_ = 12
	styled := &NodeWithStyle{
		Node: Node{has_style_: true}
		layout_index_: 3
		previous_layout_index_: 19
	}
	node := unsafe { &Node(styled) }
	mut conflict := previous.used_values_store.allocate(3)
	conflict.node_ = &NodeWithStyle{}
	mut source := previous.used_values_store.allocate(19)
	source.node_ = styled
	previous.first_relayout_records_[19] = RelayoutRecord{node: node, serial: 7}
	restore_committed_layout_node(mut state, previous, node)
	first := state.first_relayout_records_[3] or { panic('missing first record') }
	assert first.serial == 12
	assert state.relayout_records_.len == 0
	assert 19 !in state.first_relayout_records_
	previous.first_relayout_records_.clear()
	previous.relayout_records_[19] = RelayoutRecord{node: node, serial: 7}
	previous.text_control_layouts_[19] = TextControlInnerLayout{}
	restore_committed_layout_node(mut state, previous, node)
	current := state.relayout_records_[3] or { panic('missing current record') }
	assert current.serial == 12
	assert 3 in state.text_control_layouts_
}

fn test_restore_keeps_inline_cache_without_pass_records() {
	mut previous := LayoutState.new()
	mut state := LayoutState.new()
	styled := &NodeWithStyle{
		Node: Node{has_style_: true}
		layout_index_: 4
	}
	node := unsafe { &Node(styled) }
	mut source := previous.used_values_store.allocate(4)
	source.node_ = styled
	key := u64(voidptr(node))
	cache := &RetainedInlineLayout{}
	previous.inline_layouts_[key] = cache
	restore_committed_layout_node(mut state, previous, node)
	restored := state.inline_layouts_[key] or { panic('missing inline cache') }
	assert voidptr(restored) == voidptr(cache)
	assert state.relayout_records_.len == 0
}

fn test_previous_pass_values_reuse_only_the_same_box_without_allocating() {
	mut previous := LayoutState.new()
	mut state := LayoutState.new()
	node := &NodeWithStyle{
		layout_index_: 3
		previous_layout_index_: 19
	}
	assert previous_pass_used_values(state, node) == none
	state.previous_state_ = previous
	mut current := previous.used_values_store.allocate(3)
	current.node_ = &NodeWithStyle{}
	assert previous_pass_used_values(state, node) == none
	mut old := previous.used_values_store.allocate(19)
	old.node_ = node
	mut workspace := platform.new_arena('previous pass lookup test')
	defer { workspace.release() }
	entry := workspace.enter()
	defer { workspace.leave(entry) }
	before := workspace.usage().used
	for _ in 0 .. 1024 {
		value := previous_pass_used_values(state, node) or { panic('lost reindexed box') }
		assert voidptr(value) == voidptr(old)
	}
	$if prealloc {
		assert workspace.usage().used == before
	}
	current.node_ = node
	preferred := previous_pass_used_values(state, node) or { panic('lost current box') }
	assert voidptr(preferred) == voidptr(current)
	state.subtree_root = node
	assert previous_pass_used_values(state, node) == none
}
