module html

import dom
import os

// :valid, :invalid, :user-valid and :user-invalid of form controls whose HTML
// model exists (https://html.spec.whatwg.org/multipage/semantics-other.html#selector-valid).
// The model's constraint flags answer the selectors; update_validity() of each
// model notes the answered state and invalidates the four pseudo-classes when
// it changes, including the first time (a style pass can precede the model).
// A form or fieldset matches from the model-backed controls it owns or
// contains; controls without a model match neither.
// VOX_RETAIN_UNMATCHED_VALIDITY_PSEUDO_CLASSES=1 matches none of them.
const retain_unmatched_validity_pseudo_classes = os.getenv('VOX_RETAIN_UNMATCHED_VALIDITY_PSEUDO_CLASSES') != ''

const validity_noted_flag = u8(1)
const validity_candidate_flag = u8(2)
const validity_satisfied_flag = u8(4)
const validity_user_flag = u8(8)

// SatisfiesItsConstraints() from the flags the last update_validity() left,
// without refreshing them: matching runs inside style passes.
fn (control &FormAssociatedElement) constraint_flags_satisfied() bool {
	return !(control.missing_ || control.type_mismatch_ || control.pattern_mismatch_ || control.too_long_
		|| control.too_short_ || control.underflow_ || control.overflow_ || control.step_mismatch_
		|| control.bad_input_ || control.suffering_from_a_custom_error())
}

fn validity_style_state(control &FormAssociatedElement, user_validity bool) u8 {
	mut state := validity_noted_flag
	if control.is_candidate_for_constraint_validation() {
		state |= validity_candidate_flag
		if control.constraint_flags_satisfied() { state |= validity_satisfied_flag }
	}
	if user_validity { state |= validity_user_flag }
	return state
}

fn validity_style_noted(control &FormAssociatedElement, user_validity bool, styled &u8) {
	if retain_unmatched_validity_pseudo_classes { return }
	state := validity_style_state(control, user_validity)
	if state == unsafe { *styled } { return }
	unsafe {
		*styled = state
	}
	properties := ['valid', 'invalid', 'user-valid', 'user-invalid'].map(dom.InvalidationProperty{
		type_: .pseudo_class
		pseudo_class_name: it
	})
	mut node := control.element.as_node()
	node.invalidate_style_with_properties(.style_change, properties, dom.StyleInvalidationOptions{})
	// The form owner and ancestor fieldsets match from their controls.
	owner := validity_form_owner(control)
	if owner != unsafe { nil } {
		mut form_node := unsafe { &dom.Element(owner) }.as_node()
		form_node.invalidate_style_with_properties(.style_change, properties, dom.StyleInvalidationOptions{})
	}
	mut ancestor := control.element.parent_element()
	for {
		element := ancestor or { break }
		if element.is_html_element() && element.local_name() == 'fieldset' {
			mut fieldset_node := element.as_node()
			fieldset_node.invalidate_style_with_properties(.style_change, properties, dom.StyleInvalidationOptions{})
		}
		ancestor = element.parent_element()
	}
}

// The model-backed control of a form-associated element, with its user
// validity, if the element has one.
fn form_control_with_model(element &dom.Element) ?(&FormAssociatedElement, bool) {
	if !element.is_html_element() { return none }
	match element.local_name() {
		'input' {
			input := unsafe { &dom.HTMLInputElement(element) }
			if input.input_element_model_ == unsafe { nil } { return none }
			model := unsafe { &HTMLInputElementModel(input.input_element_model_) }
			return model.control, model.user_validity_
		}
		'textarea' {
			textarea := unsafe { &dom.HTMLTextAreaElement(element) }
			if textarea.text_area_element_model_ == unsafe { nil } { return none }
			model := unsafe { &HTMLTextAreaElementModel(textarea.text_area_element_model_) }
			return model.control, model.user_validity
		}
		'select' {
			select_element := unsafe { &dom.HTMLSelectElement(element) }
			if select_element.select_element_model_ == unsafe { nil } { return none }
			model := unsafe { &HTMLSelectElementModel(select_element.select_element_model_) }
			return model.control, model.user_validity_
		}
		else {
			return none
		}
	}
}

// Whether any model-backed control under `node` (whose form owner is `form`,
// when given) is a candidate for constraint validation that does not
// satisfy its constraints.
fn subtree_has_invalid_control(node &dom.Node, form ?&dom.Element) bool {
	for child in node.children {
		if element := child.as_element() {
			if control, _ := form_control_with_model(element) {
				owned := if owner := form {
					voidptr(validity_form_owner(control)) == voidptr(owner)
				} else {
					true
				}
				if owned && control.is_candidate_for_constraint_validation()
					&& !control.constraint_flags_satisfied() {
					return true
				}
			}
		}
		if subtree_has_invalid_control(child, form) { return true }
	}
	return false
}

// The flags dom.Element's validity pseudo-class matching reads, or none
// when the element has no form control model.
fn form_control_validity_callback(element &dom.Element) ?u8 {
	if retain_unmatched_validity_pseudo_classes || !element.is_html_element() { return none }
	// A form matches :invalid while a control it owns is invalid, a fieldset
	// while a descendant control is, and :valid otherwise; neither has user
	// validity.
	match element.local_name() {
		'form' {
			root := element.as_node().root()
			invalid := subtree_has_invalid_control(root, ?&dom.Element(element))
			return validity_noted_flag | validity_candidate_flag | if invalid { u8(0) } else { validity_satisfied_flag }
		}
		'fieldset' {
			invalid := subtree_has_invalid_control(element.as_node(), none)
			return validity_noted_flag | validity_candidate_flag | if invalid { u8(0) } else { validity_satisfied_flag }
		}
		else {}
	}
	control, user_validity := form_control_with_model(element) or { return none }
	return validity_style_state(control, user_validity)
}

// Layout builds the boxes of textareas and selects without their HTML models,
// which their validity pseudo-classes answer from: create the model, whose
// validity update notes the state and invalidates those selectors. Neither
// model attaches a shadow tree. An input's model does, so inputs keep theirs
// lazy (script, focus and the compact bridge create them).
pub fn ensure_form_control_model(element &dom.Element) {
	if retain_unmatched_validity_pseudo_classes || !element.is_html_element() { return }
	match element.local_name() {
		'textarea' {
			textarea := unsafe { &dom.HTMLTextAreaElement(element) }
			if textarea.text_area_element_model_ == unsafe { nil } {
				_ = html_text_area_element_model_for_dom_element(textarea)
			}
		}
		'select' {
			select_element := unsafe { &dom.HTMLSelectElement(element) }
			if select_element.select_element_model_ == unsafe { nil } {
				mut model := HTMLSelectElementModel.create(select_element)
				install_form_control_selected_text_callback(element.document())
				model.update_validity()
			}
		}
		else {}
	}
}

// The control's form owner, or before it is resolved, the nearest ancestor
// form of a control without a form attribute.
fn validity_form_owner(control &FormAssociatedElement) voidptr {
	if form := control.form_ { return voidptr(form) }
	if control.element.has_attribute('form') { return unsafe { nil } }
	ancestor := form_element_nearest_ancestor(control.element, 'form') or { return unsafe { nil } }
	return voidptr(ancestor)
}
