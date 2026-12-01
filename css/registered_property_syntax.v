module css

import dom

// The DOM bridge keeps the public descriptor strings while sharing the
// immutable parsed data owned by its CSS registration or @property rule.
struct ParsedCustomPropertyRegistration {
	syntax_source  string
	syntax         SyntaxNode
	initial_source ?string
	initial_value  ?StyleValue
}

fn parsed_custom_property_registration(syntax_source string, syntax SyntaxNode,
	initial_source ?string, initial_value ?StyleValue) &ParsedCustomPropertyRegistration {
	return &ParsedCustomPropertyRegistration{
		syntax_source:  syntax_source
		syntax:         syntax
		initial_source: initial_source
		initial_value:  initial_value
	}
}

fn parsed_registration_data(registration dom.CustomPropertyRegistration) ?&ParsedCustomPropertyRegistration {
	if registration.parsed_registration_data == unsafe { nil } {
		return none
	}
	data := unsafe { &ParsedCustomPropertyRegistration(registration.parsed_registration_data) }
	// Public native records can be edited directly. Never use cached syntax or
	// initial values after their source descriptors change.
	if data.syntax_source != registration.syntax
		|| !option_string_equal(data.initial_source, registration.initial_value) {
		return none
	}
	return data
}

fn (registration CustomPropertyRegistration) to_dom_registration() dom.CustomPropertyRegistration {
	return dom.CustomPropertyRegistration{
		initial_value:            registration.initial_value
		syntax:                   registration.syntax
		inherits:                 registration.inherit
		parsed_registration_data: if data := registration.parsed_data {
			voidptr(data)
		} else {
			unsafe { nil }
		}
	}
}

pub fn (node SyntaxNode) contains_value_type(value_type ValueType) bool {
	if node.type_ == .type_ {
		return if contained := node.value_type { contained == value_type } else { false }
	}
	for child in node.children {
		if child.contains_value_type(value_type) {
			return true
		}
	}
	return false
}

pub fn (node SyntaxNode) equals(other SyntaxNode) bool {
	if node.type_ != other.type_ {
		return false
	}
	match node.type_ {
		.universal { return true }
		.ident {
			return node.ident_ == other.ident_
				&& node.ident_case_sensitive == other.ident_case_sensitive
		}
		.type_ {
			return node.value_type == other.value_type
				&& (node.value_type != none || node.type_name_ == other.type_name_)
		}
		else {
			if node.children.len != other.children.len {
				return false
			}
			for index, child in node.children {
				if !child.equals(other.children[index]) {
					return false
				}
			}
			return true
		}
	}
}
