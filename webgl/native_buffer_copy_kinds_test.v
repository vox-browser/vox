// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module webgl

fn test_element_buffers_accept_uploads_and_copies_through_both_copy_targets() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	source := context.create_buffer()
	destination := context.create_buffer()
	context.bind_buffer(element_array_buffer, source)
	context.bind_buffer(copy_write_buffer, source)
	context.buffer_data(copy_write_buffer, [u8(1), 2, 3, 4], 0x88e4)
	context.bind_buffer(copy_read_buffer, source)
	context.bind_buffer(element_array_buffer, destination)
	context.bind_buffer(copy_write_buffer, destination)
	context.buffer_data_size(copy_write_buffer, 4, 0x88e4)
	context.copy_buffer_sub_data(copy_read_buffer, copy_write_buffer, 1, 0, 3)
	mut bytes := []u8{len: 4}
	context.get_buffer_sub_data(element_array_buffer, 0, mut bytes, 0, 0)
	assert bytes == [u8(2), 3, 4, 0]
	assert context.get_error() == no_error
	assert source.kind()? == .element_array
	assert destination.kind()? == .element_array
}

fn test_copies_between_element_and_other_data_buffers_preserve_destination_bytes() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	indices := context.create_buffer()
	vertices := context.create_buffer()
	context.bind_buffer(element_array_buffer, indices)
	context.buffer_data(element_array_buffer, [u8(1), 2, 3, 4], 0x88e4)
	context.bind_buffer(array_buffer, vertices)
	context.buffer_data(array_buffer, [u8(5), 6, 7, 8], 0x88e4)
	context.bind_buffer(copy_read_buffer, indices)
	context.bind_buffer(copy_write_buffer, vertices)
	context.copy_buffer_sub_data(copy_read_buffer, copy_write_buffer, 0, 0, 4)
	assert context.get_error() == invalid_operation
	mut bytes := []u8{len: 4}
	context.get_buffer_sub_data(copy_write_buffer, 0, mut bytes, 0, 0)
	assert bytes == [u8(5), 6, 7, 8]
	context.bind_buffer(copy_read_buffer, vertices)
	context.bind_buffer(copy_write_buffer, indices)
	context.copy_buffer_sub_data(copy_read_buffer, copy_write_buffer, 0, 0, 4)
	assert context.get_error() == invalid_operation
	context.get_buffer_sub_data(copy_write_buffer, 0, mut bytes, 0, 0)
	assert bytes == [u8(1), 2, 3, 4]
	assert context.get_error() == no_error
}

fn test_first_copy_target_binding_classifies_other_data_only_in_webgl2() {
	for version in [WebGLVersion.webgl1, .webgl2] {
		mut context := WebGLRenderingContext.new(version, WebGLContextAttributes{}, [])
		buffer := context.create_buffer()
		context.bind_buffer(copy_write_buffer, buffer)
		if version == .webgl1 {
			assert context.get_error() == invalid_enum
			assert buffer.kind() == none
			context.bind_buffer(element_array_buffer, buffer)
			assert context.get_error() == no_error
		} else {
			assert context.get_error() == no_error
			assert buffer.kind()? == .other_data
			context.bind_buffer(element_array_buffer, buffer)
			assert context.get_error() == invalid_operation
		}
	}
}
