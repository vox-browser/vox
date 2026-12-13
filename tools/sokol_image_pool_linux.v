// Exercise stock GG without dev_build_env's shared image samplers.
module main

import gg
import sokol.gfx
import sokol.sapp

#include "@VMODROOT/native/include/native_sokol_image_pool.h"

fn check_image_pool(mut ctx gg.Context) {
	// Keep more than Sokol's default 64 samplers live at once, then recycle
	// the images as the portable renderer does between frames.
	for _ in 0 .. 2 {
		mut ids := []int{}
		for _ in 0 .. 84 {
			id := ctx.new_streaming_image(2, 2, 4, min_filter: .nearest, mag_filter: .nearest)
			image := ctx.get_cached_image_by_idx(id)
			assert gfx.query_image_state(image.simg) == .valid
			assert gfx.query_sampler_state(image.ssmp) == .valid
			ids << id
		}
		for id in ids {
			ctx.remove_cached_image_by_idx(id)
		}
	}
	sapp.quit()
}

fn main() {
	mut ctx := gg.new_context(width: 160, height: 100, frame_fn: check_image_pool)
	ctx.run()
	assert ctx.frame > 0
}
