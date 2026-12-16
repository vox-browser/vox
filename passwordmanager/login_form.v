module passwordmanager

// One control of a form as the browser's DOM adapter sees it. Keeping the
// heuristic over plain values lets it be tested without a document.
pub enum LoginFieldKind {
	username
	password
	other
}

pub struct LoginField {
pub:
	kind         LoginFieldKind
	name         string
	value        string
	autocomplete string
}

pub struct LoginFormMatch {
pub:
	// -1 when the form has no username-like control.
	username_index int = -1
	password_index int
}

// detect_login_form picks the password control and its username companion
// from one form's controls in tree order. `require_password_value` is used
// after a submission, when an empty password is not worth saving.
//
// The heuristic prefers an explicit `autocomplete=username` control, then the
// last text-like control before the password (the order login forms use).
pub fn detect_login_form(fields []LoginField, require_password_value bool) ?LoginFormMatch {
	mut password_index := -1
	mut username_index := -1
	mut explicit_username_index := -1
	for index, field in fields {
		if field.kind == .password {
			if password_index < 0 && (!require_password_value || field.value != '') {
				password_index = index
			}
		} else if field.kind == .username {
			if explicit_username_index < 0 && field.autocomplete.to_lower().contains('username') {
				explicit_username_index = index
			}
			if password_index < 0 {
				username_index = index
			}
		}
	}
	if password_index < 0 {
		return none
	}
	chosen_username_index := if explicit_username_index >= 0 {
		explicit_username_index
	} else {
		username_index
	}
	return LoginFormMatch{
		username_index: chosen_username_index
		password_index: password_index
	}
}
