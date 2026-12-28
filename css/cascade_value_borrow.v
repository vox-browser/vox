@[has_globals]
module css

import dom
import os

const retain_cascade_value_copies = os.getenv('VOX_RETAIN_CASCADE_VALUE_COPIES') != ''
const cascade_value_borrow_diagnostics = os.getenv('VOX_CASCADE_VALUE_BORROW_DIAGNOSTICS') != ''

__global cascade_value_borrow_reported_document dom.UniqueNodeID

fn report_cascade_value_borrow(element dom.AbstractElement) {
	if !cascade_value_borrow_diagnostics { return }
	document := element.element().document()
	identity := document.as_node().unique_id()
	if cascade_value_borrow_reported_document != identity {
		cascade_value_borrow_reported_document = identity
		eprintln('Vox cascade value: read retained tag without copying wrapper; document=${document.url.serialize()}')
	}
}

__global direct_longhand_reported_document dom.UniqueNodeID

fn report_direct_longhand(element dom.AbstractElement) {
	document := element.element().document()
	identity := document.as_node().unique_id()
	if direct_longhand_reported_document != identity {
		direct_longhand_reported_document = identity
		eprintln('Vox cascade: direct longhand assignment eligible; document=${document.url.serialize()}')
	}
}

// A typed longhand can use its original wrapper unless substitution,
// invalidation or a cascade rollback needs the general path.
@[inline]
fn can_assign_typed_longhand(value &dom.StyleValue) bool {
	if retain_cascade_value_copies || value.css_value_handle == unsafe { nil } {
		return false
	}
	box := unsafe { &TypedStyleValueBox(value.css_value_handle) }
	if box.value is KeywordStyleValue {
		return box.value.keyword_ !in [.revert, .revert_layer]
	}
	return box.value !is PendingSubstitutionStyleValue && box.value !is UnresolvedStyleValue
		&& box.value !is GuaranteedInvalidStyleValue
}
