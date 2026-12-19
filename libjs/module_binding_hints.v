module libjs
import platform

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
	position := u64(index & module_import_position_mask)
	return position < u64(environment.imports.len)
		&& unsafe { (&ModuleImportBinding(environment.imports.data) + position).matches_local_name(name) }
}

@[inline]
fn (binding &ModuleImportBinding) matches_local_name(name &Utf16String) bool {
	return binding.name.count == name.count && utf16_spans_equal(binding.name.units, name.units, name.count)
}

// Borrow the validated import record through target-slot resolution.
fn (environment &ModuleEnvironment) native_hinted_import_binding(index u32, name &Utf16String) &DeclarativeBinding {
	position := u64(index & module_import_position_mask)
	if position >= u64(environment.imports.len) { return unsafe { platform.null_reference[DeclarativeBinding]() } }
	mut binding := unsafe { &ModuleImportBinding(environment.imports.data) + position }
	if !binding.matches_local_name(name) {
		return unsafe { platform.null_reference[DeclarativeBinding]() }
	}
	return binding.native_target_binding()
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
	if index < 0 { return unsafe { platform.null_reference[DeclarativeBinding]() } }
	binding.target_index = index
	return unsafe { &DeclarativeBinding(declarative.bindings.data) + index }
}

fn (environment &ModuleEnvironment) native_import_binding(position int) &DeclarativeBinding {
	mut binding := unsafe { &ModuleImportBinding(environment.imports.data) + position }
	return binding.native_target_binding()
}

@[inline]
fn (mut binding ModuleImportBinding) native_target_binding() &DeclarativeBinding {
	target := binding.target.module_environment or { return unsafe { platform.null_reference[DeclarativeBinding]() } }
	return binding.direct_target_binding(target)
}
