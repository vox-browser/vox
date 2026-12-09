module libjsdom

import css
import dom
import libjs
import os
import platform

fn (mut host Host) wrap_node(node &dom.Node) libjs.Value {
	if wrapper := host.wrappers[node.unique_id()] { return libjs.Value.from_object(wrapper) }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	is_html := if element := node.as_element() { element.is_html_element() } else { false }
	interface_name := if is_html {
		element := node.as_element() or { panic('Missing native HTML element') }
		host.html_element_tags[element.local_name()] or { if dom.is_unknown_html_element(element.local_name()) { 'HTMLUnknownElement' } else { 'HTMLElement' } }
	} else { '' }
	prototype := if node.is_element() {
		if is_html { host.html_element_prototypes[interface_name] or { host.html_element_prototype } } else { host.element_prototype }
	} else if node.is_document() {
		host.document_prototype
	} else if node.is_attribute() {
		host.attribute_prototype
	} else if node.is_shadow_root() {
		host.shadow_root_prototype
	} else if node.is_document_fragment() {
		host.fragment_prototype
	} else if node.is_character_data() {
		match node.node_type_value() {
			3 { host.text_prototype }
			4 { host.cdata_prototype }
			8 { host.comment_prototype }
			else { host.character_data_prototype }
		}
	} else {
		host.node_prototype
	}
	mut object := libjs.Object.create(host.realm, prototype)
	object.class_name = if node.is_element() {
		if is_html { interface_name } else { 'Element' }
	} else if node.is_document() {
		'Document'
	} else if node.is_attribute() {
		'Attr'
	} else if node.is_shadow_root() {
		'ShadowRoot'
	} else if node.is_document_fragment() {
		'DocumentFragment'
	} else if node.is_character_data() {
		match node.node_type_value() { 3 { 'Text' } 4 { 'CDATASection' } 8 { 'Comment' } else { 'CharacterData' } }
	} else {
		'Node'
	}
	host.wrappers[node.unique_id()] = object
	host.nodes[voidptr(object)] = node
	if is_html {
		if element := node.as_element() {
			if element.local_name() == 'select' { host.attach_select_indices(mut object, element) }
			if element.local_name() == 'form' { host.attach_form_properties(mut object, element) }
			// Script can select a resource before the element is connected.
			if interface_name == 'HTMLAudioElement' || interface_name == 'HTMLVideoElement' {
				if prepare := host.hooks.prepare_media { prepare(element) }
			}
		}
	}
	return libjs.Value.from_object(object)
}

fn (host &Host) node(mut vm libjs.VM) !&dom.Node {
	host.require_open(mut vm)!
	if vm.this_value().is_object() {
		if node := host.nodes[voidptr(vm.this_value().as_object())] { return node }
	}
	return vm.throw_error(.type_error, 'DOM method called on incompatible receiver')
}

fn (host &Host) element(mut vm libjs.VM) !&dom.Element {
	node := host.node(mut vm)!
	return node.as_element() or { return vm.throw_error(.type_error, 'Element method called on incompatible receiver') }
}

fn (mut host Host) install_nodes() ! {
	host.install_event_target_interface()
	mut node := libjs.Object.create(host.realm, host.event_target_prototype)
	host.node_prototype = node
	mut element := libjs.Object.create(host.realm, node)
	host.element_prototype = element
	mut document := libjs.Object.create(host.realm, node)
	host.document_prototype = document
	mut fragment := libjs.Object.create(host.realm, node)
	host.fragment_prototype = fragment
	host.method(mut fragment, 'getElementById', 1, fn [host] (mut vm libjs.VM) !libjs.Value {
		actual := host.node(mut vm)!
		if !actual.is_document_fragment() { return vm.throw_error(.type_error, 'getElementById requires a document fragment') }
		if vm.argument_count() < 1 { return vm.throw_error(.type_error, 'getElementById requires an id') }
		key := vm.argument(0).to_primitive_string(mut vm)!.str()
		parent := unsafe { &dom.ParentNode(actual) }
		mut owner := unsafe { &Host(host) }
		return if found := parent.get_element_by_id(key) { owner.wrap_node(found.as_node()) } else { libjs.js_null() }
	})
	mut collection_prototype := libjs.Object.create(host.realm, host.realm.object_prototype)
	host.collection_prototype = collection_prototype
	host.accessor(mut collection_prototype, 'length', fn [host] (mut vm libjs.VM) !libjs.Value {
		collection := host.collection_receiver(mut vm)!
		if uses_collection_cached_reads() && collection is &dom.HTMLCollection {
			length := collection.cached_length()
			if length >= 0 { return libjs.Value.from_f64(f64(length)) }
		}
		persistent := platform.enter_persistent(); defer { platform.leave_persistent(persistent) }
		return libjs.Value.from_f64(f64(collection.length()))
	}, unsafe { nil })
	for name in ['item', 'namedItem'] {
		host.method_attributes(mut collection_prototype, name, 1, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			collection := host.collection_receiver(mut vm)!
			if vm.argument_count() == 0 { return vm.throw_error(.type_error, 'HTMLCollection.${name} requires an argument') }
			persistent := platform.enter_persistent(); defer { platform.leave_persistent(persistent) }
			mut owner := unsafe { &Host(host) }
			mut element := ?&dom.Element(none)
			if name == 'item' {
				element = collection.item(int(vm.argument(0).to_u32(mut vm)!))
			} else {
				element = collection.named_item(vm.argument(0).to_primitive_string(mut vm)!.str())
			}
			return if found := element { owner.wrap_node(found.as_node()) } else { libjs.js_null() }
		}, libjs.attribute_writable | libjs.attribute_enumerable | libjs.attribute_configurable)
	}
	for name in ['parentNode', 'parentElement', 'firstChild', 'lastChild', 'previousSibling', 'nextSibling', 'nextElementSibling',
		'previousElementSibling', 'ownerDocument', 'nodeName', 'nodeType', 'textContent'] {
		getter := fn [host, name] (mut vm libjs.VM) !libjs.Value {
			mut owner := unsafe { &Host(host) }
			actual := host.node(mut vm)!
			match name {
				'nodeName' {
					return libjs.Value.from_string(vm.create_string_from_str(actual.node_name()))
				}
				'nodeType' { return libjs.Value.from_i32(i32(actual.node_type_value())) }
				'textContent' {
					return if text := actual.text_content() {
						libjs.Value.from_string(vm.create_string_from_str(text))
					} else {
						libjs.js_null()
					}
				}
				'parentNode' {
					if parent := actual.parent() { return owner.wrap_node(parent) }
				}
				'parentElement' {
					if parent := actual.parent_element() {
						return owner.wrap_node(parent.as_node())
					}
				}
				'nextSibling' {
					if sibling := actual.next_sibling() { return owner.wrap_node(sibling) }
				}
				'previousSibling' {
					if sibling := actual.previous_sibling() { return owner.wrap_node(sibling) }
				}
				'firstChild' {
					if child := actual.first_child() { return owner.wrap_node(child) }
				}
				'lastChild' {
					if child := actual.last_child() { return owner.wrap_node(child) }
				}
				'nextElementSibling' {
					if sibling := actual.next_element_sibling() {
						return owner.wrap_node(sibling.as_node())
					}
				}
				'previousElementSibling' {
					if sibling := actual.previous_element_sibling() {
						return owner.wrap_node(sibling.as_node())
					}
				}
				'ownerDocument' {
					if document := actual.owner_document() { return owner.wrap_node(document.as_node()) }
				}
				else {}
			}
			return libjs.js_null()
		}
		setter := if name == 'textContent' {
			libjs.NativeFunctionPointer(fn [host] (mut vm libjs.VM) !libjs.Value {
				mut actual := unsafe { &dom.Node(host.node(mut vm)!) }
				value := vm.argument(0)
				text := if value.is_nullish() {
					''
				} else {
					value.to_primitive_string(mut vm)!.str()
				}
				actual.set_text_content(text)!
				mut owner := unsafe { &Host(host) }
				owner.drain_custom_elements()
				owner.changed()
				return libjs.js_undefined()
			})
		} else {
			unsafe { nil }
		}
		host.accessor(mut node, name, getter, setter)
	}
	for name in ['id', 'className', 'href', 'innerHTML', 'outerHTML', 'tagName'] {
		host.accessor(mut element, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			actual := host.element(mut vm)!
			value := match name {
				'id' { actual.get_attribute_value('id') }
				'className' { actual.get_attribute_value('class') }
				'href' {
					if href := actual.get_attribute('href') {
						mut owner := unsafe { &Host(host) }
						return owner.element_href_value(mut vm, actual, href)
					}
					''
				}
				'innerHTML' { actual.inner_html()! }
				'outerHTML' { actual.outer_html()! }
				else { actual.node_name() }
			}
			return libjs.Value.from_string(vm.create_string_from_str(value))
		}, if name in ['id', 'className', 'href', 'innerHTML', 'outerHTML'] {
			libjs.NativeFunctionPointer(fn [host, name] (mut vm libjs.VM) !libjs.Value {
				mut actual := unsafe { &dom.Element(host.element(mut vm)!) }
				text := if name in ['innerHTML', 'outerHTML'] && vm.argument(0).is_null() {
					''
				} else {
					vm.argument(0).to_primitive_string(mut vm)!.str()
				}
				match name {
					'innerHTML' { actual.set_inner_html(text)! }
					'outerHTML' { actual.set_outer_html(text)! }
					else {
						actual.set_attribute_value(if name == 'className' { 'class' } else { name }, text)
					}
				}
				mut owner := unsafe { &Host(host) }
				owner.drain_custom_elements()
				owner.changed()
				return libjs.js_undefined()
			})
		} else {
			unsafe { nil }
		})
	}
	host.method_attributes(mut element, 'setHTMLUnsafe', 1, fn [host] (mut vm libjs.VM) !libjs.Value {
		mut native := unsafe { &dom.Element(host.element(mut vm)!) }
		if vm.argument_count() == 0 { return vm.throw_error(.type_error, 'setHTMLUnsafe requires HTML') }
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		text := vm.argument(0).to_primitive_string(mut vm)!.str()
		mut owner := unsafe { &Host(host) }
		native.set_html_unsafe(text) or { return owner.dom_error(mut vm, err) }
		owner.drain_custom_elements()
		owner.changed()
		return libjs.js_undefined()
	}, libjs.attribute_writable | libjs.attribute_enumerable | libjs.attribute_configurable)
	for name in ['getAttribute', 'setAttribute', 'removeAttribute', 'hasAttribute'] {
		host.method(mut element, name, if name == 'setAttribute' { 2 } else { 1 }, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			mut actual := unsafe { &dom.Element(host.element(mut vm)!) }
			key := vm.argument(0).to_primitive_string(mut vm)!.str()
			if name == 'hasAttribute' { return libjs.Value.from_bool(actual.has_attribute(key)) }
			if name == 'getAttribute' {
				return if actual.has_attribute(key) {
					libjs.Value.from_string(vm.create_string_from_str(actual.get_attribute_value(key)))
				} else {
					libjs.js_null()
				}
			}
			if name == 'setAttribute' {
				actual.set_attribute_value(key, vm.argument(1).to_primitive_string(mut vm)!.str())
			} else {
				actual.remove_attribute(key)
			}
			mut owner := unsafe { &Host(host) }
			owner.drain_custom_elements()
			owner.changed()
			return libjs.js_undefined()
		})
	}
	for name in ['getElementsByClassName', 'getElementsByTagName', 'querySelector'] {
		mut prototypes := [element, document]
		if name == 'querySelector' { prototypes << fragment }
		for mut prototype in prototypes {
			host.method(mut prototype, name, 1, fn [host, name] (mut vm libjs.VM) !libjs.Value {
				actual := host.node(mut vm)!
				if !actual.is_parent_node() {
					return vm.throw_error(.type_error, 'ParentNode method called on incompatible receiver')
				}
				key := vm.argument(0).to_primitive_string(mut vm)!.str()
				mut owner := unsafe { &Host(host) }
				if name == 'querySelector' {
					if actual.is_document_fragment() {
						css.install_document_selector_query_hook(actual.document())
						parent := unsafe { &dom.ParentNode(actual) }
						list := parent.query_selector_all(key) or { return owner.dom_error(mut vm, err) }
						return if found := list.item(0) { owner.wrap_node(found) } else { libjs.js_null() }
					}
					return if found := css.query_selector(actual, key) {
						owner.wrap_node(found.as_node())
					} else {
						libjs.js_null()
					}
				}

				mut parent := unsafe { &dom.ParentNode(actual) }
				collection := if name == 'getElementsByClassName' {
					owner.class_collection(actual, key)
				} else {
					parent.get_elements_by_tag_name(key)
				}
				return owner.wrap_collection(collection)
			})
		}
	}
	host.method(mut document, 'getElementById', 1, fn [host] (mut vm libjs.VM) !libjs.Value {
		actual := host.node(mut vm)!
		if !actual.is_document() {
			return vm.throw_error(.type_error, 'getElementById requires a document')
		}
		id := vm.argument(0).to_primitive_string(mut vm)!.str()
		mut owner := unsafe { &Host(host) }
		return if found := actual.document().get_element_by_id(id) {
			owner.wrap_node(found.as_node())
		} else {
			libjs.js_null()
		}
	})
	host.method(mut document, 'createDocumentFragment', 0, fn [host] (mut vm libjs.VM) !libjs.Value {
		actual := host.node(mut vm)!
		if !actual.is_document() { return vm.throw_error(.type_error, 'createDocumentFragment requires a document') }
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut owner := unsafe { &Host(host) }
		return owner.wrap_node(unsafe { &dom.Node(actual.document().create_document_fragment()) })
	})
	for name in ['body', 'head', 'currentScript', 'documentElement', 'URL', 'readyState'] {
		host.accessor(mut document, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			actual := host.node(mut vm)!
			if !actual.is_document() {
				return vm.throw_error(.type_error, 'Document property called on incompatible receiver')
			}
			mut owner := unsafe { &Host(host) }
			if name == 'URL' {
				return libjs.Value.from_string(vm.create_string_from_str(actual.document().url.serialize()))
			}
			if name == 'readyState' {
				return libjs.Value.from_string(vm.create_string_from_str(actual.document().ready_state().str()))
			}
			if name == 'body' {
				if body := actual.document().body() { return owner.wrap_node(body.as_node()) }
			} else if name == 'head' {
				if head := actual.document().head() { return owner.wrap_node(head.as_node()) }
			} else if name == 'currentScript' {
				if script := actual.document().current_script() { return owner.wrap_node(script.as_node()) }
			} else {
				if root := actual.document().document_element() {
					return owner.wrap_node(root.as_node())
				}
			}
			return libjs.js_null()
		}, unsafe { nil })
	}
	host.install_tree_mutations(mut node)
	host.install_events(mut node)!
	host.install_parent_node_mutations()
	host.install_element_factories()
}

pub fn (host &Host) href_resolution_cache_hits() u64 {
	return host.document.href_resolution_cache_hits()
}

// VOX_COLLECTION_CACHED_READS=0 reads HTMLCollection items and lengths
// through the persistent scope that rebuilding their element cache needs,
// even when the cache is current.
const collection_cached_reads = os.getenv('VOX_COLLECTION_CACHED_READS') != '0'

$if test {
	__global collection_cached_reads_disabled_for_test bool
}

@[inline]
fn uses_collection_cached_reads() bool {
	$if test { if collection_cached_reads_disabled_for_test { return false } }
	return collection_cached_reads
}

@[heap]
struct Collection {
	host       &Host
	collection NativeHTMLCollectionView
	object &libjs.Object
}

interface NativeHTMLCollectionView {
	length() int
	item(int) ?&dom.Element
	named_item(string) ?&dom.Element
	supported_property_names() []string
}

fn (collection &Collection) is_supported_property_index(index u32) bool {
	if collection.host.closed { return false }
	persistent := platform.enter_persistent(); defer { platform.leave_persistent(persistent) }
	return u64(index) < u64(collection.collection.length())
}

fn (collection &Collection) get_own_property(key libjs.PropertyName) ?libjs.PropertyDescriptor {
	// Only indices are native own properties; names such as `length` need
	// no persistent scope.
	if collection.host.closed || !key.is_number() { return none }
	persistent := platform.enter_persistent(); defer { platform.leave_persistent(persistent) }
	mut host := unsafe { &Host(collection.host) }
	if element := collection.collection.item(int(key.number)) {
		return libjs.PropertyDescriptor{ value: host.wrap_node(element.as_node()), writable: false, enumerable: true, configurable: false }
	}
	return none
}

fn (collection &Collection) indexed_property_value(index u32) ?libjs.Value {
	if collection.host.closed { return none }
	view := collection.collection
	if uses_collection_cached_reads() && view is &dom.HTMLCollection {
		// A current element cache answers without the persistent scope that
		// rebuilding it needs. A new wrapper enters that scope itself.
		answered, element := view.cached_item(int(index))
		if answered {
			if element == unsafe { nil } { return none }
			mut host := unsafe { &Host(collection.host) }
			return host.wrap_node(element.as_node())
		}
	}
	persistent := platform.enter_persistent(); defer { platform.leave_persistent(persistent) }
	element := collection.collection.item(int(index)) or { return none }
	mut host := unsafe { &Host(collection.host) }
	return host.wrap_node(element.as_node())
}

fn (collection &Collection) own_property_keys() []libjs.PropertyName {
	if collection.host.closed { return [] }
	persistent := platform.enter_persistent(); defer { platform.leave_persistent(persistent) }
	return []libjs.PropertyName{len: collection.collection.length(), init: libjs.PropertyName.from_number(u32(index))}
}

fn (mut host Host) wrap_collection(collection &dom.HTMLCollection) libjs.Value {
	return host.wrap_collection_with_prototype(collection, host.collection_prototype, 'HTMLCollection')
}

fn (mut host Host) wrap_collection_with_prototype(collection &dom.HTMLCollection, prototype &libjs.Object, class_name string) libjs.Value {
	return host.wrap_collection_view(voidptr(collection), NativeHTMLCollectionView(collection), prototype, class_name)
}

fn (mut host Host) wrap_collection_view(identity voidptr, collection NativeHTMLCollectionView, prototype &libjs.Object, class_name string) libjs.Value {
	if object := host.collection_wrappers[identity] { return libjs.Value.from_object(object) }
	persistent := platform.enter_persistent(); defer { platform.leave_persistent(persistent) }
	mut object := libjs.Object.create(host.realm, prototype)
	object.class_name = class_name
	provider := &Collection{host: host, collection: collection, object: object}
	object.mut_exotic_slots().host_properties = libjs.HostProperties(provider)
	object.mut_exotic_slots().legacy_platform_object = &libjs.LegacyPlatformObject{indexed_properties: libjs.LegacyIndexedProperties(provider), indexed_values: libjs.LegacyIndexedValues(provider), named_properties: libjs.LegacyNamedProperties(provider), legacy_unenumerable_named_properties: true}
	host.collection_wrappers[identity] = object
	return libjs.Value.from_object(object)
}

fn (host &Host) collection_receiver(mut vm libjs.VM) !NativeHTMLCollectionView {
	host.require_open(mut vm)!
	if vm.this_value().is_object() {
		if provider := vm.this_value().as_object().exotic_object_slots().host_properties {
			if provider is Collection {
				if voidptr(provider.host) == voidptr(host) { return provider.collection }
			}
		}
	}
	return vm.throw_error(.type_error, 'HTMLCollection method called on incompatible receiver')
}
