module css

import dom
import platform

fn pending_font_style() &ComputedProperties {
	mut style := ComputedProperties.new()
	style.set_property_without_modifying_flags(.font_family, &dom.StyleValue{
		css_text: 'Pending'
	})
	style.set_property_without_modifying_flags(.font_size, &dom.StyleValue{
		css_text: '16px'
	})
	return style
}

fn test_pending_font_cascade_is_reused_for_unchanged_style() {
	mut computer := FontComputer.create()
	face := FontFaceObject.construct_impl('Pending',
		FontFaceSource.from_string('url("pending.ttf")'), FontFaceDescriptors{})
	computer.register_font_face(face)
	mut previous := pending_font_style()
	previous_list := previous.computed_font_list(computer)
	assert previous_list.pending_faces.len == 1
	mut next := pending_font_style()
	assert !previous_list.equals(next.computed_font_list(computer))
	document := dom.Document.create(dom.url_about_blank())
	element := document.create_element_ns(dom.namespace_html_uri, 'div')!
	abstract_element := dom.AbstractElement.new(element, none)
	invalidation := compute_required_invalidation(previous, next, computer, none, abstract_element)
	assert !invalidation.needs_relayout()
	assert voidptr(next.computed_font_list(computer)) == voidptr(previous_list)
	// The lower-level pending-cascade comparison keeps its upstream behavior.
	assert !previous_list.equals(previous_list)
}

fn test_font_cache_reuse_rejects_changed_inputs_and_environment() {
	mut computer := FontComputer.create()
	mut previous := pending_font_style()
	_ = previous.computed_font_list(computer)
	for property_id, text in {
		PropertyID.font_size:   '20px'
		.font_weight:           '700'
		.font_optical_sizing:   'none'
		.font_feature_settings: '"liga" 0'
		.font_variant_caps:     'small-caps'
		.font_kerning:          'none'
		.text_rendering:        'optimizeSpeed'
	} {
		mut changed := pending_font_style()
		changed.set_property_without_modifying_flags(property_id, &dom.StyleValue{
			css_text: text
		})
		assert !changed.reuse_unchanged_font_cache(previous, computer)
	}
	mut next := pending_font_style()
	computer.clear_computed_font_cache('Pending')
	assert !next.reuse_unchanged_font_cache(previous, computer)
	other_computer := FontComputer.create()
	assert !next.reuse_unchanged_font_cache(previous, other_computer)
}

fn test_font_feature_mutations_clear_the_cached_cascade() {
	computer := FontComputer.create()
	mut style := pending_font_style()
	for property_id in [PropertyID.font_optical_sizing, .font_feature_settings, .font_variant_caps,
		.font_variant_emoji, .font_kerning, .text_rendering] {
		_ = style.computed_font_list(computer)
		style.set_property_without_modifying_flags(property_id,
			&dom.StyleValue{
				css_text: 'normal'
			})
		assert style.cached_computed_font_list() == none
	}
}

fn test_unrelated_font_invalidation_preserves_live_cascade_inputs_across_style_copies() {
	mut computer := FontComputer.create()
	mut previous := pending_font_style()
	list := previous.computed_font_list(computer)
	generation := previous.cached_computed_font_list_generation_
	computer.did_load_font('Unrelated')
	assert computer.environment_generation() != generation
	assert computer.cached_cascade_is_current(list)
	mut next := pending_font_style()
	assert next.reuse_unchanged_font_cache(previous, computer)
	assert voidptr(next.computed_font_list(computer)) == voidptr(list)
	assert next.cached_computed_font_list_generation_ == computer.environment_generation()
	assert voidptr(previous.computed_font_list(computer)) == voidptr(list)
	assert previous.cached_computed_font_list_generation_ == computer.environment_generation()
}

fn test_expired_family_cascades_cannot_be_reused_after_their_cache_entry_is_removed() {
	mut computer := FontComputer.create()
	mut previous := pending_font_style()
	list := previous.computed_font_list(computer)
	computer.clear_computed_font_cache('Pending')
	assert !computer.cached_cascade_is_current(list)
	mut next := pending_font_style()
	assert !next.reuse_unchanged_font_cache(previous, computer)
	assert voidptr(previous.computed_font_list(computer)) != voidptr(list)
	assert computer.cached_cascade_is_current(previous.computed_font_list(computer))
}

fn test_unrelated_font_invalidation_reuses_the_cache_without_growing_its_owner() {
	mut computer := FontComputer.create()
	mut style := pending_font_style()
	list := style.computed_font_list(computer)
	mut arena := platform.new_arena('font invalidation test caller')
	defer { arena.release() }
	entry := arena.enter()
	before := arena.usage().used
	for _ in 0 .. 128 {
		computer.clear_computed_font_cache('Unrelated')
	}
	after := arena.usage().used
	arena.leave(entry)
	assert after == before
	assert computer.cached_cascade_is_current(list)
	assert voidptr(style.computed_font_list(computer)) == voidptr(list)
	computer.clear_computed_font_cache('pending')
	assert !computer.cached_cascade_is_current(list)
}

fn test_cascade_liveness_requires_its_original_font_computer_and_rendering_policy() {
	mut document := dom.Document.create(dom.url_about_blank())
	mut computer := FontComputer.create_for_document(document)
	mut style := pending_font_style()
	list := style.computed_font_list(computer)
	assert computer.cached_cascade_is_current(list)
	other := FontComputer.create()
	assert !other.cached_cascade_is_current(list)
	assert !computer.cached_cascade_is_current(FontCascadeList.create())
	document.set_font_rendering_policy(.chromium)
	assert !computer.cached_cascade_is_current(list)
	replacement := style.computed_font_list(computer)
	assert voidptr(replacement) != voidptr(list)
	assert computer.cached_cascade_is_current(replacement)
}

fn test_pending_face_completion_expires_only_cascades_that_selected_that_face() {
	mut computer := FontComputer.create()
	mut set := FontFaceSet.create_for_font_computer(computer)
	regular := FontFaceObject.construct_impl('Pending', FontFaceSource.from_string('url("regular.ttf")'), FontFaceDescriptors{ weight: '400' })
	mut bold := FontFaceObject.construct_impl('Pending', FontFaceSource.from_string('url("bold.ttf")'), FontFaceDescriptors{ weight: '700' })
	set.add(regular)!
	set.add(bold)!
	mut regular_style := pending_font_style()
	mut bold_style := pending_font_style()
	bold_style.set_property_without_modifying_flags(.font_weight, &dom.StyleValue{ css_text: '700' })
	regular_list := regular_style.computed_font_list(computer)
	bold_list := bold_style.computed_font_list(computer)
	assert regular_list.depends_on_pending_face(regular)
	assert bold_list.depends_on_pending_face(bold)
	bold.status_ = .loaded
	bold.parsed_font = &PlatformTypeface{ family_name: 'Pending', source_path: 'bold.ttf', weight_: 700 }
	computer.publish_loaded_font_face(bold)
	assert computer.cached_cascade_is_current(regular_list)
	assert !computer.cached_cascade_is_current(bold_list)
	assert voidptr(regular_style.computed_font_list(computer)) == voidptr(regular_list)
	assert voidptr(bold_style.computed_font_list(computer)) != voidptr(bold_list)
}

fn test_font_matching_keys_follow_full_descriptors_and_cssom_mutation() {
	sheet := parse_css_stylesheet_with_parser('@font-face { font-family: "Matching Fixture"; font-style: italic; font-weight: 200 800; font-stretch: 75%; src: url(a.woff2), url(b.woff); unicode-range: U+20-7E, U+400-4FF; }',
		'https://fonts.invalid/fixture.css')
	rule := sheet.css_rules().rules[0].font_face_rule_ref() or { panic('missing font face') }
	face := FontFaceObject.create_css_connected(rule)
	script_face := FontFaceObject.construct_impl('Script Matching Fixture',
		FontFaceSource.from_string('url("a.woff2")'), FontFaceDescriptors{ style: 'italic', weight: '550', stretch: '75%' })
	for candidate in [face, script_face] {
		key := candidate.matching_key()
		parsed := candidate.parsed_font_face()
		assert key.family_name == parsed.font_family()
		assert key.weight == (parsed.weight() or { FontWeightRange{} })
		assert key.slope == (parsed.slope() or { 0 })
		assert key.width == (parsed.width() or { 100 })
	}
	assert face.matching_key().weight == FontWeightRange{ min: 200, max: 800 }
	mut descriptors := unsafe { &CSSFontFaceDescriptors(rule.descriptors()) }
	descriptors.set_font_weight('510')!
	assert face.matching_key().weight == FontWeightRange{ min: 510, max: 510 }
	$if prealloc {
		// The reference path retains URL and Unicode range arrays on every call.
		before_full := platform.thread_arena_usage().used
		for _ in 0 .. 128 {
			parsed := face.parsed_font_face()
			assert parsed.sources().len == 2 && parsed.unicode_ranges().len == 2
		}
		before_keys := platform.thread_arena_usage().used
		for _ in 0 .. 128 {
			assert face.matching_key().family_name == 'Matching Fixture'
		}
		if !retain_full_font_face_keys {
			assert platform.thread_arena_usage().used - before_keys < (before_keys - before_full) / 2
		}
	}
}
