module browserjs

import browsersettings
import libjs
import os

@[heap]
pub struct SiteNativeWarmup {
	root string
	identity string
mut:
	sealed bool
	compilation ?&libjs.NativeSiteWarmupJob
}

fn (mut warmup SiteNativeWarmup) compilation_progress() ?int {
	mut job := warmup.compilation or { return none }
	if job.is_finished() {
		warmup.release_compilation()
		return none
	}
	return job.progress()
}

fn (mut warmup SiteNativeWarmup) release_compilation() {
	mut job := warmup.compilation or { return }
	warmup.compilation = none
	job.close()
}


fn site_warmup_options() libjs.NativeCodeCacheOptions {
	return libjs.NativeCodeCacheOptions{
		generated_code_identity: os.getenv('VOX_LIBJS_NATIVE_GENERATED_CODE_CACHE') == '1'
	}
}

fn native_cache_root() string {
	choice := os.getenv('VOX_LIBJS_NATIVE_CACHE')
	if choice in ['0', 'off'] { return '' }
	if choice != '' && choice != '1' { return choice }
	return os.join_path(os.dir(browsersettings.default_path()), 'libjs-native-code')
}

// The profile preference selects an engine at navigation time. An unfinished
// or unavailable cache keeps the visit on JSC.
pub fn plan_site_native_warmup(address string) (Engine, ?&SiteNativeWarmup) {
	if !address.starts_with('https://') && !address.starts_with('http://') {
		return .libjs, none
	}
	root := native_cache_root()
	if root == '' { return .javascriptcore, none }
	identity := address.all_before('#')
	if os.is_dir(root) && libjs.native_site_cache_ready(root, identity, site_warmup_options()) {
		return .libjs, none
	}
	if native_cache_lookup_only() { return .javascriptcore, none }
	warmup := ?&SiteNativeWarmup(&SiteNativeWarmup{root: root.clone(), identity: identity.clone()})
	return .javascriptcore, warmup
}

pub fn (mut runtime Runtime) set_site_native_warmup(warmup ?&SiteNativeWarmup) {
	runtime.site_native_warmup_ = warmup
}

fn (runtime &Runtime) collect_site_root_script(source ScriptSource) {
	mut filename := source.url
	if source.source_type == .module {
		if element := source.element {
			// External modules are recorded when JSC receives their response.
			if element.has_attribute('src') { return }
			filename = element.document().base_url().serialize().all_before('#')
		} else {
			return
		}
	}
	runtime.collect_site_native_source(libjs.NativeWarmupSource{
		code: source.code
		filename: filename
		kind: source.source_type
		line: u32(source.starting_line)
	})
}

fn (runtime &Runtime) collect_site_native_source(source libjs.NativeWarmupSource) {
	mut warmup := runtime.site_native_warmup_ or { return }
	if warmup.sealed || source.code == '' { return }
	settings := runtime.scripting_settings_ or { return }
	if settings.responsible_document() == none { return }
	mut job := warmup.compilation or {
		compiler := os.getenv_opt('VOX_LIBJS_NATIVE_COMPILER') or { 'clang' }
		created := libjs.new_native_site_warmup_job(warmup.root, warmup.identity, compiler,
			site_warmup_options())
		warmup.compilation = created
		created
	}
	job.collect(source)
}

pub fn (mut warmup SiteNativeWarmup) start_after_load(wake fn ()) {
	if warmup.sealed { return }
	warmup.sealed = true
	mut job := warmup.compilation or { return }
	submitted := job.submit(wake) or {
		eprintln('LibJS site warmup failed for ${warmup.identity}: ${err.msg()}')
		false
	}
	if !submitted { warmup.release_compilation() }
}
