module main

import platform

const tab_hibernation_timeout_ns = i64(30) * 60 * 1_000_000_000

// A snapshot belongs to the document's process. Never send markup, history
// or form values through the group metadata file. Scripts restart on wake.
struct HibernatedTab {
	session DetachedTabSession
	title   string
}

fn (app &BrowserApp) is_browser_tab_hibernated(index int) bool {
	if app.process_tabs() { return app.tabs.session.is_hibernated(index) }
	return app.tabs != unsafe { nil } && index >= 0 && index < app.tabs.pages.len
		&& app.tabs.pages[index].sleeping != none
}

fn (mut tab BrowserApp) discard_background_document() bool {
	if tab.sleeping != none || tab.document == unsafe { nil } || tab.navigation_work_depth > 0
		|| tab.browser_document_loading() || tab.pending_navigation != none
		|| tab.pending_page_preload != none || tab.pending_native_navigation != none
		|| tab.navigation_results.len > 0
		|| tab.youtube != none || tab.markup == '' || platform.arena_entered() {
		return false
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	snapshot := tab.detached_tab_session()
	// Form strings and the document URL can point into the retiring arena.
	mut forms := []DetachedTabFormValue{cap: snapshot.forms.len}
	for form in snapshot.forms {
		forms << DetachedTabFormValue{ ...form, tag: form.tag.clone(), id: form.id.clone(), value: form.value.clone() }
	}
	tab.sleeping = HibernatedTab{
		title: tab.browser_tab_title().clone()
		session: DetachedTabSession{
			...snapshot
			url: snapshot.url.clone()
			markup: snapshot.markup.clone()
			content_type: snapshot.content_type.clone()
			forms: forms
		}
	}
	tab.tabs.hibernation_version++
	tab.stop_browser_tab_loading_animation()
	tab.NavigationController.cancel_pending_navigation()
	tab.clear_back_forward_cache()
	mut owner := tab.document_session()
	owner.retire()
	tab.DocumentSessionRef = new_document_session()
	tab.resource_cache = map[string]PreloadedResource{}
	tab.deferred_navigation_input = none
	tab.deferred_page_input = []DeferredPageInput{}
	tab.frame_aligned_wheel = none
	tab.pointer_clicks = BrowserPointerClicks{}
	request_browser_frame()
	return true
}

fn (mut tab BrowserApp) wake_document() bool {
	record := tab.sleeping or { return false }
	tab.sleeping = none
	tab.tabs.hibernation_version++
	tab.hidden_since = 0
	// Preserve response policy, including CSP, on the reconstructed page.
	saved := record.session
	entry := if saved.history_index >= 0 && saved.history_index < saved.history.len {
		saved.history[saved.history_index]
	} else { HistoryEntry{} }
	tab.install_loaded_page(LoadedPage{
		url: saved.url
		markup: saved.markup
		content_type: saved.content_type
		response_headers: entry.response_headers
		response_status: entry.response_status
	}, false)
	tab.history = saved.history.clone()
	tab.history_index = saved.history_index
	tab.restore_tab_controls(saved)
	request_browser_frame()
	return true
}

fn (mut app BrowserApp) hibernate_browser_tab(index int) bool {
	if app.tabs == unsafe { nil } || app.browser_tabs_busy() || index < 0
		|| index >= app.browser_tab_count() || index == app.browser_selected_tab()
		|| app.is_browser_tab_hibernated(index) { return false }
	if app.process_tabs() {
		app.tabs.session.hibernate(index) or { return false }
		return app.tabs.session.is_hibernated(index)
	}
	mut tab := app.tabs.pages[index]
	for pending in app.tabs.pending_detaches {
		if voidptr(tab) == voidptr(pending.page) { return false }
	}
	return tab.discard_background_document()
}

fn (mut app BrowserApp) auto_hibernate_browser_tabs_at(now i64) {
	if app.process_tabs() || app.tabs == unsafe { nil } || app.browser_tabs_busy() { return }
	for index, tab in app.tabs.pages {
		if index != app.tabs.selected && tab.hidden_since > 0 && tab.sleeping == none
			&& now - tab.hidden_since >= tab_hibernation_timeout_ns {
			app.hibernate_browser_tab(index)
		}
	}
}
