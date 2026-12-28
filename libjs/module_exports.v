// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import processmetrics

const collect_indexed_module_export_names = os.getenv('VOX_LIBJS_COLLECT_INDEXED_EXPORT_NAMES') != '0'
const defer_module_export_resolve_path = os.getenv('VOX_LIBJS_DEFER_EXPORT_RESOLVE_PATH') != '0'
const index_module_namespace_properties = os.getenv('VOX_LIBJS_INDEX_MODULE_NAMESPACE_PROPERTIES') == '1'
const namespace_binding_hints = os.getenv('VOX_LIBJS_NAMESPACE_BINDING_HINTS') != '0'
const trace_namespace_binding_hints = os.getenv('VOX_LIBJS_TRACE_NAMESPACE_HINTS') == '1'
const direct_namespace_values = os.getenv('VOX_LIBJS_DIRECT_NAMESPACE_VALUES') != '0'
const direct_namespace_getters = os.getenv('VOX_LIBJS_DIRECT_NAMESPACE_GETTERS') != '0'
const trace_namespace_getters = os.getenv('VOX_LIBJS_TRACE_NAMESPACE_GETTERS') == '1'
const module_namespace_index_minimum = 16
const ordered_module_namespace = os.getenv('VOX_LIBJS_ORDERED_MODULE_NAMESPACE') != '0'

struct ModuleExportResolve {
	target &SourceTextModule
	name Utf16String
}

struct ResolvedModuleExport {
	target &SourceTextModule
	name Utf16String
	namespace bool
	ambiguous bool
}

fn extend_module_export_resolve_path(visited []ModuleExportResolve, module_record &SourceTextModule, name Utf16String) []ModuleExportResolve {
	mut seen := visited.clone()
	seen << ModuleExportResolve{module_record, name}
	return seen
}

fn (module_record &SourceTextModule) find_imported_source_module(request ModuleRequest) ?&SourceTextModule {
	for loaded in module_record.loaded {
		if module_requests_equal(loaded,request) && loaded.module_record is SourceTextModule { return loaded.module_record }
	}
	return none
}

// SourceTextModule.cpp::ResolveExport, retaining binding identity through aliases
// and star exports rather than copying a value from the exporting environment.
fn (module_record &SourceTextModule) resolve_module_export(name Utf16String,visited []ModuleExportResolve) ?ResolvedModuleExport {
	if visited.len>=4096 || StackInfo.new().size_free()<512*1024 { return none }
	if visited.any(voidptr(it.target)==voidptr(module_record) && it.name==name) { return none }
	// Only a dependency needs the current module in its ancestor list.
	mut seen := ?[]ModuleExportResolve(none)
	if !defer_module_export_resolve_path {
		seen = extend_module_export_resolve_path(visited, module_record, name)
	}
	summary := module_record.module_summary() or { return none }
	for export in summary.statements {
		if export.is_import { continue }
		index := export.named_export_position(name)
		if index < 0 { continue }
		entry := export.exports[index]
		if request := export.module_request {
			target := module_record.find_imported_source_module(request) or { return none }
			if entry.kind==.module_request_all { return ResolvedModuleExport{target:target,namespace:true} }
			original := entry.local_or_import_name or { return none }
			path := seen or { extend_module_export_resolve_path(visited, module_record, name) }
			return target.resolve_module_export(original, path)
		}
		local := entry.local_or_import_name or { return none }
		if binding := summary.find_local_import(local) {
			target := module_record.find_imported_source_module(binding.request) or { return none }
			if original := binding.import_name {
				path := seen or { extend_module_export_resolve_path(visited, module_record, name) }
				return target.resolve_module_export(original, path)
			}
			return ResolvedModuleExport{target:target,namespace:true}
		}
		return ResolvedModuleExport{target:module_record,name:local}
	}
	if name==utf16_string('default') { return none }
	mut star := ?ResolvedModuleExport(none)
	for export in summary.statements {
		if export.is_import { continue }
		if !export.exports.any(it.kind==.module_request_all_but_default) { continue }
		target := module_record.find_imported_source_module(export.module_request or { continue }) or { continue }
		path := seen or {
			extended := extend_module_export_resolve_path(visited, module_record, name)
			seen = extended
			extended
		}
		resolution := target.resolve_module_export(name,path) or { continue }
		if resolution.ambiguous { return resolution }
		if prior := star {
			if voidptr(prior.target)!=voidptr(resolution.target) || prior.name!=resolution.name || prior.namespace!=resolution.namespace {
				return ResolvedModuleExport{target:module_record,ambiguous:true}
			}
		} else { star=resolution }
	}
	return star
}

fn (summary &ModuleSummary) indexed_export_names() ?[]Utf16String {
	mut entries := []ExportEntry{}
	for statement in summary.statements {
		if statement.is_import || statement.exports.len == 0 { continue }
		if entries.len > 0 || statement.export_positions == unsafe { nil }
			|| statement.export_positions.count != statement.exports.len {
			return none
		}
		entries = statement.exports
	}
	if entries.len == 0 { return none }
	// One list with a table entry for every row has distinct names.
	// Star exports still require walking the other modules.
	mut names := []Utf16String{cap: entries.len}
	for entry in entries {
		if entry.kind == .module_request_all_but_default { return none }
		names << (entry.export_name or { return none })
	}
	return names
}

fn (module_record &SourceTextModule) module_export_names(visited []voidptr) []Utf16String {
	if visited.len>=4096 || StackInfo.new().size_free()<512*1024 { return [] }
	if visited.contains(voidptr(module_record)) { return [] }
	summary := module_record.module_summary() or { return [] }
	if collect_indexed_module_export_names {
		if names := summary.indexed_export_names() { return names }
	}
	mut seen := visited.clone();seen << voidptr(module_record)
	mut names := []Utf16String{}
	for export in summary.statements {
		if export.is_import { continue }
		for entry in export.exports {
			// The summary owns these names; namespace keys share them.
			if name := entry.export_name { if !names.contains(name) { names << name } }
			if entry.kind!=.module_request_all_but_default { continue }
			target := module_record.find_imported_source_module(export.module_request or { continue }) or { continue }
			for name in target.module_export_names(seen) { if name!=utf16_string('default') && !names.contains(name) { names << name } }
		}
	}
	return names
}

pub fn (module_record &SourceTextModule) export_value(mut vm VM,name Utf16String) !Value {
	resolution := module_record.resolve_module_export(name,[]) or { return vm.throw_error(.syntax_error,'Module has no export named ${name.str()}') }
	if resolution.ambiguous { return vm.throw_error(.syntax_error,'Ambiguous module export ${name.str()}') }
	return resolution.binding_value(mut vm)
}

fn (resolution ResolvedModuleExport) binding_value(mut vm VM) !Value {
	mut target := unsafe { &SourceTextModule(resolution.target) }
	if resolution.namespace { return Value.from_object(target.get_module_namespace(mut vm)!) }
	mut environment := target.module_environment or { return vm.throw_error(.reference_error,'Module has no environment') }
	return environment.get_binding_value(mut vm,resolution.name,true)
}

// Namespace read adapter. Null prototype, stable identity, sorted live exports,
// read-only writes and non-extensibility are preserved. Its legacy non-throwing
// descriptor boundary uses accessors; full namespace data-descriptor/freeze
// semantics remain a separate Object internal-method migration.
struct ModuleNamespaceProperty {
	key PropertyName
	getter Value
	binding ?&ModuleImportBinding
}

@[inline]
fn (property ModuleNamespaceProperty) descriptor() PropertyDescriptor {
	return PropertyDescriptor{getter: property.getter, setter: js_undefined(), enumerable: true, configurable: false}
}

@[heap]
struct ModuleNamespaceProperties {
	properties []ModuleNamespaceProperty
mut:
	positions PositionTable
}

fn (mut properties ModuleNamespaceProperties) index_properties() {
	if !index_module_namespace_properties || properties.properties.len < module_namespace_index_minimum
		|| properties.properties.len > module_export_index_limit {
		return
	}
	properties.positions.reset_for_entries(properties.properties.len)
	for index, property in properties.properties {
		properties.positions.set(property_lookup_hash(property.key), index)
	}
}

fn (properties &ModuleNamespaceProperties) own_property_keys() []PropertyName {
	return properties.properties.map(it.key)
}

fn (properties &ModuleNamespaceProperties) get_own_property(key PropertyName) ?PropertyDescriptor {
	property := properties.find_export(key) or { return none }
	return property.descriptor()
}

fn (properties &ModuleNamespaceProperties) find_export(key PropertyName) ?ModuleNamespaceProperty {
	if properties.properties.len >= module_namespace_index_minimum && processmetrics.load_stages_enabled() {
		stage := processmetrics.begin_thread_instruction_substage('libjs_module_namespace_lookup')
		defer { stage.finish() }
		return properties.lookup_export(key)
	}
	return properties.lookup_export(key)
}

fn (properties &ModuleNamespaceProperties) lookup_export(key PropertyName) ?ModuleNamespaceProperty {
	if key.is_symbol() { return none }
	if properties.positions.count != 0 {
		index := properties.positions.get(property_lookup_hash(key)) or { return none }
		if properties.properties[index].key.equals(key) {
			return properties.properties[index]
		}
		// A hash collision still requires exact property-key comparison.
	} else if ordered_module_namespace && properties.properties.len >= module_namespace_index_minimum
		&& key.kind == .string_key && key.string_value != unsafe { nil } {
		// Namespace creation emits distinct export names in UTF-16 order.
		// Numeric keys no longer carry their original spelling. If we meet
		// one, finish with exact key comparisons inside the remaining range.
		mut low := 0
		mut high := properties.properties.len
		for low < high {
			mid := low + (high - low) / 2
			candidate := properties.properties[mid].key
			if candidate.kind != .string_key || candidate.string_value == unsafe { nil } {
				for i in low .. high {
					if properties.properties[i].key.equals(key) {
						return properties.properties[i]
					}
				}
				return none
			}
			order := compare_module_names(candidate.string_value, key.string_value)
			if order == 0 { return properties.properties[mid] }
			if order < 0 { low = mid + 1 } else { high = mid }
		}
		return none
	}
	for property in properties.properties {
		if property.key.equals(key) {
			return property
		}
	}
	return none
}

// Compare code units directly, including embedded NUL and surrogate pairs.
fn compare_module_names(a &Utf16String, b &Utf16String) int {
	bound := if a.count < b.count { a.count } else { b.count }
	for i in 0 .. bound {
		delta := int(unsafe { a.units[i] }) - int(unsafe { b.units[i] })
		if delta != 0 { return delta }
	}
	return a.count - b.count
}

fn module_name_less(a Utf16String, b Utf16String) bool {
	return compare_module_names(&a, &b) < 0
}

fn sort_module_namespace_names(mut names []Utf16String) {
	stage := processmetrics.begin_thread_instruction_substage('libjs_module_namespace_sort')
	defer { stage.finish() }
	if ordered_module_namespace && names.len >= module_namespace_index_minimum {
		names.sort_with_compare(compare_module_names)
		return
	}
	for index in 1 .. names.len {
		mut cursor := index
		for cursor > 0 && module_name_less(names[cursor], names[cursor - 1]) {
			names[cursor], names[cursor - 1] = names[cursor - 1], names[cursor]
			cursor--
		}
	}
}

// A named export has the same live target as an indirect import. Retain
// only its slot number, never a value or a pointer into the binding vector.
// Resolve lazily because a cycle can expose a namespace during linking.
// A successful read of a local binding cannot call author code. Revalidate
// the live environment and slot each time. Leave errors to the real getter
// so that exception stacks, profiling and stack limits remain observable.
fn (property &ModuleNamespaceProperty) initialized_value(vm &VM) ?Value {
	$if test { if builtin_profile_enabled { return none } }
	mut binding := property.binding or { return none }
	if native_function_profile_enabled || vm.did_reach_stack_space_limit() { return none }
	stack := &vm.interpreter_stack_
	if stack.top_ + frame_size_in_bytes(0) > stack.limit { return none }
	environment := binding.target.module_environment or { return none }
	slot := binding.direct_target_binding(environment)
	if slot == unsafe { nil } || !slot.initialized { return none }
	return slot.value
}

fn namespace_export_getter(resolved ResolvedModuleExport) (NativeFunctionPointer, ?&ModuleImportBinding) {
	if !namespace_binding_hints || resolved.namespace {
		return fn [resolved] (mut vm VM) !Value { return resolved.binding_value(mut vm) }, none
	}
	mut binding := &ModuleImportBinding{target: resolved.target, target_name: resolved.name}
	getter := fn [mut binding] (mut vm VM) !Value {
		mut environment := binding.target.module_environment or {
			return vm.throw_error(.reference_error, 'Module has no environment')
		}
		previous := binding.target_index
		if binding.direct_target_binding(environment) != unsafe { nil } {
			if trace_namespace_binding_hints && previous >= 0 && previous == binding.target_index {
				eprintln('VOX_NAMESPACE_HINT reused')
			}
			return environment.DeclarativeEnvironment.get_binding_value_direct(mut vm, binding.target_index)
		}
		return environment.get_binding_value(mut vm, binding.target_name, true)
	}
	return getter, ?&ModuleImportBinding(binding)
}

pub fn (mut module_record SourceTextModule) get_module_namespace(mut vm VM) !&Object {
	if namespace := module_record.module_namespace_ { return namespace }
	if module_record.module_status==.unlinked { return vm.throw_error(.internal_error,'Module must be linked before its namespace is observed') }
	mut names := module_record.module_export_names([])
	sort_module_namespace_names(mut names)
	mut object := Object.create(module_record.module_realm,none)
	object.class_name='Module'
	module_record.module_namespace_=object
	mut properties := []ModuleNamespaceProperty{}
	for name in names {
		found := module_record.resolve_module_export(name,[]) or { continue }
		// The getter outlives release_syntax(); own the binding name.
		resolved := ResolvedModuleExport{...found, name: found.name.clone()}
		if resolved.ambiguous { continue }
		key := PropertyName.from_utf16(name)
		// Namespace creation fixes the target binding. Read its current value
		// on every access, including before the target has been initialized.
		behaviour, binding := namespace_export_getter(resolved)
		getter := NativeFunction.create(mut vm,module_record.module_realm,module_record.module_realm.function_prototype,
			behaviour,0,key,'get')
		properties << ModuleNamespaceProperty{key, Value.from_object(getter.object), binding}
	}
	mut namespace_properties := &ModuleNamespaceProperties{properties: properties}
	namespace_properties.index_properties()
	object.mut_exotic_slots().host_properties = namespace_properties
	object.define_direct_property(PropertyName.from_symbol(vm.well_known_symbol_to_string_tag()),Value.from_string(vm.create_string_from_str('Module')),0)
	object.internal_prevent_extensions()
	return object
}
