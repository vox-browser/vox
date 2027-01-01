module main

import platform
import dom
import encoding
import html
import highresolutiontime
import mimesniff
import processmetrics
import adblock
import fetch
import http
import os

// BrowsingContext.cpp::determine_the_origin and navigation document creation.
// Compact top-level navigation has no inherited creation sandbox flags.
$if test {
	fn parse_browser_navigation_document(markup string, document_url dom.URL, initiator_origin ?dom.Origin) &dom.Document {
		return parse_browser_navigation_document_with_previous(markup, document_url, initiator_origin,
			none)
	}
}

// Top-level literal HTML launches use about:srcdoc without a creator document;
// supply a fresh opaque origin so html.determine_the_origin() keeps its spec
// assertion for iframe srcdoc navigations while CLI HTML launches succeed.
fn browser_navigation_origin(document_url dom.URL, initiator_origin ?dom.Origin) dom.Origin {
	source_origin := if initiator_origin == none && html.url_matches_about_srcdoc(document_url) {
		?dom.Origin(dom.origin_create_opaque())
	} else {
		initiator_origin
	}
	return html.determine_the_origin(document_url, html.SandboxingFlagSet{}, source_origin)
}

// The source navigation reuse decision requires the actual prior Document,
// independently of the initiator origin used by determine_the_origin().
fn parse_browser_navigation_document_with_previous(markup string, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document) &dom.Document {
	origin := browser_navigation_origin(document_url, initiator_origin)
	mut document := create_browser_navigation_document(document_url, origin, previous, none) or {
		panic(err)
	}
	document.set_document_type(.html)
	document.set_allow_declarative_shadow_roots(true)
	html.parse_html_from_a_string(document, markup)
	return document
}

// Document.cpp: responses made outside Fetch use their real monotonic creation
// time. The compact loader has no Fetch timing object; do not fabricate one.
$if test {
	fn parse_browser_navigation_document_with_response_time(markup string, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, response_time_ns i64) &dom.Document {
		return parse_browser_navigation_document_with_optional_page_and_response_time(markup,
			document_url, initiator_origin, previous, none, response_time_ns)
	}
}

$if test {
	fn parse_browser_navigation_document_for_page_with_response_time(markup string, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, page &dom.Page, response_time_ns i64) &dom.Document {
		return parse_browser_navigation_document_with_optional_page_and_response_time(markup,
			document_url, initiator_origin, previous, page, response_time_ns)
	}
}

fn create_browser_navigation_document(document_url dom.URL, origin dom.Origin, previous ?&dom.Document, page ?&dom.Page) !&dom.Document {
	mut document := if owner := page {
		html.create_navigation_document_for_page(document_url, origin, previous, owner)!
	} else {
		html.create_navigation_document(document_url, origin, previous)!
	}
	// Install the embedder's font policies before parsing resolves any styles.
	// An explicit canonical test font selects LibWeb's fixture metrics.
	install_browser_document_font_policies(mut document)
	document.set_display_device_pixel_ratio(html.display_device_pixel_ratio())
	install_browser_document_cookie_client(mut document)
	return document
}

fn parse_browser_navigation_document_with_optional_page_and_response_time(markup string, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, page ?&dom.Page, response_time_ns i64) &dom.Document {
	return parse_browser_navigation_document_with_scripting(markup, document_url, initiator_origin,
		previous, page, response_time_ns, true)
}

fn parse_browser_navigation_document_with_scripting(markup string, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, page ?&dom.Page, response_time_ns i64, scripting_enabled bool) &dom.Document {
	return parse_browser_navigation_document_input(markup, none, document_url, initiator_origin,
		previous, page, response_time_ns, scripting_enabled)
}

// HTTP bodies are bytes, unlike the Unicode input accepted by the string
// parsing entry points above. Use the translated HTML encoding sniffing rules
// before the tokenizer consumes them: a BOM wins over the transport charset,
// which wins over a meta declaration.
const disable_navigation_utf8_decoder = os.getenv('VOX_DISABLE_NAVIGATION_UTF8_DECODER') != ''

fn decode_browser_navigation_response(body string, content_type string) (string, string) {
	mut workspace := platform.begin_thread_scratch('navigation text decoding')
	// Sniffing and whole-response decoding only read the immutable response.
	bytes := unsafe { body.str.vbytes(body.len) }
	mut transport_encoding := if mime := mimesniff.MimeType.parse(content_type) {
		if charset := mime.parameters()['charset'] { encoding.get_an_encoding(charset) } else { none }
	} else {
		none
	}
	if mime := mimesniff.MimeType.parse(content_type) {
		if mime.is_xml() {
			// XML defaults to UTF-8 and has its own declaration. HTML meta
			// charset sniffing must not reinterpret an XML response.
			if transport_encoding == none {
				transport_encoding = browser_xml_declaration_encoding(body) or { 'UTF-8' }
			}
		}
	}
	encoding_name := html.run_html_encoding_sniffing_algorithm(bytes, transport_encoding)
	markup := if !disable_navigation_utf8_decoder && encoding_name == 'UTF-8' {
		// HTML input is a UTF-8 V string. The Web API's TextDecoder also
		// constructs UTF-16 for its JavaScript result before projecting back.
		encoding.decode_source_utf8_whole_to_utf8(bytes, true, false) or { panic(err) }
	} else {
		decoder := encoding.TextDecoder.construct(encoding_name, encoding.TextDecoderOptions{}) or {
			panic(err)
		}
		decoder.decode(bytes, encoding.TextDecodeOptions{}) or { panic(err) }
	}
	workspace.leave()
	owned_markup := markup.clone()
	owned_encoding := encoding_name.clone()
	workspace.finish()
	return owned_markup, owned_encoding
}

fn loaded_browser_navigation_input(loaded LoadedPage) (string, ?string) {
	if loaded.javascript_url_source != none { return loaded.markup, ?string('UTF-8') }
	// Local files arrive as bytes. Decode a marked file once, leaving unmarked
	// files and Unicode string inputs on their existing paths.
	if loaded.url.starts_with('file:') {
		bytes := unsafe { loaded.markup.str.vbytes(loaded.markup.len) }
		if label := encoding.bom_sniff(bytes) {
			decoder := encoding.TextDecoder.construct(label, encoding.TextDecoderOptions{}) or {
				panic(err)
			}
			markup := decoder.decode(bytes, encoding.TextDecodeOptions{}) or { panic(err) }
			return markup, ?string(label)
		}
	}
	if loaded.url.starts_with('http://') || loaded.url.starts_with('https://') {
		markup, encoding_name := decode_browser_navigation_response(loaded.markup,
			loaded.content_type)
		return markup, ?string(encoding_name)
	}
	return loaded.markup, none
}

fn parse_loaded_browser_navigation_document(loaded LoadedPage, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, page ?&dom.Page, scripting_enabled bool) &dom.Document {
	load_instruction_stage := processmetrics.begin_instruction_stage('navigation_html_parsing')
	defer { load_instruction_stage.finish() }
	// The parser retains its own source in the document arena. Keep the decoded
	// response alive only until that publication, while constructing reusable
	// Document/Window identity in the caller's ordinary allocation owner.
	workspace := platform.begin_thread_scratch('navigation decoded input')
	markup, encoding_name := loaded_browser_navigation_input(loaded)
	workspace.leave()
	document := parse_browser_navigation_document_input_with_response(markup, encoding_name, document_url,
		initiator_origin, previous, page, loaded.monotonic_response_time_ns, scripting_enabled,
		loaded.javascript_url_source, loaded.response_headers, loaded.response_status, loaded.content_type)
	workspace.finish()
	return document
}

fn parse_browser_navigation_document_input(markup string, document_encoding ?string, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, page ?&dom.Page, response_time_ns i64, scripting_enabled bool) &dom.Document {
	return parse_browser_navigation_document_input_with_source(markup, document_encoding, document_url,
		initiator_origin, previous, page, response_time_ns, scripting_enabled, none)
}

// Navigation installs document-owned clients before consuming parser input.
struct PreparedBrowserNavigationDocument {
	document &dom.Document
	markup string
}

const disable_local_html_arena_reserve = os.getenv('VOX_LOCAL_HTML_ARENA_RESERVE') == '0'
const trace_local_html_arena_reserve = os.getenv('VOX_TRACE_LOCAL_HTML_ARENA_RESERVE') == '1'
const disable_old_reddit_native_arena_reserve = os.getenv('VOX_OLD_REDDIT_NATIVE_ARENA_RESERVE') == '0'
const old_reddit_native_arena_reserve = i64(32) * 1024 * 1024

@[params]
struct LoadedBrowserNavigationOptions {
	explicit_libjs bool
}

fn prepare_loaded_browser_navigation_document(loaded LoadedPage, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, page ?&dom.Page, scripting_enabled bool, options LoadedBrowserNavigationOptions) PreparedBrowserNavigationDocument {
	markup, encoding_name := loaded_browser_navigation_input(loaded)
	// Initial allocation on a scripted listing is mostly retained DOM and
	// style data. Its bounded prefix can use the ordinary document arena.
	reserve := if !disable_old_reddit_native_arena_reserve && scripting_enabled && options.explicit_libjs
		&& document_url.scheme() == 'https' && document_url.serialized_host() == 'old.reddit.com'
		&& loaded.content_type.all_before(';').trim_space().to_lower() == 'text/html' {
		old_reddit_native_arena_reserve
	} else if !scripting_enabled && !disable_local_html_arena_reserve && platform.js_heap_enabled()
		&& document_url.scheme() == 'file'
		&& loaded.content_type.all_before(';').trim_space().to_lower() == 'text/html' {
		platform.static_document_arena_reserve(markup_start_tag_count(markup), scripting_enabled)
	} else { i64(0) }
	document := create_browser_navigation_document_input_with_response(encoding_name, document_url,
		initiator_origin, previous, page, loaded.monotonic_response_time_ns, scripting_enabled,
		loaded.javascript_url_source, loaded.response_headers, loaded.response_status, loaded.content_type, reserve)
	if trace_local_html_arena_reserve && reserve > 0 && !scripting_enabled
		&& document.native_storage() != unsafe { nil } {
		eprintln('Vox local HTML arena: prefix=${reserve} collected=${platform.js_heap_routes(document.native_storage().arena)}')
	}
	return PreparedBrowserNavigationDocument{ document: document, markup: markup }
}

fn parse_prepared_browser_navigation_document(input PreparedBrowserNavigationDocument) {
	mut allocations := input.document.enter_native_storage()
	defer { allocations.finish() }
	if input.document.is_xml_document() {
		parse_browser_navigation_xml_document(input.document, input.markup)
	} else {
		html.parse_html_from_a_string(input.document, input.markup)
	}
}

fn parse_browser_navigation_document_input_with_source(markup string, document_encoding ?string, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, page ?&dom.Page, response_time_ns i64, scripting_enabled bool, javascript_url_source ?&dom.Document) &dom.Document {
	return parse_browser_navigation_document_input_with_response(markup, document_encoding, document_url,
		initiator_origin, previous, page, response_time_ns, scripting_enabled, javascript_url_source,
		[]adblock.ResponseHeader{}, 0, 'text/html')
}

fn parse_browser_navigation_document_input_with_response(markup string, document_encoding ?string, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, page ?&dom.Page, response_time_ns i64, scripting_enabled bool, javascript_url_source ?&dom.Document, response_headers []adblock.ResponseHeader, response_status u16, content_type string) &dom.Document {
	document := create_browser_navigation_document_input_with_response(document_encoding, document_url,
		initiator_origin, previous, page, response_time_ns, scripting_enabled, javascript_url_source,
		response_headers, response_status, content_type, 0)
	parse_prepared_browser_navigation_document(PreparedBrowserNavigationDocument{
		document: document
		markup: markup
	})
	return document
}

fn create_browser_navigation_document_input_with_source(document_encoding ?string, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, page ?&dom.Page, response_time_ns i64, scripting_enabled bool, javascript_url_source ?&dom.Document) &dom.Document {
	return create_browser_navigation_document_input_with_response(document_encoding, document_url,
		initiator_origin, previous, page, response_time_ns, scripting_enabled, javascript_url_source,
		[]adblock.ResponseHeader{}, 0, 'text/html', 0)
}

fn create_browser_navigation_document_input_with_response(document_encoding ?string, document_url dom.URL, initiator_origin ?dom.Origin, previous ?&dom.Document, page ?&dom.Page, response_time_ns i64, scripting_enabled bool, javascript_url_source ?&dom.Document, response_headers []adblock.ResponseHeader, response_status u16, content_type string, reserve i64) &dom.Document {
	phase_mark := platform.arena_phase_begin()
	defer {
		platform.arena_phase_end('html_parse', phase_mark)
	}
	origin := browser_navigation_origin(document_url, initiator_origin)
	mut document := create_browser_navigation_document(document_url, origin, previous, page) or {
		panic(err)
	}
	// Construct context/realm identity before entering the payload arena. These
	// objects can be reused by a later navigation.
	document.enable_native_storage_with_reserve(reserve)
	mut allocations := document.enter_native_storage()
	defer { allocations.finish() }
	if source := javascript_url_source {
		// Policy containers preserve source identities across javascript: URL
		// replacement. Share their allocation lifetime until the last document
		// or retained rendering consumer releases the aliased payloads.
		mut source_storage := source.native_storage()
		mut destination_storage := document.native_storage()
		if source_storage != unsafe { nil } && destination_storage != unsafe { nil } {
			destination_storage.share_lifetime(source_storage)
		}
		document.set_origin(source.origin())
		policy := source.policy_container().clone()
		document.set_policy_container(&policy)
		document.set_active_sandboxing_flag_bits(source.active_sandboxing_flag_bits())
		document.set_opener_policy(source.opener_policy())
	}
	if encoding_name := document_encoding {
		document.set_encoding(encoding_name.clone())
	}
	document.set_scripting_enabled_by_embedder(scripting_enabled)
	settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
	if javascript_url_source == none && response_headers.len > 0 {
		mut response := fetch.Response.create()
		response.url_list = [document_url]
		response.status = if response_status == 0 { 200 } else { response_status }
		for header in response_headers { response.header_list.append(http.Header{name: header.name, value: header.value}) }
		document.set_policy_container(html.create_a_policy_container_from_a_fetch_response(response, settings))
	}
	document.load_timing_info.navigation_start_time = highresolutiontime.coarsen_time(f64(response_time_ns) / 1.0e6,
		settings.cross_origin_isolated_capability() == .yes)
	// This constructor bypasses create_and_initialize(), which normally starts
	// navigation readiness. Parser-time scripts must observe the loading state.
	document.update_readiness(.loading)
	response_mime := mimesniff.MimeType.parse(content_type)
	is_xml := if mime := response_mime { mime.is_xml() } else { false }
	document.set_document_type(if is_xml { .xml } else { .html })
	if is_xml {
		document.set_content_type((response_mime or { panic('missing XML MIME') }).essence())
	}
	document.set_allow_declarative_shadow_roots(!is_xml)
	// Direct navigation bypasses history traversal. Complete activation here
	// so observers see the next deactivation when this document is replaced.
	document.make_active()
	// Grant script readiness before parser-inserted import maps run.
	document.set_ready_to_run_scripts()
	return document
}
