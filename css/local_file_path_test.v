module css

fn test_stylesheet_file_paths_decode_the_path_without_url_metadata() {
	assert local_path_for_stylesheet_url('file:///tmp/a%20b%23c.css?v=1#rules')? == '/tmp/a b#c.css'
	assert local_path_for_stylesheet_url('https://example.com/a.css') == none
	assert local_path_for_stylesheet_url('file:///tmp/a%00b.css') == none
	$if windows {
		assert local_path_for_stylesheet_url('file:///C:/a%20b.css?v=1#rules')? == 'C:/a b.css'
	}
}

fn test_stylesheet_locations_keep_the_url_distinct_from_the_file_path() {
	base := 'file:///tmp/export/chat.html'
	for reference, expected in {
		'./assets/chunk.123-abc_~.css': 'file:///tmp/export/assets/chunk.123-abc_~.css'
		'../theme.css': 'file:///tmp/theme.css'
		'assets/a%20b.css?v=1#part': 'file:///tmp/export/assets/a%20b.css?v=1#part'
	} {
		location := resolve_link_location(reference, base)?
		assert location.href == reference
		assert location.url == expected
		assert location.path? == local_path_for_stylesheet_url(expected)?
	}
	remote := resolve_link_location('https://example.org/site.css', base)?
	assert remote.path == none
	assert remote.url == 'https://example.org/site.css'
}
