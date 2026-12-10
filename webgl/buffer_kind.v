// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module webgl

// WebGL distinguishes index data from all other buffer data. Both kinds may
// use the copy targets, but a copy between different kinds must be refused.
// Upstream: de1fd7b9135f8597db896dfa6bf0b399133a95ef.
enum BufferKind {
	element_array
	other_data
}

fn (buffer &WebGLBuffer) kind() ?BufferKind {
	target := buffer.target_ or { return none }
	return if target == element_array_buffer { BufferKind.element_array } else { BufferKind.other_data }
}

fn (buffer &WebGLBuffer) kind_allows_binding_to(target GLenum) bool {
	kind := buffer.kind() or { return true }
	return if kind == .element_array {
		target in [element_array_buffer, copy_read_buffer, copy_write_buffer]
	} else {
		target != element_array_buffer
	}
}

fn (context &WebGLRenderingContext) kind_of_buffer_at(target GLenum) ?BufferKind {
	return match target {
		element_array_buffer { BufferKind.element_array }
		copy_read_buffer, copy_write_buffer {
			buffer := context.bound_buffer_objects[target] or { return none }
			buffer.kind()
		}
		array_buffer, pixel_pack_buffer, pixel_unpack_buffer, transform_feedback_buffer, uniform_buffer { BufferKind.other_data }
		else { none }
	}
}
