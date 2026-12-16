module passwordmanager

fn test_detects_username_before_password() {
	fields := [
		LoginField{
			kind:  .username
			name:  'email'
			value: 'alice@example.com'
		},
		LoginField{
			kind:  .password
			name:  'password'
			value: 'secret'
		},
	]
	found := detect_login_form(fields, false) or { panic('missing match') }
	assert found.username_index == 0
	assert found.password_index == 1
}

fn test_prefers_explicit_username_autocomplete() {
	fields := [
		LoginField{
			kind:  .username
			name:  'nickname'
			value: 'alice'
		},
		LoginField{
			kind:         .username
			name:         'login'
			value:        'alice2'
			autocomplete: 'username'
		},
		LoginField{
			kind:  .password
			name:  'password'
			value: 'secret'
		},
	]
	found := detect_login_form(fields, false) or { panic('missing match') }
	assert found.username_index == 1
}

fn test_requires_a_password_and_can_require_a_value() {
	assert detect_login_form([LoginField{
		kind:  .username
		name:  'email'
		value: 'a'
	}], false) == none
	fields := [LoginField{
		kind:  .password
		name:  'password'
		value: ''
	}]
	assert detect_login_form(fields, true) == none
	found := detect_login_form(fields, false) or { panic('missing match') }
	assert found.password_index == 0
	assert found.username_index == -1
}
