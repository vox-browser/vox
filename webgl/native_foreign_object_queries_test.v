// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module webgl

fn test_is_object_queries_return_false_for_foreign_objects_without_an_error() {
	for version in [WebGLVersion.webgl1, .webgl2] {
		mut context := WebGLRenderingContext.new(version, WebGLContextAttributes{}, [])
		mut other := WebGLRenderingContext.new(version, WebGLContextAttributes{}, [])
		buffer := other.create_buffer()
		texture := other.create_texture()
		framebuffer_object := other.create_framebuffer()
		renderbuffer_object := other.create_renderbuffer()
		shader := other.create_shader(vertex_shader) or { panic('foreign shader') }
		program := other.create_program()
		assert !context.is_buffer(buffer)
		assert !context.is_texture(texture)
		assert !context.is_framebuffer(framebuffer_object)
		assert !context.is_renderbuffer(renderbuffer_object)
		assert !context.is_shader(shader)
		assert !context.is_program(program)
		assert context.get_error() == no_error
		if version == .webgl2 {
			assert !context.is_vertex_array(other.create_vertex_array())
			assert !context.is_query(other.create_query())
			assert !context.is_sampler(other.create_sampler())
			assert !context.is_transform_feedback(other.create_transform_feedback())
			assert context.get_error() == no_error
		}
		// Querying a foreign object must not replace or consume an earlier error.
		context.set_error(invalid_enum)
		assert !context.is_buffer(buffer)
		assert context.get_error() == invalid_enum
		assert context.get_error() == no_error
		context.delete_buffer(buffer)
		assert context.get_error() == invalid_operation
		assert other.get_error() == no_error
	}
}
