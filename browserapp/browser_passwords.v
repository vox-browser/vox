module main

import browserui
import css
import dom
import html
import passwordmanager
import time

// Credentials live in process memory. Browser tabs share the process unless
// they are detached into their own, and nothing is written to disk: no
// platform credential-store binding exists yet, so persistence is reported as
// not configured instead of falling back to a plaintext file.
struct BrowserPasswordsUI {
mut:
	store passwordmanager.CredentialStore
}

const browser_passwords_ui = &BrowserPasswordsUI{}

fn browser_passwords() &BrowserPasswordsUI {
	return unsafe { browser_passwords_ui }
}

struct BrowserLoginCandidate {
	form           ?&dom.Element
	username       ?&dom.Element
	password       &dom.Element
	username_value string
	password_value string
}

fn browser_form_owner(element &dom.Element) ?&dom.Element {
	mut current := element.as_node()
	for {
		if owner := current.as_element() {
			if owner.is_html_element() && owner.local_name() == 'form' {
				return owner
			}
		}
		current = current.parent_or_shadow_host() or { return none }
	}
	return none
}

fn browser_same_login_owner(first &dom.Element, second &dom.Element) bool {
	first_owner := browser_form_owner(first) or { return browser_form_owner(second) == none }
	second_owner := browser_form_owner(second) or { return false }
	return voidptr(first_owner) == voidptr(second_owner)
}

// Gathers the username-like and password controls that belong to the same
// form as `element` (or to the same document when it has no form owner) and
// runs the shared detection heuristic over them.
fn browser_login_fields_for_element(document &dom.Document, element &dom.Element) ?BrowserLoginCandidate {
	model := html.HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(element) })
	if model.type_state_ !in [.password, .text, .email, .telephone, .url, .search] {
		return none
	}
	form := browser_form_owner(element)
	mut fields := []passwordmanager.LoginField{}
	mut elements := []&dom.Element{}
	for input in css.query_selector_all(document.as_node(), 'input') {
		if !browser_same_login_owner(input, element) {
			continue
		}
		if input.is_actually_disabled() {
			continue
		}
		input_model := html.HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(input) })
		kind := match input_model.type_state_ {
			.password { passwordmanager.LoginFieldKind.password }
			.text, .email, .telephone, .url, .search { passwordmanager.LoginFieldKind.username }
			else { passwordmanager.LoginFieldKind.other }
		}
		if kind == .other {
			continue
		}
		fields << passwordmanager.LoginField{
			kind:         kind
			name:         input.get_attribute_value('name')
			value:        input_model.value()
			autocomplete: input.get_attribute_value('autocomplete')
		}
		elements << input
	}
	found := passwordmanager.detect_login_form(fields, false) or { return none }
	mut username := ?&dom.Element(none)
	mut username_value := ''
	if found.username_index >= 0 {
		username = ?&dom.Element(elements[found.username_index])
		username_value = fields[found.username_index].value
	}
	return BrowserLoginCandidate{
		form:           form
		username:       username
		password:       elements[found.password_index]
		username_value: username_value
		password_value: fields[found.password_index].value
	}
}

fn browser_login_candidates(document &dom.Document) []BrowserLoginCandidate {
	mut candidates := []BrowserLoginCandidate{}
	for input in css.query_selector_all(document.as_node(), 'input') {
		if input.get_attribute_value('type').to_lower() != 'password' {
			continue
		}
		if input.is_actually_disabled() {
			continue
		}
		candidate := browser_login_fields_for_element(document, input) or { continue }
		candidates << candidate
	}
	return candidates
}

fn (mut app BrowserApp) offer_password_save(origin string, username string, password string) {
	normalized := passwordmanager.normalize_origin(origin)
	// Opaque origins (about:blank, file, sandboxed documents) must not become
	// a shared credential bucket.
	if password == '' || !(normalized.starts_with('https://') || normalized.starts_with('http://')) {
		return
	}
	prompt := browserui.PasswordPrompt{
		token:    u64(time.sys_mono_now())
		origin:   origin
		username: username
		password: password
	}
	mut state := app.browser_ui()
	state.password_prompt = prompt
	state.version++
	request_browser_frame()
}

// A native GET form submission arrives as a navigation. Match the destination
// against a login form's action and the submitted password value so ordinary
// link clicks never prompt.
fn (mut app BrowserApp) capture_password_from_native_navigation(destination string) {
	if app.document == unsafe { nil } {
		return
	}
	parsed := app.document.encoding_parse_url(destination) or { return }
	query := parsed.query() or { '' }
	if query == '' {
		return
	}
	for candidate in browser_login_candidates(app.document) {
		if candidate.password_value == '' {
			continue
		}
		name := candidate.password.get_attribute_value('name')
		if name == '' || !query.contains('${name}=') {
			continue
		}
		if form_element := candidate.form {
			form := html.HTMLFormElementModel.create(unsafe { &dom.HTMLFormElement(form_element) })
			action := form.action_from_form_element(none)
			action_url := app.document.encoding_parse_url(action) or { continue }
			if action_url.origin().value != parsed.origin().value
				|| action_url.serialize_path() != parsed.serialize_path() {
				continue
			}
		}
		app.offer_password_save(app.document.origin().value, candidate.username_value, candidate.password_value)
		return
	}
}

// Scripted and compact submissions carry the entry list directly, so the
// submitted password can be matched even when the action is a POST.
fn capture_password_from_form_submission(document &dom.Document, submission html.FormSubmission) {
	if address_bar_owner.app == unsafe { nil } {
		return
	}
	mut app := address_bar_owner.app.active_browser_tab()
	if voidptr(app.document) != voidptr(document) {
		return
	}
	for candidate in browser_login_candidates(document) {
		if candidate.password_value == '' {
			continue
		}
		name := candidate.password.get_attribute_value('name')
		if name == '' {
			continue
		}
		for entry in submission.entries {
			if entry.name != name {
				continue
			}
			value := entry.value
			if value is string {
				if value == candidate.password_value {
					app.offer_password_save(document.origin().value, candidate.username_value, candidate.password_value)
					return
				}
			}
		}
	}
}

fn (app &BrowserApp) password_fill_target_fields() ?BrowserLoginCandidate {
	if app.document == unsafe { nil } {
		return none
	}
	state := app.browser_ui()
	if state.password_fill_document != app.document.unique_id() {
		return none
	}
	target := state.password_fill_target or { return none }
	return browser_login_fields_for_element(app.document, target)
}

fn (mut app BrowserApp) maybe_show_password_fill_prompt(x f32, y f32) {
	if browser_passwords().store.count() == 0 {
		return
	}
	if app.document == unsafe { nil } || y < app.page_top() {
		return
	}
	origin := app.document.origin().value
	credentials := browser_passwords().store.matching(origin)
	if credentials.len == 0 {
		return
	}
	element := app.element_at_window_point(x, y) or { return }
	candidate := browser_login_fields_for_element(app.document, element) or { return }
	token := u64(time.sys_mono_now())
	popup := password_fill_popup(credentials, app.page_top(), token)
	mut state := app.browser_ui()
	state.password_fill_target = ?&dom.Element(candidate.password)
	state.password_fill_document = app.document.unique_id()
	state.popup = popup
	state.version++
	app.refresh_browser_ui()
}

fn password_fill_popup(credentials []passwordmanager.Credential, top f64, token u64) browserui.Popup {
	mut rows := []browserui.MenuRow{}
	for index, credential in credentials {
		label := if credential.username == '' { 'Use saved password' } else { 'Use ${credential.username}' }
		rows << browserui.MenuRow{ id: 'password-fill-${index}', text: label }
	}
	rows << browserui.MenuRow{ id: 'password-generate-fill', text: 'Generate password' }
	return browserui.Popup{
		token: token
		x:     16
		y:     top + 16
		width: 280
		rows:  rows
	}
}

fn (mut app BrowserApp) complete_password_fill(id string) {
	if id == 'password-generate-fill' {
		app.fill_generated_password()
		return
	}
	app.fill_saved_password(id.all_after('password-fill-').int())
}

fn (mut app BrowserApp) fill_saved_password(index int) {
	fields := app.password_fill_target_fields() or { return }
	credentials := browser_passwords().store.matching(app.document.origin().value)
	credential := credentials[index] or { return }
	if username := fields.username {
		mut model := html.HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(username) })
		model.set_value(credential.username) or {}
	}
	mut model := html.HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(fields.password) })
	model.set_value(credential.password) or {}
}

fn (mut app BrowserApp) fill_generated_password() {
	fields := app.password_fill_target_fields() or { return }
	generated := passwordmanager.generate_password(passwordmanager.GeneratorOptions{}) or { return }
	mut model := html.HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(fields.password) })
	model.set_value(generated) or {}
}

fn (mut app BrowserApp) dismiss_password_prompt() {
	mut state := app.browser_ui()
	if state.password_prompt == none {
		return
	}
	state.password_prompt = none
	state.version++
	app.refresh_browser_ui()
}

fn (mut app BrowserApp) password_prompt_action(action string) {
	parts := action.split(':')
	if parts.len != 3 {
		return
	}
	prompt := app.browser_ui().password_prompt or { return }
	if parts[1].u64() != prompt.token {
		return
	}
	mut next := prompt
	mut close := false
	match parts[2] {
		'save' {
			mut passwords := browser_passwords()
			mut save_error := ''
			passwords.store.save(passwordmanager.Credential{
				origin:   prompt.origin
				username: prompt.username
				password: prompt.password
			}) or {
				save_error = err.msg()
			}
			next.message = if save_error == '' {
				'Saved for this session. ${passwordmanager.persistence_unavailable_message}'
			} else {
				save_error
			}
		}
		'generate' {
			next.password = passwordmanager.generate_password(passwordmanager.GeneratorOptions{}) or {
				return
			}
			next.generated = true
			next.message = ''
		}
		'dismiss' {
			close = true
		}
		else {
			return
		}
	}
	mut state := app.browser_ui()
	if close {
		state.password_prompt = none
	} else {
		state.password_prompt = next
	}
	state.version++
	app.refresh_browser_ui()
}
