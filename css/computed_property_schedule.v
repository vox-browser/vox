@[has_globals]
module css

import math.bits
import os

const computed_property_schedule_words = (number_of_longhand_properties + 63) / 64
const use_full_computed_property_order = os.getenv('VOX_USE_FULL_COMPUTED_PROPERTY_ORDER') == '1'

struct ComputedPropertySchedule {
mut:
	words [computed_property_schedule_words]u64
}

__global (
	default_computed_property_schedule ComputedPropertySchedule
	computed_property_order_offsets [number_of_longhand_properties]u16
)

@[inline]
fn (mut schedule ComputedPropertySchedule) include(offset int) {
	schedule.words[offset >> 6] |= u64(1) << (offset & 63)
}

fn initialize_computed_property_schedule(order ComputedInterpolationPropertyIDs) {
	for offset, id in order {
		index := int(id) - int(first_longhand_property_id())
		computed_property_order_offsets[index] = u16(offset)
		if computed_interpolation_default_work_cache[index] != 0 {
			default_computed_property_schedule.include(offset)
		}
	}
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
