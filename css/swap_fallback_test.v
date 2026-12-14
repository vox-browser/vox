module css

import dom

fn test_last_swap_failure_retires_cache_without_marking_unchanged_styles() {
	$if !macos { return }
	for variant in ['visible', 'hidden', 'pending', 'overlap', 'no-family'] {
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
			display: if variant == 'hidden' { 'block' } else { 'swap' }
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
		face.finish_loading_from_typeface(unsafe { nil })
		assert face.status() == .error
		assert !computer.cached_cascade_is_current(original)
		assert root.has_pending_font_input_update() == (variant != 'visible'), variant
		replacement := style.computed_font_list(computer)
		assert !replacement.depends_on_pending_face(face)
		if variant == 'visible' {
			assert original.keeps_font_geometry(replacement)
		}
	}
}
