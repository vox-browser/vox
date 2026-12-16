module main

import css
import dom
import html
import os
import math

const repeat_device_layout_scan = os.getenv('VOX_REPEAT_DEVICE_LAYOUT_SCAN') == '1'
const trace_device_layout_scan = os.getenv('VOX_TRACE_DEVICE_LAYOUT_SCAN') == '1'

fn browser_document_supports_device_layout(document &dom.Document) bool {
	reuse := !repeat_device_layout_scan && document.device_layout_candidates_absent()
	if trace_device_layout_scan { eprintln('VOX_DEVICE_LAYOUT_SCAN reused=${reuse}') }
	if reuse { return true }
	mut saw_candidate := false
	root := document.as_node()
	mut current := root.first_child()
	mut hidden_by_element := map[u64]bool{}
	for {
		node := current or { break }
		if element := node.as_element() {
			svg_user_space := !retain_css_layout_for_svg && element.is_svg_element()
				&& element.local_name() != 'foreignObject'
			if (!element.is_html_element() && !svg_user_space)
				|| element.local_name() in ['iframe', 'object', 'embed', 'canvas', 'video', 'audio',
				'foreignObject'] {
				saw_candidate = true
				// display:none subtrees consume no layout coordinates. In particular,
				// cosmetic filtering of an ad frame must not reduce the precision
				// of text elsewhere in the document. Resolve current ancestor styles
				// just as the preload planner does, including live display changes.
				if !preload_element_has_no_display_box(element, mut hidden_by_element)
					&& !invisible_replaced_embedding(element) {
					if retain_css_layout_for_svg && element.is_svg_element() {
						report_archived_svg_layout(document)
					}
					return false
				}
			}
		}
		current = node.next_in_pre_order(root)
	}
	if !saw_candidate && !repeat_device_layout_scan {
		mut owner := unsafe { &dom.Document(document) }
		owner.note_no_device_layout_candidates()
	}
	return true
}

// A replaced embedding whose own used visibility is hidden paints neither its
// box nor its content and takes no pointer input; nothing it would draw needs
// CSS-pixel coordinates. Cloudflare's JavaScript Detections add such a 1x1
// iframe to 4chan for up to ten seconds, which otherwise dropped the whole
// catalog to CSS-pixel layout on a Retina display.
fn invisible_replaced_embedding(element &dom.Element) bool {
	if !element.is_html_element()
		|| element.local_name() !in ['iframe', 'object', 'embed', 'canvas', 'video', 'audio'] {
		return false
	}
	return css.up_to_date_computed_properties_for_element(element).visibility() != .visible
}

fn browser_capture_render_device_ratio() f64 {
	ratio := os.getenv('VOX_CAPTURE_RENDER_DEVICE_PIXEL_RATIO').f64()
	return if ratio > 0 && !math.is_inf(ratio, 0) && !math.is_nan(ratio) { ratio } else { 0.0 }
}

// Emulated captures can retain the presenting screen's finer layout/font
// grid while encoding one PNG pixel per CSS pixel. Media-query DPR is separate.
fn browser_layout_coordinate_scale(document &dom.Document) f64 {
	$if macos {
		// SVG descendants retain user units inside their scaled viewport.
		// Embedded documents, foreignObject and MathML retain CSS-pixel layout.
		override := browser_capture_render_device_ratio()
		ratio := if override > 0 { override } else { C.native_display_device_pixel_ratio() }
		return browser_layout_scale_for_ratio(document, ratio)
	}
	return 1
}

fn browser_layout_scale_for_ratio(document &dom.Document, ratio f64) f64 {
	// At 1x both coordinate systems are identical. Querying embedded content
	// here would force a style pass before linked stylesheets are installed.
	if ratio == 1 { return 1 }
	return if browser_document_supports_device_layout(document) { ratio } else { 1.0 }
}

fn (mut app BrowserApp) sync_layout_coordinate_scale() {
	if app.document == unsafe { nil } || app.layout_tree_only { return }
	app.document.set_display_device_pixel_ratio(html.display_device_pixel_ratio())
	app.document.set_rendering_device_pixel_ratio(browser_capture_render_device_ratio())
	app.document.set_layout_coordinate_scale(browser_layout_coordinate_scale(app.document))
}
