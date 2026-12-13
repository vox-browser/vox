module page

pub fn (client &PageClient) prefers_reduced_motion() bool {
	client.resolve_media_preferences()
	return client.preferred_motion_ == 'reduce'
}

// Reading the system accessibility settings costs a preferences daemon round
// trip, about 3.5M instructions at launch; most pages never ask for them.
pub fn (mut p Page) defer_media_preferences(reader fn () (bool, bool)) {
	p.client_.media_preferences_reader_ = reader
}

fn (client &PageClient) resolve_media_preferences() {
	reader := client.media_preferences_reader_ or { return }
	mut mutable := unsafe { &PageClient(client) }
	mutable.media_preferences_reader_ = none
	// As set_prefers_reduced_motion() and set_prefers_reduced_transparency()
	// applied them at startup: only an enabled setting changes the defaults.
	reduce_motion, reduce_transparency := reader()
	if reduce_motion { mutable.preferred_motion_ = 'reduce' }
	if reduce_transparency { mutable.prefers_reduced_transparency_ = true }
}

pub fn (p &Page) prefers_reduced_motion() bool {
	return p.client_.prefers_reduced_motion()
}

pub fn (mut p Page) set_prefers_reduced_motion(reduce bool) {
	if p.prefers_reduced_motion() == reduce { return }
	p.client_.preferred_motion_ = if reduce { 'reduce' } else { 'no-preference' }
	p.invalidate_style_for_preference_change()
}

fn page_prefers_reduced_motion_callback(target voidptr) bool {
	model := unsafe { &Page(target) }
	return model.prefers_reduced_motion()
}

pub fn (client &PageClient) prefers_reduced_transparency() bool {
	client.resolve_media_preferences()
	return client.prefers_reduced_transparency_
}

pub fn (p &Page) prefers_reduced_transparency() bool {
	return p.client_.prefers_reduced_transparency()
}

pub fn (mut p Page) set_prefers_reduced_transparency(reduce bool) {
	if p.client_.prefers_reduced_transparency() == reduce { return }
	p.client_.prefers_reduced_transparency_ = reduce
	p.invalidate_style_for_preference_change()
}

fn page_prefers_reduced_transparency_callback(target voidptr) bool {
	model := unsafe { &Page(target) }
	return model.prefers_reduced_transparency()
}
