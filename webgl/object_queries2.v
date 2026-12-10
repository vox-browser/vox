// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module webgl

// WebGL2 object queries use the driver state: a generated query or transform
// feedback name does not become an object until it is first used or bound.
// Upstream: 3c9ce46772ce33835c1f08cbfda7f033d03d7145.
fn (mut context WebGLRenderingContext) is_webgl2_object(object &WebGLObject, kind int) bool {
	if !context.require_webgl2() {
		return false
	}
	context.object_handle_for_query(object) or { return false }
	context.native.make_current()
	if !context.native.current_ {
		return false
	}
	return C.vox_gl_is_object(kind, object.native_handle_) == 1
}

pub fn (mut context WebGLRenderingContext) is_query(query ?&WebGLQuery) bool {
	value := query or { return false }
	return context.is_webgl2_object(&value.object, 4)
}

pub fn (mut context WebGLRenderingContext) is_sampler(sampler ?&WebGLSampler) bool {
	value := sampler or { return false }
	return context.is_webgl2_object(&value.object, 5)
}

pub fn (mut context WebGLRenderingContext) is_transform_feedback(feedback ?&WebGLTransformFeedback) bool {
	value := feedback or { return false }
	return context.is_webgl2_object(&value.object, 8)
}
