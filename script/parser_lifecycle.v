module main

import browserextensions
import browserjs
import dom
import html
import platform

type BrowserParserRuntimeCreated = fn (&browserjs.Runtime)

// The parser owns script positions, scheduling and readiness. This adapter only
// supplies the document's runtime and resource service. It also installs on
// parsers created by document.open() and streamed child navigations.
@[heap]
struct BrowserParserScriptHost {
	document          &dom.Document
	engine            browserjs.Engine
	images            &BrowserImageRequestLoader
	scripts           &BrowserScriptRequestLoader
	media_loader      ?browserjs.MediaElementCreatedHook
	on_runtime_created ?BrowserParserRuntimeCreated
mut:
	site_native_warmup ?&browserjs.SiteNativeWarmup
	runtime           &browserjs.Runtime = unsafe { nil }
	initial_resources map[string]PreloadedResource
	stylesheet_links  ParserStylesheetLinkDiscovery
	svg_resources     map[string]PreloadedResource
	messages          []string
	initialized       bool
	initialization_attempted bool
	closed            bool
	parser_generation u64
	extension_scripts []browserextensions.Injection
}

fn install_browser_parser_script_host(document &dom.Document, engine browserjs.Engine,
	images &BrowserImageRequestLoader, scripts &BrowserScriptRequestLoader,
	resources map[string]PreloadedResource, media_loader ?browserjs.MediaElementCreatedHook,
	on_runtime_created ?BrowserParserRuntimeCreated) &BrowserParserScriptHost {
	mut allocations := document.enter_native_storage()
	defer { allocations.finish() }
	host := &BrowserParserScriptHost{
		document: document
		engine: engine
		images: images
		scripts: scripts
		initial_resources: resources.clone()
		media_loader: media_loader
		on_runtime_created: on_runtime_created
	}
	mut loader := unsafe { &BrowserScriptRequestLoader(scripts) }
	loader.parser_host = host
	html.install_document_fragment_parsing_hook(document)
	html.install_document_parser_creation_hook(document, voidptr(host), browser_parser_created)
	return host
}

fn browser_parser_created(target voidptr, parser &html.HTMLParser) {
	mut host := unsafe { &BrowserParserScriptHost(target) }
	host.parser_generation++
	if host.parser_generation > 1 { host.scripts.cancel_classic_script_preloads() }
	mut owner := unsafe { &html.HTMLParser(parser) }
	// SVG's translated element uses the synchronous fetch/execute interface.
	// HTML elements use the asynchronous, element-aware hooks below.
	owner.set_script_hooks(fn [host] (address dom.URL, _ html.ScriptElementType) !string {
		if resource := host.initial_resources[address.serialize()] {
			return filter_preloaded_resource(resource, host.document.url.serialize(), 'script')!.body
		}
		return fetch_text_resource_for_request(address.serialize(), '', host.document.url.serialize(), 'script')!
	}, fn [host] (kind html.ScriptElementType, source string, address dom.URL) ! {
		mut binding := unsafe { &BrowserParserScriptHost(host) }
		mut document := unsafe { &dom.Document(host.document) }
		previous := document.current_script()
		if kind == .module { document.set_current_script(none) }
		defer { document.set_current_script(previous) }
		binding.run_script(browserjs.ScriptSource{
			code: source
			url: address.serialize()
			source_type: if kind == .module { .module } else { .script }
		})!
	})
	owner.set_async_script_fetch_hook(host.scripts.parser_fetch_hook())
	owner.set_script_execute_hook_with_element(fn [host] (element &dom.HTMLScriptElement, kind html.ScriptElementType, source string, address dom.URL) ! {
		mut binding := unsafe { &BrowserParserScriptHost(host) }
		binding.execute(element, kind, source, address)!
	})
	owner.add_parsing_complete_callback(fn [host] () {
		mut binding := unsafe { &BrowserParserScriptHost(host) }
		binding.did_finish_parsing()
	})
	first_parser := host.parser_generation == 1
	if (first_parser && host.extension_scripts.len > 0) || host.site_native_warmup != none {
		owner.set_navigation_readiness_callback(fn [host, first_parser] (readiness dom.DocumentReadyState) {
			mut binding := unsafe { &BrowserParserScriptHost(host) }
			if first_parser {
				binding.run_browser_extensions(if readiness == .interactive { .document_end } else { .document_idle })
			}
			if readiness == .complete {
				if mut warmup := binding.site_native_warmup {
					// The compiler publishes from its worker. Native wake delivery
					// schedules the chrome update on the browser thread.
					warmup.start_after_load(fn () { C.native_wake_browser() })
				}
			}
		})
		if first_parser { host.run_browser_extensions(.document_start) }
	}
}

fn (mut host BrowserParserScriptHost) initialize() bool {
	if host.closed || host.document.has_been_destroyed() { return false }
	if host.initialization_attempted { return host.initialized }
	if !host.document.as_node().is_scripting_enabled() { return false }
	host.initialization_attempted = true
	host.runtime = create_browser_script_runtime(host.engine)
	mut runtime := host.runtime
	runtime.set_site_native_warmup(host.site_native_warmup)
	if callback := host.on_runtime_created { callback(host.runtime) }
	host.initialized = initialize_document_script_runtime(host.document, host.document.url.serialize(),
		[]browserjs.ScriptSource{}, host.runtime, browser_fetch_image_request, host.images.callback(),
		host.scripts, host.media_loader, mut host.messages)
	runtime.add_close_handler(fn [host] () {
		mut binding := unsafe { &BrowserParserScriptHost(host) }
		binding.closed = true
	})
	return host.initialized
}

// Creates the runtime that the parser's pending blocking script would create
// once its response arrives, with run_script()'s resource and stylesheet
// installation first. The parser stays at the same position until then, so
// the runtime observes the document that script will.
fn (mut host BrowserParserScriptHost) initialize_for_blocked_parser() bool {
	if host.initialization_attempted || host.closed || host.document.has_been_destroyed()
		|| !host.document.has_pending_parsing_blocking_script() {
		return false
	}
	// Script execution enters the document's storage; this runs from a frame.
	mut storage := host.document.native_storage()
	mut allocations := if storage != unsafe { nil } { storage.enter_nested() } else { platform.RetainedArenaScope{} }
	defer { allocations.finish() }
	install_parser_document_resources(host.document, host.images, host.media_loader)
	host.messages << host.stylesheet_links.install(host.document,
		host.document.base_url().serialize(), host.initial_resources)
	return host.initialize()
}

fn (mut host BrowserParserScriptHost) execute(script &dom.HTMLScriptElement,
	kind html.ScriptElementType, source string, address dom.URL) ! {
	element := unsafe { &dom.Element(script) }
	host.run_script(browserjs.ScriptSource{
		code: source
		starting_line: if element.has_attribute('src') { 1 } else { html.html_script_element_model_for_dom_element(script).source_line_number() }
		url: address.serialize()
		source_type: if kind == .module { .module } else { .script }
		element: element
		external_element: if element.has_attribute('src') { ?&dom.Element(element) } else { none }
	})!
}

fn (mut host BrowserParserScriptHost) run_script(source browserjs.ScriptSource) ! {
	install_parser_document_resources(host.document, host.images, host.media_loader)
	host.messages << host.stylesheet_links.install(host.document,
		host.document.base_url().serialize(), host.initial_resources)
	if !host.initialize() { return error('Document script runtime is unavailable') }
	if !compact_document_can_run_script(host.document) { return }
	if host.engine != .libjs { host.runtime.evaluate_host('__ladybirdRefreshNamedElements()')! }
	// The element model sets currentScript and restores it across nested writes.
	// Each evaluation flushes mutations before the parser consumes another token.
	host.execute_document_script(source) or {
		// HTML's element model consumes evaluation failures while dispatching
		// its error event. Retain the translated backend's diagnostic before
		// that boundary, just as the JSC backend reports through its console.
		if host.engine == .libjs {
			host.messages << 'JavaScript (LibJS): ${source.url}: ${err.msg()}'
		}
		return err
	}
	apply_old_reddit_listing_telemetry_policy(host.document, source, host.runtime) or {
		host.messages << 'Old Reddit telemetry policy: ${err.msg()}'
	}
	if host.engine != .libjs {
		flush_compact_dom_mutations(host.document, host.runtime)!
	}
	mut runtime := host.runtime
	runtime.mark_document_state_dirty()
	host.scripts.discover()
}

fn (mut host BrowserParserScriptHost) execute_document_script(source browserjs.ScriptSource) ! {
	if host.engine == .libjs && source.source_type == .script {
		if element := source.external_element {
			preloaded := host.scripts.take_preloaded_classic_syntax(source.url)
			if source.url == old_reddit_video_bundle && !element.has_attribute('integrity')
				&& !element.has_attribute('nonce') && host.document.policy_container().csp_list.len == 0
				&& old_reddit_video_bundle_matches(host.document.url.serialize(), source.url, source.code) {
				if syntax := preloaded {
					if syntax.defers_old_reddit_dash {
						if old_reddit_lazy_dash_diagnostics { eprintln('VOX_OLD_REDDIT_LAZY_DASH used worker syntax') }
						return host.runtime.run_preparsed_classic_document_script(browserjs.ScriptSource{
							...source
							code: syntax.parsed.source_text
						}, syntax.parsed)
					}
				}
				// The serialized bytecode key is based on the executed source.
				// Reuse the same source when the HTTP cache skips worker parsing.
				if deferred := defer_old_reddit_dash_entry(source.code) {
					if syntax := preloaded { syntax.parsed.release_syntax() }
					if old_reddit_lazy_dash_diagnostics { eprintln('VOX_OLD_REDDIT_LAZY_DASH used runtime source') }
					return host.runtime.run_document_scripts([browserjs.ScriptSource{...source, code: deferred}])
				}
			}
			if syntax := preloaded {
				if !syntax.defers_old_reddit_dash {
					return host.runtime.run_preparsed_classic_document_script(source, syntax.parsed)
				}
				syntax.parsed.release_syntax()
			}
		}
	}
	return host.runtime.run_document_scripts([source])
}

fn (mut host BrowserParserScriptHost) did_finish_parsing() {
	if host.closed || host.document.has_been_destroyed() { return }
	mut document := unsafe { &dom.Document(host.document) }
	document.obtain_supported_color_schemes()
	install_parser_document_resources(document, host.images, host.media_loader)
	// A resumed parser can discover links after the shell's first resource scan.
	// Install those before end-of-parsing tasks can publish document readiness.
	host.messages << host.stylesheet_links.install(document, document.base_url().serialize(),
		host.initial_resources)
	host.install_svg_use_resources()
	// Raw Window handlers need bindings before the parser queues readiness tasks,
	// even when the document contains no script element.
	if document_has_window_event_handlers(document) || browser_adblock_requires_runtime(document) {
		host.initialize()
	}
	if host.initialized {
		if host.engine != .libjs {
			host.runtime.evaluate_host('__ladybirdRefreshNamedElements()') or {
				host.messages << 'JavaScript named elements: ${err.msg()}'
			}
		}
		host.scripts.discover()
		mut runtime := host.runtime
		runtime.mark_document_state_dirty()
	}
	if document.has_page() { start_browser_child_navigations(document, host.engine, mut host.messages) }
	host.scripts.finish_parsing()
	host.initial_resources = map[string]PreloadedResource{}
	document.request_frame()
}

fn (mut host BrowserParserScriptHost) flush(mut messages []string) ?string {
	messages << host.messages
	host.messages = []string{}
	if !host.initialized || host.closed { return none }
	if host.engine == .libjs {
		mut runtime := host.runtime
		messages << runtime.take_libjs_messages()
		return none
	}
	commit := commit_compact_dom_task(host.document, host.runtime, mut messages) or {
		messages << 'JavaScript parser state: ${err.msg()}'
		return none
	}
	return commit.navigation
}
