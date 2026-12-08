// Copyright (c) 2026-present, the Ladybird developers.
// SPDX-License-Identifier: BSD-2-Clause

module painting

import math

pub enum BlendMode {
	normal
	multiply
	screen
	overlay
	darken
	lighten
	color_dodge
	color_burn
	hard_light
	soft_light
	difference
	exclusion
	hue
	saturation
	color
	luminosity
	plus_darker
	plus_lighter
}

pub enum CompositingAndBlendingOperator {
	normal
	destination_in
	multiply
	screen
	overlay
	darken
	lighten
	color_dodge
	color_burn
	hard_light
	soft_light
	difference
	exclusion
	hue
	saturation
	color
	luminosity
	plus_darker
	plus_lighter
}

pub fn mix_blend_mode_to_compositing_and_blending_operator(mode BlendMode) CompositingAndBlendingOperator {
	return match mode {
		.normal { .normal }
		.multiply { .multiply }
		.screen { .screen }
		.overlay { .overlay }
		.darken { .darken }
		.lighten { .lighten }
		.color_dodge { .color_dodge }
		.color_burn { .color_burn }
		.hard_light { .hard_light }
		.soft_light { .soft_light }
		.difference { .difference }
		.exclusion { .exclusion }
		.hue { .hue }
		.saturation { .saturation }
		.color { .color }
		.luminosity { .luminosity }
		.plus_darker { .plus_darker }
		.plus_lighter { .plus_lighter }
	}
}

pub enum ColorFilterType {
	brightness
	contrast
	grayscale
	invert
	opacity
	saturate
	sepia
}

pub struct BlurFilter {
pub:
	radius f64
}

pub struct DropShadowFilter {
pub:
	offset_x f64
	offset_y f64
	radius   f64
	color    Color
}

pub struct ColorFilter {
pub:
	operation ColorFilterType
	amount    f64
}

pub struct HueRotateFilter {
pub:
	angle_degrees f64
}

pub type ResolvedFilterOperation = BlurFilter | ColorFilter | DropShadowFilter | HueRotateFilter

pub struct GfxFilterOperation {
pub:
	kind            string
	first           f64
	second          f64
	third           f64
	color           Color
	color_operation ColorFilterType
}

// Gfx::Filter is a tree, not a flat list. CSS filter functions happen to form
// a chain, while SVG filters can name earlier results and combine any number of
// inputs. Keep that graph intact across the layout/painting boundary.
pub struct GfxFilterColorTable {
pub:
	channel string
	values  []u8
}

pub struct GfxFilterNode {
pub:
	id                int
	kind              string
	input_ids         []int
	parameters        map[string]f64
	string_parameters map[string]string
	image_url         string
	color             Color
	matrix            []f64
	color_tables      []GfxFilterColorTable
}

pub struct GfxFilter {
pub:
	// Operations are in composition order; later CSS operations wrap earlier ones.
	operations []GfxFilterOperation
	// SVG graph nodes are in construction order. Input -1 is SourceGraphic,
	// which is the result of the CSS operation chain when both are present.
	nodes   []GfxFilterNode
	root_id ?int
	// SVG content-generating primitives are evaluated over this target region.
	// The transparent display-list trigger carries the same rectangle, matching
	// StackingContext::paint() and SVGSVGPaintable::paint_svg_box().
	bounds ?Rect
	pattern_offset ?&SVGPatternOffset
}

pub struct SVGPatternOffset {
pub:
	delta        Point
	region       Rect
	source_alpha bool
}

pub fn (offset SVGPatternOffset) transformed(transform Affine) ?SVGPatternOffset {
	if offset.region.is_empty() { return SVGPatternOffset{} }
	if !((transform.b == 0 && transform.c == 0) || (transform.a == 0 && transform.d == 0)) {
		return none
	}
	region := transform.map_rect(offset.region)
	delta := Point{
		x: transform.a * offset.delta.x + transform.c * offset.delta.y
		y: transform.b * offset.delta.x + transform.d * offset.delta.y
	}
	if region.is_empty() || ![region.x, region.y, region.right(), region.bottom(), delta.x, delta.y]!.all(math.is_finite(it)) {
		return none
	}
	return SVGPatternOffset{delta, region, offset.source_alpha}
}

pub fn (offset SVGPatternOffset) mix_cache_key(seed u64) u64 {
	mut hash := seed
	for value in [offset.delta.x, offset.delta.y, offset.region.x, offset.region.y,
		offset.region.width, offset.region.height] {
		mut bits := math.f64_bits(value)
		// Hash each byte so the sign can affect lower bits. The retained SVG
		// graph also hashes its unprojected offset.
		for _ in 0 .. 8 {
			hash = (hash ^ (bits & 0xff)) * u64(1099511628211)
			bits >>= 8
		}
	}
	return if offset.source_alpha { (hash ^ u64(1)) * u64(1099511628211) } else { hash }
}

pub fn (filter GfxFilter) source_pattern_offset() ?&SVGPatternOffset {
	if filter.operations.len != 0 { return none }
	return filter.pattern_offset
}

// An opacity-only CSS filter can restore its isolated source as an opacity
// layer. SVG graphs can change coverage even when they contain opacity nodes.
pub fn (filter GfxFilter) opacity_filter_amount() ?f64 {
	if filter.operations.len == 0 || filter.nodes.len != 0
		|| filter.root_id != none || filter.bounds != none {
		return none
	}
	mut opacity := 1.0
	for operation in filter.operations {
		if operation.kind != 'color' || operation.color_operation != .opacity
			|| !(operation.first >= 0 && operation.first <= 1) {
			return none
		}
		opacity *= operation.first
	}
	return opacity
}

pub struct SVGSourceColorMatrix {
pub:
	stages          [][20]f32
	linear_rgb      bool
	preserves_alpha bool
}

pub struct SVGSourceColorTable {
pub:
	stages     [][4][]u8
	linear_rgb bool
}

pub struct SVGSourceColorStage {
pub:
	matrix     [20]f32
	channels   [4][]u8
	is_table   bool
	linear_rgb bool
}

pub struct SVGSourceColorChain {
pub:
	stages          []SVGSourceColorStage
	preserves_alpha bool
	fills_clear     bool
}

pub type SVGSourceColorFilter = SVGSourceColorMatrix | SVGSourceColorTable | SVGSourceColorChain

pub fn (filter SVGSourceColorFilter) fills_clear_pixels() bool {
	return match filter {
		// A positive bias can introduce coverage that a later stage reads.
		// Reserve the crop rows whenever any stage can start that chain.
		SVGSourceColorMatrix { filter.stages.any(it[19] > 0) }
		SVGSourceColorTable { filter.map_alpha(0) > 0 }
		SVGSourceColorChain { filter.fills_clear }
	}
}

pub fn (filter SVGSourceColorFilter) preserves_alpha() bool {
	return match filter {
		SVGSourceColorMatrix { filter.preserves_alpha }
		SVGSourceColorChain { filter.preserves_alpha }
		SVGSourceColorTable {
			if filter.stages.len == 1 {
				return source_color_channel_is_identity(filter.stages[0][3])
			}
			for index in 0 .. 256 {
				if filter.map_alpha(u8(index)) != u8(index) { return false }
			}
			true
		}
	}
}

fn source_color_channel_is_identity(values []u8) bool {
	for index, value in values {
		if index != int(value) { return false }
	}
	return true
}

fn (table &SVGSourceColorTable) map_alpha(input u8) u8 {
	mut value := input
	for channels in table.stages {
		if channels[3].len > 0 {
			value = channels[3][value]
		}
	}
	return value
}

const svg_source_color_max_stages = 4

struct SVGSourceColorSpan {
mut:
	indices    [svg_source_color_max_stages]int
	linear_rgb [svg_source_color_max_stages]bool
	count      int
	mixed      bool
}

// The hot path only walks the descriptors of a short, unbranched chain.
pub fn (filter GfxFilter) supports_source_color_filter() bool {
	return filter.source_color_span() != none
}

fn (filter GfxFilter) source_color_span() ?SVGSourceColorSpan {
	if filter.operations.len != 0 || filter.nodes.len == 0
		|| filter.nodes.len > svg_source_color_max_stages * 2 { return none }
	root := filter.root_id?
	if root != filter.nodes[filter.nodes.len - 1].id { return none }
	mut span := SVGSourceColorSpan{}
	mut expected_input := -1
	mut linear_rgb := false
	mut previous_conversion := false
	for index in 0 .. filter.nodes.len {
		node := &filter.nodes[index]
		if node.input_ids.len != 1 || node.input_ids[0] != expected_input
			|| (filter.nodes.len > 1 && node.id != index) {
			return none
		}
		expected_input = node.id
		if node.kind == 'color-space-conversion' {
			source := if linear_rgb { 'linear-rgb' } else { 'srgb' }
			destination := if linear_rgb { 'srgb' } else { 'linear-rgb' }
			if previous_conversion || node.string_parameters['source'] != source
				|| node.string_parameters['destination'] != destination { return none }
			linear_rgb = !linear_rgb
			previous_conversion = true
			continue
		}
		if span.count == svg_source_color_max_stages { return none }
		match node.kind {
			'color-matrix' {
				if node.matrix.len != 20
					|| !node.matrix.all(math.is_finite(f64(f32(it)))) { return none }
			}
			'saturate', 'hue-rotate' {
				if !math.is_finite(f64(node.source_color_adjustment())) { return none }
			}
			'color-table' {
				if node.color_tables.len > 4
					|| !node.color_tables.all(it.values.len == 256 && it.channel in ['red', 'green', 'blue', 'alpha']) {
					return none
				}
			}
			else { return none }
		}
		if span.count > 0 {
			first := &filter.nodes[span.indices[0]]
			span.mixed = span.mixed || linear_rgb != span.linear_rgb[0]
				|| ((node.kind == 'color-table') != (first.kind == 'color-table'))
		}
		span.indices[span.count] = index
		span.linear_rgb[span.count] = linear_rgb
		span.count++
		previous_conversion = false
	}
	// The graph builder seals the output in the canvas color space.
	if span.count == 0 || linear_rgb { return none }
	return span
}

pub fn (filter GfxFilter) source_color_filter() ?SVGSourceColorFilter {
	span := filter.source_color_span()?
	if span.mixed {
		return filter.mixed_source_color_filter(span)
	}
	if filter.nodes[span.indices[0]].kind == 'color-table' {
		mut stages := [][4][]u8{cap: span.count}
		for stage in 0 .. span.count {
			stages << filter.nodes[span.indices[stage]].source_color_channels()
		}
		return SVGSourceColorTable{stages, span.linear_rgb[0]}
	}
	mut stages := [][20]f32{cap: span.count}
	mut preserves_alpha := true
	for stage in 0 .. span.count {
		node := &filter.nodes[span.indices[stage]]
		stages << node.source_color_matrix_values()
		preserves_alpha = preserves_alpha && node.source_color_matrix_preserves_alpha()
	}
	return SVGSourceColorMatrix{
		stages: stages
		linear_rgb: span.linear_rgb[0]
		preserves_alpha: preserves_alpha
	}
}

fn (node &GfxFilterNode) source_color_channels() [4][]u8 {
	mut channels := [4][]u8{}
	for table in node.color_tables {
		channel := match table.channel {
			'red' { 0 }
			'green' { 1 }
			'blue' { 2 }
			else { 3 }
		}
		channels[channel] = table.values
	}
	return channels
}

fn (node &GfxFilterNode) source_color_matrix_values() [20]f32 {
	if node.kind == 'saturate' {
		return svg_source_adjustment_matrix(f64(node.source_color_adjustment()), 0)
	}
	if node.kind == 'hue-rotate' {
		radians := math.fmod(f64(node.source_color_adjustment()), 360) * (math.pi / 180)
		return svg_source_adjustment_matrix(math.cos(radians), math.sin(radians))
	}
	mut matrix := [20]f32{}
	for i, value in node.matrix {
		matrix[i] = f32(value)
	}
	return matrix
}

fn (node &GfxFilterNode) source_color_adjustment() f32 {
	return if node.kind == 'saturate' {
		f32(node.parameters['amount'] or { 1.0 })
	} else {
		f32(node.parameters['angle_degrees'] or { 0.0 })
	}
}

// Saturation and hue rotation share the cosine term of the SVG color matrix.
fn svg_source_adjustment_matrix(c f64, s f64) [20]f32 {
	return [
		f32(0.213 + 0.787 * c - 0.213 * s), f32(0.715 - 0.715 * c - 0.715 * s),
		f32(0.072 - 0.072 * c + 0.928 * s), 0, 0,
		f32(0.213 - 0.213 * c + 0.143 * s), f32(0.715 + 0.285 * c + 0.140 * s),
		f32(0.072 - 0.072 * c - 0.283 * s), 0, 0,
		f32(0.213 - 0.213 * c - 0.787 * s), f32(0.715 - 0.715 * c + 0.715 * s),
		f32(0.072 + 0.928 * c + 0.072 * s), 0, 0, 0, 0, 0, 1, 0,
	]!
}

fn (node &GfxFilterNode) source_color_matrix_preserves_alpha() bool {
	if node.kind != 'color-matrix' { return true }
	values := node.matrix
	return values[15] == 0 && values[16] == 0 && values[17] == 0 && values[18] == 1
		&& values[19] == 0
}

fn (filter GfxFilter) mixed_source_color_filter(span SVGSourceColorSpan) SVGSourceColorChain {
	mut stages := []SVGSourceColorStage{cap: span.count}
	mut preserves_alpha := true
	mut fills_clear := false
	for stage in 0 .. span.count {
		node := &filter.nodes[span.indices[stage]]
		linear_rgb := span.linear_rgb[stage]
		if node.kind == 'color-table' {
			mut channels := node.source_color_channels()
			// An identity transfer leaves the preceding matrix's precision intact.
			for k, values in channels {
				if source_color_channel_is_identity(values) {
					channels[k] = []u8{}
				}
			}
			if channels[3].len != 0 {
				fills_clear = fills_clear || channels[3][0] != 0
				preserves_alpha = false
			}
			stages << SVGSourceColorStage{channels: channels, is_table: true, linear_rgb: linear_rgb}
		} else {
			matrix := node.source_color_matrix_values()
			fills_clear = fills_clear || matrix[19] > 0
			preserves_alpha = preserves_alpha && node.source_color_matrix_preserves_alpha()
			stages << SVGSourceColorStage{matrix: matrix, linear_rgb: linear_rgb}
		}
	}
	return SVGSourceColorChain{stages, preserves_alpha, fills_clear}
}

// A same-document SVG graph and its target bounds have one retained lifetime.
// Ordinary and CSS-function-only filters carry no graph payload.
struct ResolvedSVGFilterSnapshot {
	filter ?GfxFilter
	bounds ?Rect
}

pub struct ResolvedCSSFilter {
	svg_filter_data &ResolvedSVGFilterSnapshot = unsafe { nil }
pub:
	operations []ResolvedFilterOperation
}

pub fn ResolvedCSSFilter.with_svg_filter(operations []ResolvedFilterOperation, svg_filter ?GfxFilter, bounds ?Rect) ResolvedCSSFilter {
	if svg_filter == none && bounds == none {
		return ResolvedCSSFilter{
			operations: operations
		}
	}
	return ResolvedCSSFilter{
		operations:      operations
		svg_filter_data: &ResolvedSVGFilterSnapshot{
			filter: svg_filter
			bounds: bounds
		}
	}
}

pub fn (filter ResolvedCSSFilter) svg_filter_bounds() ?Rect {
	if isnil(filter.svg_filter_data) { return none }
	return filter.svg_filter_data.bounds
}

// SVG graphics paint their user space already mapped to the page, while their
// filter region and primitive lengths stay in that user space. Map both so a
// stdDeviation of 16 inside scale(.1) blurs by 1.6px over the scaled region.
pub fn (filter ResolvedCSSFilter) mapped_from_user_space(transform Affine) ResolvedCSSFilter {
	if isnil(filter.svg_filter_data) || transform == Affine{} {
		return filter
	}
	snapshot := filter.svg_filter_data
	mapped_bounds := if bounds := snapshot.bounds {
		?Rect(affine_mapped_bounds(transform, bounds))
	} else {
		?Rect(none)
	}
	mut mapped_filter := ?GfxFilter(none)
	if svg := snapshot.filter {
		mapped_filter = GfxFilter{
			...svg
			nodes: svg.nodes.map(svg_filter_node_from_user_space(it, transform))
			bounds: if bounds := svg.bounds { ?Rect(affine_mapped_bounds(transform, bounds)) } else { ?Rect(none) }
		}
	}
	return ResolvedCSSFilter{
		operations: filter.operations
		svg_filter_data: &ResolvedSVGFilterSnapshot{
			filter: mapped_filter
			bounds: mapped_bounds
		}
	}
}

fn affine_mapped_bounds(transform Affine, rect Rect) Rect {
	xs := [rect.x, rect.x + rect.width]
	ys := [rect.y, rect.y + rect.height]
	mut left := math.inf(1)
	mut top := math.inf(1)
	mut right := math.inf(-1)
	mut bottom := math.inf(-1)
	for x in xs {
		for y in ys {
			mapped_x := transform.a * x + transform.c * y + transform.e
			mapped_y := transform.b * x + transform.d * y + transform.f
			left = math.min(left, mapped_x)
			top = math.min(top, mapped_y)
			right = math.max(right, mapped_x)
			bottom = math.max(bottom, mapped_y)
		}
	}
	return Rect{left, top, right - left, bottom - top}
}

fn svg_filter_node_from_user_space(node GfxFilterNode, transform Affine) GfxFilterNode {
	mut parameters := node.parameters.clone()
	scale_x := math.hypot(transform.a, transform.b)
	scale_y := math.hypot(transform.c, transform.d)
	match node.kind {
		'blur', 'erode', 'dilate' {
			parameters['radius_x'] = (node.parameters['radius_x'] or { 0.0 }) * scale_x
			parameters['radius_y'] = (node.parameters['radius_y'] or { 0.0 }) * scale_y
		}
		'offset' {
			dx := node.parameters['dx'] or { 0.0 }
			dy := node.parameters['dy'] or { 0.0 }
			parameters['dx'] = transform.a * dx + transform.c * dy
			parameters['dy'] = transform.b * dx + transform.d * dy
		}
		'turbulence' {
			// Frequencies are inverse lengths. Keep collapsed axes finite.
			parameters['base_frequency_x'] = if scale_x > 0 {
				(node.parameters['base_frequency_x'] or { 0.0 }) / scale_x
			} else {
				0.0
			}
			parameters['base_frequency_y'] = if scale_y > 0 {
				(node.parameters['base_frequency_y'] or { 0.0 }) / scale_y
			} else {
				0.0
			}
			parameters['tile_width'] = math.round((node.parameters['tile_width'] or { 0.0 }) * scale_x)
			parameters['tile_height'] = math.round((node.parameters['tile_height'] or { 0.0 }) * scale_y)
		}
		'displacement-map' {
			// The renderer accepts one scale; match upstream's horizontal scale.
			parameters['scale'] = (node.parameters['scale'] or { 0.0 }) * scale_x
		}
		else {
			return node
		}
	}
	return GfxFilterNode{
		...node
		parameters: parameters
	}
}

pub fn (filter ResolvedCSSFilter) has_filters() bool {
	return filter.operations.len > 0 || filter.has_svg_filters()
}

pub fn (filter ResolvedCSSFilter) has_svg_filters() bool {
	return !isnil(filter.svg_filter_data) && filter.svg_filter_data.filter != none
}

pub fn (filter ResolvedCSSFilter) to_gfx_filter(device_scale f64) ?GfxFilter {
	mut operations := []GfxFilterOperation{}
	mut nodes := []GfxFilterNode{}
	mut root_id := ?int(none)
	mut bounds := ?Rect(none)
	mut pattern_offset := ?&SVGPatternOffset(none)
	for operation in filter.operations {
		match operation {
			BlurFilter {
				operations.prepend(GfxFilterOperation{
					kind: 'blur'
					first: operation.radius * device_scale
					second: operation.radius * device_scale
				})
			}
			DropShadowFilter {
				operations.prepend(GfxFilterOperation{
					kind: 'drop-shadow'
					first: operation.offset_x * device_scale
					second: operation.offset_y * device_scale
					third: operation.radius * device_scale
					color: operation.color
				})
			}
			ColorFilter {
				operations.prepend(GfxFilterOperation{
					kind: 'color'
					first: operation.amount
					color_operation: operation.operation
				})
			}
			HueRotateFilter {
				operations.prepend(GfxFilterOperation{
					kind: 'hue-rotate'
					first: operation.angle_degrees
				})
			}
		}
	}
	snapshot := filter.svg_filter_data
	if !isnil(snapshot) {
		if svg := snapshot.filter {
			for operation in svg.operations.reverse() {
				operations.prepend(operation)
			}
			nodes = svg.nodes.clone()
			root_id = svg.root_id
			bounds = snapshot.bounds
			pattern_offset = svg.pattern_offset
		}
	}
	if operations.len == 0 && root_id == none {
		return none
	}
	return GfxFilter{
		operations: operations
		nodes: nodes
		root_id: root_id
		bounds: bounds
		pattern_offset: pattern_offset
	}
}

pub fn (filter ResolvedCSSFilter) dump() string {
	mut descriptions := []string{}
	for operation in filter.operations {
		descriptions << match operation {
			BlurFilter { 'blur(${operation.radius})' }
			DropShadowFilter {
				'drop-shadow(${operation.offset_x} ${operation.offset_y} ${operation.radius})'
			}
			ColorFilter { '${operation.operation}(${operation.amount})' }
			HueRotateFilter { 'hue-rotate(${operation.angle_degrees}deg)' }
		}
	}
	mut result := if descriptions.len > 0 { 'filters=(${descriptions.join(', ')})' } else { '' }
	if filter.has_svg_filters() {
		result += ' svg_filter'
	}
	return result.trim_space()
}

pub struct ColorStop {
pub mut:
	color           Color
	position        f64
	transition_hint ?f64
}

pub struct ColorStopData {
pub:
	list          []ColorStop
	repeat_length ?f64
	repeating     bool
}

pub enum ColorInterpolationMethod {
	srgb
	linear_srgb
	oklab
	oklch
}

pub struct LinearGradientData {
pub:
	gradient_angle       f64
	color_stops          ColorStopData
	interpolation_method ColorInterpolationMethod
}

pub struct ConicGradientData {
pub:
	start_angle          f64
	color_stops          ColorStopData
	interpolation_method ColorInterpolationMethod
}

pub struct RadialGradientData {
pub:
	color_stops          ColorStopData
	interpolation_method ColorInterpolationMethod
}

fn interpolate_channel(first u8, second u8, amount f64) u8 {
	value := f64(first) + (f64(second) - f64(first)) * amount
	return u8(math.round(math.max(0.0, math.min(255.0, value))))
}

pub fn interpolate_color(first Color, second Color, amount f64) Color {
	return Color{
		r: interpolate_channel(first.r, second.r, amount)
		g: interpolate_channel(first.g, second.g, amount)
		b: interpolate_channel(first.b, second.b, amount)
		a: interpolate_channel(first.a, second.a, amount)
	}
}

// Gradient samples mix premultiplied colors so transparent stops do not
// contribute their hidden RGB channels to transition hints or repeat edges.
fn mix_gradient_color(first Color, second Color, amount f64) Color {
	if amount <= 0 { return first }
	if amount >= 1 { return second }
	if first.a == second.a || (first.r == second.r && first.g == second.g && first.b == second.b) {
		return interpolate_color(first, second, amount)
	}
	first_weight := f64(first.a) * (1.0 - amount)
	second_weight := f64(second.a) * amount
	alpha := first_weight + second_weight
	if alpha <= 0 { return transparent }
	return Color{
		r: u8(math.round(math.max(0.0, math.min(255.0, (f64(first.r) * first_weight + f64(second.r) * second_weight) / alpha))))
		g: u8(math.round(math.max(0.0, math.min(255.0, (f64(first.g) * first_weight + f64(second.g) * second_weight) / alpha))))
		b: u8(math.round(math.max(0.0, math.min(255.0, (f64(first.b) * first_weight + f64(second.b) * second_weight) / alpha))))
		a: u8(math.round(alpha))
	}
}

fn color_stop_step(first ColorStop, second ColorStop, position f64) f64 {
	if position < first.position {
		return 0.0
	}
	if position > second.position {
		return 1.0
	}
	stop_length := second.position - first.position
	if stop_length <= 0 {
		return 1.0
	}
	p := (position - first.position) / stop_length
	hint := second.transition_hint or { return p }
	if hint >= 1 {
		return 0.0
	}
	if hint <= 0 {
		return 1.0
	}
	return math.pow(p, math.log(0.5) / math.log(hint))
}

pub fn replace_transition_hints_with_normal_color_stops(stops []ColorStop) []ColorStop {
	if stops.len == 0 {
		return []
	}
	assert stops[0].transition_hint == none
	mut expanded := [ColorStop{ color: stops[0].color, position: stops[0].position }]
	for index := 1; index < stops.len; index++ {
		stop := stops[index]
		if hint := stop.transition_hint {
			previous := stops[index - 1]
			distance := stop.position - previous.position
			samples := [hint * 0.33, hint * 0.66, hint, hint + (1.0 - hint) * 0.33,
				hint + (1.0 - hint) * 0.66]
			for sample in samples {
				position := previous.position + sample * distance
				amount := color_stop_step(previous, stop, position)
				expanded << ColorStop{
					color: mix_gradient_color(previous.color, stop.color, amount)
					position: position
				}
			}
		}
		expanded << ColorStop{
			color: stop.color
			position: stop.position
		}
	}
	return expanded
}

fn color_between_stops(position f64, current ColorStop, previous ColorStop) Color {
	distance := current.position - previous.position
	percentage := if distance == 0 { 0.0 } else { (position - previous.position) / distance }
	return mix_gradient_color(previous.color, current.color, percentage)
}

// A zero-length repeating gradient is the average of equally-spaced stops
// over an arbitrary nonzero interval. Average premultiplied channels so fully
// transparent colors do not tint the result.
fn average_degenerate_repeating_gradient_color(stops []ColorStop) Color {
	if stops.len == 0 {
		return transparent
	}
	if stops.len == 1 {
		return stops[0].color
	}
	mut red := 0.0
	mut green := 0.0
	mut blue := 0.0
	mut alpha := 0.0
	endpoint_weight := 0.5 / f64(stops.len - 1)
	for index, stop in stops {
		weight := if index == 0 || index == stops.len - 1 {
			endpoint_weight
		} else {
			2.0 * endpoint_weight
		}
		color_alpha := f64(stop.color.a) / 255.0
		alpha += color_alpha * weight
		red += f64(stop.color.r) / 255.0 * color_alpha * weight
		green += f64(stop.color.g) / 255.0 * color_alpha * weight
		blue += f64(stop.color.b) / 255.0 * color_alpha * weight
	}
	if alpha == 0 {
		return transparent
	}
	return Color{
		r: u8(math.max(0.0, math.min(255.0, math.round(red / alpha * 255.0))))
		g: u8(math.max(0.0, math.min(255.0, math.round(green / alpha * 255.0))))
		b: u8(math.max(0.0, math.min(255.0, math.round(blue / alpha * 255.0))))
		a: u8(math.max(0.0, math.min(255.0, math.round(alpha * 255.0))))
	}
}

pub fn expand_repeat_length(stops []ColorStop, repeat_length f64) []ColorStop {
	if stops.len == 0 {
		return stops.clone()
	}
	if repeat_length <= 0 || math.is_nan(repeat_length) || math.is_inf(repeat_length, 0) {
		average := average_degenerate_repeating_gradient_color(stops)
		return [ColorStop{color: average, position: 0}, ColorStop{color: average, position: 1}]
	}
	first_position := stops[0].position
	negative_count := int(math.ceil(first_position / repeat_length))
	positive_count := int(math.ceil((1.0 - first_position) / repeat_length))
	mut expanded := stops.clone()
	for repeat := 1; repeat <= negative_count; repeat++ {
		for source_index := stops.len - 1; source_index >= 0; source_index-- {
			mut stop := stops[source_index]
			stop.position -= repeat_length * f64(repeat)
			if stop.position < 0 {
				first := expanded[0]
				stop.color = color_between_stops(0.0, stop, first)
				stop.position = 0
				expanded.prepend(stop)
				break
			}
			expanded.prepend(stop)
		}
	}
	for repeat := 1; repeat < positive_count; repeat++ {
		for source in stops {
			mut stop := source
			stop.position += repeat_length * f64(repeat)
			if stop.position > 1 {
				last := expanded[expanded.len - 1]
				stop.color = color_between_stops(1.0, stop, last)
				stop.position = 1
				expanded << stop
				break
			}
			expanded << stop
		}
	}
	return expanded
}

pub fn expand_color_stops_for_painting(stops []ColorStop, repeat_length ?f64) []ColorStop {
	expanded := if length := repeat_length {
		expand_repeat_length(stops, length)
	} else {
		stops.clone()
	}
	return replace_transition_hints_with_normal_color_stops(expanded)
}

pub enum ShadowPlacement {
	outer
	inner
}

pub struct ShadowData {
pub:
	color           Color
	offset_x        f64
	offset_y        f64
	blur_radius     f64
	spread_distance f64
	placement       ShadowPlacement
}

pub struct ResolvedShadow {
pub:
	placement            ShadowPlacement
	color                Color
	blur_radius          int
	content_rect         IntRect
	content_corner_radii CornerRadii
	clip_corner_radii    CornerRadii
	shadow_rect          IntRect
	shadow_corner_radii  CornerRadii
	outer_shadow_rect    IntRect
	inner_shadow_rect    IntRect
	inner_corner_radii   CornerRadii
}

// Direct translation of ShadowPainting.cpp::paint_box_shadow(). The returned
// operations are the source display-list payloads, including the rounded clip
// installed around each command by BorderRadiusCornerClipper.
pub fn paint_box_shadow(bordered_content_rect Rect, borderless_content_rect Rect,
	borders_data BordersData, border_radii BorderRadiiData, layers []ShadowData,
	converter DevicePixelConverter) []ResolvedShadow {
	mut resolved := []ResolvedShadow{cap: layers.len}
	corner_radii := border_radii.as_corners(converter)
	for source_index := layers.len - 1; source_index >= 0; source_index-- {
		layer := layers[source_index]
		if layer.color.a == 0 { continue }
		offset :=
			IntPoint{converter.rounded_device_pixels(layer.offset_x), converter.rounded_device_pixels(layer.offset_y)}
		blur := converter.rounded_device_pixels(layer.blur_radius)
		spread := converter.rounded_device_pixels(layer.spread_distance)
		if layer.placement == .outer {
			device_content := converter.rounded_device_rect(bordered_content_rect)
			shadow_rect :=
				device_content.inflated(spread, spread, spread, spread).translated(offset)
			if shadow_rect.width <= 0 || shadow_rect.height <= 0 { continue }
			mut shadow_corners := corner_radii
			shadow_corners.adjust_for_spread_distance(spread)
			resolved << ResolvedShadow{
				placement: layer.placement
				color: layer.color
				blur_radius: blur
				content_rect: device_content
				content_corner_radii: corner_radii
				clip_corner_radii: corner_radii
				shadow_rect: shadow_rect
				shadow_corner_radii: shadow_corners
			}
		} else {
			device_content := converter.rounded_device_rect(borderless_content_rect)
			mut outer_shadow_rect := device_content.translated(offset)
			raw_inner_shadow_rect := outer_shadow_rect.inflated(-spread, -spread, -spread, -spread)
			inner_shadow_rect := IntRect{raw_inner_shadow_rect.x, raw_inner_shadow_rect.y,
				max_int(raw_inner_shadow_rect.width, 0), max_int(raw_inner_shadow_rect.height, 0)}
			outer_shadow_rect = outer_shadow_rect.inflated(blur + offset.y, blur + abs_int(offset.x), blur + abs_int(offset.y), blur + offset.x)
			// Inset shadows follow the padding edge, not the outer border edge.
			// https://drafts.csswg.org/css-backgrounds/#shadow-shape
			mut padding_radii := border_radii
			padding_radii.shrink(borderless_content_rect.top() - bordered_content_rect.top(),
				bordered_content_rect.right() - borderless_content_rect.right(),
				bordered_content_rect.bottom() - borderless_content_rect.bottom(),
				borderless_content_rect.left() - bordered_content_rect.left())
			padding_corners := padding_radii.as_corners(converter)
			mut inner_corners := padding_corners
			inner_corners.adjust_for_spread_distance(-spread)
			mut clip_radii := border_radii
			clip_radii.shrink(borders_data.top.width, borders_data.right.width, borders_data.bottom.width, borders_data.left.width)
			resolved << ResolvedShadow{
				placement: layer.placement
				color: layer.color
				blur_radius: blur
				content_rect: device_content
				content_corner_radii: padding_corners
				clip_corner_radii: clip_radii.as_corners(converter)
				outer_shadow_rect: outer_shadow_rect
				inner_shadow_rect: inner_shadow_rect
				inner_corner_radii: inner_corners
			}
		}
	}
	return resolved
}

// Compatibility entry point retained for renderer-independent callers which
// do not distinguish the outer border box from the inner padding box.
pub fn resolve_box_shadows(content_rect Rect, radii BorderRadiiData, layers []ShadowData,
	converter DevicePixelConverter) []ResolvedShadow {
	return paint_box_shadow(content_rect, content_rect, BordersData{}, radii, layers, converter)
}
