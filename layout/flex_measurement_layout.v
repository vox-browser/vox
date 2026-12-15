@[has_globals]
module layout

import css
import dom
import os

const disable_flex_measurement_reuse = os.getenv('VOX_DISABLE_FLEX_MEASUREMENT_REUSE') != ''
const disable_flex_image_measurement_reuse = os.getenv('VOX_DISABLE_FLEX_IMAGE_MEASUREMENT_REUSE') != ''
const flex_measurement_diagnostics = os.getenv('VOX_FLEX_MEASUREMENT_DIAGNOSTICS') != ''
const flex_image_measurement_diagnostics = os.getenv('VOX_FLEX_IMAGE_MEASUREMENT_DIAGNOSTICS') != ''
const disable_committed_flex_measurement_reuse = os.getenv('VOX_DISABLE_COMMITTED_FLEX_MEASUREMENT_REUSE') != ''
const committed_flex_measurement_diagnostics = os.getenv('VOX_COMMITTED_FLEX_MEASUREMENT_DIAGNOSTICS') != ''

__global flex_measurement_reuse_reported bool
__global flex_image_measurement_reuse_reported bool
__global committed_flex_measurement_reported bool

struct FlexMeasurementQuestion {
	// The complete grid measurement key also describes the scalar sizes,
	// box-model edges and external percentage bases consumed by closed flex.
	geometry GridMeasurementKey
	parent u64
	sibling int
	flex_item bool
	grid_item bool
}

@[heap]
struct FlexMeasurementLayout {
	key FlexMeasurementQuestion
	opacity_measurement bool
	absolute_measurement bool
	text_control bool
	external_heights_independent bool
	inputs []RetainedInlineInput
	values []RetainedBlockValues
	font_generation u64
	font_policy dom.FontRenderingPolicy
	style_environment u64
	result FormattingContextResult
	first_baseline ?CSSPixels
	last_baseline ?CSSPixels
	vertical_first_baseline ?CSSPixels
	vertical_last_baseline ?CSSPixels
}

fn committed_flex_measurement_keys_match(a &FlexMeasurementQuestion, b &FlexMeasurementQuestion) bool {
	return flex_measurement_keys_match_with_height_policy(a, b, false)
}

fn flex_measurement_keys_match_with_height_policy(a &FlexMeasurementQuestion, b &FlexMeasurementQuestion,
	unused_heights bool) bool {
	return a.parent == b.parent && a.sibling == b.sibling
		&& a.flex_item == b.flex_item && a.grid_item == b.grid_item
		&& grid_measurement_keys_match_with_height_policy(&a.geometry, &b.geometry, unused_heights)
}

fn flex_measurement_question(state &LayoutState, root &Node, used &UsedValues,
	space AvailableSpace) FlexMeasurementQuestion {
	return FlexMeasurementQuestion{
		geometry: grid_measurement_key(state, root, used, space)
		parent: if parent := root.parent() { u64(voidptr(parent)) } else { 0 }
		sibling: root.index_in_parent_
		flex_item: root.is_flex_item()
		grid_item: root.is_grid_item()
	}
}

fn run_flex_formatting_context_with_mode(mut state LayoutState, container &Node,
	mut used UsedValues, mode LayoutMode, space AvailableSpace) FormattingContextResult {
	mut pool := state.measurement_chunk_pool_
	committed := state.subtree_root == none
	if disable_flex_measurement_reuse || mode != .normal
		|| (committed && disable_committed_flex_measurement_reuse)
		|| !space.width.is_definite() || used.containing_block_used_values_ == none
		|| used.line_boxes.len != 0 || pool == unsafe { nil } || pool.closed
		|| !retained_context_allows_flex(container) || container.display().is_inline_outside()
		|| container.document().in_quirks_mode() || container.is_viewport()
		|| container.is_root_element() || container.is_body() {
		return run_uncached_flex_formatting_context_with_mode(mut state, container, mut used, mode, space)
	}
	node_key := u64(voidptr(container))
	if pool.flex_measurement_rejections_[node_key] {
		return run_uncached_flex_formatting_context_with_mode(mut state, container, mut used, mode, space)
	}
	// Final layout only consumes measurements. With no entry it can skip
	// walking the containing blocks and allocating the external bases.
	mut previous := pool.flex_measurements_[node_key] or { []&FlexMeasurementLayout{} }
	if committed && previous.len == 0 && !eager_measurement_keys {
		if trace_measurement_key_skips { eprintln('Vox skipped measurement key: flex') }
		return run_uncached_flex_formatting_context_with_mode(mut state, container, mut used, mode, space)
	}
	key := flex_measurement_question(state, container, used, space)
	font_generation := css.css_style_computer_for(container.document()).font_computer().environment_generation()
	style_environment := container.document().style_environment_version()
	for cache_index, cached in previous {
		keys_match := cached.key == key || (committed && cached.external_heights_independent
			&& committed_flex_measurement_keys_match(&cached.key, &key))
		unused_heights := !keys_match && !disable_unused_measurement_heights
			&& cached.external_heights_independent
			&& flex_measurement_keys_match_with_height_policy(&cached.key, &key, true)
		if (!keys_match && !unused_heights) || (committed && cached.text_control)
			|| cached.font_generation != font_generation
			|| cached.font_policy != container.document().font_rendering_policy()
			|| cached.style_environment != style_environment { continue }
		if !grid_measurement_inputs_are_current(cached.inputs) {
			if cached.opacity_measurement || cached.absolute_measurement {
				mut retained := pool.enter_measurement_cache()
				pool.flex_measurement_rejections_[node_key] = true
				retained.finish()
				return run_uncached_flex_formatting_context_with_mode(mut state, container,
					mut used, mode, space)
			}
			continue
		}
		// Normal layout publishes the root baselines as well as descendant
		// geometry. Reuse both; falling back through restored descendants can
		// synthesize a different baseline for replaced or empty flex items.
		used.set_derived_baselines(cached.first_baseline, cached.last_baseline)
		used.set_derived_vertical_baselines(cached.vertical_first_baseline, cached.vertical_last_baseline)
		publish := committed && pool.measurement_cache_arena_ != unsafe { nil }
		for index in 0 .. cached.values.len {
			entry := unsafe { &cached.values[index] }
			containing := if parent := entry.containing { state.get(parent) } else { none }
			state.restore_measurement_values(entry.node, &entry.values, containing, publish)
		}
		if flex_measurement_diagnostics && !flex_measurement_reuse_reported {
			flex_measurement_reuse_reported = true
			eprintln('Vox flex measurement: reused resolved within-pass geometry')
		}
		if flex_image_measurement_diagnostics && !flex_image_measurement_reuse_reported
			&& cached.inputs.any(it.image != none) {
			flex_image_measurement_reuse_reported = true
			eprintln('Vox flex images: reused decoded image measurement')
		}
		report_static_generated_measurement(cached.inputs)
		report_relative_measurement_reuse(cached.inputs)
		report_svg_measurement_reuse(cached.inputs)
		report_extended_image_measurement(cached.inputs)
		report_opacity_measurement_reuse(cached.inputs)
		report_absolute_measurement_reuse(cached.inputs)
		report_absolute_root_measurement_reuse(cached.inputs)
		if unused_heights { report_unused_measurement_heights() }
		pool.note_measurement(container, false, true)
		if !committed { retain_recent_measurement(mut previous, cache_index, container) }
		if committed && committed_flex_measurement_diagnostics && !committed_flex_measurement_reported {
			committed_flex_measurement_reported = true
			eprintln('Vox flex measurement: promoted measured flex into committed geometry')
		}
		return cached.result
	}
	// A final-layout miss must neither populate nor evict disposable entries.
	if committed || !pool.allows_measurement_recording(container, false) {
		return run_uncached_flex_formatting_context_with_mode(mut state, container, mut used, mode, space)
	}
	mut retained_inputs := pool.enter_measurement_cache()
	mut inputs := []RetainedInlineInput{}
	mut eligible := collect_grid_measurement_inputs(container, mut inputs,
		mut pool.flex_measurement_rejections_)
	// The shared collector validates non-SVG HTML image inputs, including
	// pending requests and absolute images, against their live provider.
	// Keep the earlier text-only policy as an isolated measurement control.
	if disable_flex_image_measurement_reuse && inputs.any(it.image != none || it.measurement_image != none) { eligible = false }
	if !eligible { pool.flex_measurement_rejections_[node_key] = true }
	opacity_measurement := eligible && measurement_inputs_have_animated_opacity(inputs)
	absolute_measurement := eligible && measurement_inputs_have_ordinary_absolute_descendants(inputs)
	if opacity_measurement && !pool.admit_opacity_measurement(node_key) { eligible = false }
	if absolute_measurement && !pool.admit_absolute_measurement(node_key) { eligible = false }
	owned_inputs := own_measurement_inputs(mut inputs, eligible)
	retained_inputs.finish()
	result := run_uncached_flex_formatting_context_with_mode(mut state, container, mut used, mode, space)
	// Normal flex publishes descendant geometry and the result. Never retain a
	// case which also changes keyed root/ancestor geometry or root line storage.
	if !eligible || used.line_boxes.len != 0
		|| key != flex_measurement_question(state, container, used, space)
		|| font_generation != css.css_style_computer_for(container.document()).font_computer().environment_generation()
		|| style_environment != container.document().style_environment_version() { return result }
	if !grid_measurement_inputs_are_current(owned_inputs) {
		if absolute_measurement {
			mut retained := pool.enter_measurement_cache()
			pool.flex_measurement_rejections_[node_key] = true
			retained.finish()
		}
		return result
	}
	mut retained := pool.enter_measurement_cache()
	defer { retained.finish() }
	mut snapshots := []RetainedBlockValues{cap: owned_inputs.len - 1}
	for input in owned_inputs[1..] {
		styled := input.node.as_node_with_style() or { continue }
		values := state.try_get(styled) or { continue }
		append_owned_measurement_values(mut snapshots, styled, values)
	}
	cached := &FlexMeasurementLayout{
		opacity_measurement: opacity_measurement
		absolute_measurement: absolute_measurement
		text_control: measurement_inputs_have_text_controls(owned_inputs)
		key: FlexMeasurementQuestion{
			...key
			geometry: GridMeasurementKey{
				...key.geometry
				external_bases: key.geometry.external_bases.clone()
			}
		}
		external_heights_independent: grid_measurement_external_heights_are_unused(owned_inputs, true)
		inputs: owned_inputs
		values: snapshots
		font_generation: font_generation
		font_policy: container.document().font_rendering_policy()
		style_environment: style_environment
		result: result
		first_baseline: used.derived_first_baseline()
		last_baseline: used.derived_last_baseline()
		vertical_first_baseline: used.derived_vertical_baseline(.first)
		vertical_last_baseline: used.derived_vertical_baseline(.last)
	}
	mut entries := pool.flex_measurements_[node_key] or { []&FlexMeasurementLayout{} }
	if entries.len == 4 { entries.delete(0) }
	entries << cached
	pool.flex_measurements_[node_key] = entries
	pool.note_measurement(container, false, false)
	return result
}
