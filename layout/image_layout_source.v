@[has_globals]
module layout

import dom
import html
import os
import platform

const retain_image_attribute_source_parse = os.getenv('VOX_RETAIN_IMAGE_ATTRIBUTE_SOURCE_PARSE') != ''
const image_layout_source_diagnostics = os.getenv('VOX_IMAGE_LAYOUT_SOURCE_DIAGNOSTICS') != ''

const repeat_layout_image_model = os.getenv('VOX_REPEAT_LAYOUT_IMAGE_MODEL') == '1'
const trace_layout_image_model = os.getenv('VOX_TRACE_LAYOUT_IMAGE_MODEL') == '1'

__global image_layout_source_reported_document dom.UniqueNodeID

// A decoded request already owns the selected URL. Parsing srcset first only
// computes a fallback which the constructor and relayout immediately replace.
// Read the live request each time; pending/failed requests keep attribute-based
// selection and a replacement request is observed without a retained cache.
fn image_source_for_layout(element &dom.Element) string {
	fallback := if retain_image_attribute_source_parse { image_source_selected_from_attributes(element) } else { '' }
	if source := live_image_source_for_layout(element) { return source }
	return if retain_image_attribute_source_parse { fallback } else { image_source_selected_from_attributes(element) }
}

fn live_image_source_for_layout(element &dom.Element) ?string {
	if element.as_node().is_html_image_element() {
		image := unsafe { &dom.HTMLImageElement(element) }
		model := html.html_image_element_model_for_dom_element(image)
		if model.is_image_available() {
			source := if repeat_layout_image_model {
				html.html_image_element_current_src(image)
			} else {
				if trace_layout_image_model { eprintln('Vox shared image model: source') }
				model.current_src()
			}
			if source != '' {
				if !retain_image_attribute_source_parse && image_layout_source_diagnostics {
					document := element.document()
					identity := document.as_node().unique_id()
					if image_layout_source_reported_document != identity {
						image_layout_source_reported_document = identity
						eprintln('Vox image source: used live available request before attribute parsing; document=${document.url.serialize()}')
					}
				}
				return source
			}
		}
	} else if element.is_html_element() && element.local_name() == 'object' {
		model := html.html_object_element_model_for_dom_element(unsafe { &dom.HTMLObjectElement(element) })
		if model.is_image_available() { return model.data() }
	}
	return none
}

const reparse_layout_srcset = os.getenv('VOX_REPARSE_LAYOUT_SRCSET') == '1'

// Only the raw fallback URL is reusable. Request availability, base URL,
// decoded dimensions and SVG content are still read on every relayout.
struct LayoutImageSelection {
	source string
	srcset string
	sizes string
	scale f64
	url string
}

fn (mut box ImageBox) select_layout_source(element &dom.Element) string {
	if reparse_layout_srcset || retain_image_attribute_source_parse {
		return image_source_for_layout(element)
	}
	if source := live_image_source_for_layout(element) { return source }
	source := element.get_attribute_value('src')
	srcset := element.get_attribute_value('srcset')
	if srcset == '' { return source }
	sizes := element.get_attribute_value('sizes')
	scale := html.display_device_pixel_ratio()
	previous := &box.attribute_selection_
	if previous.scale == scale && previous.source == source && previous.srcset == srcset
		&& previous.sizes == sizes {
		if image_layout_source_diagnostics { eprintln('Vox image source: reused srcset selection') }
		return previous.url
	}
	// The candidate list is temporary. Only the selected URL and immutable
	// DOM attribute strings need to survive the parse.
	scratch := platform.begin_thread_scratch('layout srcset selection')
	defer { scratch.finish() }
	selected := select_attribute_image_url(source, srcset, sizes, scale)
	scratch.leave()
	mut retained := platform.enter_retained_allocations()
	defer { retained.finish() }
	box.attribute_selection_ = LayoutImageSelection{source, srcset, sizes, scale, selected.clone()}
	return box.attribute_selection_.url
}

fn image_source_selected_from_attributes(element &dom.Element) string {
	source := element.get_attribute_value('src')
	srcset := element.get_attribute_value('srcset')
	if srcset == '' { return source }
	return select_attribute_image_url(source, srcset, element.get_attribute_value('sizes'),
		html.display_device_pixel_ratio())
}

fn select_attribute_image_url(source string, srcset string, raw_sizes string, scale f64) string {
	sizes := raw_sizes.trim_space().to_lower()
	source_size := if sizes.ends_with('px') { sizes[..sizes.len - 2].f64() } else { 100.0 }
	source_set := html.create_source_set(source, srcset, source_size)
	if source_set.is_empty() { return source }
	return source_set.select_an_image_source(scale).source.url
}
