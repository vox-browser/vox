module passwordmanager

fn test_origin_matching_is_exact_and_case_insensitive() {
	assert origin_matches('https://example.com', 'https://example.com/')
	assert origin_matches('HTTPS://Example.COM', 'https://example.com')
	assert !origin_matches('https://example.com', 'https://www.example.com')
	assert !origin_matches('http://example.com', 'https://example.com')
	assert !origin_matches('https://example.com:8443', 'https://example.com')
	assert !origin_matches('', 'https://example.com')
	assert !origin_matches('https://example.com', '')
}

fn test_credential_key_includes_origin_and_username() {
	credential := Credential{
		origin:   'https://example.com'
		username: 'alice'
		password: 'secret'
	}
	assert credential.matches('https://example.com/', 'alice')
	assert !credential.matches('https://example.com', 'bob')
	assert !credential.matches('https://other.example', 'alice')
	assert mask_password('secret') == '********'
	assert mask_password('a much longer secret') == '********'
}
