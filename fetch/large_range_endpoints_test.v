module fetch

fn test_range_endpoints_preserve_large_number_ordering() {
	assert parse_single_range_header_value('bytes=99999999999999999999-5', false) == none
	assert parse_single_range_header_value('bytes=18446744073709551617-18446744073709551616', false) == none
	assert parse_single_range_header_value('bytes=00018446744073709551617-18446744073709551616', false) == none
	range := parse_single_range_header_value('bytes=5-99999999999999999999', false)?
	assert range.start? == 5
	assert range.end? == ~u64(0)
	large := parse_single_range_header_value('bytes=18446744073709551616-18446744073709551617', false)?
	assert large.start? == ~u64(0)
	assert large.end? == ~u64(0)
	assert parse_single_range_header_value('bytes=007-10', false)?.start? == 7
	assert parse_single_range_header_value('bytes=-99999999999999999999', false)?.end? == ~u64(0)
}
