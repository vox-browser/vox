module libjsdom

import dom
import domurl
import encoding
import css
import fetch
import fileapi
import geometry
import html
import intersectionobserver
import libjs
import platform
import resizeobserver
import streams
import webidl
import xhr

pub struct Hooks {
pub:
	execution_limits libjs.ExecutionLimits = libjs.ExecutionLimits{max_instructions:1000000}
	before_callback  ?fn ()
	after_callback   ?fn ()
	can_run_callback ?fn () bool
	changed          ?fn ()
	prepare_media    ?fn (&dom.Element)
	console          ?fn (string)
	exception        ?fn (string)
}

pub fn (host &Host) execution_limits() libjs.ExecutionLimits {
	return host.hooks.execution_limits
}

@[heap]
pub struct Host {
	vm       &libjs.VM
	realm    &libjs.Realm
	document &dom.Document
	hooks    Hooks
mut:
	node_prototype       &libjs.Object = unsafe { nil }
	element_prototype    &libjs.Object = unsafe { nil }
	html_element_prototype &libjs.Object = unsafe { nil }
	html_element_prototypes map[string]&libjs.Object
	html_element_tags map[string]string
	document_prototype   &libjs.Object = unsafe { nil }
	fragment_prototype   &libjs.Object = unsafe { nil }
	dataset_prototype &libjs.Object = unsafe { nil }
	dataset_wrappers map[u64]&libjs.Object
	shadow_root_prototype &libjs.Object = unsafe { nil }
	character_data_prototype &libjs.Object = unsafe { nil }
	text_prototype &libjs.Object = unsafe { nil }
	comment_prototype &libjs.Object = unsafe { nil }
	cdata_prototype &libjs.Object = unsafe { nil }
	collection_prototype &libjs.Object = unsafe { nil }
	collection_wrappers map[voidptr]&libjs.Object
	class_query_cache map[u64]ClassQueryCacheEntry
	element_href_strings map[voidptr]ElementHrefString
	element_href_string_bytes int
	inline_handlers []InlineHandler
	screen_prototype &libjs.Object = unsafe { nil }
	screens map[voidptr]&css.Screen
	form_controls_collection_prototype &libjs.Object = unsafe { nil }
	form_controls_collections map[voidptr]&html.HTMLFormControlsCollection
	radio_node_list_prototype &libjs.Object = unsafe { nil }
	radio_node_lists map[voidptr]&html.RadioNodeList
	options_collection_prototype &libjs.Object = unsafe { nil }
	options_collections map[voidptr]&html.HTMLOptionsCollection
	selected_options_wrappers map[voidptr]&libjs.Object
	node_list_prototype &libjs.Object = unsafe { nil }
	node_list_wrappers map[voidptr]&libjs.Object
	token_list_prototype &libjs.Object = unsafe { nil }
	token_list_wrappers map[voidptr]&libjs.Object
	event_prototype      &libjs.Object = unsafe { nil }
	custom_event_prototype &libjs.Object = unsafe { nil }
	error_event_prototype &libjs.Object = unsafe { nil }
	pop_state_event_prototype &libjs.Object = unsafe { nil }
	pop_state_values map[voidptr]libjs.Value
	message_event_prototype &libjs.Object = unsafe { nil }
	message_port_prototype &libjs.Object = unsafe { nil }
	message_channel_prototype &libjs.Object = unsafe { nil }
	message_ports map[voidptr]&html.MessagePort
	message_channels map[voidptr]&html.MessageChannel
	message_event_data map[voidptr]libjs.Value
	message_event_ports map[voidptr]libjs.Value
	ui_event_prototype &libjs.Object = unsafe { nil }
	mouse_event_prototype &libjs.Object = unsafe { nil }
	keyboard_event_prototype &libjs.Object = unsafe { nil }
	selection_prototype &libjs.Object = unsafe { nil }
	selections map[voidptr]&dom.Selection
	selection_wrappers map[voidptr]&libjs.Object
	range_prototype &libjs.Object = unsafe { nil }
	ranges map[voidptr]&dom.Range
	tree_walker_prototype &libjs.Object = unsafe { nil }
	tree_walkers map[voidptr]&TreeWalkerBinding
	dom_rect_prototype &libjs.Object = unsafe { nil }
	client_rect_list_prototype &libjs.Object = unsafe { nil }
	dom_rects map[voidptr]&geometry.DOMRect
	event_target_prototype &libjs.Object = unsafe { nil }
	event_target_constructor &libjs.Object = unsafe { nil }
	event_targets map[voidptr]&dom.EventTarget
	event_target_wrappers map[voidptr]&libjs.Object
	read_only_rect_prototype &libjs.Object = unsafe { nil }
	read_only_rects map[voidptr]&geometry.DOMRectReadOnly
	read_only_rect_wrappers map[voidptr]&libjs.Object
	intersection_observer_prototype &libjs.Object = unsafe { nil }
	intersection_entry_prototype &libjs.Object = unsafe { nil }
	intersection_observers map[voidptr]&IntersectionBinding
	intersection_entries map[voidptr]&intersectionobserver.IntersectionObserverEntry
	intersection_entry_wrappers map[voidptr]&libjs.Object
	resize_observer_prototype &libjs.Object = unsafe { nil }
	resize_entry_prototype &libjs.Object = unsafe { nil }
	resize_size_prototype &libjs.Object = unsafe { nil }
	resize_observers map[voidptr]&resizeobserver.ResizeObserver
	resize_targets map[u32]&resizeobserver.ResizeTarget
	resize_entries map[voidptr]&ResizeEntryBinding
	resize_entry_wrappers map[voidptr]&libjs.Object
	resize_sizes map[voidptr]resizeobserver.ResizeObserverSize
	url_prototype        &libjs.Object = unsafe { nil }
	urls map[voidptr]&domurl.DOMURL
	url_wrappers map[voidptr]&libjs.Object
	location_url &domurl.DOMURL = unsafe { nil }
	text_encoder_prototype &libjs.Object = unsafe { nil }
	text_decoder_prototype &libjs.Object = unsafe { nil }
	text_encoders map[voidptr]&encoding.TextEncoder
	text_decoders map[voidptr]&encoding.TextDecoder
	blob_prototype &libjs.Object = unsafe { nil }
	blobs map[voidptr]&fileapi.Blob
	blob_wrappers map[voidptr]&libjs.Object
	file_prototype &libjs.Object = unsafe { nil }
	files map[voidptr]&fileapi.File
	file_wrappers map[voidptr]&libjs.Object
	form_data_prototype &libjs.Object = unsafe { nil }
	form_data_iterator_prototype &libjs.Object = unsafe { nil }
	form_data_event_prototype &libjs.Object = unsafe { nil }
	toggle_event_prototype &libjs.Object = unsafe { nil }
	submit_event_prototype &libjs.Object = unsafe { nil }
	form_data map[voidptr]&xhr.FormData
	form_data_wrappers map[voidptr]&libjs.Object
	form_data_iterators map[voidptr]&FormDataIteratorBinding
	form_event_data map[voidptr]&xhr.FormData
	form_submission_host ?FormSubmissionHost
	validity_state_prototype &libjs.Object = unsafe { nil }
	validity_states map[voidptr]&html.ValidityState
	validity_state_wrappers map[voidptr]&libjs.Object
	blob_reads map[u64]&BlobReadBinding
	blob_stream_tasks map[voidptr]&BlobStreamTaskBinding
	readable_stream_prototype &libjs.Object = unsafe { nil }
	default_reader_prototype &libjs.Object = unsafe { nil }
	readable_streams map[voidptr]&streams.ReadableStream
	readable_stream_wrappers map[voidptr]&libjs.Object
	writable_stream_prototype &libjs.Object = unsafe { nil }
	writable_writer_prototype &libjs.Object = unsafe { nil }
	writable_controller_prototype &libjs.Object = unsafe { nil }
	transform_controller_prototype &libjs.Object = unsafe { nil }
	writable_streams map[voidptr]&streams.WritableStream
	writable_stream_wrappers map[voidptr]&libjs.Object
	writable_writers map[voidptr]&streams.WritableStreamDefaultWriter
	writable_controllers map[voidptr]&streams.WritableStreamDefaultController
	transform_streams map[voidptr]&streams.TransformStream
	transform_controllers map[voidptr]&streams.TransformStreamDefaultController
	stream_readers map[voidptr]&streams.ReadableStreamDefaultReader
	stream_reader_wrappers map[voidptr]&libjs.Object
	stream_reads map[voidptr]&StreamReadRequestBinding
	stream_promises map[voidptr]&StreamPromiseBinding
	stream_errors map[voidptr]libjs.Value
	stream_source_realm ?streams.StreamRealm
	stream_sources map[voidptr]&StreamSourceBinding
	stream_source_jobs map[voidptr]&StreamSourceJob
	retired_stream_source_jobs []voidptr
	stream_source_job_depth int
	stream_inline_native_job bool
	stream_adoptions map[voidptr]&StreamPromiseAdoption
	default_controller_prototype &libjs.Object = unsafe { nil }
	byte_controller_prototype &libjs.Object = unsafe { nil }
	stream_default_controllers map[voidptr]&streams.ReadableStreamDefaultController
	stream_byte_controllers map[voidptr]&streams.ReadableByteStreamController
	stream_controller_wrappers map[voidptr]&libjs.Object
	history_object &libjs.Object = unsafe { nil }
	history_binding ?&HistoryBinding
	local_storage_binding ?&StorageBinding
	session_storage_binding ?&StorageBinding
	attribute_prototype &libjs.Object = unsafe { nil }
	attribute_maps map[voidptr]&libjs.Object
	attribute_nodes map[voidptr]&libjs.Object
	query_prototype &libjs.Object = unsafe { nil }
	query_iterator_prototype &libjs.Object = unsafe { nil }
	queries map[voidptr]&domurl.URLSearchParams
	query_wrappers map[voidptr]&libjs.Object
	query_iterators map[voidptr]&QueryIteratorBinding
	style_prototype      &libjs.Object = unsafe { nil }
	headers_prototype &libjs.Object = unsafe { nil }
	headers_iterator_prototype &libjs.Object = unsafe { nil }
	headers map[voidptr]&fetch.Headers
	headers_wrappers map[voidptr]&libjs.Object
	headers_iterators map[voidptr]&HeadersIteratorState
	fetch_client ?fetch.RequestClient
	fetch_transport &fetch.FetchHost = unsafe { nil }
	request_prototype &libjs.Object = unsafe { nil }
	response_prototype &libjs.Object = unsafe { nil }
	fetch_requests map[voidptr]&fetch.RequestObject
	fetch_responses map[voidptr]&fetch.ResponseObject
	fetch_response_trace_ids map[voidptr]u64
	fetch_wrappers map[voidptr]&libjs.Object
	fetch_operations []&DocumentFetchOperation
	fetch_signal_operations map[voidptr]&DocumentFetchOperation
	fetch_abort_callback_depth int
	retired_fetch_abort_closures []voidptr
	fetch_json_parse libjs.Value
	style_wrappers       map[u32]&libjs.Object
	style_elements       map[voidptr]&dom.Element
	computed_styles      map[voidptr]&css.CSSStyleProperties
	linked_sheet_prototype &libjs.Object = unsafe { nil }
	linked_sheets map[voidptr]&css.CSSStyleSheet
	linked_sheet_wrappers map[voidptr]&libjs.Object
	wrappers             map[u32]&libjs.Object
	nodes                map[voidptr]&dom.Node
	last_tag             ShortTagKey
	events               map[voidptr]&dom.Event
	event_wrappers       map[voidptr]&libjs.Object
	listeners            []Listener
	closures             []voidptr
	closed               bool
	animation_frames map[u32]&AnimationFrameBinding
	retired_frame_closures []voidptr
	idle_callbacks map[u32]&IdleCallbackBinding
	retired_idle_closures []voidptr
	idle_deadline_prototype &libjs.Object = unsafe { nil }
	idle_deadlines map[voidptr]&IdleDeadlineBinding
	microtasks map[u64]&QueuedMicrotaskBinding
	timer_scope_ ?&html.WindowOrWorkerGlobalScopeMixin
	timers map[i32]&TimerBinding
	timer_callback_depth int
	retired_timer_closures []voidptr
	media_query_prototype &libjs.Object = unsafe { nil }
	media_event_prototype &libjs.Object = unsafe { nil }
	media_queries map[voidptr]&css.MediaQueryList
	abort_controller_prototype &libjs.Object = unsafe { nil }
	abort_signal_prototype &libjs.Object = unsafe { nil }
	abort_controllers map[voidptr]&dom.AbortController
	abort_signals map[voidptr]&dom.AbortSignal
	abort_signal_wrappers map[voidptr]&libjs.Object
	owned_documents []&dom.Document
	dom_exception_prototype &libjs.Object = unsafe { nil }
	dom_exceptions map[voidptr]&webidl.DOMException
	dom_exception_wrappers map[voidptr]&libjs.Object
	registry_prototype &libjs.Object = unsafe { nil }
	registries map[voidptr]&RegistryBinding
	active_registries map[u64]voidptr
	navigator_prototype &libjs.Object = unsafe { nil }
	navigator_object &libjs.Object = unsafe { nil }
	navigator_native &html.Navigator = unsafe { nil }
	navigator_languages []string
	navigator_frozen_languages &libjs.Object = unsafe { nil }
	mutation_observer_prototype &libjs.Object = unsafe { nil }
	mutation_record_prototype &libjs.Object = unsafe { nil }
	mutation_queue &dom.MutationObserverDeliveryQueue = unsafe { nil }
	mutation_observers map[voidptr]&ObserverBinding
	mutation_records map[voidptr]&MutationRecordBinding
	mutation_record_wrappers map[voidptr]&libjs.Object
}

pub fn Host.create(vm &libjs.VM, realm &libjs.Realm, document &dom.Document, hooks Hooks) !&Host {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut host := &Host{ vm: vm, realm: realm, document: document, hooks: hooks }
	host.install_nodes()!
	host.install_node_interfaces()!
	host.install_attribute_nodes()
	host.install_attribute_maps()
	host.install_shadow_roots()!
	host.install_character_data()!
	host.install_node_utilities()
	host.install_document_state()
	host.install_selections()!
	host.install_ranges()
	host.install_element_selectors()
	host.install_html_element_interfaces()!
	host.install_media_elements()!
	host.install_datasets()!
	host.install_template_elements()!
	host.install_node_lists()!
	host.install_parent_node_properties()
	host.install_token_lists()!
	host.install_dom_exceptions()!
	host.install_tree_walkers()!
	host.install_custom_events()!
	host.install_error_reporting()!
	host.install_pop_state_events()!
	host.install_message_channels()!
	host.install_ui_events()!
	host.install_mouse_events()!
	host.install_keyboard_events()!
	host.install_abort_signals()!
	host.install_custom_elements()!
	host.install_navigator()!
	host.install_crypto()
	host.install_mutation_observers()!
	host.install_read_only_rects()
	host.install_client_rects()!
	host.install_element_focus()
	if !disable_libjs_popovers {
		host.install_toggle_events()!
		host.install_popovers()
	}
	host.install_element_offsets()
	host.install_intersection_observers()
	host.install_resize_observers()
	host.install_animation_frames()
	host.install_window_scrolling()
	host.install_window_geometry()
	host.install_timers()
	host.install_microtasks()
	host.install_idle_callbacks()
	host.install_media_queries()!
	host.install_styles()
	host.install_computed_styles()
	host.install_link_stylesheets()
	host.install_css_namespace()
	host.install_query_params()!
	host.install_urls()!
	host.install_text_encoding()
	host.install_binary_string_codecs()
	host.install_readable_streams()
	host.install_blobs()
	host.install_files()
	host.install_form_data()!
	host.install_form_controls()!
	host.install_form_collections()!
	host.install_select_collections()!
	host.install_text_control_selection()!
	host.install_constraint_validation()!
	host.install_forms()!
	host.install_history()
	host.install_storage()
	host.install_headers()!
	mut global := realm.global_object_record()
	global.define_direct_property(libjs.PropertyName.from_str('document'), host.wrap_node(document.as_node()), libjs.attribute_enumerable)
	for name in ['window', 'self'] {
		global.define_direct_property(libjs.PropertyName.from_str(name), libjs.Value.from_object(global), libjs.attribute_writable | libjs.attribute_configurable)
	}
	mut console := libjs.Object.create(realm, realm.object_prototype)
	for name in ['log', 'warn', 'error', 'info', 'debug'] {
		host.method(mut console, name, 0, fn [host] (mut vm libjs.VM) !libjs.Value {
			mut messages := []string{}
			for index in 0 .. vm.argument_count() {
				messages << console_argument(mut vm, vm.argument(index))!
			}
			if callback := host.hooks.console { callback(messages.join(' ')) }
			return libjs.js_undefined()
		})
	}
	global.define_direct_property(libjs.PropertyName.from_str('console'), libjs.Value.from_object(console), libjs.attribute_writable | libjs.attribute_configurable)
	host.install_inline_event_handlers()
	return host
}

fn (mut host Host) method(mut object libjs.Object, name string, length int, callback libjs.NativeFunctionPointer) {
	host.method_attributes(mut object, name, length, callback, libjs.attribute_writable | libjs.attribute_configurable)
}

fn (mut host Host) method_attributes(mut object libjs.Object, name string, length int, callback libjs.NativeFunctionPointer, attributes u8) {
	object.enable_indexed_properties()
	mut vm := host.vm
	method := libjs.NativeFunction.create(mut vm, host.realm, host.realm.function_prototype, callback, f64(length), libjs.PropertyName.from_str(name), none)
	object.define_direct_property(libjs.PropertyName.from_str(name), libjs.Value.from_object(method.object), attributes)
	host.closures << voidptr(callback)
}

fn (mut host Host) accessor(mut object libjs.Object, name string, getter libjs.NativeFunctionPointer, setter libjs.NativeFunctionPointer) {
	host.accessor_attributes(mut object, name, getter, setter, libjs.attribute_enumerable | libjs.attribute_configurable)
}

fn (mut host Host) accessor_attributes(mut object libjs.Object, name string, getter libjs.NativeFunctionPointer, setter libjs.NativeFunctionPointer, attributes u8) {
	object.enable_indexed_properties()
	mut vm := host.vm
	get := libjs.NativeFunction.create(mut vm, host.realm, host.realm.function_prototype, getter, 0, libjs.PropertyName.from_str(name), 'get')
	host.closures << voidptr(getter)
	mut set := ?&libjs.Object(none)
	if setter != unsafe { nil } {
		set = libjs.NativeFunction.create(mut vm, host.realm, host.realm.function_prototype, setter, 1, libjs.PropertyName.from_str(name), 'set').object
		host.closures << voidptr(setter)
	}
	object.define_direct_accessor(libjs.PropertyName.from_str(name), get.object, set, attributes)
}

fn (host &Host) require_open(mut vm libjs.VM) ! {
	if host.closed || host.document.has_been_destroyed() {
		return vm.throw_error(.type_error, 'Document runtime is closed')
	}
}

fn (mut host Host) changed() {
	if callback := host.hooks.changed { callback() }
	host.document.request_frame()
}

// Retire bindings together with their owning VM. The embedding must stop VM
// entry before this releases callable closure storage (Runtime.close does so).
pub fn (mut host Host) close() {
	if host.closed { return }
	host.closed = true
	host.close_blob_reads()
	host.close_blob_stream_tasks()
	host.close_idle_callbacks()
	host.close_microtasks()
	host.close_timers()
	host.close_animation_frames()
	host.close_mutation_observers()
	host.close_intersection_observers()
	host.close_resize_observers()
	mut owner_document := unsafe { &dom.Document(host.document) }
	owner_document.clear_inline_event_handler_compiler(voidptr(&host))
	for handler in host.inline_handlers {
		if callback := handler.target.get_current_value_of_event_handler(handler.name) {
			if voidptr(callback) == voidptr(handler.callback) { handler.target.set_event_handler_attribute(handler.name, none) }
		}
	}
	host.inline_handlers = []
	host.screens.clear()
	owner_document.clear_custom_element_construction_hook(voidptr(&host))
	host.registries.clear()
	host.active_registries.clear()
	host.html_element_prototypes.clear()
	host.html_element_tags.clear()
	host.navigator_object = unsafe { nil }
	host.navigator_native = unsafe { nil }
	host.navigator_frozen_languages = unsafe { nil }
	host.navigator_languages = []
	if mut binding := host.history_binding {
		binding.state = libjs.js_undefined()
		binding.state_cached = false
	}
	host.history_binding = none
	host.history_object = unsafe { nil }
	host.local_storage_binding = none
	host.session_storage_binding = none
	host.attribute_maps.clear()
	host.attribute_nodes.clear()
	host.location_url = unsafe { nil }
	host.urls.clear()
	host.url_wrappers.clear()
	host.text_encoders.clear()
	host.text_decoders.clear()
	host.blobs.clear()
	host.blob_wrappers.clear()
	host.files.clear()
	host.file_wrappers.clear()
	host.form_data.clear()
	host.form_data_wrappers.clear()
	host.form_data_iterators.clear()
	host.form_event_data.clear()
	host.form_submission_host = none
	host.validity_states.clear()
	host.validity_state_wrappers.clear()
	host.close_fetch()
	host.close_readable_streams()
	for listener in host.listeners {
		if signal := listener.abort_signal {
			if id := listener.abort_algorithm { mut owner := unsafe { &dom.AbortSignal(signal) }; owner.remove_abort_algorithm(id) }
		}
		if listener.attribute {
			listener.target.set_event_handler_attribute(listener.type_, none)
		} else {
			listener.target.remove_event_listener(listener.type_, listener.native, dom.EventListenerOptions{ capture: listener.capture })
		}
	}
	platform.forget_array(mut host.listeners)
	host.close_message_channels()
	for mut document in host.owned_documents {
		document.destroy()
		document.finalize()
	}
	host.owned_documents = []
	for callback in host.closures { platform.release_closure(callback) }
	platform.forget_array(mut host.closures)
	platform.forget_map(mut host.nodes)
	platform.forget_map(mut host.wrappers)
	host.node_list_wrappers.clear()
	host.collection_wrappers.clear()
	host.class_query_cache.clear()
	host.last_tag = ShortTagKey{}
	host.form_controls_collections.clear()
	host.radio_node_lists.clear()
	host.options_collections.clear()
	host.selected_options_wrappers.clear()
	host.token_list_wrappers.clear()
	host.dataset_wrappers.clear()
	platform.forget_map(mut host.events)
	platform.forget_map(mut host.event_wrappers)
	host.pop_state_values.clear()
	host.selections.clear()
	host.selection_wrappers.clear()
	host.close_ranges()
	host.tree_walkers.clear()
	host.dom_rects.clear()
	host.computed_styles.clear()
	host.linked_sheets.clear()
	host.linked_sheet_wrappers.clear()
	platform.forget_map(mut host.event_targets)
	host.media_queries.clear()
	host.abort_controllers.clear()
	host.abort_signals.clear()
	host.abort_signal_wrappers.clear()
	host.dom_exception_wrappers.clear()
	platform.forget_map(mut host.event_target_wrappers)
	host.read_only_rects.clear()
	host.read_only_rect_wrappers.clear()
	platform.forget_map(mut host.style_wrappers)
	platform.forget_map(mut host.style_elements)
	host.headers.clear()
	host.headers_wrappers.clear()
	host.headers_iterators.clear()
	host.queries.clear()
	host.query_wrappers.clear()
	host.query_iterators.clear()
	host.dom_exceptions.clear()
	for callback in [host.hooks.before_callback, host.hooks.after_callback, host.hooks.changed] {
		if function := callback { platform.release_closure(voidptr(function)) }
	}
	if callback := host.hooks.console { platform.release_closure(voidptr(callback)) }
	if callback := host.hooks.exception { platform.release_closure(voidptr(callback)) }
	if callback := host.hooks.can_run_callback { platform.release_closure(voidptr(callback)) }
}

pub fn exception_message(err IError) string {
	if libjs.is_throw_completion(err) {
		value := libjs.thrown_value(err)
		if value.is_object() {
			object := value.as_object()
			if name := object.error_name() {
				return name + ': ' + (object.error_message() or { '' })
			}
		}
		return value.str()
	}
	return err.msg()
}
