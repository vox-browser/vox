// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module webgl

// Indexed binding identity belongs to the context (uniform buffers) or the
// selected transform feedback object. Numeric ranges remain driver state.
// Upstream: 282a929b5f2203ea68b8d3d9f575ac4c0e526606, with the corresponding
// binding ownership and rejected-call handling from 1ac2d8e and 39f3c92.
fn (mut context WebGLRenderingContext) indexed_buffer_limit(target GLenum) GLuint {
	context.native.make_current()
	if !context.native.current_ {
		return 0
	}
	pname := if target == uniform_buffer { max_uniform_buffer_bindings } else { max_transform_feedback_separate_attribs }
	mut count := i32(0)
	C.vox_gl_int_parameter(pname, &count)
	return if count > 0 { GLuint(count) } else { GLuint(0) }
}

fn (mut context WebGLRenderingContext) note_transform_feedback_activity() {
	if !context.native.current_ { return }
	if value := context.current_transform_feedback {
		mut feedback := unsafe { &WebGLTransformFeedback(value) }
		mut active := i32(0)
		mut paused := i32(0)
		C.vox_gl_int_parameter(transform_feedback_active, &active)
		C.vox_gl_int_parameter(transform_feedback_paused, &paused)
		feedback.active_ = active != 0
		feedback.paused_ = paused != 0
	}
}

fn (mut context WebGLRenderingContext) note_indexed_buffer_binding(target GLenum, index GLuint, buffer ?&WebGLBuffer, offset i64, size i64, range bool) {
	if target !in [uniform_buffer, transform_feedback_buffer] || index >= context.indexed_buffer_limit(target) {
		return
	}
	if target == transform_feedback_buffer {
		mut active := i32(0)
		C.vox_gl_int_parameter(transform_feedback_active, &active)
		if active != 0 { return }
	}
	if _ := buffer {
		if range {
			if offset < 0 || size <= 0 { return }
			if target == transform_feedback_buffer {
				if offset % 4 != 0 || size % 4 != 0 { return }
			} else {
				mut alignment := i32(0)
				C.vox_gl_int_parameter(uniform_buffer_offset_alignment, &alignment)
				if alignment > 0 && offset % i64(alignment) != 0 { return }
			}
		}
	}
	// Confirm the driver accepted the call without consuming an earlier error.
	pname := if target == uniform_buffer { uniform_buffer_binding } else { transform_feedback_buffer_binding }
	expected := if value := buffer { value.object.native_handle_ } else { GLuint(0) }
	mut generic := i32(0)
	C.vox_gl_int_parameter(pname, &generic)
	if GLuint(generic) != expected || GLuint(C.vox_gl_indexed_parameter(pname, index)) != expected {
		return
	}
	if value := buffer {
		mut accepted := unsafe { &WebGLBuffer(value) }
		accepted.is_compatible_with(target)
		context.bound_buffers[target] = value.object.handle_
		unsafe { context.bound_buffer_objects[target] = value }
	} else {
		context.bound_buffers.delete(target)
		context.bound_buffer_objects.delete(target)
	}
	if target == uniform_buffer {
		if value := buffer { unsafe { context.uniform_buffer_bindings[index] = value } }
		else { context.uniform_buffer_bindings.delete(index) }
	} else if value := context.current_transform_feedback {
		mut feedback := unsafe { &WebGLTransformFeedback(value) }
		if binding := buffer { unsafe { feedback.buffer_bindings[index] = binding } }
		else { feedback.buffer_bindings.delete(index) }
	} else {
		if value := buffer { unsafe { context.default_feedback_buffer_bindings[index] = value } }
		else { context.default_feedback_buffer_bindings.delete(index) }
	}
}

fn (mut context WebGLRenderingContext) unbind_deleted_indexed_buffer(buffer &WebGLBuffer) {
	for index, value in context.uniform_buffer_bindings {
		if voidptr(value) == voidptr(buffer) { context.uniform_buffer_bindings.delete(index) }
	}
	if value := context.current_transform_feedback {
		mut feedback := unsafe { &WebGLTransformFeedback(value) }
		for index, binding in feedback.buffer_bindings {
			if voidptr(binding) == voidptr(buffer) { feedback.buffer_bindings.delete(index) }
		}
	} else {
		for index, value in context.default_feedback_buffer_bindings {
			if voidptr(value) == voidptr(buffer) { context.default_feedback_buffer_bindings.delete(index) }
		}
	}
	for target in [uniform_buffer, transform_feedback_buffer] {
		if value := context.bound_buffer_objects[target] {
			if voidptr(value) == voidptr(buffer) {
				context.bound_buffer_objects.delete(target)
				context.bound_buffers.delete(target)
			}
		}
	}
}

pub fn (mut context WebGLRenderingContext) get_indexed_parameter(target GLenum, index GLuint) WebGLParameterValue {
	if !context.require_webgl2() { return WebGLParameterValue{} }
	buffer_target := match target {
		uniform_buffer_binding, uniform_buffer_start, uniform_buffer_size { uniform_buffer }
		transform_feedback_buffer_binding, transform_feedback_buffer_start, transform_feedback_buffer_size { transform_feedback_buffer }
		else {
			context.set_error(invalid_enum)
			return WebGLParameterValue{}
		}
	}
	if index >= context.indexed_buffer_limit(buffer_target) {
		context.set_error(invalid_value)
		return WebGLParameterValue{}
	}
	if target in [uniform_buffer_binding, transform_feedback_buffer_binding] {
		buffer := if buffer_target == uniform_buffer {
			context.uniform_buffer_bindings[index] or { return WebGLParameterValue{} }
		} else if feedback := context.current_transform_feedback {
			feedback.buffer_bindings[index] or { return WebGLParameterValue{} }
		} else {
			context.default_feedback_buffer_bindings[index] or { return WebGLParameterValue{} }
		}
		return WebGLParameterValue{kind: .object, object: buffer.object.handle_, buffer: buffer}
	}
	return integer_parameter(C.vox_gl_indexed_parameter(target, index))
}
