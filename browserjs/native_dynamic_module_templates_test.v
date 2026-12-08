// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import dom
import fetch
import html
import http
import libjs
import os
import rand
import time

fn test_first_dynamic_import_compiles_uncalled_nested_bodies_for_the_next_visit() {
	directory := os.join_path(os.temp_dir(), 'vox-dynamic-native-templates-' + rand.uuid_v4())
	previous := os.getenv_opt('VOX_LIBJS_NATIVE_CACHE')
	compiler := os.getenv_opt('VOX_LIBJS_NATIVE_COMPILER')
	frontend := os.getenv_opt('VOX_LIBJS_FRONTEND_CACHE')
	defer {
		if value := previous {
			os.setenv('VOX_LIBJS_NATIVE_CACHE', value, true)
		} else {
			os.unsetenv('VOX_LIBJS_NATIVE_CACHE')
		}
		if value := compiler {
			os.setenv('VOX_LIBJS_NATIVE_COMPILER', value, true)
		} else {
			os.unsetenv('VOX_LIBJS_NATIVE_COMPILER')
		}
		if value := frontend {
			os.setenv('VOX_LIBJS_FRONTEND_CACHE', value, true)
		} else {
			os.unsetenv('VOX_LIBJS_FRONTEND_CACHE')
		}
		os.rmdir_all(directory) or {}
	}
	os.setenv('VOX_LIBJS_FRONTEND_CACHE', 'on', true)
	for visit in 0 .. 2 {
		os.setenv('VOX_LIBJS_NATIVE_CACHE', directory, true)
		os.setenv('VOX_LIBJS_NATIVE_COMPILER', if visit == 0 {
			'/usr/bin/clang'
		} else {
			'/usr/bin/false'
		}, true)
		address := dom.URL{ value: 'https://native-module.test/' }
		document := html.parse_navigation_document('<body></body>', address, address.origin(), none)!
		settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
		mut runtime := Runtime.create_with_engine(.libjs)
		runtime.bind_scripting_environment(settings)!
		runtime.install_libjs_document(document)!
		transport := &fetch.FetchHost{
			perform: fn (request &fetch.Request) !&fetch.Response {
				url := request.current_url().serialize()
				assert url in ['https://native-module.test/lazy.mjs', 'https://native-module.test/unused.mjs']
				mut response := fetch.Response.create()
				response.status = 200
				response.url_list = request.url_list.clone()
				response.header_list.append(http.Header{ name: 'Content-Type', value: 'text/javascript' })
				text := if url.ends_with('/unused.mjs') {
					'export const unused=0'
				} else {
					'globalThis.effects=0;export function factory(){effects++;return ()=>42}'
				}
				response.set_body_bytes(text.bytes())
				return response
			}
		}
		mut host := ModuleHost.create(settings, transport)
		host.install(mut runtime)!
		unused := dom.URL{value: 'https://native-module.test/unused.mjs'}
		host.preload(unused.serialize(), html.default_script_fetch_options())
		deadline := time.sys_mono_now() + 10 * time.second
		mut loop := settings.responsible_event_loop()
		loop.spin_until(fn [settings, unused, deadline] () bool {
			return time.sys_mono_now() >= deadline
				|| settings.module_map().is_(unused, 'javascript-or-wasm', .module_script)
		})
		assert time.sys_mono_now() < deadline
		assert runtime.frontend_code_cache_stats().background_parses == 0
		parsed_unused := unused.serialize() in host.libjs_preparsed
		assert !parsed_unused
		mut global := runtime.realm.global_object_record()
		global.define_direct_property(libjs.PropertyName.from_str('exercise'), libjs.Value.from_bool(visit > 0), libjs.attribute_writable)
		assert runtime.run_document_scripts_collect_errors([ScriptSource{ url: 'https://native-module.test/page.js', code: 'import("./lazy.mjs").then(m=>{globalThis.lazyReady=true;if(exercise)globalThis.answer=m.factory()()})' }]).len == 0
		loop.spin_until(fn [runtime, deadline] () bool {
			ready := runtime.realm.global_object_record().get_without_side_effects(libjs.PropertyName.from_str('lazyReady')).to_boolean()
			return time.sys_mono_now() >= deadline || (ready && !runtime.libjs_native_cache_pending_)
		})
		assert time.sys_mono_now() < deadline && host.errors().len == 0
		assert global.get_without_side_effects(libjs.PropertyName.from_str('effects')).as_double() == if visit == 0 {
			0
		} else {
			1
		}
		if visit == 0 {
			assert runtime.libjs_native_template_audit_.completed_modules == 1 && runtime.libjs_native_template_audit_.prepared_functions == 2
			assert runtime.libjs_native_template_audit_.unsupported_functions == 0
		} else {
			assert global.get_without_side_effects(libjs.PropertyName.from_str('answer')).as_double() == 42
			assert runtime.frontend_code_cache_stats().background_parses == 0
			stats := runtime.native_code_cache_stats()
			assert stats.cache_hits > 0 && stats.cache_misses == 0 && stats.compiler_invocations == 0 && stats.last_error == ''
		}
		runtime.close()
	}
}

fn test_native_miss_recovers_stored_module_templates_without_reparsing() {
	directory := os.join_path(os.temp_dir(), 'vox-native-revisit-templates-' + rand.uuid_v4())
	previous := os.getenv_opt('VOX_LIBJS_NATIVE_CACHE')
	compiler := os.getenv_opt('VOX_LIBJS_NATIVE_COMPILER')
	defer {
		if value := previous { os.setenv('VOX_LIBJS_NATIVE_CACHE', value, true) }
		else { os.unsetenv('VOX_LIBJS_NATIVE_CACHE') }
		if value := compiler { os.setenv('VOX_LIBJS_NATIVE_COMPILER', value, true) }
		else { os.unsetenv('VOX_LIBJS_NATIVE_COMPILER') }
		os.rmdir_all(directory) or {}
	}
	source := 'globalThis.effects = 0;
		export function trigger() { return 11; }
		export function later() { effects++; return 42; }
		export function unavailable() { return 90; }\n/*' + 'x'.repeat(1400) + '*/'
	url := 'https://native-module.test/retained.mjs'
	mut bytecode := libjs.VM.create()
	libjs.create_simple_execution_context(mut bytecode)
	bytecode.enable_code_cache(os.join_path(directory, 'compiled-js'))!
	mut seed := libjs.SourceTextModule.parse_with_options(source, bytecode.realm(), url,
		unsafe { nil }, libjs_module_parse_options)!
	seed.link(mut bytecode)!
	assert seed.evaluate(mut bytecode)!.promise.state == .fulfilled
	for name in ['trigger', 'later'] {
		function := seed.export_value(mut bytecode, libjs.utf16_string(name))!
		libjs.call(mut bytecode, function, libjs.js_undefined(), [])!
	}
	assert bytecode.release_idle_syntax(i64(1) << 62) > 0

	// Only the module entry is present in the initial native cache.
	mut native_seed := libjs.VM.create()
	libjs.create_simple_execution_context(mut native_seed)
	native_seed.enable_native_code_cache(directory, '/usr/bin/clang')!
	mut original := libjs.SourceTextModule.parse_with_options(source, native_seed.realm(), url,
		unsafe { nil }, libjs_module_parse_options)!
	original.link(mut native_seed)!
	assert original.evaluate(mut native_seed)!.promise.state == .fulfilled
	assert native_seed.flush_native_code_cache()!.compiled_executables == 1
	native_seed.close_native_code()!

	os.setenv('VOX_LIBJS_NATIVE_CACHE', directory, true)
	for visit in 0 .. 2 {
		os.setenv('VOX_LIBJS_NATIVE_COMPILER', if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' }, true)
		address := dom.URL{value: 'https://native-module.test/'}
		document := html.parse_navigation_document('<body></body>', address, address.origin(), none)!
		settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
		mut runtime := Runtime.create_with_engine(.libjs)
		runtime.bind_scripting_environment(settings)!
		runtime.install_libjs_document(document)!
		mut vm := unsafe { &libjs.VM(runtime.agent_vm) }
		vm.host_wants_code_cache_completion = unsafe { nil }
		runtime.agent_vm.diagnose_native_code(true)!
		parsed := runtime.agent_vm.load_code_cache(source, .module, libjs_module_parse_options) or {
			panic('Expected seeded module bytecode')
		}
		assert parsed.is_from_code_cache() && parsed.syntax_is_released()
		mut module_record := &libjs.SourceTextModule{
			module_realm: runtime.realm
			module_filename: url
			parsed: parsed
		}
		runtime.libjs_modules_[url] = module_record
		runtime.queue_native_module_templates(module_record)
		module_record.link(mut runtime.agent_vm)!
		assert module_record.evaluate(mut runtime.agent_vm)!.promise.state == .fulfilled
		assert runtime.libjs_native_template_audit_.requested_modules == 0
		name := if visit == 0 { 'trigger' } else { 'later' }
		function := module_record.export_value(mut runtime.agent_vm, libjs.utf16_string(name))!
		value := libjs.call(mut runtime.agent_vm, function, libjs.js_undefined(), [])!
		assert value.as_i32() == if visit == 0 { 11 } else { 42 }
		runtime.schedule_document_native_cache()
		mut loop := settings.responsible_event_loop()
		deadline := time.sys_mono_now() + 10 * time.second
		loop.spin_until(fn [runtime, deadline] () bool {
			return !runtime.libjs_native_cache_pending_ || time.sys_mono_now() >= deadline
		})
		assert !runtime.libjs_native_cache_pending_ && parsed.syntax_is_released()
		stats := runtime.native_code_cache_stats()
		assert stats.last_error == '' && stats.pending_executables == 0
		effects := runtime.realm.global_object_record().get_without_side_effects(libjs.PropertyName.from_str('effects'))
		assert effects.as_i32() == visit
		if visit == 0 {
			audit := runtime.libjs_native_template_audit_
			assert audit.requested_modules == 1 && audit.cached_bytecode_modules == 1 && audit.completed_modules == 1
			assert audit.queued_functions == 1 && audit.deferred_functions == 1
			assert stats.cache_misses == 1 && stats.compiled_executables == 2
		} else {
			assert stats.cache_hits == 2 && stats.cache_misses == 0 && stats.compiler_invocations == 0
			assert runtime.agent_vm.diagnose_native_code(false)!.entries >= 2
		}
		runtime.close()
		document.finalize()
	}
}
