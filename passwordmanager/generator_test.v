module passwordmanager

fn test_generated_passwords_have_the_requested_shape() {
	for length in [8, 20, 64] {
		password := generate_password(GeneratorOptions{ length: length }) or { panic(err) }
		assert password.len == length
		assert password.bytes().any(it >= `a` && it <= `z`)
		assert password.bytes().any(it >= `A` && it <= `Z`)
		assert password.bytes().any(it >= `0` && it <= `9`)
	}
	first := generate_password(GeneratorOptions{ length: 32 }) or { panic(err) }
	second := generate_password(GeneratorOptions{ length: 32 }) or { panic(err) }
	assert first != second
}

fn test_generator_rejects_short_lengths() {
	if _ := generate_password(GeneratorOptions{ length: minimum_password_length - 1 }) {
		assert false, 'short passwords must be rejected'
	}
	password := generate_password(GeneratorOptions{ length: minimum_password_length }) or {
		panic(err)
	}
	assert password.len == minimum_password_length
}
