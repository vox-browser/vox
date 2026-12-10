// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module webgl

@[export: 'vox_gl_indexed_parameter']
fn metal_service_vox_gl_indexed_parameter(target u32, index u32) i64 {
	context := metal_service_current()
	if context == unsafe { nil } { return 0 }
	buffer_target := match target {
		uniform_buffer_binding, uniform_buffer_start, uniform_buffer_size { uniform_buffer }
		transform_feedback_buffer_binding, transform_feedback_buffer_start, transform_feedback_buffer_size { transform_feedback_buffer }
		else { metal_service_error(invalid_enum); return 0 }
	}
	limit := if buffer_target == uniform_buffer { u32(30) } else { u32(4) }
	if index >= limit {
		metal_service_error(invalid_value)
		return 0
	}
	binding := context.indexed_buffers[(u64(buffer_target) << 32) | index]
	if target in [uniform_buffer_binding, transform_feedback_buffer_binding] { return i64(binding.buffer) }
	if target in [uniform_buffer_start, transform_feedback_buffer_start] { return i64(binding.offset) }
	if binding.length != 0 { return i64(binding.length) }
	if object := context.objects[binding.buffer] {
		if object.gpu_buffer != unsafe { nil } { return i64(object.gpu_buffer.size()) }
	}
	return 0
}
