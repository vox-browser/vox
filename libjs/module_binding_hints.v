module libjs

// A module environment keeps its declarations (and namespace imports) in its
// DeclarativeEnvironment bindings and its named imports, which are indirect
// bindings, in `imports`; the two never share a name. Binding coordinate hints
// cover both kinds: an import's hint carries module_import_hint and its
// position in `imports`, and the import remembers its target binding's index.
const module_import_hint = u32(0x800000)
const module_import_position_mask = binding_hint_index_mask & ~module_import_hint

fn (environment &ModuleEnvironment) hinted_binding_matches(index u32, name &Utf16String) bool {
	if index & module_import_hint == 0 {
		return environment.DeclarativeEnvironment.hinted_binding_matches(int(index), name)
	}
	position := int(index & module_import_position_mask)
	if position >= environment.imports.len { return false }
	import_name := unsafe { &environment.imports[position].name }
	return import_name.len() == name.len()
		&& (import_name.as_slice().data == name.as_slice().data || utf16_equals(import_name.as_slice(), name.as_slice()))
}

// GetBindingValue for a binding hinted_binding_matches() confirmed.
fn (mut environment ModuleEnvironment) hinted_binding_value(mut vm VM, index u32) !Value {
	if index & module_import_hint == 0 {
		return environment.DeclarativeEnvironment.get_binding_value_direct(mut vm, int(index))
	}
	return environment.import_value(mut vm, int(index & module_import_position_mask))
}

// GetBindingValue of an indirect binding reads the target module's binding,
// whose position the import keeps once found.
fn (mut environment ModuleEnvironment) import_value(mut vm VM, position int) !Value {
	mut binding := unsafe { &environment.imports[position] }
	mut target := binding.target.module_environment or {
		return vm.throw_error(.reference_error, 'Imported module has no environment')
	}
	if binding.direct_target_binding(target) != unsafe { nil } {
		return target.DeclarativeEnvironment.get_binding_value_direct(mut vm, binding.target_index)
	}
	return target.get_binding_value(mut vm, binding.target_name, true)
}

// Resolve a concrete target slot without reading its value or throwing. The
// caller still checks initialization and takes the ordinary path if needed.
fn (mut binding ModuleImportBinding) direct_target_binding(target &ModuleEnvironment) &DeclarativeBinding {
	declarative := &target.DeclarativeEnvironment
	slot := declarative.hinted_binding(binding.target_index, &binding.target_name)
	if slot != unsafe { nil } { return slot }
	index := declarative.find_binding_index(binding.target_name)
	if index < 0 { return unsafe { nil } }
	binding.target_index = index
	return unsafe { &DeclarativeBinding(declarative.bindings.data) + index }
}

fn (environment &ModuleEnvironment) native_import_binding(position int) &DeclarativeBinding {
	mut binding := unsafe { &ModuleImportBinding(environment.imports.data) + position }
	target := binding.target.module_environment or { return unsafe { nil } }
	return binding.direct_target_binding(target)
}
