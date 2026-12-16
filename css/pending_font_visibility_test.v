module css

fn test_pending_visibility_probe_preserves_loading_and_live_display_periods() {
	mut face := FontFaceObject.construct_impl('Pending', FontFaceSource.from_string('url(waiting.woff)'),
		FontFaceDescriptors{display: 'block', unicode_range: 'U+0041'})
	mut cascade := FontCascadeList.create()
	cascade.add_pending_face(face)
	assert cascade.fallback_visibility_without_loading(`A`, 0) == none
	assert !(cascade.fallback_visibility_without_loading(`B`, 0) or { panic('unrelated range') })
	assert face.status() == .unloaded
	assert face.font_download_timer_start_ns_ == none

	face.status_ = .loading
	face.set_font_display_time_for_testing(0)
	assert cascade.fallback_visibility_without_loading(`A`, 0) == none
	assert cascade.fallback_is_invisible_for_code_point_through(`A`, 0)
	assert cascade.fallback_visibility_without_loading(`A`, 0) or { panic('active block') }
	assert face.rendered_invisible_fallback_
	face.set_font_display_time_for_testing(3000)
	assert !(cascade.fallback_visibility_without_loading(`A`, 0) or { panic('active swap') })

	// A newly attached loader can still need its first document load delay.
	face.font_loader_ = &FontLoader{urls: [URL.from_url('https://example.com/waiting.woff')]}
	assert cascade.fallback_visibility_without_loading(`A`, 0) == none
}

fn test_pending_visibility_probe_does_not_skip_an_unrequested_second_face() {
	mut failed := FontFaceObject.construct_impl('First', FontFaceSource.from_string('url(first.woff)'), FontFaceDescriptors{})
	failed.status_ = .error
	second := FontFaceObject.construct_impl('Second', FontFaceSource.from_string('url(second.woff)'), FontFaceDescriptors{})
	mut cascade := FontCascadeList.create()
	cascade.add_pending_face(failed)
	cascade.add_pending_face(second)
	assert cascade.fallback_visibility_without_loading(`A`, 0) == none
	assert second.status() == .unloaded
	assert second.font_download_timer_start_ns_ == none
}
