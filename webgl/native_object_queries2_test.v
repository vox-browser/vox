// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module webgl

fn test_webgl2_object_queries_distinguish_generated_names_and_deleted_objects() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	mut query := context.create_query()
	sampler := context.create_sampler()
	feedback := context.create_transform_feedback()
	assert !context.is_query(none)
	assert !context.is_sampler(none)
	assert !context.is_transform_feedback(none)
	assert !context.is_query(query)
	assert context.is_sampler(sampler)
	assert !context.is_transform_feedback(feedback)
	context.begin_query(any_samples_passed, mut query)
	assert context.is_query(query)
	context.end_query(any_samples_passed)
	context.bind_transform_feedback(transform_feedback, feedback)
	assert context.is_transform_feedback(feedback)
	context.delete_query(query)
	context.delete_sampler(sampler)
	context.delete_transform_feedback(feedback)
	assert !context.is_query(query)
	assert !context.is_sampler(sampler)
	assert !context.is_transform_feedback(feedback)
	assert context.get_error() == no_error
}

fn test_webgl2_object_queries_reject_foreign_owners_before_native_dispatch() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	mut other := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	query := other.create_query()
	sampler := other.create_sampler()
	feedback := other.create_transform_feedback()
	assert !context.is_query(query)
	assert context.get_error() == invalid_operation
	assert !context.is_sampler(sampler)
	assert context.get_error() == invalid_operation
	assert !context.is_transform_feedback(feedback)
	assert context.get_error() == invalid_operation
	assert other.get_error() == no_error
}

fn test_webgl2_object_queries_do_not_query_a_different_driver_after_context_loss() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	sampler := context.create_sampler()
	mut other := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	other_sampler := other.create_sampler()
	assert other.is_sampler(other_sampler)
	context.native.set_lost()
	other.native.make_current()
	assert !context.is_sampler(sampler)
	assert other.is_sampler(other_sampler)
	assert other.get_error() == no_error
}
