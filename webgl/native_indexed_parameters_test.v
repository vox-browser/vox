// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module webgl

fn test_indexed_uniform_queries_return_original_buffers_and_native_ranges() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	alignment := context.get_parameter(uniform_buffer_offset_alignment).integer
	assert alignment > 0
	buffer := context.create_buffer()
	context.bind_buffer(uniform_buffer, buffer)
	context.buffer_data_size(uniform_buffer, alignment * 4 + 64, 0x88e8)
	context.bind_buffer(uniform_buffer, none)
	context.bind_buffer_range(uniform_buffer, 1, buffer, alignment, 64)
	assert voidptr(context.get_parameter(uniform_buffer_binding).buffer?) == voidptr(buffer)
	context.bind_buffer(uniform_buffer, none)
	assert voidptr(context.get_indexed_parameter(uniform_buffer_binding, 1).buffer?) == voidptr(buffer)
	assert context.get_indexed_parameter(uniform_buffer_start, 1).integer == alignment
	assert context.get_indexed_parameter(uniform_buffer_size, 1).integer == 64
	assert context.get_indexed_parameter(uniform_buffer_binding, 0).kind == .none
	assert context.get_error() == no_error
	context.delete_buffer(buffer)
	assert context.get_indexed_parameter(uniform_buffer_binding, 1).kind == .none
	assert context.get_indexed_parameter(uniform_buffer_size, 1).integer == 0
	assert context.get_error() == no_error
}

fn test_indexed_feedback_queries_follow_the_selected_feedback_object() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	default_buffer := context.create_buffer()
	context.bind_buffer_base(transform_feedback_buffer, 0, default_buffer)
	assert voidptr(context.get_parameter(transform_feedback_buffer_binding).buffer?) == voidptr(default_buffer)
	assert voidptr(context.get_indexed_parameter(transform_feedback_buffer_binding, 0).buffer?) == voidptr(default_buffer)
	assert context.get_indexed_parameter(transform_feedback_buffer_size, 0).integer == 0
	feedback := context.create_transform_feedback()
	context.bind_transform_feedback(transform_feedback, feedback)
	assert context.get_parameter(transform_feedback_binding).object == feedback.object.handle_
	assert context.get_indexed_parameter(transform_feedback_buffer_binding, 0).kind == .none
	other_buffer := context.create_buffer()
	context.bind_buffer_base(transform_feedback_buffer, 0, other_buffer)
	context.bind_transform_feedback(transform_feedback, none)
	assert voidptr(context.get_indexed_parameter(transform_feedback_buffer_binding, 0).buffer?) == voidptr(default_buffer)
	// The inactive transform feedback object keeps its original wrapper alive.
	context.delete_buffer(other_buffer)
	context.bind_transform_feedback(transform_feedback, feedback)
	assert voidptr(context.get_indexed_parameter(transform_feedback_buffer_binding, 0).buffer?) == voidptr(other_buffer)
	context.delete_transform_feedback(feedback)
	assert context.get_parameter(transform_feedback_binding).kind == .none
	assert voidptr(context.get_indexed_parameter(transform_feedback_buffer_binding, 0).buffer?) == voidptr(default_buffer)
	context.delete_buffer(default_buffer)
	assert context.get_indexed_parameter(transform_feedback_buffer_binding, 0).kind == .none
	assert context.get_error() == no_error
}

fn test_indexed_queries_validate_targets_and_indices_and_rejected_ranges_keep_bindings() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	for target in [uniform_buffer, transform_feedback_buffer] {
		binding := if target == uniform_buffer { uniform_buffer_binding } else { transform_feedback_buffer_binding }
		limit := if target == uniform_buffer { max_uniform_buffer_bindings } else { max_transform_feedback_separate_attribs }
		count := GLuint(context.get_parameter(limit).integer)
		assert count > 0
		original := context.create_buffer()
		rejected := context.create_buffer()
		context.bind_buffer_base(target, 0, original)
		context.bind_buffer_range(target, 0, rejected, -1, 16)
		assert context.get_error() == invalid_value
		assert voidptr(context.get_indexed_parameter(binding, 0).buffer?) == voidptr(original)
		assert voidptr(context.get_parameter(binding).buffer?) == voidptr(original)
		context.bind_buffer_base(target, count, rejected)
		assert context.get_error() == invalid_value
		assert voidptr(context.get_parameter(binding).buffer?) == voidptr(original)
		assert context.get_indexed_parameter(binding, count).kind == .none
		assert context.get_error() == invalid_value
	}
	assert context.get_indexed_parameter(GLenum(0xbad), 0).kind == .none
	assert context.get_error() == invalid_enum
	assert context.get_error() == no_error
}

fn test_rejected_indexed_binds_do_not_classify_previously_unbound_buffers() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	buffer := context.create_buffer()
	context.bind_buffer_range(uniform_buffer, 0, buffer, -1, 16)
	assert context.get_error() == invalid_value
	assert buffer.target_ == none
	context.bind_buffer(element_array_buffer, buffer)
	assert context.get_error() == no_error
	context.bind_buffer_base(uniform_buffer, 0, buffer)
	assert context.get_error() == invalid_operation
	assert context.get_indexed_parameter(uniform_buffer_binding, 0).kind == .none
	context.bind_buffer_base(GLenum(0xbad), 0, buffer)
	assert context.get_error() == invalid_operation
	unbound := context.create_buffer()
	context.bind_buffer_base(GLenum(0xbad), 0, unbound)
	assert context.get_error() == invalid_enum
	assert unbound.target_ == none
	assert context.get_error() == no_error
}
