module main

import dom
import html

fn password_test_element(document &dom.Document, id string) &dom.Element {
	return document.get_element_by_id(id) or { panic('missing ${id}') }
}

fn test_login_field_detection_groups_by_form() {
	document := html.parse_document('<!doctype html><form id="login" action="/session"><input id="user" name="user" autocomplete="username" value="alice"><input id="pass" name="password" type="password" value="secret"></form><form id="search"><input id="query" name="q" value="text"><input id="other-pass" name="pin" type="password" value="1234"></form>')
	fields := browser_login_fields_for_element(document, password_test_element(document, 'pass')) or {
		panic('missing login fields')
	}
	assert fields.password_value == 'secret'
	assert fields.username_value == 'alice'
	assert fields.form != none
	candidates := browser_login_candidates(document)
	assert candidates.len == 2
}

fn test_non_login_inputs_have_no_fields() {
	document := html.parse_document('<!doctype html><form><input id="text" name="q" value="search"></form>')
	if _ := browser_login_fields_for_element(document, password_test_element(document, 'text')) {
		assert false, 'a plain text input outside a login form is not a login field'
	}
	assert browser_login_candidates(document).len == 0
}
