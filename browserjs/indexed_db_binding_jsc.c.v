@[has_globals]
module browserjs

import dom
import html
import indexeddb
import math
import platform
import webidl

enum IndexedDBBindingKind {
	factory
	request
	open_request
	database
	transaction
	object_store
	index
	cursor
}

@[heap]
struct IndexedDBBindingEntry {
	kind   IndexedDBBindingKind
	target &dom.EventTarget = dom.EventTarget.new()
mut:
	factory     &html.GlobalScopeIndexedDBFactory = unsafe { nil }
	request     &indexeddb.IDBRequest             = unsafe { nil }
	open        &indexeddb.IDBOpenDBRequest       = unsafe { nil }
	database    &indexeddb.IDBDatabase            = unsafe { nil }
	transaction &indexeddb.IDBTransaction         = unsafe { nil }
	store       &indexeddb.IDBObjectStore         = unsafe { nil }
	index       &indexeddb.IDBIndex               = unsafe { nil }
	cursor      &indexeddb.IDBCursor              = unsafe { nil }
	source      voidptr
	result      voidptr
	error_value voidptr
	key_path_value voidptr
	key_value voidptr
	primary_key_value voidptr
	cursor_value voidptr
}

@[heap]
struct IndexedDBBinding {
	clone &StructuredCloneBridge
mut:
	prototypes     []voidptr
	make_list      voidptr
	sequence       voidptr
	key_path       voidptr
	key_range_prototype voidptr
	key_ranges     map[voidptr]indexeddb.IDBKeyRange
	record_prototype voidptr
	records        map[voidptr]IndexedDBRecordBinding
	entries        map[voidptr]&IndexedDBBindingEntry
	wrappers       map[voidptr]voidptr
	stores         map[string]voidptr
	indexes        map[string]voidptr
	version_events map[voidptr]indexeddb.IDBVersionChangeEvent
	closed         bool
}

__global indexed_db_bindings_ = map[voidptr]&IndexedDBBinding{}

@[heap]
struct IndexedDBEventParentContext {
	binding &IndexedDBBinding
	entry &IndexedDBBindingEntry
}

fn indexed_db_event_parent(context voidptr, _ &dom.Event) ?&dom.EventTarget {
	state := unsafe { &IndexedDBEventParentContext(context) }
	entry := state.entry
	identity := if entry.kind == .transaction {
		voidptr(entry.transaction.database)
	} else {
		transaction := entry.request.transaction_ or { return none }
		voidptr(transaction)
	}
	wrapper := state.binding.wrappers[identity] or { return none }
	parent := state.binding.entries[wrapper] or { return none }
	return parent.target
}

fn indexed_db_install_event_parent(binding &IndexedDBBinding, entry &IndexedDBBindingEntry) {
	context := &IndexedDBEventParentContext{binding: binding, entry: entry}
	mut target := entry.target
	target.set_parent_algorithm(voidptr(context), indexed_db_event_parent)
}

pub fn (mut runtime Runtime) install_indexed_db_binding() ! {
	runtime.require_javascript_value_context()!
	owner := voidptr(&runtime)
	if owner in indexed_db_bindings_ { return }
	settings := runtime.scripting_settings_ or { return error('IndexedDB requires an owning environment') }
	settings.window_or_worker_global_scope()!
	if settings.global_object().data.kind == .window {
		runtime.install_window_event_handler_binding()!
	} else {
		runtime.install_event_target_binding()!
		runtime.bind_event_target(C.JSContextGetGlobalObject(runtime.context), settings.global_object())!
	}
	mut binding := &IndexedDBBinding{ clone: StructuredCloneBridge.create(&runtime)! }
	operation := runtime.make_value_host_function(fn [owner, mut binding] (_ voidptr, args []voidptr) !voidptr {
		mut runtime := unsafe { &Runtime(owner) }
		settings := runtime.scripting_settings_ or { return error('IndexedDB requires an owning environment') }
		settings.window_or_worker_global_scope()!
		// Databases and connection queues are shared across navigations. Their
		// records and later mutations must outlive this Window's DOM payload.
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		return runtime.indexed_db_operation(mut binding, args) or {
			if err is JavaScriptValueException { return err }
			value := webidl.exception_value(err)
			if value.dom_exception_ != none {
				return runtime.actual_javascript_exception(runtime.javascript_dom_exception(value)!)
			}
			message := err.msg()
			if message.contains(':') {
				name := message.all_before(':')
				if name in ['AbortError', 'ConstraintError', 'DataError', 'DataCloneError',
					'InvalidAccessError', 'InvalidStateError', 'NotFoundError', 'ReadOnlyError',
					'SecurityError', 'SyntaxError', 'TransactionInactiveError', 'VersionError'] {
					return runtime.actual_javascript_exception(runtime.javascript_dom_exception(webidl.dom_exception_value(webidl.DOMException.create(name, message.all_after(':').trim_space())))!)
				}
			}
			return runtime.actual_javascript_exception(runtime.binding_exception_value(err))
		}
	})!
	factory := runtime.evaluate_host_value(indexed_db_binding_factory())!
	defer { runtime.release_javascript_value(factory) }
	global := C.JSContextGetGlobalObject(runtime.context)
	values := runtime.retain_javascript_value(runtime.call_javascript_function(factory, global, [
		operation,
		global,
	])!)!
	defer { runtime.release_javascript_value(values) }
	mut exception := unsafe { nil }
	for index in 0 .. 9 {
		binding.prototypes << runtime.retain_javascript_value(C.vox_jsc_JSObjectGetPropertyAtIndex(runtime.context, values, u32(index), &exception))!
	}
	binding.make_list = runtime.retain_javascript_value(C.vox_jsc_JSObjectGetPropertyAtIndex(runtime.context, values, 9, &exception))!
	binding.sequence = runtime.retain_javascript_value(C.vox_jsc_JSObjectGetPropertyAtIndex(runtime.context, values, 10, &exception))!
	binding.key_path = runtime.retain_javascript_value(C.vox_jsc_JSObjectGetPropertyAtIndex(runtime.context, values, 11, &exception))!
	binding.prototypes << runtime.retain_javascript_value(C.vox_jsc_JSObjectGetPropertyAtIndex(runtime.context, values, 12, &exception))!
	binding.key_range_prototype = runtime.retain_javascript_value(C.vox_jsc_JSObjectGetPropertyAtIndex(runtime.context, values, 13, &exception))!
	binding.record_prototype = runtime.retain_javascript_value(C.vox_jsc_JSObjectGetPropertyAtIndex(runtime.context, values, 14, &exception))!
	if exception != unsafe { nil } { return runtime.actual_javascript_exception(exception) }
	runtime.install_event_wrapper_provider(EventWrapperProvider{
		owner:  voidptr(binding)
		create: fn [owner, binding] (event &dom.Event) !voidptr {
			if voidptr(event) !in binding.version_events { return unsafe { nil } }
			mut runtime := unsafe { &Runtime(owner) }
			events := runtime.event_binding()!
			return runtime.call_javascript_function(events.factory, C.vox_jsc_JSValueMakeUndefined(runtime.context), [
				runtime.indexed_db_string('event'),
				binding.prototypes[8],
			])
		}
	})!
	register_runtime_binding(mut indexed_db_bindings_, owner, binding)
	runtime.add_close_handler(fn [owner, mut binding] () {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		binding.closed = true
		for _, mut entry in binding.entries {
			if entry.kind == .database { entry.database.close() }
		}
		binding.entries = {}
		binding.wrappers = {}
		binding.stores = {}
		binding.indexes = {}
		binding.version_events = {}
		binding.key_ranges = {}
		binding.records = {}
		unregister_runtime_binding(mut indexed_db_bindings_, owner)
	})
}

fn (mut runtime Runtime) indexed_db_wrap(mut binding IndexedDBBinding, identity voidptr, entry &IndexedDBBindingEntry) !voidptr {
	if wrapper := binding.wrappers[identity] { return wrapper }
	wrapper := runtime.javascript_event_target(entry.target, binding.prototypes[int(entry.kind)])!
	binding.wrappers[identity] = wrapper
	binding.entries[wrapper] = entry
	return wrapper
}

fn (mut runtime Runtime) indexed_db_dispatch(mut binding IndexedDBBinding, entry &IndexedDBBindingEntry, name string, version ?indexeddb.IDBVersionChangeEvent) bool {
	if binding.closed { return true }
	event := dom.Event.create(name, dom.EventInit{ bubbles: name in ['error', 'abort'], cancelable: name == 'error' })
	if record := version { binding.version_events[voidptr(event)] = record }
	mut legacy := dom.LegacyListenerExceptionFlag{}
	accepted := dom.EventDispatcher.dispatch_with_legacy_output(entry.target, event, false, mut legacy)
	if entry.kind in [.request, .open_request] {
		mut request := entry.request
		request.event_listener_threw_ = legacy.did_listeners_throw
	}
	return accepted
}

fn (mut runtime Runtime) indexed_db_request(mut binding IndexedDBBinding, request &indexeddb.IDBRequest, open ?&indexeddb.IDBOpenDBRequest, source voidptr) !voidptr {
	mut entry := &IndexedDBBindingEntry{ kind: if open != none { .open_request } else { .request }, request: request, source: source }
	if value := open { entry.open = value }
	wrapper := runtime.indexed_db_wrap(mut binding, voidptr(request), entry)!
	indexed_db_install_event_parent(&binding, entry)
	owner := voidptr(&runtime)
	mut pending := unsafe { &indexeddb.IDBRequest(request) }
	pending.onsucceed_ = fn [owner, mut binding, mut entry] () {
		if binding.closed {
			if !isnil(entry.request.database) { entry.request.database.close() }
			return
		}
		mut runtime := unsafe { &Runtime(owner) }
		entry.result = unsafe { nil }
		if !isnil(entry.request.cursor) {
			if cursor_wrapper := binding.wrappers[voidptr(entry.request.cursor)] {
				if mut cursor_entry := binding.entries[cursor_wrapper] {
					cursor_entry.key_value = unsafe { nil }
					cursor_entry.primary_key_value = unsafe { nil }
					cursor_entry.cursor_value = unsafe { nil }
				}
			}
		}
		runtime.indexed_db_dispatch(mut binding, entry, 'success', none)
	}
	pending.onerror_ = fn [owner, mut binding, entry] () {
		if binding.closed { return }
		mut runtime := unsafe { &Runtime(owner) }
		mut failed := entry.request
		failed.error_event_canceled_ = !runtime.indexed_db_dispatch(mut binding, entry, 'error', none)
	}
	if mut opening := open {
		opening.onblocked_ = fn [owner, mut binding, entry] () {
			if binding.closed { return }
			mut runtime := unsafe { &Runtime(owner) }
			opening := entry.open
			runtime.indexed_db_dispatch(mut binding, entry, 'blocked', indexeddb.IDBVersionChangeEvent.create('blocked', opening.old_version, opening.new_version))
		}
		opening.onupgradeneeded_ = fn [owner, mut binding, entry] () {
			mut opening := entry.open
			if binding.closed {
				opening.abort_upgrade('AbortError: environment closed') or {}
				return
			}
			mut runtime := unsafe { &Runtime(owner) }
			opening.prepare_upgrade_completion() or {
				opening.abort_upgrade(err.msg()) or {}
				return
			}
			opening.request.ready_state = .done
			runtime.indexed_db_transaction(mut binding, opening.upgrade_transaction) or {
				opening.abort_upgrade(err.msg()) or {}
				return
			}
			event := dom.Event.create('upgradeneeded', dom.EventInit{})
			binding.version_events[voidptr(event)] = indexeddb.IDBVersionChangeEvent.create('upgradeneeded', opening.old_version, opening.new_version)
			mut legacy := dom.LegacyListenerExceptionFlag{}
			dom.EventDispatcher.dispatch_with_legacy_output(entry.target, event, false, mut legacy)
			mut transaction := opening.upgrade_transaction
			if legacy.did_listeners_throw && transaction.state !in [.aborted, .finished] {
				opening.abort_upgrade('AbortError: upgrade listener threw') or {}
			}
			transaction.deactivate()
			if transaction.state == .inactive && transaction.request_list_.is_empty() {
				indexeddb.commit_a_transaction(mut transaction) or { opening.abort_upgrade(err.msg()) or {} }
			}
		}
	}
	return wrapper
}

fn (mut runtime Runtime) indexed_db_database(mut binding IndexedDBBinding, database &indexeddb.IDBDatabase) !voidptr {
	if wrapper := binding.wrappers[voidptr(database)] { return wrapper }
	entry := &IndexedDBBindingEntry{ kind: .database, database: database }
	wrapper := runtime.indexed_db_wrap(mut binding, voidptr(database), entry)!
	owner := voidptr(&runtime)
	mut connection := unsafe { &indexeddb.IDBDatabase(database) }
	connection.onversionchange_ = fn [owner, mut binding, entry] () {
		if binding.closed { return }
		mut runtime := unsafe { &Runtime(owner) }
		records := entry.database.version_change_events
		if records.len > 0 {
			runtime.indexed_db_dispatch(mut binding, entry, 'versionchange', records.last())
		}
	}
	return wrapper
}

fn (mut runtime Runtime) indexed_db_transaction(mut binding IndexedDBBinding, transaction &indexeddb.IDBTransaction) !voidptr {
	if wrapper := binding.wrappers[voidptr(transaction)] { return wrapper }
	runtime.indexed_db_database(mut binding, transaction.database)!
	entry := &IndexedDBBindingEntry{ kind: .transaction, transaction: transaction }
	wrapper := runtime.indexed_db_wrap(mut binding, voidptr(transaction), entry)!
	indexed_db_install_event_parent(&binding, entry)
	owner := voidptr(&runtime)
	mut actual := unsafe { &indexeddb.IDBTransaction(transaction) }
	actual.oncomplete_ = fn [owner, mut binding, entry] () {
		if binding.closed { return }
		mut runtime := unsafe { &Runtime(owner) }
		runtime.indexed_db_dispatch(mut binding, entry, 'complete', none)
	}
	actual.onabort_ = fn [owner, mut binding, entry] () {
		if binding.closed { return }
		mut runtime := unsafe { &Runtime(owner) }
		runtime.indexed_db_dispatch(mut binding, entry, 'abort', none)
	}
	return wrapper
}

fn (mut runtime Runtime) indexed_db_store(mut binding IndexedDBBinding, input indexeddb.IDBObjectStore) !voidptr {
	key := '${uint(input.transaction)}:${input.name()}'
	if wrapper := binding.stores[key] { return wrapper }
	store := &indexeddb.IDBObjectStore{ ...input }
	entry := &IndexedDBBindingEntry{ kind: .object_store, store: store }
	wrapper := runtime.indexed_db_wrap(mut binding, voidptr(store), entry)!
	binding.stores[key] = wrapper
	return wrapper
}

fn (mut runtime Runtime) indexed_db_index(mut binding IndexedDBBinding, input indexeddb.IDBIndex, source voidptr) !voidptr {
	data := input.index_ or { return error('InvalidStateError: index has no schema record') }
	key := '${uint(source)}:${uint(data)}'
	if wrapper := binding.indexes[key] { return wrapper }
	index := &indexeddb.IDBIndex{ ...input }
	wrapper := runtime.indexed_db_wrap(mut binding, voidptr(index), &IndexedDBBindingEntry{ kind: .index, index: index, source: source })!
	binding.indexes[key] = wrapper
	return wrapper
}

fn (runtime &Runtime) indexed_db_integer(value voidptr) !u64 {
	mut exception := unsafe { nil }
	number := C.vox_jsc_JSValueToNumber(runtime.context, value, &exception)
	if exception != unsafe { nil } { return runtime.actual_javascript_exception(exception) }
	if math.is_nan(number) || math.is_inf(number, 0) || number < 0 || number >= 18446744073709551616.0 {
		return runtime.event_binding_type_error('Value is outside the unsigned long long range')
	}
	return u64(number)
}

fn (mut runtime Runtime) indexed_db_operation(mut binding IndexedDBBinding, args []voidptr) !voidptr {
	if args.len < 2 { return runtime.event_binding_type_error('Missing IndexedDB receiver') }
	method := runtime.indexed_db_dom_string(args[0])!
	receiver := args[1]
	undefined := C.vox_jsc_JSValueMakeUndefined(runtime.context)
	if method in ['globalBrand', 'factory'] {
		target := runtime.native_event_target(receiver)!
		settings := runtime.scripting_settings_ or { return error('Missing IndexedDB environment') }
		if voidptr(target) != voidptr(settings.global_object()) {
			return runtime.event_binding_type_error('IndexedDB requires its owning global')
		}
		if method == 'globalBrand' { return undefined }
		mut scope := settings.window_or_worker_global_scope()!
		factory := scope.indexed_db()
		return runtime.indexed_db_wrap(mut binding, voidptr(factory), &IndexedDBBindingEntry{ kind: .factory, factory: factory })
	}
	if method == 'constructVersionEvent' {
		type_ := runtime.indexed_db_dom_string(args[2])!
		dictionary := runtime.ui_event_argument(args, 3)
		bubbles := runtime.event_binding_bool_property(dictionary, 'bubbles', false)!
		cancelable := runtime.event_binding_bool_property(dictionary, 'cancelable', false)!
		composed := runtime.event_binding_bool_property(dictionary, 'composed', false)!
		new_value := runtime.ui_event_dictionary_member(dictionary, 'newVersion')!
		new_version := if C.JSValueIsNull(runtime.context, new_value) || C.JSValueIsUndefined(runtime.context, new_value) {
			?u64(none)
		} else {
			?u64(runtime.indexed_db_integer(new_value)!)
		}
		old_value := runtime.ui_event_dictionary_member(dictionary, 'oldVersion')!
		old_version := if C.JSValueIsUndefined(runtime.context, old_value) {
			u64(0)
		} else {
			runtime.indexed_db_integer(old_value)!
		}
		event := dom.Event.new_with_init(type_, dom.EventInit{ bubbles: bubbles, cancelable: cancelable, composed: composed })
		binding.version_events[voidptr(event)] = indexeddb.IDBVersionChangeEvent.create(type_, old_version, new_version)
		runtime.bind_event(receiver, event)!
		return undefined
	}
	if method in ['oldVersion', 'newVersion'] {
		event := runtime.native_event(receiver)!
		version := binding.version_events[voidptr(event)] or { return runtime.event_binding_type_error('Illegal IDBVersionChangeEvent receiver') }
		if method == 'oldVersion' {
			return C.vox_jsc_JSValueMakeNumber(runtime.context, f64(version.old_version))
		}
		return if value := version.new_version {
			C.vox_jsc_JSValueMakeNumber(runtime.context, f64(value))
		} else {
			C.vox_jsc_JSValueMakeNull(runtime.context)
		}
	}
	if method.starts_with('keyRange:') {
		return runtime.indexed_db_construct_key_range(mut binding, method.all_after(':'), args)
	}
	if range := binding.key_ranges[receiver] {
		return runtime.indexed_db_range_operation(range, method, args)
	}
	if record := binding.records[receiver] {
		return runtime.indexed_db_record_operation(record, method, args)
	}
	mut entry := binding.entries[receiver] or { return runtime.event_binding_type_error('Illegal IndexedDB receiver') }
	if method == 'brand' {
		name := runtime.indexed_db_dom_string(args[2])!
		expected := ['IDBFactory', 'IDBRequest', 'IDBOpenDBRequest', 'IDBDatabase', 'IDBTransaction',
			'IDBObjectStore', 'IDBIndex', 'IDBCursor'][int(entry.kind)]
		if name != expected && !(name == 'IDBRequest' && entry.kind == .open_request) &&
			!(name == 'IDBCursorWithValue' && entry.kind == .cursor && entry.cursor.with_value) {
			return runtime.event_binding_type_error('Illegal ${name} receiver')
		}
		return undefined
	}
	if method == 'getHandler' {
		return runtime.javascript_event_handler(entry.target, runtime.indexed_db_dom_string(args[2])!)
	}
	if method == 'setHandler' {
		runtime.set_javascript_event_handler(entry.target, runtime.indexed_db_dom_string(args[2])!, args[3])!
		return undefined
	}
	if method in ['listLength', 'listItem', 'listContains'] {
		kind := runtime.indexed_db_dom_string(args[2])!
		list := match entry.kind {
			.database { entry.database.object_store_names() }
			.transaction { entry.transaction.object_store_names() }
			.object_store {
				if kind == 'indexNames' { entry.store.index_names() } else { []string{} }
			}
			else { return runtime.event_binding_type_error('Illegal DOMStringList owner') }
		}
		if method == 'listLength' { return C.vox_jsc_JSValueMakeNumber(runtime.context, f64(list.len)) }
		if method == 'listContains' {
			return C.vox_jsc_JSValueMakeBoolean(runtime.context, runtime.indexed_db_dom_string(args[3])! in list)
		}
		index := runtime.indexed_db_integer(args[3])!
		return if index < u64(list.len) {
			runtime.indexed_db_string(list[int(index)])
		} else {
			C.vox_jsc_JSValueMakeNull(runtime.context)
		}
	}
	if method in ['objectStoreNames', 'indexNames'] {
		if entry.kind !in [.database, .transaction, .object_store] {
			return runtime.event_binding_type_error('Illegal name-list receiver')
		}
		return runtime.call_javascript_function(binding.make_list, undefined, [
			receiver,
			args[0],
		])
	}
	match entry.kind {
		.factory {
			if method == 'databases' {
				mut values := []indexeddb.Value{}
				for info in entry.factory.database_infos() {
					values << indexeddb.object_value({
						'name': indexeddb.string_value(info.name)
						'version': indexeddb.number_value(f64(info.version))
					})
				}
				return runtime.indexed_db_output(indexeddb.array_value(values))
			}
			if method in ['open', 'deleteDatabase'] {
				name := runtime.indexed_db_dom_string(args[2])!
				if method == 'deleteDatabase' {
					opening := entry.factory.delete_database(name)!
					return runtime.indexed_db_request(mut binding, opening.request, opening, C.vox_jsc_JSValueMakeNull(runtime.context))
				}
				version := if args.len > 3 && !C.JSValueIsUndefined(runtime.context, args[3]) {
					?u64(runtime.indexed_db_integer(args[3])!)
				} else {
					none
				}
				opening := entry.factory.open(name, version)!
				return runtime.indexed_db_request(mut binding, opening.request, opening, C.vox_jsc_JSValueMakeNull(runtime.context))
			}
			if method == 'cmp' {
				first := runtime.indexed_db_key(args[2])!
				second := runtime.indexed_db_key(args[3])!
				return C.vox_jsc_JSValueMakeNumber(runtime.context, f64(entry.factory.cmp(first, second)!))
			}
		}
		.request, .open_request {
			request := entry.request
			if method == 'readyState' { return runtime.indexed_db_string(request.ready_state.str()) }
			if method == 'source' { return entry.source }
			if method == 'transaction' {
				if transaction := request.transaction_ {
					return runtime.indexed_db_transaction(mut binding, transaction)
				}
				return C.vox_jsc_JSValueMakeNull(runtime.context)
			}
			if method in ['error', 'result'] {
				if request.ready_state != .done && !(entry.kind == .open_request && request.result_kind == .database) {
					return error('InvalidStateError: request is pending')
				}
				if method == 'error' {
					if request.error_message == '' { return C.vox_jsc_JSValueMakeNull(runtime.context) }
					if entry.error_value == unsafe { nil } {
						entry.error_value = runtime.retain_javascript_value(runtime.indexed_db_error(request.error_message)!)!
					}
					return entry.error_value
				}
				if request.error_message != '' { return undefined }
				if entry.result != unsafe { nil } { return entry.result }
				result := match request.result_kind {
					.count { C.vox_jsc_JSValueMakeNumber(runtime.context, f64(request.count)) }
					.database { runtime.indexed_db_database(mut binding, request.database)! }
					.value { runtime.indexed_db_output(request.value)! }
					.values { runtime.indexed_db_output(indexeddb.Value{kind: .array, items: request.values})! }
					.keys {
						mut values := []indexeddb.Value{cap: request.keys.len}
						for key in request.keys { values << indexeddb.key_to_value(key)! }
						runtime.indexed_db_output(indexeddb.Value{kind: .array, items: values})!
					}
					.records { runtime.indexed_db_records(mut binding, request.records)! }
					.key {
						if key := request.key {
							runtime.indexed_db_output(indexeddb.key_to_value(key)!)!
						} else {
							undefined
						}
					}
					.cursor {
						cursor := request.cursor
						mut cursor_entry := &IndexedDBBindingEntry{ kind: .cursor, cursor: cursor, source: entry.source }
						if wrapper := binding.wrappers[voidptr(cursor)] {
							wrapper
						} else {
							prototype := binding.prototypes[if cursor.with_value { 9 } else { 7 }]
							wrapper := runtime.javascript_event_target(cursor_entry.target, prototype)!
							binding.wrappers[voidptr(cursor)] = wrapper
							binding.entries[wrapper] = cursor_entry
							wrapper
						}
					}
					else { undefined }
				}
				entry.result = runtime.retain_javascript_value(result)!
				return result
			}
		}
		.database {
			mut database := entry.database
			if method == 'name' { return runtime.indexed_db_string(database.name()) }
			if method == 'version' {
				return C.vox_jsc_JSValueMakeNumber(runtime.context, f64(database.version()))
			}
			if method == 'close' {
				database.close()
				return undefined
			}
			if method in ['createObjectStore', 'deleteObjectStore'] {
				name := runtime.indexed_db_dom_string(args[2])!
				mut transaction := database.data.upgrade_transaction or { return error('InvalidStateError: no upgrade transaction') }
				if method == 'deleteObjectStore' {
					database.delete_object_store(mut transaction, name)!
					return undefined
				}
				dictionary := runtime.ui_event_argument(args, 3)
				auto_increment := runtime.event_binding_bool_property(dictionary, 'autoIncrement', false)!
				value := runtime.ui_event_dictionary_member(dictionary, 'keyPath')!
				path := if C.JSValueIsNull(runtime.context, value) || C.JSValueIsUndefined(runtime.context, value) {
					?indexeddb.KeyPath(none)
				} else {
					?indexeddb.KeyPath(runtime.indexed_db_key_path(value)!)
				}
				store := database.create_object_store(mut transaction, name, indexeddb.IDBObjectStoreParameters{ key_path: path, auto_increment: auto_increment })!
				return runtime.indexed_db_store(mut binding, store)
			}
			if method == 'transaction' {
				names := runtime.indexed_db_names(args[2])!
				mode_text := if args.len > 3 && !C.JSValueIsUndefined(runtime.context, args[3]) {
					runtime.indexed_db_dom_string(args[3])!
				} else {
					'readonly'
				}
				mode := match mode_text {
					'readonly' { indexeddb.IDBTransactionMode.readonly }
					'readwrite' { indexeddb.IDBTransactionMode.readwrite }
					else { return runtime.event_binding_type_error('Invalid transaction mode') }
				}
				dictionary := runtime.ui_event_argument(args, 4)
				durability_value := runtime.ui_event_dictionary_member(dictionary, 'durability')!
				durability_text := if C.JSValueIsUndefined(runtime.context, durability_value) {
					'default'
				} else {
					runtime.indexed_db_dom_string(durability_value)!
				}
				durability := match durability_text {
					'default' { indexeddb.IDBTransactionDurability.default_ }
					'strict' { indexeddb.IDBTransactionDurability.strict }
					'relaxed' { indexeddb.IDBTransactionDurability.relaxed }
					else {
						return runtime.event_binding_type_error('Invalid transaction durability')
					}
				}
				transaction := database.transaction(names, mode, indexeddb.IDBTransactionOptions{ durability: durability })!
				return runtime.indexed_db_transaction(mut binding, transaction)
			}
		}
		.transaction {
			mut transaction := entry.transaction
			if method == 'db' {
				return runtime.indexed_db_database(mut binding, transaction.database)
			}
			if method == 'mode' { return runtime.indexed_db_string(transaction.mode.str()) }
			if method == 'durability' {
				return runtime.indexed_db_string(transaction.durability.str().trim_right('_'))
			}
			if method == 'error' { return runtime.indexed_db_error(transaction.error_message) }
			if method == 'objectStore' {
				return runtime.indexed_db_store(mut binding, transaction.object_store(runtime.indexed_db_dom_string(args[2])!)!)
			}
			if method == 'abort' {
				transaction.abort('')!
				return undefined
			}
			if method == 'commit' {
				transaction.commit()!
				return undefined
			}
		}
		.object_store {
			mut store := entry.store
			if method in ['getAll', 'getAllKeys', 'getAllRecords'] {
				options := runtime.indexed_db_batch_options(binding, entry, method, args)!
				return runtime.indexed_db_request(mut binding, store.get_all_async(options, indexed_db_retrieval_kind(method))!, none, receiver)
			}
			if method == 'name' { return runtime.indexed_db_string(store.name()) }
			if method == 'keyPath' {
				if entry.key_path_value == unsafe { nil } {
					entry.key_path_value = runtime.indexed_db_output(store.key_path_value())!
				}
				return entry.key_path_value
			}
			if method == 'autoIncrement' {
				return C.vox_jsc_JSValueMakeBoolean(runtime.context, store.auto_increment())
			}
			if method == 'transaction' {
				return runtime.indexed_db_transaction(mut binding, store.transaction)
			}
			if method == 'createIndex' {
				name := runtime.indexed_db_dom_string(args[2])!
				path := runtime.indexed_db_key_path(args[3])!
				dictionary := runtime.ui_event_argument(args, 4)
				multi_entry := runtime.event_binding_bool_property(dictionary, 'multiEntry', false)!
				unique := runtime.event_binding_bool_property(dictionary, 'unique', false)!
				// WebIDL converts all arguments before the native transaction checks.
				created := store.create_index_async(name, path, indexeddb.IDBIndexParameters{ unique: unique, multi_entry: multi_entry })!
				return runtime.indexed_db_index(mut binding, created, receiver)
			}
			if method == 'index' {
				return runtime.indexed_db_index(mut binding, store.index(runtime.indexed_db_dom_string(args[2])!)!, receiver)
			}
			if method == 'deleteIndex' {
				store.delete_index(runtime.indexed_db_dom_string(args[2])!)!
				return undefined
			}
			if method in ['openCursor', 'openKeyCursor'] {
				range, direction := runtime.indexed_db_cursor_arguments(binding, args, entry)!
				request := store.open_cursor_async(range, direction, method == 'openKeyCursor')!
				return runtime.indexed_db_request(mut binding, request, none, receiver)
			}
			if method == 'count' {
				store.require_cursor_source()!
				range := runtime.indexed_db_query_range(binding, runtime.ui_event_argument(args, 2), false)!
				return runtime.indexed_db_request(mut binding, store.count_async(range)!, none, receiver)
			}
			if method in ['get', 'getKey'] {
				store.require_cursor_source()!
				range := runtime.indexed_db_query_range(binding, args[2], true)!
				request := if method == 'getKey' { store.get_key_async(range)! } else { store.get_async(range)! }
				return runtime.indexed_db_request(mut binding, request, none, receiver)
			}
			if method in ['put', 'add'] {
				store.transaction.require_writable()!
				key := if args.len > 3 && !C.JSValueIsUndefined(runtime.context, args[3]) {
					?indexeddb.Key(runtime.indexed_db_key(args[3])!)
				} else {
					none
				}
				value := runtime.indexed_db_input(args[2])!
				request := store.put_owned_async(value, key, method == 'add')!
				return runtime.indexed_db_request(mut binding, request, none, receiver)
			}
		}
		.index {
			mut index := entry.index
			if method in ['getAll', 'getAllKeys', 'getAllRecords'] {
				options := runtime.indexed_db_batch_options(binding, entry, method, args)!
				return runtime.indexed_db_request(mut binding, index.get_all_async(options, indexed_db_retrieval_kind(method))!, none, receiver)
			}
			if method == 'count' {
				index.require_cursor_source()!
				range := runtime.indexed_db_query_range(binding, runtime.ui_event_argument(args, 2), false)!
				return runtime.indexed_db_request(mut binding, index.count_async(range)!, none, receiver)
			}
			if method in ['get', 'getKey'] {
				index.require_cursor_source()!
				range := runtime.indexed_db_query_range(binding, args[2], true)!
				request := index.get_async(range, method == 'getKey')!
				return runtime.indexed_db_request(mut binding, request, none, receiver)
			}
			if method == 'name' { return runtime.indexed_db_string(index.name()) }
			if method == 'setName' {
				index.rename(runtime.indexed_db_dom_string(args[2])!)!
				return undefined
			}
			if method == 'objectStore' { return entry.source }
			if method == 'keyPath' {
				if entry.key_path_value == unsafe { nil } {
					entry.key_path_value = runtime.indexed_db_output(index.key_path_value()!)!
				}
				return entry.key_path_value
			}
			if method == 'multiEntry' {
				return C.vox_jsc_JSValueMakeBoolean(runtime.context, index.multi_entry())
			}
			if method == 'unique' {
				return C.vox_jsc_JSValueMakeBoolean(runtime.context, index.unique())
			}
			if method in ['openCursor', 'openKeyCursor'] {
				range, direction := runtime.indexed_db_cursor_arguments(binding, args, entry)!
				request := index.open_cursor_async(range, direction, method == 'openKeyCursor')!
				return runtime.indexed_db_request(mut binding, request, none, receiver)
			}
		}
		.cursor {
			mut cursor := entry.cursor
			if method == 'update' {
				cursor.require_update()!
				value := runtime.indexed_db_input(args[2])!
				return runtime.indexed_db_request(mut binding, cursor.update_async(value)!, none, receiver)
			}
			if method == 'source' { return entry.source }
			if method == 'direction' { return runtime.indexed_db_string(cursor.direction.str()) }
			if method == 'request' { return binding.wrappers[voidptr(cursor.request)] or { undefined } }
			if method in ['key', 'primaryKey', 'value'] {
				current := cursor.current_entry or { return undefined }
				if method == 'key' {
					if entry.key_value == unsafe { nil } { entry.key_value = runtime.indexed_db_output(indexeddb.key_to_value(current.key)!)! }
					return entry.key_value
				}
				if method == 'primaryKey' {
					if entry.primary_key_value == unsafe { nil } { entry.primary_key_value = runtime.indexed_db_output(indexeddb.key_to_value(current.primary_key)!)! }
					return entry.primary_key_value
				}
				if entry.cursor_value == unsafe { nil } { entry.cursor_value = runtime.indexed_db_output(current.value)! }
				return entry.cursor_value
			}
			if method == 'continue' {
				cursor.require_iteration(false)!
				key := if args.len > 2 && !C.JSValueIsUndefined(runtime.context, args[2]) { ?indexeddb.Key(runtime.indexed_db_key(args[2])!) } else { none }
				cursor.continue_async(key)!
				return undefined
			}
			if method == 'advance' {
				mut exception := unsafe { nil }
				number := C.vox_jsc_JSValueToNumber(runtime.context, args[2], &exception)
				if exception != unsafe { nil } { return runtime.actual_javascript_exception(exception) }
				count := webidl.convert_to_int(webidl.number_value(number), 32, false, .yes, .no)!
				cursor.advance_async(u32(count))!
				return undefined
			}
			if method == 'continuePrimaryKey' {
				cursor.require_iteration(true)!
				key := runtime.indexed_db_key(args[2])!
				primary_key := runtime.indexed_db_key(args[3])!
				cursor.continue_primary_key_async(key, primary_key)!
				return undefined
			}
		}
		else {}
	}
	return runtime.event_binding_type_error('Illegal IndexedDB operation ${method}')
}

fn (mut runtime Runtime) indexed_db_cursor_arguments(binding &IndexedDBBinding, args []voidptr, entry &IndexedDBBindingEntry) !(?indexeddb.IDBKeyRange, indexeddb.IDBCursorDirection) {
	direction_text := if args.len > 3 && !C.JSValueIsUndefined(runtime.context, args[3]) { runtime.indexed_db_dom_string(args[3])! } else { 'next' }
	direction := match direction_text {
		'next' { indexeddb.IDBCursorDirection.next }
		'nextunique' { indexeddb.IDBCursorDirection.nextunique }
		'prev' { indexeddb.IDBCursorDirection.prev }
		'prevunique' { indexeddb.IDBCursorDirection.prevunique }
		else { return runtime.event_binding_type_error('Invalid cursor direction') }
	}
	if entry.kind == .object_store { entry.store.require_cursor_source()! } else { entry.index.require_cursor_source()! }
	range := runtime.indexed_db_query_range(binding, runtime.ui_event_argument(args, 2), false)!
	return range, direction
}
fn (mut runtime Runtime) indexed_db_error(message string) !voidptr {
	if message == '' { return C.vox_jsc_JSValueMakeNull(runtime.context) }
	return runtime.javascript_dom_exception(webidl.dom_exception_value(webidl.DOMException.create(message.all_before(':'), message.all_after(':').trim_space())))
}

fn (mut runtime Runtime) indexed_db_names(value voidptr) ![]string {
	if C.JSValueIsString(runtime.context, value) { return [runtime.indexed_db_dom_string(value)!] }
	binding := indexed_db_bindings_[voidptr(&runtime)] or { return error('Missing IndexedDB binding') }
	array := runtime.retain_javascript_value(runtime.call_javascript_function(binding.sequence, C.vox_jsc_JSValueMakeUndefined(runtime.context), [value])!)!
	defer { runtime.release_javascript_value(array) }
	length := int(C.vox_jsc_JSValueToNumber(runtime.context, runtime.binding_property(array, 'length')!, unsafe { nil }))
	mut names := []string{cap: length}
	for index in 0 .. length {
		names << runtime.indexed_db_dom_string(runtime.binding_property(array, index.str())!)!
	}
	return names
}

fn (mut runtime Runtime) indexed_db_key_path(value voidptr) !indexeddb.KeyPath {
	binding := indexed_db_bindings_[voidptr(&runtime)] or { return error('Missing IndexedDB binding') }
	converted := runtime.retain_javascript_value(runtime.call_javascript_function(binding.key_path, C.vox_jsc_JSValueMakeUndefined(runtime.context), [value])!)!
	defer { runtime.release_javascript_value(converted) }
	if C.JSValueIsArray(runtime.context, converted) {
		length := int(C.vox_jsc_JSValueToNumber(runtime.context, runtime.binding_property(converted, 'length')!, unsafe { nil }))
		mut path := []string{cap: length}
		for index in 0 .. length {
			path << runtime.indexed_db_dom_string(runtime.binding_property(converted, index.str())!)!
		}
		return indexeddb.KeyPath(path)
	}
	return indexeddb.KeyPath(runtime.indexed_db_dom_string(converted)!)
}
