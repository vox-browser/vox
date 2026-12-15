module dom

import platform

fn test_resource_relations_match_loader_token_membership() {
	for value in ['', 'stylesheet', 'ICON', ' \tpreLoad\nALTERNATE stylesheet  ',
		'stylesheet stylesheet', 'modulepreload icon alternate', 'notstylesheet',
		'iconic preloadx', 'stylesheet\ralternate', 'icon\fpreload', 'İcon', 'a\x00icon'] {
		tokens := value.to_lower().fields()
		got := resource_link_relations(value)
		assert got.stylesheet == ('stylesheet' in tokens)
		assert got.icon == ('icon' in tokens)
		assert got.preload == ('preload' in tokens)
		assert got.modulepreload == ('modulepreload' in tokens)
		assert got.alternate == ('alternate' in tokens)
	}
}

fn test_lowercase_resource_relations_do_not_allocate_tokens() {
	mut arena := platform.new_arena('resource link relations')
	defer { arena.release() }
	entry := arena.enter()
	defer { arena.leave(entry) }
	before := arena.usage().used
	mut found := 0
	for _ in 0 .. 722 {
		if resource_link_relations('stylesheet').stylesheet { found++ }
	}
	used := arena.usage().used - before
	eprintln('Resource relation bytes: ${used}')
	assert found == 722
	if !split_resource_relations && !trace_resource_relations { assert used == 0 }
}
