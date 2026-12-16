module browsertabs

pub fn (mut session Session) set_pinned(id string, pinned bool) ! {
	fd := session.lock()!
	defer { C.vox_tabs_unlock(fd) }
	mut state := session.load()!
	index := tab_index(state.tabs, id)
	if index < 0 { return }
	state.tabs[index].pinned = pinned
	session.save(state)!
	session.remember(state)
}
