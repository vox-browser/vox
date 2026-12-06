module libjs

import os

const inline_short_frame_clears = os.getenv('VOX_LIBJS_INLINE_SHORT_FRAME_CLEARS') != '0'

$if test {
	__global direct_frame_clears_disabled bool
	__global direct_frame_clears_diagnostics bool
	__global direct_frame_clears u64
	pub fn set_direct_frame_clears_for_testing(enabled bool) {
		direct_frame_clears_disabled = !enabled
	}
	pub fn diagnose_direct_frame_clears_for_testing(enabled bool) u64 {
		previous := direct_frame_clears
		direct_frame_clears = 0
		direct_frame_clears_diagnostics = enabled
		return previous
	}
}

fn use_direct_frame_clears() bool {
	$if test {
		if direct_frame_clears_disabled { return false }
	}
	return true
}

// A zeroed Value represents JavaScript undefined. Callers bound the span
// against the frame's live length or retained allocation.
@[inline]
fn clear_frame_value_span(data voidptr, start int, count int) {
	if count == 0 { return }
	unsafe {
		mut target := &Value(data) + start
		if inline_short_frame_clears && count <= 8 {
			if count >= 4 {
				// The first and last four values cover the span. These
				// constant-sized stores may overlap within it.
				mut tail := target + count - 4
				target[0] = Value{}
				target[1] = Value{}
				target[2] = Value{}
				target[3] = Value{}
				tail[0] = Value{}
				tail[1] = Value{}
				tail[2] = Value{}
				tail[3] = Value{}
			} else {
				target[0] = Value{}
				if count > 1 {
					target[1] = Value{}
					target[count - 1] = Value{}
				}
			}
		} else {
			vmemset(target, 0, count * int(sizeof(Value)))
		}
	}
}

// clear_reused_values() except the constants the frame keeps.
fn (mut context ExecutionContext) clear_reused_values_around(held HeldConstants) {
	if held.count == 0 {
		context.clear_reused_values()
		return
	}
	clear_frame_value_span(context.values.data, 0, int(held.start))
	end := int(held.start) + int(held.count)
	clear_frame_value_span(context.values.data, end, context.values.len - end)
	$if test {
		if direct_frame_clears_diagnostics { direct_frame_clears++ }
	}
}

fn (mut context ExecutionContext) clear_reused_values() {
	if context.values.len == 0 { return }
	// Retain the ordinary first write, including V's storage uniqueness check.
	// No callback or array mutation occurs before the remaining bounded stores.
	context.values[0] = Value{}
	clear_frame_value_span(context.values.data, 1, context.values.len - 1)
	$if test {
		if direct_frame_clears_diagnostics { direct_frame_clears++ }
	}
}
