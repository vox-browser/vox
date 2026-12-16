module browsertabs

fn test_pinned_tabs_survive_poll_rejoin_and_detach() {
	mut session := create(Frame{})!
	defer { session.leave() or {} }
	original := session.id.clone()
	session.set_pinned(original, true)!
	session.poll('Pinned tab', 'https://example.test', '', true)!
	assert session.state.tabs[0].pinned
	// A process that joins the group reads the pin from the session record.
	mut reader := join(session.folder, original)!
	assert reader.state.tabs[0].pinned
	// An unknown tab is ignored instead of creating a record.
	session.set_pinned('closed-tab', false)!
	assert session.state.tabs[0].pinned
	mut detached := session.detach_self(Frame{})!
	defer { detached.leave() or {} }
	assert detached.state.tabs[0].pinned
	detached.set_pinned(detached.id, false)!
	assert !detached.state.tabs[0].pinned
}
