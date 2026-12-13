module http

fn test_content_ranges_require_ordered_positions_below_complete_length() {
	for value in ['bytes 9-0/100', 'bytes 0-9/9', 'bytes 0-9/0', 'bytes 5-4/*'] {
		assert parse_single_byte_content_range_as_values(value) == none
	}
	assert parse_single_byte_content_range_as_values('bytes 0-9/10') != none
	assert parse_single_byte_content_range_as_values('bytes 0-9/*') != none
	mut list := HeaderList.create()
	list.append(Header{name: 'Content-Range', value: 'bytes 0-9/100'})
	list.append(Header{name: 'content-range', value: 'bytes 10-19/100'})
	assert list.extract_content_range_values()?.last_byte_pos == 9
}
