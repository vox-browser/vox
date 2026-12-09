// Lays out an HTML file (style sheets inlined) at 1024x768 the way
// benchmark_layout_passes.v does and prints its recorded display list. Compare
// the output of two builds, or of one build with and without a same-binary
// control, to check that a layout change paints the same.
//   dump_display_list page.html [document-url]
module main

import css
import dom
import html
import layout
import os

fn main() {
	markup := os.read_file(os.args[1]) or { panic(err) }
	document_url := if os.args.len > 2 { os.args[2] } else { 'https://example.com/' }
	mut document := html.parse_document_with_url(markup, dom.URL{ value: document_url })
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{ active_document_: document })
	document.set_navigable(&dom.Navigable{ active_document_: document })
	document.set_viewport_rect(dom.Rect{ width: 1024, height: 768 })
	layout.enable_native_paint_tree_storage(document)
	layout.install_document_layout_hook(document)
	mut computer := css.css_style_computer_for(document)
	computer.set_animation_time_ms(0)
	document.update_layout(.debugging)
	list := document.record_display_list() or { panic('no display list') }
	println(list.dump())
}
