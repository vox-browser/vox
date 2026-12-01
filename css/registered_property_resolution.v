module css

import dom
import platform

struct RegisteredCustomPropertyInitialValue {
	syntax_source  string
	initial_source ?string
	base_url       string
	value          &dom.StyleValue
}

fn custom_property_computation_contexts(element dom.AbstractElement, properties &ComputedProperties) GuardedSubstitutionContexts {
	return GuardedSubstitutionContexts{
		computed_style_for_custom_property_resolution: properties
		computed_style_owner:                          element
	}
}

fn (contexts GuardedSubstitutionContexts) custom_property_computed_style(element dom.AbstractElement) ?&ComputedProperties {
	owner := contexts.computed_style_owner or { return none }
	if contexts.computed_style_for_custom_property_resolution == unsafe { nil }
		|| voidptr(owner.element()) != voidptr(element.element())
		|| owner.pseudo_element() != element.pseudo_element() {
		return none
	}
	return contexts.computed_style_for_custom_property_resolution
}

fn (computer &StyleComputer) fallback_custom_property_computation_context(element dom.AbstractElement) ComputationContext {
	if dom_properties := element.computed_properties() {
		if properties := computed_properties_from_dom(dom_properties) {
			return computer.make_computation_context_for_property(.color, properties, element)
		}
	}
	if parent := element.element_to_inherit_style_from() {
		if dom_properties := parent.computed_properties() {
			if properties := computed_properties_from_dom(dom_properties) {
				return computer.make_computation_context_for_property(.color, properties, element)
			}
		}
	}
	mut lengths := LengthResolutionContext.for_document(element.document())
	lengths.subject_element = element.element()
	lengths.subject_is_pseudo = element.pseudo_element() != none
	return ComputationContext{
		length_resolution_context: lengths
		abstract_element:          element
	}
}

fn inherited_computed_custom_property_value(element dom.AbstractElement, name string, mut contexts GuardedSubstitutionContexts) &dom.StyleValue {
	parent := element.element_to_inherit_style_from() or {
		return custom_property_initial_style_value(element.document(), name)
	}
	// A parent's published value has already used its own font and color.
	// Reusing it avoids resolving relative values against the child's style.
	if data := inheritable_custom_property_data(parent) {
		if property := data.get_property(name) {
			if property.value.guaranteed_invalid {
				return dom_style_value_from_value_logic(StyleValue(GuaranteedInvalidStyleValue.create()))
			}
			return dom_style_value_from_custom_property_bridge(property.value) or {
				parse_custom_property_value(property.value.css_text)
			}
		}
	}
	return compute_value_of_custom_property_with_guarded_contexts(parent, name, mut contexts)
}

fn compute_registered_custom_property_resolved_value(element dom.AbstractElement, name string, value &dom.StyleValue, mut contexts GuardedSubstitutionContexts) &dom.StyleValue {
	registration := element.document().get_registered_custom_property(name) or { return unsafe { value } }
	syntax := style_query_registration_syntax(registration) or { return unsafe { value } }
	if syntax.type() == .universal {
		return unsafe { value }
	}
	mut typed := typed_style_value_logic_from_dom(value) or { return unsafe { value } }
	attr_tainted := typed is UnresolvedStyleValue && typed.contains_attr_tainted_values()
	if typed is UnresolvedStyleValue {
		typed = parse_with_a_syntax(typed.tokenize(), syntax)
	}
	if typed is GuaranteedInvalidStyleValue {
		if registration.inherits {
			return inherited_computed_custom_property_value(element, name, mut contexts)
		}
		return custom_property_initial_style_value(element.document(), name)
	}
	base := value.base_url or { element.document().base_url().to_string() }
	if syntax.contains_value_type(.url) || syntax.contains_value_type(.image) {
		typed = resolve_registered_property_urls(typed, base)
	}
	computer := css_style_computer_for(element.document())
	mut computed := typed
	if properties := contexts.custom_property_computed_style(element) {
		context := computer.get_computation_context_for_property(.color, properties, element)
		colors := ColorResolutionContext.for_computed_properties(properties, element.document())
		computed = compute_registered_typed_value(typed, context, colors)
	} else if typed.is_computationally_independent() {
		// Before the new style exists, leave relative values for the consuming
		// property. A stale element/parent style must not freeze its metrics.
		context := computer.fallback_custom_property_computation_context(element)
		computed = typed.absolutized(context)
	}
	if attr_tainted {
		return dom_style_value_from_value_logic(StyleValue(UnresolvedStyleValue.create_with_presence(mark_as_attr_tainted(computed.tokenize()), SubstitutionFunctionsPresence{}, none)))
	}
	return dom_style_value_from_value_logic(computed)
}

fn (computer &StyleComputer) registered_custom_property_initial_value(name string, registration dom.CustomPropertyRegistration) &dom.StyleValue {
	document := computer.document_
	generation := document.custom_property_registration_generation()
	base := document.base_url().to_string()
	if computer.registered_custom_initial_generation_ == generation {
		if cached := computer.registered_custom_initial_values_[name] {
			if cached.syntax_source == registration.syntax
				&& option_string_equal(cached.initial_source, registration.initial_value)
				&& cached.base_url == base {
				return cached.value
			}
		}
	}
	// Initial values outlive substitution workspaces and animation samples.
	persistent := platform.enter_persistent_if(document.native_storage() == unsafe { nil }
		&& platform.transient_arena_entered())
	defer { platform.leave_persistent(persistent) }
	mut storage := document.enter_native_storage()
	defer { storage.finish() }
	mut retained := platform.enter_retained_allocations()
	defer { retained.finish() }
	mut mutable_computer := unsafe { &StyleComputer(computer) }
	if mutable_computer.registered_custom_initial_generation_ != generation {
		mutable_computer.registered_custom_initial_values_.clear()
		mutable_computer.registered_custom_initial_generation_ = generation
	}
	mut computed := StyleValue(GuaranteedInvalidStyleValue.create())
	if initial_source := registration.initial_value {
		if syntax := style_query_registration_syntax(registration) {
			mut parsed := ?StyleValue(none)
			if data := parsed_registration_data(registration) {
				parsed = data.initial_value
			}
			value := parsed or {
				parse_with_a_syntax(parse_component_values_for_value_logic(initial_source), syntax)
			}
			if syntax.type() == .universal {
				computed = value
			} else {
				context := ComputationContext{
					length_resolution_context: LengthResolutionContext.for_document(document)
				}
				computed = resolve_registered_property_urls(value, base).absolutized(context)
			}
		}
	}
	value := dom_style_value_from_value_logic(computed)
	mutable_computer.registered_custom_initial_values_[name] = RegisteredCustomPropertyInitialValue{
		syntax_source:  registration.syntax.clone()
		initial_source: if initial := registration.initial_value {
			?string(initial.clone())
		} else {
			none
		}
		base_url:       base.clone()
		value:          value
	}
	return value
}
