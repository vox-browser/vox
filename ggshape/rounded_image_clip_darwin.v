module ggshape

import cpuraster
import gg.canvas
import math

struct RoundedImageClipEntry {
mut:
	width  int
	height int
	radius f32
	mask   [4096]u8
}

struct RoundedImageClipCache {
mut:
	entries [16]RoundedImageClipEntry
	next    int
}

const rounded_image_clip_cache = &RoundedImageClipCache{}

// Produce top-down alpha coverage for a rounded image clip. Image sampling
// remains with the platform painter; the clip uses the document rasterizer.
pub fn rounded_image_clip_mask(width int, height int, radius f32) ?[]u8 {
	if width <= 0 || height <= 0 || width > 1024 || height > 1024 || !(radius > 0)
		|| math.is_inf(f64(radius), 0) || C.pthread_main_np() == 0 {
		return none
	}
	mut ctx := context() or { return none }
	mut target := ctx.new_surface(width: width, height: height) or { return none }
	defer { target.free() }
	target.clear(canvas.Color4f{})
	rect := canvas.Rect.xywh(0, 0, f32(width), f32(height))
	target.clip_rrect(canvas.RRect.rect_radii(rect, [canvas.Point{radius, radius},
		canvas.Point{radius, radius}, canvas.Point{radius, radius}, canvas.Point{radius, radius}]!), .intersect, true) or { return none }
	target.draw_rect(rect, canvas.Paint{ color: canvas.Color4f{1, 1, 1, 1}, anti_alias: false }) or { return none }
	mut rgba := []u8{len: width * height * 4}
	target.read_pixels(rgba.data, width * 4) or { return none }
	return cpuraster.copy_rgba_alpha(rgba)
}

@[export: 'vox_document_rounded_image_clip_mask']
fn document_rounded_image_clip_mask(pixels &u8, width i32, height i32, radius f32) i32 {
	if pixels == unsafe { nil } || width <= 0 || height <= 0 || C.pthread_main_np() == 0 {
		return 0
	}
	mut cache := unsafe { rounded_image_clip_cache }
	for i in 0 .. cache.entries.len {
		entry := &cache.entries[i]
		if entry.width == width && entry.height == height && entry.radius == radius {
			unsafe { vmemcpy(pixels, &entry.mask[0], entry.width * entry.height) }
			return 1
		}
	}
	mask := rounded_image_clip_mask(int(width), int(height), radius) or { return 0 }
	unsafe { vmemcpy(pixels, mask.data, mask.len) }
	// Overflow clips can replay once per descendant. Keep recently seen
	// sizes cacheable even after the first sixteen distinct clips, without
	// retaining any frame-scratch pointers or growing the persistent pool.
	if mask.len <= cache.entries[0].mask.len {
		mut entry := &cache.entries[cache.next]
		entry.width, entry.height, entry.radius = int(width), int(height), radius
		unsafe { vmemcpy(&entry.mask[0], mask.data, mask.len) }
		cache.next = (cache.next + 1) % cache.entries.len
	}
	return 1
}
