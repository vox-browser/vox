module layout

import css
import html
import os

// Layout creates the models of the textareas and selects it lays out, so their
// :valid and :invalid rules apply after the first layout without script.
// Inputs keep lazy models (theirs attach a shadow tree) and match once one
// exists.
fn test_laid_out_form_controls_match_validity_pseudo_classes() {
	if os.getenv('VOX_RETAIN_UNMATCHED_VALIDITY_PSEUDO_CLASSES') != '' { return }
	mut document := html.parse_document('<!doctype html><style>:valid{background:rgb(0,160,0)} :invalid{background:rgb(200,0,0)}</style><textarea required></textarea><textarea required>text</textarea><select required><option value="">pick</option></select><select><option>a</option></select>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 400)
	_ = layout_document_typed_in_viewport(document, 400, 400)
	expected := {
		'textarea':              'rgb(200, 0, 0)'
		'textarea:last-of-type': 'rgb(0, 160, 0)'
		'select':                'rgb(200, 0, 0)'
		'select:last-of-type':   'rgb(0, 160, 0)'
	}
	for selector, color in expected {
		element := document.query_selector(selector) or { panic(selector) }
		assert css.computed_value_for(element, .background_color) or { '' } == color, selector
	}
}
