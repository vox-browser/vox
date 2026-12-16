module html

import dom
import os
import time

// Same-binary control: take rendering opportunities while the parser runs its
// deferred scripts.
const render_during_deferred_scripts = os.getenv('VOX_RENDER_DURING_DEFERRED_SCRIPTS') != ''
const defer_from_first_render = os.getenv('VOX_DEFER_FROM_FIRST_RENDER') != '0'
const trace_deferred_render = os.getenv('VOX_TRACE_DEFERRED_RENDER') == '1'
// Rendering resumes after this long even while the deferred scripts progress.
const deferred_script_rendering_limit_ns = u64(1_000_000_000)

// The end of parsing runs the deferred scripts in order as each becomes ready.
// Chromium has fetched and linked their module graphs by then and runs them
// back to back, so no rendering update (and no animation frame callback)
// falls between them. Vox evaluates a module graph through promises and took
// rendering opportunities between its deferred scripts: on the archived
// github.com/vlang/v page an animation frame let the lazy custom element
// loader start the page's React partials before the last deferred script
// started the code view, whose hydration then failed (React #418) and was
// rendered again on the client in about half of the loads.
//
// Skip a document's rendering update while its deferred scripts can make
// progress: a module graph evaluation is in flight or the next script is
// ready to run. A script still being fetched leaves rendering on, as an idle
// main thread would.
pub fn document_runs_deferred_scripts(document &dom.Document) bool {
	if render_during_deferred_scripts || !document.has_html_parser_end_state() { return false }
	mut state := unsafe { &HTMLParserEndState(document.html_parser_end_state()) }
	if state.phase_ != .waiting_for_deferred_scripts { return false }
	if document.pending_module_readiness_scripts == 0 {
		script := document.first_script_to_execute_when_parsing_has_finished() or { return false }
		if !html_script_element_is_ready_to_be_parser_executed(script)
			|| document.has_a_style_sheet_that_is_blocking_scripts() { return false }
	}
	return state.defer_rendering_at(time.sys_mono_now())
}

// Time spent rendering normally while waiting for a fetch does not consume
// the suppression budget. Never renew it between scripts or across stalls.
fn (mut state HTMLParserEndState) defer_rendering_at(now u64) bool {
	if state.first_deferred_render_ns == none { state.first_deferred_render_ns = now }
	start := if defer_from_first_render { state.first_deferred_render_ns or { now } }
		else { state.started_ns }
	deferred := now - start <= deferred_script_rendering_limit_ns
	if trace_deferred_render {
		eprintln('VOX_DEFERRED_RENDER elapsed=${now - state.started_ns} budget_elapsed=${now - start} deferred=${deferred}')
	}
	return deferred
}

// Readiness can make progress in the event loop without fetching another
// script or a blocking sheet. A listener can still demand synchronous layout.
pub fn document_can_dispatch_dom_content_loaded(document &dom.Document) bool {
	if !document.has_html_parser_end_state() || document.has_claimed_dom_content_loaded()
		|| document.has_been_destroyed() || document.pending_module_readiness_scripts > 0
		|| document.has_a_style_sheet_that_is_blocking_scripts()
		|| document.first_script_to_execute_when_parsing_has_finished() != none {
		return false
	}
	state := unsafe { &HTMLParserEndState(document.html_parser_end_state()) }
	return state.phase_ != .completed
		&& state.document_stream_generation == document.html_parser_stream_generation()
}
