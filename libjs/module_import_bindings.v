// SPDX-License-Identifier: BSD-2-Clause
module libjs

// Runtime/ModuleEnvironment.cpp::CreateImportBinding / GetBindingValue.
struct ModuleImportBinding {
	name Utf16String
	target &SourceTextModule
	target_name Utf16String
mut:
	// The target binding's index in the target module's environment, once read.
	target_index int = -1
}

const module_import_index_minimum = 8

fn (mut environment ModuleEnvironment) index_import_bindings() {
	if environment.imports.len < module_import_index_minimum { return }
	// The import list is complete at the end of linking. Keep its order and
	// positions, which existing binding coordinates can refer to.
	environment.import_positions.reset_for_entries(environment.imports.len)
	for position, binding in environment.imports {
		key := binding_lookup_hash(binding.name)
		environment.import_positions.set(key, position)
	}
}

fn (environment &ModuleEnvironment) find_import_binding(name Utf16String) int {
	if environment.import_positions.count != 0 {
		position := environment.import_positions.get(binding_lookup_hash(name)) or { return -1 }
		if unsafe { environment.imports[position].name } == name { return position }
		// A collision shares one table slot. Look for the exact spelling.
	}
	for position, binding in environment.imports {
		if binding.name == name { return position }
	}
	return -1
}

pub fn (environment &ModuleEnvironment) has_binding(mut vm VM, name Utf16String) !(bool, ?int) {
	if environment.find_import_binding(name) >= 0 { return true,none }
	return environment.DeclarativeEnvironment.has_binding(mut vm,name)
}

pub fn (mut environment ModuleEnvironment) get_binding_value(mut vm VM,name Utf16String,strict bool) !Value {
	position := environment.find_import_binding(name)
	if position >= 0 { return environment.import_value(mut vm, position) }
	return environment.DeclarativeEnvironment.get_binding_value(mut vm,name,strict)
}

pub fn (mut environment ModuleEnvironment) set_mutable_binding(mut vm VM,name Utf16String,value Value,strict bool) ! {
	if environment.find_import_binding(name) >= 0 { return vm.throw_error(.type_error,'Cannot assign to imported binding ${name.str()}') }
	environment.DeclarativeEnvironment.set_mutable_binding(mut vm,name,value,strict)!
}

struct ImportEntryNames {
	local_name  Utf16String
	import_name ?Utf16String
}

fn (mut module_record SourceTextModule) initialize_module_imports(mut vm VM,mut environment ModuleEnvironment) ! {
	summary := module_record.module_summary() or { return error('Missing module program') }
	for data in summary.statements {
		if !data.is_import { continue }
		mut target := module_record.imported_source_module(mut vm,data.module_request or { return error('Missing import declaration') })!
		for import_entry in data.imports {
			// The summary owns these names, independently of the syntax.
			entry := ImportEntryNames{local_name: import_entry.local_name, import_name: import_entry.import_name}
			if name := entry.import_name {
				resolution := target.resolve_module_export(name,[]) or { return vm.throw_error(.syntax_error,'Module has no export named ${name.str()}') }
				if resolution.ambiguous { return vm.throw_error(.syntax_error,'Ambiguous module export ${name.str()}') }
				if resolution.namespace {
					mut actual := unsafe { &SourceTextModule(resolution.target) }
					environment.create_immutable_binding(mut vm,entry.local_name,true)!
					environment.initialize_binding(mut vm,entry.local_name,Value.from_object(actual.get_module_namespace(mut vm)!),.normal)!
				} else {
					environment.imports << ModuleImportBinding{name: entry.local_name, target: resolution.target, target_name: resolution.name.clone()}
				}
			} else {
				environment.create_immutable_binding(mut vm,entry.local_name,true)!
				environment.initialize_binding(mut vm,entry.local_name,Value.from_object(target.get_module_namespace(mut vm)!),.normal)!
			}
		}
	}
	environment.index_import_bindings()
}
