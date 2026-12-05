module platform

import os

struct JsHeapScopeRecord {
mut:
	next  &JsHeapScopeRecord = unsafe { nil }
	words [60]u64
}

@[heap]
struct JsHeapScopeRoots {
mut:
	records []voidptr
}

fn js_heap_scopes_enabled() bool {
	$if vox_js_heap ? {
		if js_heap_enter() != 0 { js_heap_leave(1) }
		return js_heap_enabled()
	}
	return false
}

// A permanent list of every record, as permanent memory often keeps.
@[noinline]
fn js_heap_scope_fill(storage &RetainedArena, count int, value u64) &JsHeapScopeRoots {
	persistent := enter_persistent()
	mut roots := &JsHeapScopeRoots{}
	leave_persistent(persistent)
	mut owner := unsafe { &RetainedArena(storage) }
	mut scope := owner.enter_nested()
	mut previous := unsafe { &JsHeapScopeRecord(nil) }
	mut records := []voidptr{cap: count}
	for index in 0 .. count {
		mut record := &JsHeapScopeRecord{ next: previous }
		record.words[0] = value + u64(index)
		previous = unsafe { record }
		records << voidptr(record)
	}
	scope.finish()
	again := enter_persistent()
	roots.records = records.clone()
	leave_persistent(again)
	return roots
}

fn js_heap_scope_check(roots &JsHeapScopeRoots, value u64) {
	for index, pointer in roots.records {
		record := unsafe { &JsHeapScopeRecord(pointer) }
		assert record.words[0] == value + u64(index)
		assert (record.next == unsafe { nil }) == (index == 0)
	}
}

fn js_heap_scope_open() &RetainedArena {
	mut storage := new_retained_arena('collected scope test')
	assert js_heap_collect_arena(storage.arena)
	return storage
}

// Sets a record's next to a JavaScript object that nothing else refers to.
@[noinline]
fn js_heap_scope_set_next(pointer voidptr) {
	entered := js_heap_enter()
	unsafe {
		(&JsHeapScopeRecord(pointer)).next = &JsHeapScopeRecord(vcalloc(int(sizeof(JsHeapScopeRecord))))
	}
	js_heap_leave(entered)
}

@[noinline]
fn js_heap_scope_link(roots &JsHeapScopeRoots) ([]voidptr, []voidptr) {
	mut objects := []voidptr{}
	mut nodes := []voidptr{}
	for index in 0 .. roots.records.len {
		js_heap_scope_set_next(roots.records[index])
		objects << js_heap_weak_cell_new(unsafe { voidptr((&JsHeapScopeRecord(roots.records[index])).next) })
		nodes << js_heap_weak_cell_new(roots.records[index])
	}
	return objects, nodes
}

fn js_heap_scope_live(cells []voidptr) int {
	mut live := 0
	for cell in cells {
		if js_heap_weak_cell_read(cell) != unsafe { nil } { live++ }
	}
	return live
}

@[noinline]
fn js_heap_scope_clear_stack(depth int) u64 {
	mut words := [512]u64{}
	words[depth % 512] = u64(depth)
	return if depth == 0 { words[0] } else { words[depth % 512] + js_heap_scope_clear_stack(depth - 1) }
}

@[noinline]
fn js_heap_scope_mixed_records(storage &RetainedArena) (&JsHeapScopeRoots, []voidptr) {
	persistent := enter_persistent()
	mut roots := &JsHeapScopeRoots{records: []voidptr{cap: 2048}}
	mut dropped := []voidptr{cap: 2048}
	leave_persistent(persistent)
	mut owner := unsafe { &RetainedArena(storage) }
	mut scope := owner.enter_nested()
	for index in 0 .. 4096 {
		mut record := &JsHeapScopeRecord{}
		record.words[0] = 700 + u64(index)
		if index % 2 == 0 {
			roots.records << voidptr(record)
		} else {
			dropped << js_heap_weak_cell_new(voidptr(record))
		}
	}
	scope.finish()
	return roots, dropped
}

fn test_normal_collection_preserves_live_owners_in_partially_marked_blocks() {
	if !js_heap_scopes_enabled() { return }
	mut storage := js_heap_scope_open()
	roots, dropped := js_heap_scope_mixed_records(storage)
	first_live := js_heap_weak_cell_new(roots.records[0])
	assert !js_heap_has_retired()
	assert js_heap_scope_clear_stack(40) > 0
	js_heap_collect()
	assert js_heap_scope_live(dropped) < 32
	for index, pointer in roots.records {
		assert storage.arena.contains(pointer)
		assert unsafe { (&JsHeapScopeRecord(pointer)).words[0] } == 700 + 2 * u64(index)
	}
	objects := js_heap_scope_js_fill(4096, 900)
	js_heap_scope_js_check(objects, 900, storage)
	storage.release()
	js_heap_collect()
	assert js_heap_weak_cell_read(first_live) == unsafe { nil }
	js_heap_scope_js_check(objects, 900, storage)
	// Other tests may reuse these addresses.
	for kept in [roots, objects] {
		unsafe { vmemset(kept.records.data, 0, kept.records.len * int(sizeof(voidptr))) }
	}
}

fn test_weak_references_and_dependents_go_with_the_scope() {
	if !js_heap_scopes_enabled() { return }
	mut storage := js_heap_scope_open()
	roots := js_heap_scope_fill(storage, 100, 1)
	objects, nodes := js_heap_scope_link(roots)
	assert js_heap_scope_clear_stack(40) > 0
	js_heap_collect()
	assert js_heap_scope_live(objects) == 100 && js_heap_scope_live(nodes) == 100
	storage.release()
	assert js_heap_scope_clear_stack(40) > 0
	js_heap_collect()
	assert js_heap_scope_live(nodes) == 0
	// The stack is scanned conservatively.
	assert js_heap_scope_live(objects) < 10
}

fn test_a_released_scope_is_freed_although_permanent_memory_points_into_it() {
	if !js_heap_scopes_enabled() { return }
	base := js_heap_collect()
	mut storage := js_heap_scope_open()
	roots := js_heap_scope_fill(storage, 20_000, 1000)
	open := js_heap_collect()
	assert open - base > 9_000_000
	js_heap_scope_check(roots, 1000)
	assert !js_heap_has_retired()
	storage.release()
	assert js_heap_has_retired()
	// Until the collection the objects are intact, whatever is released.
	js_heap_scope_check(roots, 1000)
	left := js_heap_collect()
	assert !js_heap_has_retired()
	assert left - base < 1_000_000, '${left - base} of ${open - base} bytes stayed'
	assert roots.records.len == 20_000
}

fn test_scopes_are_separate() {
	if !js_heap_scopes_enabled() { return }
	mut first := js_heap_scope_open()
	mut second := js_heap_scope_open()
	a := js_heap_scope_fill(first, 5000, 7)
	b := js_heap_scope_fill(second, 5000, 900)
	assert first.arena.contains(a.records[17]) && !first.arena.contains(b.records[17])
	assert second.arena.contains(b.records[17]) && !second.arena.contains(a.records[17])
	// Interior pointers count; JavaScript's own objects belong to no scope.
	assert first.arena.contains(unsafe { voidptr(&u8(a.records[3]) + 100) })
	entered := js_heap_enter()
	other := []u64{len: 100}
	js_heap_leave(entered)
	assert js_heap_keeps(other.data) && js_heap_owns(a.records[17]) && !js_heap_keeps(a.records[17])
	assert !js_heap_keeps(unsafe { nil })
	assert js_heap_owns(other.data) && !first.arena.contains(other.data) && !second.arena.contains(other.data)
	first.release()
	js_heap_collect()
	js_heap_scope_check(b, 900)
	assert second.arena.contains(b.records[17])
	// New objects of the surviving scope do not disturb the old ones.
	c := js_heap_scope_fill(second, 5000, 50_000)
	js_heap_collect()
	js_heap_scope_check(b, 900)
	js_heap_scope_check(c, 50_000)
	second.release()
	js_heap_collect()
}

fn test_collected_scope_keeps_an_ordinary_prefix_and_collects_later_allocations() {
	if !js_heap_scopes_enabled() || os.getenv('VOX_JS_HEAP_DOCUMENT') == '0' { return }
	mut storage := new_retained_arena('collected scope with an ordinary prefix')
	assert js_heap_collect_arena_with_reserve(storage.arena, 512)
	mut scope := storage.enter_nested()
	prefix := unsafe { malloc_noscan(128) }
	// A request that no longer fits switches the rest of the scope to libgc.
	spill := unsafe { malloc_noscan(512) }
	later := unsafe { malloc_noscan(32) }
	scope.finish()
	assert storage.arena.contains(prefix)
	assert !js_heap_owns(prefix)
	assert js_heap_arena_owns(storage.arena, spill)
	assert js_heap_arena_owns(storage.arena, later)
	spill_cell := js_heap_weak_cell_new(spill)
	storage.release()
	js_heap_collect()
	assert js_heap_weak_cell_read(spill_cell) == unsafe { nil }

	mut prefix_only := new_retained_arena('collected scope within its reserve')
	assert js_heap_collect_arena_with_reserve(prefix_only.arena, 512)
	mut prefix_scope := prefix_only.enter_nested()
	block := unsafe { malloc_noscan(64) }
	prefix_scope.finish()
	assert prefix_only.arena.contains(block) && !js_heap_owns(block)
	prefix_only.release()
	assert !js_heap_has_retired()
}

fn test_slots_are_reused_only_after_a_collection() {
	if !js_heap_scopes_enabled() { return }
	mut scopes := []&RetainedArena{}
	for {
		mut storage := new_retained_arena('collected scope test')
		if !js_heap_collect_arena(storage.arena) {
			storage.release()
			break
		}
		scopes << storage
		assert scopes.len <= 8
	}
	assert scopes.len == 8
	roots := js_heap_scope_fill(scopes[3], 1000, 1)
	for index, mut storage in scopes {
		if index != 3 { storage.release() }
	}
	mut early := new_retained_arena('collected scope test')
	assert !js_heap_collect_arena(early.arena)
	assert !js_heap_routes(early.arena)
	early.release()
	js_heap_collect()
	js_heap_scope_check(roots, 1)
	mut late := js_heap_scope_open()
	more := js_heap_scope_fill(late, 1000, 77)
	js_heap_collect()
	js_heap_scope_check(roots, 1)
	js_heap_scope_check(more, 77)
	late.release()
	mut kept := scopes[3]
	kept.release()
	js_heap_collect()
}

fn test_large_objects_of_a_scope_are_freed() {
	if !js_heap_scopes_enabled() { return }
	base := js_heap_collect()
	mut storage := js_heap_scope_open()
	mut scope := storage.enter_nested()
	mut large := [][]u64{}
	for number in 0 .. 20 {
		mut values := []u64{len: 100_000}
		values[99_999] = u64(number)
		large << values
	}
	scope.finish()
	again := enter_persistent()
	stale := large.map(voidptr(it.data))
	leave_persistent(again)
	assert js_heap_collect() - base > 15_000_000
	for index in 0 .. 20 { assert large[index][99_999] == u64(index) }
	storage.release()
	assert js_heap_collect() - base < 1_000_000
	assert stale.len == 20
}

fn test_documents_opened_in_turn_do_not_accumulate() {
	if !js_heap_scopes_enabled() { return }
	base := js_heap_collect()
	for round in 0 .. 30 {
		mut storage := js_heap_scope_open()
		roots := js_heap_scope_fill(storage, 5000, u64(round))
		js_heap_scope_check(roots, u64(round))
		storage.release()
		js_heap_collect()
	}
	assert js_heap_bytes() - base < 4_000_000
}

@[noinline]
fn js_heap_scope_js_fill(count int, value u64) &JsHeapScopeRoots {
	persistent := enter_persistent()
	mut roots := &JsHeapScopeRoots{ records: []voidptr{cap: count} }
	leave_persistent(persistent)
	for index in 0 .. count {
		entered := js_heap_enter()
		unsafe {
			mut record := &JsHeapScopeRecord(vcalloc(int(sizeof(JsHeapScopeRecord))))
			record.words[0] = value + u64(index)
			roots.records << voidptr(record)
		}
		js_heap_leave(entered)
	}
	return roots
}

fn js_heap_scope_js_check(roots &JsHeapScopeRoots, value u64, storage &RetainedArena) {
	for index, pointer in roots.records {
		assert unsafe { (&JsHeapScopeRecord(pointer)).words[0] } == value + u64(index)
		assert js_heap_keeps(pointer)
		assert storage.arena.scope == unsafe { nil } || !storage.arena.contains(pointer)
	}
}

// Pages and JavaScript share the heap's blocks.
fn test_objects_interleaved_in_blocks_keep_their_owners() {
	if !js_heap_scopes_enabled() { return }
	mut first := js_heap_scope_open()
	mut second := js_heap_scope_open()
	mut objects := []&JsHeapScopeRoots{}
	mut a := []&JsHeapScopeRoots{}
	mut b := []&JsHeapScopeRoots{}
	for round in 0 .. 200 {
		a << js_heap_scope_fill(first, 5, u64(round) * 10)
		objects << js_heap_scope_js_fill(5, u64(round) * 100)
		b << js_heap_scope_fill(second, 5, u64(round) * 1000)
	}
	js_heap_collect()
	for round in 0 .. 200 {
		for pointer in a[round].records { assert first.arena.contains(pointer) && !second.arena.contains(pointer) }
		for pointer in b[round].records { assert second.arena.contains(pointer) && !first.arena.contains(pointer) }
	}
	first.release()
	js_heap_collect()
	for round in 0 .. 200 {
		js_heap_scope_js_check(objects[round], u64(round) * 100, second)
		js_heap_scope_check(b[round], u64(round) * 1000)
		for pointer in b[round].records { assert second.arena.contains(pointer) }
	}
	second.release()
	js_heap_collect()
	for round in 0 .. 200 { js_heap_scope_js_check(objects[round], u64(round) * 100, second) }
}

// What a page dropped while it lived is reused for JavaScript and other pages.
fn test_reused_memory_does_not_keep_its_owner() {
	if !js_heap_scopes_enabled() { return }
	mut storage := js_heap_scope_open()
	for _ in 0 .. 4 {
		mut garbage := js_heap_scope_fill(storage, 10_000, 3)
		unsafe { vmemset(garbage.records.data, 0, garbage.records.len * int(sizeof(voidptr))) }
		assert js_heap_scope_clear_stack(40) > 0
		js_heap_collect()
	}
	objects := js_heap_scope_js_fill(10_000, 70)
	js_heap_scope_js_check(objects, 70, storage)
	kept := js_heap_scope_fill(storage, 100, 5)
	storage.release()
	js_heap_collect()
	js_heap_scope_js_check(objects, 70, storage)
	mut other := js_heap_scope_open()
	more := js_heap_scope_fill(other, 10_000, 8)
	for pointer in more.records { assert other.arena.contains(pointer) }
	js_heap_scope_js_check(objects, 70, other)
	js_heap_collect()
	js_heap_scope_check(more, 8)
	other.release()
	js_heap_collect()
	js_heap_scope_js_check(objects, 70, other)
	assert kept.records.len == 100
}

// A freed block can come back with objects of another size.
fn test_blocks_change_their_object_size() {
	if !js_heap_scopes_enabled() { return }
	for round in 0 .. 6 {
		mut storage := js_heap_scope_open()
		mut scope := storage.enter_nested()
		mut values := [][]u64{}
		size := [2, 100, 7, 40, 3, 900][round]
		for number in 0 .. 5000 {
			mut value := []u64{len: size}
			value[size - 1] = u64(number)
			values << value
		}
		scope.finish()
		js_heap_collect()
		for number in 0 .. 5000 {
			assert values[number][size - 1] == u64(number)
			assert storage.arena.contains(unsafe { voidptr(&values[number][size - 1]) })
		}
		storage.release()
		js_heap_collect()
	}
}
