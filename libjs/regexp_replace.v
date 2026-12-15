// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import processmetrics

const inline_first_replace_result = os.getenv('VOX_LIBJS_INLINE_FIRST_REPLACE') != '0'
const trace_first_replace_result = os.getenv('VOX_LIBJS_TRACE_FIRST_REPLACE') == '1'
const replace_flag_bits = os.getenv('VOX_LIBJS_REPLACE_FLAG_BITS') != '0'
const trace_replace_flag_bits = os.getenv('VOX_TRACE_REPLACE_FLAG_BITS') == '1'
const generic_replace_reset = os.getenv('VOX_LIBJS_GENERIC_REPLACE_RESET') == '1'
const trace_replace_reset = os.getenv('VOX_LIBJS_TRACE_REPLACE_RESET') == '1'

// The flags getter and replacement conversion may run author code. Check the
// receiver only after those calls, immediately before the required Set.
fn (mut object Object) reset_replace_last_index(mut vm VM) ! {
	if trace_replace_reset {
		start := processmetrics.thread_instruction_snapshot()
		direct := object.reset_replace_last_index_impl(mut vm)!
		end := processmetrics.thread_instruction_snapshot()
		eprintln('VOX_REPLACE_RESET direct=${direct} instructions=${end.instructions - start.instructions}')
		return
	}
	_ = object.reset_replace_last_index_impl(mut vm)!
}

fn (mut object Object) reset_replace_last_index_impl(mut vm VM) !bool {
	if !generic_replace_reset {
		if regex := object.regexp_object() {
			if voidptr(regex.object) == voidptr(&object) && regex.direct_last_index() != none
				&& !vm.did_reach_stack_space_limit() {
				object.set_own_property_value(0, Value.from_i32(0))
				return true
			}
		}
	}
	object.set(mut vm, regexp_last_index_key, Value.from_i32(0), .yes)!
	return false
}

// The layout validates the receiver, its prototype and all eight flag
// getters. Also check the outer flags accessor before skipping its frame.
// No author code may run between these checks and the read.
fn (layout &RegExpFlagLayout) replacement_bits(mut vm VM, object &Object) ?u8 {
	if !use_intrinsic_regexp_flags() || retain_individual_flag_reads
		|| object.exotic_slots.proxy_object != none || object.slots.global_this_value != none { return none }
	prototype := vm.realm().regexp_prototype or { return none }
	if prototype.exotic_slots.proxy_object != none { return none }
	index := prototype.find_own_property(regexp_flags_key)
	if index < 0 { return none }
	value := prototype.stored_own_value(index)
	if !value.is_accessor() { return none }
	accessor := value.as_accessor()
	if accessor.cached_value_key != none { return none }
	getter := accessor.getter or { return none }
	function := getter.callable() or { return none }
	if function !is NativeFunction { return none }
	if !function.intrinsic_regexp_flags || voidptr(function.realm_) != voidptr(vm.realm()) { return none }
	stack := vm.interpreter_stack()
	if stack.top_ + 2 * frame_size_in_bytes(0) > stack.limit { return none }
	return layout.read(mut vm, object)
}

fn (layout &RegExpFlagLayout) replacement_flags(mut vm VM, object &Object) !(bool, bool) {
	if replace_flag_bits {
		if bits := layout.replacement_bits(mut vm, object) {
			if trace_replace_flag_bits { eprintln('VOX_REPLACE_FLAG_BITS direct') }
			// RegExpFlagLayout uses getter order dgimsuvy.
			return bits & (1 << 1) != 0, bits & ((1 << 5) | (1 << 6)) != 0
		}
	}
	flags := object.get(mut vm, regexp_flags_key)!.to_primitive_string(mut vm)!.utf16
	return flags.as_slice().contains(u16(`g`)), flags.as_slice().contains(u16(`u`))
		|| flags.as_slice().contains(u16(`v`))
}

// RegExpPrototype.cpp::symbol_replace's generic algorithm. Keep RegExpExec,
// getters, replacement callbacks and substitutions observable. An intrinsic
// exec result can use private captures; custom results keep ordinary Gets.
fn regexp_symbol_replace(mut vm VM, layout &RegExpFlagLayout) !Value {
	if !vm.this_value().is_object() { return vm.throw_error(.type_error, 'RegExp replace requires an object') }
	mut object := vm.this_value().as_object()
	text := vm.argument(0).to_primitive_string(mut vm)!
	replacer := vm.argument(1)
	functional := replacer.is_function()
	template := if functional { Utf16String.new() } else { replacer.to_primitive_string(mut vm)!.utf16 }
	global, unicode := layout.replacement_flags(mut vm, object)!
	if global { object.reset_replace_last_index(mut vm)! }
	plain_replacement := !functional && !template.as_slice().contains(u16(`$`))
	// Collect all matches before invoking replacers. A single match needs
	// no growable list, even for a global pattern or a custom exec.
	mut first := RegExpReplaceResult{}
	mut results := []RegExpReplaceResult{}
	for {
		vm.consume_execution_budget()!
		result := regexp_exec_for_replace(mut vm, object, text, plain_replacement && !materialize_literal_matches)!
		if !result.matched { break }
		if inline_first_replace_result && !first.matched {
			first = result
		} else {
			results << result
		}
		if !global { break }
		empty := if result.span_end >= 0 {
			result.position == uint(result.span_end)
		} else {
			result.match_text(mut vm)!.is_empty()
		}
		if empty {
			index := object.get(mut vm, regexp_last_index_key)!.to_length(mut vm)!
			next := if unicode && index < u64(text.utf16.len()) { index + u64(string_code_point_at(text.utf16, int(index)).code_unit_count) } else { index + 1 }
			object.set(mut vm, regexp_last_index_key, Value.from_f64(f64(next)), .yes)!
		}
	}
	// All coercions, exec lookups and lastIndex effects have completed. With
	// no matches there are no result getters or replacement callbacks to run.
	first_count := int(first.matched)
	if trace_first_replace_result && first.matched {
		eprintln('VOX_FIRST_REPLACE additional=${results.len}')
	}
	if !first.matched && results.len == 0 && use_empty_regexp_replacements() {
		$if test { if empty_regexp_replacements_diagnostics { empty_regexp_replacements++ } }
		return Value.from_string(text)
	}
	// Most replacements keep the text's length; growing from empty left every
	// outgrown buffer in the arena.
	mut output := []u16{}
	mut output_started := false
	mut skipped_noop := false
	mut next_source := u64(0)
	for index in 0 .. results.len + first_count {
		result := if index < first_count { first } else { results[index - first_count] }
		vm.consume_execution_budget()!
		mut position := result.position
		mut length := int(result.span_end) - int(position)
		mut replacement := template
		if result.span_end >= 0 {
			for _ in 0 .. result.capture_count { vm.consume_execution_budget()! }
		} else {
			parts := result.parts(mut vm, uint(text.utf16.len()))!
			matched := parts.matched
			position = parts.position
			length = matched.utf16.len()
			captures := parts.captures
			mut named := parts.named
			replacement = if functional {
				mut args := [Value.from_string(matched)]
				args << captures
				args << Value.from_f64(f64(position))
				args << Value.from_string(text)
				if !named.is_undefined() { args << named }
				call(mut vm, replacer, js_undefined(), args)!.to_primitive_string(mut vm)!.utf16
			} else {
				if !named.is_undefined() { named = Value.from_object(named.to_object_with_prototypes(mut vm, realm_primitive_prototypes())!) }
				get_substitution(mut vm, matched.utf16, text.utf16, position, captures, named, template)!
			}
		}
		if u64(position) >= next_source {
			// An intrinsic result names exactly this input span. Keep unchanged
			// matches in the next prefix instead of copying them into a builder.
			// Custom results and substitutions retain every observable operation.
			if plain_replacement && result.object == none && length == template.len()
				&& utf16_equals(text.utf16.as_slice()[int(position)..int(position) + length], template.as_slice()) {
				skipped_noop = true
				continue
			}
			if !output_started { output = []u16{cap:text.utf16.len()}; output_started = true }
			prefix := text.utf16.as_slice()[int(next_source)..int(position)]
			combined := checked_js_string_length_sum(mut vm, uint(output.len), uint(prefix.len), .string_size_must_not_overflow)!
			checked_js_string_length_sum(mut vm, combined, uint(replacement.len()), .string_size_must_not_overflow)!
			output << prefix
			output << replacement.as_slice()
			next_source = u64(position) + u64(length)
		}
	}
	if skipped_noop && !output_started { return Value.from_string(text) }
	if next_source < u64(text.utf16.len()) {
		tail := text.utf16.as_slice()[int(next_source)..]
		checked_js_string_length_sum(mut vm, uint(output.len), uint(tail.len), .string_size_must_not_overflow)!
		output << tail
	}
	return Value.from_string(vm.adopt_string(Utf16String.from_units(output)))
}
