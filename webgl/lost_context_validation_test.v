// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module webgl

fn test_lost_context_ignores_validation_errors_after_its_single_loss_error() {
	for version in [WebGLVersion.webgl1, .webgl2] {
		mut context := WebGLRenderingContext.new(version, WebGLContextAttributes{}, [])
		mut other := WebGLRenderingContext.new(version, WebGLContextAttributes{}, [])
		foreign := other.create_program()
		context.lose_context_from_compositor_loss()
		context.set_error(invalid_enum)
		assert context.get_error() == context_lost_webgl
		assert context.get_error() == no_error
		// Both an invalid enum and a foreign owner fail before native dispatch.
		assert context.get_buffer_parameter(array_buffer, GLenum(0xbad)).kind == .none
		assert context.get_program_parameter(foreign, link_status).kind == .none
		context.set_error(invalid_value)
		assert context.get_error() == no_error
		assert other.get_error() == no_error
		context.request_context_restore()
		assert context.restore_context_after_compositor_reconnect()
		context.set_error(invalid_enum)
		assert context.get_error() == invalid_enum
		assert context.get_error() == no_error
	}
}
