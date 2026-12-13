module main

import html
import net
import os
import page
import time

fn test_tokenized_navigation_preloads_match_full_discovery_with_raw_text_and_url_entities() {
	for markup in [
		'<html><head><title>&lt;img src="fake.png"></title><link rel="stylesheet" href="/x.css?a&amp;b"><script src="/x.js"></script></head><body><table><tr><td><img src="/p.png"><script src="/late.js">let s="<img src=\'hidden.png\'>";</script></td></tr></table></body></html>',
		'<html><head><style>i:before{content:"<script src=bad.js>"}</style><link rel="preload" as="style" type="text/css; charset=utf-8" href="/x.css"><link rel="stylesheet" href="/x.css"></head><body><textarea><img src="fake.png"></textarea><img src="/x.css"><script src="/x.css"></script><script src="/right.js" type="APPLICATION/JAVASCRIPT"></script><script src="/data.json" type="application/json"></script></body></html>',
		'<html><head><base href="https://preload.test/root/page"><meta http-equiv="Content-Type" content="text/html; charset=UTF-8"><link rel="stylesheet" href="page.css"></head><body></body></html>',
		'<html><head><link rel="stylesheet" href="persistent.css"><link rel="stylesheet" title="A &amp; B" href="first.css"><script src="x.js"></script><link rel="stylesheet" title="A & B" href="second.css"></head><body></body></html>',
		'<html><head><link data-preview="&quot;<link href=wrong.css>" rel="stylesheet" href="right.css"></head><body><img data-template=\'&lt;img src="wrong.png"&gt;\' src="real.png?a&amp;b"></body></html>',
	] {
		loaded := LoadedPage{url:'https://preload.test/root/page', markup:markup, content_type:'text/html;charset=utf-8'}
		found := tokenized_navigation_preloads(loaded) or { panic('eligible preload input rejected') }
		document := parse_page_preload_document(loaded, true)
		base := document.base_url().serialize()
		assert found.urls == document_preload_resource_urls(document, base)
		full_types := document_preload_resource_types(document, base)
		for address in found.urls { assert (found.types[address] or { 'image' }) == (full_types[address] or { 'image' }) }
		stylesheets := tokenized_navigation_preloads(loaded, stylesheets_only: true) or { panic('eligible stylesheet input rejected') }
		assert stylesheets.urls == found.urls.filter(full_types[it] == 'stylesheet')
		assert stylesheets.types.values().all(it == 'stylesheet')
		retire_native_preload_document(document)
	}
}

// Template contents are inert, noscript is raw text with scripting enabled,
// and select/SVG/MathML contents tokenize as data. Discovery follows them as
// the parser does and agrees with the full document classifier.
fn test_tokenized_navigation_preloads_follow_template_noscript_select_and_foreign_content() {
	if retain_tokenized_preload_context_rejections { return }
	for markup in [
		'<html><head><noscript><link rel="stylesheet" href="hidden.css"></noscript><link rel="stylesheet" href="/a.css"></head><body><img src="/b.png"></body></html>',
		'<html><head></head><body><template><img src="hidden.png"><link rel="stylesheet" href="t.css"><style><img src="raw.png"></style><template><img src="nested.png"></template></template><img src="/after.png"></body></html>',
		'<html><head></head><body><svg width="1" height="1"><symbol id="i"><path d="M0 0"/></symbol><use href="#i"/><svg/></svg><svg/><math><mrow></mrow></math><img src="/after.png"></body></html>',
		'<html><head></head><body><select><option value="1" selected>One</option><optgroup label="g"><option>Two</option></optgroup><hr></select><script src="/late.js"></script><img src="/after.png"></body></html>',
	] {
		loaded := LoadedPage{url:'https://preload.test/root/page', markup:markup, content_type:'text/html;charset=utf-8'}
		found := tokenized_navigation_preloads(loaded) or { panic('eligible preload input rejected: ${markup}') }
		document := parse_page_preload_document(loaded, true)
		base := document.base_url().serialize()
		assert found.urls == document_preload_resource_urls(document, base), markup
		full_types := document_preload_resource_types(document, base)
		for address in found.urls { assert (found.types[address] or { 'image' }) == (full_types[address] or { 'image' }) }
		assert found.cosmetic_tokens == browser_adblock_tokens(document), markup
		retire_native_preload_document(document)
	}
}

// The archived ChatGPT homepage has a noscript stylesheet, inline SVG icons,
// a select and templates. Its tokenized discovery equals the full parser's.
fn test_tokenized_navigation_preloads_match_full_discovery_on_the_archived_chatgpt_page() {
	if retain_tokenized_preload_context_rejections { return }
	// Only the frozen page is tracked. Also exercise the original response
	// on machines with the full network archive.
	assert_archived_chatgpt_preloads($embed_file('@VMODROOT/Tests/Browser/Brave/archives/chatgpt-home-20261104-v2/capture-watchdog/frozen-diagnostic.html').to_string())
	body := os.join_path(@VMODROOT, 'Tests/Browser/Brave/archives/chatgpt-home-20261104-v2/archive/bodies/446498cdb6bca7b8d06c58bb9245168b5790315ca9ff69f64cf1318491092808')
	if os.is_file(body) {
		assert_archived_chatgpt_preloads(os.read_file(body)!)
	}
}

fn assert_archived_chatgpt_preloads(markup string) {
	loaded := LoadedPage{url:'https://chatgpt.com/', markup:markup, content_type:'text/html; charset=utf-8'}
	found := tokenized_navigation_preloads(loaded) or { panic('archived ChatGPT page rejected') }
	document := parse_page_preload_document(loaded, true)
	base := document.base_url().serialize()
	assert found.urls == document_preload_resource_urls(document, base)
	full_types := document_preload_resource_types(document, base)
	for address in found.urls { assert (found.types[address] or { 'image' }) == (full_types[address] or { 'image' }) }
	retire_native_preload_document(document)
}

fn test_tokenized_navigation_preloads_keep_sensitive_contexts_on_the_full_parser() {
	for content in [
		'<base href="/other/">', '<svg><image href="graphic.svg"/></svg>',
		'<select><img src="ignored.png"></select>', '<meta http-equiv="default-style" content="Other">',
		'<svg><style>b{}</style></svg>', '<svg><foreignObject><p>html</p></foreignObject></svg>',
		'<svg><![CDATA[<img src="hidden.png">]]></svg>', '<svg><p>breaks out</p></svg>',
		'<svg></p></svg>', '<math><mi>x</mi></math>', '<select><input></select>',
		'<svg><template></template></svg>',
		'<meta http-equiv="content-type" content="text/html; charset=windows-1252">',
		'<link rel="stylesheet" title="Set" href="set.css"><link rel="stylesheet" title="set" href="other.css">',
		'<link rel="stylesheet" type="application/json" href="unused.css">',
		'<link rel="alternate stylesheet" href="unused.css">', '<link rel="stylesheet" disabled href="unused.css">',
		'<style title="Set">b{color:red}</style>',
		'<img data-template="&quot;<img src=wrong.png>" DATA-TEMPLATE="duplicate" src="photo.png">',
	] {
		markup := '<html><head><link rel="stylesheet" href="early.css"></head><body>${content}</body></html>'
		assert collect_tokenized_navigation_preloads(markup, 'https://preload.test/', 'UTF-8') == none
		assert collect_tokenized_navigation_preloads(markup, 'https://preload.test/', 'UTF-8', stylesheets_only: true) == none
	}
	assert collect_tokenized_navigation_preloads('<link rel="stylesheet" href="fragment.css">', 'https://preload.test/', 'UTF-8') == none
	assert collect_tokenized_navigation_preloads('<html><head><meta http-equiv="content-type" content="text/html; charset=UTF-8"></head><body></body></html>', 'https://preload.test/', 'windows-1252') == none
}

fn test_tokenized_navigation_preloads_preserve_group_priority_and_image_limit() {
	mut content := '<html><head></head><body><img src="shared"><img src="late.png"><script src="shared"></script><link rel="stylesheet" href="shared">'
	for index in 0 .. max_preloaded_resources + 8 { content += '<script src="${index}.js"></script>' }
	content += '</body></html>'
	found := collect_tokenized_navigation_preloads(content, 'https://preload.test/', 'UTF-8') or { panic('eligible') }
	// Discovery retains scripts independently of the commit barrier; images
	// only fit the remaining discovery budget.
	assert found.urls.len == max_preloaded_resources + 9
	assert found.urls[0] == 'https://preload.test/shared'
	assert found.types[found.urls[0]] == 'stylesheet'
	assert found.types[found.urls[1]] == 'script'
	assert found.urls.last() == 'https://preload.test/${max_preloaded_resources + 7}.js'
	assert 'https://preload.test/late.png' !in found.urls
	mut images := '<html><head></head><body><script src="a.js"></script>'
	for index in 0 .. max_preloaded_resources + 8 { images += '<img src="${index}.png">' }
	images += '</body></html>'
	bounded := collect_tokenized_navigation_preloads(images, 'https://preload.test/', 'UTF-8') or { panic('eligible') }
	assert bounded.urls.len == max_preloaded_resources
	assert bounded.urls.last() == 'https://preload.test/${max_preloaded_resources - 2}.png'
}

fn serve_delayed_initial_script(mut listener net.TcpListener, requested chan bool,
	release chan bool, finished chan bool) {
	mut socket := listener.accept() or { finished <- false; return }
	defer { socket.close() or {} }
	socket.set_read_timeout(5 * time.second)
	mut input := []u8{len: 4096}
	_ := socket.read(mut input) or { finished <- false; return }
	requested <- true
	mut released := false
	select {
		_ := <-release { released = true }
		5 * time.second {}
	}
	source := 'globalThis.asyncRuns=(globalThis.asyncRuns||0)+1;document.getElementById("next").textContent="async finished";'
	socket.write_string('HTTP/1.1 200 OK\r\nContent-Type: text/javascript\r\nCache-Control: no-store\r\nContent-Length: ${source.len}\r\nConnection: close\r\n\r\n${source}') or {
		finished <- false
		return
	}
	finished <- released
}

fn test_delayed_initial_async_script_does_not_block_tokenized_or_full_navigation_commit() {
	for use_full_discovery in [false, true] {
		mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
		listener.set_accept_timeout(5 * time.second)
		defer { listener.close() or {} }
		address := 'http://${listener.addr()!}'
		requested := chan bool{cap: 1}
		release := chan bool{cap: 1}
		finished := chan bool{cap: 1}
		defer { release <- true }
		spawn serve_delayed_initial_script(mut listener, requested, release, finished)
		owner := page.Page.create(1)!
		mut app := BrowserApp{
			page_model: owner
			script_policy: .disabled
			layout_tree_only: true
			viewport_width: 320
			viewport_height: 200
			background_resource_results: chan PreloadedResource{cap: 32}
		}
		app.install_loaded_page(LoadedPage{
			url: '${address}/old'
			content_type: 'text/html'
			markup: '<!doctype html><p id="old">Old page</p>'
		}, false)
		app.script_policy = .enabled
		base := if use_full_discovery { '<base href="${address}/assets/">' } else { '' }
		loaded := LoadedPage{
			url: '${address}/next'
			content_type: 'text/html'
			markup: '<!doctype html><html><head>${base}<script async src="delayed.js"></script></head><body><p id="next">Ready before script</p></body></html>'
		}
		if use_full_discovery {
			assert tokenized_navigation_preloads(loaded) == none
		} else {
			assert tokenized_navigation_preloads(loaded) != none
		}
		app.start_page_preload(loaded, true)
		app.poll_page_preload()
		// The server cannot send script bytes until after installation returns.
		assert app.pending_page_preload == none
		assert app.address == '${address}/next'
		assert app.document.get_element_by_id('old') == none
		assert app.document.get_element_by_id('next')?.as_node().text_content()? == 'Ready before script'
		assert app.document.anything_is_delaying_the_load_event()
		select {
			_ := <-requested {}
			5 * time.second { assert false, 'parser did not request the async script' }
		}
		release <- true
		assert <-finished, 'the commit waited for the script response'
		deadline := time.sys_mono_now() + 5 * time.second
		mut loop := html.main_thread_event_loop()
		for time.sys_mono_now() < deadline {
			app.poll_browser_script_requests()
			if loop.task_queue().has_runnable_tasks() { loop.process() }
			if app.js_runtime != unsafe { nil } { app.poll_javascript_tasks() }
			if app.document.get_element_by_id('next')?.as_node().text_content()? == 'async finished'
				&& app.document.readiness() == .complete { break }
			time.sleep(time.millisecond)
		}
		assert app.document.get_element_by_id('next')?.as_node().text_content()? == 'async finished'
		assert app.document.readiness() == .complete
		assert !app.document.anything_is_delaying_the_load_event()
		assert app.js_runtime.evaluate_host('asyncRuns')! == '1'
		assert app.js_messages == []
		if mut loader := app.script_request_loader { loader.cancel() }
		if mut loader := app.image_request_loader { loader.cancel() }
		app.js_runtime.close()
		mut document := app.document
		document.finalize()
	}
}

fn test_tokenized_cosmetic_tokens_match_the_survey_at_the_first_blocking_script() {
	loaded := LoadedPage{url:'https://preload.test/page', markup:'<html class="root"><head><link rel="stylesheet" href="/a.css"><script src="/async.js" async class="later"></script></head><body id="top" class=" b  a b "><table id=t><tr><td class="a c">x</td></tr></table><div class="a b"></div><script src="/blocking.js" id="blocker"></script><p id="after" class="after"></p></body></html>', content_type:'text/html;charset=utf-8'}
	found := tokenized_navigation_preloads(loaded) or { panic('eligible preload input rejected') }
	assert found.document_url == 'https://preload.test/page'
	assert found.cosmetic_tokens == ['#blocker', '#t', '#top', '.a', '.b', '.c', '.later', '.root']
	// The live parser waits at the blocking script with the same light DOM.
	document := parse_page_preload_document(LoadedPage{...loaded, markup:loaded.markup.all_before('<p id="after"')}, true)
	assert browser_adblock_tokens(document) == found.cosmetic_tokens
	retire_native_preload_document(document)
}
