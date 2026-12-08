module main

import browserjs
import css
import dom
import html
import os

const retain_parser_image_discovery = os.getenv('VOX_RETAIN_PARSER_IMAGE_DISCOVERY') == '1'

fn install_inserted_parser_image(image &dom.HTMLImageElement, images &BrowserImageRequestLoader) {
	element := unsafe { &dom.Element(image) }
	source := (element.get_attribute('src') or { return }).trim_space()
	// Start simple HTTP images on insertion. Leave responsive sources, lazy
	// requests, and detached or shadow trees to their existing owners.
	if images.cancelled || images.document.has_been_destroyed()
		|| voidptr(element.as_node().root()) != voidptr(images.document.as_node())
		|| !images.document.is_fully_active()
		|| element.has_attribute('srcset') || element.has_attribute('crossorigin')
		|| (element.get_attribute('loading') or { '' }).to_lower() == 'lazy'
		|| (!source.starts_with('https://') && !source.starts_with('http://') && !source.starts_with('//')) {
		return
	}
	if parent := element.as_node().parent_element() {
		if parent.is_html_element() && parent.local_name() == 'picture' { return }
	}
	install_parser_image(element, images)
}

fn install_parser_image(element &dom.Element, images &BrowserImageRequestLoader) {
	mut model := html.html_image_element_model_for_dom_element(unsafe { &dom.HTMLImageElement(element) })
	// Preserve existing ImageHost hooks and requests from earlier stages.
	if model.has_fetch_hook() { return }
	model.set_model_async_fetch_hook(images.static_callback())
	if element.has_attribute('src') || element.has_attribute('srcset') {
		model.update_the_image_data(false, false)
	}
}

// A blocking script can suspend the parser before the shell's first resource
// scan. Attach clients to newly parsed owners before scripts and readiness,
// including when a failed script never created a JavaScript runtime.
fn install_parser_document_resources(document &dom.Document, images &BrowserImageRequestLoader,
	media_loader ?browserjs.MediaElementCreatedHook) {
	if document.has_been_destroyed() || images.cancelled
		|| voidptr(images.document) != voidptr(document) { return }
	mut allocations := document.enter_native_storage()
	defer { allocations.finish() }
	install_browser_input_image_fetch_hooks(document)
	for element in css.query_selector_all(document.as_node(), 'img') {
		if !element.is_html_element() { continue }
		install_parser_image(element, images)
	}
	install_object_image_fetch_hooks(document)
	install_video_poster_fetch_hooks(document)
	if callback := media_loader {
		for element in css.query_selector_all(document.as_node(), 'audio,video') {
			if element.is_html_element() { callback(element) }
		}
	}
}
