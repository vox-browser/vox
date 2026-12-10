module layout

import cpuraster

// YouTube's search field inset shadow: the two 19 px pills offset by a pixel
// intersect, so it takes the general filter path.
fn youtube_search_inset_shadow(color u32) cpuraster.ShadowCommand {
	r := [f32(19), 19, 19, 19, 19, 19, 19, 19]!
	return cpuraster.ShadowCommand{
		kind:      1
		color:     color
		blur:      2
		transform: [f32(2), 0, 0, 2, -566, -18]!
		content:   cpuraster.ShadowRect{
			rect:  [f32(283), 9, 587, 38]!
			radii: r
		}
		outer:     cpuraster.ShadowRect{
			rect:  [f32(281), 7, 591, 44]!
			radii: r
		}
		inner:     cpuraster.ShadowRect{
			rect:  [f32(283), 10, 587, 38]!
			radii: r
		}
	}
}

fn test_repainted_box_shadows_reuse_their_raster() {
	portable_shadow_cache = []PortableShadowCacheSlot{}
	command := youtube_search_inset_shadow(0xffeeeeee)
	expected := cpuraster.rasterize_shadow(1174, 76, command)!
	first := rasterize_shadow_cached(1174, 76, command, true)!
	assert first == expected
	assert portable_shadow_cache.len == 1
	clock := portable_shadow_cache_clock
	second := rasterize_shadow_cached(1174, 76, command, true)!
	assert second == expected
	// A hit refreshes the slot without storing another raster.
	assert portable_shadow_cache.len == 1
	assert portable_shadow_cache_clock == clock + 1
	assert portable_shadow_cache[0].pixels.data == second.data

	// Any changed input is a different raster.
	darker := youtube_search_inset_shadow(0xff888888)
	changed := rasterize_shadow_cached(1174, 76, darker, true)!
	assert changed == cpuraster.rasterize_shadow(1174, 76, darker)!
	assert changed != expected
	assert portable_shadow_cache.len == 2
	moved := cpuraster.ShadowCommand{
		...command
		transform: [f32(2), 0, 0, 2, -565, -18]!
	}
	assert rasterize_shadow_cached(1174, 76, moved, true)! == cpuraster.rasterize_shadow(1174, 76, moved)!
	assert portable_shadow_cache.len == 3
}

fn test_shadow_cache_slots_are_reused_in_place() {
	portable_shadow_cache = []PortableShadowCacheSlot{}
	for index in 0 .. portable_shadow_cache_slots + 3 {
		command := youtube_search_inset_shadow(0xff000000 | u32(index))
		pixels := rasterize_shadow_cached(1174, 76, command, true)!
		assert pixels == cpuraster.rasterize_shadow(1174, 76, command)!
	}
	assert portable_shadow_cache.len == portable_shadow_cache_slots
	assert portable_shadow_cache.cap == portable_shadow_cache_slots
	for slot in portable_shadow_cache {
		assert slot.pixels.cap == portable_shadow_cache_pixel_bytes
		assert slot.key.cap == portable_shadow_cache_key_bytes
	}
	// The least recently used slots were replaced: the newest command hits.
	newest := youtube_search_inset_shadow(0xff000000 | u32(portable_shadow_cache_slots + 2))
	assert portable_shadow_cache_lookup(portable_shadow_cache_key(1174, 76, newest) or { panic('no key') },
		1174 * 76 * 4) != none
	oldest := youtube_search_inset_shadow(0xff000000)
	assert portable_shadow_cache_lookup(portable_shadow_cache_key(1174, 76, oldest) or { panic('no key') },
		1174 * 76 * 4) == none
}

fn test_text_shadows_and_uncached_requests_bypass_the_cache() {
	portable_shadow_cache = []PortableShadowCacheSlot{}
	command := youtube_search_inset_shadow(0xffeeeeee)
	rasterize_shadow_cached(1174, 76, command, false)!
	assert portable_shadow_cache.len == 0
	assert portable_shadow_cache_key(10, 10, cpuraster.ShadowCommand{ kind: 2 }) == none
}
