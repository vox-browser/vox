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
