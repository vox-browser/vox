// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import platform

const reuse_observed_native_templates = os.getenv('VOX_LIBJS_NATIVE_REUSE_OBSERVED_TEMPLATES') == '1'
const reuse_native_template_receipts = os.getenv('VOX_LIBJS_NATIVE_REUSE_TEMPLATE_RECEIPTS') != '0'
const validate_loaded_native_template_receipts = os.getenv('VOX_NATIVE_TEMPLATE_VALIDATE_LOADED_RECEIPTS') != '0'
const share_native_template_disk_keys = os.getenv('VOX_LIBJS_NATIVE_SHARE_TEMPLATE_DISK_KEYS') != '0'
const native_template_syntax_on_demand = os.getenv('VOX_LIBJS_NATIVE_TEMPLATE_SYNTAX_ON_DEMAND') != '0'
const scope_revisit_native_templates = os.getenv('VOX_LIBJS_NATIVE_SCOPE_REVISIT_TEMPLATES') != '0'
const reuse_native_template_stack_bounds = os.getenv('VOX_LIBJS_NATIVE_TEMPLATE_STACK_BOUNDS') != '0'

struct NativeModuleTemplateSource {
mut:
	queued bool
	missed bool
}

// The browser keeps one module record per URL, but identical responses can
// share a ParsedSource. Record misses against the module URL.
fn (mut cache NativeCodeCache) note_module_template_source_miss(filename Utf16String) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	key := filename.str()
	mut source := cache.module_template_sources[key] or { NativeModuleTemplateSource{} }
	if source.missed { return }
	source.missed = true
	if source.queued { cache.ready_module_template_sources++ }
	cache.module_template_sources[key] = source
}

// A document can recover native coverage for a bytecode-cache module after
// the first native miss, without keeping template jobs for every warm module.
pub fn (vm &VM) missed_unqueued_native_modules() []string {
	tier := vm.native_tier or { return []string{} }
	cache := tier.persistent or { return []string{} }
	if !cache.scope_revisit_templates || cache.stats.cache_misses == 0 { return []string{} }
	mut filenames := []string{}
	for filename, source in cache.module_template_sources {
		if source.missed && !source.queued { filenames << filename }
	}
	return filenames
}

pub fn (mut vm VM) register_native_module_template_source(module_record &SourceTextModule) {
	mut tier := vm.native_tier or { return }
	mut cache := tier.persistent or { return }
	if !cache.scope_revisit_templates { return }
	key := module_record.module_filename
	mut source := cache.module_template_sources[key] or { NativeModuleTemplateSource{} }
	if source.queued { return }
	source.queued = true
	if source.missed { cache.ready_module_template_sources++ }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	cache.module_template_sources[key] = source
}

pub fn (mut vm VM) finish_native_module_template_source(module_record &SourceTextModule) {
	mut tier := vm.native_tier or { return }
	mut cache := tier.persistent or { return }
	key := module_record.module_filename
	if source := cache.module_template_sources[key] {
		if source.queued && source.missed { cache.ready_module_template_sources-- }
		cache.module_template_sources.delete(key)
	}
	vm.finish_native_template_bytecode(module_record.parsed)
}

pub fn (vm &VM) ready_native_module_template_sources(queued int) int {
	if queued == 0 { return 0 }
	tier := vm.native_tier or { return 0 }
	cache := tier.persistent or { return 0 }
	if !cache.scope_revisit_templates || cache.stats.cache_hits == 0 {
		// A pre-existing directory can still be empty after an interrupted visit.
		return if cache.stats.cache_misses > 0 { queued } else { 0 }
	}
	return cache.ready_module_template_sources
}

pub fn (vm &VM) native_module_template_is_ready(module_record &SourceTextModule) bool {
	tier := vm.native_tier or { return false }
	cache := tier.persistent or { return false }
	if !cache.scope_revisit_templates || cache.stats.cache_hits == 0 {
		return cache.stats.cache_misses > 0
	}
	source := cache.module_template_sources[module_record.module_filename] or { return false }
	return source.missed
}

pub struct NativeModuleTemplateBatch {
pub:
	next_index  int
	done        bool
	prepared    int
	queued      int
	reused_batch_receipts int
	reused_loaded_batch_receipts int
	unsupported int
	deferred int
	diagnostics []string
}

struct NativeTemplatePreparation {
	cached_bytecode_only bool
mut:
	prepared    int
	queued      int
	reused_batch_receipts int
	reused_loaded_batch_receipts int
	unsupported int
	deferred int
	diagnostics []string
	lookup      NativeBatchReceiptLookup
	compiler_stack_minimum uint
}

fn (mut result NativeTemplatePreparation) queue(executable &Executable, mut cache NativeCodeCache) {
	result.prepared++
	share_key := share_native_template_disk_keys && !cache.generated_code_identity
	observed := if reuse_observed_native_templates || share_key {
		if key := cache.keys[voidptr(executable)] { ?string(key) } else { none }
	} else {
		none
	}
	if reuse_observed_native_templates {
		if key := observed {
			// An empty key belongs to the deferred execution queue. The
			// normal resolver will look up or queue this exact body before
			// choosing a compiler batch.
			if key == '' || key in cache.pending || key in cache.entries {
				cache.stats.observed_template_reuses++
				return
			}
		}
	}
	key := if share_key { cache.template_disk_key(executable, observed) } else { cache.key(executable) }
	if key == '' || key in cache.entries || key in cache.pending { return }
	receipt := if reuse_native_template_receipts {
		cache.batch_receipt_in_lookup(key, mut result.lookup)
	} else {
		none
	}
	if record := receipt {
		// Validate the receipt without attaching this executable. Calls still
		// attach their own entries and account for their own hits.
		if result.validate_template_receipt(record, mut cache) {
			result.reused_batch_receipts++
			return
		}
	} else if cache.individual_record_in_lookup(key, mut result.lookup.individual) {
		return
	}
	// This body has not executed. Actual invocations still perform their own
	// checked attachment without changing observed hit/miss counts here.
	cache.set_pending_executable(key, executable)
	result.queued++
}

fn (mut result NativeTemplatePreparation) validate_template_receipt(record NativeCacheRecord, mut cache NativeCodeCache) bool {
	if validate_loaded_native_template_receipts {
		if library := cache.libraries[record.library] {
			// The cache already owns this library. A template only checks the
			// digest and symbol, so there is no entry metadata to retain.
			if library.digest != record.library_sha256 { return false }
			if _ := library.entry(record.symbol) {
				result.reused_loaded_batch_receipts++
				return true
			}
			return false
		}
	}
	if _ := cache.load_with_receipt(record.key, record) { return true }
	return false
}

fn (mut cache NativeCodeCache) template_disk_key(executable &Executable, observed ?string) string {
	checked_key := observed or { return cache.key(executable) }
	address := voidptr(executable)
	key := if checked_key != '' { checked_key } else { cache.deferred_template_keys[address] or { '' } }
	if key != '' {
		cache.stats.reused_template_disk_keys++
		return key
	}
	// The deferred queue still owns the executable and controls when
	// execution can attach an entry. Share only the encoded disk key.
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	encoded := cache.key(executable)
	if encoded != '' { cache.deferred_template_keys[address] = encoded }
	return encoded
}

fn (mut result NativeTemplatePreparation) prepare_function(mut vm VM, mut cache NativeCodeCache,
	source &Executable, data &JsFunctionData, filename string, field_name ?PropertyName) ! {
	validate_function_source_range(source, data)!
	// Compilation uses syntax and source metadata. A template has no author
	// invocation yet, so it needs no function object, prototype or environment.
	mut function := ECMAScriptFunction{
		object: unsafe { nil }
		realm_: vm.realm()
		data: data
		source: source
	}
	if name := field_name {
		function.field_initializer_name = name
		function.has_field_initializer_name = true
	}
	executable := if result.cached_bytecode_only {
		shareable := function.can_share_function_compilation()
		if !shareable && !function.is_class_element() {
			result.deferred++
			return
		}
		if existing := function.cached_function_compilation() {
			existing
		} else {
			cached := vm.cached_function_executable(function) or {
				result.deferred++
				return
			}
			if shareable { function.remember_function_compilation(cached) }
			cached
		}
	} else {
		stack_minimum := if reuse_native_template_stack_bounds { &result.compiler_stack_minimum } else { unsafe { nil } }
		function.compile_with_lexical_registers(mut vm, LexicalRegisterExclusions{}, stack_minimum) or {
			// Failure to restore the source affects the entire batch. Ordinary
			// bytecode failures after syntax attaches remain local to one body.
			if parsed := function.parsed_source() {
				if parsed.syntax_released && data.released { return err }
			}
			result.unsupported++
			if result.diagnostics.len < 16 {
				result.diagnostics << '${filename}:${data.source_text_start}: ${err.msg()}'
			}
			return
		}
	}
	result.queue(executable, mut cache)
	result.prepare_initializers(mut vm, mut cache, executable, filename)!
}

fn (mut result NativeTemplatePreparation) prepare_initializers(mut vm VM, mut cache NativeCodeCache, source &Executable, filename string) ! {
	// These synthetic functions are emitted into their owner's bytecode, not
	// the parser's ordinary function table. Include static blocks and nested
	// class definitions without evaluating keys, expressions or class effects.
	for data in source.class_field_initializers {
		// Anonymous initializers read the real field name from the invocation's
		// constant slot. The placeholder supplies the same layout.
		result.prepare_function(mut vm, mut cache, source, data, filename, PropertyName{})!
	}
}

// Compile syntax, never call these functions. Rspack-style lazy modules can
// export factories that have not run during the first page's initial work.
// Constants and register layouts stay in the module's own realm; machine code
// will still read each actual invocation's values and defining environment.
pub fn (mut module_record SourceTextModule) prepare_native_function_templates(mut vm VM, start int, limit int) !NativeModuleTemplateBatch {
	return module_record.prepare_native_template_range(mut vm, start, limit, false)
}

// A revisit can prepare stored bodies without asking the parser to fill holes
// in the bytecode cache. Missing or unusable bytecode is deferred to a call.
pub fn (mut module_record SourceTextModule) prepare_cached_native_function_templates(mut vm VM, start int, limit int) !NativeModuleTemplateBatch {
	return module_record.prepare_native_template_range(mut vm, start, limit, true)
}

fn (mut module_record SourceTextModule) prepare_native_template_range(mut vm VM, start int, limit int,
	cached_bytecode_only bool) !NativeModuleTemplateBatch {
	if start < 0 || limit <= 0 { return error('Invalid native function template range') }
	if !vm.native_code_cache_is_idle() {
		return error('Native template preparation requires an idle VM')
	}
	tier := vm.native_tier or { return NativeModuleTemplateBatch{ done: true } }
	mut cache := tier.persistent or { return NativeModuleTemplateBatch{ done: true } }
	if cache.lookup_only { return NativeModuleTemplateBatch{ next_index: start, done: true } }
	count := module_record.parsed.function_table.entries.len
	if start > count { return error('Native function template start exceeds the source table') }
	mut context := ExecutionContext.create(0, [], 0)
	context.realm = module_record.module_realm
	context.lexical_environment = Environment(module_record.module_realm.global_environment_record())
	context.variable_environment = context.lexical_environment
	context.script_or_module = ScriptOrModule.from_module(Module(&module_record))
	vm.push_execution_context_checked(mut context)!
	defer { vm.pop_current_context() }
	source := if cached_bytecode_only {
		module_record.module_executable or { return error('Cached native templates require a linked module') }
	} else {
		module_record.compile_module(mut vm)!
	}
	return prepare_native_source_templates(mut vm, mut cache, source, module_record.module_filename,
		start, limit, cached_bytecode_only)
}

// The idle key resolver can stop deferring new keys before a document has
// finished loading its classic scripts. Keep the initial cache identity.
pub fn (vm &VM) can_prepare_native_script_templates(script &Script) bool {
	tier := vm.native_tier or { return false }
	cache := tier.persistent or { return false }
	return cache.new_document_cache && script.parsed != unsafe { nil }
		&& script.parsed.function_table.entries.len > 0
}

// Compile uncalled classic-script functions in the script's realm, without
// evaluating the program or instantiating its declarations.
pub fn (mut script Script) prepare_native_function_templates(mut vm VM, start int, limit int) !NativeModuleTemplateBatch {
	if start < 0 || limit <= 0 { return error('Invalid native script template range') }
	if !vm.native_code_cache_is_idle() { return error('Native template preparation requires an idle VM') }
	tier := vm.native_tier or { return NativeModuleTemplateBatch{ done: true } }
	mut cache := tier.persistent or { return NativeModuleTemplateBatch{ done: true } }
	if cache.lookup_only { return NativeModuleTemplateBatch{ next_index: start, done: true } }
	if script.parsed == unsafe { nil } || start > script.parsed.function_table.entries.len {
		return error('Native script template start exceeds the source table')
	}
	mut context := ExecutionContext.create(0, [], 0)
	context.realm = script.realm
	context.lexical_environment = Environment(script.realm.global_environment_record())
	context.variable_environment = context.lexical_environment
	context.script_or_module = ScriptOrModule.from_script(&script)
	vm.push_execution_context_checked(mut context)!
	defer { vm.pop_current_context() }
	source := if cached := script.cached_executable { cached } else { vm.compile_or_load_script(mut script)! }
	return prepare_native_source_templates(mut vm, mut cache, source, script.filename, start, limit, false)
}

fn prepare_native_source_templates(mut vm VM, mut cache NativeCodeCache, source &Executable,
	filename string, start int, limit int, cached_bytecode_only bool) !NativeModuleTemplateBatch {
	parsed := source.parsed_source
	if parsed == unsafe { nil } { return error('Native template preparation requires a parsed source') }
	released := parsed.syntax_released
	if !cached_bytecode_only && !native_template_syntax_on_demand { parsed.ensure_syntax()! }
	table := &parsed.function_table
	count := table.entries.len
	end := if limit > count - start { count } else { start + limit }
	mut result := NativeTemplatePreparation{cached_bytecode_only: cached_bytecode_only}
	if start == 0 { result.prepare_initializers(mut vm, mut cache, source, filename)! }
	for index in start .. end {
		// Released sources still own their function records. Compilation can
		// use a cached executable or restore syntax on the first cache miss.
		data := table.entries[index] or { table.record(index) or { continue } }
		result.prepare_function(mut vm, mut cache, source, data, filename, none)!
	}
	if report_syntax_release && released && parsed.syntax_released && result.prepared != 0 {
		eprintln('LibJS native templates: reused ${result.prepared} bodies with syntax released for ${parsed.source_text.len} source bytes')
	}
	return NativeModuleTemplateBatch{
		next_index: end
		done: end >= count
		prepared: result.prepared
		queued: result.queued
		reused_batch_receipts: result.reused_batch_receipts
		reused_loaded_batch_receipts: result.reused_loaded_batch_receipts
		unsupported: result.unsupported
		deferred: result.deferred
		diagnostics: result.diagnostics
	}
}
