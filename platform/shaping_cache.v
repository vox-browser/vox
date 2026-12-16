// Copyright (c) 2026, Ladybird contributors
//
// SPDX-License-Identifier: BSD-2-Clause

// Translation of LibGfx/Rust/src/text_layout.rs's shared shaping cache.
@[has_globals]
module platform

import math
import os

const linear_shaping_fonts = os.getenv('VOX_LINEAR_SHAPING_FONTS') == '1'
const shaping_slot_diagnostics = os.getenv('VOX_SHAPING_SLOT_DIAGNOSTICS') == '1'

const single_ascii_shape_cache_size = 128
const max_shape_cache_fonts = 64
const max_shaping_font_keys = 32
const max_shape_cache_texts_per_font = 16_384
const max_context_metrics_texts_per_font = 65_536
// Evictions cannot return memory to a bump arena, so bound its bytes as well
// as its entry counts: a store into a larger arena starts the cache over.
const max_shape_cache_storage_bytes = i64(64) * 1024 * 1024

struct ShapeParams {
	text_type           GlyphRunTextType
	letter_spacing_bits u32
	word_spacing_bits   u32
}

fn ShapeParams.new(text_type GlyphRunTextType, letter_spacing f32, word_spacing f32) ShapeParams {
	return ShapeParams{
		text_type: text_type
		letter_spacing_bits: math.f32_bits(letter_spacing)
		word_spacing_bits: math.f32_bits(word_spacing)
	}
}

fn (params ShapeParams) matches(other ShapeParams) bool {
	return params.text_type == other.text_type
		&& params.letter_spacing_bits == other.letter_spacing_bits
		&& params.word_spacing_bits == other.word_spacing_bits
}

// Glyphs in the cache are always relative to a zero baseline. The caller's
// Font supplies the retained lifetime and the requested baseline is applied to
// a fresh glyph vector after every lookup.
struct CachedShape {
	glyphs                []Glyph
	face                  GlyphRunFace
	trailing_whitespace   TrailingWhitespace
	safe_break_boundaries []int
	context_metrics_valid bool
	context_width         f32
	context_length        int
	parallel_prepared     bool
}

struct ShapeForParams {
	params ShapeParams
	shape  CachedShape
}

struct ShapesForText {
	text string
mut:
	last_used_tick u64
	shapes         []ShapeForParams
}

// Width-only probes of a line's text keep only its measurement. Retaining the
// glyphs and break index of every candidate line substring took ~200 MB on a
// 1,000-comment Hacker News thread, where few line texts repeat.
struct ContextMetricsForParams {
	params  ShapeParams
	valid   bool
	metrics ShapedTextContextMetrics
}

struct FontShapeCache {
	font_key string
mut:
	last_used_tick             u64
	single_ascii_common_shapes []CachedShape
	single_ascii_present       []bool
	shapes_by_text             []ShapesForText
	text_indices               map[string]int
	context_metrics            map[string][]ContextMetricsForParams
}

fn new_font_shape_cache(font_key string, tick u64) FontShapeCache {
	return FontShapeCache{
		font_key: font_key
		last_used_tick: tick
		single_ascii_common_shapes: []CachedShape{len: single_ascii_shape_cache_size}
		single_ascii_present: []bool{len: single_ascii_shape_cache_size}
	}
}

struct ShapingCache {
mut:
	fonts []FontShapeCache
	recent_font_index int
	recent_font_hits u64
	tick  u64
	storage &Arena = unsafe { nil }
}

fn (mut cache ShapingCache) font_index(font_key string) int {
	// Consecutive runs often share a font. Keep only a slot number, never
	// key bytes from the caller or a pointer into the resettable arena.
	// Deleting an older font can shift the slot to a different key.
	recent := cache.recent_font_index
	if !linear_shaping_fonts && recent > 0 && recent < cache.fonts.len
		&& cache.fonts[recent].font_key == font_key {
		if shaping_slot_diagnostics {
			cache.recent_font_hits++
			if cache.recent_font_hits % 1000 == 0 {
				eprintln('Vox shaping font slot hits=${cache.recent_font_hits}')
			}
		}
		return recent
	}
	for index, font_cache in cache.fonts {
		if font_cache.font_key == font_key {
			cache.recent_font_index = index
			return index
		}
	}
	return -1
}

fn (cache &ShapingCache) text_index(font_index int, text string) int {
	if index := cache.fonts[font_index].text_indices[text] {
		return index
	}
	return -1
}

fn single_ascii_cache_index(text string, params ShapeParams) int {
	if text.len == 1 && int(text[0]) < single_ascii_shape_cache_size
		&& params.text_type == .common && params.letter_spacing_bits & u32(0x7fff_ffff) == 0
		&& params.word_spacing_bits & u32(0x7fff_ffff) == 0 {
		return int(text[0])
	}
	return -1
}

// A cache lookup advances the global recency clock even on a miss, matching
// the Rust cache. CachedShape is returned by value but its glyph storage is
// never exposed for mutation; shaped_text_with_baseline() clones it.
fn (mut cache ShapingCache) lookup(font_key string, text string, params ShapeParams) ?CachedShape {
	cache.tick++
	font_index := cache.font_index(font_key)
	if font_index < 0 {
		return none
	}
	cache.fonts[font_index].last_used_tick = cache.tick

	ascii_index := single_ascii_cache_index(text, params)
	if ascii_index >= 0 {
		if cache.fonts[font_index].single_ascii_present[ascii_index] {
			return cache.fonts[font_index].single_ascii_common_shapes[ascii_index]
		}
		return none
	}

	text_index := cache.text_index(font_index, text)
	if text_index < 0 {
		return none
	}
	cache.fonts[font_index].shapes_by_text[text_index].last_used_tick = cache.tick
	for entry in cache.fonts[font_index].shapes_by_text[text_index].shapes {
		if entry.params.matches(params) {
			if entry.shape.parallel_prepared {
				eprintln('VOX_LAYOUT_ASCII_SHAPE_HIT')
			}
			return entry.shape
		}
	}
	return none
}

fn (mut cache ShapingCache) evict_least_recently_used_font() {
	platform_safe_break_cache_generation++
	if cache.fonts.len == 0 {
		return
	}
	mut least_recent_index := 0
	mut least_recent_tick := cache.fonts[0].last_used_tick
	for index in 1 .. cache.fonts.len {
		if cache.fonts[index].last_used_tick < least_recent_tick {
			least_recent_index = index
			least_recent_tick = cache.fonts[index].last_used_tick
		}
	}
	cache.fonts.delete(least_recent_index)
}

fn (mut cache ShapingCache) evict_least_recently_used_texts(font_index int) {
	platform_safe_break_cache_generation++
	mut ticks := []u64{cap: cache.fonts[font_index].shapes_by_text.len}
	for entry in cache.fonts[font_index].shapes_by_text {
		ticks << entry.last_used_tick
	}
	if ticks.len == 0 {
		return
	}
	ticks.sort(a < b)
	threshold := ticks[ticks.len / 2]
	mut retained := []ShapesForText{cap: ticks.len / 2}
	for entry in cache.fonts[font_index].shapes_by_text {
		if entry.last_used_tick > threshold {
			retained << entry
		}
	}
	cache.fonts[font_index].shapes_by_text = retained
	cache.fonts[font_index].text_indices.clear()
	for index, entry in cache.fonts[font_index].shapes_by_text {
		cache.fonts[font_index].text_indices[entry.text] = index
	}
}

fn clone_cached_shape(shape CachedShape) CachedShape {
	metrics := measure_cached_shape_context_metrics(shape)
	return CachedShape{
		glyphs:                shape.glyphs.clone()
		face:                  shape.face
		trailing_whitespace:   shape.trailing_whitespace
		safe_break_boundaries: cached_shape_safe_break_boundaries(shape)
		context_metrics_valid: metrics != none
		context_width:         if value := metrics { value.width } else { f32(0) }
		context_length:        if value := metrics { value.length_in_code_units } else { 0 }
		parallel_prepared:     shape.parallel_prepared
	}
}

fn (mut cache ShapingCache) store(font_key string, text string, params ShapeParams, shape CachedShape) {
	// The cache outlives any arena entered by the caller; store() copies the
	// shape and keys into it.
	cache.restart_if_storage_exceeds(max_shape_cache_storage_bytes)
	allocation_entry := if cache.storage != unsafe { nil } { cache.storage.enter() } else { enter_persistent() }
	defer {
		if cache.storage != unsafe { nil } { cache.storage.leave(allocation_entry) } else { leave_persistent(allocation_entry) }
	}
	font_index := cache.font_index_for_store(font_key)

	ascii_index := single_ascii_cache_index(text, params)
	if ascii_index >= 0 {
		cache.fonts[font_index].single_ascii_common_shapes[ascii_index] = clone_cached_shape(shape)
		cache.fonts[font_index].single_ascii_present[ascii_index] = true
		return
	}

	mut text_index := cache.text_index(font_index, text)
	if text_index < 0 {
		if cache.fonts[font_index].shapes_by_text.len >= max_shape_cache_texts_per_font {
			cache.evict_least_recently_used_texts(font_index)
		}
		cache.fonts[font_index].shapes_by_text << ShapesForText{
			text: text.clone()
			last_used_tick: cache.tick
		}
		text_index = cache.fonts[font_index].shapes_by_text.len - 1
		cache.fonts[font_index].text_indices[text] = text_index
	}
	cache.fonts[font_index].shapes_by_text[text_index].last_used_tick = cache.tick
	for entry in cache.fonts[font_index].shapes_by_text[text_index].shapes {
		if entry.params.matches(params) {
			return
		}
	}
	cache.fonts[font_index].shapes_by_text[text_index].shapes << ShapeForParams{
		params: params
		shape: clone_cached_shape(shape)
	}
}

// Call inside the cache's allocation scope.
fn (mut cache ShapingCache) font_index_for_store(font_key string) int {
	mut font_index := cache.font_index(font_key)
	if font_index < 0 {
		if cache.fonts.len >= max_shape_cache_fonts {
			cache.evict_least_recently_used_font()
		}
		cache.fonts << new_font_shape_cache(font_key.clone(), cache.tick)
		font_index = cache.fonts.len - 1
		cache.recent_font_index = font_index
	}
	cache.fonts[font_index].last_used_tick = cache.tick
	return font_index
}

// Lookups return views into the arena, used before the next store; retained
// SafeBreakWidthCache views are revalidated through the generation.
fn (mut cache ShapingCache) restart_if_storage_exceeds(limit i64) {
	$if prealloc {
		if cache.storage == unsafe { nil } || cache.storage.usage().used < limit {
			return
		}
		platform_safe_break_cache_generation++
		cache.fonts = []FontShapeCache{}
		cache.storage.reset()
		cache.storage.trim_empty_pages()
	}
}

fn (mut cache ShapingCache) lookup_context_metrics(font_key string, text string,
	params ShapeParams) ?ContextMetricsForParams {
	font_index := cache.font_index(font_key)
	if font_index < 0 {
		return none
	}
	entries := cache.fonts[font_index].context_metrics[text] or { return none }
	for entry in entries {
		if entry.params.matches(params) {
			return entry
		}
	}
	return none
}

fn (mut cache ShapingCache) store_context_metrics(font_key string, text string, params ShapeParams,
	metrics ?ShapedTextContextMetrics) {
	cache.restart_if_storage_exceeds(max_shape_cache_storage_bytes)
	allocation_entry := if cache.storage != unsafe { nil } { cache.storage.enter() } else { enter_persistent() }
	defer {
		if cache.storage != unsafe { nil } { cache.storage.leave(allocation_entry) } else { leave_persistent(allocation_entry) }
	}
	font_index := cache.font_index_for_store(font_key)
	entry := ContextMetricsForParams{
		params:  params
		valid:   metrics != none
		metrics: metrics or { ShapedTextContextMetrics{} }
	}
	if text in cache.fonts[font_index].context_metrics {
		cache.fonts[font_index].context_metrics[text] << entry
		return
	}
	if cache.fonts[font_index].context_metrics.len >= max_context_metrics_texts_per_font {
		cache.fonts[font_index].context_metrics.clear()
	}
	cache.fonts[font_index].context_metrics[text.clone()] = [entry]
}

// Retain complete keys together with the immutable inputs that produced them.
// Keep values rather than a Font address, since equivalent handles can be new.
struct ShapingFontKey {
	family          string
	source_path     string
	resolved_path   string
	weight          int
	italic          bool
	point_size_bits u32
	tracking_size_bits u32
	is_invisible    bool
	font_rendering_policy FontRenderingPolicy
	synthesize_ascii_caps bool
	font_synthesis_disabled u8
	requested_variations []FontVariationAxis
	key             string
}

__global (
	platform_safe_break_cache_generation u64
	platform_shaping_cache        &ShapingCache
	platform_shaping_cache_storage &Arena
	last_shaping_font_key         &ShapingFontKey
	recent_shaping_font_keys      [max_shaping_font_keys]&ShapingFontKey
	recent_shaping_font_key_count int
	next_shaping_font_key         int
)

fn shared_shaping_cache() &ShapingCache {
	if isnil(platform_shaping_cache) {
		persistent := enter_persistent()
		$if prealloc {
			if isnil(platform_shaping_cache_storage) {
				platform_shaping_cache_storage = new_arena('text shaping cache')
			}
		}
		platform_safe_break_cache_generation++
		platform_shaping_cache = &ShapingCache{ storage: platform_shaping_cache_storage }
		leave_persistent(persistent)
	}
	return platform_shaping_cache
}

// Returned glyph runs own their glyph storage. Static idle pages can discard
// the lookup copies; a later measurement or shape request refills the cache.
pub fn release_unused_text_shaping() {
	platform_safe_break_cache_generation++
	platform_shaping_cache = unsafe { nil }
	$if prealloc {
		if !isnil(platform_shaping_cache_storage) {
			platform_shaping_cache_storage.reset()
			platform_shaping_cache_storage.trim_empty_pages()
		}
	}
	release_unused_harfbuzz_fonts()
}

// Equivalent Font values select the same concrete face and may safely share
// a shape. Include the resolved face as well as the CSS identity so changes to
// font configuration cannot alias an older entry.
@[inline]
fn (entry &ShapingFontKey) matches(font &Font, point_size_bits u32) bool {
	return entry.weight == font.weight && entry.point_size_bits == point_size_bits
		&& entry.tracking_size_bits == math.f32_bits(font.tracking_size())
		&& entry.italic == font.italic
		&& entry.font_synthesis_disabled == font.font_synthesis_disabled
		&& entry.is_invisible == font.is_invisible && entry.family == font.family
		&& entry.font_rendering_policy == font.font_rendering_policy
		&& entry.synthesize_ascii_caps == font.synthesize_ascii_caps
		&& entry.source_path == font.source_path && entry.resolved_path == font.resolved_path_
		&& entry.requested_variations == font.requested_variations
}

// Keep the last key as the common fast path, and retain a bounded ring for
// layouts that alternate between a few concrete fonts. Entries use values,
// rather than Font addresses, so newly created equivalent handles can share.
fn shaping_cache_font_key(font &Font) string {
	previous := last_shaping_font_key
	if font.resolved_path_ != '' && !isnil(previous) && previous.family == font.family
		&& previous.source_path == font.source_path && previous.resolved_path == font.resolved_path_
		&& previous.weight == font.weight
		&& previous.italic == font.italic
		&& previous.font_synthesis_disabled == font.font_synthesis_disabled
		&& previous.point_size_bits == math.f32_bits(font.point_size)
		&& previous.tracking_size_bits == math.f32_bits(font.tracking_size())
		&& previous.is_invisible == font.is_invisible
		&& previous.font_rendering_policy == font.font_rendering_policy
		&& previous.synthesize_ascii_caps == font.synthesize_ascii_caps
		&& previous.requested_variations == font.requested_variations {
		return previous.key
	}
	return shaping_font_key_after_last_miss(font)
}

fn shaping_font_key_after_last_miss(font &Font) string {
	point_size_bits := math.f32_bits(font.point_size)
	tracking_size_bits := math.f32_bits(font.tracking_size())
	if font.resolved_path_ != '' {
		for index in 0 .. recent_shaping_font_key_count {
			mut entry := recent_shaping_font_keys[index]
			if entry.matches(font, point_size_bits) {
				last_shaping_font_key = entry
				return entry.key
			}
		}
	}
	// The key and its ring entry outlive any arena entered by the caller.
	persistent := enter_persistent()
	defer { leave_persistent(persistent) }
	resolved_path := font.font_path() or { '' }
	key := '${font.family.len}:${font.family}|${font.source_path.len}:${font.source_path}|${resolved_path.len}:${resolved_path}|${font.weight}|${font.face_index()}|${point_size_bits}|${font.is_invisible}|${font.font_rendering_policy}|${font.synthesize_ascii_caps}' + if font.italic { '|italic' } else { '' } + if font.requested_variations.len > 0 { '|${font.requested_variations}' } else { '' } + if font.font_synthesis_disabled != 0 { '|synthesis:${font.font_synthesis_disabled}' } else { '' } + if tracking_size_bits != point_size_bits { '|ptem:${tracking_size_bits}' } else { '' }
	// An unavailable explicit source can appear later. Its fallback path remains
	// unpinned, and must continue through the original resolution on each call.
	if font.resolved_path_ != '' {
		mut entry := &ShapingFontKey{
			family:          font.family.clone()
			source_path:     font.source_path.clone()
			resolved_path:   resolved_path.clone()
			weight:          font.weight
			italic:          font.italic
			font_synthesis_disabled: font.font_synthesis_disabled
			point_size_bits: point_size_bits
			tracking_size_bits: tracking_size_bits
			is_invisible:    font.is_invisible
			font_rendering_policy: font.font_rendering_policy
			synthesize_ascii_caps: font.synthesize_ascii_caps
			requested_variations: font.requested_variations.clone()
			key:             key
		}
		last_shaping_font_key = entry
		recent_shaping_font_keys[next_shaping_font_key] = entry
		next_shaping_font_key = (next_shaping_font_key + 1) % max_shaping_font_keys
		if recent_shaping_font_key_count < max_shaping_font_keys {
			recent_shaping_font_key_count++
		}
	}
	return key
}

fn cached_shape_from(shaped ShapedText) CachedShape {
	return CachedShape{
		// store() owns the retained copy. This view stays local and read-only.
		glyphs: shaped.glyph_run.glyphs()
		face: shaped.glyph_run.face()
		trailing_whitespace: shaped.trailing_whitespace
	}
}

fn shaped_text_with_baseline(shape CachedShape, baseline_start_x f32, font &Font, text_type GlyphRunTextType) ShapedText {
	mut glyphs := shape.glyphs.clone()
	if baseline_start_x != 0 {
		for mut glyph in glyphs {
			glyph.position.x += baseline_start_x
		}
	}
	return shaped_text_with_owned_shape(CachedShape{...shape, glyphs: glyphs}, font, text_type)
}

fn shaped_text_with_owned_shape(shape CachedShape, font &Font, text_type GlyphRunTextType) ShapedText {
	return ShapedText{
		glyph_run: glyph_run_with_owned_glyphs(font, text_type, shape.glyphs, shape.face)
		trailing_whitespace: shape.trailing_whitespace
	}
}

fn (mut cache ShapingCache) publish_ascii_shape_job(job ASCIIShapeJob, font_key string, text string,
	font &Font, params ShapeParams) CachedShape {
	shape := if job.glyph_count > 0 {
		CachedShape{
			glyphs: job.glyphs[..job.glyph_count]
			face: .document
			trailing_whitespace: job.trailing_whitespace
		}
	} else {
		advances := if job.advance_count > 0 { job.advances[..job.advance_count] } else { []f32{} }
		decode_harfbuzz_shape(job.buffer, job.face, job.hb_font, ascii_harfbuzz_decode_params(text, font),
			advances)
	}
	cache.store(font_key, text, params, CachedShape{
		...shape
		parallel_prepared: parallel_ascii_shape_diagnostics
	})
	return shape
}

fn (mut cache ShapingCache) shape_uncached_and_store(font_key string, text string, font &Font, params ShapeParams) ShapedText {
	shaped := shape_text_uncached(0, math.f32_from_bits(params.letter_spacing_bits),
		math.f32_from_bits(params.word_spacing_bits), text, font, params.text_type)
	cache.store(font_key, text, params, cached_shape_from(shaped))
	return shaped
}

fn shape_text_cached(baseline_start_x f32, letter_spacing f32, word_spacing f32, text string, font &Font, text_type GlyphRunTextType) ShapedText {
	font_key := shaping_cache_font_key(font)
	params := ShapeParams.new(text_type, letter_spacing, word_spacing)
	mut cache := shared_shaping_cache()
	if shape := cache.lookup(font_key, text, params) {
		return shaped_text_with_baseline(shape, baseline_start_x, font, text_type)
	}
	shaped := if job := take_ascii_shape_job(font_key, text, params) {
		shape := cache.publish_ascii_shape_job(job, font_key, text, font, params)
		if job.glyph_count > 0 {
			// The glyph vector belongs to the outer geometry scope. A returned
			// run must own its mutable glyphs in the current caller's scope.
			return shaped_text_with_baseline(shape, baseline_start_x, font, text_type)
		}
		shaped_text_with_owned_shape(shape, font, text_type)
	} else {
		cache.shape_uncached_and_store(font_key, text, font, params)
	}
	// The uncached run already owns its mutable glyph and playback storage.
	// store() cloned the cache's glyphs, so this run can go directly to its caller.
	if baseline_start_x == 0 {
		return shaped
	}
	mut run := shaped.glyph_run
	run.invalidate_replay_data()
	for mut glyph in run.glyphs_ {
		glyph.position.x += baseline_start_x
	}
	run.refresh_replay_data()
	return shaped
}

fn (mut cache ShapingCache) shape_metrics_cache_miss(font_key string, text string,
	font &Font, params ShapeParams) CachedShape {
	if job := take_ascii_shape_job(font_key, text, params) {
		return cache.publish_ascii_shape_job(job, font_key, text, font, params)
	}
	return cached_shape_from(cache.shape_uncached_and_store(font_key, text, font, params))
}

pub struct ShapedTextContextMetrics {
pub:
	width                f32
	length_in_code_units int
	face                 GlyphRunFace
}

// Cached glyphs are immutable. Retain the exact local f64 measurement once
// when cloning into cache storage, including its original cluster handling.
fn cached_shape_context_metrics(shape CachedShape) ?ShapedTextContextMetrics {
	if shape.context_metrics_valid {
		return ShapedTextContextMetrics{
			width: shape.context_width
			length_in_code_units: shape.context_length
			face: shape.face
		}
	}
	return measure_cached_shape_context_metrics(shape)
}

fn measure_cached_shape_context_metrics(shape CachedShape) ?ShapedTextContextMetrics {
	mut length := 0
	for glyph in shape.glyphs {
		length += glyph.length_in_code_units
	}
	// Match a complete context slice, including zero-length cluster glyphs
	// before its first code unit and after its last code unit.
	mut offset := 0
	mut first := -1
	mut end := shape.glyphs.len
	for index, glyph in shape.glyphs {
		if offset == 0 { first = index }
		if offset == length { end = index; break }
		offset += glyph.length_in_code_units
	}
	if first < 0 || end <= first { return none }
	mut advance := f64(0)
	for index in first .. end {
		advance += f64(shape.glyphs[index].advance)
	}
	next_offset := if end < shape.glyphs.len { f64(shape.glyphs[end].offset_x) } else { f64(0) }
	return ShapedTextContextMetrics{
		width: f32(advance + next_offset - f64(shape.glyphs[first].offset_x))
		length_in_code_units: length
		face: shape.face
	}
}

// Line fitting needs the context's advance and cluster coverage, without a
// mutable glyph run, native playback buffers, or painted bounds. Share the
// ordinary shaping cache and its recency/lifetime rules in both paths.
pub fn shaped_text_context_metrics(letter_spacing f32, word_spacing f32, text string,
	font &Font, text_type GlyphRunTextType) ?ShapedTextContextMetrics {
	font_key := shaping_cache_font_key(font)
	params := ShapeParams.new(text_type, letter_spacing, word_spacing)
	mut cache := shared_shaping_cache()
	if shape := cache.lookup(font_key, text, params) {
		return cached_shape_context_metrics(shape)
	}
	if entry := cache.lookup_context_metrics(font_key, text, params) {
		if entry.valid {
			return entry.metrics
		}
		return none
	}
	scratch := begin_thread_scratch('context-width text shaping')
	defer { scratch.finish() }
	if job := take_ascii_shape_job(font_key, text, params) {
		return cached_shape_context_metrics(cache.publish_ascii_shape_job(job, font_key, text, font,
			params))
	}
	shaped := shape_text_uncached(0, letter_spacing, word_spacing, text, font, params.text_type)
	metrics := measure_cached_shape_context_metrics(cached_shape_from(shaped))
	cache.store_context_metrics(font_key, text, params, metrics)
	return metrics
}

// Width-only callers share the exact cache used by full glyph-run callers.
pub fn shaped_text_width(letter_spacing f32, word_spacing f32, text string, font &Font, text_type GlyphRunTextType) f32 {
	font_key := shaping_cache_font_key(font)
	params := ShapeParams.new(text_type, letter_spacing, word_spacing)
	mut cache := shared_shaping_cache()
	if shape := cache.lookup(font_key, text, params) {
		return cached_shape_width(shape)
	}
	// Only the scalar width escapes. store() owns the cache's independent snapshot.
	scratch := begin_thread_scratch('width-only text shaping')
	defer { scratch.finish() }
	return cached_shape_width(cache.shape_metrics_cache_miss(font_key, text, font, params))
}

fn cached_shape_width(shape CachedShape) f32 {
	mut width := f32(0)
	for glyph in shape.glyphs {
		width += glyph.advance
	}
	return width
}
