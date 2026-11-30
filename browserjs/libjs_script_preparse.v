module browserjs

import libjs
import os
import platform

// Only the module loader consumes these background parse results. It reuses a
// result when it is ready, error-free and parsed from the same text. Classic
// script execution goes through a different frontend entry point.
const libjs_script_preparse_disabled = os.getenv('VOX_LIBJS_SCRIPT_PREPARSE') == '0'

pub fn (runtime &Runtime) preparse_libjs_document_module(url string, body string) {
	if libjs_script_preparse_disabled || runtime == unsafe { nil } || runtime.engine != .libjs
		|| runtime.closed || url == '' || body.len == 0 || !libjs_background_parse_available() {
		return
	}
	mut host := runtime.module_host_ or { return }
	if host.closed || url in runtime.libjs_modules_ || url in host.libjs_preparsed
		|| url in host.libjs_preparsing {
		return
	}
	if runtime.has_cached_libjs_frontend(body, .module, libjs_module_parse_options) { return }
	if runtime.agent_vm.has_code_cache(body, .module, libjs_module_parse_options) { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	key := url.clone()
	source := body.clone()
	owner := voidptr(host)
	done := fn [owner, key] (parsed &libjs.ParsedSource) {
		mut host := unsafe { &ModuleHost(owner) }
		host.libjs_preparsing.delete(key)
		// An unused parse is registered with no VM; release its syntax here.
		if host.closed {
			parsed.release_syntax()
			return
		}
		runtime := unsafe { &Runtime(host.runtime) }
		// The module already ran and was parsed on this thread.
		if key in runtime.libjs_modules_ {
			parsed.release_syntax()
			return
		}
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		host.keep_libjs_preparsed(key, parsed)
	}
	if !submit_libjs_module_parse(source, libjs_module_parse_options, done) {
		platform.release_closure(voidptr(done))
		return
	}
	host.libjs_preparsing[key] = true
	host.libjs_background_parses++
}
