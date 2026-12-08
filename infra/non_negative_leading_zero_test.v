module infra

fn test_negative_nonzero_integer_with_leading_zero_is_rejected() {
	for value in ['-03', '-0001', ' -0007px', '-0004294967295', '-000999999999999999999999999'] {
		assert parse_non_negative_integer_digits(value) == none
		assert parse_non_negative_integer(value) == none
	}
}

fn test_negative_zero_and_positive_prefixes_remain_non_negative() {
	for value in ['-0', '-00', ' -000px'] {
		assert parse_non_negative_integer(value)? == 0
	}
	assert parse_non_negative_integer('+03px')? == 3
	assert parse_non_negative_integer('10%')? == 10
}
