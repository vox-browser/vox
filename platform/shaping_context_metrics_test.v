module platform

fn test_context_metrics_keep_exact_sums_origins_and_cluster_boundaries() {
	shape := CachedShape{
		glyphs: [
			Glyph{ advance: 999, offset_x: 8, length_in_code_units: 0 },
			Glyph{ advance: 16_777_216, offset_x: 0.25, length_in_code_units: 1 },
			Glyph{ advance: 1, length_in_code_units: 2 },
			Glyph{ advance: -16_777_216, length_in_code_units: 1 },
			Glyph{ advance: 0.125, length_in_code_units: 1 },
			Glyph{ advance: 777, offset_x: 0.5, length_in_code_units: 0 },
		]
		face:   .document
	}
	metrics := cached_shape_context_metrics(shape) or { panic('missing metrics') }
	assert metrics.width == 1.375
	assert metrics.length_in_code_units == 5
	assert metrics.face == .document
	assert cached_shape_context_metrics(CachedShape{}) == none
	assert cached_shape_context_metrics(CachedShape{ glyphs: [Glyph{ advance: 12, length_in_code_units: 0 }] }) == none
}

fn test_context_metrics_match_cold_and_warm_shapes_without_exposing_cached_glyphs() {
	font := &Font{ family: 'SerenitySans', point_size: 13.25, font_rendering_policy: .chromium }
	for kind in [GlyphRunTextType.common, .ltr, .rtl] {
		for spacing in [f32(0), -0.75, 2.25] {
			for text in ['AV word', 'a\u0301', 'Тест Т', '文😀', 'مرحبا'] {
				platform_shaping_cache = &ShapingCache{}
				cold := shaped_text_context_metrics(spacing, 1.25, text, font, kind) or { panic('cold metrics missing') }
				full := shape_text_with_spacing(0, spacing, 1.25, text, font, kind)
				expected := cached_shape_context_metrics(cached_shape_from(full)) or { panic('full metrics missing') }
				assert cold == expected
				mut covered := 0
				for glyph in full.glyph_run.glyphs_ {
					covered += glyph.length_in_code_units
				}
				assert cold.length_in_code_units == covered
				mut changed := full.glyph_run
				changed.glyphs_[0].advance = 999
				changed.glyphs_[0].offset_x = 999
				assert shaped_text_context_metrics(spacing, 1.25, text, font, kind) or { panic('warm metrics missing') } == expected
			}
		}
	}
}

// Width probes of line substrings keep only their measurement; retaining each
// probe's glyphs and break index made the cache grow with the document's text.
fn test_context_metrics_retain_measurements_without_glyphs() {
	font := &Font{ family: 'SerenitySans', point_size: 16 }
	mut cache := &ShapingCache{}
	platform_shaping_cache = cache
	for text in ['A', 'word', 'A', 'word', 'other', 'word'] {
		for kind in [GlyphRunTextType.common, .ltr, .rtl] {
			for spacing in [f32(0), 0.25] {
				_ = shaped_text_context_metrics(spacing, 1, text, font, kind) or { panic('metrics missing') }
			}
		}
	}
	assert cache.fonts.len == 1
	assert cache.fonts[0].shapes_by_text.len == 0
	assert cache.fonts[0].context_metrics.len == 3
	for _, entries in cache.fonts[0].context_metrics {
		assert entries.len == 6
	}
	// A full shape fills the glyph cache; later probes measure the same context.
	full := shape_text_with_spacing(0, 0.25, 1, 'word', font, .ltr)
	expected := cached_shape_context_metrics(cached_shape_from(full)) or { panic('full metrics missing') }
	assert shaped_text_context_metrics(0.25, 1, 'word', font, .ltr) or { panic('warm metrics missing') } == expected
	assert cache.fonts[0].shapes_by_text.len == 1
}

fn test_shaping_cache_restarts_when_its_storage_exceeds_the_byte_budget() {
	$if prealloc {
		release_unused_text_shaping()
		font := &Font{ family: 'sans-serif', point_size: 16 }
		text := 'Evicted entries cannot return arena memory'
		first := shape_text_cached(0, 0, 0, text, font, .ltr)
		mut cache := shared_shaping_cache()
		assert cache.storage.usage().used > 0
		generation := platform_safe_break_cache_generation
		cache.restart_if_storage_exceeds(max_shape_cache_storage_bytes)
		assert cache.fonts.len == 1
		cache.restart_if_storage_exceeds(1)
		assert cache.fonts.len == 0
		assert cache.storage.usage().used == 0
		assert platform_safe_break_cache_generation != generation
		again := shape_text_cached(0, 0, 0, text, font, .ltr)
		assert again.glyph_run.glyphs() == first.glyph_run.glyphs()
		assert cache.fonts.len == 1
		release_unused_text_shaping()
	}
}

fn test_context_metrics_cache_survives_the_callers_retired_scratch_storage() {
	font := &Font{ family: 'SerenitySans', point_size: 16 }
	platform_shaping_cache = &ShapingCache{}
	scratch := begin_thread_scratch('context metrics caller')
	text := 'AV Y with combining a\u0301'.clone()
	metrics := shaped_text_context_metrics(0.25, 1, text, font, .ltr) or { panic('cold metrics missing') }
	scratch.finish()
	assert shaped_text_context_metrics(0.25, 1, 'AV Y with combining a\u0301', font, .ltr) or { panic('retained metrics missing') } == metrics
	full := shape_text_with_spacing(0, 0.25, 1, 'AV Y with combining a\u0301', font, .ltr)
	assert cached_shape_context_metrics(cached_shape_from(full)) or { panic('full metrics missing') } == metrics
}
