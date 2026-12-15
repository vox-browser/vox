module url

fn test_simple_resource_paths_match_url_states() {
	for source in ['file:///tmp/cache/chat.html', 'file:///C:/', 'file://server/share/page',
		'https://u:p@example.org:444/dir/page?old#part', 'http://[::1]/'] {
		base := parse_url_states(source, none, none)?
		original := base.serialize(false)
		for input in ['a', './assets/chunk.123-abc_~.css', 'a//b/', '.hidden', '.../x', 'file:///tmp/assets/a.css'] {
			expected := parse_url_states(input, &base, none)?
			actual := simple_resource_path(input, &base)?
			assert actual.serialize(false) == expected.serialize(false)
			assert actual.paths == expected.paths
			assert parse_with_base(input, &base)?.serialize(false) == expected.serialize(false)
			assert base.serialize(false) == original
		}
	}
}

fn test_special_resource_paths_use_full_parser() {
	base := parse('file:///D:/dir/chat.html')?
	for input in ['', '.', '..', './', './/a', '../a', 'x/../y', 'x/./y', 'x/.', 'x/..',
		'file:///C:/a', 'file:///C|/a', 'file://server/a', 'file:///../a', '/path', '//host',
		'a%20b', 'a b', 'é', 'a\\b', 'a?q', 'a#f', 'a:b', 'x\ny'] {
		assert simple_resource_path(input, &base) == none
		expected := parse_url_states(input, &base, none)?
		assert parse_with_base(input, &base)?.serialize(false) == expected.serialize(false)
	}
	opaque := parse('data:text/plain,abc')?
	assert parse_with_base('assets/a.css', &opaque) == none
	assert parse('assets/a.css') == none
	assert parse('file:///dir/a.css')?.serialize(false) == 'file:///dir/a.css'
}

fn test_serialized_file_references_match_url_state_machine() {
	for source in ['file:///tmp/chat.html', 'file:///tmp/dir/', 'file:///a//b', 'file:///index'] {
		base := parse_url_states(source, none, none)?
		for input in ['a', './assets/sheet.abc_123~.css', 'a//b/', '.hidden', '.../x'] {
			expected := parse_url_states(input, &base, none)?
			actual := resolve_simple_file_reference(input, source)
			if retain_resource_path_parser || retain_file_reference_records {
				assert actual == none
			} else {
				assert actual? == expected.serialize(false)
			}
		}
	}
	for source in ['file:///C:/dir/index', 'file://server/share/index', 'file:///a/../b',
		'file:///a?b/c', 'file:///a#b/c', 'file:///a%20b/c', 'https://example.org/a'] {
		assert resolve_simple_file_reference('asset.css', source) == none
	}
	for input in ['', './', './/a', '../a', 'a/../b', 'file:///x', '/x', '//other/x', 'a:b',
		'a%20b', 'a b', 'é', 'a\\b', 'a?q', 'a#f', 'a\ny'] {
		assert resolve_simple_file_reference(input, 'file:///dir/chat.html') == none
	}
}
