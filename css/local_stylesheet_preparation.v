module css

import dom
import os
import platform

const serial_local_stylesheet_syntax = os.getenv('VOX_SERIAL_LOCAL_STYLESHEET_SYNTAX') == '1'

// The staging cache has one large-sheet slot. Pick one local response with
// earlier sheets to overlap, leaving the first sheet on the main thread.
fn local_stylesheet_candidate(sources []DocumentStyleSource) ?string {
	mut largest := ''
	for index, source in sources {
		if index == 0 { continue }
		key := source.cache_key
		text := key.css_text
		if text.len <= small_preloaded_stylesheet_source_bytes || text.len <= largest.len
			|| text.len > large_preloaded_stylesheet_source_bytes || !key.location.starts_with('file:') {
			continue
		}
		// The installer decodes UTF-16 responses before consulting staging.
		if (text[0] == 0xff && text[1] == 0xfe) || (text[0] == 0xfe && text[1] == 0xff) { continue }
		largest = text
	}
	if largest == '' { return none }
	return largest
}

fn local_stylesheet_needs_preparation(document &dom.Document, text string) bool {
	if !preloaded_stylesheet_syntax_eligible(text) || !platform.is_main_thread()
		|| stylesheet_rule_cache_.contains(text) { return false }
	if compiled_stylesheets_.directory != '' {
		key := compiled_stylesheet_key(text, compiled_stylesheets_.abi, document.font_rendering_policy().str())
		if key in compiled_stylesheets_.files || os.is_file(compiled_stylesheets_.path(key)) { return false }
	}
	return true
}

fn install_fallback_link_sheets(document &dom.Document, sources []DocumentStyleSource) []&CSSStyleSheet {
	$if macos && prealloc {
		if !serial_local_stylesheet_syntax && sources.len > 1 && document.url.scheme() == 'file' {
			if text := local_stylesheet_candidate(sources) {
				if local_stylesheet_needs_preparation(document, text) {
					// Only immutable syntax is prepared off-thread. Keep the
					// source alive until the worker finishes and always install
					// CSSOM objects in document order on the calling thread.
					worker := spawn prepare_preloaded_stylesheet_syntax(text, PreloadedStylesheetSyntaxOptions{})
					parsed := install_link_sheets_in_order(sources)
					worker.wait()
					return parsed
				}
			}
		}
	}
	return install_link_sheets_in_order(sources)
}

fn install_link_sheets_in_order(sources []DocumentStyleSource) []&CSSStyleSheet {
	mut parsed := []&CSSStyleSheet{cap: sources.len}
	for source in sources {
		sheet := install_link_style_sheet_with_base(unsafe { &dom.HTMLLinkElement(source.owner) },
			source.cache_key.css_text, source.cache_key.location, source.alternate, source.cache_key.response_url)
		parsed << sheet
	}
	return parsed
}
