module layout

import css
import dom
import html

fn image_source_test_document() (&dom.Document, &dom.Element, &html.HTMLImageElementModel) {
	address := dom.URL{value: 'https://images.example/page/'}
	mut document := html.parse_navigation_document('<!doctype html><img id="photo" src="fallback.png" srcset="small.png 1x, large.png 2x" sizes="40px" width="40" height="30">', address, address.origin(), none) or { panic(err) }
	element := document.get_element_by_id('photo') or { panic('missing image') }
	model := html.html_image_element_model_for_dom_element(unsafe { &dom.HTMLImageElement(element) })
	return document, element, model
}

fn test_layout_image_source_uses_attributes_until_a_request_is_available() {
	document, element, model := image_source_test_document()
	defer { document.finalize() }
	mut request := model.current_request()
	request.set_current_url('https://images.example/selected.png')
	for state in [html.ImageRequestState.unavailable, .broken] {
		request.set_state(state)
		assert image_source_for_layout(element) == image_source_selected_from_attributes(element)
	}
	for state in [html.ImageRequestState.partially_available, .completely_available] {
		request.set_state(state)
		assert image_source_for_layout(element) == 'https://images.example/selected.png'
	}
}

fn test_layout_image_source_keeps_attribute_fallback_for_an_empty_available_request() {
	document, element, model := image_source_test_document()
	defer { document.finalize() }
	mut request := model.current_request()
	request.set_state(.completely_available)
	request.set_current_url('')
	assert image_source_for_layout(element) == image_source_selected_from_attributes(element)
}

fn test_layout_image_source_reads_live_request_and_attribute_replacements() {
	document, mut element, model := image_source_test_document()
	defer { document.finalize() }
	mut request := model.current_request()
	request.set_state(.completely_available)
	request.set_current_url('https://images.example/old.png')
	assert image_source_for_layout(element) == 'https://images.example/old.png'
	element.set_attribute_value('srcset', 'next.png 1x, next-large.png 2x')
	element.set_attribute_value('sizes', '120px')
	// A new candidate does not replace the currently available request early.
	assert image_source_for_layout(element) == 'https://images.example/old.png'
	request.set_current_url('https://images.example/next-large.png')
	gc_collect()
	assert image_source_for_layout(element) == 'https://images.example/next-large.png'
	request.set_state(.broken)
	assert image_source_for_layout(element) == image_source_selected_from_attributes(element)
}

fn image_source_test_pixels() html.DecodedImageData {
	return html.BitmapDecodedImageData.create([html.BitmapDecodedImageFrame{
		frame: dom.DecodedImageFrame_.create(&dom.Bitmap_{
			width: 8
			height: 6
			pitch: 32
			data: []u8{len: 8 * 6 * 4, init: 255}
		})
	}], 0, false)
}

fn test_image_constructor_and_relayout_keep_the_available_request_url_and_size() {
	document, element, mut model := image_source_test_document()
	defer { document.finalize() }
	model.set_fetch_hook(fn (_ dom.URL) !html.DecodedImageData { return image_source_test_pixels() })
	model.update_the_image_data(false, false)
	mut request := model.current_request()
	request.set_current_url('https://images.example/redirected.png')
	values := css.ComputedProperties.new()
	mut box := ImageBox.new(document, element, values)
	assert box.source() == 'https://images.example/redirected.png'
	assert box.natural_size().width or { CSSPixels.new(0) } == CSSPixels.new(8)
	request.set_current_url('https://images.example/replaced.png')
	box.reset_for_relayout()
	assert box.source() == 'https://images.example/replaced.png'
	assert box.natural_size().height or { CSSPixels.new(0) } == CSSPixels.new(6)
}

fn test_non_html_images_keep_attribute_source_selection() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	for name in ['image', 'img'] {
		mut element := document.create_element_ns('http://www.w3.org/2000/svg', name)!
		element.set_attribute_value('src', 'fallback.png')
		element.set_attribute_value('srcset', 'first.png 1x, second.png 2x')
		assert image_source_for_layout(element) == image_source_selected_from_attributes(element)
	}
}

fn test_image_layout_fallback_rechecks_attributes_scale_and_live_request() {
	document, mut element, model := image_source_test_document()
	defer { document.finalize() }
	old_scale := html.display_device_pixel_ratio()
	defer { html.set_display_device_pixel_ratio(old_scale) }
	html.set_display_device_pixel_ratio(1)
	mut request := model.current_request()
	request.set_state(.unavailable)
	element.set_attribute_value('srcset', 'small.png 40w, large.png 80w')
	mut box := ImageBox.new(document, element, css.ComputedProperties.new())
	assert box.source() == 'small.png'
	gc_collect()
	box.reset_for_relayout()
	assert box.source() == 'small.png'
	html.set_display_device_pixel_ratio(2)
	box.reset_for_relayout()
	assert box.source() == 'large.png'
	element.set_attribute_value('sizes', '20px')
	box.reset_for_relayout()
	assert box.source() == 'small.png'
	element.set_attribute_value('srcset', 'other.png 3x')
	html.set_display_device_pixel_ratio(1)
	box.reset_for_relayout()
	assert box.source() == 'fallback.png'
	element.set_attribute_value('src', 'changed.png')
	box.reset_for_relayout()
	assert box.source() == 'changed.png'
	mut current := model.current_request()
	current.set_current_url('https://images.example/live.png')
	current.set_state(.completely_available)
	box.reset_for_relayout()
	assert box.source() == 'https://images.example/live.png'
	current.set_state(.broken)
	box.reset_for_relayout()
	assert box.source() == 'changed.png'
	element.set_attribute_value('srcset', '')
	box.reset_for_relayout()
	assert box.source() == 'changed.png'
}

fn test_layout_image_model_reads_current_availability_and_dimensions() {
	document, element, model := image_source_test_document()
	defer { document.finalize() }
	mut request := model.current_request()
	request.set_state(.unavailable)
	assert available_html_image_natural_size(element) == none
	request.set_state(.partially_available)
	request.set_current_url('https://images.example/current.png')
	request.set_preferred_density_corrected_dimensions(html.ImageRequestFloatSize{width: 151, height: 97})
	first := available_html_image_natural_size(element)?
	assert first.width?.to_double() == 151
	assert first.height?.to_double() == 97
	assert first.aspect_ratio?.to_double() == 151.0 / 97.0
	request.set_state(.completely_available)
	request.set_preferred_density_corrected_dimensions(html.ImageRequestFloatSize{width: 40, height: 20})
	second := available_html_image_natural_size(element)?
	assert second.aspect_ratio?.to_double() == 2
	assert live_image_source_for_layout(element)? == 'https://images.example/current.png'
	request.set_state(.broken)
	assert available_html_image_natural_size(element) == none
	assert live_image_source_for_layout(element) == none
}
