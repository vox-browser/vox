module libjs

fn test_has_property_walks_deep_ordinary_prototypes_without_native_recursion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut root := Object.create(vm.realm(), none)
	key := PropertyName.from_str('present')
	root.define_direct_property(key, Value.from_i32(42), 7)
	mut leaf := root
	for _ in 0 .. 100000 { leaf = Object.create(vm.realm(), leaf) }
	assert leaf.internal_has_property(key)
	assert !leaf.internal_has_property(PropertyName.from_str('missing'))
	assert leaf.has_property_checked(mut vm, key)!
	assert !leaf.has_property_checked(mut vm, PropertyName.from_str('missing'))!
}
