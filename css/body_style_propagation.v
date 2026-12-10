module css

// https://drafts.csswg.org/css-contain-2/#contain-property
// Active containment on html or body prevents the body's properties from
// propagating to the viewport or canvas. Container queries imply containment
// too; size/layout/paint containment has no effect on a non-atomic inline box.
pub fn (style &ComputedProperties) prevents_body_style_propagation() bool {
	containment := style.contain()
	container_type := style.container_type()
	has_style_containment := containment.style_containment || container_type.is_size_container
		|| container_type.is_inline_size_container
	display := style.display()
	if display.is_inline_outside() && display.is_flow_inside() {
		return has_style_containment
	}
	return has_style_containment || containment.size_containment
		|| containment.inline_size_containment || containment.layout_containment
		|| containment.paint_containment
}
