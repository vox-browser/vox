module browserjs

import dom
import fetch
import html
import http
import os
import time

@[heap]
struct NonceModuleRequests {
mut:
	nonces map[string][]string
}

// Serves modules only to requests carrying the page's nonce, as a
// `script-src 'nonce-…'` policy would.
fn nonce_module_transport(seen &NonceModuleRequests) &fetch.FetchHost {
	return &fetch.FetchHost{
		perform: fn [seen] (request &fetch.Request) !&fetch.Response {
			mut state := unsafe { &NonceModuleRequests(seen) }
			key := request.current_url().serialize()
			mut nonces := state.nonces[key] or { []string{} }
			nonces << request.cryptographic_nonce_metadata
			state.nonces[key] = nonces
			if request.cryptographic_nonce_metadata != 'page-nonce' {
				return fetch.Response.network_error('Request was blocked')
			}
			mut response := fetch.Response.create()
			response.url_list = request.url_list.clone()
			response.header_list.append(http.Header{ name: 'Content-Type', value: 'text/javascript' })
			response.set_body_bytes(if key.ends_with('/bootstrap.mjs') {
				'export const ready = "booted";'.bytes()
			} else {
				'export { ready } from "./bootstrap.mjs";'.bytes()
			})
			return response
		}
	}
}

fn nonce_script_element(mut document dom.Document, nonce string) &dom.Element {
	element := document.create_element_ns(dom.namespace_html_uri, 'script') or { panic(err) }
	assert element.is_html_element()
	if nonce != '' {
		mut html_element := unsafe { &dom.HTMLElement(element) }
		html_element.set_cryptographic_nonce(nonce)
	}
	return element
}

fn nonce_until(host &ModuleHost, runtime &Runtime, expression string) {
	deadline := time.sys_mono_now() + 5 * time.second
	mut loop := host.settings.responsible_event_loop()
	loop.spin_until(fn [runtime, expression, deadline] () bool {
		return runtime.evaluate_host(expression) or { 'false' } == 'true' || time.sys_mono_now() >= deadline
	})
	assert runtime.evaluate_host(expression) or { 'false' } == 'true', expression
}

fn test_classic_script_import_carries_its_nonce_and_a_later_nonce_retries_a_blocked_module() ! {
	classic_import_nonce_check(.libjs, true)!
}

fn test_javascriptcore_classic_script_import_carries_its_nonce() ! {
	$if !darwin { return }
	classic_import_nonce_check(.javascriptcore, false)!
}

fn classic_import_nonce_check(engine Engine, check_retry bool) ! {
	previous_cache := os.getenv_opt('VOX_LIBJS_NATIVE_CACHE')
	os.setenv('VOX_LIBJS_NATIVE_CACHE', '0', true)
	defer {
		if previous := previous_cache { os.setenv('VOX_LIBJS_NATIVE_CACHE', previous, true) }
		else { os.unsetenv('VOX_LIBJS_NATIVE_CACHE') }
	}
	url := dom.URL{ value: 'https://classic-import-nonce.test/page' }
	mut document := html.create_navigation_document(url, url.origin(), none)!
	mut runtime := Runtime.create_with_engine(engine)
	defer {
		runtime.close()
		document.finalize()
	}
	settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
	runtime.bind_scripting_environment(settings)!
	if engine == .libjs { runtime.install_libjs_document(document)! }
	seen := &NonceModuleRequests{}
	mut host := ModuleHost.create(settings, nonce_module_transport(seen))
	host.install(mut runtime)!
	if check_retry {
		// A classic script without a nonce: its import is refused.
		assert runtime.run_document_scripts_collect_errors([ScriptSource{
			url: url.serialize()
			code: 'import("./bootstrap.mjs").then(m => { globalThis.unsigned = m.ready }, e => { globalThis.unsigned = "refused" });'
			element: nonce_script_element(mut document, '')
		}]) == []
		nonce_until(host, runtime, 'globalThis.unsigned === "refused"')
		assert seen.nonces['https://classic-import-nonce.test/bootstrap.mjs'] == ['']
	}
	// A nonce-carrying classic script imports a module that re-exports the
	// bootstrap: both requests carry the script's nonce, including (with
	// check_retry) the retry of the module first requested without one.
	assert runtime.run_document_scripts_collect_errors([ScriptSource{
		url: url.serialize()
		code: '(function () { const load = specifier => import(specifier); load("./client.mjs").then(m => { globalThis.signed = m.ready }, e => { globalThis.signed = "refused: " + e.message }); })();'
		element: nonce_script_element(mut document, 'page-nonce')
	}]) == []
	nonce_until(host, runtime, 'typeof globalThis.signed === "string"')
	signed := runtime.evaluate_host('globalThis.signed')!
	assert signed == 'booted', '${signed} ${seen.nonces}'
	assert seen.nonces['https://classic-import-nonce.test/client.mjs'] == ['page-nonce']
	expected := if check_retry { ['', 'page-nonce'] } else { ['page-nonce'] }
	assert seen.nonces['https://classic-import-nonce.test/bootstrap.mjs'] == expected
}
