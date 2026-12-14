module css

import dom
import os
import platform

const serial_small_local_sheets = os.getenv('VOX_SERIAL_SMALL_LOCAL_SHEETS') == '1'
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
					parsed := install_link_sheets_in_order(document, sources)
					worker.wait()
					return parsed
				}
			}
		}
	}
	return install_link_sheets_in_order(document, sources)
}

// Feed at most four small sheets ahead of CSSOM installation. The worker
// borrows only immutable response strings. It never reads links or document
// state. Every completion also covers an unsuccessful staging attempt, in
// which case the ordinary parser handles the sheet on the calling thread.
fn prepare_small_local_sheets(jobs chan string, ready chan bool) {
	for {
		text := <-jobs or { break }
		prepare_preloaded_stylesheet_syntax(text, prefer_worker_selectors: true)
		ready <- true
	}
}

fn small_local_sheet_indices(document &dom.Document, sources []DocumentStyleSource) []int {
	mut indices := []int{}
	for index, source in sources {
		text := source.cache_key.css_text
		if index == 0 || text.len < stylesheet_syntax_minimum_bytes
			|| text.len > small_preloaded_stylesheet_source_bytes
			|| !source.cache_key.location.starts_with('file:')
			|| (text[0] == 0xff && text[1] == 0xfe) || (text[0] == 0xfe && text[1] == 0xff) {
			continue
		}
		if local_stylesheet_needs_preparation(document, text) {
			indices << index
		}
	}
	return indices
}

fn install_link_sheets_in_order(document &dom.Document, sources []DocumentStyleSource) []&CSSStyleSheet {
	$if macos && prealloc {
		if !serial_local_stylesheet_syntax && !serial_small_local_sheets
			&& sources.len >= local_sheet_read_threshold && platform.is_main_thread() {
			if document.url.scheme() == 'file' {
				indices := small_local_sheet_indices(document, sources)
				if indices.len >= 8 {
					return install_with_small_sheet_worker(sources, indices)
				}
			}
		}
	}
	mut parsed := []&CSSStyleSheet{cap: sources.len}
	for source in sources {
		parsed << install_one_link_sheet(source)
	}
	return parsed
}

fn install_with_small_sheet_worker(sources []DocumentStyleSource, indices []int) []&CSSStyleSheet {
	window := 4
	jobs := chan string{cap: window}
	ready := chan bool{cap: window}
	worker := spawn prepare_small_local_sheets(jobs, ready)
	defer {
		jobs.close()
		worker.wait()
		ready.close()
	}
	mut parsed := []&CSSStyleSheet{cap: sources.len}
	mut sent := 0
	mut consumed := 0
	for index, source in sources {
		for sent < indices.len && sent - consumed < window {
			jobs <- sources[indices[sent]].cache_key.css_text
			sent++
		}
		if consumed < indices.len && indices[consumed] == index {
			_ := <-ready
			consumed++
		}
		parsed << install_one_link_sheet(source)
	}
	return parsed
}

fn install_one_link_sheet(source DocumentStyleSource) &CSSStyleSheet {
	return install_link_style_sheet_with_base(unsafe { &dom.HTMLLinkElement(source.owner) },
		source.cache_key.css_text, source.cache_key.location, source.alternate, source.cache_key.response_url)
}
