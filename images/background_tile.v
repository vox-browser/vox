module main

import gg

// Crops change continuously during a resize. Reuse a bounded set of buffers
// for native background draws instead of registering each size in gg.
struct SampledBackgroundTile {
mut:
	key    string
	pixels []u8
	image  gg.Image
}

// Retain only sizes, never image data or URLs from a temporary paint scope.
struct PngBackgroundChoice {
	resource  u64
	requested [2]int
	decoded   [2]int
mut:
	available [2]int
}

struct PngBackgroundHistory {
mut:
	choices [32]PngBackgroundChoice
	next    int
}

// A previously uploaded larger texture can serve a new, smaller request.
// Existing levels keep their first choice, even if a later source subset
// requires the original image to be available for subsequent levels.
fn (mut history PngBackgroundHistory) select_decode(resource u64, requested [2]int,
	required [2]int) [2]int {
	mut available := required
	for mut choice in history.choices {
		if choice.resource != resource { continue }
		if choice.requested == requested {
			if required[0] > choice.available[0] || required[1] > choice.available[1] {
				choice.available = required
			}
			return choice.decoded
		}
		if choice.available[0] >= available[0] && choice.available[1] >= available[1] {
			available = choice.available
		}
	}
	history.choices[history.next] = PngBackgroundChoice{resource, requested, available, available}
	history.next = (history.next + 1) % history.choices.len
	return available
}
