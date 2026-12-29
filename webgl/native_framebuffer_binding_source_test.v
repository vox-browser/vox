// Copyright (c) 2026-present, the Ladybird developers.
// SPDX-License-Identifier: BSD-2-Clause
module webgl

fn framebuffer_source_native_int(pname GLenum) int {
	mut result := i32(0)
	C.vox_gl_int_parameter(pname, &result)
	return result
}

fn test_framebuffer_validates_target_before_changing_binding() {
	for version in [WebGLVersion.webgl1, .webgl2] {
		mut context := WebGLRenderingContext.new(version, WebGLContextAttributes{}, [])
		mut other := WebGLRenderingContext.new(version, WebGLContextAttributes{}, [])
		context.viewport(1, 2, 3, 4)
		other.viewport(9, 10, 11, 12)
		original := context.create_framebuffer()
		replacement := context.create_framebuffer()
		original_renderbuffer := context.create_renderbuffer()
		replacement_renderbuffer := context.create_renderbuffer()
		context.bind_framebuffer(framebuffer, original)
		context.bind_framebuffer(0xbad, replacement)
		assert context.get_parameter(framebuffer_binding).framebuffer? == original
		assert framebuffer_source_native_int(framebuffer_binding) == int(original.object.native_handle_)
		assert context.get_error() == invalid_enum
		context.bind_renderbuffer(renderbuffer, original_renderbuffer)
		context.bind_renderbuffer(0xbad, replacement_renderbuffer)
		assert context.get_parameter(renderbuffer_binding).renderbuffer? == replacement_renderbuffer
		assert framebuffer_source_native_int(renderbuffer_binding) == int(original_renderbuffer.object.native_handle_)
		assert context.get_error() == invalid_enum
		context.bind_framebuffer(0xbad, none)
		assert context.get_parameter(framebuffer_binding).framebuffer? == original
		assert framebuffer_source_native_int(framebuffer_binding) == int(original.object.native_handle_)
		assert context.get_error() == invalid_enum
		context.bind_renderbuffer(0xbad, none)
		assert context.get_parameter(renderbuffer_binding).kind == .none
		assert framebuffer_source_native_int(renderbuffer_binding) == int(original_renderbuffer.object.native_handle_)
		assert context.get_error() == invalid_enum
		foreign := other.create_framebuffer()
		context.bind_framebuffer(0xbad, foreign)
		mut selected := [i32(0), 0, 0, 0]!
		C.vox_gl_int_parameter(viewport, &selected[0])
		assert selected == [i32(1), 2, 3, 4]!
		assert context.get_error() == invalid_operation
		foreign_renderbuffer := other.create_renderbuffer()
		context.bind_renderbuffer(0xbad, foreign_renderbuffer)
		C.vox_gl_int_parameter(viewport, &selected[0])
		assert selected == [i32(1), 2, 3, 4]!
		assert context.get_error() == invalid_operation
		C.vox_gl_bind_buffer(0xbad, 0)
		context.bind_framebuffer(framebuffer, replacement)
		assert context.get_parameter(framebuffer_binding).framebuffer? == replacement
		assert framebuffer_source_native_int(framebuffer_binding) == int(replacement.object.native_handle_)
		assert context.get_error() == invalid_enum
		C.vox_gl_bind_buffer(0xbad, 0)
		context.bind_renderbuffer(renderbuffer, replacement_renderbuffer)
		assert context.get_parameter(renderbuffer_binding).renderbuffer? == replacement_renderbuffer
		assert framebuffer_source_native_int(renderbuffer_binding) == int(replacement_renderbuffer.object.native_handle_)
		assert context.get_error() == invalid_enum
		context.delete_framebuffer(replacement)
		assert context.bound_framebuffer_object == none
		assert context.get_parameter(framebuffer_binding).kind == .none
		other.native.make_current()
		context.delete_framebuffer(replacement)
		C.vox_gl_int_parameter(viewport, &selected[0])
		assert selected == [i32(1), 2, 3, 4]!
		assert context.get_error() == no_error
	}
}

fn test_read_and_draw_framebuffer_bindings_and_attachments_are_independent() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	drawing := context.create_framebuffer()
	reading := context.create_framebuffer()
	texture := context.create_texture()
	context.bind_texture(texture_2d, texture)
	context.bind_framebuffer(framebuffer, drawing)
	assert context.get_parameter(read_framebuffer_binding).framebuffer? == drawing
	context.bind_framebuffer(read_framebuffer, reading)
	assert context.get_parameter(framebuffer_binding).framebuffer? == drawing
	assert context.get_parameter(read_framebuffer_binding).framebuffer? == reading
	assert framebuffer_source_native_int(draw_framebuffer_binding) == int(drawing.object.native_handle_)
	assert framebuffer_source_native_int(read_framebuffer_binding) == int(reading.object.native_handle_)
	context.framebuffer_texture2d(read_framebuffer, color_attachment0, texture_2d, texture, 0)
	assert context.get_framebuffer_attachment_parameter(read_framebuffer, color_attachment0,
		framebuffer_attachment_object_name).texture? == texture
	assert context.get_framebuffer_attachment_parameter(draw_framebuffer, color_attachment0,
		framebuffer_attachment_object_type).integer == 0
	context.bind_framebuffer(draw_framebuffer, none)
	assert context.get_parameter(draw_framebuffer_binding).kind == .none
	assert context.get_parameter(read_framebuffer_binding).framebuffer? == reading
	assert context.get_error() == no_error
	context.framebuffer_texture2d(draw_framebuffer, color_attachment0, texture_2d, texture, 0)
	assert context.get_error() == invalid_operation
	context.bind_framebuffer(draw_framebuffer, drawing)
	context.delete_framebuffer(reading)
	assert context.get_parameter(framebuffer_binding).framebuffer? == drawing
	assert context.get_parameter(read_framebuffer_binding).kind == .none
	assert framebuffer_source_native_int(framebuffer_binding) == int(drawing.object.native_handle_)
	assert framebuffer_source_native_int(read_framebuffer_binding) == 0
	assert context.get_error() == no_error
}

fn test_webgl1_rejects_separate_framebuffer_bindings() {
	mut context := WebGLRenderingContext.new(.webgl1, WebGLContextAttributes{}, [])
	context.bind_framebuffer(read_framebuffer, none)
	assert context.get_error() == invalid_enum
	assert context.get_parameter(read_framebuffer_binding).kind == .none
	assert context.get_error() == invalid_enum
}
