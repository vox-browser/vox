module main

import browserjs
import os

// Parse the JavaScriptCore host bootstrap while the main thread starts AppKit
// (VOX_RETAIN_COLD_JAVASCRIPT_BOOTSTRAP=1 parses it on first use instead).
const retain_cold_javascript_bootstrap = os.getenv('VOX_RETAIN_COLD_JAVASCRIPT_BOOTSTRAP') != ''

// The first document runtime evaluates the bootstrap factory and calls it.
// Its 547 KB source is the same in every launch, and JavaScriptCore caches
// parsed programs and compiled function bodies per agent group. Create this
// thread's group now, as that runtime would, and let a worker fill its cache
// in a scratch realm while NSApplication waits for system services. The
// worker never enters the DOM or a host binding; the main thread later
// reuses its results under JavaScriptCore's API lock.
fn start_javascript_bootstrap_warmup() {
	if retain_cold_javascript_bootstrap { return }
	group := browserjs.retain_agent_group()
	if group == unsafe { nil } { return }
	spawn warm_javascript_bootstrap(group)
}

fn warm_javascript_bootstrap(group voidptr) {
	browserjs.warm_agent_group(group, javascript_bootstrap())
}

// A one-shot document capture has no interactive window launch to hide the
// cost of a scratch realm. Parse once in the document realm and use a single
// marker for the short-lived VM. Leave caller-supplied GC settings intact.
fn configure_capture_javascript_startup(document_only bool, retain_warmup bool) bool {
	if !document_only || retain_warmup { return false }
	os.setenv('JSC_numberOfGCMarkers', '1', false)
	return true
}
