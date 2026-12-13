// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import dom
import fetch
import html
import libjs
import requestserver

struct BrowserModuleSource {
	base      string
	options   html.ScriptFetchOptions
	referrer  fetch.Referrer
	top_level html.TopLevelModule
	code      ?string
}

@[heap]
struct BrowserModuleOperation {
	key     string
	source  BrowserModuleSource
	resolve voidptr
	reject  voidptr
	// A modulepreload fetch: it fills the module map and hands its result to
	// the imports that joined it, but has no JavaScript promise of its own.
	preload bool
	libjs_import ?LibJSModuleImport
mut:
	controller ?&fetch.FetchController
	finished   bool
}

@[heap]
struct BrowserModuleExecution {
	key              string
	element          ?&dom.Element
	blocks_readiness bool
mut:
	delayer   ?dom.DocumentLoadEventDelayer
	evaluated bool
	finished  bool
	libjs_module ?&libjs.SourceTextModule
	libjs_loading ?&libjs.PromiseCapability
}

struct BrowserModuleCurrentScript {
	script ?&dom.Element
}

// The native module loader uses the document's Fetch client, module map and
// import map, rather than JavaScript fetch() or an independent network client.
@[heap]
pub struct ModuleHost {
	settings  &html.EnvironmentSettingsObject
	transport &fetch.FetchHost
mut:
	runtime            &Runtime = unsafe { nil }
	connection         ?&requestserver.CurlConnection
	native_loader      voidptr
	transform          voidptr
	lexer_status       voidptr
	lexer_reported     bool
	source_value_reported bool
	normalization_reported bool
	helper_name        string
	sources            map[string]BrowserModuleSource
	operations         []&BrowserModuleOperation
	in_flight          map[string][]&BrowserModuleOperation
	executions         []&BrowserModuleExecution
	current_scripts    []BrowserModuleCurrentScript
	next_inline        int
	pending_scripts    int
	deferred_readiness []string
	diagnostics        []string
	closed             bool
	worker_entry       ?&WorkerModuleEntryResult
	libjs_draining bool
	// Module syntax parsed on a worker before its fetch resumes, by module key.
	libjs_preparsed map[string]&libjs.ParsedSource
	// Document script keys with a worker parse in flight.
	libjs_preparsing map[string]bool
	libjs_background_parses u64
	// HTML fetch options of executed classic scripts that differ from the
	// defaults (a nonce, credentials or referrer policy), by Script record.
	// A classic script's dynamic import() derives its options from these.
	classic_script_options map[voidptr]html.ScriptFetchOptions
}

pub fn ModuleHost.create(settings &html.EnvironmentSettingsObject, transport &fetch.FetchHost) &ModuleHost {
	return &ModuleHost{ settings: settings, transport: transport }
}

pub fn ModuleHost.create_native(settings &html.EnvironmentSettingsObject) !&ModuleHost {
	mut connection := requestserver.CurlConnection.create_pooled()!
	mut host := ModuleHost.create(settings, connection.fetch_host())
	host.connection = connection
	return host
}

pub fn (host &ModuleHost) errors() []string { return host.diagnostics.clone() }

pub fn (runtime &Runtime) has_pending_module_scripts() bool {
	if host := runtime.module_host_ { return host.pending_scripts > 0 }
	return false
}
