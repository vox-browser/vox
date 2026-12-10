// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause

// Translation of web_locks/lock_table.rs at Ladybird 9f3d7339b237.
// Only plain records cross threads. All retained records and string bytes use
// the C allocator, so they cannot belong to a worker's GC or preallocated arena.
// Promises, callbacks, signals and Lock objects stay in their owning manager.
@[has_globals]
module weblocks

#include "@DIR/shared_lock_mutex.h"

fn C.vox_web_locks_lock()
fn C.vox_web_locks_unlock()

struct SharedLockEntry {
	id        u64
	owner_id  u64
	mode      LockMode
	client_id string
mut:
	next &SharedLockEntry = unsafe { nil }
}

struct SharedLockResource {
	storage_key string
	name        string
mut:
	held    &SharedLockEntry    = unsafe { nil }
	pending &SharedLockEntry    = unsafe { nil }
	next    &SharedLockResource = unsafe { nil }
}

enum LockNoticeKind {
	grant
	steal
}

struct SharedLockNotice {
	id   u64
	kind LockNoticeKind
mut:
	next &SharedLockNotice = unsafe { nil }
}

struct SharedLockOwner {
	id       u64
	agent_id u64
mut:
	notices &SharedLockNotice = unsafe { nil }
	next    &SharedLockOwner  = unsafe { nil }
}

struct SharedLockAgent {
	id u64
mut:
	next &SharedLockAgent = unsafe { nil }
}

struct SharedLockSnapshotEntry {
	name      string
	mode      LockMode
	client_id string
	held      bool
mut:
	next &SharedLockSnapshotEntry = unsafe { nil }
}

struct SharedLockTable {
mut:
	next_id   u64
	agents    &SharedLockAgent    = unsafe { nil }
	owners    &SharedLockOwner    = unsafe { nil }
	resources &SharedLockResource = unsafe { nil }
}

__global web_locks_table = SharedLockTable{}

enum SharedLockRequestOutcome {
	enqueued
	not_grantable
	agent_ended
}

// The caller owns the mutex. A global scalar, unlike a V map or array created
// by the first requesting worker, has no thread/arena allocation lifetime.
fn next_lock_id_locked() u64 {
	web_locks_table.next_id++
	assert web_locks_table.next_id != 0
	return web_locks_table.next_id
}

fn next_lock_entry_id() u64 {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	return next_lock_id_locked()
}

fn create_lock_agent_locked() u64 {
	id := next_lock_id_locked()
	mut agent := unsafe { &SharedLockAgent(C.malloc(sizeof(SharedLockAgent))) }
	assert !isnil(agent)
	unsafe { *agent = SharedLockAgent{ id: id, next: web_locks_table.agents } }
	web_locks_table.agents = agent
	return id
}

// An embedding creates one id for an agent and passes it to each of its
// environments. Agent ids cannot be reused after terminate_lock_agent().
pub fn create_lock_agent() u64 {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	return create_lock_agent_locked()
}

fn lock_agent_active_locked(id u64) bool {
	mut agent := web_locks_table.agents
	for !isnil(agent) {
		if agent.id == id { return true }
		agent = agent.next
	}
	return false
}

// An embedding may give multiple environments one agent id. Delivery is
// partitioned by manager id so one environment never consumes another's GC
// objects or notices, even when their event loop runs on the same thread.
fn register_lock_owner(agent_id u64) (u64, u64) {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	actual_agent_id := if agent_id == 0 { create_lock_agent_locked() } else { agent_id }
	if !lock_agent_active_locked(actual_agent_id) { return 0, actual_agent_id }
	id := next_lock_id_locked()
	mut owner := unsafe { &SharedLockOwner(C.malloc(sizeof(SharedLockOwner))) }
	assert !isnil(owner)
	unsafe {
		*owner = SharedLockOwner{
			id:       id
			agent_id: actual_agent_id
			next:     web_locks_table.owners
		}
	}
	web_locks_table.owners = owner
	return id, actual_agent_id
}

fn find_lock_owner_locked(owner_id u64) &SharedLockOwner {
	mut owner := web_locks_table.owners
	for !isnil(owner) {
		if owner.id == owner_id { return owner }
		owner = owner.next
	}
	return unsafe { nil }
}

fn lock_owner_active(owner_id u64) bool {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	return !isnil(find_lock_owner_locked(owner_id))
}

@[manualfree]
fn copy_shared_lock_string(value string) string {
	bytes := unsafe { &u8(C.malloc(uint(value.len) + 1)) }
	assert !isnil(bytes)
	unsafe {
		C.memcpy(bytes, value.str, uint(value.len))
		bytes[value.len] = 0
		return tos(bytes, value.len)
	}
}

fn find_lock_resource_locked(key string, name string) &SharedLockResource {
	mut resource := web_locks_table.resources
	for !isnil(resource) {
		if resource.storage_key == key && resource.name == name { return resource }
		resource = resource.next
	}
	return unsafe { nil }
}

@[manualfree]
fn get_lock_resource_locked(key string, name string) &SharedLockResource {
	resource := find_lock_resource_locked(key, name)
	if !isnil(resource) { return resource }
	mut created := unsafe { &SharedLockResource(C.malloc(sizeof(SharedLockResource))) }
	assert !isnil(created)
	unsafe {
		*created = SharedLockResource{
			storage_key: copy_shared_lock_string(key)
			name:        copy_shared_lock_string(name)
			next:        web_locks_table.resources
		}
	}
	web_locks_table.resources = created
	return created
}

fn free_shared_lock_entry(entry &SharedLockEntry) {
	unsafe {
		C.free(entry.client_id.str)
		C.free(entry)
	}
}

fn prune_lock_resources_locked() {
	mut previous := unsafe { &SharedLockResource(nil) }
	mut resource := web_locks_table.resources
	for !isnil(resource) {
		next := resource.next
		if isnil(resource.held) && isnil(resource.pending) {
			if isnil(previous) { web_locks_table.resources = next } else { previous.next = next }
			unsafe {
				C.free(resource.storage_key.str)
				C.free(resource.name.str)
				C.free(resource)
			}
		} else {
			previous = resource
		}
		resource = next
	}
}

fn notify_lock_owner_locked(owner_id u64, kind LockNoticeKind, id u64) {
	mut owner := find_lock_owner_locked(owner_id)
	if isnil(owner) { return }
	mut notice := unsafe { &SharedLockNotice(C.malloc(sizeof(SharedLockNotice))) }
	assert !isnil(notice)
	unsafe { *notice = SharedLockNotice{ id: id, kind: kind } }
	if isnil(owner.notices) {
		owner.notices = notice
	} else {
		mut last := owner.notices
		for !isnil(last.next) { last = last.next }
		last.next = notice
	}
}

fn lock_owner_has_notices(owner_id u64) bool {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	owner := find_lock_owner_locked(owner_id)
	return !isnil(owner) && !isnil(owner.notices)
}

fn take_lock_notice(owner_id u64) ?(LockNoticeKind, u64) {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	mut owner := find_lock_owner_locked(owner_id)
	if isnil(owner) || isnil(owner.notices) { return none }
	notice := owner.notices
	owner.notices = notice.next
	kind := notice.kind
	id := notice.id
	unsafe { C.free(notice) }
	return kind, id
}

fn can_grant_lock_locked(resource &SharedLockResource, id u64, mode LockMode) bool {
	if !isnil(resource.pending) && resource.pending.id != id { return false }
	mut held := resource.held
	for !isnil(held) {
		if mode == .exclusive || held.mode == .exclusive { return false }
		held = held.next
	}
	return true
}

fn shared_lock_is_grantable(key string, name string, id u64, mode LockMode, owner_id u64) bool {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	if isnil(find_lock_owner_locked(owner_id)) { return false }
	resource := find_lock_resource_locked(key, name)
	return isnil(resource) || can_grant_lock_locked(resource, id, mode)
}

fn process_shared_lock_queue_locked(mut resource SharedLockResource) {
	for !isnil(resource.pending) {
		mut entry := resource.pending
		if !can_grant_lock_locked(resource, entry.id, entry.mode) { break }
		resource.pending = entry.next
		entry.next = unsafe { nil }
		if isnil(resource.held) {
			resource.held = entry
		} else {
			mut last := resource.held
			for !isnil(last.next) { last = last.next }
			last.next = entry
		}
		notify_lock_owner_locked(entry.owner_id, .grant, entry.id)
	}
}

fn process_shared_lock_queue(key string, name string) {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	mut resource := find_lock_resource_locked(key, name)
	if !isnil(resource) { process_shared_lock_queue_locked(mut resource) }
	prune_lock_resources_locked()
}

@[manualfree]
fn request_shared_lock(key string, request &LockRequest, owner_id u64) SharedLockRequestOutcome {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	if isnil(find_lock_owner_locked(owner_id)) { return .agent_ended }
	mut resource := get_lock_resource_locked(key, request.name_)
	if request.if_available && !can_grant_lock_locked(resource, request.id_, request.mode_) {
		return .not_grantable
	}
	mut entry := unsafe { &SharedLockEntry(C.malloc(sizeof(SharedLockEntry))) }
	assert !isnil(entry)
	unsafe {
		*entry = SharedLockEntry{
			id:        request.id_
			owner_id:  owner_id
			mode:      request.mode_
			client_id: copy_shared_lock_string(request.client_id_)
		}
	}
	if request.steal {
		mut held := resource.held
		resource.held = unsafe { nil }
		for !isnil(held) {
			next := held.next
			notify_lock_owner_locked(held.owner_id, .steal, held.id)
			free_shared_lock_entry(held)
			held = next
		}
		entry.next = resource.pending
		resource.pending = entry
	} else if isnil(resource.pending) {
		resource.pending = entry
	} else {
		mut last := resource.pending
		for !isnil(last.next) { last = last.next }
		last.next = entry
	}
	process_shared_lock_queue_locked(mut resource)
	return .enqueued
}

fn remove_shared_lock_entry_locked(first &SharedLockEntry, id u64, owner_id u64) (&SharedLockEntry, bool) {
	mut head := unsafe { first }
	mut previous := unsafe { &SharedLockEntry(nil) }
	mut entry := unsafe { first }
	for !isnil(entry) {
		if entry.id == id && entry.owner_id == owner_id {
			if isnil(previous) { head = entry.next } else { previous.next = entry.next }
			free_shared_lock_entry(entry)
			return head, true
		}
		previous = entry
		entry = entry.next
	}
	return head, false
}

fn release_shared_lock(id u64, owner_id u64) {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	mut resource := web_locks_table.resources
	for !isnil(resource) {
		head, removed := remove_shared_lock_entry_locked(resource.held, id, owner_id)
		resource.held = head
		if removed {
			process_shared_lock_queue_locked(mut resource)
			break
		}
		resource = resource.next
	}
	prune_lock_resources_locked()
}

fn abort_shared_lock(id u64, owner_id u64) bool {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	mut resource := web_locks_table.resources
	mut was_pending := false
	for !isnil(resource) {
		head, removed := remove_shared_lock_entry_locked(resource.pending, id, owner_id)
		resource.pending = head
		if removed {
			was_pending = true
			process_shared_lock_queue_locked(mut resource)
			break
		}
		resource = resource.next
	}
	prune_lock_resources_locked()
	return was_pending
}

fn shared_lock_pending_count(key string, name string) int {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	resource := find_lock_resource_locked(key, name)
	if isnil(resource) { return 0 }
	mut entry := resource.pending
	mut count := 0
	for !isnil(entry) {
		count++
		entry = entry.next
	}
	return count
}

@[manualfree]
fn copy_lock_snapshot_locked(key string) &SharedLockSnapshotEntry {
	mut first := unsafe { &SharedLockSnapshotEntry(nil) }
	mut last := unsafe { &SharedLockSnapshotEntry(nil) }
	mut resource := web_locks_table.resources
	for !isnil(resource) {
		if resource.storage_key == key {
			for phase in 0 .. 2 {
				held := phase == 0
				mut entry := if held { resource.held } else { resource.pending }
				for !isnil(entry) {
					mut item := unsafe { &SharedLockSnapshotEntry(C.malloc(sizeof(SharedLockSnapshotEntry))) }
					assert !isnil(item)
					unsafe {
						*item = SharedLockSnapshotEntry{
							name:      copy_shared_lock_string(resource.name)
							mode:      entry.mode
							client_id: copy_shared_lock_string(entry.client_id)
							held:      held
						}
					}
					if isnil(first) { first = item } else { last.next = item }
					last = item
					entry = entry.next
				}
			}
		}
		resource = resource.next
	}
	return first
}

fn snapshot_shared_locks(key string) LockManagerSnapshot {
	C.vox_web_locks_lock()
	mut item := copy_lock_snapshot_locked(key)
	C.vox_web_locks_unlock()
	// Allocate caller-owned strings/arrays only after releasing the mutex.
	mut held := []LockInfo{}
	mut pending := []LockInfo{}
	for !isnil(item) {
		info := LockInfo{ name: item.name.clone(), mode: item.mode, client_id: item.client_id.clone() }
		if item.held { held << info } else { pending << info }
		next := item.next
		unsafe {
			C.free(item.name.str)
			C.free(item.client_id.str)
			C.free(item)
		}
		item = next
	}
	return LockManagerSnapshot{ held: held, pending: pending }
}

fn remove_lock_owner_entries_locked(first &SharedLockEntry, owner_id u64) &SharedLockEntry {
	mut head := unsafe { first }
	mut previous := unsafe { &SharedLockEntry(nil) }
	mut entry := unsafe { first }
	for !isnil(entry) {
		next := entry.next
		if entry.owner_id == owner_id {
			if isnil(previous) { head = next } else { previous.next = next }
			free_shared_lock_entry(entry)
		} else {
			previous = entry
		}
		entry = next
	}
	return head
}

fn terminate_lock_owner_locked(owner_id u64) {
	mut previous := unsafe { &SharedLockOwner(nil) }
	mut owner := web_locks_table.owners
	for !isnil(owner) {
		if owner.id == owner_id { break }
		previous = owner
		owner = owner.next
	}
	if isnil(owner) { return }
	if isnil(previous) { web_locks_table.owners = owner.next } else { previous.next = owner.next }
	mut notice := owner.notices
	for !isnil(notice) {
		next := notice.next
		unsafe { C.free(notice) }
		notice = next
	}
	unsafe { C.free(owner) }
	mut resource := web_locks_table.resources
	for !isnil(resource) {
		resource.pending = remove_lock_owner_entries_locked(resource.pending, owner_id)
		resource.held = remove_lock_owner_entries_locked(resource.held, owner_id)
		resource = resource.next
	}
}

fn process_all_shared_lock_queues_locked() {
	mut resource := web_locks_table.resources
	for !isnil(resource) {
		process_shared_lock_queue_locked(mut resource)
		resource = resource.next
	}
	prune_lock_resources_locked()
}

fn terminate_lock_owner(owner_id u64) {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	terminate_lock_owner_locked(owner_id)
	process_all_shared_lock_queues_locked()
}

// May be called by a worker's owner from another thread, without touching the
// worker's promises or heap. Pending notices cannot grant a terminated agent.
pub fn terminate_lock_agent(agent_id u64) {
	C.vox_web_locks_lock()
	defer { C.vox_web_locks_unlock() }
	mut previous := unsafe { &SharedLockAgent(nil) }
	mut agent := web_locks_table.agents
	for !isnil(agent) {
		if agent.id == agent_id { break }
		previous = agent
		agent = agent.next
	}
	if isnil(agent) { return }
	if isnil(previous) { web_locks_table.agents = agent.next } else { previous.next = agent.next }
	unsafe { C.free(agent) }
	mut owner := web_locks_table.owners
	for !isnil(owner) {
		next := owner.next
		if owner.agent_id == agent_id { terminate_lock_owner_locked(owner.id) }
		owner = next
	}
	process_all_shared_lock_queues_locked()
}
