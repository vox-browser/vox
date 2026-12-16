// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn epoch_run(mut vm VM, source string) {
	mut script := Script.parse(source, vm.realm(), 'intrinsic-epoch.js', unsafe { nil }) or { panic(err) }
	vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 1000000 }) or { panic(err) }
}

// A watched intrinsic bumps the epoch on every mutation path that can change a
// prototype lookup: ordinary set, define, delete and setPrototypeOf. Ordinary
// objects and array element writes stay free so the guard remains useful.
fn test_intrinsic_epoch_changes_only_for_watched_mutations() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	// Array.prototype is watched by realm setup (collection_intrinsics.v).
	start := vm.intrinsic_epoch
	epoch_run(mut vm, 'var o = {}; o.x = 1; var a = []; a.push(2); a[0] = 3')
	assert vm.intrinsic_epoch == start
	epoch_run(mut vm, 'Array.prototype.push = 1')
	assert vm.intrinsic_epoch > start
	before_define := vm.intrinsic_epoch
	epoch_run(mut vm, 'Object.defineProperty(Array.prototype, "extra", {value: 2, configurable: true})')
	assert vm.intrinsic_epoch > before_define
	before_delete := vm.intrinsic_epoch
	epoch_run(mut vm, 'delete Array.prototype.extra')
	assert vm.intrinsic_epoch > before_delete
	before_set_prototype := vm.intrinsic_epoch
	epoch_run(mut vm, 'Object.setPrototypeOf(Array.prototype, Object.prototype)')
	assert vm.intrinsic_epoch > before_set_prototype
	// An unwatched intrinsic is not tracked.
	before_string := vm.intrinsic_epoch
	epoch_run(mut vm, 'String.prototype.extra = 1')
	assert vm.intrinsic_epoch == before_string
}

// The guarded push identity is only usable while the receiver still resolves
// through the watched prototype and that prototype has not been mutated.
fn test_guarded_array_push_requires_stable_identity() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('var a = []; a', vm.realm(), 'guard.js', unsafe { nil }) or { panic(err) }
	result := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 1000000 }) or { panic(err) }
	array := result.as_object()
	key := PropertyName.from_str('push')
	assert vm.guarded_array_push(array, key) != none
	// A different prototype is rejected without an epoch change.
	epoch_run(mut vm, 'Object.setPrototypeOf(a, {})')
	assert vm.guarded_array_push(array, key) == none
	epoch_run(mut vm, 'Object.setPrototypeOf(a, Array.prototype)')
	assert vm.guarded_array_push(array, key) != none
	// A shadowing own property is rejected.
	epoch_run(mut vm, 'a.push = 1')
	assert vm.guarded_array_push(array, key) == none
	epoch_run(mut vm, 'delete a.push')
	// A mutated intrinsic is rejected even with the original prototype.
	epoch_run(mut vm, 'Array.prototype.push = 1')
	assert vm.guarded_array_push(array, key) == none
}

fn epoch_after(source string) u64 {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	start := vm.intrinsic_epoch
	epoch_run(mut vm, source)
	return vm.intrinsic_epoch - start
}

// Every ordinary mutation route on a watched prototype must invalidate guards.
// Each case runs in a fresh realm because some of them destroy Array.prototype.
fn test_every_intrinsic_mutation_route_invalidates() {
	for source in [
		'Array.prototype.push = 1',
		'Object.defineProperty(Array.prototype, "extra", {value: 2, configurable: true})',
		'Reflect.defineProperty(Array.prototype, "push", {value: 1})',
		'delete Array.prototype.push',
		'Object.setPrototypeOf(Array.prototype, Object.prototype)',
		'Array.prototype[0] = 1',
		'Object.assign(Array.prototype, {assigned: 1})',
		'Array.prototype.length = 0',
		'Object.freeze(Array.prototype)',
	] {
		assert epoch_after(source) > 0, source
	}
}
