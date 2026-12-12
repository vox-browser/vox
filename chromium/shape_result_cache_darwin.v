@[has_globals]
module main

import hash
import os
import platform

// GPU-drawn document shapes (rounded rectangles, borders, shadows) are
// rendered on the GPU and read back into the Quartz document raster, one
// command buffer and wait per shape. YouTube repaints the same shapes over
// the same backdrop on many frames while it loads: those readbacks were
// about half of its main thread's waiting. The result is a pure function of
// the shape, its placement in the raster grid and the backdrop pixels, so
// identical draws reuse the previous result. Two independent hashes key an
// entry; a fixed table in malloc memory bounds its size.
// VOX_DISABLE_SHAPE_RESULT_CACHE=1 draws every shape on the GPU.
const disable_shape_result_cache = os.getenv('VOX_DISABLE_SHAPE_RESULT_CACHE') != ''
const shape_result_cache_diagnostics = os.getenv('VOX_SHAPE_RESULT_CACHE_DIAGNOSTICS') != ''
const shape_result_cache_slots = 1024
const shape_result_cache_entry_limit = 1024 * 1024
const shape_result_cache_byte_limit = 48 * 1024 * 1024

struct ShapeResultEntry {
mut:
	first  u64
	second u64
	result i32
	pixels &u8 = unsafe { nil }
	length int
}

struct ShapeResultKey {
	first  u64
	second u64
}

__global shape_result_cache_ = []ShapeResultEntry{}
__global shape_result_cache_bytes_ = 0
__global shape_result_cache_hits_ = 0
__global shape_result_cache_misses_ = 0

fn shape_result_key(pixels &u8, width i32, height i32, pitch i32, backdrop i32, first_x i32,
	first_y i32, shape &C.VoxGraphiteShape) ?ShapeResultKey {
	if disable_shape_result_cache || !platform.is_main_thread() { return none }
	length := int(pitch) * int(height)
	if length <= 0 || length > shape_result_cache_entry_limit { return none }
	// The clip-out pointer is replaced by the rectangles it names.
	mut copy := *shape
	copy.clip_outs = unsafe { nil }
	grid := document_geometry_grid
	mut parameters := [f64(width), height, pitch, backdrop, first_x, first_y, grid.width,
		grid.height, grid.columns, grid.rows, grid.origin_x, grid.origin_y,
		if grid.clips_negative_origin { 1 } else { 0 }, compositor_raster_phase[0],
		compositor_raster_phase[1], f64(shape.clip_out_count)]
	mut keys := [u64(0x9e3779b97f4a7c15), u64(0xc2b2ae3d27d4eb4f)]
	for index in 0 .. 2 {
		mut value := hash.wyhash_c(unsafe { &u8(&copy) }, u64(sizeof(C.VoxGraphiteShape)), keys[index])
		value = hash.wyhash_c(unsafe { &u8(parameters.data) }, u64(parameters.len * 8), value)
		if shape.clip_outs != unsafe { nil } && shape.clip_out_count > 0 {
			value = hash.wyhash_c(unsafe { &u8(shape.clip_outs) }, u64(shape.clip_out_count * 16), value)
		}
		if grid.cells.len > 0 {
			value = hash.wyhash_c(unsafe { &u8(grid.cells.data) }, u64(grid.cells.len * 4), value)
		}
		// An absent backdrop draws over zeroed pixels.
		if backdrop != 0 { value = hash.wyhash_c(pixels, u64(length), value) }
		keys[index] = value
	}
	parameters = []
	return ShapeResultKey{keys[0], keys[1]}
}

fn shape_result_cache_lookup(key ShapeResultKey, pixels &u8, length int) ?i32 {
	if shape_result_cache_.len == 0 { return none }
	entry := shape_result_cache_[int(key.first % u64(shape_result_cache_slots))]
	if entry.pixels == unsafe { nil } || entry.first != key.first || entry.second != key.second
		|| entry.length != length {
		shape_result_cache_misses_++
		return none
	}
	unsafe { vmemcpy(pixels, entry.pixels, length) }
	shape_result_cache_hits_++
	if shape_result_cache_diagnostics && (shape_result_cache_hits_ + shape_result_cache_misses_) % 200 == 0 {
		eprintln('VOX_SHAPE_RESULT_CACHE hits=${shape_result_cache_hits_} misses=${shape_result_cache_misses_} bytes=${shape_result_cache_bytes_}')
	}
	return entry.result
}

fn shape_result_cache_store(key ShapeResultKey, pixels &u8, length int, result i32) {
	if shape_result_cache_.len == 0 {
		persistent := platform.enter_persistent()
		shape_result_cache_ = []ShapeResultEntry{len: shape_result_cache_slots}
		platform.leave_persistent(persistent)
	}
	if shape_result_cache_bytes_ + length > shape_result_cache_byte_limit {
		for mut entry in shape_result_cache_ {
			if entry.pixels != unsafe { nil } { unsafe { C.free(entry.pixels) } }
			entry = ShapeResultEntry{}
		}
		shape_result_cache_bytes_ = 0
	}
	slot := int(key.first % u64(shape_result_cache_slots))
	previous := shape_result_cache_[slot]
	if previous.pixels != unsafe { nil } {
		unsafe { C.free(previous.pixels) }
		shape_result_cache_bytes_ -= previous.length
	}
	copy := unsafe { &u8(C.malloc(uint(length))) }
	if copy == unsafe { nil } {
		shape_result_cache_[slot] = ShapeResultEntry{}
		return
	}
	unsafe { vmemcpy(copy, pixels, length) }
	shape_result_cache_[slot] = ShapeResultEntry{
		first:  key.first
		second: key.second
		result: result
		pixels: copy
		length: length
	}
	shape_result_cache_bytes_ += length
}
