module url

fn test_public_suffix_data_matches_upstream_examples() {
	assert is_public_suffix('com')
	assert is_public_suffix('com.br')
	assert !is_public_suffix('not-a-public-suffix.com')
	assert get_public_suffix('') == none
	assert get_public_suffix('not-a-public-suffix') == none
	assert get_public_suffix('not-a-public-suffix.com')? == 'com'
	assert get_public_suffix('not-a-public-suffix.com.br')? == 'com.br'
	assert get_registrable_domain('www.example.co.uk')? == 'example.co.uk'
}

fn test_host_public_suffix_and_registrable_domain() {
	host := Host.from_string('www.example.co.uk')
	assert host.public_suffix()? == 'co.uk'
	assert host.registrable_domain()? == 'example.co.uk'
	assert Host.from_string('co.uk').registrable_domain() == none
	assert Host.ipv4(0x7f000001).public_suffix() == none
	assert Host.from_string('www.example.co.uk.').public_suffix()? == 'co.uk.'
	assert Host.from_string('www.example.co.uk.').registrable_domain()? == 'example.co.uk.'
}

fn test_public_suffix_wildcard_exception_and_canonical_labels() {
	assert get_public_suffix('WWW.Example.CK.')? == 'example.ck.'
	assert get_registrable_domain('WWW.Example.CK.')? == 'www.example.ck.'
	assert get_public_suffix('WWW.CK')? == 'ck'
	assert get_registrable_domain('WWW.CK')? == 'www.ck'
	assert is_public_suffix('XN--55QX5D.CN')
	assert get_public_suffix('www.xn--55qx5d.cn')? == 'xn--55qx5d.cn'
	assert get_public_suffix('127.0.0.1') == none
}

fn test_host_registrable_domain_preserves_rule_and_fallback_boundaries() {
	for row in [
		['a.b.ck', 'a.b.ck'],
		['www.ck.', 'www.ck.'],
		['cdn.user.github.io', 'user.github.io'],
		['www.xn--55qx5d.cn.', 'www.xn--55qx5d.cn.'],
		['x.y.vox-unknown.', 'y.vox-unknown.'],
		['.label.vox-unknown', 'label.vox-unknown'],
		['COM', 'COM'],
	] {
		assert Host.from_string(row[0]).registrable_domain()? == row[1]
	}
	for host in ['com.', 'b.ck', 'github.io', 'xn--55qx5d.cn', 'vox-unknown', '.'] {
		assert Host.from_string(host).registrable_domain() == none
	}
	assert Host.ipv4(0x7f000001).registrable_domain() == none
	assert Host.opaque('a.example.com').registrable_domain() == none
}

fn test_suffix_index_matches_all_snapshot_rules_and_near_misses() {
	offsets := build_suffix_index(public_suffix_list_reversed, false)
	for line in public_suffix_list_reversed.split_into_lines() {
		if line == '' { continue }
		assert indexed_suffix_contains(public_suffix_list_reversed, offsets, line), line
		miss := line + '.invalid-test-label'
		assert indexed_suffix_contains(public_suffix_list_reversed, offsets, miss)
			== binary_search_reversed_suffix(miss)
	}
	for invalid in ['', 'com\norg', 'com\r', '\ncom'] {
		assert !is_reversed_public_suffix(invalid)
	}
}

fn test_suffix_index_resolves_collisions_and_checks_whole_lines() {
	// These strings have the same base-31 hash, including the missing key.
	table := 'AaAa\nAaBB\nBBAa'
	offsets := build_suffix_index(table, false)
	for key in ['AaAa', 'AaBB', 'BBAa'] {
		assert indexed_suffix_contains(table, offsets, key)
	}
	for key in ['BBBB', 'Aa', 'BBAaa', ''] {
		assert !indexed_suffix_contains(table, offsets, key)
	}
}
