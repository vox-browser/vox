module main

import browserjs
import dom
import css
import html
import platform
import strconv
import trustedtypes
import x.json2
import os
import time

@[heap]
struct CompactElementQueryBinding {
	document &dom.Document
	runtime  &browserjs.Runtime
mut:
	elements map[string]&dom.Element
	documents map[string]&dom.Document
	template_documents map[voidptr]&dom.Document
	nodes    map[string]&dom.Node
	keys     map[voidptr]string
	materialized map[string]bool
	style_sheets map[string]&css.CSSStyleSheet
	css_rules map[string]&css.CSSRule
	css_rule_lists map[string]&css.CSSRuleList
	radio_lists map[string]&html.RadioNodeList
	web_animations map[string]voidptr
	web_animation_timelines map[string]voidptr
	// KeyframeEffects created by script, by key.
	web_effects map[string]voidptr
	node_iterators map[string]&dom.NodeIterator
	highlights map[string]&CompactHighlight
	highlight_ranges map[string]CompactHighlightRange
	highlight_registry []CompactHighlightRegistration
	ranges map[string]&dom.Range
	range_keys map[voidptr]string
	attribute_handles map[string]CompactNativeAttribute
	attribute_keys map[voidptr]string
	next_attribute_key int
	next_key int
	scroll_promises map[string]&dom.Promise
	next_scroll_promise int
	temporary_reply_enabled bool
	reply_workspace platform.ThreadScratchScope
}

fn (mut binding CompactElementQueryBinding) seed_initial_owners(elements []&dom.Element,
	policy CompactInitialElementPolicy) {
	for index, element in elements {
		key := '__element_${index}'
		binding.elements[key] = element
		binding.keys[voidptr(element)] = key
		if policy.seeds(element) { binding.materialized[key] = true }
	}
}

fn install_compact_element_content_binding_with_policy(document &dom.Document, mut runtime browserjs.Runtime, policy CompactInitialElementPolicy) !&CompactElementQueryBinding {
	elements := css.query_selector_all(unsafe { &dom.Node(document) }, '*')
	mut binding := &CompactElementQueryBinding{
		document: document
		runtime:  &runtime
	}
	if runtime.engine == .javascriptcore {
		runtime.install_input_files_binding(fn [mut binding] (key string, state string, write bool, value voidptr) !voidptr {
			return binding.input_files(key, state, write, value)
		})!
		runtime.install_trusted_types_policy_binding(document, fn [document] (callback_runtime &browserjs.Runtime, full bool) ! {
			if full {
				flush_compact_dom_mutations(document, callback_runtime)!
			} else {
				settle_compact_dom_mutation_reactions(document, callback_runtime)!
			}
		}, fn [mut binding] (key string, namespace ?string, name string, input trustedtypes.TrustedTypeOrString, namespaced bool, state string) !browserjs.HostFunctionReply {
			return binding.set_trusted_attribute(key, namespace, name, input, namespaced, state, true)
		}, fn [mut binding] (key string, input trustedtypes.TrustedHTML, state string) ! {
			binding.set_trusted_inner_html(key, input, state)!
		})!
	}
	install_compact_mutation_observer_binding(mut binding, mut runtime)!
	install_compact_document_binding(binding, mut runtime)!
	if runtime.engine == .javascriptcore {
		runtime.install_scroll_promise_binding(fn [binding] (key string) ?&dom.Promise {
			mut owner := unsafe { &CompactElementQueryBinding(binding) }
			promise := owner.scroll_promises[key] or { return none }
			owner.scroll_promises.delete(key)
			return promise
		})!
	}
	binding.seed_initial_owners(elements, policy)
	if runtime.engine == .javascriptcore {
		runtime.install_node_event_target_binding(fn [binding] (key string) ?&dom.Node {
			return binding.nodes[key] or { return none }
		}, fn [binding] (node &dom.Node) ?string {
			mut owner := unsafe { &CompactElementQueryBinding(binding) }
			return owner.encode_node_state(node)
		})!
	}
	runtime.add_canvas_element_provider_with_merge(fn [binding] () map[string]&dom.Element {
		return binding.elements.clone()
	}, fn [binding] (key string) ?&dom.Element {
		return binding.elements[key] or { return none }
	}, fn [binding] (element &dom.Element) []string {
		if key := binding.keys[voidptr(element)] { return [key] }
		return []string{}
	}, fn [binding] (registry &browserjs.CanvasElementRegistry) {
		for key, element in binding.elements { registry.set(key, element) }
	})
	runtime.define_host_function('__ladybirdReadElementContent', fn [elements, binding] (input string) !string {
		parts := input.split(':')
		if parts.len != 2 {
			return error('Invalid element content request')
		}
		element := binding.elements[parts[0]] or {
			binding.runtime.canvas_element_for_binding(parts[0]) or {
				index := strconv.atoi(parts[0])!
				if index < 0 || index >= elements.len {
					return error('Invalid element content index')
				}
				elements[index]
			}
		}
		return match parts[1] {
			'textContent' { element.as_node().text_content() or { '' } }
			'innerHTML' { element.inner_html() or { '' } }
			else { return error('Invalid element content property') }
		}
	})!
	runtime.define_temporary_host_function('__ladybirdElementQuery', fn [binding] (input string) !browserjs.HostFunctionReply {
		mut mutable_binding := unsafe { &CompactElementQueryBinding(binding) }
		return mutable_binding.query_with_temporary_reply(input)
	})!
	if runtime.engine == .javascriptcore { install_compact_matches_query(binding, mut runtime)! }
	if runtime.engine == .javascriptcore { install_compact_first_query(binding, mut runtime)! }
	if runtime.engine == .javascriptcore {
		install_compact_attribute_value_query(binding, mut runtime)!
		install_compact_attribute_node_queries(binding, mut runtime)!
	}
	if runtime.engine == .javascriptcore { install_compact_tree_version_query(binding, mut runtime)! }
	runtime.install_html_element_constructor_binding(fn [mut binding] (element &dom.Element) !voidptr {
		// Register the native owner before the existing wrapper provider resolves
		// it, preserving the same identity used by selectors and DOM mutations.
		_ = binding.element_key(element)
		mut runtime := unsafe { &browserjs.Runtime(binding.runtime) }
		return runtime.javascript_event_target(unsafe { &dom.EventTarget(element) }, none)
	}, fn [binding] () ! {
		flush_compact_dom_mutations(binding.document, binding.runtime)!
	})!
	runtime.install_document_name_collection_binding(fn [mut binding] (element &dom.Element) !voidptr {
		_ = binding.element_key(element)
		mut runtime := unsafe { &browserjs.Runtime(binding.runtime) }
		return runtime.javascript_event_target(unsafe { &dom.EventTarget(element) }, none)
	})!
	return binding
}

fn (mut binding CompactElementQueryBinding) query_with_temporary_reply(input string) !browserjs.HostFunctionReply {
	previous_enabled := binding.temporary_reply_enabled
	previous_workspace := binding.reply_workspace
	binding.temporary_reply_enabled = binding.document.native_storage() != unsafe { nil }
	binding.reply_workspace = platform.ThreadScratchScope{}
	defer {
		binding.temporary_reply_enabled = previous_enabled
		binding.reply_workspace = previous_workspace
	}
	value := binding.query(input) or {
		binding.reply_workspace.leave()
		failure := browserjs.copy_host_exception(err)
		binding.reply_workspace.finish()
		return failure
	}
	// Query results are JSON. Keep lone UTF-16 units as escapes while the
	// native host copies the reply through its UTF-8 source-string boundary.
	return browserjs.HostFunctionReply{value: compact_replay_json_result(value), workspace: binding.reply_workspace}
}

fn (mut binding CompactElementQueryBinding) node_for_key(key string) ?&dom.Node {
	if node := binding.nodes[key] { return node }
	element := binding.elements[key] or {
		binding.runtime.canvas_element_for_binding(key) or { return none }
	}
	binding.elements[key] = element
	binding.keys[voidptr(element)] = key.clone()
	return element.as_node()
}

fn (mut binding CompactElementQueryBinding) child_list_root(key string) !&dom.Node {
	if key == '' { return unsafe { &dom.Node(binding.document) } }
	if node := binding.nodes[key] { return node }
	if element := binding.elements[key] {
		// node_for_key also publishes the requested alias as the preferred
		// reverse key. Avoid repeating both writes for a known pair.
		if preferred := binding.keys[voidptr(element)] {
			if preferred == key {
				if compact_query_diagnostics { eprintln('VOX_CHILD_LIST known_receiver') }
				return element.as_node()
			}
		}
	}
	return binding.node_for_key(key) or { return error('TypeError: Invalid Element receiver') }
}

fn (mut binding CompactElementQueryBinding) element_key(element &dom.Element) string {
	if key := binding.keys[voidptr(element)] {
		return key
	}
	// A native host can materialize a script-created element before a selector
	// replays its state. Keep that host's key and its existing owning wrapper.
	if key := binding.runtime.canvas_element_key_for_binding(element) {
		binding.keys[voidptr(element)] = key
		binding.elements[key] = element
		return key
	}
	binding.next_key++
	key := '__query_${binding.next_key}'
	binding.keys[voidptr(element)] = key
	binding.elements[key] = element
	return key
}

fn (mut binding CompactElementQueryBinding) element_state(element &dom.Element) json2.Any {
	transient := platform.transient_arena_entered()
	mut retained := platform.enter_retained_allocations()
	key := binding.element_key(element)
	materialized := binding.materialized[key]
	if !materialized {
		binding.materialized[key] = true
		if transient { prepare_compact_element_serialization(element) }
	}
	retained.finish()
	if materialized {
		return json2.Any({'bridgeKey': json2.Any(key)})
	}
	return binding.initial_element_state(element, key)
}

fn (binding &CompactElementQueryBinding) initial_element_state(element &dom.Element, key string) json2.Any {
	parent_key := if parent := element.as_node().parent_element() {
		binding.keys[voidptr(parent)] or { '' }
	} else {
		''
	}
	index := if key.starts_with('__element_') { key['__element_'.len..].int() } else { -1 }
	if compact_query_diagnostics {
		eprintln('VOX_COMPACT_INITIAL reuse=${!retain_initial_attribute_scans} image=${element.local_name() == 'img'}')
	}
	// Only image completion resolves a URL while building an element record.
	base := if retain_initial_attribute_scans || element.local_name() == 'img' {
		element.document().url.serialize()
	} else {
		''
	}
	mut state := javascript_initial_element_state(element, key, index, parent_key, base, true)
	if voidptr(element.document()) != voidptr(binding.document) {
		state['ownerDocumentKey'] = json2.Any('__document_${element.document().as_node().unique_id()}')
	}
	return json2.Any(state)
}

const late_child_list_dispatch = os.getenv('VOX_LATE_CHILD_LIST_DISPATCH') == '1'
const compact_query_diagnostics = os.getenv('VOX_COMPACT_QUERY_DIAGNOSTICS') != ''

fn (mut binding CompactElementQueryBinding) query(input string) !string {
	diag_started := if compact_query_diagnostics { time.sys_mono_now() } else { u64(0) }
	mut diag_action := ''
	mut diag_replay_ns := u64(0)
	defer {
		if compact_query_diagnostics {
			eprintln('VOX_COMPACT_QUERY action=${diag_action} us=${(time.sys_mono_now() - diag_started) / 1000} replay_us=${diag_replay_ns / 1000} input=${input.len}')
		}
	}
	// Replaying pending mutations and lazily creating DOM metadata can both
	// publish records that outlive this host call. Own the complete query,
	// including replay, rather than just its final operation.
	mut storage := binding.document.native_storage()
	mut allocation_scope := platform.RetainedArenaScope{}
	if storage != unsafe { nil } { allocation_scope = storage.enter_nested() }
	persistent := platform.enter_persistent_if(storage == unsafe { nil } && platform.transient_arena_entered())
	defer {
		platform.leave_persistent(persistent)
		allocation_scope.finish()
	}
	request := decode_compact_element_query_request(input)!
	defer { request.workspace.finish() }
	if compact_query_diagnostics { diag_action = (request.action or { '?' }).clone() + ':' + (request.selector or { '' }).limit(24) }
	diag_replay_started := if compact_query_diagnostics { time.sys_mono_now() } else { u64(0) }
	if snapshot := request.snapshot {
		mut messages := []string{}
		result := replay_compact_dom_snapshot(binding.document, snapshot, binding.runtime, mut messages)
		defer { result.workspace.finish() }
		// Console output stays in the script snapshot for its normal consumer;
		// only DOM replay failures can reject this selector operation.
		mut log_count := request.log_count
		if log_count < 0 { log_count = 0 }
		if log_count > messages.len { log_count = messages.len }
		if messages.len > log_count {
			return error(messages[..messages.len - log_count].join('\n'))
		}
		for key, element in result.elements {
			binding.elements[key] = element
			if (binding.keys[voidptr(element)] or { '' }) != key {
				binding.keys[voidptr(element)] = key.clone()
			}
		}
	}
	if compact_query_diagnostics { diag_replay_ns = time.sys_mono_now() - diag_replay_started }
	// Replayed writes, and earlier native actions, may have queued custom
	// element reactions. Run them before this operation observes the tree;
	// the request's own writes are already applied, preserving their order.
	mut reaction_messages := []string{}
	settle_compact_dom_reactions(binding.document, binding.runtime, mut reaction_messages)!
	if reaction_messages.len != 0 { return error(reaction_messages.join('\n')) }
	selector := request.selector or {
		return error('Invalid selector request')
	}
	action := request.action or { return error('Invalid selector action') }
	key := request.key
	// Navigation prefetch and live NodeLists share the same operation.
	// Resolve the receiver only after replay and custom element reactions.
	if !late_child_list_dispatch && action == 'childNodes' {
		root := binding.child_list_root(key)!
		return binding.node_tree_query(root, action, selector)
	}
	if action == 'flushDOM' { return 'null' }
	if action == 'nativeAttribute' { return binding.native_attribute_query(key, selector) }
	if action == 'nonce' { return binding.nonce_query(key, selector) }
	if action == 'cssInsert' {
		return binding.apply_sheet_request(compact_sheet_insert_request(key, selector)!)
	}
	if action == 'cssSheet' { return binding.css_sheet_query(selector) }
	if action == 'typedStyleMap' { return binding.typed_style_map_query(key, selector) }
	if action == 'linkSheet' { return binding.link_sheet_query(key) }
	if action == 'inputValue' { return binding.input_value_query(key, selector) }
	if action == 'internalsSendText' { return binding.internals_send_text(key, selector) }
	if action == 'internalsWheel' { return binding.internals_wheel(selector) }
	if action == 'testdriverClick' { return binding.testdriver_click(key, selector) }
	if action == 'inputFilesOwner' {
		_ = binding.equality_node(key, json2.decode[json2.Any](selector)!)!
		return 'null'
	}
	if action == 'formControls' { return binding.form_controls_query(key, selector) }
	if action == 'geometry' && selector.starts_with('{') {
		return binding.client_rects_query(key, selector)
	}
	if action == 'templateContent' { return binding.template_content_query(key, selector) }
	if action == 'urlPattern' { return compact_url_pattern_query(selector) }
	if action == 'webAnimation' { return binding.web_animation_query(key, selector) }
	if action == 'nodeIterator' { return binding.node_iterator_query(key, selector) }
	if action == 'registerProperty' { return binding.register_property_query(selector) }
	if action == 'xpath' { return binding.xpath_query(key, selector) }
	if action == 'textSelection' { return binding.text_selection_query(key, selector) }
	if action == 'range' { return binding.range_query(key, selector) }
	if action == 'highlight' { return binding.highlight_query(selector) }
	if action == 'svgGeometry' { return binding.svg_geometry_query(key, selector) }
	if action == 'documentWrite' { return binding.document_write_query(key, selector) }
	if action == 'outerHTML' { return binding.outer_html_query(key, selector) }
	if action == 'innerText' { return binding.inner_text_query(key, selector) }
	if action == 'nodeMember' { return binding.node_member_query(key, selector) }
	if action == 'formValidation' { return binding.form_validation_query(key, selector) }
	if action == 'origin' { return binding.origin_query(selector) }
	if action == 'domMatrix' { return binding.dom_matrix_query(selector) }
	if action == 'dialog' { return binding.dialog_query(key, selector) }
	if action == 'inputNumber' { return binding.input_number_query(key, selector) }
	if action == 'trustedTypes' { return compact_trusted_types_query(selector) }
	if action == 'tokenList' { return binding.token_list_query(key, selector) }
	if action == 'selection' { return binding.selection_query(key, selector) }
	if action == 'editing' { return binding.editing_query(key, selector) }
	if action == 'compressionTransform' { return compact_compression_query(selector) }
	if action == 'isEqualNode' { return binding.equal_node_query(key, selector) }
	if action == 'compareDocumentPosition' { return binding.node_position_query(key, selector) }
	if action == 'replaceChild' { return binding.replace_child_query(key, selector) }
	if action == 'normalize' {
		normalize_request := json2.decode[map[string]json2.Any](selector)!
		mut node := binding.equality_node(key, normalize_request['ownState'] or { json2.Any(json2.Null{}) })!
		connected := node.is_connected()
		node.normalize()!
		if connected { binding.note_node_tree_mutation() }
		return 'null'
	}
	if action == 'attachShadow' { return binding.attach_shadow_query(key, selector) }
	if key.starts_with('__created_') && action in ['shadowRoot', 'setMarkup', 'getRootNode'] {
		if binding.node_for_key(key) == none {
			request_state := json2.decode[map[string]json2.Any](selector)!
			state := if action == 'shadowRoot' { json2.Any(request_state) } else {
				request_state['state'] or { json2.Any(json2.Null{}) }
			}
			binding.materialize_shadow_host(key, state)!
		}
	}
	if action in ['elementFromPoint', 'elementsFromPoint'] {
		return binding.hit_test_query(action, selector)
	}
	if action == 'state' {
		node := binding.node_for_key(key) or { return 'null' }
		return binding.encode_node_state(node)
	}
	if action == 'snapshotStates' {
		return binding.encode_element_states(css.query_selector_all(binding.document.as_node(), '*'))
	}
	if action == 'namedElements' { return binding.named_elements_query(selector) }
	// A script-created element can remain entirely in the compact realm until
	// its first insertion. Once materialized, its live native owner also tracks
	// subtree adoption and removal without relying on a cached parent key.
	if action == 'ownerDocument' && key.starts_with('__created_') {
		if node := binding.node_for_key(key) {
			return binding.document_query(node, action, selector)
		}
		return binding.encode_document_state(binding.document)
	}
	root := if key == '' {
		unsafe { &dom.Node(binding.document) }
	} else {
		binding.node_for_key(key) or { return error('TypeError: Invalid Element receiver') }
	}
	if action == 'documentAll' { return binding.document_all_query(root, selector) }
	if action in ['importNode', 'createHTMLDocument', 'parseFromString', 'createDocument', 'constructDocument', 'createDocumentType',
		'createProcessingInstruction', 'createCDATASection', 'documentNode', 'documentValue', 'documentCurrentScript', 'setDocumentTitle',
		'documentCreateElement', 'documentCreateElementWithOptions', 'documentCreateElementNS', 'documentElementById', 'ownerDocument', 'elementURL'] {
		return binding.document_query(root, action, selector)
	}
	if action == 'removeChild' { return binding.remove_child_query(root, selector) }
	if action == 'contains' { return binding.contains_query(root, selector) }
	if action == 'nodeConnected' { return json2.encode(root.is_connected()) }
	if action == 'insertAdjacentHTML' { return binding.insert_adjacent_html_query(root, selector) }
	if action == 'characterData' { return binding.character_data_query(root, selector) }
	if action == 'documentStyleSheets' { return binding.document_style_sheets_query(root) }
	if action == 'typedStyle' { return compact_typed_style_query(root, selector) }
	if action == 'computedAccessibility' { return compact_accessibility_query(root, selector) }
	if action == 'doctypeValue' {
		if !root.is_document_type() { return error('TypeError: Illegal DocumentType receiver') }
		doctype := unsafe { &dom.DocumentType(root) }
		return json2.encode(match selector {
			'name' { doctype.name() }
			'publicId' { doctype.public_id() }
			'systemId' { doctype.system_id() }
			else { return error('Invalid DocumentType property') }
		})
	}
	if action == 'childNodeMutation' { return binding.child_node_query(root, selector) }
	if action == 'parentNodeMutation' { return binding.parent_node_query(root, selector) }
	if action == 'dataset' { return binding.dataset_query(root, selector) }
	if action in ['shadowRoot', 'shadowHost', 'shadowValue', 'shadowElementById', 'getRootNode'] {
		return binding.shadow_query(root, action, selector)
	}
	if action == 'setMarkup' { return binding.set_markup_query(root, selector) }
	if action == 'inlineStyle' { return binding.inline_style_query(root, selector) }
	if action == 'createComment' { return binding.create_comment_query(root, selector) }
	if action in ['childElements', 'childElementCount', 'childElementAt'] {
		return binding.child_elements_query(root, action, selector)
	}
	if action in ['createText', 'createFragment', 'childNodes', 'nodeText', 'setNodeText', 'appendNode', 'insertNode'] {
		return binding.node_tree_query(root, action, selector)
	}
	if action == 'getElementsByTagName' { return binding.tag_collection_query(root, selector) }
	if action in ['lastChild', 'firstChild', 'nextSibling', 'previousSibling'] {
		compact_navigation_query_counts[0]++
		return binding.node_relation_query(root, match action {
			'lastChild' { 'last' }
			'firstChild' { 'first' }
			'nextSibling' { 'next' }
			else { 'previous' }
		})
	}
	if action == 'nodeParent' { return binding.node_relation_query(root, 'parent') }
	if action == 'cachedParent' { return binding.cached_parent_query(root) }
	if action == 'geometry' { return compact_element_geometry_query(root, selector) }
	if action == 'setScroll' { return compact_element_set_scroll(root, selector, binding.runtime) }
	if action == 'scrollIntoView' {
		mut element := root.as_element() or { return error('TypeError: Invalid Element receiver') }
		scroll_request := json2.decode[map[string]json2.Any](selector)!
		position := fn (value string, fallback dom.ScrollLogicalPosition) dom.ScrollLogicalPosition {
			return match value {
				'start' { dom.ScrollLogicalPosition.start }
				'center' { dom.ScrollLogicalPosition.center }
				'end' { dom.ScrollLogicalPosition.end_ }
				'nearest' { dom.ScrollLogicalPosition.nearest }
				else { fallback }
			}
		}
		mut options := dom.ScrollIntoViewOptions{}
		options.block = position(json_string_property(scroll_request, 'block') or { '' }, .start)
		options.inline_ = position(json_string_property(scroll_request, 'inline') or { '' }, .nearest)
		options.behavior = match json_string_property(scroll_request, 'behavior') or { 'auto' } {
			'smooth' { dom.ScrollBehavior.smooth }
			'instant' { dom.ScrollBehavior.instant }
			else { dom.ScrollBehavior.auto_ }
		}
		if (json_string_property(scroll_request, 'container') or { 'all' }) == 'nearest' { options.container = .nearest }
		promise := element.scroll_into_view_with_options(options)
		mut runtime := unsafe { &browserjs.Runtime(binding.runtime) }
		runtime.mark_document_state_dirty()
		runtime.mark_document_replay_effects()
		promise_key := 'scroll:${binding.next_scroll_promise}'
		binding.next_scroll_promise++
		binding.scroll_promises[promise_key] = promise
		return json2.encode(promise_key)
	}
	if action in ['windowScroll', 'elementScroll'] {
		promise := compact_scroll_method(root, selector, action == 'windowScroll', binding.runtime)!
		promise_key := 'scroll:${binding.next_scroll_promise}'
		binding.next_scroll_promise++
		binding.scroll_promises[promise_key] = promise
		return json2.encode(promise_key)
	}
	if action == 'offsetParent' {
		element := root.as_element() or { return error('TypeError: Invalid Element receiver') }
		if !element.is_html_element() { return 'null' }
		parent := html.html_element_offset_parent(unsafe { &dom.HTMLElement(element) }) or { return 'null' }
		return binding.encode_element_state(parent)
	}
	if action in ['nodeValue', 'setNodeValue'] {
		return binding.node_value_query(root, action, selector)
	}
	if action == 'computedStyle' {
		return compact_computed_style_query(root, selector)
	}
	if action == 'eventAncestors' {
		// Snapshot the native element path before JavaScript listeners can move
		// the target. One request also hydrates any previously unseeded owner.
		mut ancestors := []json2.Any{}
		mut current := root.parent_element()
		for current != none {
			parent := current or { break }
			ancestors << binding.element_state(parent)
			current = parent.as_node().parent_element()
		}
		return json2.encode(ancestors)
	}
	if action == 'elementRelative' {
		// NonDocumentTypeChildNode and ParentNode element navigation.
		parent := unsafe { &dom.ParentNode(root) }
		found := match selector {
			'next' { root.next_element_sibling() }
			'previous' { root.previous_element_sibling() }
			'first' { parent.first_element_child() }
			'last' { parent.last_element_child() }
			else { return error('Invalid element relation') }
		}
		return if element := found { binding.encode_element_state(element) } else { 'null' }
	}
	if action in ['optionSelected', 'setOptionSelected'] {
		element := root.as_element() or { return error('TypeError: Invalid Element receiver') }
		if !element.is_html_element() || element.local_name() != 'option' {
			return error('TypeError: Illegal HTMLOptionElement receiver')
		}
		option := unsafe { &dom.HTMLOptionElement(element) }
		if select_element := html.html_option_element_nearest_select(option) {
			// As for select values, initialize a select that layout has not
			// prepared yet, preserving explicitly cleared selections.
			select_node := unsafe { &dom.Element(select_element) }
			if select_node.shadow_root() == none {
				html.html_select_element_update_selectedness(select_element)
			}
			mut model := html.HTMLSelectElementModel.create(select_element)
			model.create_shadow_tree_if_needed()
		}
		if action == 'setOptionSelected' {
			html.html_option_element_set_selected(option, selector == 'true')
		}
		return json2.encode(html.html_option_element_selected(option))
	}
	if action in ['selectedIndex', 'setSelectedIndex', 'selectValue', 'setSelectValue'] {
		// HTMLSelectElement value and selectedIndex over the live options.
		element := root.as_element() or { return error('TypeError: Invalid Element receiver') }
		if !element.is_html_element() || element.local_name() != 'select' {
			return error('TypeError: Illegal HTMLSelectElement receiver')
		}
		select_element := unsafe { &dom.HTMLSelectElement(element) }
		if action == 'selectValue' || action == 'setSelectValue' {
			mut model := html.HTMLSelectElementModel.create(select_element)
			// Plain parsed documents may be queried before layout initializes the
			// control. Initialize once, preserving explicitly cleared selections.
			if element.shadow_root() == none { html.html_select_element_update_selectedness(select_element) }
			model.create_shadow_tree_if_needed()
			if action == 'setSelectValue' { html.set_html_select_element_value(select_element, selector) }
			return json2.encode(html.html_select_element_value(select_element))
		}
		if action == 'setSelectedIndex' {
			mut model := html.HTMLSelectElementModel.create(select_element)
			model.create_shadow_tree_if_needed()
			html.set_html_select_element_selected_index(select_element, i32(selector.int()))
		}
		return json2.encode(if element.shadow_root() != none {
			html.html_select_element_selected_index(select_element)
		} else {
			compact_select_selected_index(select_element)
		})
	}
	if action == 'cloneNode' {
		// Node.cloneNode() on the live element: the detached copy keeps a bridge
		// key, so later attribute writes, queries and insertion reach it.
		working_copy := root.clone_node_binding(selector == 'deep')!
		copy_compact_script_started_state(root, working_copy)
		// cloneNode() is [CEReactions]: a customized built-in copy is upgraded
		// before it is returned.
		mut clone_document := unsafe { &dom.Document(working_copy.document()) }
		clone_document.invoke_custom_element_reactions()
		return binding.encode_node_state(working_copy)
	}
	if action == 'getElementById' {
		return if element := binding.document.get_element_by_id(selector) {
			binding.encode_element_state(element)
		} else {
			'null'
		}
	}
	if action == 'getElementsByClassName' {
		// Recreate the native filter per read: its cache currently versions tree
		// changes, while attribute-only class edits must also be visible here.
		mut parent := unsafe { &dom.ParentNode(root) }
		collection := parent.get_elements_by_class_name(selector)
		return binding.encode_element_states(collection.collect_matching_elements())
	}
	css.install_document_selector_query_hook(binding.document)
	// Use the DOM entry point for validation, preserving its SyntaxError before
	// queries that otherwise return no matches for an invalid selector.
	validation_element := root.as_element() or {
		binding.document.document_element() or { return error('Invalid selector document') }
	}
	matched := validation_element.matches(selector)!
	if action == 'matches' { return json2.encode(matched) }
	if action == 'closest' {
		return if element := validation_element.closest(selector) {
			binding.encode_element_state(element)
		} else {
			'null'
		}
	}
	if action == 'querySelector' {
		parent := unsafe { &dom.ParentNode(root) }
		return if element := parent.query_selector(selector) {
			binding.encode_element_state(element)
		} else {
			'null'
		}
	}
	if action == 'querySelectorAll' {
		parent := unsafe { &dom.ParentNode(root) }
		list := parent.query_selector_all(selector)!
		mut elements := []&dom.Element{cap: list.nodes.len}
		for node in list.nodes {
			element := node.as_element() or { continue }
			elements << element
		}
		return binding.encode_element_states(elements)
	}
	return error('Invalid selector action')
}

// Reads flush pending compact mutations through the same native query boundary
// as selectors. A saved collection therefore stays live without maintaining a
// second JavaScript tree or escaping class names into a selector.
// Same-binary control for the class collection member cache below.
const uncached_class_collections = os.getenv('VOX_UNCACHED_CLASS_COLLECTIONS') != ''

fn compact_class_collection_bootstrap() string {
	return r'
const __classContentVersion=globalThis.__ladybirdDOMContentVersion,__classCacheMembers=' + (if uncached_class_collections { 'false' } else { 'typeof __classContentVersion==="function"' }) + r';
function __classCollection(key, classNames, reader, namedReader, indexed) {
 // Length, indexed and iterated reads wrap only the elements they return;
 // getElementsByClassName(name)[0] no longer builds a facade for every match.
 // A reply carries the full state of an element once; retain every state
 // it introduces so later replies may refer to it by key alone.
 // Membership changes only with the tree or an attribute, and pending script
 // writes reach the tree through the query itself. While neither happened,
 // a length or indexed read reuses the last reply instead of matching and
 // encoding every member again, which made a counted loop quadratic.
 let cachedVersion=-1,cachedStates=null;
 const states=reader?null:(()=>{
  if(cachedStates!==null&&__classCacheMembers&&!__compactHasPendingDOMState()&&__classContentVersion()===cachedVersion)return cachedStates;
  const list=__queryElements(key,"getElementsByClassName",classNames,true);for(const value of list)if(value!==null&&!__state.elements[value.bridgeKey])__state.elements[value.bridgeKey]=value;
  if(__classCacheMembers){cachedStates=list;cachedVersion=__classContentVersion();}
  return list;
 });
 const read=reader||(()=>states().map(__queryElement));
 const count=indexed?indexed.count:()=>states?states().length:read().length;
 const at=indexed?index=>indexed.item(index)||undefined:index=>{if(!states)return read()[index];const state=states()[index];return state===undefined?undefined:__queryElement(state);};
 function named(elements,name) {
  if(namedReader)return namedReader(name);
  if(name==="")return null;
  for(const element of elements){
   const state=__elementApply(__elementRecordGet,__elementRecords,[element]);
   if(__compactNativeAttributes.read(state,"id",true)===name||(state.namespaceURI==="http://www.w3.org/1999/xhtml"&&__compactNativeAttributes.read(state,"name",true)===name))return element;
  }
  return null;
 }
 function isIndex(property){return typeof property==="string"&&/^(0|[1-9][0-9]*)$/.test(property)&&Number(property)<4294967295;}
 const target={
  item(index){if(arguments.length===0)throw new TypeError("item requires an index");index=(+index)>>>0;return at(index)||null;},
  namedItem(name){if(arguments.length===0)throw new TypeError("namedItem requires a name");if(typeof name==="symbol")throw new TypeError("Cannot convert a Symbol to a string");name=String(name);return named(read(),name);},
  *[Symbol.iterator](){for(let index=0;;index++){const element=at(index);if(element===undefined)return;yield element;}}
 };
 Object.setPrototypeOf(target,HTMLCollection.prototype);
 for(const method of ["item","namedItem",Symbol.iterator])Object.defineProperty(target,method,{enumerable:false});
 Object.defineProperty(target,Symbol.toStringTag,{value:"HTMLCollection",configurable:true});
 return new Proxy(target,{
  get(target,property,receiver){
   if(property==="length")return count();
   if(Reflect.has(target,property))return Reflect.get(target,property,receiver);
   if(isIndex(property))return at(Number(property));
   if(typeof property==="string")return named(read(),property)||undefined;
  },
  has(target,property){return property==="length"||Reflect.has(target,property)||(isIndex(property)?Number(property)<count():typeof property==="string"&&named(read(),property)!==null);},
  ownKeys(target){
   const elements=read(),keys=Reflect.ownKeys(target);
   for(let index=0;index<elements.length;index++)keys.push(String(index));
   for(const element of elements){const state=__elementApply(__elementRecordGet,__elementRecords,[element]);for(const name of [__compactNativeAttributes.read(state,"id",true),state.namespaceURI==="http://www.w3.org/1999/xhtml"?__compactNativeAttributes.read(state,"name",true):""])if(name&&name!=="length"&&!Reflect.has(target,name)&&!keys.includes(name))keys.push(name);}
   return keys;
  },
  getOwnPropertyDescriptor(target,property){
   const own=Reflect.getOwnPropertyDescriptor(target,property);if(own)return own;
   if(property==="length")return{value:count(),writable:false,enumerable:false,configurable:true};
   if(isIndex(property)){const element=at(Number(property));if(element)return{value:element,writable:false,enumerable:true,configurable:true};}
   else if(typeof property==="string"){const element=named(read(),property);if(element)return{value:element,writable:false,enumerable:false,configurable:true};}
  }
 });
}
Object.defineProperty(Element.prototype,"getElementsByClassName",{value:function getElementsByClassName(classNames){
 "use strict";
 const state=__elementApply(__elementRecordGet,__elementRecords,[this]);
 if(!state)throw new TypeError("Illegal Element receiver");
 if(arguments.length===0)throw new TypeError("getElementsByClassName requires class names");
 if(typeof classNames==="symbol")throw new TypeError("Cannot convert a Symbol to a string");
 return __classCollection(state.bridgeKey,String(classNames));
},writable:true,enumerable:true,configurable:true});
// ParentNode.children: the child elements, read from the live document. An
// element that exists only in the script has none there yet.
Object.defineProperty(Element.prototype,"children",{get:function(){
 const state=__elementApply(__elementRecordGet,__elementRecords,[this]);
 if(!state)throw new TypeError("Illegal Element receiver");
 // Wrapper caches must not enter mutation snapshots: serializing a live
 // collection would query native state while that snapshot is being flushed.
 if(!state.__children){
  const hasNativeChildren=()=>!state.created||!!state.parentKey;
  Object.defineProperty(state,"__children",{value:__classCollection(state.bridgeKey,"",
   ()=>hasNativeChildren()?__queryElements(state.bridgeKey,"childElements",""):[],undefined,{
    count:()=>hasNativeChildren()?__queryElements(state.bridgeKey,"childElementCount","",true):0,
    item:index=>hasNativeChildren()?__queryElements(state.bridgeKey,"childElementAt",String(index)):null
   })});
 }
 return state.__children;
},enumerable:true,configurable:true});
// Element navigation read from the live document. An element that exists only
// in the script has no document relatives yet.
for(const [name,relation] of [["nextElementSibling","next"],["previousElementSibling","previous"],["firstElementChild","first"],["lastElementChild","last"]]){
 Object.defineProperty(Element.prototype,name,{get:function(){
  const state=__elementApply(__elementRecordGet,__elementRecords,[this]);
  if(!state)throw new TypeError("Illegal Element receiver");
  if(state.created&&!state.parentKey)return null;
  return __queryElements(state.bridgeKey,"elementRelative",relation);
 },enumerable:true,configurable:true});
}
Object.defineProperty(Element.prototype,"childElementCount",{get:function(){return this.children.length;},enumerable:true,configurable:true});
// Node.hasChildNodes(): pending content writes from the script take precedence
// over the children the document reported.
Object.defineProperty(Element.prototype,"hasChildNodes",{value:function hasChildNodes(){
 const state=__elementApply(__elementRecordGet,__elementRecords,[this]);
 if(!state)throw new TypeError("Illegal Element receiver");
 if(state.innerHTMLDirty)return state.innerHTML!=="";
 if(state.textContentDirty)return state.textContent!=="";
 // Markup and other native writes change children without updating the
 // cached flag; a script-created element not yet in the tree keeps it.
 try{return __queryElements(state.bridgeKey,"firstChild","")!==null;}catch(error){return !!state.hasChildren;}
},writable:true,enumerable:true,configurable:true});
// Document.forms: the form elements of the document, named by id or name.
// The images, embeds/plugins, links and scripts collections are the same kind
// of live HTMLCollection over the elements of the document.
for(const [name,selector] of [["forms","form"],["images","img"],["embeds","embed"],["plugins","embed"],["links","a[href],area[href]"],["scripts","script"]]){
 const collection=__classCollection("","",()=>__queryElements("","querySelectorAll",selector));
 Object.defineProperty(document,name,{get:function(){return collection;},enumerable:true,configurable:true});
}
document.getElementsByClassName=function getElementsByClassName(classNames){
 "use strict";
 if(this!==document)throw new TypeError("Illegal Document receiver");
 if(arguments.length===0)throw new TypeError("getElementsByClassName requires class names");
 if(typeof classNames==="symbol")throw new TypeError("Cannot convert a Symbol to a string");
 return __classCollection("",String(classNames));
};
' + compact_form_controls_bootstrap()
}
