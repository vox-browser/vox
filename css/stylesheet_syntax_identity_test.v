module css

fn test_repeated_stylesheet_bytes_keep_their_identity_after_syntax_eviction() {
	mut cache := StylesheetRuleCache{max_entries: 1}
	defer { cache.release_unused() }
	prefix := '/*' + 'padding'.repeat(2400) + '*/'
	source := prefix + '.item{color:red}'
	changed := prefix + '.item{color:tan}'

	first := cache.store(source, []Rule{})
	assert first != 0
	hit := cache.lookup(source) or { panic('missing stylesheet syntax') }
	assert hit.id == first
	hit.release()

	changed_id := cache.store(changed, []Rule{})
	assert changed_id != 0 && changed_id != first
	assert cache.lookup(source) == none
	assert cache.store(source, []Rule{}) == first
	assert cache.store(changed, []Rule{}) != first

	cache.release_unused()
	assert cache.store(source, []Rule{}) != first
}
