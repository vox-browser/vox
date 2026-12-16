@[has_globals]
module css

import math.bits
import os

const computed_property_schedule_words = (number_of_longhand_properties + 63) / 64
const use_full_computed_property_order = os.getenv('VOX_USE_FULL_COMPUTED_PROPERTY_ORDER') == '1'
const use_computed_property_order_flags = os.getenv('VOX_USE_COMPUTED_PROPERTY_ORDER_FLAGS') != '0'
const computation_inherited_property = u8(1 << 0)
const computation_with_initial_value = u8(1 << 1)
const computation_with_cascaded_value = u8(1 << 2)
const computation_with_inherited_value = u8(1 << 3)
const computation_reuse_inherited_initial = u8(1 << 4)
const retain_general_inherited_defaults = os.getenv('VOX_RETAIN_GENERAL_INHERITED_DEFAULTS') == '1'
const retain_general_inherited_values = os.getenv('VOX_RETAIN_GENERAL_INHERITED_VALUES') == '1'
const schedule_inherited_defaults = os.getenv('VOX_SCHEDULE_INHERITED_DEFAULTS') == '1'
const trace_inherited_defaults = os.getenv('VOX_TRACE_INHERITED_DEFAULTS') == '1'

struct ComputedPropertySchedule {
mut:
	words [computed_property_schedule_words]u64
}

__global (
	default_computed_property_schedule ComputedPropertySchedule
	inherited_initial_indices []int
	computed_property_order_offsets [number_of_longhand_properties]u16
	computed_property_order_flags [number_of_longhand_properties]u8
)

@[inline]
fn (mut schedule ComputedPropertySchedule) include(offset int) {
	schedule.words[offset >> 6] |= u64(1) << (offset & 63)
}

fn initialize_computed_property_schedule(order ComputedInterpolationPropertyIDs) {
	inherited_initial_indices = []int{cap: order.len}
	for offset, id in order {
		index := int(id) - int(first_longhand_property_id())
		computed_property_order_offsets[index] = u16(offset)
		if computed_interpolation_default_work_cache[index] != 0 {
			default_computed_property_schedule.include(offset)
		}
		// Indexed in dependency order so each computed property can read its
		// fixed metadata together, regardless of the winning declaration.
		mut flags := u8(0)
		if computed_interpolation_is_inherited_property(id) { flags |= computation_inherited_property }
		if property_requires_computation_with_initial_value(id) { flags |= computation_with_initial_value }
		if property_requires_computation_with_cascaded_value(id) { flags |= computation_with_cascaded_value }
		if property_requires_computation_with_inherited_value(id) { flags |= computation_with_inherited_value }
		if !retain_general_inherited_defaults && flags & computation_inherited_property != 0
			&& flags & computation_with_inherited_value == 0
			&& !property_affects_computed_font_list(id) && !property_affects_font_metrics(id) {
			initial := computed_interpolation_initial_value_cache[index]
			keyword := computed_interpolation_style_value_keyword(initial) or { Keyword.invalid }
			if keyword !in [.initial, .unset] {
				flags |= computation_reuse_inherited_initial
				inherited_initial_indices << index
			}
		}
		computed_property_order_flags[offset] = flags
	}
}

@[inline]
fn property_requires_initial_computation(property_id PropertyID, computation_flags u8) bool {
	if use_computed_property_order_flags {
		return computation_flags & computation_with_initial_value != 0
	}
	return property_requires_computation_with_initial_value(property_id)
}

fn computed_property_schedule(cascade &CascadedProperties) ComputedPropertySchedule {
	if use_full_computed_property_order { return ComputedPropertySchedule{} }
	mut schedule := default_computed_property_schedule
	for id in cascade.entry_heads_.active {
		index := int(id) - int(first_longhand_property_id())
		if index >= 0 && index < number_of_longhand_properties
			&& cascade.contained_properties_cache_[int(id)] != 0 {
			schedule.include(int(computed_property_order_offsets[index]))
		}
	}
	return schedule
}

// The bits are indexed by the existing dependency order, not by PropertyID.
// Skipping an absent default keeps the order of all actual computation intact.
@[inline]
fn (schedule &ComputedPropertySchedule) next_offset(start int) int {
	if use_full_computed_property_order { return start }
	mut word_index := start >> 6
	if word_index >= computed_property_schedule_words { return number_of_longhand_properties }
	mut word := schedule.words[word_index] & (~u64(0) << (start & 63))
	for word == 0 {
		word_index++
		if word_index >= computed_property_schedule_words { return number_of_longhand_properties }
		word = schedule.words[word_index]
	}
	return (word_index << 6) + bits.trailing_zeros_64(word)
}

// The fresh child already contains these immutable initial values. Mark
// inheritance before walking the dependency order, removing only entries
// that would otherwise set the same bit and immediately continue.
fn (mut schedule ComputedPropertySchedule) inherit_initial_values(parent &ComputedProperties,
	cascade &CascadedProperties, mut child ComputedProperties) {
	if schedule_inherited_defaults || use_full_computed_property_order || !use_computed_property_order_flags
		|| parent.property_store_ == unsafe { nil }
		|| (child.computed_property_graph_token_ != unsafe { nil }
		&& child.computed_property_graph_token_.observed) { return }
	first := int(first_longhand_property_id())
	for index in inherited_initial_indices {
		if cascade.contained_properties_cache_[first + index] != 0 { continue }
		inherited := parent.property_store_.pages[index >> 4].values[index & 15]
		if voidptr(inherited) != voidptr(computed_interpolation_initial_value_cache[index]) { continue }
		child.property_inherited_[index >> 3] |= u8(1) << (index & 7)
		offset := int(computed_property_order_offsets[index])
		schedule.words[offset >> 6] &= ~(u64(1) << (offset & 63))
		if trace_inherited_defaults { eprintln('Vox CSS: batched inherited initial') }
	}
}
