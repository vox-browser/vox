module html

import dom
import os

// :valid, :invalid, :user-valid and :user-invalid of form controls whose HTML
// model exists (https://html.spec.whatwg.org/multipage/semantics-other.html#selector-valid).
// The model's constraint flags answer the selectors; update_validity() of each
// model notes the answered state and invalidates the four pseudo-classes when
// it changes, including the first time (a style pass can precede the model).
// Forms, fieldsets and controls without a model match neither, as before.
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
	mut node := control.element.as_node()
	node.invalidate_style_with_properties(.style_change, ['valid', 'invalid', 'user-valid', 'user-invalid'].map(dom.InvalidationProperty{
		type_: .pseudo_class
		pseudo_class_name: it
	}), dom.StyleInvalidationOptions{})
}

// The flags dom.Element's validity pseudo-class matching reads, or none
// when the element has no form control model.
fn form_control_validity_callback(element &dom.Element) ?u8 {
	if retain_unmatched_validity_pseudo_classes || !element.is_html_element() { return none }
	match element.local_name() {
		'input' {
			input := unsafe { &dom.HTMLInputElement(element) }
			if input.input_element_model_ == unsafe { nil } { return none }
			model := unsafe { &HTMLInputElementModel(input.input_element_model_) }
			return validity_style_state(model.control, model.user_validity_)
		}
		'textarea' {
			textarea := unsafe { &dom.HTMLTextAreaElement(element) }
			if textarea.text_area_element_model_ == unsafe { nil } { return none }
			model := unsafe { &HTMLTextAreaElementModel(textarea.text_area_element_model_) }
			return validity_style_state(model.control, model.user_validity)
		}
		'select' {
			select_element := unsafe { &dom.HTMLSelectElement(element) }
			if select_element.select_element_model_ == unsafe { nil } { return none }
			model := unsafe { &HTMLSelectElementModel(select_element.select_element_model_) }
			return validity_style_state(model.control, model.user_validity_)
		}
		else {
			return none
		}
	}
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
