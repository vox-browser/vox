module layout

import css
import dom
import math
import painting

fn gradient_mask_test_mask(declaration string, rect painting.Rect) painting.SVGMaskVisualData {
	mut document := dom.Document.create(dom.URL{ value: 'https://mask.test/' })
	defer { document.finalize() }
	mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div') or { panic(err) }
	element.set_attribute_value('style', declaration)
	mut computer := css.StyleComputer.new(document)
	computed := computer.compute_style(dom.AbstractElement.new(element, none))
	_ = css.resolve_computed_values_for_document(computed, document)
	node := NodeWithStyle.new(document, element.as_node(), computed)
	return css_mask_image_for_box(element, computed, rect, unsafe { &Node(node) }) or {
		panic('missing generated mask')
	}
}

fn test_generated_mask_preserves_transparent_and_opaque_groups() {
	for alpha in ['transparent', 'white'] {
		mask := gradient_mask_test_mask('mask-image:linear-gradient(${alpha},${alpha})', painting.Rect{7, 9, 120, 60})
		assert mask.mask_type == .alpha
		assert mask.bounding_rect == painting.IntRect{7, 9, 120, 60}
		assert mask.operations.len == 1
		operation := mask.operations[0]
		assert operation.has_fill
		assert operation.path.segments.len == 5
		gradient := operation.fill_linear_gradient or { panic('missing linear mask') }
		assert gradient.gradient.color_stops.len == 2
		expected_alpha := if alpha == 'transparent' { u8(0) } else { u8(255) }
		assert gradient.gradient.color_stops.all(it.color.a == expected_alpha)
	}
}

fn test_linear_mask_resolves_current_color_geometry_and_color_space() {
	mask := gradient_mask_test_mask('color:rgba(10,20,30,.5);mask-image:linear-gradient(90deg in srgb-linear,currentColor,transparent)', painting.Rect{7, 9, 120, 60})
	gradient := mask.operations[0].fill_linear_gradient or { panic('missing linear mask') }
	assert math.abs(gradient.start_point.x - 7) < 1e-9
	assert math.abs(gradient.end_point.x - 127) < 1e-9
	assert math.abs(gradient.start_point.y - 39) < 1e-9
	assert math.abs(gradient.end_point.y - 39) < 1e-9
	assert gradient.gradient.color_space == .linear_srgb
	assert gradient.gradient.color_stops[0].color == painting.Color{10, 20, 30, 128}
}

fn test_radial_mask_keeps_elliptical_radii_and_off_center_origin() {
	mask := gradient_mask_test_mask('mask-image:radial-gradient(ellipse 30px 10px at 25% 75%,white,transparent)', painting.Rect{7, 9, 120, 60})
	gradient := mask.operations[0].fill_radial_gradient or { panic('missing radial mask') }
	transform := gradient.gradient.gradient_transform or { panic('missing ellipse transform') }
	assert transform == painting.Affine{ a: 30, d: 10, e: 37, f: 54 }
	assert gradient.start_center == painting.Point{}
	assert gradient.start_radius == 0
	assert gradient.end_center == painting.Point{}
	assert gradient.end_radius == 1
}

fn test_gradient_mask_cache_identity_tracks_alpha_geometry_and_stops() {
	rect := painting.Rect{7, 9, 120, 60}
	base := gradient_mask_test_mask('mask-image:radial-gradient(circle,white,transparent)', rect)
	repeated := gradient_mask_test_mask('mask-image:radial-gradient(circle,white,transparent)', rect)
	assert base.cache_key == repeated.cache_key
	for declaration in ['mask-image:radial-gradient(circle,white,white)',
		'mask-image:radial-gradient(circle at 25% 50%,white,transparent)',
		'mask-image:radial-gradient(circle,white 25%,transparent)'] {
		changed := gradient_mask_test_mask(declaration, rect)
		assert base.cache_key != changed.cache_key
	}
	translated := gradient_mask_test_mask('mask-image:radial-gradient(circle,white,transparent)', painting.Rect{8, 9, 120, 60})
	assert base.cache_key != translated.cache_key
}

fn test_color_only_image_preserves_transparent_mask_group() {
 assert css.parse_css_value_logic(.mask_image,'light-dark(none,image(white))') != none
 mask := gradient_mask_test_mask('color-scheme:light;mask-image:light-dark(none,image(white))',painting.Rect{7,9,120,60})
 assert mask.operations.len == 1
 gradient := mask.operations[0].fill_linear_gradient or { panic('color mask') }
 assert gradient.gradient.color_stops.all(it.color.a == 0)
}

fn gradient_mask_test_rim(rect painting.Rect, inset f64, radius CornerRadius, chromium bool, scale f64) painting.ClipPathVisualData {
	mut document := dom.Document.create(dom.URL{value: 'https://mask.test/'})
	defer { document.finalize() }
	if chromium {
		document.set_font_rendering_policy(.chromium)
		document.set_rendering_device_pixel_ratio(scale)
	}
	mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div') or { panic(err) }
	element.set_attribute_value('style', '-webkit-mask:-webkit-linear-gradient(white 0 0) content-box, -webkit-linear-gradient(white 0 0);mask-composite:exclude')
	mut computer := css.StyleComputer.new(document)
	computed := computer.compute_style(dom.AbstractElement.new(element, none))
	_ = css.resolve_computed_values_for_document(computed, document)
	node := NodeWithStyle.new(document, element.as_node(), computed)
	padding := css.CSSPixels.nearest_value_for(inset)
	used := &UsedValues{
		padding_left: padding
		padding_top: padding
		padding_right: padding
		padding_bottom: padding
	}
	mask := css_opaque_exclusion_mask(unsafe { &Node(node) }, computed, rect,
		BoxRadii{radius, radius, radius, radius}, used) or { panic('missing exclusion mask') }
	assert mask.operations.len == 1
	return mask.operations[0].path
}

fn test_opaque_exclusion_masks_preserve_the_fractional_rounded_rim() {
	path := gradient_mask_test_rim(painting.Rect{0, 0, 90, 40}, .5, CornerRadius{20, 20}, false, 1)
	assert path.fill_rule == .even_odd
	assert path.segments.len == 20
	assert path.segments[0].point == painting.Point{20, 0}
	assert path.segments[10].point == painting.Point{20, .5}
	assert path.segments[12].radii == painting.Size{19.5, 19.5}
}

fn test_chromium_exclusion_mask_snaps_the_content_and_border_boxes_independently() {
	path := gradient_mask_test_rim(painting.Rect{.25, .25, 90, 40}, .25, CornerRadius{}, true, 1)
	assert path.segments[0].point == painting.Point{0, 0}
	assert path.segments[6].point == painting.Point{1, 1}
	assert path.segments[8].point == painting.Point{90, 40}
}

fn test_chromium_exclusion_mask_snaps_the_rounded_content_clip_at_device_scale() {
	for scale in [1.0, 2.0] {
		pixel := 1.0 / scale
		path := gradient_mask_test_rim(painting.Rect{pixel / 4, pixel / 4, 90, 40}, 3 * pixel / 4,
			CornerRadius{20, 20}, true, scale)
		assert path.segments[10].point == painting.Point{20, pixel}
		assert path.segments[12].point == painting.Point{90 - pixel, 20}
		assert path.segments[15].point == painting.Point{20, 40 - pixel}
	}
}

fn test_chromium_exclusion_mask_intersects_rounded_clip_with_snapped_image_edges() {
	path := gradient_mask_test_rim(painting.Rect{0, 0, 90, 40}, .5, CornerRadius{20, 20}, true, 1)
	assert path.segments[10].point.y == 1
	assert math.abs(path.segments[10].point.x - (20 - math.sqrt(39))) < 1e-8
	assert path.segments[12].point == painting.Point{90, 20}
	assert path.segments[12].radii == painting.Size{20, 20}
}
