// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import dom
import fetch
import html
import http
import libjs
import time

fn test_libjs_preloaded_imports_share_one_parse_and_preserve_errors() {
	address := dom.URL{ value: 'https://map-parse.test/' }
	document := html.parse_navigation_document('<body></body>', address, address.origin(), none)!
	settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
	mut runtime := Runtime.create_with_engine(.libjs)
	defer { runtime.close() }
	runtime.bind_scripting_environment(settings)!
	runtime.install_libjs_document(document)!
	transport := &fetch.FetchHost{
		perform: fn (request &fetch.Request) !&fetch.Response {
			url := request.current_url().serialize()
			mut response := fetch.Response.create()
			response.status = 200
			response.url_list = request.url_list.clone()
			response.header_list.append(http.Header{ name: 'Content-Type', value: 'text/javascript' })
			code := if url.ends_with('/bad.mjs') {
				'export const =;'
			} else {
				'globalThis.loads++; export const answer=42;'
			}
			response.set_body_bytes((code + '/*' + 'padding'.repeat(1024) + '*/').bytes())
			return response
		}
	}
	mut host := ModuleHost.create(settings, transport)
	host.install(mut runtime)!
	good := dom.URL{ value: 'https://map-parse.test/good.mjs' }
	bad := dom.URL{ value: 'https://map-parse.test/bad.mjs' }
	for url in [good, bad] { host.preload(url.serialize(), html.default_script_fetch_options()) }
	deadline := time.sys_mono_now() + 15 * time.second
	mut loop := settings.responsible_event_loop()
	loop.spin_until(fn [settings, good, bad, deadline] () bool {
		return time.sys_mono_now() >= deadline
			|| (settings.module_map().is_(good, 'javascript-or-wasm', .module_script)
			&& settings.module_map().is_(bad, 'javascript-or-wasm', .module_script))
	})
	assert time.sys_mono_now() < deadline
	assert runtime.frontend_code_cache_stats().background_parses == 0
	assert runtime.run_document_scripts_collect_errors([ScriptSource{
		url: 'https://map-parse.test/page.js'
		code: 'globalThis.loads=0; Promise.all([import("./good.mjs"),import("./good.mjs"),import("./bad.mjs").then(()=>false,()=>true)]).then(([a,b,rejected])=>{globalThis.ok=a===b&&a.answer===42&&loads===1&&rejected})'
	}]).len == 0
	loop.spin_until(fn [runtime, deadline] () bool {
		return time.sys_mono_now() >= deadline
			|| runtime.realm.global_object_record().get_without_side_effects(libjs.PropertyName.from_str('ok')).to_boolean()
	})
	assert time.sys_mono_now() < deadline
	assert host.in_flight.len == 0
	assert host.libjs_preparsed.len == 0
	expected := if sync_map_parse || !libjs_background_parse_available() { 0 } else { 2 }
	assert runtime.frontend_code_cache_stats().background_parses == expected
}
