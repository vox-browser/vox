@[has_globals]
module html

import dom

__global custom_element_reported_exceptions = []string{}

fn custom_element_exception_reporter(message string) {
	custom_element_reported_exceptions << message
}

fn custom_registry_find(node &dom.Node, name string) ?&dom.Element {
	if element := node.as_element() {
		if element.local_name() == name {
			return element
		}
	}
	for child in node.children_as_vector() {
		if element := custom_registry_find(child, name) {
			return element
		}
	}
	return none
}

fn test_custom_element_registry_define_get_when_defined_and_upgrade() {
	mut document :=
		parse_document('<x-widget observed="yes"></x-widget><button is="x-button"></button>')
	mut registry := unsafe { &CustomElementRegistry(document.custom_element_registry()) }
	pending := registry.when_defined('x-widget')
	assert pending.state() == .pending
	registry.define('x-widget', CustomElementConstructor{
		id:                  42
		observed_attributes: ['observed']
		lifecycle_callbacks: ['connectedCallback', 'attributeChangedCallback']
		disabled_features:   ['shadow']
		form_associated:     true
		exception_reporter:  custom_element_exception_reporter
	}, ElementDefinitionOptions{})!
	assert registry.get('x-widget')? == 42
	assert registry.get_name(42)? == 'x-widget'
	assert registry.get_definition_from_new_target(42)?.name() == 'x-widget'
	assert registry.get_definition_from_new_target(999) == none
	assert pending.state() == .fulfilled
	definition := registry.get_definition_with_name_and_local_name('x-widget', 'x-widget')?
	assert definition.form_associated()
	assert definition.disable_shadow()
	assert definition.observed_attributes == ['observed']
	assert definition.constructor() == 42
	assert definition.lifecycle_callbacks() == ['connectedCallback', 'attributeChangedCallback']
	custom_element_reported_exceptions.clear()
	definition.report_constructor_exception('constructor failed')
	assert custom_element_reported_exceptions == ['constructor failed']
	widget := custom_registry_find(unsafe { &dom.Node(document) }, 'x-widget')?
	assert widget.ensure_custom_element_reaction_queue().len == 1

	registry.define('x-button', CustomElementConstructor{ id: 84 }, ElementDefinitionOptions{
		extends: 'button'
	})!
	button := custom_registry_find(unsafe { &dom.Node(document) }, 'button')?
	assert button.ensure_custom_element_reaction_queue().len == 1
	assert registry.definition_count() == 2
}

fn test_custom_element_registry_canonicalizes_lifecycle_callback_order() {
	mut document := dom.Document.create(dom.URL{ value: 'https://example.test/' })
	mut registry := CustomElementRegistry.create(document)
	registry.define('x-ordered', CustomElementConstructor{
		id: 91
		lifecycle_callbacks: ['adoptedCallback', 'attributeChangedCallback', 'connectedMoveCallback',
			'connectedCallback']
	}, ElementDefinitionOptions{})!
	definition := registry.get_definition_with_name_and_local_name('x-ordered', 'x-ordered')?
	assert definition.lifecycle_callbacks() == [
		'connectedCallback',
		'connectedMoveCallback',
		'adoptedCallback',
		'attributeChangedCallback',
	]
}

fn test_custom_element_registry_rejects_invalid_duplicates_and_unknown_extensions() {
	mut document := dom.Document.create(dom.URL{ value: 'https://example.test/' })
	mut registry := CustomElementRegistry.create(document)
	assert registry.when_defined('invalid').state() == .rejected
	if _ := registry.define('invalid', CustomElementConstructor{ id: 1 }, ElementDefinitionOptions{}) {
		assert false
	} else {
		assert err.msg().starts_with('SyntaxError:')
	}
	registry.define('x-one', CustomElementConstructor{ id: 1 }, ElementDefinitionOptions{})!
	if _ := registry.define('x-two', CustomElementConstructor{ id: 1 }, ElementDefinitionOptions{}) {
		assert false
	} else {
		assert err.msg().starts_with('NotSupportedError:')
	}
	if _ := registry.define('x-three', CustomElementConstructor{ id: 3 }, ElementDefinitionOptions{
		extends: 'not-a-real-tag'
	})
	{
		assert false
	} else {
		assert err.msg().starts_with('NotSupportedError:')
	}
}

fn test_custom_element_definition_lookup_uses_explicit_registry() {
	document := dom.Document.create(dom.URL{ value: 'https://example.test/' })
	mut first := CustomElementRegistry.create(document)
	second := CustomElementRegistry.create(document)
	first.define('x-widget', CustomElementConstructor{ id: 7 }, ElementDefinitionOptions{})!

	assert dom.look_up_custom_element_definition(voidptr(first), 'http://www.w3.org/1999/xhtml', 'x-widget', none)?.constructor() == 7
	assert dom.look_up_custom_element_definition(voidptr(second), 'http://www.w3.org/1999/xhtml', 'x-widget', none) == none
	assert dom.look_up_custom_element_definition(voidptr(first), 'http://www.w3.org/2000/svg', 'x-widget', none) == none
	assert dom.look_up_custom_element_definition(voidptr(0), 'http://www.w3.org/1999/xhtml', 'x-widget', none) == none
}

fn test_create_element_retains_and_uses_documents_registry() {
	document := dom.Document.create(dom.URL{ value: 'https://example.test/' })
	mut registry := CustomElementRegistry.create(document)
	mut mutable_document := unsafe { &dom.Document(document) }
	mutable_document.set_custom_element_registry(voidptr(registry))
	registry.define('x-widget', CustomElementConstructor{ id: 11 }, ElementDefinitionOptions{})!

	element := dom.create_element(document, 'x-widget', 'http://www.w3.org/1999/xhtml', none, none, false)!
	assert element.custom_element_registry() == voidptr(registry)
	assert !element.is_defined()
	assert element.ensure_custom_element_reaction_queue().len == 1

	svg_element := dom.create_element(document, 'circle', 'http://www.w3.org/2000/svg', none, none, false)!
	assert svg_element.custom_element_registry() == voidptr(registry)
}

fn test_custom_element_registry_metadata_runs_under_guard_and_recovers_after_throw() {
	mut document := parse_document('<!doctype html><x-outer></x-outer>')
	defer { document.finalize() }
	mut registry := CustomElementRegistry.create(document)
	mut observed := &CustomElementDefinitionGuardObservation{}
	registry.define_with_metadata('x-outer', CustomElementConstructor{ id: 700 }, ElementDefinitionOptions{}, fn [mut registry, mut observed] (_ CustomElementConstructor) !CustomElementConstructor {
		registry.define('x-inner', CustomElementConstructor{ id: 701 }, ElementDefinitionOptions{}) or {
			observed.rejected = err.msg().starts_with('NotSupportedError:')
		}
		return error('author getter exception')
	}) or { assert err.msg() == 'author getter exception' }
	assert observed.rejected
	assert registry.definition_count() == 0
	registry.define('x-inner', CustomElementConstructor{ id: 701 }, ElementDefinitionOptions{})!
	assert registry.get('x-inner')? == 701
	mut read := &CustomElementDefinitionGuardObservation{}
	registry.define_with_metadata('x-inner', CustomElementConstructor{ id: 702 }, ElementDefinitionOptions{}, fn [mut read] (_ CustomElementConstructor) !CustomElementConstructor {
		read.rejected = true
		return CustomElementConstructor{ id: 702 }
	}) or { assert err.msg().starts_with('NotSupportedError:') }
	assert !read.rejected
}

@[heap]
struct CustomElementDefinitionGuardObservation {
mut:
	rejected bool
}

// Lookups by name, constructor and local name go through the registry's
// indexes; they must agree with the definitions in order of definition.
fn test_custom_element_registry_indexes_many_definitions() {
	mut document := parse_document('<x-item-7></x-item-7><p is="x-para"></p>')
	mut registry := unsafe { &CustomElementRegistry(document.custom_element_registry()) }
	for index in 0 .. 300 {
		registry.define('x-item-${index}', CustomElementConstructor{ id: u64(1000 + index) },
			ElementDefinitionOptions{})!
	}
	registry.define('x-para', CustomElementConstructor{ id: 7 }, ElementDefinitionOptions{
		extends: 'p'
	})!
	assert registry.definition_count() == 301
	for index in [0, 1, 150, 299] {
		name := 'x-item-${index}'
		assert registry.get(name)? == u64(1000 + index)
		assert registry.get_name(u64(1000 + index))? == name
		assert registry.get_definition_from_new_target(u64(1000 + index))?.name() == name
		assert registry.get_definition_with_name_and_local_name(name, name)?.local_name() == name
		assert registry.get_definition_with_name_and_local_name(name, 'p') == none
	}
	assert registry.get('x-item-300') == none
	assert registry.get_name(999) == none
	assert registry.get_definition_with_name_and_local_name('x-para', 'p')?.constructor() == 7
	assert registry.get_definition_with_name_and_local_name('x-para', 'x-para') == none
	if _ := registry.define('x-item-5', CustomElementConstructor{ id: 5000 }, ElementDefinitionOptions{}) {
		assert false, 'a name is defined once'
	}
	if _ := registry.define('x-other', CustomElementConstructor{ id: 1003 }, ElementDefinitionOptions{}) {
		assert false, 'a constructor is defined once'
	}
	assert registry.definition_count() == 301
	item := custom_registry_find(unsafe { &dom.Node(document) }, 'x-item-7')?
	assert item.ensure_custom_element_reaction_queue().len == 1
	para := custom_registry_find(unsafe { &dom.Node(document) }, 'p')?
	assert para.ensure_custom_element_reaction_queue().len == 1
}

fn test_upgrade_finds_only_matching_definitions_in_detached_shadow_and_light_trees() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	mut registry := CustomElementRegistry.create(document)
	scoped := CustomElementRegistry.construct(document)
	mut host := document.create_element('div')!
	shadow := host.attach_shadow(dom.ShadowRootInit{ mode: .open })!
	mut shadow_node := dom.shadow_root_as_node(shadow)
	widget := document.create_element('x-widget')!
	shadow_node.append_child(widget.as_node())!
	mut button := document.create_element('button')!
	mut other := document.create_element('p')!
	other.set_attribute_value('is', 'x-second')
	foreign := document.create_element_ns('http://www.w3.org/2000/svg', 'x-widget')!
	scoped_widget := document.create_element_with_options('x-widget', dom.ElementCreationOptions{
		custom_element_registry: voidptr(scoped)
	})!
	mut root := host.as_node()
	for child in [button, other, foreign, scoped_widget] {
		root.append_child(child.as_node())!
	}
	registry.define('x-widget', CustomElementConstructor{ id: 1 }, ElementDefinitionOptions{})!
	for i, name in ['x-first', 'x-second'] {
		registry.define(name, CustomElementConstructor{ id: u64(i + 2) }, ElementDefinitionOptions{
			extends: 'button'
		})!
	}
	button.set_attribute_value('is', 'x-second')
	registry.upgrade(root)
	assert widget.ensure_custom_element_reaction_queue().len == 1
	queue := button.ensure_custom_element_reaction_queue()
	assert queue.len == 1
	reaction := queue[0]
	if reaction is dom.CustomElementUpgradeReaction {
		assert reaction.custom_element_definition.constructor() == 3
	} else {
		assert false
	}
	for skipped in [other, foreign, scoped_widget] {
		assert skipped.ensure_custom_element_reaction_queue().len == 0
	}
	button.remove_attribute('is')
	registry.upgrade(button.as_node())
	assert button.ensure_custom_element_reaction_queue().len == 1
}
