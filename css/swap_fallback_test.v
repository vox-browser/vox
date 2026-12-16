module css

import dom

fn test_last_swap_failure_retires_cache_without_marking_unchanged_styles() {
	$if !macos { return }
	for variant in ['visible', 'exhausted', 'hidden', 'pending', 'overlap', 'no-family'] {
		mut document := dom.Document.create(dom.url_about_blank())
		defer { document.finalize() }
		document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
		document.set_navigable(&dom.Navigable{active_document_: document})
		mut root := document.create_element('html')!
		mut node := unsafe { &dom.Node(document) }
		node.append_child(root.as_node())!
		mut computer := css_style_computer_for(document).font_computer()
		mut set := FontFaceSet.create_for_font_computer(computer)
		mut face := FontFaceObject.construct_impl_for_font_computer(computer, 'SwapTest',
			FontFaceSource.from_string('url(missing.woff2)'), FontFaceDescriptors{
			weight: '400'
			display: if variant in ['exhausted', 'hidden'] { 'block' } else { 'swap' }
		})
		set.add(face)!
		if variant in ['pending', 'overlap'] {
			other := FontFaceObject.construct_impl_for_font_computer(computer,
				if variant == 'pending' { 'Secondary' } else { 'SwapTest' },
				FontFaceSource.from_string('url(other.woff2)'), FontFaceDescriptors{weight: '350 500'})
			set.add(other)!
		}
		face.set_font_display_time_for_testing(0)
		assert face.begin_url_load()
		face.no_loadable_source_ = variant == 'exhausted'
		set.set_is_pending_on_the_environment(true)
		family := if variant == 'no-family' { 'SwapTest' } else { 'SwapTest, Secondary, Arial' }
		root.set_attribute_value('style', 'font:400 16px/20px ${family}')
		document.update_style()
		bridge := root.el_computed_properties()?
		mut style := computed_properties_from_dom(bridge)?
		original := style.computed_font_list(computer)
		assert original.depends_on_pending_face(face), variant
		assert original.font_for_code_point_for_shaping(`A`).is_invisible == (variant == 'hidden')
		assert !root.has_pending_font_input_update()
		generation := computer.environment_generation()
		face.finish_loading_from_typeface(unsafe { nil })
		assert face.status() == .error
		assert !computer.cached_cascade_is_current(original)
		assert root.has_pending_font_input_update() == (variant !in ['visible', 'exhausted']), variant
		assert computer.exhausted_face_preserved_geometry_since(generation) == (variant == 'exhausted')
		assert !computer.exhausted_face_preserved_geometry_since(generation - 1)
		replacement := style.computed_font_list(computer)
		assert !replacement.depends_on_pending_face(face)
		if variant in ['visible', 'exhausted'] {
			assert original.keeps_font_geometry(replacement)
			computer.clear_computed_font_cache('SwapTest')
			assert !computer.exhausted_face_preserved_geometry_since(generation)
		}
	}
}

fn test_adjacent_swap_faces_preserve_visible_fallback_until_secondary_succeeds() {
	$if !macos { return }
	for variant in ['failure', 'success', 'partial', 'reverse', 'reverse-success'] {
		success := variant in ['success', 'reverse-success']
		mut document := dom.Document.create(dom.url_about_blank())
		defer { document.finalize() }
		document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
		document.set_navigable(&dom.Navigable{active_document_: document})
		mut root := document.create_element('html')!
		mut node := unsafe { &dom.Node(document) }
		node.append_child(root.as_node())!
		mut computer := css_style_computer_for(document).font_computer()
		mut set := FontFaceSet.create_for_font_computer(computer)
		mut first := FontFaceObject.construct_impl_for_font_computer(computer, 'PrimarySwap',
			FontFaceSource.from_string('url(first.woff2)'), FontFaceDescriptors{display: 'swap'})
		mut second := FontFaceObject.construct_impl_for_font_computer(computer, 'SecondarySwap',
			FontFaceSource.from_string('url(second.woff2)'), FontFaceDescriptors{
			display: 'swap'
			unicode_range: if variant == 'partial' { 'U+41' } else { 'U+0-10FFFF' }
		})
		set.add(first)!
		set.add(second)!
		assert first.begin_url_load()
		set.set_is_pending_on_the_environment(true)
		weight := if variant.starts_with('reverse') { '500' } else { '400' }
		root.set_attribute_value('style', 'font:${weight} 16px/20px PrimarySwap, SecondarySwap, Arial')
		document.update_style()
		bridge := root.el_computed_properties()?
		mut style := computed_properties_from_dom(bridge)?
		list := style.computed_font_list(computer)
		assert !list.font_for_code_point_for_shaping(`A`).is_invisible
		assert second.status() == .unloaded
		if variant.starts_with('reverse') {
			assert second.begin_url_load()
			second.finish_loading_from_typeface(unsafe { nil })
			assert computer.cached_cascade_is_current(list)
			assert !root.has_pending_font_input_update()
			if success {
				typeface := platform_load_font_from_url_boundary('file:///System/Library/Fonts/Supplemental/Arial.ttf', 'PrimarySwap')
				assert typeface != unsafe { nil }
				first.finish_loading_from_typeface(typeface)
			} else {
				first.finish_loading_from_typeface(unsafe { nil })
			}
			assert !computer.cached_cascade_is_current(list)
			assert root.has_pending_font_input_update() == success
			continue
		}
		// The missing local resource fails synchronously. Hold a separate
		// request open to check publication after a later successful load.
		if success { assert second.begin_url_load() }
		first.finish_loading_from_typeface(unsafe { nil })
		if variant == 'partial' {
			assert !computer.cached_cascade_is_current(list)
			assert root.has_pending_font_input_update()
			continue
		}
		if success {
			assert second.status() == .loading
			assert computer.cached_cascade_is_current(list)
			assert !root.has_pending_font_input_update()
			typeface := platform_load_font_from_url_boundary('file:///System/Library/Fonts/Supplemental/Arial.ttf', 'SecondarySwap')
			assert typeface != unsafe { nil }
			second.finish_loading_from_typeface(typeface)
		} else {
			assert second.status() == .error
		}
		assert !computer.cached_cascade_is_current(list)
		assert root.has_pending_font_input_update() == success
	}
}
