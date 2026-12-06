module main

import dom
import html

// Observe only an existing native model. Reading an audit must not construct
// a control, initialize its shadow tree or synthesize script/input events.
struct CaptureAuditInput {
	value           string
	selection_start ?u32
	selection_end   ?u32
}

fn capture_audit_input(element &dom.Element, enabled bool) ?CaptureAuditInput {
	if !enabled || !element.is_html_element() { return none }
	match element.local_name() {
		'input' {
			input := unsafe { &dom.HTMLInputElement(element) }
			if input.input_element_model_ == unsafe { nil } { return none }
			model := unsafe { &html.HTMLInputElementModel(input.input_element_model_) }
			return capture_audit_text_control(model.value(), model.text_control)
		}
		'textarea' {
			textarea := unsafe { &dom.HTMLTextAreaElement(element) }
			if textarea.text_area_element_model_ == unsafe { nil } { return none }
			model := unsafe { &html.HTMLTextAreaElementModel(textarea.text_area_element_model_) }
			return capture_audit_text_control(model.value(), model.text)
		}
		else { return none }
	}
}

fn capture_audit_text_control(value string, control &html.FormAssociatedTextControlElement) CaptureAuditInput {
	return CaptureAuditInput{
		value:           value
		selection_start: control.selection_start_binding()
		selection_end:   control.selection_end_binding()
	}
}
