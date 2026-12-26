module main

import math
import painting

struct ChromiumBackgroundLocalOrigin {
	destination_x f32
	destination_y f32
	clip_x        f32
	clip_y        f32
	transform_e   f32
	transform_f   f32
}

// Blink records a background subset at a local origin, with its location on
// the canvas. Keeping large destination coordinates in the image rectangle
// instead changes the GPU's texture-coordinate rounding.
fn chromium_background_local_origin(destination painting.Rect, source painting.Rect,
	clip painting.Rect, matrix [6]f64, natural_width int, natural_height int,
	independent_raster bool) ChromiumBackgroundLocalOrigin {
	x := f32(destination.x)
	y := f32(destination.y)
	if !independent_raster || (source.x == 0 && source.y == 0 && source.width == f64(natural_width)
		&& source.height == f64(natural_height)) {
		return ChromiumBackgroundLocalOrigin{x, y, f32(clip.x), f32(clip.y), f32(matrix[4]), f32(matrix[5])}
	}
	return ChromiumBackgroundLocalOrigin{
		0, 0, f32(clip.x) - x, f32(clip.y) - y,
		f32(matrix[4]) + (f32(matrix[0]) * x + f32(matrix[2]) * y),
		f32(matrix[5]) + (f32(matrix[1]) * x + f32(matrix[3]) * y),
	}
}

// An independent picture snaps the tile and clip before its compositor
// translation. A shared picture snaps in the translated document grid.
fn chromium_background_snap_offset(matrix [6]f64, independent_raster bool) painting.Point {
	if independent_raster { return painting.Point{} }
	return painting.Point{matrix[4], matrix[5]}
}

// The destination already covers the image's antialiased edge. A second
// identical rectangular clip would multiply that coverage at a fractional
// compositor origin. Keep every pixel touched by the translated tile.
fn chromium_image_device_clip(destination painting.Rect, clip painting.Rect,
	matrix [6]f64, independent_raster bool, rounded bool) painting.Rect {
	if !independent_raster || destination != clip || rounded
		|| matrix[0] != 1 || matrix[1] != 0 || matrix[2] != 0 || matrix[3] != 1 {
		return clip
	}
	left := math.floor(clip.x + matrix[4]) - matrix[4]
	top := math.floor(clip.y + matrix[5]) - matrix[5]
	right := math.ceil(clip.right() + matrix[4]) - matrix[4]
	bottom := math.ceil(clip.bottom() + matrix[5]) - matrix[5]
	return painting.Rect{left, top, right - left, bottom - top}
}
