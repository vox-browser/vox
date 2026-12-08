module imageraster

// EXIF orientations map stored coordinates to the displayed RGBA image.
// The same mapping is used for JPEG metadata and AVIF irot/imir transforms.
pub fn orient_rgba(pixels []u8, width int, height int, pitch int, orientation int) ?Image {
	if width <= 0 || height <= 0 || pitch <= 0 || orientation < 1 || orientation > 8
		|| u64(pitch) < u64(width) * 4 || u64(pitch) * u64(height) > u64(pixels.len)
		|| u64(width) * u64(height) > 0x1fffffff {
		return none
	}
	if orientation == 1 && pitch == width * 4 {
		return Image{width: width, height: height, pixels: pixels}
	}
	out_width := if orientation >= 5 { height } else { width }
	out_height := if orientation >= 5 { width } else { height }
	mut output := []u8{len: out_width * out_height * 4}
	for y in 0 .. height {
		for x in 0 .. width {
			dx, dy := match orientation {
				2 { width - 1 - x, y }
				3 { width - 1 - x, height - 1 - y }
				4 { x, height - 1 - y }
				5 { y, x }
				6 { height - 1 - y, x }
				7 { height - 1 - y, width - 1 - x }
				8 { y, width - 1 - x }
				else { x, y }
			}
			from := y * pitch + x * 4
			to := (dy * out_width + dx) * 4
			for channel in 0 .. 4 { output[to + channel] = pixels[from + channel] }
		}
	}
	return Image{width: out_width, height: out_height, pixels: output}
}
