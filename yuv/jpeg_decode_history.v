module yuv

import imageraster
import hash

// Chromium reuses the first decode for an image at a given mip level
// across draws, even when a later crop would select different planes.
// Keep a fixed-size key and decision. The sampled tile cache still checks the bytes.
struct JpegDecodeChoice {
	generation    int
	resource      u64
	width         int
	height        int
	decode_width  int
	decode_height int
	original      bool
}

pub struct JpegDecodeHistory {
mut:
	choices [32]JpegDecodeChoice
	next    int
}

pub fn (mut history JpegDecodeHistory) select_decode(generation int, url string, width int, height int,
	target_width f64, target_height f64, subset bool) bool {
	if url.len == 0 { return subset }
	dw, dh := imageraster.decode_size(width, height, target_width, target_height) or { return subset }
	resource := hash.sum64_string(url, 0)
	for choice in history.choices {
		if choice.generation == generation && choice.width == width && choice.height == height
			&& choice.decode_width == dw && choice.decode_height == dh && choice.resource == resource {
			return choice.original
		}
	}
	history.choices[history.next] = JpegDecodeChoice{generation, resource, width, height, dw, dh, subset}
	history.next = (history.next + 1) % history.choices.len
	return subset
}
