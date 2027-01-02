@[has_globals]
module layout

import cpuraster
import math
import platform

// Box shadows whose geometry the exact rasterizer declines take the general
// filter path: a full-surface Gaussian blur of the source layer. YouTube's
// search field has such an inset shadow (two 19 px pill contours offset by a
// pixel intersect), and each repaint of the masthead rasterized the same
// 1174x76 surface again, about 180M instructions per paint. The result is a
// pure function of the device-space command, so repaints reuse it.
//
// Persistent allocations are not reclaimed under -prealloc, so the cache owns
// a fixed number of slots whose buffers are allocated once at their capacity
// and overwritten in place. Text shadows (with glyph runs) are not cached.
const portable_shadow_cache_slots = 4
const portable_shadow_cache_pixel_bytes = 1 << 20
const portable_shadow_cache_key_bytes = 2048

struct PortableShadowCacheSlot {
mut:
	key    []u8
	pixels []u8
	used   u64
}

__global portable_shadow_cache []PortableShadowCacheSlot
__global portable_shadow_cache_clock u64

fn portable_shadow_key_f32(mut key []u8, value f32) {
	portable_shadow_key_u32(mut key, math.f32_bits(value))
}

fn portable_shadow_key_u32(mut key []u8, bits u32) {
	key << u8(bits)
	key << u8(bits >> 8)
	key << u8(bits >> 16)
	key << u8(bits >> 24)
}

fn portable_shadow_key_rect(mut key []u8, shape cpuraster.ShadowRect) {
	for value in shape.rect {
		portable_shadow_key_f32(mut key, value)
	}
	for value in shape.radii {
		portable_shadow_key_f32(mut key, value)
	}
}

// The exact byte encoding of every input rasterize_shadow reads for a box
// shadow, or none for commands the cache does not cover.
fn portable_shadow_cache_key(width int, height int, command cpuraster.ShadowCommand) ?[]u8 {
	if command.kind !in [0, 1] {
		return none
	}
	mut key := []u8{cap: 256}
	portable_shadow_key_f32(mut key, f32(width))
	portable_shadow_key_f32(mut key, f32(height))
	key << u8(command.kind)
	portable_shadow_key_u32(mut key, command.color)
	portable_shadow_key_f32(mut key, command.blur)
	portable_shadow_key_f32(mut key, command.coverage_alpha)
	for value in command.transform {
		portable_shadow_key_f32(mut key, value)
	}
	portable_shadow_key_rect(mut key, command.content)
	portable_shadow_key_rect(mut key, command.outer)
	portable_shadow_key_rect(mut key, command.inner)
	portable_shadow_key_f32(mut key, f32(command.clips.len))
	for clip in command.clips {
		key << u8(if clip.is_path { 1 } else { 0 })
		key << u8(if clip.path.even_odd { 1 } else { 0 })
		portable_shadow_key_rect(mut key, clip.shape)
		for value in clip.transform {
			portable_shadow_key_f32(mut key, value)
		}
		portable_shadow_key_f32(mut key, f32(clip.path.segments.len))
		for value in clip.path.segments {
			portable_shadow_key_f32(mut key, value)
		}
		if key.len > portable_shadow_cache_key_bytes {
			return none
		}
	}
	if key.len > portable_shadow_cache_key_bytes {
		return none
	}
	return key
}

fn portable_shadow_cache_lookup(key []u8, pixel_bytes int) ?[]u8 {
	for index in 0 .. portable_shadow_cache.len {
		if portable_shadow_cache[index].pixels.len == pixel_bytes
			&& portable_shadow_cache[index].key == key {
			portable_shadow_cache_clock++
			portable_shadow_cache[index].used = portable_shadow_cache_clock
			return portable_shadow_cache[index].pixels
		}
	}
	return none
}

// Windows replays every shadow of a page through this cache, including shadows
// of large cards, and always uses a collector. Slots there own buffers of the
// raster's size, and the least recently used ones leave to stay in the budget.
const portable_shadow_cache_budget_bytes = 64 << 20

fn portable_shadow_cache_store_exact(key []u8, pixels []u8) {
	if pixels.len > portable_shadow_cache_budget_bytes / 4 { return }
	mut total := pixels.len
	for slot in portable_shadow_cache { total += slot.pixels.len }
	for total > portable_shadow_cache_budget_bytes {
		mut victim := 0
		for index in 1 .. portable_shadow_cache.len {
			if portable_shadow_cache[index].used < portable_shadow_cache[victim].used { victim = index }
		}
		total -= portable_shadow_cache[victim].pixels.len
		portable_shadow_cache.delete(victim)
	}
	portable_shadow_cache_clock++
	portable_shadow_cache << PortableShadowCacheSlot{
		key:    key
		pixels: pixels
		used:   portable_shadow_cache_clock
	}
}

fn portable_shadow_cache_store(key []u8, pixels []u8) {
	$if windows {
		portable_shadow_cache_store_exact(key, pixels)
		return
	}
	if pixels.len > portable_shadow_cache_pixel_bytes || key.len > portable_shadow_cache_key_bytes {
		return
	}
	if portable_shadow_cache.len < portable_shadow_cache_slots {
		persistent := platform.enter_persistent()
		if portable_shadow_cache.cap < portable_shadow_cache_slots {
			// Allocated once, so appending slots never moves the array.
			portable_shadow_cache = []PortableShadowCacheSlot{cap: portable_shadow_cache_slots}
		}
		portable_shadow_cache << PortableShadowCacheSlot{
			key:    []u8{cap: portable_shadow_cache_key_bytes}
			pixels: []u8{cap: portable_shadow_cache_pixel_bytes}
		}
		platform.leave_persistent(persistent)
	}
	mut victim := 0
	for index in 1 .. portable_shadow_cache.len {
		if portable_shadow_cache[index].used < portable_shadow_cache[victim].used {
			victim = index
		}
	}
	// Both buffers were allocated at their capacity: refilling them in place
	// never reallocates.
	portable_shadow_cache[victim].key.clear()
	portable_shadow_cache[victim].key << key
	portable_shadow_cache[victim].pixels.clear()
	portable_shadow_cache[victim].pixels << pixels
	portable_shadow_cache_clock++
	portable_shadow_cache[victim].used = portable_shadow_cache_clock
}

// rasterize_shadow through the cache, for the UI thread's shadow replay only.
// A hit returns the slot's own buffer,
// which stays valid until a later store replaces that slot; callers copy the
// pixels into their texture or image before rasterizing another shadow.
fn rasterize_shadow_cached(width int, height int, command cpuraster.ShadowCommand, cached bool) ![]u8 {
	if !cached {
		return cpuraster.rasterize_shadow(width, height, command)
	}
	key := portable_shadow_cache_key(width, height, command) or {
		return cpuraster.rasterize_shadow(width, height, command)
	}
	if pixels := portable_shadow_cache_lookup(key, width * height * 4) {
		return pixels
	}
	pixels := cpuraster.rasterize_shadow(width, height, command)!
	portable_shadow_cache_store(key, pixels)
	return pixels
}
