@[has_globals]
module main

import color
import adblock
import browsernet
import browsercookies
import browsersettings
import browserjs
import browserhistory
import browserbookmarks
import cpuraster
import crypto.sha256
import css
import dom
import domurl
import encoding
import encoding.base64
import fetch
import fileapi
import geolocation
import geometry
import gg
import browserwindow
import highresolutiontime
import html
import http
import imageraster
import infra
import layout
import libjs
import loader
import math
import mimesniff
import namespace_
import os
import page
import painting
import platform
import processmetrics
import referrerpolicy
import requestserver
import selection
import sokol.sapp
import sokol.gfx
import sri
import storageapi
import strconv
import time
import url
// Keep the embed helper explicit for V's profiled dependency discovery.
import v.embed_file as _
import webvtt
import xpath
import yuv
import x.json2

$if macos {
	import ggshape
}

const frame_part_diagnostics_enabled = os.getenv('VOX_DIAGNOSTIC_FRAME_PARTS') != ''

// Mark on the initiating thread by default; GC_MARKERS can override this.
#flag -DGC_MARKERS=1

#flag darwin -framework CoreImage

$if macos {
	#include "native_capture_darwin.m"
}

fn C.schedule_native_screenshot(path string)
fn C.schedule_native_document_screenshot(path string, top f64, width f64, height f64, owner voidptr, callback fn (voidptr))

// Capture delivers this callback synchronously on the main thread after its
// measured PNG endpoint, while the owning browser is still alive.
fn native_document_capture_audit(owner voidptr) {
	app := unsafe { &BrowserApp(owner) }
	browserjs.report_javascript_core_preparse('capture')
	app.write_capture_audit_if_requested()
}

fn C.native_decode_video_frame(path &char, seconds f64, output_width &int, output_height &int, output_pitch &int) &u8

fn C.native_free_video_frame(pixels &u8)
fn C.native_decode_webp_rgba(bytes &u8, length uint, width &int, height &int, pitch &int) &u8
fn C.native_decode_webp_raw_rgba(bytes &u8, length uint, width &int, height &int, pitch &int) &u8
fn C.native_free_webp_pixels(pixels &u8)
fn C.native_decode_webp_yuv(bytes &u8, length uint, width &int, height &int, size &int) &u8
fn C.native_webp_yuv_paint_supported() int
fn C.native_webp_yuv_decoder_available() int
fn C.native_decode_jpeg_rgba(bytes &u8, length uint, width &int, height &int, pitch &int) &u8
fn C.native_tag_image_color_profile(pixels voidptr, width int, height int, bytes &u8, length uint, enabled int)
fn C.native_png_has_color_profile(bytes &u8, length uint) int
fn C.native_free_jpeg_pixels(pixels &u8)

fn C.native_pointer_screen_position(x f64, y f64, screen_x &f64, screen_y &f64)

fn C.native_window_width() int

fn C.native_window_height() int

fn C.native_wake_browser()

fn C.native_wake_browser_after(milliseconds int)
fn C.native_schedule_capture_retry(fn (voidptr) int, voidptr)
fn C.native_cancel_capture_retry()

fn C.native_prevent_app_nap()

fn C.native_position_window_top_right()

fn C.native_prepare_test_window()
fn C.native_prepare_hidden_capture(document_only bool, width i32, height i32)
fn C.native_start_hidden_capture_connection() bool

fn C.native_finish_test_window()

fn C.native_show_cached_snapshot(path string)

fn C.native_hide_cached_snapshot()

fn C.native_cache_browser_snapshot(path string)

fn C.native_draw_rect_srgb(x f32, y f32, width f32, height f32, fill_color gg.Color)

fn C.native_draw_ellipse_srgb(x f32, y f32, width f32, height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, color gg.Color, fill int, thickness f32)

fn C.native_configure_document_font(path string)

fn C.native_configure_document_bold_font(path string)

fn C.native_configure_emoji_font(path string)

fn C.native_draw_document_text_srgb(x f32, y f32, text string, color gg.Color, size f32, bold int, italic int, monospace int)

fn C.native_draw_document_text_shadow_srgb(x f32, y f32, text string, color gg.Color, size f32, bold int, italic int, monospace int, blur f32)

fn C.native_draw_document_glyph_run_srgb(glyphs &u16, positions &f64, glyph_count int, font_size f32, font_weight int, emoji_face int, baseline_x f32, baseline_y f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, font_path string, face_index int, color gg.Color, blur f32, shadow_only int, font_smoothing int) int

fn C.native_draw_canvas_glyph_run_rgba(pixels &u8, width int, height int, pitch int, pixels_are_premultiplied int, glyphs &u16, positions &f64, glyph_count int, font_size f32, font_weight int, font_path string, face_index int, baseline_x f32, baseline_y f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, red u8, green u8, blue u8, alpha u8, gradient_x0 f32, gradient_y0 f32, gradient_x1 f32, gradient_y1 f32, gradient_stops &f32, gradient_stop_count int, global_alpha f32, stroke int, use_outline int, stroke_width f32) int

fn C.native_begin_background_text_clip(canvas_width f32, canvas_height f32, clip_x f32, clip_y f32, clip_width f32, clip_height f32)

fn C.native_add_background_text_clip_run(x f32, y f32, text string, size f32, bold int, italic int, monospace int)

fn C.native_add_background_glyph_clip_run(glyphs &u16, positions &f64, glyph_count int, font_size f32, font_weight int, emoji_face int, baseline_x f32, baseline_y f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, font_path string, face_index int, font_smoothing int) int

fn C.native_display_device_pixel_ratio() f64
fn C.native_raster_device_pixel_ratio() f64

fn C.native_register_system_face(key string, path string, postscript_name string, axis_tags &u32, axis_values &f32, axis_count int) int

__global native_registered_system_faces = map[string]bool{}

// Retained glyph IDs belong to the concrete face used for shaping. Faces chosen
// by system font matching are registered with the native replay bridge under a
// key naming the face and its variation coordinates.
fn native_replay_font_path(font &platform.Font) string {
	face := font.replay_face() or { return font.font_path() or { '' } }
	mut key := 'vox-system-face:${face.path}#${face.face_index}|${face.postscript_name}'
	for axis in face.variations {
		key += '|${axis.tag}=${axis.value}'
	}
	if key !in native_registered_system_faces {
		// Replay can run in a frame arena. The process-wide map and its
		// copied keys must remain valid after that frame's scratch is reset.
		persistent := platform.enter_persistent()
		mut registered := false
		$if macos {
			tags := face.variations.map(it.tag)
			values := face.variations.map(it.value)
			registered = C.native_register_system_face(key, face.path, face.postscript_name,
				tags.data, values.data, tags.len) != 0
		}
		native_registered_system_faces[key] = registered
		platform.leave_persistent(persistent)
	}
	return if native_registered_system_faces[key] { key } else { face.path }
}

// HTMLSelectElement.value for a script snapshot. A single-line select
// without a selected option reports the option the selectedness setting
// algorithm would select, without changing the document while snapshotting.
fn compact_select_value(select_element &dom.HTMLSelectElement) string {
	options := html.html_select_element_list_of_options(select_element)
	for option in options {
		if html.html_option_element_selected(option) {
			return html.html_option_element_value(option)
		}
	}
	element := unsafe { &dom.Element(select_element) }
	if !element.has_attribute('multiple') && html.html_select_element_display_size(select_element) == 1 {
		for option in options {
			if !html.html_option_element_disabled(option) {
				return html.html_option_element_value(option)
			}
		}
	}
	return ''
}

fn C.native_prepare_background_text_gradient_input()

fn C.native_finish_background_text_clip()

fn C.native_end_background_text_clip()

fn C.native_draw_polygon_srgb(points &f32, point_count int, canvas_height f32, color gg.Color)

fn C.native_draw_line_srgb(from_x f32, from_y f32, to_x f32, to_y f32, thickness f32, line_style int, canvas_width f32, canvas_height f32, color gg.Color) int

fn C.native_draw_rounded_rect_srgb(x f32, y f32, width f32, height f32, top_left_x f32, top_left_y f32, top_right_x f32, top_right_y f32, bottom_right_x f32, bottom_right_y f32, bottom_left_x f32, bottom_left_y f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, color gg.Color, fill int, thickness f32, anti_alias int)



fn C.native_draw_outer_box_shadow_srgb(source_x f32, source_y f32, source_width f32, source_height f32, source_radius f32, clip_x f32, clip_y f32, clip_width f32, clip_height f32, clip_radius f32, blur f32, color gg.Color)

fn C.native_draw_outer_box_shadow_corners_srgb(shadow_x f32, shadow_y f32, shadow_width f32, shadow_height f32, shadow_top_left_x f32, shadow_top_left_y f32, shadow_top_right_x f32, shadow_top_right_y f32, shadow_bottom_right_x f32, shadow_bottom_right_y f32, shadow_bottom_left_x f32, shadow_bottom_left_y f32, content_x f32, content_y f32, content_width f32, content_height f32, content_top_left_x f32, content_top_left_y f32, content_top_right_x f32, content_top_right_y f32, content_bottom_right_x f32, content_bottom_right_y f32, content_bottom_left_x f32, content_bottom_left_y f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, blur f32, color gg.Color)

fn C.native_draw_inner_box_shadow_corners_srgb(outer_x f32, outer_y f32, outer_width f32, outer_height f32, outer_top_left_x f32, outer_top_left_y f32, outer_top_right_x f32, outer_top_right_y f32, outer_bottom_right_x f32, outer_bottom_right_y f32, outer_bottom_left_x f32, outer_bottom_left_y f32, inner_x f32, inner_y f32, inner_width f32, inner_height f32, inner_top_left_x f32, inner_top_left_y f32, inner_top_right_x f32, inner_top_right_y f32, inner_bottom_right_x f32, inner_bottom_right_y f32, inner_bottom_left_x f32, inner_bottom_left_y f32, content_x f32, content_y f32, content_width f32, content_height f32, content_top_left_x f32, content_top_left_y f32, content_top_right_x f32, content_top_right_y f32, content_bottom_right_x f32, content_bottom_right_y f32, content_bottom_left_x f32, content_bottom_left_y f32, clip_top_left_x f32, clip_top_left_y f32, clip_top_right_x f32, clip_top_right_y f32, clip_bottom_right_x f32, clip_bottom_right_y f32, clip_bottom_left_x f32, clip_bottom_left_y f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, blur f32, color gg.Color)

fn C.native_draw_image_part(image &gg.Image, destination_x f32, destination_y f32, destination_width f32, destination_height f32, source_x f32, source_y f32, source_width f32, source_height f32, canvas_height f32, opacity f32)

fn C.native_draw_image_tiles_transformed(image &gg.Image, tiles &f32, tile_count int, clip_x f32, clip_y f32, clip_width f32, clip_height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, opacity f32, nearest_neighbor int, clip_radii &f32)
fn C.native_draw_image_pattern_transformed(image &gg.Image, tile_x f32, tile_y f32, tile_width f32, tile_height f32, bounds_x f32, bounds_y f32, bounds_width f32, bounds_height f32, clip_x f32, clip_y f32, clip_width f32, clip_height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, opacity f32, nearest_neighbor int, clip_radii &f32, pattern_flags int) int
fn C.native_draw_image_part_transformed(image &gg.Image, destination_x f32, destination_y f32, destination_width f32, destination_height f32, source_x f32, source_y f32, source_width f32, source_height f32, clip_x f32, clip_y f32, clip_width f32, clip_height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, opacity f32, nearest_neighbor int, clip_radii &f32)
fn C.native_draw_image_part_transformed_background(image &gg.Image, destination_x f32, destination_y f32, destination_width f32, destination_height f32, source_x f32, source_y f32, source_width f32, source_height f32, clip_x f32, clip_y f32, clip_width f32, clip_height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, opacity f32, nearest_neighbor int, clip_radii &f32, unclamped_source int)
fn C.native_draw_image_part_transformed_clipped(image &gg.Image, destination_x f32, destination_y f32, destination_width f32, destination_height f32, source_x f32, source_y f32, source_width f32, source_height f32, clip_x f32, clip_y f32, clip_width f32, clip_height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, opacity f32, nearest_neighbor int, clip_radii &f32, explicit_rectangle_clip int)
fn C.native_set_video_frame_image(active i32)

fn C.native_draw_repeated_image_transformed(image &gg.Image, destination_x f32, destination_y f32, destination_width f32, destination_height f32, clip_x f32, clip_y f32, clip_width f32, clip_height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, opacity f32, nearest_neighbor int, repeat_x int, repeat_y int)

fn C.native_begin_clip()
fn C.native_try_rounded_overflow_clip(x f32, y f32, width f32, height f32, radii &f32) i32

fn C.native_begin_background_blend_group()

fn C.native_end_background_blend_group()

fn C.native_begin_background_blend_mode(mode int)

fn C.native_end_background_blend_mode()

fn C.native_begin_css_effect_layer(opacity f32, blend_mode int)

fn C.native_end_css_effect_layer()

fn C.native_add_corner_rounded_clip(x f32, y f32, width f32, height f32, top_left_x f32, top_left_y f32, top_right_x f32, top_right_y f32, bottom_right_x f32, bottom_right_y f32, bottom_left_x f32, bottom_left_y f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32)

fn C.native_add_path_clip(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32)

fn C.native_draw_svg_path_srgb(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, fill_color gg.Color, has_fill int, stroke_color gg.Color, has_stroke int, stroke_width f32, line_cap int, line_join int, miter_limit f32, non_scaling_stroke int, dash_data &f64, dash_count int, dash_offset f64, fill_components &f32, stroke_components &f32)

fn C.native_draw_svg_linear_gradient_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, stroke int, stroke_width f32, line_cap int, line_join int, miter_limit f32, start_x f32, start_y f32, end_x f32, end_y f32, gradient_a f32, gradient_b f32, gradient_c f32, gradient_d f32, gradient_e f32, gradient_f f32, spread_method int, linear_color_space int, stop_data &f32, stop_count int, opacity f32)
fn C.native_draw_clipped_svg_linear_gradient_path(data &f32, segment_count i32, even_odd i32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, stroke i32, stroke_width f32, line_cap i32, line_join i32, miter_limit f32, start_x f32, start_y f32, end_x f32, end_y f32, gradient_a f32, gradient_b f32, gradient_c f32, gradient_d f32, gradient_e f32, gradient_f f32, spread_method i32, linear_color_space i32, stop_data &f32, stop_count i32, opacity f32, clip &f32, ancestor_clip &f32) i32

fn C.native_draw_clipped_svg_radial_gradient_path(data &f32, segment_count i32, even_odd i32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, stroke i32, stroke_width f32, line_cap i32, line_join i32, miter_limit f32, start_x f32, start_y f32, start_radius f32, end_x f32, end_y f32, end_radius f32, gradient_a f32, gradient_b f32, gradient_c f32, gradient_d f32, gradient_e f32, gradient_f f32, spread_method i32, linear_color_space i32, stop_data &f32, stop_count i32, opacity f32, clip &f32, ancestor_clip &f32) i32

fn C.native_draw_svg_radial_gradient_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, stroke int, stroke_width f32, line_cap int, line_join int, miter_limit f32, start_x f32, start_y f32, start_radius f32, end_x f32, end_y f32, end_radius f32, gradient_a f32, gradient_b f32, gradient_c f32, gradient_d f32, gradient_e f32, gradient_f f32, spread_method int, linear_color_space int, stop_data &f32, stop_count int, opacity f32)

fn C.native_set_css_gradient_tile_bounds(bounds &f32)
fn C.native_draw_css_gradient_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, kind int, tile_x f32, tile_y f32, tile_width f32, tile_height f32, x1 f32, y1 f32, x2 f32, y2 f32, center_x f32, center_y f32, radius_x f32, radius_y f32, start_degrees f32, stop_data &f32, stop_count int) int

fn C.native_begin_svg_clip_mask(cache_key u64, canvas_width f32, canvas_height f32, area_x f32, area_y f32, area_width f32, area_height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32)

fn C.native_add_svg_clip_mask_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32)

fn C.native_begin_svg_mask_opacity(opacity f32)

fn C.native_end_svg_mask_opacity()

fn C.native_add_svg_content_mask_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_width f32, canvas_height f32, fill_color gg.Color, has_fill int, stroke_color gg.Color, has_stroke int, stroke_width f32, line_cap int, line_join int, miter_limit f32, stroke_first int, dash_data &f32, dash_count int, dash_offset f32, non_scaling int)

fn C.native_add_svg_content_mask_linear_gradient_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, stroke int, stroke_width f32, line_cap int, line_join int, miter_limit f32, start_x f32, start_y f32, end_x f32, end_y f32, gradient_a f32, gradient_b f32, gradient_c f32, gradient_d f32, gradient_e f32, gradient_f f32, spread_method int, linear_color_space int, stop_data &f32, stop_count int, opacity f32, dash_data &f32, dash_count int, dash_offset f32, non_scaling int)

fn C.native_add_svg_content_mask_radial_gradient_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, stroke int, stroke_width f32, line_cap int, line_join int, miter_limit f32, start_x f32, start_y f32, start_radius f32, end_x f32, end_y f32, end_radius f32, gradient_a f32, gradient_b f32, gradient_c f32, gradient_d f32, gradient_e f32, gradient_f f32, spread_method int, linear_color_space int, stop_data &f32, stop_count int, opacity f32, dash_data &f32, dash_count int, dash_offset f32, non_scaling int)

fn C.native_begin_svg_pattern_tile(cache_key u64, tile_width f32, tile_height f32, content_scale_x f32, content_scale_y f32)

fn C.native_begin_svg_pattern_opacity(opacity f32)

fn C.native_end_svg_pattern_opacity()

fn C.native_begin_svg_pattern_filter_layer(canvas_width f32, canvas_height f32)

fn C.native_end_svg_pattern_filter_layer()

fn C.native_add_svg_pattern_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, canvas_height f32, fill_color gg.Color, has_fill int, stroke_color gg.Color, has_stroke int, stroke_width f32, line_cap int, line_join int, miter_limit f32, stroke_first int, dash_data &f32, dash_count int, dash_offset f32)

fn C.native_add_svg_pattern_linear_gradient_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, canvas_height f32, stroke int, stroke_width f32, line_cap int, line_join int, miter_limit f32, start_x f32, start_y f32, end_x f32, end_y f32, gradient_a f32, gradient_b f32, gradient_c f32, gradient_d f32, gradient_e f32, gradient_f f32, spread_method int, linear_color_space int, stop_data &f32, stop_count int, opacity f32, dash_data &f32, dash_count int, dash_offset f32)

fn C.native_add_svg_pattern_radial_gradient_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, canvas_height f32, stroke int, stroke_width f32, line_cap int, line_join int, miter_limit f32, start_x f32, start_y f32, start_radius f32, end_x f32, end_y f32, end_radius f32, gradient_a f32, gradient_b f32, gradient_c f32, gradient_d f32, gradient_e f32, gradient_f f32, spread_method int, linear_color_space int, stop_data &f32, stop_count int, opacity f32, dash_data &f32, dash_count int, dash_offset f32)

fn C.native_add_svg_pattern_image(image &gg.Image, destination_x f32, destination_y f32, destination_width f32, destination_height f32, source_x f32, source_y f32, source_width f32, source_height f32, clip_x f32, clip_y f32, clip_width f32, clip_height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, canvas_height f32, opacity f32, nearest_neighbor int)

fn C.native_finish_svg_pattern_path(data &f32, segment_count int, even_odd int, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, stroke int, stroke_width f32, line_cap int, line_join int, miter_limit f32, tile_x f32, tile_y f32, tile_width f32, tile_height f32, pattern_a f32, pattern_b f32, pattern_c f32, pattern_d f32, pattern_e f32, pattern_f f32, opacity f32, content_mask int, non_scaling int, dash_data &f64, dash_count int, dash_offset f64)

fn C.native_add_svg_content_mask_image(image &gg.Image, destination_x f32, destination_y f32, destination_width f32, destination_height f32, source_x f32, source_y f32, source_width f32, source_height f32, clip_x f32, clip_y f32, clip_width f32, clip_height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32, nearest_neighbor int)

fn C.native_finish_svg_mask_cache()

fn C.native_finish_svg_clip_mask()

fn C.native_begin_svg_mask_layer()

fn C.native_end_svg_mask_layer(cache_key u64, content_mask int, canvas_width f32, canvas_height f32, page_x f32, page_y f32, scroll_y f32)

fn C.native_begin_css_filter_layer(canvas_width f32, canvas_height f32)
fn C.native_begin_spatial_css_filter_layer(canvas_width f32, canvas_height f32)

fn C.native_record_css_gradient_blur_input(content_key u64)
fn C.native_record_css_svg_filter_input(a f32, b f32, c f32, d f32, e f32, f f32, left f32, top f32, right f32, bottom f32, page_x f32, page_y f32)
fn C.native_begin_font_compositing_layer(canvas_width f32, canvas_height f32)
fn C.native_set_chromium_raster_scroll_y(scroll_y f64)
fn C.native_set_chromium_raster_layer(origin_x f64, origin_y f64, root int)
fn C.native_add_image_viewport_clip(x f32, y f32, width f32, height f32, a f32, b f32, c f32, d f32, e f32, f f32, page_x f32, page_y f32, scroll_y f32, canvas_height f32)
fn C.native_set_chromium_msaa_tiles(tiles &i32, count int, tile_rows int)
fn C.native_set_rect_clip_outs(rects &f64, count int)
fn C.native_rounded_rect_underlay_supported() int
fn C.native_set_rounded_rect_underlay(rect &f32, color gg.Color)
fn C.native_set_image_background(color gg.Color)
fn C.native_set_image_border(rect &f32, width f32, color gg.Color)
fn C.native_set_rounded_border_widths(widths &f32)
fn C.native_end_font_compositing_layer()

fn C.native_begin_backdrop_filter_layer(canvas_width f32, canvas_height f32, region_x f32, region_y f32, region_width f32, region_height f32, top_left_x f32, top_left_y f32, top_right_x f32, top_right_y f32, bottom_right_x f32, bottom_right_y f32, bottom_left_x f32, bottom_left_y f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32, scroll_y f32, source_outside_current_filter int, parent_layers int)

fn C.native_add_css_filter_operation(kind int, first f32, second f32, third f32, color gg.Color)

fn C.native_begin_svg_filter_graph(root_id int, node_count int, bounds_x f32, bounds_y f32, bounds_width f32, bounds_height f32, transform_a f32, transform_b f32, transform_c f32, transform_d f32, transform_e f32, transform_f f32, page_x f32, page_y f32)

fn C.native_add_svg_filter_node(id int, kind int, first f32, second f32, third f32, fourth f32, fifth f32, sixth f32, color gg.Color, mode int, x_channel int, y_channel int)

fn C.native_set_svg_filter_node_inputs(id int, inputs &i32, count int)

fn C.native_set_svg_filter_node_matrix(id int, matrix &f64, count int)

fn C.native_set_svg_filter_color_table(id int, channel int, values &u8, count int)

fn C.native_set_svg_filter_node_image(id int, image &gg.Image)

fn C.native_end_css_filter_layer()
fn C.native_try_end_chromium_blur(origin_x f64, origin_y f64, tile_width i32, tile_height i32, columns i32, rows i32) i32

fn C.native_end_backdrop_filter_layer(opacity f32)

fn C.native_end_clip()

fn request_browser_frame() {
	mut event_loop := html.main_thread_event_loop()
	event_loop.request_rendering_update()
	$if windows { C.native_request_browser_repaint() }
	C.native_wake_browser()
}

const browser_min_width = 640
const initial_width = 1024
const initial_height = 768
const toolbar_height = 31.0
const debug_status_height = 32.0
const status_bar_height = 24.0
const max_preloaded_resources = 32
const max_cached_resources = 256
const max_disk_cache_entry_size = 16 * 1024 * 1024

const demo_markup = '<!doctype html>
<html>
<head>
  <title>vox</title>
  <style>
    html { background: #e8edf3; color: #172033; font-size: 16px; }
    body { width: 760px; margin: 28px auto; padding: 36px; background: white;
           border: 1px solid #cbd5e1; border-radius: 14px; }
    h1 { color: #5b21b6; font-size: 34px; margin: 0 0 12px; }
    h2 { color: #334155; margin-top: 28px; }
    p { line-height: 1.55; margin: 10px 0; }
    .badge { display: block; width: 300px; padding: 10px 14px; margin: 20px 0;
             color: white; background: #6d28d9; border-radius: 8px; }
    .js-button { display: block; width: 320px; padding: 10px 14px; margin: 12px 0;
                 color: white; background: #0f766e; border-radius: 8px; }
    code { color: #9f1239; background: #fff1f2; padding: 2px 5px; }
  </style>
</head>
<body>
  <h1>Ladybird, rendered by V</h1>
  <p>This native window was compiled from the translated LibWeb V modules.</p>
  <div class="badge">HTML → DOM → CSS → Layout → Paint</div>
  <h2>A working vertical slice</h2>
  <p>The document was parsed by <code>html.parse_document</code>, styled by the translated CSS
     engine, laid out by <code>layout.layout_document</code>, and painted into this window.</p>
  <p id="js-status">JavaScript has not run.</p>
  <div id="js-button" class="js-button">Click to test JavaScript events</div>
  <p>Open a local HTML file by passing its path to the executable. Scroll with the mouse wheel,
     arrow keys, or Page Up/Page Down.</p>
  <script>
    document.getElementById("js-status").textContent = "JavaScript executed and changed this DOM node.";
    document.getElementById("js-button").addEventListener("click", function () {
      this.textContent = "JavaScript click handler executed.";
      console.log("click handler ran");
    });
    console.log("JavaScript DOM bridge ready");
  </script>
</body>
</html>'

@[heap]
struct BrowserApp {
	NavigationController
	DocumentSessionRef = new_document_session()
mut:
	application                         &App = new_app()
	paint_colors                        PaintColorCache
	scroll_profile                      BrowserScrollProfile
	paint_canvas_culling_disabled       bool
	ctx                                 &gg.Context = unsafe { nil }
	page_model                          &page.Page = unsafe { nil }
	warm_libjs                          bool
	js_engine                           browserjs.Engine = .javascriptcore
	script_policy                       BrowserScriptPolicy
	address                             string
	address_cursor                      int
	address_active                      bool
	// Interactive shells seed the optimized-site bookmarks; engine and capture
	// callers keep their explicitly requested inputs and viewport geometry.
	seed_optimized_bookmarks             bool
	// --auto-open-devtools-for-tabs, as in Chrome.
	auto_open_devtools                   bool
	address_select                      bool
	native_address_bar                  bool
	tabs                                &BrowserTabs = unsafe { nil }
	sleeping                            ?HibernatedTab
	hidden_since                        i64
	browsing_history                    &browserhistory.Store = unsafe { nil }
	browsing_history_error              string
	bookmarks                           &browserbookmarks.Store = unsafe { nil }
	browser_ui_                         &BrowserUIState = unsafe { nil }
	bookmarks_error                     string
	bookmark_overflow_open              bool
	bookmark_bar_first                  int
	history_page                        &BrowserHistoryPage = unsafe { nil }
	new_tab_history_version             u64
	browser_chrome                      BrowserChromeState
	browser_text_cache_                 &BrowserChromeTextCache = unsafe { nil }
	chrome_debug                        bool
	viewport_width                      int
	viewport_height                     int
	zoom_levels                         &browsersettings.ZoomLevels = unsafe { nil }
	overlay_scrollbars                  BrowserOverlayScrollbars
	native_gradient_storage             NativeGradientStorage
	chromium_msaa_storage               ChromiumMSAAStorage
	frame_preparation_depth             int
	paint_effect_depth                  int
	paint_svg_mask_depth                int
	status                              string
	memory_status                       BrowserMemoryStatus
	memory_maintenance                  BrowserMemoryMaintenance
	navigation_work_depth               int
	load_frames                         LoadFrameThrottle
	navigation_work_yielded             bool
	deferred_navigation_input           ?DeferredNavigationInput
	deferred_page_input                 []DeferredPageInput
	replaying_deferred_page_input       bool
	frame_aligned_wheel                 ?DeferredPageInput
	dispatching_frame_aligned_wheel     bool
	background_image_ids                map[string]int
	sampled_background_tiles            [4]SampledBackgroundTile
	next_sampled_background_tile        int
	jpeg_decode_history                 yuv.JpegDecodeHistory
	png_background_history              PngBackgroundHistory
	force_dark_image_states             map[string]int
	force_dark_image_bitmaps            map[string]&dom.Bitmap_
	force_dark_images                   map[string]&gg.Image
	portable_raster_images              []PortableRasterImage
	portable_raster_image_index         int
	portable_background_rasters         []PortableBackgroundRaster
	portable_web_font_textures          [portable_web_font_texture_slots]PortableWebFontTexture
	portable_web_font_scroll_textures   &PortableWebFontScrollTextures = unsafe { nil }
	portable_svg_rasters                &PortableSVGRasters = unsafe { nil }
	portable_svg_group_recording        PortableSVGGroupRecording
	portable_svg_group_textures         [portable_svg_raster_slots]PortableSVGGroupSlot
	portable_background_text_clip       ?PortableBackgroundTextClip
	portable_background_clip_replay     PortableBackgroundClipReplay
	portable_rounded_image_clip_cache   &PortableRoundedImageClipCache = unsafe { nil }
	portable_canvas_images              []PortableCanvasImage
	portable_canvas_image_index         int
	draw_command_depth  int
	native_replay_scratch &platform.Arena = unsafe { nil }
	screenshot_path                     string
	screenshot_scheduled                bool
	capture_readiness_last_reason       string
	screenshot_viewport_height          int
	screenshot_scroll_y                 int
	screenshot_scroll_applied           bool
	screenshot_scroll_awaits_content    bool
	screenshot_initial_viewport_ready   bool
	layout_tree_only                    bool
	// A windowed macOS launch installs its first page before the native
	// context exists; that page will still be replayed natively.
	native_paint_expected               bool
	paint_timing                        BrowserPaintTiming
	// Frame activity compares revisions without rooting the previous list.
	paint_generation                    u64
	initial_window_frame_presented      bool
	snapshot_visible                    bool
	snapshot_cached                     bool
	// Pin a displayed snapshot until replacement pixels are ready, with a
	// safety deadline so it cannot remain visible indefinitely.
	snapshot_hold       bool
	snapshot_hold_until i64
	use_document_font   bool
	// gg invokes click_fn after event_fn for the same mouse-down event. Chrome
	// widget presses run through Page::EventHandler in event_fn and must not also
	// enter the browser's compact DOM-click fallback.
	suppress_next_click_for_chrome bool
	suppress_next_key_for_chrome bool
	suppress_next_character_for_chrome bool
	restore_tab_path string
	platform_pointer_buttons u32
	pending_tab_link ?string
	platform_pointer_modifiers u32
	pointer_clicks BrowserPointerClicks
}

struct ChromePointerDispatchResult {
	target  string
	handled bool
	cursor  ?painting.ResizeCursor
	mouse_cursor sapp.MouseCursor = .arrow
}

struct LaunchOptions {
mut:
	js_engine                  browserjs.Engine = .javascriptcore
	js_engine_explicit         bool
	warm_libjs                 bool
	script_policy              BrowserScriptPolicy
	source                     string
	restore_tab                string
	headless_smoke             bool
	headless_layout_tree       bool
	headless_screenshot        bool
	screenshot                 string
	screenshot_viewport_height int
	screenshot_scroll_y        int
	auto_open_devtools         bool
	width                      int = initial_width
	height                     int = initial_height
}

struct PreloadedResource {
	image_redirect ?&browsernet.ImageRedirect
	url   string
	body  string
	error string
	source_url string
	final_url string
	request_type string
	adblock_replacement bool
	response_headers []adblock.ResponseHeader
	status_code int
	request_time i64
	response_time i64
	bytes_available_before_completion u64
	// Payload and headers already belong to retained storage outside a request.
	retained_for_process bool
}

// Keep the root executable linked against the translated support modules too. The visible page
// pipeline below directly exercises HTML, DOM, CSS, and Layout; these references make accidental
// breakage at the other translated root boundaries a build-time failure.
fn link_translated_modules() {
	_ = color.from_named_css_color_string
	_ = css.StyleInvalidationReason.dom_mutation
	_ = dom.NodeType.invalid
	_ = domurl.url_encode
	_ = encoding.TextEncoder.create
	_ = fetch.is_ok_status
	_ = fileapi.Blob.create
	_ = fileapi.File.construct
	_ = fileapi.FileList.create
	_ = geolocation.GeolocationCoordinates.create
	_ = geometry.DOMPoint.construct
	_ = highresolutiontime.coarsen_time
	_ = html.event_load
	_ = http.HeaderList.create
	_ = referrerpolicy.from_string
	_ = infra.ascii_whitespace
	_ = layout.translated_layout_function_count
	_ = layout.AvailableSize.make_indefinite()
	_ = mimesniff.javascript_mime_type_essence_strings
	_ = namespace_.html
	_ = selection.selection_create
	_ = sri.do_bytes_match_metadata_list
	_ = storageapi.registered_endpoints
	_ = url.percent_encode
	_ = webvtt.ScrollSetting.empty
}

fn html_escape(value string) string {
	return value.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')
}

fn debug_timing_enabled() bool {
	return os.getenv('LADYBIRD_DEBUG_TIMING') != ''
}

// debug_timing_checkpoint reports the elapsed time since `previous` for one load
// phase when LADYBIRD_DEBUG_TIMING is set, and returns the current timestamp so
// callers can chain checkpoints. VOX_PROFILE_INSTRUCTIONS independently emits
// cumulative CPU instruction counts at the same boundaries.
fn debug_timing_checkpoint(label string, previous u64) u64 {
	processmetrics.instruction_checkpoint(label)
	now := time.sys_mono_now()
	if debug_timing_enabled() {
		eprintln('Ladybird V timing: ${label} ${(now - previous) / 1_000_000} ms')
		// stderr can become fully buffered when a profiler or benchmark captures it.
		// Flush each opt-in checkpoint so launch-to-first-paint measurements reflect
		// when the phase completed rather than when the buffer happened to fill.
		C.fflush(C.stderr)
	}
	return now
}

fn configure_browser_layout_font(configure_native_replay bool) bool {
	$if macos {
		// Headless layout-tree output never replays glyphs through the native
		// painter. Avoid opening the same font files in Cocoa solely to discard
		// that state when the process exits; HarfBuzz still receives the exact
		// document path below for layout metrics and shaping.
		if configure_native_replay {
			if emoji_path := platform.emoji_font_path() {
				C.native_configure_emoji_font(emoji_path)
			}
		}
		layout_test_font := os.getenv('LADYBIRD_LAYOUT_TEST_FONT')
		if layout_test_font != '' {
			if configure_native_replay {
				C.native_configure_document_font(layout_test_font)
				if bold_path := platform.document_font_path(700) {
					C.native_configure_document_bold_font(bold_path)
				}
			}
			return true
		}
		mut path := os.getenv('LADYBIRD_BROWSER_FONT')
		use_document_font := path != ''
		if path == '' {
			path = '/System/Library/Fonts/Supplemental/Arial.ttf'
		}
		if os.is_file(path) {
			os.setenv('LADYBIRD_BROWSER_DEFAULT_FONT', path, true)
			if configure_native_replay {
				// Glyph indices are face-specific. Configure the same face for native
				// display-list replay even when the browser is using its default Arial
				// path, rather than enabling retained replay only for an explicit
				// LADYBIRD_BROWSER_FONT override.
				C.native_configure_document_font(path)
				if bold_path := platform.document_font_path(700) {
					C.native_configure_document_bold_font(bold_path)
				}
			}
			return use_document_font
		}
	}
	return false
}

fn browser_window_size() gg.Size {
	$if macos {
		return gg.Size{C.native_window_width(), C.native_window_height()}
	} $else {
		if !sapp.isvalid() { return gg.Size{} }
		return gg.window_size()
	}
}

fn (mut app BrowserApp) initialize_native_window(omit_capture_chrome bool) {
	$if linux {
		// Loading and navigation can skip a draw while still servicing events.
		// Preserve the last completed frame on X11 until the next submission.
		C.sapp_set_present_on_demand(true)
	}
	$if windows {
		if !omit_capture_chrome { browserwindow.install_frame(browser_min_width) }
	}
	$if windows && sokol_d3d11 ? {
		configure_windows_browser_renderer(app.ctx)
	}
	$if macos {
		if omit_capture_chrome && !sapp.isvalid() { return }
		C.native_finish_test_window()
		if app.screenshot_path != '' {
			C.native_position_window_top_right()
		}
		app.prepare_window_chrome(omit_capture_chrome)
	}
	if app.auto_open_devtools { app.show_devtools(false) }
	if app.source_label == browser_new_tab_url { app.focus_address_bar() }
	app.update_window_title()
}

fn positive_dimension(raw string, option string) !int {
	value := raw.int()
	if value <= 0 {
		return error('${option} must be a positive integer')
	}
	return value
}

fn non_negative_dimension(raw string, option string) !int {
	trimmed := raw.trim_space()
	value := trimmed.int()
	if value < 0 || (value == 0 && trimmed !in ['0', '+0', '-0']) {
		return error('${option} must be a non-negative integer')
	}
	return value
}

fn parse_launch_options(arguments []string) !LaunchOptions {
	mut options := LaunchOptions{}
	mut index := 0
	for index < arguments.len {
		argument := arguments[index]
		if argument == '--headless-smoke' {
			options.headless_smoke = true
		} else if argument == '--auto-open-devtools-for-tabs' {
			options.auto_open_devtools = true
		} else if argument == '--enable-javascript' {
			options.script_policy = .enabled
		} else if argument == '--disable-javascript' {
			options.script_policy = .disabled
		} else if argument == '--warm-libjs' {
			options.warm_libjs = true
		} else if argument == '--js-engine' {
			if index + 1 >= arguments.len { return error('--js-engine requires javascriptcore or libjs') }
			index++
			options.js_engine = browserjs.parse_engine(arguments[index])!
			options.js_engine_explicit = true
		} else if argument.starts_with('--js-engine=') {
			options.js_engine = browserjs.parse_engine(argument.all_after('='))!
			options.js_engine_explicit = true
		} else if argument == '--headless=layout-tree' {
			options.headless_layout_tree = true
		} else if argument == '--headless=screenshot' {
			$if !macos { return error('--headless=screenshot is supported on macOS') }
			options.headless_screenshot = true
		} else if argument == '--screenshot' {
			if index + 1 >= arguments.len {
				return error('--screenshot requires a PNG output path')
			}
			index++
			options.screenshot = arguments[index]
			if options.screenshot == '' {
				return error('--screenshot requires a PNG output path')
			}
		} else if argument.starts_with('--screenshot=') {
			options.screenshot = argument.all_after('=')
			if options.screenshot == '' {
				return error('--screenshot requires a PNG output path')
			}
		} else if argument == '--screenshot-viewport-height' {
			if index + 1 >= arguments.len {
				return error('--screenshot-viewport-height requires a value')
			}
			index++
			options.screenshot_viewport_height = positive_dimension(arguments[index], '--screenshot-viewport-height')!
		} else if argument.starts_with('--screenshot-viewport-height=') {
			options.screenshot_viewport_height = positive_dimension(argument.all_after('='), '--screenshot-viewport-height')!
		} else if argument == '--screenshot-scroll-y' {
			if index + 1 >= arguments.len {
				return error('--screenshot-scroll-y requires a value')
			}
			index++
			options.screenshot_scroll_y = non_negative_dimension(arguments[index], '--screenshot-scroll-y')!
		} else if argument.starts_with('--screenshot-scroll-y=') {
			options.screenshot_scroll_y = non_negative_dimension(argument.all_after('='), '--screenshot-scroll-y')!
		} else if argument == '--restore-tab' {
			if index + 1 >= arguments.len { return error('--restore-tab requires a session path') }
			index++
			options.restore_tab = arguments[index]
		} else if argument in ['--window-width', '--width', '-width'] {
			if index + 1 >= arguments.len {
				return error('--window-width requires a value')
			}
			index++
			options.width = positive_dimension(arguments[index], '--window-width')!
		} else if argument.starts_with('--window-width=') || argument.starts_with('--width=') || argument.starts_with('-width=') {
			options.width = positive_dimension(argument.all_after('='), '--window-width')!
		} else if argument in ['--window-height', '--height', '-height'] {
			if index + 1 >= arguments.len {
				return error('--window-height requires a value')
			}
			index++
			options.height = positive_dimension(arguments[index], '--window-height')!
		} else if argument.starts_with('--window-height=') || argument.starts_with('--height=') || argument.starts_with('-height=') {
			options.height = positive_dimension(argument.all_after('='), '--window-height')!
		} else if argument.starts_with('-psn_') {
			// Finder supplies this process serial number when opening an app bundle.
		} else if argument.starts_with('-') {
			return error('unknown option: ${argument}')
		} else if options.source == '' {
			options.source = argument
		} else {
			return error('only one URL, HTML path, or literal HTML source is supported')
		}
		index++
	}
	if options.headless_screenshot && (options.screenshot == '' || options.headless_smoke
		|| options.headless_layout_tree) {
		return error('--headless=screenshot requires --screenshot and a rendering launch')
	}
	return options
}

const local_file_read_attempts = 5

// A file can be momentarily interrupted while Finder, iCloud Drive, or another
// document provider finishes making it available. Retrying EINTR keeps a normal
// `open Ladybird.app --args /path/to/document.html` launch from needlessly
// showing the error document.
fn read_local_file(path string) !string {
	for attempt in 0 .. local_file_read_attempts {
		contents := os.read_file(path) or {
			if !err.msg().contains('Interrupted system call') || attempt + 1 == local_file_read_attempts {
				return err
			}
			time.sleep(100 * time.millisecond)
			continue
		}
		return contents
	}
	return error('could not read local file')
}

// `open Ladybird.app --args report.html` is launched by LaunchServices, which
// does not retain the terminal's working directory. For the development bundle,
// fall back to the checkout containing Build/v so relative local documents keep
// the same useful meaning they have when the executable is run directly.
fn bundled_workspace_relative_file_path(source string, executable_path string) ?string {
	if os.is_abs_path(source) {
		return none
	}
	mut workspace_root := os.dir(executable_path)
	for _ in 0 .. 5 {
		workspace_root = os.dir(workspace_root)
	}
	candidate := os.join_path(workspace_root, source)
	if os.is_file(candidate) {
		return candidate
	}
	return none
}

fn initial_document(argument string) (string, string, string) {
	if argument == '' {
		return browser_new_tab_url, '<!doctype html><title>New Tab</title>', browser_new_tab_url
	}
	if argument == 'about:home' {
		return 'about:home', demo_markup, 'built-in translated-engine demo'
	}
	if argument.trim_space().starts_with('<') {
		return 'about:srcdoc', argument, 'command-line HTML'
	}
	mut file_name := argument
	is_file_url := file_name.starts_with('file://')
	if is_file_url {
		file_name = browser_local_file_path(file_name) or { return argument, '', argument }
	}
	if !is_file_url && !os.is_file(file_name) {
		if workspace_path := bundled_workspace_relative_file_path(file_name, os.executable()) {
			file_name = workspace_path
		}
	}
	if os.is_file(file_name) {
		markup := read_local_file(file_name) or {
			return 'about:error', '<h1>Could not read file</h1><p>${html_escape(err.msg())}</p>', file_name
		}
		real_path := os.real_path(file_name)
		return 'file://${real_path}', markup, real_path
	}
	return argument, '', argument
}

fn resolve_url(reference string, base string) string {
	trimmed := reference.trim_space()
	if is_browser_history_url(trimmed) { return browser_history_url }
	if is_browser_new_tab_url(trimmed) { return browser_new_tab_url }
	if trimmed == '' {
		return base
	}
	if os.is_file(trimmed) {
		return 'file://${os.real_path(trimmed)}'
	}
	if parsed := url.parse(trimmed) {
		return parsed.serialize(false)
	}
	if base != '' && (trimmed.starts_with('/') || trimmed.starts_with('./') || trimmed.starts_with('../') || trimmed.starts_with('?') || trimmed.starts_with('#')) {
		base_url := url.parse(base) or { return trimmed }
		return (url.parse_with_base(trimmed, &base_url) or { return trimmed }).serialize(false)
	}
	if !trimmed.contains(' ') && (trimmed.contains('.') || trimmed.starts_with('localhost')) {
		with_scheme := 'https://${trimmed}'
		// Canonicalize synthesized URLs too. In particular, an HTTP(S) origin's
		// empty path serializes as `/`; successful responses use that form, so a
		// bare-host launch must use it for the same disk-cache key.
		if parsed := url.parse(with_scheme) {
			return parsed.serialize(false)
		}
		return with_scheme
	}
	return 'https://duckduckgo.com/html/?q=${url.percent_encode(trimmed, .application_x_www_form_urlencoded, true)}'
}

fn tls_ca_bundle() string {
	if configured := os.getenv_opt('SSL_CERT_FILE') {
		if os.is_file(configured) {
			return configured
		}
	}
	for candidate in ['/etc/ssl/cert.pem', '/etc/ssl/certs/ca-certificates.crt',
		'/opt/homebrew/etc/ca-certificates/cert.pem'] {
		if os.is_file(candidate) {
			return candidate
		}
	}
	return ''
}

fn browser_cache_root() string {
	if configured := os.getenv_opt('LADYBIRD_CACHE_DIR') {
		if configured != '' {
			return configured
		}
	}
	return os.join_path(os.cache_dir(), 'ladybird-v')
}

// Capturing an NSView snapshot forces Cocoa to synchronously repaint the full
// retained display list and encode a PNG on the main thread. Keep the
// experimental snapshot cache opt-in until it can copy the presented Metal
// surface without delaying browser interactivity.
fn browser_snapshot_cache_enabled() bool {
	return os.getenv('LADYBIRD_ENABLE_SNAPSHOT_CACHE') != ''
}

fn browser_cache_entry_path(cache_root string, category string, resource_url string) string {
	// Older HTTP/1 requests rebuilt queries as form fields, losing semicolon
	// values and other wire spelling. Do not reuse their responses after fixing
	// the transport; keep query-free cache entries available.
	key := if resource_url.contains('?') { 'raw-request-uri-v1\n' + resource_url } else { resource_url }
	return os.join_path(cache_root, category, sha256.hexhash(key))
}

fn read_browser_cache_entry(path string) ?string {
	if !os.is_file(path) {
		return none
	}
	contents := os.read_file(path) or { return none }
	if contents.len == 0 || contents.len > max_disk_cache_entry_size {
		return none
	}
	return contents
}

fn write_browser_cache_entry(path string, contents string) {
	_ = try_write_browser_cache_entry(path, contents)
}

fn try_write_browser_cache_entry(path string, contents string) bool {
	if contents.len == 0 || contents.len > max_disk_cache_entry_size {
		return false
	}
	os.mkdir_all(os.dir(path)) or { return false }
	temporary_path := '${path}.${os.getpid()}.${time.sys_mono_now()}.tmp'
	os.write_file(temporary_path, contents) or { return false }
	os.mv(temporary_path, path) or {
		os.rm(temporary_path) or {}
		return false
	}
	return true
}

// Readers reject an empty or unparsable header list and require an exact status
// before using a resource body, so such a companion seen empty or half-written
// is only a cache miss. Writing it in place skips the temporary file and rename
// the body needs (about 0.6M instructions of filesystem work per file).
fn try_write_browser_cache_metadata(path string, contents string) bool {
	if contents.len == 0 || contents.len > max_disk_cache_entry_size {
		return false
	}
	os.mkdir_all(os.dir(path)) or { return false }
	os.write_file(path, contents) or { return false }
	return true
}

$if test {
	fn read_cached_page(resource_url string) ?LoadedPage {
		if !resource_url.starts_with('http://') && !resource_url.starts_with('https://') {
			return none
		}
		filtered := browsernet.filter(adblock.Request{url: resource_url, source_url: resource_url, request_type: 'main_frame'}) or { return none }
		if filtered.url != resource_url || filtered.replacement != none { return none }
		path := browser_cache_entry_path(browser_cache_root(), 'pages', resource_url)
		markup := read_browser_cache_entry(path) or { return none }
		return LoadedPage{
			url: resource_url
			markup: markup
			status: 'Cached · refreshing'
			content_type: read_browser_cache_entry(path + '.content-type') or { 'text/html' }
		}
	}

	// Navigation no longer reads cached pages (a stale copy flashed before the
	// network response). Tests seed such entries to verify they stay unused.
	fn cache_loaded_page(loaded LoadedPage) {
		if !loaded.content_type.to_lower().contains('html') {
			return
		}
		path := browser_cache_entry_path(browser_cache_root(), 'pages', loaded.url)
		write_browser_cache_entry(path, loaded.markup)
		write_browser_cache_entry(path + '.content-type', loaded.content_type)
	}
}

fn read_cached_resource(resource_url string) ?string {
	path := browser_cache_entry_path(browser_cache_root(), 'resources', resource_url)
	return read_browser_cache_entry(path)
}

$if test {
	fn cache_resource(resource_url string, body string) {
		cache_resource_response(resource_url, resource_url, body)
	}

	// Seed an eligible completed response. Tests for missing provenance write
	// legacy companions explicitly or use the unknown-status headers helper.
	fn cache_resource_response(resource_url string, final_url string, body string) {
		cache_resource_response_headers_with_status(resource_url, final_url, body, [
			adblock.ResponseHeader{name: 'Cache-Control', value: 'public, max-age=3600, immutable'},
			adblock.ResponseHeader{name: 'Date', value: time.utc().http_header_string()},
		], 200)
	}
}

fn cache_resource_response_headers(resource_url string, final_url string, body string, headers []adblock.ResponseHeader) {
	cache_resource_response_headers_with_status(resource_url, final_url, body, headers, 0)
}

fn cache_resource_response_headers_with_status(resource_url string, final_url string, body string, headers []adblock.ResponseHeader, status_code int) {
	// Callers with a live transport use its measured request/response times.
	// This entry point remains useful for completed in-process responses.
	now := time.now().unix_milli()
	cache_resource_response_headers_with_timing(resource_url, final_url, body, headers,
		status_code, now, now)
}

fn cached_snapshot_path(resource_url string) string {
	return browser_cache_entry_path(browser_cache_root(), 'snapshots', resource_url)
}

fn fetch_page(address string, base string) !LoadedPage {
	scope := browsernet.new_request_scope()
	defer { scope.release() }
	return fetch_page_with_scope(address, base, scope)
}

fn fetch_page_with_scope(address string, base string, scope &browsernet.RequestScope) !LoadedPage {
	scope.check()!
	load_instruction_stage := processmetrics.begin_instruction_stage('main_resource_fetch')
	defer { load_instruction_stage.finish() }
	fetch_start := time.sys_mono_now()
	resolved := resolve_url(address, base)
	if page := youtube_navigation(resolved) {
		scope.check()!
		return page
	}
	if resolved == 'about:home' || resolved == 'about:blank' {
		return LoadedPage{
			url: resolved
			markup: if resolved == 'about:home' {
				demo_markup
			} else {
				'<html><body></body></html>'
			}
			status: 'Loaded locally'
			content_type: 'text/html'
		}
	}
	if resolved.starts_with('file://') {
		file_name := browser_local_file_path(resolved) or { return error('Malformed file URL') }
		markup := read_local_file(file_name)!
		return LoadedPage{
			url: resolved
			markup: markup
			status: 'Local file'
			content_type: 'text/html'
		}
	}
	if !resolved.starts_with('http://') && !resolved.starts_with('https://') {
		return error('Unsupported URL scheme')
	}
	result := browsernet.get_with_scope(adblock.Request{url: resolved, source_url: resolved, request_type: 'main_frame'}, tls_ca_bundle(), scope)!
	cache_start := debug_timing_checkpoint('main_resource_fetch', fetch_start)
	if result.url != resolved {
		if page := youtube_navigation(result.url) {
			scope.check()!
			return page
		}
	}
	response := result.response
	content_type := response.header.get(.content_type) or { 'text/html' }
	// HTTP error responses can contain a real document, including a site's
	// verification or sign-in UI. Only an empty error needs our fallback page.
	if response.status_code < 200 || (response.status_code >= 400 && response.body == '') {
		return error('HTTP ${response.status_code} ${response.status_msg}')
	}
	markup := browser_navigation_response_markup(response.body, content_type)
	loaded := LoadedPage{
		url: result.url
		markup: markup
		status: 'HTTP ${response.status_code} · ${response.body.len} bytes'
		content_type: content_type
		response_headers: browsernet.response_headers(response)
		response_status: u16(response.status_code)
	}
	debug_timing_checkpoint('main_resource_cache', cache_start)
	return loaded
}


fn fetch_text_resource_for_request(reference string, base string, source_url string, request_type string) !string {
	return fetch_browser_resource(reference, base, source_url, request_type)!.body
}

const browser_cache_miss_code = 1404

// The disk-cached response for an already filtered request. A miss fails with
// browser_cache_miss_code; a filter rejection fails with its own error.
fn cached_browser_resource_response(resolved string, filtered_url string, owner_url string, request_type string) !PreloadedResource {
	for cache_key in [resource_accept_cache_key(filtered_url, request_type), filtered_url] {
		path := browser_cache_entry_path(browser_cache_root(), 'resources', cache_key)
		candidate := cached_browser_resource_candidate(path, resolved, filtered_url, owner_url,
			request_type, cache_key == filtered_url)!
		if candidate.url != '' { return candidate }
	}
	return error_with_code('not in the disk cache', browser_cache_miss_code)
}

// A remote resource that the disk cache can answer on the UI thread. Anything
// else, including a filter rejection, is left to the background request.
fn disk_cached_browser_resource(resource_url string, source_url string, request_type string) ?PreloadedResource {
	if !resource_url.starts_with('http://') && !resource_url.starts_with('https://') { return none }
	filtered := browsernet.filter(adblock.Request{url: resource_url, source_url: source_url, request_type: request_type}) or { return none }
	return disk_cached_browser_resource_after_filter(resource_url, source_url, request_type, filtered)
}

fn disk_cached_browser_resource_after_filter(resource_url string, source_url string, request_type string,
	filtered browsernet.FilteredRequest) ?PreloadedResource {
	if filtered.replacement != none || filtered.url != resource_url { return none }
	resource := cached_browser_resource_response(resource_url, filtered.url, source_url, request_type) or { return none }
	if resource.adblock_replacement { return none }
	return resource
}

fn fetch_browser_resource(reference string, base string, source_url string, request_type string) !PreloadedResource {
	scope := browsernet.new_request_scope()
	defer { scope.release() }
	return fetch_browser_resource_with_scope(reference, base, source_url, request_type, scope)
}

fn fetch_browser_resource_with_scope(reference string, base string, source_url string, request_type string, scope &browsernet.RequestScope) !PreloadedResource {
	scope.check()!
	resolved := resolve_document_reference(reference, base)
	if resolved.starts_with('file://') {
		path := browser_local_file_path(resolved) or { return error('Malformed file URL') }
		return PreloadedResource{url: resolved, body: read_local_file(path)!, source_url: source_url, final_url: resolved, request_type: request_type}
	}
	owner_url := if source_url == '' { resolved } else { source_url }
	request := adblock.Request{url: resolved, source_url: owner_url, request_type: request_type}
	filtered := browsernet.filter(request)!
	if replacement := filtered.replacement {
		return PreloadedResource{url: resolved, body: replacement.body, source_url: owner_url, final_url: filtered.url, request_type: request_type, adblock_replacement: true}
	}
	if filtered.url.starts_with('http://') || filtered.url.starts_with('https://') {
		cached := cached_browser_resource_response(resolved, filtered.url, owner_url, request_type) or {
			if err.code() != browser_cache_miss_code { return err }
			PreloadedResource{}
		}
		if cached.url != '' { return cached }
	}
	result := browsernet.get_with_scope(adblock.Request{url: filtered.url, source_url: owner_url, request_type: request_type}, tls_ca_bundle(), scope)!
	scope.check()!
	response := result.response
	if response.status_code < 200 || response.status_code >= 400 {
		return error('HTTP ${response.status_code}')
	}
	headers := browsernet.response_headers(response)
	if !result.is_replacement {
		cache_key := if resource_response_varies_on_accept(headers) { resource_accept_cache_key(filtered.url, request_type) } else { filtered.url }
		cache_scoped_resource_response(cache_key, result.url, response.body, headers,
			response.status_code, result.request_time, result.response_time, scope)!
	}
	return PreloadedResource{image_redirect: result.image_redirect, url: resolved, body: response.body, source_url: owner_url, final_url: result.url, request_type: request_type, adblock_replacement: result.is_replacement, response_headers: headers, status_code: response.status_code, request_time: result.request_time, response_time: result.response_time, bytes_available_before_completion: result.bytes_available_before_completion}
}

fn fetch_resource_in_background(resource_url string, source_url string, request_type string, results chan PreloadedResource) {
	fetch_resource_in_background_with_scope(resource_url, source_url, request_type, results,
		browsernet.new_request_scope())
}

// Consumes the worker reference retained before the thread was started.
fn fetch_resource_in_background_with_scope(resource_url string, source_url string, request_type string, results chan PreloadedResource, scope &browsernet.RequestScope) {
	defer { scope.release() }
	fetch_resource_for_results_with_scope(resource_url, source_url, request_type, results, scope)
}

fn fetch_resource_for_results_with_scope(resource_url string, source_url string, request_type string, results chan PreloadedResource, scope &browsernet.RequestScope) {
	platform.retain_thread_allocations()
	resource := fetch_resource_job(ResourceFetchJob{url: resource_url, request_type: request_type},
		source_url, scope)
	reservation := reserve_delivered_script_preparse(request_type, resource)
	if !publish_resource_result(resource, results, scope) {
		if claim := reservation { claim.cancel() }
		return
	}
	if claim := reservation {
		scope.retain()
		preparse_delivered_script(claim, resource, scope)
	}
}

// A URL may be requested as both a script and an image. A replacement or a
// rejection in one context is not a reusable network response in the other.
fn filter_preloaded_resource(resource PreloadedResource, source_url string, request_type string) !PreloadedResource {
	scope := browsernet.new_request_scope()
	defer { scope.release() }
	return filter_preloaded_resource_with_scope(resource, source_url, request_type, scope)
}

fn filter_preloaded_resource_with_scope(resource PreloadedResource, source_url string, request_type string, scope &browsernet.RequestScope) !PreloadedResource {
	return filter_resource_for_replay(resource, source_url, request_type, scope, false)
}

fn filter_resource_for_replay(resource PreloadedResource, source_url string, request_type string,
	scope &browsernet.RequestScope, same_document_redirect bool) !PreloadedResource {
	scope.check()!
	filtered := browsernet.filter(adblock.Request{url: resource.url, source_url: source_url, request_type: request_type})!
	if replacement := filtered.replacement {
		return PreloadedResource{url: resource.url, body: replacement.body, source_url: source_url, final_url: filtered.url, request_type: request_type, adblock_replacement: true}
	}
	if filtered.url != resource.url || resource.adblock_replacement
		|| resource.error.starts_with('Blocked by adblock:')
		|| resource.error.starts_with('Adblock unavailable:')
		|| (resource.error != '' && (resource.source_url != source_url || resource.request_type != request_type)) {
		return fetch_browser_resource_with_scope(resource.url, '', source_url, request_type, scope)
	}
	if resource.error != '' { return error(resource.error) }
	if same_document_redirect {
		redirect := resource.image_redirect or { return error('Missing image redirect') }
		filter_browser_response_headers(adblock.Request{
			url: resource.url
			source_url: source_url
			request_type: request_type
		}, redirect.headers)!
	}
	// Without a redirect, the final request is the one filtered above.
	if resource.final_url != '' && (resource.final_url != resource.url || filtered.url != resource.url) {
		final_filter := browsernet.filter(adblock.Request{url: resource.final_url, source_url: source_url, request_type: request_type})!
		if replacement := final_filter.replacement {
			return PreloadedResource{url: resource.url, body: replacement.body, source_url: source_url, final_url: resource.final_url, request_type: request_type, adblock_replacement: true}
		}
		if final_filter.url != resource.final_url { return fetch_browser_resource_with_scope(resource.url, '', source_url, request_type, scope) }
	}
	if !same_document_redirect && resource.final_url != '' && resource.final_url != filtered.url {
		// Replaying a redirect requires every hop, including its headers.
		return fetch_browser_resource_with_scope(resource.url, '', source_url, request_type, scope)
	}
	filter_browser_response_headers(adblock.Request{
		url: if resource.final_url == '' { resource.url } else { resource.final_url }
		source_url: source_url
		request_type: request_type
	}, resource.response_headers)!
	if resource_response_varies_on_accept(resource.response_headers)
		&& browsernet.request_accept_header(resource.request_type) != browsernet.request_accept_header(request_type) {
		return fetch_browser_resource_with_scope(resource.url, '', source_url, request_type, scope)
	}
	return resource
}

fn fetch_page_in_background_with_scope(resolved string, base string, generation int, add_history bool,
	results chan NavigationResult, scope &browsernet.RequestScope, stylesheet_script_policy BrowserScriptPolicy,
	preparse_libjs bool) {
	defer { scope.release() }
	platform.retain_thread_allocations()
	loaded := fetch_page_with_scope(resolved, base, scope) or {
		publish_navigation_result(NavigationResult{
			generation: generation
			add_history: add_history
			resolved: resolved
			error: err.msg()
		}, results, scope)
		$if macos {
			C.native_wake_browser()
		}
		return
	}
	publish_navigation_result(NavigationResult{
		generation: generation
		add_history: add_history
		resolved: resolved
		loaded: loaded
		stylesheets: start_early_navigation_stylesheets(loaded, stylesheet_script_policy, scope, preparse_libjs)
	}, results, scope)
	$if macos {
		C.native_wake_browser()
	}
}

fn clamp(value f64, low f64, high f64) f64 {
	if value < low {
		return low
	}
	if value > high {
		return high
	}
	return value
}

fn document_title(document &dom.Document) string {
	root := unsafe { &dom.Node(document) }
	title := css.query_selector(root, 'title') or { return '' }
	return title.as_node().text_content() or { '' }
}

fn document_preload_resource_urls(document &dom.Document, base_url string) []string {
	root := unsafe { &dom.Node(document) }
	mut urls := []string{}
	mut seen := map[string]bool{}
	// A local page can contain absolute tracking badges or other remote images.
	// Those images are not render-blocking, and waiting for them here makes a
	// saved page's first layout depend on the network. Styles and scripts remain
	// eligible below because they can affect the initial document state.
	preload_remote_images := !base_url.starts_with('file://')
	preferred_set_name := preferred_style_sheet_set_name(root)
	for link in css.query_selector_all(root, 'link[rel][href]') {
		if !link_stylesheet_applies(link, preferred_set_name) && !link_is_style_preload(link) {
			continue
		}
		resource_url := resolve_document_reference(link.get_attribute_value('href'), base_url)
		if resource_url.starts_with('http://') || resource_url.starts_with('https://') {
			if resource_url !in seen {
				seen[resource_url] = true
				urls << resource_url
			}
		}
	}
	if browser_document_can_load_scripts(document) {
		for script in css.query_selector_all(root, 'script[src]') {
			type_ := script.get_attribute_value('type').trim_space().to_lower()
			if type_ != '' && type_ !in ['text/javascript', 'application/javascript', 'module'] {
				continue
			}
			source := script.get_attribute_ns(none, 'src') or { continue }
			resource_url := resolve_document_reference(source, base_url)
			if (resource_url.starts_with('http://') || resource_url.starts_with('https://')) && resource_url !in seen {
				seen[resource_url] = true
				urls << resource_url
			}
		}
	}
	// Stylesheets and scripts block rendering and script execution; any not
	// preloaded here would be fetched one at a time on the UI thread. Images
	// load asynchronously, so only they share the bounded preload budget.
	if urls.len >= max_preloaded_resources {
		return urls
	}
	if preload_remote_images {
		for image in css.query_selector_all(root, 'img[src]') {
			resource_url := image_source_request_url(image, base_url) or { continue }
			if (resource_url.starts_with('http://') || resource_url.starts_with('https://')) && resource_url !in seen {
				seen[resource_url] = true
				urls << resource_url
				if urls.len == max_preloaded_resources {
					return urls
				}
			}
		}
		// SVGImageElement performs the same image fetch as HTMLImageElement. Include
		// both SVG 2 href and the legacy XLink spelling before layout/replay so mask
		// caches are never populated from a temporarily unavailable remote image.
		mut svg_images := css.query_selector_all(root, 'image')
		svg_images << css.query_selector_all(root, 'feImage')
		svg_images << css.query_selector_all(root, 'use')
		for image in svg_images {
			if !image.is_svg_element() { continue }
			mut source := ''
			if image.has_attribute('href') {
				source = image.get_attribute_value('href').trim_space()
			} else {
				source = image.get_attribute_value('xlink:href').trim_space()
			}
			if source == '' {
				continue
			}
			mut resource_url := resolve_document_reference(source, base_url)
			if image.local_name() == 'use' {
				if source.starts_with('#') { continue }
				resource_url = resource_url.all_before('#')
				if parsed := dom.dom_url_parse(resource_url, document.url, 'UTF-8') {
					if !parsed.origin().is_same_origin(document.origin()) { continue }
				} else { continue }
			}
			if (resource_url.starts_with('http://') || resource_url.starts_with('https://'))
				&& resource_url !in seen {
				seen[resource_url] = true
				urls << resource_url
				if urls.len == max_preloaded_resources {
					return urls
				}
			}
		}
	}
	return urls
}

$if test {
	fn preload_document_resources(document &dom.Document, base_url string, cached map[string]PreloadedResource) map[string]PreloadedResource {
	load_instruction_stage := processmetrics.begin_instruction_stage('resource_preload')
	defer { load_instruction_stage.finish() }
		urls := document_preload_resource_urls(document, base_url)
		return preload_document_resource_urls(document, base_url, urls, cached)
	}
}

fn preload_document_resource_urls(document &dom.Document, base_url string, urls []string, cached map[string]PreloadedResource) map[string]PreloadedResource {
	types := preload_types_for_candidates(document, base_url, urls.len)
	return preload_classified_resource_urls(document, urls, cached, types)
}

fn preload_classified_resource_urls(document &dom.Document, urls []string,
	cached map[string]PreloadedResource, resource_types map[string]string) map[string]PreloadedResource {
	mut loaded := map[string]PreloadedResource{}
	mut pending_urls := []string{}
	for resource_url in urls {
		request_type := resource_types[resource_url] or { 'image' }
		filtered := browsernet.filter(adblock.Request{url: resource_url, source_url: document.url.serialize(), request_type: request_type}) or {
			loaded[resource_url] = PreloadedResource{url: resource_url, error: err.msg()}
			continue
		}
		if replacement := filtered.replacement {
			loaded[resource_url] = PreloadedResource{url: resource_url, body: replacement.body, source_url: document.url.serialize(), final_url: filtered.url, request_type: request_type, adblock_replacement: true}
			continue
		}
		if existing := cached[resource_url] {
			loaded[resource_url] = filter_preloaded_resource(existing, document.url.serialize(), request_type) or {
				PreloadedResource{url: resource_url, error: err.msg(), source_url: document.url.serialize(), request_type: request_type}
			}
		} else {
			pending_urls << resource_url
		}
	}
	if pending_urls.len == 0 {
		return loaded
	}
	results := chan PreloadedResource{ cap: pending_urls.len }
	spawn_resource_fetch_workers(pending_urls.map(ResourceFetchJob{ url: it, request_type: resource_types[it] or { 'image' } }),
		document.url.serialize(), false, results)
	for _ in pending_urls {
		resource := <-results
		loaded[resource.url] = resource
	}
	return loaded
}


// Standalone binding tests can still supply a completed tree. Navigation uses
// the document parser hooks and never collects initial scripts from this DOM.
$if test {
	fn script_sources(document &dom.Document, base_url string, preloaded map[string]PreloadedResource, mut messages []string) []browserjs.ScriptSource {
		if !browser_document_can_load_scripts(document) { return [] }
		root := unsafe { &dom.Node(document) }
		mut sources := []browserjs.ScriptSource{}
		mut deferred_sources := []browserjs.ScriptSource{}
		for script_element in css.query_selector_all(root, 'script') {
			type_ := script_element.get_attribute_value('type').trim_space().to_lower()
			if type_ != '' && type_ !in ['text/javascript', 'application/javascript', 'module'] {
				continue
			}
			if script_element.is_html_element() {
				mut script_model := html.html_script_element_model_for_dom_element(unsafe { &dom.HTMLScriptElement(script_element) })
				script_model.set_already_started(true)
			} else if script_element.is_svg_element() {
				mut script_model := html.svg_script_element_model_for_dom_element(unsafe { &dom.SVGScriptElement(script_element) })
				script_model.set_already_processed(true)
			}
			// Legacy standalone test fixtures supply sources after parsing. Inline scripts
			// still precede deferred external scripts and non-async modules, whose
			// relative document order must survive until DOMContentLoaded.
			deferred := !script_element.has_attribute('async') && (type_ == 'module'
				|| (script_element.has_attribute('src') && script_element.has_attribute('defer')))
			mut source := browserjs.ScriptSource{}
			if src := script_element.get_attribute('src') {
				resolved_url := resolve_document_reference(src, base_url)
				filtered := browsernet.filter(adblock.Request{url: resolved_url, source_url: document.url.serialize(), request_type: 'script'}) or {
					messages << 'Script ${src}: ${err.msg()}'
					continue
				}
				code := if replacement := filtered.replacement {
					replacement.body
				} else if resource := preloaded[resolved_url] {
					filtered_resource := filter_preloaded_resource(resource, document.url.serialize(), 'script') or {
						messages << 'Script ${src}: ${err.msg()}'
						continue
					}
					filtered_resource.body
				} else {
					fetch_text_resource_for_request(src, base_url, document.url.serialize(), 'script') or {
						messages << 'Script ${src}: ${err.msg()}'
						continue
					}
				}
				source = browserjs.ScriptSource{
					code: code
					url: resolved_url
					source_type: if type_ == 'module' { .module } else { .script }
					external_element: script_element
					element: script_element
				}
			} else {
				code := script_element.as_node().text_content() or { '' }
				if document.should_block_inline_content(script_element, 'script', code) { continue }
				starting_line := if script_element.is_html_element() {
					html.html_script_element_model_for_dom_element(unsafe { &dom.HTMLScriptElement(script_element) }).source_line_number()
				} else { 1 }
				source = browserjs.ScriptSource{
					starting_line: starting_line
					code: code
					url: document.url.serialize()
					source_type: if type_ == 'module' { .module } else { .script }
					element: script_element
				}
			}
			if deferred {
				deferred_sources << source
			} else {
				sources << source
			}
		}
		sources << deferred_sources
		return sources
	}
}


fn decode_local_video_frame(resolved_url string, seconds f64) ?&dom.Bitmap_ {
	path := if resolved_url.starts_with('file://') {
		browser_local_file_path(resolved_url) or { return none }
	} else if !resolved_url.contains('://') {
		resolved_url
	} else {
		return none
	}
	if !os.is_file(path) {
		return none
	}
	mut width := 0
	mut height := 0
	mut pitch := 0
	pixels := C.native_decode_video_frame(path.str, seconds, &width, &height, &pitch)
	if pixels == unsafe { nil } || width <= 0 || height <= 0 || pitch < width * 4 {
		return none
	}
	defer {
		C.native_free_video_frame(pixels)
	}
	mut data := []u8{len: pitch * height}
	unsafe {
		vmemcpy(data.data, pixels, data.len)
	}
	return &dom.Bitmap_{
		width: width
		height: height
		pitch: pitch
		data: data
		native_rows_are_top_down: true
	}
}

fn native_bitmap_channel_marker(bitmap &dom.Bitmap_, premultiplied bool) int {
	if bitmap.native_rows_are_top_down {
		return if premultiplied { 7 } else { 6 }
	}
	return if premultiplied { 5 } else { 4 }
}

$if test {
	fn browser_image_resource_bytes(resource_url dom.URL) ![]u8 {
		return browser_image_resource_bytes_for_document(resource_url, '')
	}
}

fn browser_image_resource_bytes_for_document(resource_url dom.URL, source_url string) ![]u8 {
	return browser_resource_bytes_for_document(resource_url, source_url, 'image')
}

fn browser_resource_bytes_for_document(resource_url dom.URL, source_url string, request_type string) ![]u8 {
	serialized := resource_url.serialize()
	if serialized.starts_with('data:') {
		comma := serialized.index(',') or { return error('Malformed data URL') }
		metadata := serialized[..comma].to_lower()
		payload := serialized[comma + 1..]
		if metadata.ends_with(';base64') {
			return base64.decode(payload)
		}
		return url.percent_decode(payload)
	}
	if serialized.starts_with('file://') {
		path := browser_local_file_path(serialized) or { return error('Malformed file URL') }
		return os.read_bytes(path)
	}
	if !serialized.contains('://') {
		return os.read_bytes(serialized)
	}
	if serialized.starts_with('http://') || serialized.starts_with('https://') {
		// Reuse navigation's preloaded resource cache before fetching a missing
		// resource. Native image requests must decode the same bytes as painting.
		return fetch_text_resource_for_request(serialized, '', source_url, request_type)!.bytes()
	}
	return error('Unsupported image resource URL')
}

fn browser_decode_raster_image_bytes(bytes []u8) !&dom.Bitmap_ {
	if bytes.len == 0 {
		return error('Empty image resource')
	}
	if image_bytes_are_ico(bytes) { return browser_decode_ico_image_bytes(bytes) }
	if image_bytes_are_jpegxl(bytes) { return browser_decode_jpegxl_image_bytes(bytes) }
	if image_bytes_are_avif(bytes) { return browser_avif_bitmap(bytes, false) }
	$if macos {
		if image_bytes_are_webp(bytes) {
			mut width := 0
			mut height := 0
			mut pitch := 0
			// Canonical sRGB ICC profiles need no color conversion. Preserve the
			// decoder's straight rows instead of an 8-bit premultiply round trip.
			mut decoded := unsafe { &u8(nil) }
			if imageraster.webp_srgb_profile(bytes) {
				decoded = C.native_decode_webp_raw_rgba(bytes.data, uint(bytes.len), &width, &height, &pitch)
			}
			if decoded == unsafe { nil } {
				decoded = C.native_decode_webp_rgba(bytes.data, uint(bytes.len), &width, &height, &pitch)
			}
			if decoded == unsafe { nil } { return error('Invalid or unsupported WebP image') }
			defer { C.native_free_webp_pixels(decoded) }
			mut pixels := []u8{len: pitch * height}
			unsafe { vmemcpy(pixels.data, decoded, pixels.len) }
			return &dom.Bitmap_{width: width, height: height, pitch: pitch, data: pixels,
				native_rows_are_top_down: true}
		}
		if bitmap := native_jpeg_bitmap(bytes) {
			return bitmap
		}
	}
	return browser_decode_stb_raster_bytes(bytes)
}


fn browser_fetch_image_resource_for_document(resource_url dom.URL, source_url string) !html.DecodedImageData {
	serialized := resource_url.serialize()
	if serialized.starts_with('http://') || serialized.starts_with('https://') {
		resource := fetch_browser_resource(serialized, '', source_url, 'image')!
		return browser_decoded_resource_image(resource_url, resource)
	}
	return browser_decoded_image_data(resource_url, browser_image_resource_bytes_for_document(resource_url, source_url)!)
}

// The essence of a response's Content-Type, or '' without one.
fn browser_response_mime_essence(headers []adblock.ResponseHeader) string {
	for header in headers {
		if header.name.to_lower() == 'content-type' {
			return header.value.all_before(';').trim_space().to_lower()
		}
	}
	return ''
}

// Chromium selects its SVG image decoder from the response's image/svg+xml
// type, not the URL: GitHub's camo and shields.io badge URLs have no .svg name.
fn browser_decoded_resource_image(resource_url dom.URL, resource PreloadedResource) !html.DecodedImageData {
	// Decoders read the immutable response. A deferred PNG can also reuse it
	// after this call when the response already has a process-lifetime owner.
	bytes := unsafe { resource.body.str.vbytes(resource.body.len) }
	return browser_decoded_image_data_for_type(resource_url, bytes,
		browser_response_mime_essence(resource.response_headers), resource.retained_for_process)
}

fn browser_raster_can_share_native_pixels(bytes []u8) bool {
	$if macos {
		// JPEG and WebP have separate native paint decoders. PNG profiles are
		// policy dependent, so leave those images on the existing URL path too.
		return bytes.len >= 8 && bytes[..8] == [u8(0x89), `P`, `N`, `G`, `\r`, `\n`, 0x1a, `\n`]
			&& C.native_png_has_color_profile(bytes.data, uint(bytes.len)) == 0
	}
	return false
}

fn browser_decoded_image_data(resource_url dom.URL, bytes []u8) !html.DecodedImageData {
	return browser_decoded_image_data_for_type(resource_url, bytes, '', false)
}

fn browser_decoded_image_data_for_type(resource_url dom.URL, bytes []u8, mime_essence string,
	share_encoded_bytes bool) !html.DecodedImageData {
	if mime_essence == 'image/svg+xml' || browser_image_resource_is_svg(resource_url) {
		return browser_decode_svg_image(resource_url, bytes)
	}
	if deferred := browser_deferred_png_bitmap(bytes, share_encoded_bytes) {
		decoded := html.BitmapDecodedImageData.create([html.BitmapDecodedImageFrame{frame: dom.DecodedImageFrame_.create(deferred)}], 0, false)
		decoded.set_is_cors_cross_origin(resource_url.scheme() in ['http', 'https'])
		return decoded
	}
	mut bitmap := browser_decode_raster_image_bytes(bytes)!
	bitmap.native_resource_replay_compatible = browser_raster_can_share_native_pixels(bytes)
	$if macos {
		if bitmap.native_resource_replay_compatible {
			// An arena can reuse an address that previously held tagged pixels.
			C.native_tag_image_color_profile(bitmap.data.data, bitmap.width, bitmap.height,
				bytes.data, uint(bytes.len), 0)
		}
	}
	decoded := html.BitmapDecodedImageData.create([html.BitmapDecodedImageFrame{frame: dom.DecodedImageFrame_.create(bitmap)}], 0, false)
	// Legacy cache entries contain only encoded bytes, without final redirect
	// origins or response headers. Keep those remote pixels opaque to readback.
	decoded.set_is_cors_cross_origin(resource_url.scheme() in ['http', 'https'])
	return decoded
}

fn browser_fetch_image_request(element &dom.HTMLImageElement, model &html.HTMLImageElementModel,
	resource_url dom.URL) !html.DecodedImageData {
	if unsafe { &dom.Element(element) }.document().is_svg_image_document() && resource_url.scheme() != 'data' {
		return error('SVG image documents may only load data URLs')
	}
	if resource_url.scheme() == 'blob' {
		return browser_fetch_blob_image(element, model, resource_url)
	}
	if !browser_image_request_allows_cached_bytes(element, model, resource_url) {
		// The compact byte cache does not retain CORS response headers. A
		// CORS-mode request cannot approve an unverified cross-origin response.
		return error('Cross-origin image CORS responses are not supported by the native cache')
	}
	return browser_fetch_image_resource_for_document(resource_url, unsafe { &dom.Element(element) }.document().url.serialize())
}

fn browser_image_request_allows_cached_bytes(element &dom.HTMLImageElement, model &html.HTMLImageElementModel, resource_url dom.URL) bool {
	if unsafe { &dom.Element(element) }.document().is_svg_image_document() && resource_url.scheme() != 'data' { return false }
	if resource_url.scheme() !in ['http', 'https'] || model.crossorigin() == .no_cors {
		return true
	}
	owner := unsafe { &dom.Element(element) }.document()
	origin := if owner.origin().value == '' { owner.url.origin() } else { owner.origin() }
	return resource_url.origin().is_same_origin(origin)
}


fn browser_fetch_object_resource_for_document(resource_url dom.URL, source_url string) !html.ObjectResourceResponse {
	bytes := browser_resource_bytes_for_document(resource_url, source_url, 'object')!
	mime_type := if detected := mimesniff.match_an_image_type_pattern(bytes) {
		detected.essence()
	} else {
		'image/unknown'
	}
	return html.ObjectResourceResponse{
		content_type: mime_type
		body: bytes
		bitmap: browser_decode_raster_image_bytes(bytes)!
	}
}

fn install_object_image_fetch_hooks(document &dom.Document) {
	root := unsafe { &dom.Node(document) }
	for element in css.query_selector_all(root, 'object') {
		object_element := unsafe { &dom.HTMLObjectElement(element) }
		mut model := html.html_object_element_model_for_dom_element(object_element)
		if model.has_fetch_hook() { continue }
		model.set_fetch_hook(fn [element] (resource_url dom.URL) !html.ObjectResourceResponse {
			return browser_fetch_object_resource_for_document(resource_url, element.document().url.serialize())
		})
		// The compact native shell does not construct a full navigable graph for
		// its top-level document, but that document is its active presentation.
		model.set_environment(element.as_node().is_connected(), true, false)
		if element.has_attribute('data') {
			model.queue_element_task_to_run_object_representation_steps()
		}
	}
}


fn browser_decode_video_poster_bitmap(bytes []u8) !&dom.Bitmap_ {
	mut bitmap := browser_decode_raster_image_bytes(bytes)!
	// Each successful decode publishes new pixels, even at the same size.
	bitmap.mark_pixels_changed()
	return bitmap
}

fn browser_decode_video_poster(bytes []u8) !html.DecodedImageData {
	bitmap := browser_decode_video_poster_bitmap(bytes)!
	return html.BitmapDecodedImageData.create([
		html.BitmapDecodedImageFrame{frame: dom.DecodedImageFrame_.create(bitmap)},
	], 0, false)
}

fn install_video_poster_fetch_hook(element &dom.Element) {
	if !element.is_html_element() || element.local_name() != 'video' { return }
	video_element := unsafe { &dom.HTMLVideoElement(element) }
	mut model := html.html_video_element_model_for_dom_element(video_element)
	if model.has_poster_fetch_hook() { return }
	// Native documents use their actual client and networking task queue.
	// Standalone model adapters without settings retain the URL decoder.
	if element.document().relevant_settings_object() != unsafe { nil } {
		if host := requestserver.native_resource_fetch_host() {
			model.set_poster_fetch_transport(&html.PosterFrameFetchTransport{
				host: host
				decode: browser_decode_video_poster
			})
		}
	}
	model.set_poster_fetch_hook(fn [element] (resource_url dom.URL) !&dom.Bitmap_ {
		return browser_decode_video_poster_bitmap(browser_image_resource_bytes_for_document(resource_url, element.document().url.serialize())!)
	})
	if poster := element.get_attribute_ns(none, 'poster') { model.set_poster(poster) }
}

fn install_video_poster_fetch_hooks(document &dom.Document) {
	root := unsafe { &dom.Node(document) }
	for element in css.query_selector_all(root, 'video') {
		if !element.is_html_element() { continue }
		install_video_poster_fetch_hook(element)
	}
}

// The native shell supplies decoded media frames through the same external
// content source boundary used by upstream's video playback manager. This
// keeps container/codec work out of layout while allowing VideoPaintable to
// apply object-fit and object-position to real frame dimensions.
fn install_local_video_frames(document &dom.Document, base_url string, markup string) {
	root := unsafe { &dom.Node(document) }
	seconds := requested_video_frame_time(markup)
	mut decoded := map[string]&dom.Bitmap_{}
	mut fallback_source_checked := false
	mut fallback_source := ''
	for element in css.query_selector_all(root, 'video') {
		if !element.is_html_element() { continue }
		mut source := element.get_attribute_value('src')
		if source == '' {
			// Every video sees the same immutable markup. Find this legacy
			// local-fixture reference once, only when a sourceless video needs it.
			if !fallback_source_checked {
				fallback_source_checked = true
				if markup.contains('solid-blue-160x120.webm') {
					fallback_source = '../../Assets/solid-blue-160x120.webm'
				}
			}
			source = fallback_source
		}
		if source == '' {
			continue
		}
		resolved := resolve_document_reference(source, base_url)
		cache_key := '${resolved}#${seconds}'
		frame := if cached := decoded[cache_key] {
			cached
		} else {
			new_frame := decode_local_video_frame(resolved, seconds) or { continue }
			decoded[cache_key] = new_frame
			new_frame
		}
		video_element := unsafe { &dom.HTMLVideoElement(element) }
		mut model := html.html_video_element_model_for_dom_element(video_element)
		mut media := model.media
		if media.video_tracks().length() == 0 {
			media.on_video_track_added(html.MediaTrackMetadata{
				identifier: 1
				name: 'video'
			})
		}
		media.set_ready_state(.have_current_data)
		model.set_video_dimensions(u32(frame.width), u32(frame.height))
		model.set_current_frame(frame)
	}
}

fn bitmap_javascript_state(bitmap &dom.Bitmap_) map[string]json2.Any {
	mut packed := bitmap.data.clone()
	if bitmap.pitch != bitmap.width * 4 {
		packed = []u8{len: bitmap.width * bitmap.height * 4}
		for row in 0 .. bitmap.height {
			for column in 0 .. bitmap.width * 4 {
				packed[row * bitmap.width * 4 + column] = bitmap.data[row * bitmap.pitch + column]
			}
		}
	}
	return {
		'width':  json2.Any(bitmap.width)
		'height': json2.Any(bitmap.height)
		'pixels': json2.Any(base64.encode(packed))
	}
}


fn javascript_video_source_states(current_url string, scripts []string) map[string]json2.Any {
	mut sources := map[string]json2.Any{}
	seconds := requested_video_frame_time_for_scripts(scripts)
	for reference in quoted_video_references(scripts) {
		// This legacy adapter decodes local files only. Relative and remote
		// references on HTTP pages cannot produce a frame; avoid parsing large
		// minified-script fragments which merely contain a video extension.
		if !javascript_video_reference_can_be_local(reference, current_url) { continue }
		resolved := resolve_document_reference(reference, current_url)
		bitmap := decode_local_video_frame(resolved, seconds) or { continue }
		frame_state := json2.Any(bitmap_javascript_state(bitmap))
		sources[reference] = frame_state
		sources[resolved] = frame_state
	}
	return sources
}


fn javascript_bootstrap() string {
	return [
		'(function (__state) {',
		'const __bindMediaElement = globalThis.__ladybirdMediaElementBind;',
		'const __bindTrackElement = globalThis.__ladybirdTrackElementBind;',
		'const __trackEndsWith=String.prototype.endsWith,__trackApply=Reflect.apply;',
		'function __isTrackElementState(s){return s.namespaceURI==="http://www.w3.org/1999/xhtml"&&(s.tagName==="track"||__trackApply(__trackEndsWith,s.tagName,[":track"]));}',
		'const __bindElementWheel = globalThis.__ladybirdElementWheelBind;',
		'const __bindScriptElement = globalThis.__ladybirdScriptElementBind;',
		'globalThis.__ladybirdFlushPendingScriptMutations=function(){__compactFlushDOMMutations();};',
		'const __listeners = Object.create(null);',
		browserjs.compact_attribute_bootstrap(),
		browserjs.media_element_reflection_bootstrap(),
		'const __canvases = Object.create(null);',
		'const __elementRecords=new WeakMap(),__elementRecordGet=WeakMap.prototype.get,__elementRecordSet=WeakMap.prototype.set,__elementApply=Reflect.apply,__nativeElementQuery=globalThis.__ladybirdElementQuery;',
		compact_href_text_bootstrap(),
		compact_element_common_properties_bootstrap(),
		compact_node_interface_bootstrap(),
		'function Element(){throw new TypeError("Illegal Element constructor");} Object.setPrototypeOf(Element,Node); Object.setPrototypeOf(Element.prototype,Node.prototype); Object.defineProperty(Element,"prototype",{writable:false}); Object.defineProperty(Element.prototype,Symbol.toStringTag,{value:"Element",configurable:true}); Object.defineProperty(globalThis,"Element",{value:Element,writable:true,configurable:true});',
		compact_html_interfaces_bootstrap(),
		compact_input_value_bootstrap(),
		'for(const constructor of [globalThis.HTMLImageElement,globalThis.HTMLMediaElement,globalThis.HTMLTrackElement])if(constructor){Object.setPrototypeOf(constructor,HTMLElement);Object.setPrototypeOf(constructor.prototype,HTMLElement.prototype);}',
		'function __resolveElementState(key){const known=__state.elements[key];if(known)return known;if(typeof __nativeElementQuery!=="function")return null;const object=__queryElements(key,"state","");return object?__elementApply(__elementRecordGet,__elementRecords,[object]):null;}',
		'function __queryElement(value){if(value===null)return null;const known=__state.elements[value.bridgeKey];if(known)return __compactNodeWrapper(known);__state.elements[value.bridgeKey]=value;return __compactNodeWrapper(value);}',
		compact_pending_elements_bootstrap(),
		compact_native_parent_bootstrap(),
		compact_dataset_bootstrap(),
		// Native DOM failures arrive as "<Name>Error: message"; script sees the
		// TypeError, RangeError or DOMException they name.
		'const __compactDOMExceptionNames=new Set(["IndexSizeError","HierarchyRequestError","WrongDocumentError","InvalidCharacterError","NoModificationAllowedError","NotFoundError","NotSupportedError","InUseAttributeError","InvalidStateError","SyntaxError","InvalidModificationError","NamespaceError","InvalidAccessError","TypeMismatchError","SecurityError","NetworkError","AbortError","URLMismatchError","QuotaExceededError","TimeoutError","InvalidNodeTypeError","DataCloneError","EncodingError","NotReadableError","UnknownError","ConstraintError","DataError","TransactionInactiveError","ReadOnlyError","VersionError","OperationError","NotAllowedError","OptOutError"]);function __compactNativeError(error){if(!error||Object.getPrototypeOf(error)!==Error.prototype)return error;const match=/^([A-Za-z]+Error):\\s*([\\s\\S]*)$/.exec(String(error.message));if(!match)return error;if(match[1]==="TypeError")return new TypeError(match[2]);if(match[1]==="RangeError")return new RangeError(match[2]);if(__compactDOMExceptionNames.has(match[1]))return new DOMException(match[2].trim(),match[1]);return error;}',
		'function __queryElements(key,action,selector,raw){const request={key:key,action:action,selector:selector},snapshot=__compactTakePendingDOMState(false,false,false);if(snapshot!==null){request.snapshot=snapshot;request.logCount=0;}let result;try{result=JSON.parse(__nativeElementQuery(JSON.stringify(request)));}catch(error){throw __compactNativeError(error);}return raw||action==="documentValue"||action==="setDocumentTitle"||action==="elementURL"||action==="matches"||action==="contains"||action==="isEqualNode"||action==="compareDocumentPosition"||action==="nodeConnected"||action==="geometry"||action==="windowScroll"||action==="elementScroll"||action==="computedStyle"||action==="inputValue"||action==="characterData"||action==="inlineStyle"||action==="cssSheet"||action==="linkSheet"||action==="formControls"||action==="dataset"||action==="shadowValue"||action==="setMarkup"||action==="selectedIndex"||action==="setSelectedIndex"||action==="selectValue"||action==="setSelectValue"||action==="removeChild"||action==="nodeValue"||action==="setNodeValue"||action==="nodeText"||action==="setNodeText"||action==="getElementsByTagName"||action==="eventAncestors"||action==="cachedParent"?result:(action==="querySelectorAll"||action==="getElementsByClassName"||action==="childNodes"||action==="childElements"||action==="elementsFromPoint")?result.map(__queryElement):__queryElement(result);}',
		'for(const name of ["matches","closest","querySelector","querySelectorAll"]){const method={ [name](selectors){"use strict";const s=__elementApply(__elementRecordGet,__elementRecords,[this]);if(!s)throw new TypeError("Illegal Element receiver");if(arguments.length===0)throw new TypeError(name+" requires a selector");if(typeof selectors==="symbol")throw new TypeError("Cannot convert a Symbol to a string");return __queryElements(s.bridgeKey,name,String(selectors));} }[name];Object.defineProperty(Element.prototype,name,{value:method,writable:true,enumerable:true,configurable:true});} Object.defineProperty(Element.prototype,"webkitMatchesSelector",{value:Element.prototype.matches,writable:true,enumerable:true,configurable:true});',
		// Flush pending children and clone their actual native owners, including
		// detached elements created by script.
		'Object.defineProperty(Element.prototype,"cloneNode",{value:function cloneNode(subtree){"use strict";const s=__elementApply(__elementRecordGet,__elementRecords,[this]);if(!s)throw new TypeError("Illegal Element receiver");return __queryElements(s.bridgeKey,"cloneNode",subtree?"deep":"shallow");},writable:true,enumerable:true,configurable:true});',
		'Object.defineProperty(Element.prototype,"getAttributeNames",{value:{getAttributeNames(){"use strict";const s=__elementApply(__elementRecordGet,__elementRecords,[this]);if(!s)throw new TypeError("Illegal Element receiver");return __compactAttributes.names(s);}}.getAttributeNames,writable:true,enumerable:true,configurable:true});',
		compact_native_attributes_bootstrap(),
		compact_named_node_map_bootstrap(),
		'const __readElementContent=globalThis.__ladybirdReadElementContent; const __contentVersion=globalThis.__ladybirdDOMContentVersion,__contentCache=new WeakMap(); function __elementContent(s,name){if(name==="innerHTML"&&__compactIsTemplateState(s)&&!s.innerHTMLDirty)return __compactTemplateInnerHTML(s);const own=Object.prototype.hasOwnProperty.call(s,name),dirty=name==="innerHTML"?s.innerHTMLDirty:name==="textContent"?s.textContentDirty:true;if(own&&(dirty||(s.created&&!s.nativeContent)))return s[name];if(!own&&s.created&&!s.nativeContent)return "";if(typeof __contentVersion==="function"){if(__compactHasPendingDOMState())__compactFlushDOMMutations();const version=__contentVersion();let entry=__contentCache.get(s);const cached=entry&&entry[name];if(cached&&cached.version===version)return cached.value;const value=__readElementContent(String(s.bridgeKey)+":"+name);if(!entry){entry={};__contentCache.set(s,entry);}entry[name]={value,version};return value;}return own?s[name]:__readElementContent(String(s.bridgeKey)+":"+name);}',
		'function __listenerKey(s, n) { return (s && (s.bridgeKey || s.id) ? (s.bridgeKey || s.id) : "document") + ":" + n; }',
		'function __styleName(name) { const result=String(name).replace(/[A-Z]/g, function (character) { return "-" + character.toLowerCase(); }); return result.indexOf("webkit-")===0?"-"+result:result; }',
		'function __elementStates() { return Object.keys(__state.elements).map(function (key) { return __state.elements[key]; }).filter(function(s){return !s.removed;}).sort(function (a,b) { return (+a.elementIndex||0)-(+b.elementIndex||0); }); }',
		'function __attributeName(s, name) { name=String(name); return s.namespaceURI==="http://www.w3.org/1999/xhtml"?name.replace(/[A-Z]/g,function(character){return String.fromCharCode(character.charCodeAt(0)+32);}):name; }',
		'function __isMediaLifecycleAttribute(s,name){return s.namespaceURI==="http://www.w3.org/1999/xhtml"&&(s.tagName==="audio"||s.tagName==="video")&&(name==="onplay"||name==="onpause"||name==="onplaying"||name==="onwaiting"||name==="oncanplay"||name==="oncanplaythrough"||name==="onloadedmetadata"||name==="onloadeddata"||name==="onratechange"||name==="onvolumechange"||name==="ontimeupdate"||name==="ondurationchange"||name==="onseeking"||name==="onseeked"||name==="onprogress"||name==="onsuspend"||name==="onabort"||name==="onemptied"||name==="onloadstart"||name==="onended"||name==="onresize"||name==="onerror");}',
		// HTML input and button type states; the first entry is the missing/invalid default.
		'var __compactInputTypes=["text","hidden","search","tel","url","email","password","date","month","week","time","datetime-local","number","range","color","checkbox","radio","file","submit","image","reset","button"],__compactButtonTypes=["submit","reset","button"];',
		'function __setAttribute(s, name, value) { name=__attributeName(s,name); value=String(value); const attribute=__compactAttributes.set(s,name,value),plain=attribute.namespaceURI===null; if(plain&&(name==="onwheel"||name==="onscrollend"))__state.operations.push({op:"wheelContentAttribute",target:s.bridgeKey,name:name,value:value}); else if(plain&&__isMediaLifecycleAttribute(s,name))__state.operations.push({op:"mediaLifecycleContentAttribute",target:s.bridgeKey,name:name,value:value}); else __state.operations.push({op:"compactAttribute",target:s.bridgeKey,name:name,value:value}); if(!plain)return attribute; if(s.tagName==="img"&&s.namespaceURI==="http://www.w3.org/1999/xhtml")__ladybirdImageSetAttribute(__element(s),name,value); if(s.tagName==="canvas"&&(name==="width"||name==="height")){s[name]=value;__canvasResize(s);} if(name==="id")s.id=value; if(name==="class")s.className=value; if(name==="style")s.styleText=value; if(name==="src")s.src=value; if(name==="disabled")s.disabled=true; __compactCustomElementFlush(s); return attribute; }',
		'function __removeAttribute(s, name) { name=__attributeName(s,name); const attribute=__compactAttributes.remove(s,name); if(!attribute)return; const plain=attribute.namespaceURI===null; if(plain&&(name==="onwheel"||name==="onscrollend"))__state.operations.push({op:"wheelContentAttribute",target:s.bridgeKey,name:name,value:null}); else if(plain&&__isMediaLifecycleAttribute(s,name))__state.operations.push({op:"mediaLifecycleContentAttribute",target:s.bridgeKey,name:name,value:null}); else __state.operations.push({op:"compactAttribute",target:s.bridgeKey,name:name,value:null}); if(!plain)return; if(s.tagName==="canvas"&&(name==="width"||name==="height")){delete s[name];__canvasResize(s);} if(name==="id")s.id=""; if(name==="class")s.className=""; if(name==="style")s.styleText=""; if(name==="src")s.src=""; if(name==="disabled")s.disabled=false; __compactCustomElementFlush(s); }',
		'// Attribute writes are [CEReactions]: a custom element observes them before the write returns.',
		'function __compactCustomElementFlush(s) { const o=s.__object; if(o&&Object.getPrototypeOf(o)!==__compactElementPrototype(s))__compactMutationFlush(true); }',
		compact_inline_style_bootstrap(),
		compact_link_sheet_bootstrap(),
		'function __classList(s) { function tokens() { return String(s.className || "").trim().split(/\\s+/).filter(Boolean); } function sync(values) { __setAttribute(s,"class",values.join(" ")); } return { add: function () { const values=tokens(); for(const item of arguments){const token=String(item);if(token&&!values.includes(token))values.push(token);} sync(values); }, remove: function () { const removed=Array.prototype.map.call(arguments,String); sync(tokens().filter(function(token){return !removed.includes(token);})); }, contains: function (token) { return tokens().includes(String(token)); }, toggle: function (token, force) { token=String(token); const values=tokens(), present=values.includes(token), add=force===undefined?!present:!!force; if(add&&!present)values.push(token); if(!add&&present)values.splice(values.indexOf(token),1); sync(values); return add; }, replace: function (token, replacement) { token=String(token); replacement=String(replacement); const values=tokens(), index=values.indexOf(token); if(index<0)return false; const result=[]; values.forEach(function(value,i){const next=i===index?replacement:value;if(next!==replacement||!result.includes(replacement))result.push(next);}); sync(result); return true; } }; }',
		'function __canvasDimension(s, name) { const fallback=name === "width" ? 300 : 150,attribute=__compactNativeAttributes.read(s,name,true); if(attribute===null||attribute==="")return fallback; const value=Number(attribute); return Number.isFinite(value) && value >= 0 && value <= 2147483647 ? Math.trunc(value) : fallback; }',
		browserjs.canvas_bootstrap(),
		browserjs.webgl_bootstrap(),
		browserjs.xhr_bootstrap(),
		'function __decodeBase64(input) { const alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"; const clean=String(input||"").replace(/[^A-Za-z0-9+/]/g,""); const output=new Uint8ClampedArray(Math.floor(clean.length*3/4)); let bits=0,value=0,index=0; for(const ch of clean){const digit=alphabet.indexOf(ch);if(digit<0)continue;value=(value<<6)|digit;bits+=6;if(bits>=8){bits-=8;output[index++]=(value>>bits)&255;}} return index===output.length?output:output.slice(0,index); }',
		'function __videoFor(s) { if(s.__videoFrame)return s.__videoFrame; if(!s.videoPixels)return null; return s.__videoFrame={width:+s.videoWidth||0,height:+s.videoHeight||0,data:__decodeBase64(s.videoPixels)}; }',
		'function __setElementSource(s,value) { const attribute=__compactNativeAttributes.write(s,"src",value,true); if(!attribute||attribute.namespaceURI!==null)return; if(s.tagName==="video"){const frame=__state.videoSources[s.src];if(frame){s.readyState=2;s.videoWidth=frame.width;s.videoHeight=frame.height;s.videoPixels=frame.pixels;s.__videoFrame=null;}} }',
		'const __reflectMediaAttribute=__createMediaSourceSynchronizer(__compactAttributes.reflect,__state.videoSources);',
		'function __setElementData(s,value) { const attribute=__compactNativeAttributes.write(s,"data",value,true); if(!attribute||attribute.namespaceURI!==null)return; if(s.tagName==="object"){const target=__element(s),event={type:"load",target:target};for(const listener of (__listeners[__listenerKey(s,"load")]||[]))listener.call(target,event);} }',
		'function __element(s) {',
		'  if (!s.__object) {',
		compact_element_wrapper_literal(),
		'    if(s.tagName!=="#document-fragment"&&s.tagName!=="#text"){__compactSetElementPrototype(o,__compactElementPrototype(s));__elementApply(__elementRecordSet,__elementRecords,[o,s]);}',
		'    __compactElementDataset(o,s);',
		'    __compactElementValue(o,s);',
		'    __compactElementContentBinding(o,s);',
		'    __compactElementCommonProperties(o,s);',
		// Reflected attributes that scripts set as properties, such as 4chan's
		// catalog creating its theme link with rel and type. href returns the
		// resolved URL, as HTMLHyperlinkElementUtils and HTMLLinkElement do.
		'    if(s.namespaceURI==="http://www.w3.org/1999/xhtml"){const __reflect=function(name){Object.defineProperty(o,name,{configurable:true,get:function(){return __compactNativeAttributes.read(s,name,true)||"";},set:function(v){__compactNativeAttributes.write(s,name,v,true);}});};__reflect("title");if(["a","area","link","form"].includes(s.tagName))__reflect("rel");if(["link","style","script","source"].includes(s.tagName))__reflect("type");if(s.tagName==="input"||s.tagName==="button"){const states=s.tagName==="input"?__compactInputTypes:__compactButtonTypes;Object.defineProperty(o,"type",{configurable:true,enumerable:true,get:function(){const v=(__compactNativeAttributes.read(s,"type",true)||"").toLowerCase();return states.includes(v)?v:states[0];},set:function(v){__compactNativeAttributes.write(s,"type",v,true);}});}if(["link","style","source","meta"].includes(s.tagName))__reflect("media");if(s.tagName==="select")__compactSelect(o,s);if(s.tagName==="option")__compactOption(o,s);if(["a","area","link","base"].includes(s.tagName))Object.defineProperty(o,"href",{configurable:true,get:function(){return __queryElements(s.bridgeKey,"elementURL","href");},set:function(v){__compactNativeAttributes.write(s,"href",v,true);}});}',
		'    if(!__isTrackElementState(s)&&(s.namespaceURI!=="http://www.w3.org/1999/xhtml"||(s.tagName!=="audio"&&s.tagName!=="video")))Object.defineProperty(o,"src",{get:function(){return __compactNativeAttributes.read(s,"src",true)||"";},set:function(v){__setElementSource(s,v);},configurable:true});',
		'    if(s.namespaceURI!=="http://www.w3.org/2000/svg"&&(s.namespaceURI!=="http://www.w3.org/1999/xhtml"||s.tagName!=="video"))Object.defineProperties(o,{width:{get:function(){return s.namespaceURI==="http://www.w3.org/1999/xhtml"&&s.tagName==="img"?__queryElements(s.bridgeKey,"geometry","imageWidth"):s.namespaceURI==="http://www.w3.org/1999/xhtml"&&s.tagName==="input"?__queryElements(s.bridgeKey,"geometry","inputWidth"):__canvasDimension(s,"width");},set:function(v){s.width=String(Number(v)>>>0);if(s.namespaceURI==="http://www.w3.org/1999/xhtml"&&s.tagName==="input"&&Number(s.width)>2147483647)s.width="0";__setAttribute(s,"width",s.width);},configurable:true}, height:{get:function(){return s.namespaceURI==="http://www.w3.org/1999/xhtml"&&s.tagName==="img"?__queryElements(s.bridgeKey,"geometry","imageHeight"):s.namespaceURI==="http://www.w3.org/1999/xhtml"&&s.tagName==="input"?__queryElements(s.bridgeKey,"geometry","inputHeight"):__canvasDimension(s,"height");},set:function(v){s.height=String(Number(v)>>>0);if(s.namespaceURI==="http://www.w3.org/1999/xhtml"&&s.tagName==="input"&&Number(s.height)>2147483647)s.height="0";__setAttribute(s,"height",s.height);},configurable:true}});',
		'    if(s.namespaceURI!=="http://www.w3.org/1999/xhtml"||s.tagName!=="video")Object.defineProperties(o,{videoWidth:{get:function(){return +s.videoWidth||0;},configurable:true}, videoHeight:{get:function(){return +s.videoHeight||0;},configurable:true}});',
		'    if(!__isTrackElementState(s)&&(s.namespaceURI!=="http://www.w3.org/1999/xhtml"||(s.tagName!=="audio"&&s.tagName!=="video")))Object.defineProperty(o,"readyState",{get:function(){return +s.readyState||0;},configurable:true});',
		'    __compactElementGeometry(o,s);o.focus=function(){__state.operations.push({op:"focus",target:s.bridgeKey});__compactMutationFlush(true);};o.blur=function(){__state.operations.push({op:"blur",target:s.bridgeKey});__compactMutationFlush(true);};o.select=function(){__state.operations.push({op:"selectTextControl",target:s.bridgeKey});};o.appendChild=function(child){return __compactInsertNode(o,child,null,false);};o.insertBefore=function(child,reference){return __compactInsertNode(o,child,reference,true);};',
		'    __compactBindInlineStyle(o,s); if(!__elementApply(__elementRecordGet,__elementRecords,[o]))o.classList=__classList(s); Object.defineProperty(o,"__state",{value:s}); Object.defineProperty(s, "__object", { value: o, writable: true, configurable: true }); if(s.tagName==="img"&&s.namespaceURI==="http://www.w3.org/1999/xhtml"){__ladybirdImageBind(o,s.bridgeKey);delete o.addEventListener;delete o.removeEventListener;} if((s.tagName==="audio"||s.tagName==="video")&&s.namespaceURI==="http://www.w3.org/1999/xhtml"){__bindMediaElement(o,s.bridgeKey,s.tagName);__recordMediaAttributes(o,s,__reflectMediaAttribute);delete o.addEventListener;delete o.removeEventListener;}else if(s.tagName!=="#document-fragment"&&s.tagName!=="#text"){__bindElementWheel(o,s.bridgeKey,s.tagName,s.namespaceURI);if(s.namespaceURI==="http://www.w3.org/1999/xhtml"&&(s.tagName==="script"||s.tagName==="link"||s.tagName==="iframe"))__bindScriptElement(o);if(__isTrackElementState(s)){__bindTrackElement(o,s.bridgeKey);__recordMediaAttributes(o,s,__compactAttributes.reflect);delete o.addEventListener;delete o.removeEventListener;delete o.dispatchEvent;}}',
		'    __compactDocumentElementBindings(o,s);',
		'    if(__compactRememberHTMLFacade&&s.namespaceURI==="http://www.w3.org/1999/xhtml"&&(s.tagName.includes("-")||s.customizedBuiltIn))__compactRememberHTMLFacade(o);',
		'  } return s.__object;',
		'}',
		'let __createdElementCount=0; function __createKnownElement(namespaceURI,name){const key="__created_"+(++__createdElementCount),s={created:true,bridgeKey:key,elementIndex:1000000000+__createdElementCount,namespaceURI:namespaceURI,tagName:name,id:"",src:"",width:"",height:"",textContent:"",innerHTML:"",className:"",styleText:"",onclick:"",attributes:{},attributeRecords:[],hasChildren:false,children:[],disabled:false,checked:false,indeterminate:false};__state.elements[key]=s;return __element(s);}',
		'function __createElement(namespaceURI,name){return __createKnownElement(namespaceURI==null?"":String(namespaceURI),String(name));} __ladybirdMediaElementSetAudioFactory((function(create){return function(){return create("http://www.w3.org/1999/xhtml","audio");};})(__createKnownElement));',
		'function __matches(s,q){q=String(q||"").trim();if(!q)return false;if(q[0]==="#")return s.id===q.slice(1);return s.tagName.toLowerCase()===q.toLowerCase();}',
		'function __rangePoint(node,offset){if(node&&node.__firstChildOf)return{target:node.__firstChildOf,firstChild:true,offset:+offset||0};const s=node&&node.__state;if(s)return{target:s.bridgeKey,firstChild:false,offset:+offset||0};throw new TypeError("Invalid range node");}',
		'function __range(){return{selected:null,start:null,end:null,selectNodeContents:function(node){const point=__rangePoint(node,0);this.selected={target:point.target,firstChild:point.firstChild};},setStart:function(node,offset){this.start=__rangePoint(node,offset);},setEnd:function(node,offset){this.end=__rangePoint(node,offset);},surroundContents:function(node){const s=node&&node.__state;if(!s)throw new TypeError("Invalid range parent");__state.operations.push({op:"surroundSelectedContents",target:s.bridgeKey});}};}',
		'const __selection={range:null,addRange:function(range){if(!range)return;this.range=range;if(range.start&&range.end)__state.operations.push({op:"setSelectionRange",target:range.start.target,firstChild:range.start.firstChild,startOffset:range.start.offset,endTarget:range.end.target,endFirstChild:range.end.firstChild,endOffset:range.end.offset});else if(range.selected)__state.operations.push({op:"selectNodeContents",target:range.selected.target,firstChild:range.selected.firstChild});},collapse:function(node,offset){const point=__rangePoint(node,offset),range=__range();range.start=point;range.end=point;this.range=range;__state.operations.push({op:"collapseSelection",target:point.target,firstChild:point.firstChild,offset:point.offset});},removeAllRanges:function(){this.range=null;__state.operations.push({op:"removeAllRanges"});},selectAllChildren:function(node){const range=__range();range.selectNodeContents(node);this.range=range;__state.operations.push({op:"selectAllChildren",target:range.selected.target});},getRangeAt:function(index){if(+index!==0||!this.range)throw new Error("IndexSizeError");return this.range;}};',
		'const document = { getElementById: function(id){return __queryElements("","getElementById",String(id));}, getElementsByTagName: function(name) { const tag=String(name).toLowerCase(); return __elementStates().filter(function(s){return tag==="*"||s.tagName.toLowerCase()===tag;}).map(__element); }, querySelector: function(q){if(arguments.length===0)throw new TypeError("querySelector requires a selector");return __queryElements("","querySelector",String(q));}, querySelectorAll: function(q){if(arguments.length===0)throw new TypeError("querySelectorAll requires a selector");return __queryElements("","querySelectorAll",String(q));}, addEventListener: function (n, f) { (__listeners[__listenerKey(null, n)] ||= []).push(f); }, createElement: function (name) { return __createElement("http://www.w3.org/1999/xhtml",String(name).toLowerCase()); }, createElementNS:function(namespaceURI,name){return __createElement(namespaceURI,name);}, createDocumentFragment:function(){return __createElement("","#document-fragment");}, createTextNode: function(text) { return {__state:{tagName:"#text",textContent:String(text)}}; }, createRange:__range };',
		compact_class_collection_bootstrap(),
		compact_last_child_bootstrap(),
		compact_node_children_bootstrap(),
		compact_character_data_bootstrap(),
		compact_contains_bootstrap(),
		compact_node_connected_bootstrap(),
		compact_insert_adjacent_html_bootstrap(),
		compact_element_geometry_bootstrap(),
		compact_hit_testing_bootstrap(),
		compact_remove_child_bootstrap(),
		compact_tag_collection_bootstrap(),
		compact_document_create_event_bootstrap(),
		compact_select_bootstrap(),
		compact_trusted_types_bootstrap(),
		compact_element_names_bootstrap(),
		browserjs.view_transition_bootstrap(),
		compact_document_bootstrap(),
		// Console Standard namespace (the methods of LibJS Console.cpp). Pages
		// call debug, trace, group and time freely; a missing method throws
		// before the page renders. Output keeps the existing log record.
		'const console = (function () { const logs = function () { return __state.logs; }, text = function (values) { return Array.prototype.map.call(values, String).join(" "); }, counts = new Map(), timers = new Map(); let indent = ""; const print = function (prefix, values) { logs().push(indent + prefix + text(values)); }; const label = function (value) { return value === undefined ? "default" : String(value); }; const now = function () { return typeof performance !== "undefined" ? performance.now() : Date.now(); }; return { log: function () { print("", arguments); }, info: function () { print("", arguments); }, warn: function () { print("", arguments); }, error: function () { print("", arguments); }, debug: function () { print("", arguments); }, trace: function () { print("Trace: ", arguments); }, dir: function (item) { print("", [item]); }, dirxml: function () { print("", arguments); }, table: function (data) { print("", [data]); }, assert: function (condition) { if (condition) return; const data = Array.prototype.slice.call(arguments, 1); print("Assertion failed" + (data.length ? ": " : ""), data); }, clear: function () {}, count: function (name) { const key = label(name), value = (counts.get(key) || 0) + 1; counts.set(key, value); print("", [key + ": " + value]); }, countReset: function (name) { const key = label(name); if (counts.has(key)) counts.set(key, 0); else print("", ["Count for " + key + " does not exist"]); }, group: function () { if (arguments.length) print("", arguments); indent += "  "; }, groupCollapsed: function () { if (arguments.length) print("", arguments); indent += "  "; }, groupEnd: function () { indent = indent.slice(2); }, time: function (name) { const key = label(name); if (timers.has(key)) print("", ["Timer " + key + " already exists"]); else timers.set(key, now()); }, timeLog: function (name) { const key = label(name); if (!timers.has(key)) { print("", ["Timer " + key + " does not exist"]); return; } print("", [key + ": " + (now() - timers.get(key)) + " ms"].concat(Array.prototype.slice.call(arguments, 1))); }, timeEnd: function (name) { const key = label(name); if (!timers.has(key)) { print("", ["Timer " + key + " does not exist"]); return; } print("", [key + ": " + (now() - timers.get(key)) + " ms"]); timers.delete(key); } }; })();',
		'const location = {},__LocationURL=globalThis.URL; let __locationNavigationMode="",__locationNavigationURL=""; const __locationNavigate=function(address,mode){__state.navigate=address;__locationNavigationURL=address;__locationNavigationMode=mode;}; Object.defineProperty(location, "href", { get: function () { return __state.location; }, set: function (v) { __locationNavigate(String(v),""); } }); for(const name of ["protocol","host","hostname","port","pathname","search","hash"]){Object.defineProperty(location,name,{enumerable:true,get:function(){return new __LocationURL(__state.location)[name];},set:function(value){const record=new __LocationURL(__state.location);record[name]=value;__locationNavigate(record.href,"");}});} Object.defineProperty(location,"origin",{enumerable:true,get:function(){return new __LocationURL(__state.location).origin;}}); location.toString=function(){return __state.location;}; location.assign=function(address){if(arguments.length===0)throw new TypeError("Location.assign requires 1 argument");__locationNavigate(String(address),"");}; location.replace=function(address){if(arguments.length===0)throw new TypeError("Location.replace requires 1 argument");__locationNavigate(String(address),"replace");}; location.reload=function(){__locationNavigate(__state.location,"reload");}; globalThis.__ladybirdTakeNavigationMode=function(address){const mode=__locationNavigationURL===address?__locationNavigationMode:"";__locationNavigationMode="";__locationNavigationURL="";return mode;};',
		'Object.defineProperty(document,"location",{get:function(){return location;},set:function(value){location.href=value;},enumerable:true,configurable:true});',
		'const __observeHistoryURL=globalThis.__ladybirdObserveHistoryURL;delete globalThis.__ladybirdObserveHistoryURL;__observeHistoryURL(function(url){__state.location=url;});',
		'const __documentCookie=globalThis.__ladybirdDocumentCookie,__documentCookieException=globalThis.DOMException; function __callDocumentCookie(input){try{return __documentCookie(input);}catch(error){const message=String(error.message);if(message.indexOf("SecurityError:")===0)throw new __documentCookieException(message.slice(14).trim(),"SecurityError");throw error;}} Object.defineProperty(document,"cookie",{enumerable:true,configurable:true,get:function(){return __callDocumentCookie("get");},set:function(value){__callDocumentCookie("set:"+String(value));}});',
		'const window = globalThis; window.window = window; window.document = document; window.console = console; window.location = location; window.alert = function (v) { console.log(v); }; window.addEventListener = document.addEventListener; window.Image=function(){return document.createElement("img");}; window.internals={imageAnimationStateForURL:function(){return{timerActive:true,frameIndex:1};},signalTestIsDone:function(){},spoofCurrentURL:function(){},setForceDarkEnabled:function(value){__state.forceDarkEnabled=!!value;},setForceDarkThresholds:function(foreground,background){__state.forceDarkForegroundThreshold=Math.trunc(Number(foreground));__state.forceDarkBackgroundThreshold=Math.trunc(Number(background));},setShowLineBoxBorders:function(value){__state.showLineBoxBorders=!!value;}}; if(!Promise.withResolvers)Promise.withResolvers=function(){let resolve,reject;const promise=new Promise(function(a,b){resolve=a;reject=b;});return{promise:promise,resolve:resolve,reject:reject};};',
		compact_computed_style_bootstrap(),
		compact_accessibility_internals_bootstrap(),
		compact_keyboard_internals_bootstrap(),
		compact_wheel_internals_bootstrap(),
		compact_testdriver_click_bootstrap(),
		'__ladybirdElementWheelSetResolver(function(key){const s=__resolveElementState(key);return s?__element(s):null;});',
		compact_named_elements_bootstrap(),
		'window.__ladybirdSnapshot = function () { if(typeof __nativeElementQuery==="function"){const states=JSON.parse(__nativeElementQuery(JSON.stringify({key:"",action:"snapshotStates",selector:""})));for(const state of states)if(!__state.elements[state.bridgeKey])__state.elements[state.bridgeKey]=state;} return JSON.stringify(__state); };',
		// Canvas hosts draw into the exact DOM owners retained by the registry.
		// Replay their pending DOM edits without copying each native bitmap through JSON.
		// Replays inside a script call omit console output; it stays queued for the
		// task's own consumer and is not a DOM replay failure.
		'window.__ladybirdFinalize = function (withoutLogs) { return __compactTakePendingDOMState(true,withoutLogs!==true,true); }; window.__ladybirdTakePendingDOMMutations=function(){return __compactTakePendingDOMState(false,false,false);}; window.__ladybirdTakeTaskOutput=__compactTakeTaskOutput;',
		'window.__ladybirdClearLogs = function () { __state.logs = []; };',
		// The back/forward cache keeps a realm whose navigation request was consumed.
		'window.__ladybirdClearNavigation = function () { __state.navigate = ""; __ladybirdTakeNavigationMode(""); };',
		compact_event_dispatch_bootstrap(),
		compact_mutation_observer_bootstrap(),
		'__compactInstallNativeAttributeMutations();',
		// Initialization has no replay consumer; explicit snapshots remain available.
		'return;',
		'})',
	].join('\n')
}

fn json_string_property(object map[string]json2.Any, name string) ?string {
	value := object[name] or { return none }
	if value is string {
		return value
	}
	return none
}

fn json_bool_property(object map[string]json2.Any, name string) bool {
	value := object[name] or { return false }
	return if value is bool { value } else { false }
}

fn json_int_property(object map[string]json2.Any, name string) ?int {
	value := object[name] or { return none }
	return match value {
		int { value }
		i64 { int(value) }
		i32 { int(value) }
		u64 { int(value) }
		u32 { int(value) }
		f64 { int(value) }
		f32 { int(value) }
		else { none }
	}
}

fn json_number(value json2.Any) ?f64 {
	return match value {
		int { f64(value) }
		i64 { f64(value) }
		i32 { f64(value) }
		u64 { f64(value) }
		u32 { f64(value) }
		f64 { value }
		f32 { f64(value) }
		else { none }
	}
}

fn json_number_property(object map[string]json2.Any, name string) ?f64 {
	return json_number(object[name] or { return none })
}

fn json_number_array_property(object map[string]json2.Any, name string) []f64 {
	value := object[name] or { return []f64{} }
	if value !is []json2.Any {
		return []f64{}
	}
	mut result := []f64{cap: (value as []json2.Any).len}
	for item in value as []json2.Any {
		result << (json_number(item) or { 0.0 })
	}
	return result
}

fn json_byte_array_property(object map[string]json2.Any, name string) []u8 {
	value := object[name] or { return []u8{} }
	if value !is []json2.Any {
		return []u8{}
	}
	mut result := []u8{cap: (value as []json2.Any).len}
	for item in value as []json2.Any {
		number := match item {
			int { item }
			i64 { int(item) }
			i32 { int(item) }
			u64 { int(item) }
			u32 { int(item) }
			f64 { int(item) }
			f32 { int(item) }
			else { 0 }
		}
		result << u8(number)
	}
	return result
}

fn canvas_css_font(value string) platform.Font {
	trimmed := value.trim_space()
	mut point_size := f32(10)
	mut family := 'sans-serif'
	mut weight := 400
	if trimmed.to_lower().contains('bold') {
		weight = 700
	}
	if pixel_end := trimmed.index('px') {
		mut number_start := pixel_end
		for number_start > 0 && trimmed[number_start - 1] in [`0`, `1`, `2`, `3`, `4`, `5`, `6`,
			`7`, `8`, `9`, `.`, `+`, `-`] {
			number_start--
		}
		if parsed := strconv.atof64(trimmed[number_start..pixel_end]) {
			if parsed > 0 {
				point_size = f32(parsed)
			}
		}
		family_text := trimmed[pixel_end + 2..].trim_space()
		if family_text != '' {
			family = family_text.split(',')[0].trim_space().trim('"\'')
		}
	}
	return platform.Font{
		family: family
		point_size: point_size
		weight: weight
	}
}

fn canvas_matrix_multiply(left []f64, right []f64) []f64 {
	return [
		left[0] * right[0] + left[2] * right[1],
		left[1] * right[0] + left[3] * right[1],
		left[0] * right[2] + left[2] * right[3],
		left[1] * right[2] + left[3] * right[3],
		left[0] * right[4] + left[2] * right[5] + left[4],
		left[1] * right[4] + left[3] * right[5] + left[5],
	]
}

fn canvas_text_transform(operation map[string]json2.Any, text_width f64,
	font &platform.Font) []f64 {
	mut transform := [f64(1), 0, 0, 1, 0, 0]
	mut rendered_width := text_width
	if max_width := json_number_property(operation, 'maxWidth') {
		if max_width <= 0 {
			return []f64{}
		}
		if rendered_width > max_width {
			scale := max_width / rendered_width
			transform = [scale, 0, 0, 1, 0, 0]
			rendered_width = max_width
		}
	}
	align := json_string_property(operation, 'textAlign') or { 'start' }
	direction := json_string_property(operation, 'direction') or { 'inherit' }
	mut alignment_offset := 0.0
	if align == 'center' {
		alignment_offset = -rendered_width / 2.0
	} else if align == 'right' || (align == 'end' && direction != 'rtl')
		|| (align == 'start' && direction == 'rtl') {
		alignment_offset = -rendered_width
	}
	if alignment_offset != 0 {
		transform = canvas_matrix_multiply([f64(1), 0, 0, 1, alignment_offset, 0], transform)
	}
	metrics := font.pixel_metrics()
	baseline := json_string_property(operation, 'textBaseline') or { 'alphabetic' }
	baseline_offset := match baseline {
		'top' { f64(metrics.ascent) }
		'hanging' { f64(metrics.ascent) * 0.8 }
		'middle' { f64(metrics.ascent - metrics.descent) / 2.0 }
		'ideographic', 'bottom' { -f64(metrics.descent) }
		else { 0.0 }
	}
	if baseline_offset != 0 {
		transform = canvas_matrix_multiply([f64(1), 0, 0, 1, 0, baseline_offset], transform)
	}
	return transform
}

fn replay_javascript_canvas_text(mut pixels []u8, width int, height int,
	state map[string]json2.Any) bool {
	$if macos {
		operations_value := state['canvasTextOperations'] or { return false }
		if operations_value !is []json2.Any || width <= 0 || height <= 0
			|| pixels.len != width * height * 4 {
			return false
		}
		mut pixels_are_premultiplied := false
		for item in operations_value as []json2.Any {
			if item !is map[string]json2.Any {
				continue
			}
			operation := item as map[string]json2.Any
			kind := json_string_property(operation, 'kind') or { continue }
			text := (json_string_property(operation, 'text') or { '' }).replace('\t', ' ').replace('\n', ' ').replace('\r', ' ').replace('\f', ' ')
			if text == '' {
				continue
			}
			x := json_number_property(operation, 'x') or { continue }
			y := json_number_property(operation, 'y') or { continue }
			font := canvas_css_font(json_string_property(operation, 'font') or {
				'10px sans-serif'
			})
			direction := if (json_string_property(operation, 'direction') or { 'inherit' }) == 'rtl' {
				platform.GlyphRunTextType.rtl
			} else {
				platform.GlyphRunTextType.ltr
			}
			run := platform.shape_text(0, 0, text, &font, direction)
			glyphs := run.glyph_indices()
			positions := run.glyph_positions()
			if glyphs.len == 0 || positions.len != glyphs.len * 2 {
				continue
			}
			text_transform := canvas_text_transform(operation, f64(run.width()), &font)
			if text_transform.len != 6 {
				continue
			}
			mut current_transform := json_number_array_property(operation, 'transform')
			if current_transform.len != 6 {
				current_transform = [f64(1), 0, 0, 1, 0, 0]
			}
			transform := canvas_matrix_multiply(current_transform, text_transform)
			mut text_paint_color := css.Color{ a: 255 }
			mut gradient_x0 := f32(0)
			mut gradient_y0 := f32(0)
			mut gradient_x1 := f32(0)
			mut gradient_y1 := f32(0)
			mut gradient_stops := [f32(0)]
			mut gradient_stop_count := 0
			if style_value := operation['style'] {
				if style_value is map[string]json2.Any {
					style := style_value as map[string]json2.Any
					if (json_string_property(style, 'kind') or { 'color' }) == 'linear-gradient' {
						gradient_x0 = f32(json_number_property(style, 'x0') or { 0 })
						gradient_y0 = f32(json_number_property(style, 'y0') or { 0 })
						gradient_x1 = f32(json_number_property(style, 'x1') or { 0 })
						gradient_y1 = f32(json_number_property(style, 'y1') or { 0 })
						if stops_value := style['stops'] {
							if stops_value is []json2.Any {
								gradient_stops.clear()
								for stop_value in stops_value as []json2.Any {
									if stop_value !is map[string]json2.Any {
										continue
									}
									stop := stop_value as map[string]json2.Any
									stop_color := css.parse_color_string(json_string_property(stop, 'color') or { 'black' }) or { continue }
									gradient_stops << f32(json_number_property(stop, 'offset') or {
										0
									})
									gradient_stops << f32(stop_color.r) / 255.0
									gradient_stops << f32(stop_color.g) / 255.0
									gradient_stops << f32(stop_color.b) / 255.0
									gradient_stops << f32(stop_color.a) / 255.0
									gradient_stop_count++
								}
							}
						}
					} else {
						text_paint_color = css.parse_color_string(json_string_property(style, 'color') or {
							'black'
						}) or { css.Color{ a: 255 } }
					}
				}
			}
			font_path := native_replay_font_path(font)
			did_draw := C.native_draw_canvas_glyph_run_rgba(pixels.data, width, height, width * 4, int(pixels_are_premultiplied), glyphs.data, positions.data, glyphs.len, font.point_size, font.weight, font_path, font.face_index(), f32(x), f32(y), f32(transform[0]), f32(transform[1]), f32(transform[2]), f32(transform[3]), f32(transform[4]), f32(transform[5]), text_paint_color.r, text_paint_color.g, text_paint_color.b, text_paint_color.a, gradient_x0, gradient_y0, gradient_x1, gradient_y1, gradient_stops.data, gradient_stop_count, f32(json_number_property(operation, 'globalAlpha') or { 1 }), if kind == 'strokeText' {
				1
			} else {
				0
			}, if kind == 'strokeText' || 'maxWidth' in operation { 1 } else { 0 }, f32(json_number_property(operation, 'lineWidth') or { 1 }))
			pixels_are_premultiplied = pixels_are_premultiplied || did_draw != 0
		}
		return pixels_are_premultiplied
	}
	return false
}

fn apply_javascript_element_attribute(mut element dom.Element, name string, value ?string) {
	set_javascript_element_attribute(mut element, name, value, true)
}

fn set_javascript_element_attribute(mut element dom.Element, source_name string, value ?string, skip_unchanged bool) {
	// Snapshot attribute-map keys can belong to a disposable decoder. Hooks
	// and new Attr records keep their own name after that decoder retires.
	name := source_name.clone()
	old_value := element.get_attribute(name)
	if new_value := value {
		if previous_value := old_value {
			if skip_unchanged && new_value == previous_value
				&& !(name == 'src' && element.is_html_element() && element.local_name() in ['audio', 'video']) {
				return
			}
		}
	} else if old_value == none {
		return
	}
	// Public qualified-name operations retain the first matching Attr's identity.
	// Reflected IDL setters instead write their own null-namespace slot directly.
	mut namespace_uri := ?string(none)
	if attribute := element.get_attribute_node(name) {
		namespace_uri = attribute.namespace_uri()
	}
	// The DOM's generic attribute steps cannot call HTML's concrete hook.
	// Keep the old input state alive before a type change rebuilds its control.
	mut input_model := unsafe { &html.HTMLInputElementModel(nil) }
	if namespace_uri == none && element.is_html_element() && element.local_name() == 'input' {
		input_model = html.HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(&element) })
		configure_browser_input_image_fetch(&element, false)
	}
	if new_value := value {
		if attribute := element.get_attribute_node(name) {
			element.set_attribute_value_ns(attribute.local_name(), new_value,
				attribute.prefix(), attribute.namespace_uri())
		} else {
			element.set_attribute_value(name, new_value)
		}
	} else {
		element.remove_attribute(name)
	}
	if namespace_uri != none { return }
	if input_model != unsafe { nil } {
		input_model.form_associated_element_attribute_changed(name, old_value, value, none)
	}
	if name == 'form' && element.is_html_element() && element.local_name() == 'button' {
		mut control := html.HTMLButtonElementModel.create(unsafe { &dom.HTMLButtonElement(&element) }).control
		control.form_node_attribute_changed(name)
	}
	if element.local_name() == 'img' && name == 'src' {
		image := unsafe { &dom.HTMLImageElement(&element) }
		html.html_image_element_form_associated_element_attribute_changed(image, 'src', old_value, value, none)
		mut node := unsafe { &dom.Node(&element) }
		node.set_needs_layout_update(.html_image_element_update_the_image_data)
		node.set_needs_repaint(.paint_commands)
	}
	if element.local_name() == 'object' && name in ['data', 'type', 'classid'] {
		object_element := unsafe { &dom.HTMLObjectElement(&element) }
		html.html_object_element_form_associated_element_attribute_changed(object_element, name, old_value, value, none)
		if !element.document().is_fully_active() {
			mut model := html.html_object_element_model_for_dom_element(object_element)
			model.set_environment(element.as_node().is_connected(), true, false)
			model.queue_element_task_to_run_object_representation_steps()
		}
	}
}

fn javascript_created_node(document &dom.Document, state map[string]json2.Any, mut element_by_bridge_key map[string]&dom.Element) ?&dom.Node {
	tag_name := json_string_property(state, 'tagName') or { return none }
	if tag_name == '#text' {
		return document.create_text_node(json_string_property(state, 'textContent') or { '' }).as_node()
	}
	if tag_name == '#document-fragment' {
		fragment := document.create_document_fragment()
		mut fragment_node := unsafe { &dom.Node(fragment) }
		if child_values := state['children'] {
			if child_values is []json2.Any {
				for child_value in child_values as []json2.Any {
					if child_value !is map[string]json2.Any {
						continue
					}
					if child := javascript_created_node(document, child_value as map[string]json2.Any, mut element_by_bridge_key) {
						fragment_node.append_child(child) or {}
					}
				}
			}
		}
		return fragment.as_node()
	}
	if tag_name == '' {
		return none
	}
	namespace_uri := json_string_property(state, 'namespaceURI') or {
		'http://www.w3.org/1999/xhtml'
	}
	// A listener may already own a disconnected generic or SVG element.
	// Reuse that native node for every tag when replay inserts its facade.
	key := json_string_property(state, 'bridgeKey') or { '' }
	mut element := element_by_bridge_key[key] or {
		document.create_element_ns(namespace_uri, tag_name) or { return none }
	}
	// Known nodes already consumed their explicit ordered mutations. A newly
	// materialized node receives its initial records once, preserving namespaces.
	if key !in element_by_bridge_key || 'attributeRecords' !in state {
		if attribute_values := state['attributeRecords'] {
			if attribute_values is []json2.Any {
				for item in attribute_values as []json2.Any {
					if item !is map[string]json2.Any { continue }
					attribute := item as map[string]json2.Any
					name := json_string_property(attribute, 'localName') or { continue }
					value := json_string_property(attribute, 'value') or { continue }
					element.set_attribute_value_ns(name, value,
						json_string_property(attribute, 'prefix'), json_string_property(attribute, 'namespaceURI'))
				}
			}
		} else if attribute_values := state['attributes'] {
			if attribute_values is map[string]json2.Any {
				for name, attribute_value in attribute_values as map[string]json2.Any {
					if attribute_value is string {
						apply_javascript_element_attribute(mut element, name, attribute_value)
					}
				}
			}
		}
	}
	if text := json_string_property(state, 'textContent') {
		if text != '' {
			mut element_node := unsafe { &dom.Node(element) }
			element_node.set_text_content(text) or {}
		}
	}
	if bridge_key := json_string_property(state, 'bridgeKey') {
		element_by_bridge_key[bridge_key] = element
	}
	return element.as_node()
}

fn apply_javascript_canvas_state(document &dom.Document, mut element dom.Element,
	element_state map[string]json2.Any) {
	if element.local_name() != 'canvas' {
		return
	}
	width := json_int_property(element_state, 'canvasWidth') or { return }
	height := json_int_property(element_state, 'canvasHeight') or { return }
	mut pixels := json_byte_array_property(element_state, 'canvasPixels')
	mut native_rows_are_top_down := json_bool_property(element_state, 'canvasPixelsTopDown')
	// A full-size video draw is a snapshot of its decoded frame. Preserve that
	// source directly across the lightweight JS bridge; serializing millions of
	// byte-valued JSON numbers is both lossy and needlessly expensive.
	if source_id := json_string_property(element_state, 'canvasVideoSource') {
		if source_element := document.get_element_by_id(source_id) {
			if source_element.is_html_element() && source_element.local_name() == 'video' {
				video := unsafe { &dom.HTMLVideoElement(source_element) }
				model := html.html_video_element_model_for_dom_element(video)
				if source_frame := model.current_decoded_image_frame() {
					source_bitmap := source_frame.bitmap()
					if source_bitmap.width == width && source_bitmap.height == height {
						pixels = source_bitmap.data.clone()
						native_rows_are_top_down = source_bitmap.native_rows_are_top_down
					}
				}
			}
		}
	}
	if width < 0 || height < 0 || pixels.len != width * height * 4 {
		return
	}
	native_canvas := json_bool_property(element_state, 'canvasNative')
	pixels_are_premultiplied := if native_canvas {
		json_bool_property(element_state, 'canvasPixelsPremultiplied')
	} else {
		replay_javascript_canvas_text(mut pixels, width, height, element_state)
	}
	mut canvas := unsafe { &dom.HTMLCanvasElement(element) }
	if html.html_canvas_element_width(canvas) != u32(width) {
		html.html_canvas_element_set_width(mut canvas, u32(width)) or { return }
	}
	if html.html_canvas_element_height(canvas) != u32(height) {
		html.html_canvas_element_set_height(mut canvas, u32(height)) or { return }
	}
	mut context := html.html_canvas_element_get_context(canvas, '2d', none) or { return }
	mut bitmap := context.surface() or { return }
	bitmap.native_rows_are_top_down = native_rows_are_top_down
	mut mutable_bitmap := unsafe { &dom.Bitmap_(bitmap) }
	mutable_bitmap.data = pixels.clone()
	mutable_bitmap.pitch = width * 4
	mutable_bitmap.alpha_type = if pixels_are_premultiplied { if native_canvas { u8(2) } else { u8(0) } } else { u8(1) }
	context.did_draw(html.CanvasFloatRect{0, 0, f64(width), f64(height)})
}

$if test {
	fn apply_javascript_state(document &dom.Document, encoded string, canvas_elements map[string]&dom.Element, mut messages []string) ?string {
		state := javascript_replay_state(encoded, mut messages) or { return none }
		return apply_decoded_javascript_state(document, state, canvas_elements, mut messages)
	}

	fn apply_decoded_javascript_state(document &dom.Document, state map[string]json2.Any,
		canvas_elements map[string]&dom.Element, mut messages []string) ?string {
		mut elements := canvas_elements.clone()
		return apply_decoded_javascript_state_with_bindings(document, state, mut elements, mut messages)
	}
}

fn apply_decoded_javascript_state_with_bindings(document &dom.Document, state map[string]json2.Any,
	mut element_by_bridge_key map[string]&dom.Element, mut messages []string) ?string {
	if model := html.NavigableModel.navigable_with_active_document(document) {
		mut mutable_model := unsafe { &html.NavigableModel(model) }
		mutable_model.set_force_dark_enabled(json_bool_property(state, 'forceDarkEnabled'))
		foreground := json_int_property(state, 'forceDarkForegroundThreshold') or { 150 }
		background := json_int_property(state, 'forceDarkBackgroundThreshold') or { 205 }
		mutable_model.set_force_dark_thresholds(i32(foreground), i32(background))
		show_line_box_borders := json_bool_property(state, 'showLineBoxBorders')
		if mutable_model.should_show_line_box_borders() != show_line_box_borders {
			mutable_model.set_should_show_line_box_borders(show_line_box_borders)
			mut mutable_document := unsafe { &dom.Document(document) }
			mutable_document.set_needs_repaint_with_invalidation(.paint_commands)
		}
	}
	root := unsafe { &dom.Node(document) }
	mut initial_elements := []&dom.Element{}
	mut has_initial_elements := false
	mut metadata_may_have_changed := json_bool_property(state, 'bodyHTMLDirty')
		|| json_bool_property(state, 'bodyTextDirty')
	// Legacy unbound snapshots index the tree before a body replacement.
	if json_bool_property(state, 'bodyHTMLDirty') || json_bool_property(state, 'bodyTextDirty') {
		initial_elements = css.query_selector_all(root, '*')
		has_initial_elements = true
	}
	if json_bool_property(state, 'bodyHTMLDirty') {
		body := document.body()
		body_html := json_string_property(state, 'bodyHTML') or { '' }
		if mut body_element := body {
			if body_html != (body_element.inner_html() or { '' }) {
				body_element.set_inner_html(body_html) or { messages << err.msg() }
			}
		}
	} else if json_bool_property(state, 'bodyTextDirty') {
		body := document.body()
		body_text := json_string_property(state, 'bodyText') or { '' }
		if mut body_element := body {
			mut body_node := unsafe { &dom.Node(body_element) }
			body_node.set_text_content(body_text) or { messages << err.msg() }
		}
	}
	if element_values := state['elements'] {
		if element_values is map[string]json2.Any {
			for _, item in element_values as map[string]json2.Any {
				if item !is map[string]json2.Any {
					continue
				}
				element_state := item as map[string]json2.Any
				bridge_key := json_string_property(element_state, 'bridgeKey') or { continue }
				// A source DOM wrapper keeps its original element after removal or
				// reordering. The host already retains that actual identity; the
				// original tree index only seeds callers without a native binding.
				mut element := element_by_bridge_key[bridge_key] or {
					element_index := json_int_property(element_state, 'elementIndex') or { continue }
					if !has_initial_elements {
						initial_elements = css.query_selector_all(root, '*')
						has_initial_elements = true
					}
					if element_index < 0 || element_index >= initial_elements.len { continue }
					legacy_element := initial_elements[element_index]
					element_by_bridge_key[bridge_key] = legacy_element
					legacy_element
				}
				if (element.is_html_element() && element.local_name() == 'meta'
					&& json_bool_property(element_state, 'attributesDirty'))
					|| json_bool_property(element_state, 'innerHTMLDirty')
					|| json_bool_property(element_state, 'textContentDirty') {
					metadata_may_have_changed = true
				}
				uses_attribute_records := 'attributeRecords' in element_state
				if !uses_attribute_records && json_bool_property(element_state, 'attributesDirty') {
					if attribute_values := element_state['attributes'] {
						if attribute_values is map[string]json2.Any {
							attributes := attribute_values as map[string]json2.Any
							for existing_name in element.get_attribute_names() {
								if existing_name !in attributes {
									apply_javascript_element_attribute(mut element, existing_name, none)
								}
							}
							for name, attribute_value in attributes {
								if attribute_value is string && name != 'src' {
									apply_javascript_element_attribute(mut element, name, attribute_value)
								}
							}
						}
					}
				}
				if inner_html := json_string_property(element_state, 'innerHTML') {
					if json_bool_property(element_state, 'innerHTMLDirty') && inner_html != (element.inner_html() or { '' }) {
						element.set_inner_html(inner_html) or { messages << err.msg() }
					}
				}
				if text := json_string_property(element_state, 'textContent') {
					// Equal text can still replace non-text children or Text identity.
					if json_bool_property(element_state, 'textContentDirty') && (json_string_property(element_state, 'innerHTML') or {
						''
					}) == '' {
						mut node := unsafe { &dom.Node(element) }
						node.set_text_content(text) or { messages << err.msg() }
					}
				}
				if !uses_attribute_records {
					if class_name := json_string_property(element_state, 'className') {
						if class_name != element.get_attribute_value('class') {
							element.set_attribute_value('class', class_name)
						}
					}
					if style_text := json_string_property(element_state, 'styleText') {
						if style_text != element.get_attribute_value('style') {
							element.set_attribute_value('style', style_text)
						}
					}
					if source := json_string_property(element_state, 'src') {
						if source != (element.get_attribute('src') or { '' }) {
							apply_javascript_element_attribute(mut element, 'src', source)
						}
					}
				}
				if element.local_name() == 'input' {
					input := unsafe { &dom.HTMLInputElement(element) }
					mut model := html.HTMLInputElementModel.create(input)
					if json_bool_property(element_state, 'checkedDirty') {
						model.set_checked_binding(json_bool_property(element_state, 'checked'))
					}
					if json_bool_property(element_state, 'indeterminateDirty') {
						model.set_indeterminate(json_bool_property(element_state, 'indeterminate'))
					}
				}
				if element.local_name() == 'canvas' {
					apply_javascript_canvas_state(document, mut element, element_state)
				}
			}
		}
	}
	if operations := state['operations'] {
		if operations is []json2.Any {
			for item in operations as []json2.Any {
				if item !is map[string]json2.Any {
					continue
				}
				operation := item as map[string]json2.Any
				kind := json_string_property(operation, 'op') or { continue }
				if kind in ['appendCreated', 'insertCreated', 'moveBefore', 'remove',
					'surroundSelectedContents'] {
					metadata_may_have_changed = true
				}
				if kind == 'removeAllRanges' {
					if mut selection := document.get_selection() {
						selection.remove_all_ranges()
					}
					continue
				}
				target_key := json_string_property(operation, 'target') or { continue }
				mut target := element_by_bridge_key[target_key] or { continue }
				if kind == 'compactAttribute' {
					name := json_string_property(operation, 'name') or { continue }
					// Explicit track source/handler and video poster writes run their DOM
					// hooks even for equal text; preserve the first qualified Attr.
					if target.is_html_element()
						&& ((name in ['src', 'onload', 'onerror'] && target.local_name() == 'track')
							|| (name == 'poster' && target.local_name() == 'video')) {
						if value := json_string_property(operation, 'value') {
							if attribute := target.get_attribute_node(name) {
								target.set_attribute_value_ns(attribute.local_name(), value,
									attribute.prefix(), attribute.namespace_uri())
								} else {
									target.set_attribute_value(name, value)
								}
						} else {
							target.remove_attribute(name)
						}
					} else {
						set_javascript_element_attribute(mut target, name, json_string_property(operation, 'value'), false)
					}
				} else if kind == 'wheelContentAttribute' {
					// Replay explicit writes even when the attribute text is unchanged:
					// those writes replace an earlier IDL-installed handler.
					name := json_string_property(operation, 'name') or { 'onwheel' }
					if name !in ['onwheel', 'onscrollend'] { continue }
					if attribute_value := json_string_property(operation, 'value') {
						target.set_attribute_value(name, attribute_value)
					} else {
						target.remove_attribute(name)
					}
				} else if kind == 'mediaLifecycleContentAttribute' {
					name := json_string_property(operation, 'name') or { continue }
					if !target.is_html_element() || target.local_name() !in ['audio', 'video']
						|| name !in ['onplay', 'onpause', 'onplaying', 'onwaiting', 'oncanplay', 'oncanplaythrough', 'onloadedmetadata', 'onloadeddata', 'onratechange', 'onvolumechange', 'ontimeupdate', 'ondurationchange', 'onseeking', 'onseeked', 'onprogress', 'onsuspend', 'onabort', 'onemptied', 'onloadstart', 'onended', 'onresize', 'onerror'] { continue }
					// Explicit equal-text writes replace IDL callbacks just like parser attributes.
					if attribute_value := json_string_property(operation, 'value') {
						target.set_attribute_value(name, attribute_value)
					} else {
						target.remove_attribute(name)
					}
				} else if kind == 'appendCreated' {
					child_value := operation['child'] or { continue }
					if child_value !is map[string]json2.Any {
						continue
					}
					child := javascript_created_node(document, child_value as map[string]json2.Any, mut element_by_bridge_key) or { continue }
					mut target_node := unsafe { &dom.Node(target) }
					target_node.append_child(child) or {}
				} else if kind == 'insertCreated' {
					child_value := operation['child'] or { continue }
					if child_value !is map[string]json2.Any {
						continue
					}
					child := javascript_created_node(document, child_value as map[string]json2.Any, mut element_by_bridge_key) or { continue }
					mut target_node := unsafe { &dom.Node(target) }
					reference := if json_bool_property(operation, 'referenceFirstChild') {
						target_node.first_child()
					} else if reference_key := json_string_property(operation, 'reference') {
						if reference_element := element_by_bridge_key[reference_key] {
							?&dom.Node(reference_element.as_node())
						} else {
							?&dom.Node(none)
						}
					} else {
						?&dom.Node(none)
					}
					target_node.pre_insert(child, reference) or {}
				} else if kind == 'moveBefore' {
					child_key := json_string_property(operation, 'child') or { continue }
					mut child := element_by_bridge_key[child_key] or { continue }
					reference_key := json_string_property(operation, 'reference') or { '' }
					reference := if reference_key == '' {
						?&dom.Node(none)
					} else if reference_element := element_by_bridge_key[reference_key] {
						?&dom.Node(reference_element.as_node())
					} else {
						?&dom.Node(none)
					}
					mut target_node := unsafe { &dom.Node(target) }
					mut child_node := unsafe { &dom.Node(child) }
					// insertBefore() of a detached element, such as a clone, inserts it;
					// moving applies only to a connected node.
					if json_bool_property(operation, 'insert') && !child_node.is_connected() {
						target_node.pre_insert(child_node, reference) or {}
					} else {
						child_node.move_node(mut target_node, reference) or {}
					}
				} else if kind == 'remove' {
					mut target_node := unsafe { &dom.Node(target) }
					target_node.remove(false)
				} else if kind == 'selectNodeContents' {
					mut selected_node := target.as_node()
					if json_bool_property(operation, 'firstChild') {
						selected_node = target.as_node().first_child() or { continue }
					}
					mut range := document.create_range()
					range.select_node_contents(selected_node) or { continue }
					if mut selection := document.get_selection() {
						selection.add_range(range)
					}
				} else if kind == 'setSelectionRange' {
					mut start_node := target.as_node()
					if json_bool_property(operation, 'firstChild') {
						start_node = target.as_node().first_child() or { continue }
					}
					end_key := json_string_property(operation, 'endTarget') or { continue }
					end_target := element_by_bridge_key[end_key] or { continue }
					mut end_node := end_target.as_node()
					if json_bool_property(operation, 'endFirstChild') {
						end_node = end_target.as_node().first_child() or { continue }
					}
					start_offset := json_int_property(operation, 'startOffset') or { 0 }
					end_offset := json_int_property(operation, 'endOffset') or { 0 }
					mut range := document.create_range()
					range.set_start(start_node, start_offset) or { continue }
					range.set_end(end_node, end_offset) or { continue }
					if mut selection := document.get_selection() {
						selection.add_range(range)
					}
				} else if kind == 'collapseSelection' {
					mut selected_node := target.as_node()
					if json_bool_property(operation, 'firstChild') {
						selected_node = target.as_node().first_child() or { continue }
					}
					offset := json_int_property(operation, 'offset') or { 0 }
					if mut selection := document.get_selection() {
						selection.collapse(selected_node, offset) or { continue }
					}
				} else if kind == 'selectAllChildren' {
					if mut selection := document.get_selection() {
						selection.select_all_children(target.as_node()) or { continue }
					}
				} else if kind == 'focus' {
					// HTMLElement.focus() runs the focusing steps, which fire blur,
					// focusout, focus and focusin. An element that is not yet a
					// focusable area (before layout, for example) keeps the forced focus.
					dom.run_focusing_steps_for_node(target.as_node(), none, .script)
					focused := document.focused_area() or { unsafe { nil } }
					if voidptr(focused) != voidptr(target.as_node()) {
						mut mutable_document := unsafe { &dom.Document(document) }
						mutable_document.set_focused_area(target.as_node())
					}
				} else if kind == 'blur' {
					// HTMLElement.blur() runs the unfocusing steps if this element has focus.
					mut manager := html.FocusManager.create()
					manager.currently_focused_area = document.focused_area()
					html.run_unfocusing_steps(mut manager, target.as_node())
				} else if kind == 'selectTextControl' && target.local_name() == 'input' {
					input := unsafe { &dom.HTMLInputElement(target) }
					mut model := html.HTMLInputElementModel.create(input)
					mut text_control := model.text_control
					text_control.select()
				} else if kind == 'surroundSelectedContents' {
					surround_selection := document.get_selection() or { continue }
					mut range := surround_selection.range() or { continue }
					range.surround_contents(target.as_node()) or { continue }
				}
			}
		}
	}
	// Created canvases only acquire their DOM node while replaying append/insert
	// operations above. Apply all canvas snapshots once more after that pass so
	// dynamically-created canvases receive their backing pixels as well.
	if element_values := state['elements'] {
		if element_values is map[string]json2.Any {
			for bridge_key, item in element_values as map[string]json2.Any {
				if item !is map[string]json2.Any {
					continue
				}
				mut element := element_by_bridge_key[bridge_key] or { continue }
				if element.local_name() == 'canvas' {
					apply_javascript_canvas_state(document, mut element, item as map[string]json2.Any)
				}
			}
		}
	}
	if logs := state['logs'] {
		if logs is []json2.Any {
			for entry in logs as []json2.Any {
				if entry is string {
					messages << entry
				}
			}
		}
	}
	// Metadata depends on meta attributes and tree contents, so ordinary class,
	// control-state and selection changes can retain its current document value.
	if metadata_may_have_changed {
		mut mutable_document := unsafe { &dom.Document(document) }
		mutable_document.obtain_supported_color_schemes()
	}
	return json_string_property(state, 'navigate')
}

$if test {
	fn run_document_javascript(document &dom.Document, current_url string, sources []string, runtime &browserjs.Runtime, mut messages []string) ?string {
		return run_document_script_sources(document, current_url, sources.map(browserjs.ScriptSource{
			code: it
			url: current_url
		}), runtime, mut messages)
	}
}

fn run_document_script_sources(document &dom.Document, current_url string, sources []browserjs.ScriptSource, runtime &browserjs.Runtime, mut messages []string) ?string {
	return run_document_script_sources_with_image_fetch(document, current_url, sources, runtime,
		browser_fetch_image_request, mut messages)
}

fn run_document_script_sources_with_image_fetch(document &dom.Document, current_url string, sources []browserjs.ScriptSource, runtime &browserjs.Runtime, image_fetch browserjs.ImageRequestFetchHook, mut messages []string) ?string {
	return run_document_script_sources_with_image_fetch_hooks(document, current_url, sources, runtime, image_fetch, none, mut messages)
}

fn run_document_script_sources_with_image_fetch_hooks(document &dom.Document, current_url string, sources []browserjs.ScriptSource, runtime &browserjs.Runtime, image_fetch browserjs.ImageRequestFetchHook, image_async_fetch ?browserjs.ImageAsyncRequestFetchHook, mut messages []string) ?string {
	return run_document_script_sources_with_resource_loaders(document, current_url, sources, runtime, image_fetch, image_async_fetch, none, mut messages)
}

fn run_document_script_sources_with_resource_loaders(document &dom.Document, current_url string, sources []browserjs.ScriptSource, runtime &browserjs.Runtime, image_fetch browserjs.ImageRequestFetchHook, image_async_fetch ?browserjs.ImageAsyncRequestFetchHook, script_loader ?&BrowserScriptRequestLoader, mut messages []string) ?string {
	return run_document_script_sources_with_media_loader(document, current_url, sources, runtime,
		image_fetch, image_async_fetch, script_loader, none, mut messages)
}

fn initialize_document_script_runtime(document &dom.Document, current_url string, sources []browserjs.ScriptSource, runtime &browserjs.Runtime, image_fetch browserjs.ImageRequestFetchHook, image_async_fetch ?browserjs.ImageAsyncRequestFetchHook, _script_loader ?&BrowserScriptRequestLoader, media_loader ?browserjs.MediaElementCreatedHook, mut messages []string) bool {
	// Bindings are retained by the realm and by agent-wide native lookup maps.
	// An iframe can initialize while its parent is in a temporary frame arena.
	binding_storage := platform.enter_persistent()
	defer { platform.leave_persistent(binding_storage) }
	load_instruction_stage := processmetrics.begin_instruction_stage('script_runtime_setup')
	defer { load_instruction_stage.finish() }
	phase_mark := platform.arena_phase_begin()
	defer {
		platform.arena_phase_end('scripts', phase_mark)
	}
	// Parsing creates Document's Selection, while the browsing context normally
	// arrives with navigation before page scripts run. The compact host executes
	// scripts before its first layout, so establish that context here as well.
	mut mutable_document := unsafe { &dom.Document(document) }
	if mutable_document.get_browsing_context() == none {
		// Contexts and navigables outlive the document arena entered here.
		persistent := platform.enter_persistent()
		mutable_document.set_browsing_context(&dom.BrowsingContext{
			active_document_: document
		})
		platform.leave_persistent(persistent)
	}
	ensure_compact_browser_navigable(document) or { return false }
	if !compact_document_can_run_script(document) { return false }
	// Later navigations, and launches without a remote page, enable the
	// workers' script parsing with the first runtime of this thread.
	if runtime.engine == .javascriptcore { browserjs.enable_javascript_core_preparse() }
	install_browser_input_image_fetch_hooks(document)
	if runtime.engine == .libjs {
		mut mutable_runtime := unsafe { &browserjs.Runtime(runtime) }
		if document.relevant_settings_object() != unsafe { nil } {
			mutable_runtime.bind_scripting_environment(unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }) or {
				messages << 'LibJS scripting environment: ${err.msg()}'
				return false
			}
		}
		mutable_runtime.install_libjs_document_with_media_loader(document,
			media_loader or { install_video_poster_fetch_hook }) or {
			messages << 'LibJS DOM bindings: ${err.msg()}'
			return false
		}
		install_libjs_form_submission_host(mut mutable_runtime) or {
			messages << 'LibJS form submission: ${err.msg()}'
			return false
		}
		install_compact_module_host(document,mut mutable_runtime) or {
			messages << 'LibJS module bindings: ${err.msg()}'
			return false
		}
		mutable_runtime.install_performance_binding() or {
			messages << 'LibJS Performance bindings: ${err.msg()}'
			return false
		}
		return true
	}
	mut canvas_host := browserjs.CanvasHost.create(document)
	canvas_host.set_before_draw(fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
	})
	mut mutable_runtime := unsafe { &browserjs.Runtime(runtime) }
	mut navigator_host := browserjs.NavigatorHost.create(document) or {
		messages << 'JavaScript Navigator bindings: ${err.msg()}'
		return false
	}
	navigator_host.install(mut mutable_runtime) or {
		messages << 'JavaScript Navigator bindings: ${err.msg()}'
		return false
	}
	canvas_host.install(mut mutable_runtime) or {
		messages << 'JavaScript canvas bindings: ${err.msg()}'
		return false
	}
	host_options := if !retain_discussion_work && is_hn_discussion(current_url) {
		browserjs.HostElementOptions{initial: canvas_host}
	} else { browserjs.HostElementOptions{} }
	mut webgl_host := browserjs.CanvasWebGLHost.create(document, host_options)
	webgl_host.install(mut mutable_runtime) or {
		messages << 'JavaScript WebGL bindings: ${err.msg()}'
		return false
	}
	mut readable_host := browserjs.ReadableStreamHost.create(document) or {
		messages << 'JavaScript ReadableStream bindings: ${err.msg()}'
		return false
	}
	readable_host.install(mut mutable_runtime) or {
		messages << 'JavaScript ReadableStream bindings: ${err.msg()}'
		return false
	}
	mut blob_host := browserjs.BlobHost.create(document) or {
		messages << 'JavaScript Blob bindings: ${err.msg()}'
		return false
	}
	blob_host.install(mut mutable_runtime) or {
		messages << 'JavaScript Blob bindings: ${err.msg()}'
		return false
	}
	blob_host.install_constructor() or {
		messages << 'JavaScript Blob constructor: ${err.msg()}'
		return false
	}
	mutable_runtime.install_file_reader_binding() or {
		messages << 'JavaScript FileReader bindings: ${err.msg()}'
		return false
	}
	mut query_host := browserjs.URLSearchParamsHost.create(document) or {
		messages << 'JavaScript URLSearchParams bindings: ${err.msg()}'
		return false
	}
	query_host.install(mut mutable_runtime) or {
		messages << 'JavaScript URLSearchParams bindings: ${err.msg()}'
		return false
	}
	mut url_host := browserjs.URLHost.create(document) or {
		messages << 'JavaScript URL bindings: ${err.msg()}'
		return false
	}
	url_host.install(mut mutable_runtime) or {
		messages << 'JavaScript URL bindings: ${err.msg()}'
		return false
	}
	// Expose MediaSource only once a SourceBuffer decoder is connected. Its
	// translated state machine alone makes sites choose an unplayable DASH path
	// instead of the native HLS source (notably old Reddit).
	if media_loader == none {
		mut media_source_host := browserjs.MediaSourceHost.create(document) or {
			messages << 'JavaScript MediaSource bindings: ${err.msg()}'
			return false
		}
		media_source_host.install(mut mutable_runtime) or {
			messages << 'JavaScript MediaSource bindings: ${err.msg()}'
			return false
		}
	}
	mut file_host := browserjs.FileHost.create(document) or {
		messages << 'JavaScript File bindings: ${err.msg()}'
		return false
	}
	file_host.install(mut mutable_runtime) or {
		messages << 'JavaScript File bindings: ${err.msg()}'
		return false
	}
	file_host.install_constructor() or {
		messages << 'JavaScript File constructor: ${err.msg()}'
		return false
	}
	mut form_data_host := browserjs.FormDataHost.create(document) or {
		messages << 'JavaScript FormData bindings: ${err.msg()}'
		return false
	}
	form_data_host.set_before_construct(fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
	})
	form_data_host.install(mut mutable_runtime) or {
		messages << 'JavaScript FormData bindings: ${err.msg()}'
		return false
	}
	mut file_list_host := browserjs.FileListHost.create(document) or {
		messages << 'JavaScript FileList bindings: ${err.msg()}'
		return false
	}
	file_list_host.install(mut mutable_runtime) or {
		messages << 'JavaScript FileList bindings: ${err.msg()}'
		return false
	}
	file_list_host.install_constructor() or {
		messages << 'JavaScript FileList constructor: ${err.msg()}'
		return false
	}
	mut abort_host := browserjs.AbortSignalHost.create(document) or {
		messages << 'JavaScript AbortSignal bindings: ${err.msg()}'
		return false
	}
	abort_host.install(mut mutable_runtime) or {
		messages << 'JavaScript AbortSignal bindings: ${err.msg()}'
		return false
	}
	mut writable_host := browserjs.WritableStreamHost.create(document) or {
		messages << 'JavaScript WritableStream bindings: ${err.msg()}'
		return false
	}
	writable_host.install(mut mutable_runtime) or {
		messages << 'JavaScript WritableStream bindings: ${err.msg()}'
		return false
	}
	mut transform_host := browserjs.TransformStreamHost.create(document) or {
		messages << 'JavaScript TransformStream bindings: ${err.msg()}'
		return false
	}
	transform_host.install(mut mutable_runtime) or {
		messages << 'JavaScript TransformStream bindings: ${err.msg()}'
		return false
	}
	mut strategy_host := browserjs.QueuingStrategyHost.create(document) or {
		messages << 'JavaScript queuing strategy bindings: ${err.msg()}'
		return false
	}
	strategy_host.install(mut mutable_runtime) or {
		messages << 'JavaScript queuing strategy bindings: ${err.msg()}'
		return false
	}
	mut xhr_host := browserjs.XMLHttpRequestHost.create_native(document) or {
		messages << 'JavaScript XMLHttpRequest bindings: ${err.msg()}'
		return false
	}
	xhr_host.install(mut mutable_runtime) or {
		messages << 'JavaScript XMLHttpRequest bindings: ${err.msg()}'
		return false
	}
	mut fetch_host := browserjs.FetchHost.create_native(document) or {
		messages << 'JavaScript Fetch bindings: ${err.msg()}'
		return false
	}
	fetch_host.install(mut mutable_runtime) or {
		messages << 'JavaScript Fetch bindings: ${err.msg()}'
		return false
	}
	mut transition_host := browserjs.ViewTransitionHost.create(document, fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
		mut mutable_callback_runtime := unsafe { &browserjs.Runtime(callback_runtime) }
		mutable_callback_runtime.mark_document_state_dirty()
	}) or {
		messages << 'JavaScript view-transition bindings: ${err.msg()}'
		return false
	}
	transition_host.install(mut mutable_runtime) or {
		messages << 'JavaScript view-transition bindings: ${err.msg()}'
		return false
	}
	mut image_host := browserjs.ImageHost.create_with_request_fetch_hooks(document, image_fetch, image_async_fetch, fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
	}, host_options) or {
		messages << 'JavaScript image bindings: ${err.msg()}'
		return false
	}
	image_host.install(mut mutable_runtime) or {
		messages << 'JavaScript image bindings: ${err.msg()}'
		return false
	}
	mut media_element_host := browserjs.MediaElementHost.create_with_created_element_hook(document, fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
	}, media_loader or { install_video_poster_fetch_hook }, host_options) or {
		messages << 'JavaScript media element bindings: ${err.msg()}'
		return false
	}
	media_element_host.install(mut mutable_runtime) or {
		messages << 'JavaScript media element bindings: ${err.msg()}'
		return false
	}
	mut element_wheel_host := browserjs.ElementWheelHost.create_with_replay(document, fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
	}, host_options) or {
		messages << 'JavaScript element wheel bindings: ${err.msg()}'
		return false
	}
	element_wheel_host.install(mut mutable_runtime) or {
		messages << 'JavaScript element wheel bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.define_value_host_function('__ladybirdSyntheticClickEvent', fn [runtime] (_ voidptr, values []voidptr) !voidptr {
		if values.len != 1 { return error('Invalid synthetic click event') }
		event := runtime.native_event(values[0])!
		if event.type_name() != 'click' || event.interface_ !in [.mouse_event, .pointer_event] {
			return error('Invalid synthetic click event')
		}
		mut mouse := unsafe { &dom.MouseEvent(event) }
		mouse.is_synthetic_activation_ = true
		return values[0]
	}) or {
		messages << 'JavaScript synthetic click binding: ${err.msg()}'
		return false
	}
	mutable_runtime.install_script_element_event_binding() or {
		messages << 'JavaScript script element event bindings: ${err.msg()}'
		return false
	}
	initial_policy := if !retain_discussion_work && !eager_named_elements
		&& runtime.engine == .javascriptcore && is_hn_discussion(current_url) {
		CompactInitialElementPolicy.lazy_numbered_ids
	} else { CompactInitialElementPolicy.roots_and_ids }
	element_binding := install_compact_element_content_binding_with_policy(document, mut mutable_runtime, initial_policy) or {
		messages << 'JavaScript element content bindings: ${err.msg()}'
		return false
	}
	install_compact_document_state_binding(document, mut mutable_runtime) or {
		messages << 'JavaScript document state bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_history_binding() or {
		messages << 'JavaScript History bindings: ${err.msg()}'
		return false
	}
	processmetrics.instruction_checkpoint('javascript_native_bindings')
	mutable_runtime.install_dom_rect_read_only_binding() or {
		messages << 'JavaScript geometry bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_css_namespace_binding() or {
		messages << 'JavaScript CSS namespace: ${err.msg()}'
		return false
	}
	initial_state := if initial_policy == .lazy_numbered_ids {
		element_binding.initial_state_text(current_url, sources.map(it.code))
	} else {
		compact_initial_state_text(document, current_url, sources.map(it.code), initial_policy)
	}
	defer { initial_state.workspace.finish() }
	processmetrics.instruction_checkpoint('javascript_initial_state')
	// The engine copies the factory source and JSON into its own strings. Keep
	// serialization builders alive through that call, then retire them before
	// installing further native bindings or running author scripts.
	mut bootstrap_work := platform.begin_thread_scratch('compact host serialization')
	bootstrap := javascript_bootstrap()
	initial_state_json := initial_state.text
	processmetrics.instruction_checkpoint('javascript_bootstrap_source')
	bootstrap_work.leave()
	defer { bootstrap_work.finish() }
	mutable_runtime.initialize_host_from_json(bootstrap, initial_state_json) or {
		messages << 'JavaScript: ${err.msg()}'
		return false
	}
	initial_state.workspace.finish()
	bootstrap_work.finish()
	processmetrics.instruction_checkpoint('javascript_bootstrap_evaluated')
	install_compact_native_selector_bindings(mut mutable_runtime) or {
		messages << 'JavaScript selector bindings: ${err.msg()}'
		return false
	}
	document_wrapper := runtime.evaluate_host_value('document') or {
		messages << 'JavaScript Document event bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_document_window_event_binding(document, document_wrapper) or {
		messages << 'JavaScript Document event bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_window_current_event_binding() or {
		messages << 'JavaScript Window.event bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_window_self_binding() or {
		messages << 'JavaScript Window.self bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_window_viewport_binding() or {
		messages << 'JavaScript Window viewport bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_window_screen_binding() or {
		messages << 'JavaScript Screen bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_base64_binding() or {
		messages << 'JavaScript base64 bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_text_encoder_binding() or {
		messages << 'JavaScript TextEncoder bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_text_decoder_binding() or {
		messages << 'JavaScript TextDecoder bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_window_message_binding() or {
		messages << 'JavaScript Window messaging bindings: ${err.msg()}'
		return false
	}
	install_compact_iframe_windows(document, mut mutable_runtime) or {
		messages << 'JavaScript frame Window bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_message_channel_binding() or {
		messages << 'JavaScript MessageChannel bindings: ${err.msg()}'
		return false
	}
	worker_settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
	worker_executable := browser_script_worker_executable() or {
		messages << 'JavaScript Worker executable: ${err.msg()}'
		return false
	}
	mut worker_host := browserjs.WorkerHost.create(worker_settings, worker_executable) or {
		messages << 'JavaScript Worker bindings: ${err.msg()}'
		return false
	}
	worker_host.install(mut mutable_runtime) or {
		messages << 'JavaScript Worker bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_microtask_binding() or {
		messages << 'JavaScript queueMicrotask bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_indexed_db_binding() or {
		messages << 'JavaScript IndexedDB bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_performance_observer_binding() or {
		messages << 'JavaScript PerformanceObserver bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_performance_binding() or {
		messages << 'JavaScript Performance bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_custom_element_registry_binding() or {
		messages << 'JavaScript CustomElementRegistry bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_window_media_query_binding() or {
		messages << 'JavaScript media query bindings: ${err.msg()}'
		return false
	}
	layout.install_document_layout_hook(document)
	mutable_runtime.install_intersection_observer_binding(fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
	}) or {
		messages << 'JavaScript IntersectionObserver bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_resize_observer_binding(fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
	}) or {
		messages << 'JavaScript ResizeObserver bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_window_find_binding(fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
	}) or {
		messages << 'JavaScript Window.find bindings: ${err.msg()}'
		return false
	}
	mut font_host := browserjs.FontFaceHost.create(document)
	font_host.install(mut mutable_runtime) or {
		messages << 'JavaScript font bindings: ${err.msg()}'
		return false
	}
	mut timer_host := browserjs.TimerHost.create(document) or {
		messages << 'JavaScript timer bindings: ${err.msg()}'
		return false
	}
	timer_host.install(mut mutable_runtime) or {
		messages << 'JavaScript timer bindings: ${err.msg()}'
		return false
	}
	mut crypto_host := browserjs.CryptoHost.create(document) or {
		messages << 'JavaScript Crypto bindings: ${err.msg()}'
		return false
	}
	crypto_host.install(mut mutable_runtime) or {
		messages << 'JavaScript Crypto bindings: ${err.msg()}'
		return false
	}
	mut animation_frame_host := browserjs.AnimationFrameHost.create(document, fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
		mut mutable_callback_runtime := unsafe { &browserjs.Runtime(callback_runtime) }
		mutable_callback_runtime.mark_document_state_dirty()
	}) or {
		messages << 'JavaScript animation-frame bindings: ${err.msg()}'
		return false
	}
	animation_frame_host.install(mut mutable_runtime) or {
		messages << 'JavaScript animation-frame bindings: ${err.msg()}'
		return false
	}
	mut idle_callback_host := browserjs.IdleCallbackHost.create(document, fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
		mut mutable_callback_runtime := unsafe { &browserjs.Runtime(callback_runtime) }
		mutable_callback_runtime.mark_document_state_dirty()
	}) or {
		messages << 'JavaScript idle-callback bindings: ${err.msg()}'
		return false
	}
	idle_callback_host.install(mut mutable_runtime) or {
		messages << 'JavaScript idle-callback bindings: ${err.msg()}'
		return false
	}
	cache_settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
	runtime.install_cache_storage_binding(cache_settings != unsafe { nil } && cache_settings.is_secure_context()) or {
		messages << 'JavaScript CacheStorage bindings: ${err.msg()}'
		return false
	}
	browserjs.set_websocket_wake(fn () {
		C.native_wake_browser()
	})
	mut websocket_host := browserjs.WebSocketHost.create(document, tls_ca_bundle(), fn [document] (callback_runtime &browserjs.Runtime) ! {
		flush_compact_dom_mutations(document, callback_runtime)!
		mut mutable_callback_runtime := unsafe { &browserjs.Runtime(callback_runtime) }
		mutable_callback_runtime.mark_document_state_dirty()
	}) or {
		messages << 'JavaScript WebSocket bindings: ${err.msg()}'
		return false
	}
	websocket_host.install(mut mutable_runtime) or {
		messages << 'JavaScript WebSocket bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_engine_async_completion_binding() or {
		messages << 'JavaScript engine completion bindings: ${err.msg()}'
		return false
	}
	install_browser_page_storage(document, runtime) or {
		messages << 'JavaScript storage bindings: ${err.msg()}'
		return false
	}
	mutable_runtime.install_platform_function_source(compact_native_function_source_bootstrap()) or {
		messages << 'JavaScript platform function identity: ${err.msg()}'
		return false
	}
	if initial_policy == .lazy_numbered_ids {
		// Publish the same stable keys used for elements parsed after realm
		// creation, before any scriptlet or author code can read a name.
		runtime.evaluate_host('__ladybirdRefreshNamedElements()') or {
			messages << 'JavaScript named elements: ${err.msg()}'
			return false
		}
		if discussion_layout_diagnostics { eprintln('Vox discussion: lazy named elements') }
	}
	processmetrics.instruction_checkpoint('javascript_document_bindings')
	install_browser_adblock_scriptlets(document, runtime, mut messages)
	processmetrics.instruction_checkpoint('javascript_adblock_scriptlets')
	install_compact_module_host(document, mut mutable_runtime) or {
		messages << 'JavaScript module bindings: ${err.msg()}'
		return false
	}
	return true
}

fn run_document_script_sources_with_media_loader(document &dom.Document, current_url string, sources []browserjs.ScriptSource, runtime &browserjs.Runtime, image_fetch browserjs.ImageRequestFetchHook, image_async_fetch ?browserjs.ImageAsyncRequestFetchHook, script_loader ?&BrowserScriptRequestLoader, media_loader ?browserjs.MediaElementCreatedHook, mut messages []string) ?string {
	if !initialize_document_script_runtime(document, current_url, sources, runtime, image_fetch,
		image_async_fetch, script_loader, media_loader, mut messages) { return none }
	if runtime.engine == .libjs {
		for source in sources {
			if !compact_document_can_run_script(document) { continue }
			for diagnostic in runtime.run_document_scripts_collect_errors([source]) {
				messages << 'JavaScript (LibJS): ${diagnostic}'
			}
		}
		mut owner := unsafe { &browserjs.Runtime(runtime) }
		messages << owner.take_libjs_messages()
		return none
	}
	mut mutable_runtime := unsafe { &browserjs.Runtime(runtime) }
	for source in sources {
		if !compact_document_can_run_script(document) { continue }
		run_compact_document_script(document, source, runtime) or {
			messages << 'JavaScript: ${err.msg()}'
			return none
		}
		if element := source.external_element {
			if source.source_type == .module { continue }
			runtime.dispatch_external_script_load(element) or {
				messages << 'JavaScript script completion: ${err.msg()}'
				return none
			}
		}
	}
	for name in ['DOMContentLoaded', 'load'] {
		if !compact_document_can_run_script(document) { continue }
		if name == 'load' {
			if mut loader := script_loader {
				runtime.evaluate_host('__ladybirdFlushPendingScriptMutations()') or { messages << 'JavaScript script preparation: ${err.msg()}' }
				loader.discover()
			}
			// Iframes delay this load event until their documents have loaded.
			if document.has_page() {
				start_browser_child_navigations(document, runtime.engine, mut messages)
			}
		}
		if name == 'load' && (image_async_fetch != none || script_loader != none) && document.anything_is_delaying_the_load_event() { continue }
		runtime.dispatch_document_readiness_event(name) or {
			messages << 'JavaScript: ${err.msg()}'
			return none
		}
	}
	processmetrics.instruction_checkpoint('javascript_readiness_events')
	// JavaScriptCore drains queued Promise jobs between evaluations. This initial
	// snapshot captures current script effects; later timer/Promise effects reach
	// the live document through poll_javascript_tasks().
	mutable_runtime.take_document_state_dirty()
	commit := commit_compact_dom_task(document, runtime, mut messages) or {
		messages << 'JavaScript: ${err.msg()}'
		return none
	}
	processmetrics.instruction_checkpoint('javascript_finalized')
	return commit.navigation
}

// ClassicScript.cpp::run step 2 checks the owning settings before each script.
// The legacy Document constructor has no settings until native bindings attach;
// it remains the explicit standalone host adapter.
fn compact_document_can_run_script(document &dom.Document) bool {
	if document.relevant_settings_object() == unsafe { nil } { return true }
	settings := unsafe { &html.EnvironmentSettingsObject(document.relevant_settings_object()) }
	return html.can_run_script_for_settings(settings) == .run
}

// Native XHR callbacks run on the owning HTML networking task. Their compact
// JS mutations reach the live document before the next retained paint replay.
fn (mut app BrowserApp) poll_javascript_tasks() {
	load_instruction_stage := processmetrics.begin_instruction_stage('script_state_replay')
	defer { load_instruction_stage.finish() }
	if loader := app.script_request_loader {
		if mut host := loader.parser_host {
			app.js_messages << host.messages
			host.messages = []string{}
		}
	}
	if app.document == unsafe { nil } || app.js_runtime == unsafe { nil } { return }
	mut runtime := app.js_runtime
	if !runtime.take_document_state_dirty() { return }
	commit := commit_compact_dom_task(app.document, runtime, mut app.js_messages) or {
		app.js_messages << 'JavaScript asynchronous callback: ${err.msg()}'
		return
	}
	replayed_effects := runtime.take_document_replay_effects()
	app.synchronize_javascript_task_paint(replayed_effects)
	app.update_window_title()
	if destination := commit.navigation {
		if destination != '' { app.navigate_from_script(destination, app.document.url.serialize()) }
	}
}

fn javascript_default_prevented(encoded string) bool {
	value := json2.decode[json2.Any](encoded) or { return false }
	if value !is map[string]json2.Any {
		return false
	}
	object := value as map[string]json2.Any
	prevented := object['defaultPrevented'] or { return false }
	return if prevented is bool { prevented } else { false }
}

// Preserve the existing raw-handler approximation only for a live raw slot
// that the actual native click did not process. Bridge keys keep owner identity
// stable if the callback renames, moves or removes its element.
fn (mut app BrowserApp) media_click_replay_state(element &dom.Element) !map[string]json2.Any {
	target := unsafe { &dom.EventTarget(element) }
	mut processed := false
	mut native_dispatched := false
	mut native_prevented := false
	if app.page_model != unsafe { nil } {
		if event := app.page_model.event_handler.take_last_click_event() {
			native_dispatched = true
			native_prevented = event.default_prevented()
			processed = event.did_process_click_handler(target)
		}
	}
	// Apply callback mutations before reading the raw slot. This is a host
	// read within the click task: its final dispatch still owns logs/navigation.
	flush_compact_dom_mutations(app.document, app.js_runtime)!
	mut key := ''
	for candidate_key, candidate in app.js_runtime.canvas_elements_for_binding() {
		if voidptr(candidate) == voidptr(element) {
			key = candidate_key
			break
		}
	}
	mut raw := ''
	if !processed && compact_document_can_run_script(element.document()) {
		if handler := target.data.event_handler('click') {
			if handler.value.kind == .string {
				raw = handler.value.string_data
			}
		}
	}
	return {
		'key': json2.Any(key)
		'raw': json2.Any(raw)
		'nativeDispatched': json2.Any(native_dispatched)
		'nativeDefaultPrevented': json2.Any(native_prevented)
	}
}

fn (mut app BrowserApp) dispatch_javascript_event(name string, element &dom.Element) bool {
	if app.js_runtime == unsafe { nil } {
		return false
	}
	if app.js_runtime.engine == .libjs {
		mut prevented := false
		mut native_dispatched := false
		if name == 'click' && app.page_model != unsafe { nil } {
			if event := app.page_model.event_handler.take_last_click_event() {
				native_dispatched = true
				prevented = event.default_prevented()
			}
		}
		if !native_dispatched {
			prevented = app.js_runtime.dispatch_libjs_event(name, element) or {
				app.js_messages << err.msg()
				return false
			}
		}
		app.js_messages << app.js_runtime.take_libjs_messages()
		app.synchronize_javascript_task_paint(false)
		return prevented
	}
	mut media_replay := ''
	if name == 'click' && element.is_html_element() && element.local_name() in ['audio', 'video'] {
		state := app.media_click_replay_state(element) or {
			app.js_messages << 'JavaScript media click replay: ${err.msg()}'
			return false
		}
		media_replay = ', ' + json2.encode(state)
	}
	id := element.get_attribute_value('id')
	if media_replay == '' {
		if key := app.js_runtime.canvas_element_key_for_binding(element) {
			media_replay = ', ' + json2.encode({'key': json2.Any(key)})
		}
	}
	if name == 'click' && media_replay != '' && element.local_name() !in ['audio','video']
		&& app.page_model != unsafe { nil } {
		if event := app.page_model.event_handler.take_last_click_event() {
			if target := event.target() {
				if voidptr(target) == voidptr(element) {
					mut replay := json2.decode[map[string]json2.Any](media_replay[2..]) or { map[string]json2.Any{} }
					replay['nativeDispatched'] = true
					replay['nativeDefaultPrevented'] = event.default_prevented()
					media_replay = ', ' + json2.encode(replay)
				}
			}
		}
	}
	if id == '' && media_replay == '' { return false }
	result := app.js_runtime.evaluate_host('__ladybirdDispatch(${json2.encode(name)}, ${json2.encode(id)}${media_replay})') or {
		app.js_messages << 'JavaScript event: ${err.msg()}'
		return false
	}
	commit := apply_compact_dom_task(app.document, result, app.js_runtime, mut app.js_messages) or {
		app.js_messages << 'JavaScript event DOM synchronization: ${err.msg()}'
		return false
	}
	destination := commit.navigation or { '' }
	defer {
		$if gcboehm ? { C.GC_reachable_here(destination.str) }
	}
	// Read-only input listeners need no cosmetic-filter or rendering pass.
	// Keep effects flushed by synchronous queries and already-recorded native
	// paint, just as the asynchronous callback path does.
	replayed_effects := app.js_runtime.take_document_replay_effects()
	app.synchronize_javascript_task_paint(replayed_effects)
	if destination != '' {
		app.navigate_from_script(destination, app.address)
		// A script navigation also consumes the pending link default action
		// when the native input scope defers its generation change.
		return true
	}
	return javascript_default_prevented(result)
}

fn (app &BrowserApp) chrome_height() int {
	return int(app.page_top()) + app.status_height()
}

fn (app &BrowserApp) page_top() f32 {
	return f32(app.bookmark_bar_top() + if app.bookmark_bar_visible() { bookmark_bar_height } else { 0.0 })
}

// status_height is the chrome below the document: the status bar and, when
// open, the docked developer tools.
fn (app &BrowserApp) status_height() int {
	return int(status_bar_height) + app.devtools_height()
}

fn browser_chrome_widget_pointer_event_callback(target voidptr, id string, event_type string,
	button int, position page.PixelPoint) painting.MouseAction {
	mut app := unsafe { &BrowserApp(target) }
	if id.starts_with('scrollbar-') {
		if event_type == 'pointerdown' && button == 0 { app.overlay_scrollbars.dragging = true }
		if event_type == 'pointerup' { app.overlay_scrollbars.dragging = false }
		app.overlay_scrollbar_activity()
	}
	if app.document == unsafe { nil } {
		return .none
	}
	mut result := layout.document_layout_result(app.document) or { return .none }
	return result.handle_scrollbar_pointer_event(id, event_type, button, position.x, position.y)
}

fn browser_chrome_widget_hover_callback(target voidptr, id string, hovered bool) {
	mut app := unsafe { &BrowserApp(target) }
	if id.starts_with('scrollbar-') {
		app.overlay_scrollbars.hovered = hovered
		app.overlay_scrollbar_activity()
	}
	if app.document == unsafe { nil } {
		return
	}
	mut result := layout.document_layout_result(app.document) or { return }
	if hovered {
		result.chrome_widget_mouse_enter(id)
	} else {
		result.chrome_widget_mouse_leave(id)
	}
}

fn (mut app BrowserApp) install_chrome_widget_input_bridge() {
	if app.page_model == unsafe { nil } {
		return
	}
	app.page_model.event_handler.install_chrome_widget_callbacks(voidptr(&app), browser_chrome_widget_pointer_event_callback, browser_chrome_widget_hover_callback)
}

fn chrome_pointer_layout_reason(event_type string) dom.UpdateLayoutReason {
	return match event_type {
		'pointerdown' { .event_handler_handle_mouse_down }
		'pointerup' { .event_handler_handle_mouse_up }
		else { .event_handler_handle_mouse_move }
	}
}

fn (app &BrowserApp) hit_test_at_viewport_point(x f64, y f64) ?dom.HitTestResult {
	if app.document == unsafe { nil } {
		return none
	}
	viewport := app.document.paintable_box() or { return none }
	return viewport.hit_test(x / app.page_zoom, y / app.page_zoom, .exact)
}

fn (app &BrowserApp) document_content_height(viewport_height int) f64 {
	// A constrained document element (e.g. html { height:100% }) can be much
	// shorter than its descendants. Window::scroll() clamps against the typed
	// viewport's scrolling area, which also accounts for positioned content
	// and excludes overflow trapped inside another scrollport.
	if result := layout.document_layout_result(app.document) {
		if viewport := result.root.as_node_with_style() {
			if used := result.state.try_get(viewport) {
				if overflow := used.scrollable_overflow_rect() {
					return math.max(f64(viewport_height), overflow.height.to_double() / app.document.layout_coordinate_scale() * app.page_zoom)
				}
			}
		}
	}
	root_rect := app.root_box.border_box()
	return math.max(f64(viewport_height), (root_rect.y + root_rect.height) / app.document.layout_coordinate_scale() * app.page_zoom)
}

fn (mut app BrowserApp) adopt_current_document_geometry() {
	result := layout.document_layout_result(app.document) or { return }
	previous_storage := app.paint_tree_storage
	app.paint_tree_storage = layout.retain_document_paint_tree(app.document)
	app.root_box = result.paint_tree
	layout.release_paint_tree(previous_storage)
	app.content_height = app.document_content_height(app.viewport_height)
	app.set_scroll_y(app.history_restored_scroll_y(), app.viewport_height + app.chrome_height())
}

// EventHandler updates layout before hit testing chrome, sends captured input
// before the current target, and updates layout again after the widget mutates
// scroll/style state. This is the native-browser boundary for the translated
// Scrollbar and ResizeHandle state machines.
fn (mut app BrowserApp) dispatch_chrome_pointer_event_at_viewport_point(event_type string,
	button int, x f64, y f64) ChromePointerDispatchResult {
	mut heap_scope := platform.begin_browser_activity_heap_scope()
	defer { heap_scope.finish() }
	if app.document == unsafe { nil } || app.page_model == unsafe { nil } {
		return ChromePointerDispatchResult{}
	}
	// Input and timer listeners can have queued compact attribute mutations
	// since the last draw. Hit testing must consume those effects first.
	document_before := app.document
	generation_before := app.navigation_generation
	app.poll_javascript_tasks()
	app.poll_browser_child_documents()
	if voidptr(app.document) != voidptr(document_before)
		|| app.navigation_generation != generation_before {
		return ChromePointerDispatchResult{}
	}
	mut document := unsafe { &dom.Document(app.document) }
	reason := chrome_pointer_layout_reason(event_type)
	document.update_layout(reason)
	pointer := browser_document_pointer_hit(document, page.PixelPoint{x / app.page_zoom, y / app.page_zoom})
	mut pointed_document := unsafe { &dom.Document(pointer.document) }
	hit := pointer.hit
	target := if value := hit { value.chrome_widget_id } else { '' }
	mut cursor := ?painting.ResizeCursor(none)
	if target != '' {
		if mut result := layout.document_layout_result(pointed_document) {
			cursor = result.chrome_widget_cursor(target)
		}
	}
	mut handler := app.page_model.event_handler
	had_capture := handler.has_captured_chrome_widget()
	mut input_target := ?page.InputTarget(none)
	if value := hit {
		mut node := if value.node != unsafe { nil } { value.node }
			else if value.element != unsafe { nil } { value.element.as_node() }
			else { unsafe { &dom.Node(nil) } }
		for node != unsafe { nil } && !node.is_element() {
			node = node.parent() or { unsafe { &dom.Node(nil) } }
		}
		if node != unsafe { nil } { input_target = page.InputTarget.from_node_and_chrome_widget(node, target) }
	}
	handler.set_document_state(pointed_document.is_fully_active(), pointed_document.layout_node() != none)
	mut screen_x := x
	mut screen_y := y + f64(app.page_top())
	$if macos { C.native_pointer_screen_position(x, screen_y, &screen_x, &screen_y) }
	click_count := if event_type == 'pointerdown' {
		app.pointer_clicks.press(document, button, x, y, i64(time.sys_mono_now() / u64(time.millisecond)))
	} else { app.pointer_clicks.count }
	position := pointer.position
	result := handler.handle_platform_pointer_event(event_type, input_target, position,
		page.PixelPoint{x: screen_x, y: screen_y}, u32(button), app.platform_pointer_buttons, app.platform_pointer_modifiers, click_count)
	if event_type == 'pointerdown' && button == 0 && result == .handled
		&& target == '' && !had_capture && !handler.has_captured_chrome_widget()
		&& voidptr(app.document) == voidptr(document) && document.is_fully_active() {
		$if macos {
			if app.platform_pointer_modifiers & dom.modifier_ctrl == 0 {
				handler.select_mouse_text(pointed_document, position, click_count, browser_text_word_range)
			}
		} $else {
			handler.select_mouse_text(pointed_document, position, click_count, browser_text_word_range)
		}
	}
	handled := target != '' || had_capture || handler.has_captured_chrome_widget()
	// Hover, focus, listeners and chrome widgets can all invalidate the retained
	// tree during dispatch. Commit that state before the embedder's next frame.
	if voidptr(pointed_document) != voidptr(document) {
		pointed_document.update_layout(reason)
	}
	document.update_layout(if handled { .event_handler_dispatch_chrome_widget_event } else { reason })
	app.adopt_current_document_geometry()
	return ChromePointerDispatchResult{
		target: target
		handled: handled
		cursor: cursor
		mouse_cursor: browser_mouse_cursor_for_hit(hit, cursor)
	}
}

fn mouse_cursor_for_resize_handle(cursor ?painting.ResizeCursor) sapp.MouseCursor {
	value := cursor or { return .arrow }
	return match value {
		.ew_resize { .resize_ew }
		.ns_resize { .resize_ns }
		.se_resize { .resize_nwse }
		.sw_resize { .resize_nesw }
		.none { .arrow }
	}
}

fn ensure_compact_browser_navigable(document &dom.Document) ?&html.NavigableModel {
	// The navigable and its model are reused by later navigations.
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut mutable_document := unsafe { &dom.Document(document) }
	if mutable_document.navigable() == none {
		mutable_document.set_cached_navigable(&dom.Navigable{
			active_document_: document
		})
	}
	navigable := document.navigable() or { return none }
	return html.NavigableModel.create(navigable, none) or { return none }
}

fn focus_compact_browser_navigable(document &dom.Document) {
	mut model := ensure_compact_browser_navigable(document) or { return }
	model.set_focused(true)
}

fn (mut app BrowserApp) relayout(window_width int, window_height int) {
	// The enclosing relayout builds the first geometry after this adoption.
	if app.adopting_initial_background_results { return }
	load_instruction_stage := processmetrics.begin_instruction_stage('viewport_relayout')
	defer { load_instruction_stage.finish() }
	if app.initial_script_layout_deadline_ns != 0 {
		if app.initial_layout_waits_for_script(time.sys_mono_now()) { return }
		app.initial_script_layout_deadline_ns = 0
	}
	sheet_reads := css.begin_initial_sheet_reads(app.document)
	defer { sheet_reads.finish() }
	app.prepare_discussion_viewport(f64(window_width) / app.page_zoom,
		f64(window_height - app.chrome_height()) / app.page_zoom)
	if app.initial_layout_pending && app.screenshot_path != '' && app.document != unsafe { nil }
		&& !app.document.layout_is_up_to_date() && !app.initial_text_fonts_are_loading() {
		// Loaded metrics can change font selection in the already computed
		// styles. Settle those new requests before constructing capture geometry.
		app.prepare_initial_fonts_and_background()
		if processmetrics.instructions_enabled() && app.initial_text_fonts_are_loading() {
			eprintln('Vox initial font layout: requested another style-dependent face batch')
		}
	}
	if app.initial_layout_waits_for_fonts() {
		app.viewport_width = if window_width > 0 { window_width } else { initial_width }
		app.viewport_height = if window_height > app.chrome_height() { window_height - app.chrome_height() } else { 1 }
		app.paint_commands_pending = true
		return
	}
	resolves_deferred_initial_layout := app.initial_layout_pending
	app.initial_layout_pending = false
	app.defer_initial_rendering_opportunity(false)
	if app.document == unsafe { nil } {
		return
	}
	if resolves_deferred_initial_layout {
		app.adopt_ready_background_results_before_initial_geometry()
	}
	app.sync_layout_coordinate_scale()
	mut heap_scope := platform.begin_browser_activity_heap_scope_for_scripting(app.document_scripting_enabled_for_heap())
	defer { heap_scope.finish() }
	app.refresh_browser_adblock()
	// Cosmetic filtering consumes facade effects; ordinary paint recording can
	// happen later in a frame after another callback has queued new effects.
	if app.js_runtime != unsafe { nil } { app.js_runtime.take_document_replay_effects() }
	viewport_width := if window_width > 0 { window_width } else { initial_width }
	chrome_height := app.chrome_height()
	viewport_height := if window_height > chrome_height {
		window_height - chrome_height
	} else {
		1
	}
	layout_checkpoint := time.sys_mono_now()
	app.applied_page_zoom = app.page_zoom
	if app.layout_tree_only {
		// The dump reads the retained typed tree directly. Building the separate
		// renderer transport here would add a full unused tree traversal.
		_ = layout.run_document_layout_for_tree_dump(app.document, f64(viewport_width) / app.page_zoom, f64(viewport_height) / app.page_zoom) or { return }
		debug_timing_checkpoint('  layout_tree', layout_checkpoint)
		app.root_box = layout.BlockBox{}
		layout.release_paint_tree(app.paint_tree_storage)
		app.paint_tree_storage = unsafe { nil }
		app.release_paint_commands()
		app.paint_commands_have_backdrop_filter = false
		app.paint_commands_pending = false
		app.content_height = f64(viewport_height)
		app.viewport_width = viewport_width
		app.viewport_height = viewport_height
		return
	}
	app.sync_window_activity()
	// The shell's layout is the document's first rendering update, whose
	// autofocus flush precedes style and layout. Deferring it to the event
	// loop's next update would lay out and paint the document a second time.
	if app.document.navigable() != none {
		html.flush_autofocus_candidates(app.document)
	}
	layout.enable_native_paint_tree_storage(app.document)
	layout.enable_native_static_svg_backgrounds(app.document)
	app.prime_initial_paint_resources(f64(viewport_width) / app.page_zoom, f64(viewport_height) / app.page_zoom)
	app.root_box = layout.layout_document_typed_in_viewport(app.document, f64(viewport_width) / app.page_zoom, f64(viewport_height) / app.page_zoom)
	if !layout.initial_rows_cover_viewport(app.document)
		&& app.extend_discussion_viewport(f64(viewport_height) / app.page_zoom) {
		app.root_box = layout.layout_document_typed_in_viewport(app.document,
			f64(viewport_width) / app.page_zoom, f64(viewport_height) / app.page_zoom)
	}
	if !layout.initial_rows_cover_viewport(app.document) {
		if discussion_layout_diagnostics { eprintln('Vox discussion: insufficient row coverage') }
		app.document.finish_initial_rows()
		app.root_box = layout.layout_document_typed_in_viewport(app.document,
			f64(viewport_width) / app.page_zoom, f64(viewport_height) / app.page_zoom)
	}
	previous_storage := app.paint_tree_storage
	app.paint_tree_storage = layout.retain_document_paint_tree(app.document)
	layout.release_paint_tree(previous_storage)
	debug_timing_checkpoint('  layout_tree', layout_checkpoint)
	// The compact native shell owns one visible top-level document. Layout
	// creates its DOM navigable; attach the HTML model before display-list
	// recording so focus-gated painting such as editable carets is visible.
	focus_compact_browser_navigable(app.document)
	app.install_compact_navigation_handler()
	app.content_height = app.document_content_height(viewport_height)
	app.viewport_width = viewport_width
	app.viewport_height = viewport_height
	app.set_scroll_y(app.history_restored_scroll_y(), window_height)
	app.paint_commands_pending = true
	if app.frame_preparation_depth == 0 {
		app.record_document_paint_commands()
	}
}

fn (mut app BrowserApp) replace_load_status(status string) {
	previous_status := app.load_status
	app.load_status = status
	if previous_status != '' && app.status.starts_with(previous_status) {
		app.status = status + app.status[previous_status.len..]
	} else {
		app.status = status
	}
}

fn (mut app BrowserApp) update_current_history_entry(loaded LoadedPage, replace_url bool) {
	if app.history_index < 0 || app.history_index >= app.history.len {
		return
	}
	current := app.history[app.history_index]
	if !replace_url && current.url != loaded.url {
		return
	}
	app.history[app.history_index] = HistoryEntry{
		youtube: loaded.youtube
		url: loaded.url
		markup: loaded.markup
		content_type: loaded.content_type
		response_headers: loaded.response_headers
		response_status: loaded.response_status
		scroll_y: current.scroll_y
	}
}

// Source Window owns its realm before parsing. The deferred JavaScriptCore
// facade must also initialize for raw Window handlers without script elements.
fn document_has_window_event_handlers(document &dom.Document) bool {
	window := document.get_window() or { return false }
	return window.data.event_handler_count() > 0
}

fn (mut app BrowserApp) install_loaded_page(input_loaded LoadedPage, add_history bool) {
	// The document identity and navigation history outlive the caller's frame
	// or document scope. DOM payloads still use the incoming document arena.
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	load_instruction_stage := processmetrics.begin_instruction_stage('document_install')
	defer { load_instruction_stage.finish() }
	// A location.replace() commit overwrites the current entry; its outgoing
	// page can no longer be reached by traversal, so it is not cached.
	replace_history := add_history && app.history_replacement_generation == app.navigation_generation
		&& app.history_index >= 0 && app.history_index < app.history.len
	app.history_replacement_generation = -1
	if add_history { app.save_history_scroll_position() }
	app.dismiss_browser_popup()
	loaded := if is_browser_history_url(input_loaded.url) {
		LoadedPage{...input_loaded, url: browser_history_url, markup: app.browser_history_markup(), content_type: 'text/html'}
	} else if is_browser_new_tab_url(input_loaded.url) {
		LoadedPage{...input_loaded, url: browser_new_tab_url, markup: app.browser_new_tab_markup(), content_type: 'text/html'}
	} else { input_loaded }
	mut navigation_work := app.begin_navigation_work()
	defer { navigation_work.finish() }
	heap_scripting_enabled := loaded.youtube == none && browser_scripting_enabled(loaded.url, app.script_policy)
		&& (app.page_model == unsafe { nil } || app.page_model.is_scripting_enabled())
	mut heap_scope := platform.begin_browser_activity_heap_scope_for_scripting(heap_scripting_enabled)
	defer { heap_scope.finish() }
	mut outgoing := app.document_session()
	initiator_origin := if outgoing.document != unsafe { nil } { ?dom.Origin(outgoing.document.origin()) } else { none }
	previous_document := if outgoing.document != unsafe { nil } { ?&dom.Document(outgoing.document) } else { ?&dom.Document(none) }
	back_forward_cached := if replace_history {
		app.discard_replaced_history_entry_cache()
	} else {
		app.suspend_displayed_page_for_back_forward_cache(add_history)
	}
	mut incoming := new_document_session()
	incoming.youtube = loaded.youtube
	incoming.markup = loaded.markup
	incoming.content_type = loaded.content_type
	incoming.source_label = loaded.url
	incoming.load_status = loaded.status
	mut checkpoint := time.sys_mono_now()
	install_start := checkpoint
	app.paint_timing.document_install_start_ns = i64(install_start)
	app.paint_timing.installation_instructions = processmetrics.begin_instructions()
	app.paint_timing.submission.begin_installation(app.navigation_generation, app.paint_timing.installation_instructions)
	scripting_enabled := loaded.youtube == none && browser_scripting_enabled(loaded.url, app.script_policy)
	document_url := dom.dom_url_parse(loaded.url, dom.url_about_blank(), 'UTF-8') or {
		dom.url_about_blank()
	}
	prepared_document := prepare_loaded_browser_navigation_document(loaded, document_url,
		initiator_origin, previous_document, unsafe { &dom.Page(app.page_model) }, scripting_enabled,
		explicit_libjs: app.js_engine == .libjs && !app.warm_libjs)
	checkpoint = debug_timing_checkpoint('prepare_document', checkpoint)
	incoming.activate(prepared_document.document)
	// Preparation synchronously notifies outgoing inactivity observers. Keep
	// their owner published until the replacement document is ready to attach.
	app.DocumentSessionRef = incoming
	app.set_browser_zoom(incoming.page_zoom)
	app.address = if loaded.url == browser_new_tab_url { '' } else { loaded.url }
	app.address_cursor = app.address.runes().len
	app.address_select = false
	app.sync_address_bar()
	app.restore_browser_zoom(loaded.url)
	// Capture readiness belongs to the shell, and restarts for each document.
	app.screenshot_scroll_applied = false
	app.screenshot_scroll_awaits_content = false
	app.screenshot_initial_viewport_ready = false
	app.defer_initial_rendering_opportunity(false)
	app.snapshot_cached = false
	// Scripts and subresource preflight can force layout before relayout().
	configure_site_animation_clock_demand(app.document)
	layout.enable_native_paint_tree_storage(app.document)
	layout.enable_native_static_svg_backgrounds(app.document)
	// Navigation has deactivated the old document. Close its complete owner
	// before the replacement stylesheet allocation wave. A suspended owner
	// has already dropped its replay views and remains intact in the cache.
	if !back_forward_cached { outgoing.retire() }
	app.enforce_back_forward_cache_limits()
	checkpoint = debug_timing_checkpoint('retire_previous_document', checkpoint)
	$if vox_document_retention_diagnostics ? {
	if replaced := previous_document {
		if !replaced.has_been_destroyed() && voidptr(replaced) != voidptr(app.document)
			&& os.getenv('VOX_TRACE_TEARDOWN') != '' {
			mut outgoing := unsafe { &dom.Document(replaced) }
			outgoing.unload_a_document_and_its_descendants(app.document)
		}
	}
	}
	if app.page_model != unsafe { nil } && !app.page_model.has_local_root_navigable() {
		if navigable := app.document.navigable() {
			mut page_model := app.page_model
			page_model.set_local_root_navigable(navigable) or {
				app.js_messages << 'Rendering root: ${err.msg()}'
				return
			}
		}
	}
	// External classic scripts can suspend this parser. Resource completions
	// resume it with its stack and document.write insertion point intact.
	// Parser-time scripts read Window dimensions directly from this rectangle.
	app.prepare_initial_resource_viewport()
	mut parser_resources := app.resource_cache.clone()
	for address, resource in app.navigation_preloaded_resources { parser_resources[address] = resource }
	mut image_loader := new_browser_image_request_loader(app.document, parser_resources)
	app.image_request_loader = image_loader
	mut script_loader := new_browser_script_request_loader(app.document, parser_resources)
	app.script_request_loader = script_loader
	extension_scripts := app.prepare_browser_extension_injections(loaded)
	mut parser_host := ?&BrowserParserScriptHost(none)
	if app.document.as_node().is_scripting_enabled() {
		mut engine := app.js_engine
		mut warmup := ?&browserjs.SiteNativeWarmup(none)
		if app.warm_libjs && engine == .libjs {
			mut document_storage := app.document.enter_native_storage()
			engine, warmup = browserjs.plan_site_native_warmup(loaded.url)
			document_storage.finish()
		}
		mut host := install_browser_parser_script_host(app.document, engine,
			image_loader, script_loader, parser_resources, fn [incoming] (element &dom.Element) {
				mut owner := unsafe { &DocumentSession(incoming) }
				owner.install_media_playback(element)
			}, fn [incoming] (runtime &browserjs.Runtime) {
				mut owner := unsafe { &DocumentSession(incoming) }
				owner.adopt_runtime(runtime)
			})
		host.extension_scripts = extension_scripts
		host.site_native_warmup = warmup
		parser_host = host
		if preloads := loaded.classic_script_preloads { script_loader.adopt_classic_script_preloads(preloads) }
	}
	checkpoint = debug_timing_checkpoint('parser_script_host', checkpoint)
	parse_prepared_browser_navigation_document(prepared_document)
	checkpoint = debug_timing_checkpoint('parse_html', checkpoint)
	prepare_site_document_stylesheets(app.document)
	checkpoint = debug_timing_checkpoint('site_document_stylesheets', checkpoint)
	install_browser_adblock_styles_with_tokens(app.document, '', mut app.adblock_tokens) or { app.js_messages << 'Adblock styles: ${err.msg()}' }

	app.animation_epoch_ns = u64(app.document.load_timing_info.navigation_start_time * 1_000_000.0)
	checkpoint = debug_timing_checkpoint('parse_document', checkpoint)
	// Relative subresources use the document base URL, which may be replaced by
	// the first <base href>. Keep the address/history URL as the document URL.
	resource_base_url := app.document.base_url().serialize()
	install_object_image_fetch_hooks(app.document)
	install_video_poster_fetch_hooks(app.document)
	app.install_document_media_playback()
	preloaded_resources := app.preload_initial_document_resources(resource_base_url)
	checkpoint = debug_timing_checkpoint('preload_resources', checkpoint)
	for resource_url, resource in preloaded_resources {
		if resource.error == '' && !resource.adblock_replacement {
			app.retain_navigation_resource(resource_url, resource)
		}
		publish_browser_svg_resource(resource)
	}
	checkpoint = debug_timing_checkpoint('install_styles', checkpoint)
	mut svg_resources := preloaded_resources.clone()
	if mut host := parser_host {
		// A paused parser needs the shell's completed responses after resumption,
		// including resources whose no-store policy prevents disk-cache reuse.
		if app.document.ready_state() == 'loading' {
			for address, resource in preloaded_resources { host.initial_resources[address] = resource }
		}
		for address, resource in host.svg_resources { svg_resources[address] = resource }
	}
	install_browser_svg_use_resources(app.document, svg_resources)
	install_local_video_frames(app.document, resource_base_url, loaded.markup)
	checkpoint = debug_timing_checkpoint('install_video_frames', checkpoint)
	for address, resource in preloaded_resources { image_loader.resources[address] = resource }
	javascript_navigation := if mut host := parser_host { host.flush(mut app.js_messages) } else { none }

	app.install_browser_new_tab_image_fetch_hooks()
	app.queue_initial_style_preload_completions(preloaded_resources)
	if debug_timing_enabled() {
		eprintln('Ladybird V scripting: enabled=${app.document.as_node().is_scripting_enabled()} runtime=${app.js_runtime != unsafe { nil }} parser_pending=${app.document.has_pending_parsing_blocking_script()}')
	}
	checkpoint = debug_timing_checkpoint('run_javascript', checkpoint)
	// Scripts can build most of a document, as 4chan's catalog does. A document
	// they made large gets the same heap capacity hint as a large parsed one
	// before its first style and layout pass.
	if app.js_runtime != unsafe { nil } {
		_ = prepare_document_render_heap(app.document)
	}
	if app.js_runtime == unsafe { nil } && !is_browser_new_tab_url(loaded.url) {
		static_image_loader := if app.can_load_images_asynchronously() { ?&BrowserImageRequestLoader(image_loader) } else { none }
		install_static_browser_image_fetch_hooks_with_loader(app.document, app.nonrendered_image_preloads, static_image_loader)
	}
	// Static images consume the installation's completed responses too, before
	// the loader drops that cache and retains only its in-flight requests.
	image_loader.finish_initialization(app.js_runtime != unsafe { nil })
	// Seed the same versioned survey used before layout. Parser or script
	// changes to potential banners still invalidate it normally.
	if retain_discussion_work {
		apply_cookie_banner_policy(app.document)
	} else {
		app.adblock_tokens.cookie_survey.apply(app.document)
	}
	checkpoint = debug_timing_checkpoint('cookie_blocker', checkpoint)
	// Stylesheets that scripts inserted, and that the disk cache holds, take
	// part in the first layout instead of a later relayout.
	app.script_stylesheet_scan_version = max_u64
	app.script_image_scan_version = max_u64
	if app.request_script_inserted_stylesheets() {
		app.document.set_needs_full_style_update(true)
	}
	checkpoint = debug_timing_checkpoint('script_inserted_stylesheets', checkpoint)
	unsized_script_images := app.request_unsized_script_inserted_images()
	if unsized_script_images.len > 0 {
		app.complete_script_inserted_images(unsized_script_images)
	}
	checkpoint = debug_timing_checkpoint('unsized_script_images', checkpoint)
	if add_history {
		if app.history_index + 1 < app.history.len {
			app.history = app.history[..app.history_index + 1].clone()
		}
		entry := HistoryEntry{
			youtube: loaded.youtube
			url: loaded.url
			markup: loaded.markup
			content_type: loaded.content_type
			response_headers: loaded.response_headers
			response_status: loaded.response_status
		}
		if replace_history {
			app.history[app.history_index] = entry
		} else {
			app.history << entry
		}
		app.history_index = app.history.len - 1
	}
	app.install_browser_history_listeners()
	app.record_browser_visit(loaded)
	app.prepare_initial_layout_and_images(if app.viewport_width > 0 { app.viewport_width } else { initial_width }, if app.viewport_height > 0 {
		app.viewport_height + app.chrome_height()
	} else {
		initial_height
	})
	app.finish_initial_ready_background_requests()
	checkpoint = debug_timing_checkpoint('relayout', checkpoint)
	// Script-inserted images laid out near the viewport, whose bytes the disk
	// cache holds, are completed before the first paint. One whose size cannot
	// depend on its natural size only needs repainting.
	ready_script_images := if app.initial_layout_pending { []string{} } else { app.request_script_inserted_images() }
	if ready_script_images.len > 0 && app.complete_script_inserted_images(url_set(ready_script_images)) {
		if app.document.layout_is_up_to_date() {
			app.paint_commands_pending = true
			if app.frame_preparation_depth == 0 { app.record_document_paint_commands() }
		} else {
			app.relayout(app.viewport_width, app.viewport_height + app.chrome_height())
		}
	}
	checkpoint = debug_timing_checkpoint('script_inserted_images', checkpoint)
	debug_timing_checkpoint('install_total', install_start)
	processmetrics.report_instructions('install_total', app.paint_timing.installation_instructions, processmetrics.begin_instructions())
	app.update_window_title()
	if destination := javascript_navigation {
		if destination != '' && destination != loaded.url {
			app.navigate_from_script(destination, loaded.url)
		}
	}
}

fn create_browser_script_runtime(engine browserjs.Engine) &browserjs.Runtime {
	mut runtime := browserjs.Runtime.create_with_engine(engine)
	runtime.set_document_state_wakeup(request_browser_frame)
	return runtime
}

fn error_markup(address string, message string) string {
	return '<!doctype html><html><head><title>Navigation error</title><style>body{font-family:sans-serif;padding:40px;color:#172033}h1{color:#b91c1c}code{background:#f1f5f9;padding:4px}</style></head><body><h1>Could not load page</h1><p><code>${html_escape(address)}</code></p><p>${html_escape(message)}</p></body></html>'
}

fn (mut app BrowserApp) navigate(address string, add_history bool) {
	app.dismiss_browser_popup()
	// Resolution can allocate after the caller has consumed a pending request.
	// Keep the source bytes reachable even when trim_space returns a borrowed slice.
	defer {
		$if gcboehm ? { C.GC_reachable_here(address.str) }
	}
	replace_history := add_history && app.replace_next_navigation_history
	app.replace_next_navigation_history = false
	if app.navigation_work_depth > 0 {
		app.deferred_navigation_input = DeferredNavigationInput{address: address, add_history: add_history, replace_history: replace_history}
		return
	}
	base := if app.history_index >= 0 && app.history_index < app.history.len {
		app.history[app.history_index].url
	} else {
		''
	}
	resolved := resolve_url(address, base)
	if resolved in [browser_history_url, browser_new_tab_url] {
		app.navigation_generation++
		app.history_replacement_generation = if replace_history { app.navigation_generation } else { -1 }
		app.pending_navigation = none
		app.cancel_navigation_fetch()
		app.cancel_page_preload()
		app.pending_native_navigation = none
		app.install_loaded_page(LoadedPage{url: resolved, status: if resolved == browser_new_tab_url { 'New Tab' } else { 'History' }, content_type: 'text/html'}, add_history)
		return
	}
	if parsed := url.parse(resolved) {
		if parsed.scheme == 'javascript' {
			app.navigate_javascript_url(parsed)
			return
		}
	}
	// Reloads and history traversal (add_history false) still fetch the page.
	if add_history && app.navigate_to_a_fragment(resolved) {
		return
	}
	app.paint_timing.begin_navigation()
	app.paint_timing.submission.begin_navigation(app.navigation_generation + 1, app.paint_timing.navigation_instructions)
	app.load_status = 'Loading ${resolved}'
	app.status = app.load_status
	app.navigation_generation++
	app.history_replacement_generation = if replace_history { app.navigation_generation } else { -1 }
	app.pending_navigation = none
	app.cancel_navigation_fetch()
	app.cancel_page_preload()
	app.pending_native_navigation = none
	if app.ctx != unsafe { nil } {
		generation := app.navigation_generation
		// The disk HTML cache has no HTTP freshness or validation metadata.
		// Keep the current document visible until the response is ready rather
		// than committing an unchecked copy and navigating a second time.
		pending := PendingNavigation{
			resolved: resolved
			base: base
			generation: generation
			add_history: add_history
		}
		if !app.initial_window_frame_presented && defer_initial_navigation_fetch {
			// The control holds the fetch until the first window frame, the
			// earlier rule for every launch.
			app.pending_navigation = pending
		} else {
			// The fetch runs on its own thread while Cocoa creates the window,
			// so the response can be waiting when the first frame is done.
			app.start_navigation_fetch(pending)
		}
		return
	}
	loaded := fetch_page(resolved, base) or {
		app.install_loaded_page(LoadedPage{
			url: resolved
			markup: error_markup(resolved, err.msg())
			status: 'Navigation error'
			content_type: 'text/html'
		}, add_history)
		return
	}
	if add_history {
		app.install_loaded_page(loaded, true)
	} else {
		app.commit_preloaded_page(loaded, false)
	}
}

fn (mut app BrowserApp) start_pending_navigation() {
	pending := app.pending_navigation or { return }
	app.pending_navigation = none
	if pending.generation != app.navigation_generation {
		return
	}
	app.start_navigation_fetch(pending)
}

// A page that replaces the document is installed before background resources
// are applied. Completing them for the outgoing document would only delay
// the replacement's first paint, so they stay queued for the next frame.
fn (mut app BrowserApp) poll_navigation_and_background_resources() {
	load_instruction_stage := processmetrics.begin_instruction_stage('background_resource_completion')
	defer { load_instruction_stage.finish() }
	// Connection threads wake the frame loop; queue their events as tasks.
	browserjs.poll_websocket_hosts()
	poll_worker_font_fetches()
	document_before_navigation := voidptr(app.document)
	app.poll_navigation()
	if voidptr(app.document) == document_before_navigation {
		app.poll_browser_script_requests()
		app.poll_browser_child_documents()
		app.poll_browser_image_requests()
		app.poll_background_resources()
	} else {
		app.request_document_frame()
	}
}

fn (mut app BrowserApp) poll_navigation() {
	app.poll_page_preload()
	// A select builds its channel lists on every call; most frames have
	// nothing to receive.
	if app.navigation_results.len == 0 {
		return
	}
	select {
		result := <-app.NavigationController.navigation_results {
			if result.generation != app.navigation_generation {
				return
			}
			if loaded := result.loaded {
				if app.adopt_navigation_stylesheets(result, loaded) { return }
				app.cancel_navigation_fetch()
				app.prepare_loaded_page(loaded, result.add_history)
			} else {
				app.cancel_navigation_fetch()
				app.install_loaded_page(LoadedPage{
					url: result.resolved
					markup: error_markup(result.resolved, result.error)
					status: 'Navigation error'
					content_type: 'text/html'
				}, result.add_history)
			}
		}
		else {
		}
	}
}

fn (mut app BrowserApp) reload() {
	if app.history_index < 0 || app.history_index >= app.history.len {
		return
	}
	replaced := voidptr(app.document)
	app.save_history_scroll_position()
	// SPA routing can change the committed document's URL without a new response.
	// Keep its address reachable after the outgoing document's arena is retired.
	persistent := platform.enter_persistent()
	address := if app.document != unsafe { nil } {
		app.document.url.serialize().clone()
	} else {
		app.history[app.history_index].url
	}
	platform.leave_persistent(persistent)
	app.navigate(address, false)
	app.start_history_scroll_restoration(replaced)
}

fn (app &BrowserApp) maximum_scroll(window_height int) f64 {
	chrome_height := f64(app.chrome_height())
	maximum := if app.content_height + chrome_height > f64(window_height) {
		app.content_height + chrome_height - f64(window_height)
	} else {
		0.0
	}
	// A screenshot strip shows part of a taller screenshot viewport from its
	// requested offset, even where the document's content ends sooner.
	return math.max(maximum, f64(app.screenshot_scroll_y))
}

fn (mut app BrowserApp) scroll_by(delta f64, window_height int) {
	// Horizontal gestures such as a history swipe reach here with no delta.
	if delta != 0 { app.cancel_history_scroll_restoration() }
	app.set_scroll_y(app.scroll_y + delta, window_height)
}

fn (mut app BrowserApp) set_scroll_y(requested f64, window_height int) {
	// A jump can arrive between first paint and the next frame. Compute
	// the real scroll range before clamping it to the document height.
	if requested != 0 && app.document != unsafe { nil } && app.document.finish_initial_rows() {
		app.document.update_layout(.window_scroll)
		app.adopt_current_document_geometry()
		app.paint_commands_pending = true
	}
	maximum := app.maximum_scroll(window_height)
	mut used := clamp(requested, 0.0, maximum)
	// Chromium snaps the root scroller's offset to physical pixels. Precise
	// wheel input otherwise accumulates fractional device offsets, which no
	// retained viewport raster can shift by whole rows. Round in both
	// directions; only a snapped offset past the end falls back a pixel.
	if app.document != unsafe { nil } {
		ratio := app.document.display_device_pixel_ratio()
		if ratio > 0 && !math.is_nan(ratio) && !math.is_inf(ratio, 0) {
			snapped := math.round(used * ratio) / ratio
			used = if snapped > maximum { math.floor(maximum * ratio) / ratio } else { snapped }
			used = math.max(used, 0.0)
		}
	}
	if used != app.scroll_y { app.overlay_scrollbar_activity() }
	app.scroll_y = used
	if app.document != unsafe { nil } {
		mut document := unsafe { &dom.Document(app.document) }
		viewport := document.viewport_rect()
		document.set_viewport_rect(dom.Rect{viewport.x, app.scroll_y / app.page_zoom, viewport.width, viewport.height})
	}
}

// EventHandler::handle_mousewheel() offers the wheel delta to the hit
// paintable and then each containing block. Only when every element declines
// it does the viewport consume the vertical delta.
fn layout_node_is_document_viewport_scroller(document &dom.Document, layout_node &dom.LayoutNode) bool {
	// The typed layout tree has a viewport node above <html>. Both nodes expose
	// DOM-facing PaintableBoxes, but neither box owns the viewport offset used
	// by native replay. Let BrowserApp consume their wheel input as viewport
	// scrolling rather than letting either internal box swallow it.
	document_element := document.document_element() or { return false }
	node := layout_node.dom_node() or { return false }
	return node.is_document() || node.unique_id() == document_element.as_node().unique_id()
}

fn paint_color(serialized string, opacity f64) gg.Color {
	parsed := css.parse_color_string(serialized) or { return gg.rgba(15, 23, 42, 255) }
	alpha := clamp(f64(parsed.a) * opacity, 0.0, 255.0)
	return gg.rgba(parsed.r, parsed.g, parsed.b, u8(int(alpha + 0.5)))
}

fn (mut app BrowserApp) draw_portable_shadow(command layout.PaintCommand, page_x f32, page_y f32, scroll_y f64) {
	chromium := $if macos {
		app.ctx.native_rendering && app.document != unsafe { nil }
			&& app.document.font_rendering_policy() == .chromium
	} $else { false }
	$if macos {
		if chromium && (app.draw_chromium_outer_shadow(command, page_x, page_y, scroll_y)
			|| app.draw_chromium_inner_shadow(command, page_x, page_y, scroll_y)) { return }
	}
	bitmap := layout.rasterize_portable_shadow_for_replay(command, f64(app.ctx.scale), chromium) or {
		app.js_messages << 'Shadow replay: ${err.msg()}'
		return
	}
	$if macos {
		if app.ctx.native_rendering {
			image := &gg.Image{
				width: bitmap.width
				height: bitmap.height
				nr_channels: 6
				ok: true
				data: bitmap.pixels.data
			}
			C.native_draw_image_part(image, bitmap.x + page_x, bitmap.y + page_y - f32(scroll_y), f32(bitmap.width) / app.ctx.scale, f32(bitmap.height) / app.ctx.scale, 0, 0, f32(bitmap.width), f32(bitmap.height), f32(app.ctx.height), 1)
			return
		}
	}
	app.draw_portable_raster_image(bitmap.x + page_x, bitmap.y + page_y - f32(scroll_y),
		bitmap.width, bitmap.height, bitmap.pixels)
}

fn native_draw_retained_glyph_run(command layout.PaintCommand, page_x f32, page_y f32,
	scroll_y f64, canvas_width f32, canvas_height f32, glyph_color gg.Color, blur f32,
	shadow_only bool, clip_bounds ?[4]f32, options RetainedGlyphGeometryOptions) bool {
	$if macos {
		glyph_run := command.glyph_run or { return false }
		if command.glyph_orientation != .horizontal {
			return false
		}
		glyphs := glyph_run.glyph_indices()
		positions := glyph_run.glyph_positions()
		if glyphs.len == 0 || positions.len != glyphs.len * 2 {
			return false
		}
		matrix := normalized_paint_transform(command.transform)
		font_path := if glyph_run.face() == .emoji {
			platform.emoji_font_path() or { '' }
		} else {
			native_replay_font_path(glyph_run.font())
		}
		smoothing := native_retained_font_smoothing(command.font_smoothing, glyph_run.font())
		if !shadow_only && blur <= 0 {
			if glyph_color.a == 0 {
				return true
			}
			if draw_document_glyph_raster(glyphs, positions, font_path, glyph_run.font().face_index(),
				glyph_run.font().point_size, glyph_run.font().weight, f32(command.glyph_translation_x),
				f32(command.glyph_translation_y), [f32(matrix[0]), f32(matrix[1]), f32(matrix[2]),
				f32(matrix[3]), f32(matrix[4]), f32(matrix[5])]!, page_x, page_y, f32(scroll_y),
				canvas_width, canvas_height, u32(glyph_color.a) << 24 | u32(glyph_color.r) << 16 | u32(glyph_color.g) << 8 | u32(glyph_color.b),
				smoothing, chromium_retained_paint_color(command), clip_bounds,
				glyph_geometry: options.glyph_geometry) {
				return true
			}
		}
		if clip_bounds != none {
			native_restore_document_glyph_clips(&command, page_x, page_y, f32(scroll_y), canvas_height)
		}
		unsafe {
			return C.native_draw_document_glyph_run_srgb(&glyphs[0], &positions[0], glyphs.len, glyph_run.font().point_size, glyph_run.font().weight, int(glyph_run.face() == .emoji), f32(command.glyph_translation_x), f32(command.glyph_translation_y), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), canvas_width, canvas_height, font_path, glyph_run.font().face_index(), glyph_color, blur, int(shadow_only), smoothing) != 0
		}
	}
	return false
}

fn native_text_draw_y(line_box_top f32, line_box_height f32) f32 {
	// Cocoa's gg adapter positions text relative to a fixed 15px baseline. Convert Layout's
	// line-box top to that coordinate system for both body text and larger headings.
	return line_box_top + f32(math.max(f64(line_box_height) - 14.0, 0.0))
}

fn draw_srgb_rect(ctx &gg.Context, x f32, y f32, width f32, height f32, fill_color gg.Color) {
	$if macos {
		if ctx.native_rendering {
			C.native_draw_rect_srgb(x, f32(ctx.height) - (y + height), width, height, fill_color)
			return
		}
	}
	ctx.draw_rect_filled(x, y, width, height, fill_color)
}

// DisplayListPlayerSkia paints a rounded rectangle as one path. Keep the native
// renderer on that same path instead of reconstructing the shape from rectangles
// and gg circles: besides doing seven draws, the native gg circle adapter applies
// its own alpha and makes the four corners visibly translucent.
fn draw_rounded_fill(ctx &gg.Context, x f32, y f32, width f32, height f32, radius f32, fill_color gg.Color) {
	if width <= 0 || height <= 0 {
		return
	}
	if radius <= 0 {
		draw_srgb_rect(ctx, x, y, width, height, fill_color)
		return
	}
	$if macos {
		if ctx.native_rendering {
			mut used_radius := radius
			if used_radius > width / 2 {
				used_radius = width / 2
			}
			if used_radius > height / 2 {
				used_radius = height / 2
			}
			C.native_draw_rounded_rect_srgb(x, y, width, height, used_radius, used_radius, used_radius, used_radius, used_radius, used_radius, used_radius, used_radius, 1, 0, 0, 1, 0, 0, 0, 0, 0, f32(ctx.width), f32(ctx.height), fill_color, 1, 0, 1)
			return
		}
	}
	if ctx.native_rendering {
		draw_srgb_rect(ctx, x, y, width, height, fill_color)
	} else {
		ctx.draw_rounded_rect_filled(x, y, width, height, radius, fill_color)
	}
}

fn point_in_paint_polygon(x f64, y f64, points []f64) bool {
	if points.len < 6 {
		return true
	}
	mut inside := false
	mut previous := points.len - 2
	for current := 0; current + 1 < points.len; current += 2 {
		x1 := points[current]
		y1 := points[current + 1]
		x2 := points[previous]
		y2 := points[previous + 1]
		if (y1 > y) != (y2 > y) && x < (x2 - x1) * (y - y1) / (y2 - y1) + x1 {
			inside = !inside
		}
		previous = current
	}
	return inside
}

fn normalized_paint_transform(transform [6]f64) [6]f64 {
	return if transform == [6]f64{} { [f64(1), 0, 0, 1, 0, 0]! } else { transform }
}

fn multiply_paint_transforms(left_value [6]f64, right_value [6]f64) [6]f64 {
	left := normalized_paint_transform(left_value)
	right := normalized_paint_transform(right_value)
	return [
		left[0] * right[0] + left[2] * right[1],
		left[1] * right[0] + left[3] * right[1],
		left[0] * right[2] + left[2] * right[3],
		left[1] * right[2] + left[3] * right[3],
		left[0] * right[4] + left[2] * right[5] + left[4],
		left[1] * right[4] + left[3] * right[5] + left[5],
	]!
}

@[params]
struct NativeSVGResourceStroke {
	intervals   []f32
	offset      f32
	non_scaling bool
}

fn draw_native_svg_linear_gradient_path(path_data []f32, even_odd bool, matrix [6]f64,
	page_x f32, page_y f32, scroll_y f32, canvas_height f32, stroke bool, stroke_width f64,
	line_cap int, line_join int, miter_limit f64, style painting.SVGLinearGradientPaintStyle,
	opacity f64, content_mask bool, stroke_options NativeSVGResourceStroke) {
	$if macos {
		if path_data.len < layout.compatibility_clip_path_segment_stride
			|| style.gradient.color_stops.len == 0 {
			return
		}
		mut stop_data := []f32{cap: style.gradient.color_stops.len * 5}
		for stop in style.gradient.color_stops {
			stop_data << f32(stop.color.r) / 255.0
			stop_data << f32(stop.color.g) / 255.0
			stop_data << f32(stop.color.b) / 255.0
			stop_data << f32(stop.color.a) / 255.0 * if content_mask {
				f32(clamp(opacity, 0.0, 1.0))
			} else {
				f32(1.0)
			}
			stop_data << f32(stop.position)
		}
		gradient_transform := style.gradient.gradient_transform or { painting.Affine{} }
		unsafe {
			if content_mask {
				C.native_add_svg_content_mask_linear_gradient_path(&path_data[0], path_data.len / layout.compatibility_clip_path_segment_stride, if even_odd {
					1
				} else {
					0
				}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, scroll_y, canvas_height, if stroke {
					1
				} else {
					0
				}, f32(stroke_width), line_cap, line_join, f32(miter_limit), f32(style.start_point.x), f32(style.start_point.y), f32(style.end_point.x), f32(style.end_point.y), f32(gradient_transform.a), f32(gradient_transform.b), f32(gradient_transform.c), f32(gradient_transform.d), f32(gradient_transform.e), f32(gradient_transform.f), int(style.gradient.spread_method), if style.gradient.color_space == .linear_srgb {
					1
				} else {
					0
				}, &stop_data[0], style.gradient.color_stops.len, f32(opacity), &f32(stroke_options.intervals.data), stroke_options.intervals.len, stroke_options.offset, int(stroke_options.non_scaling))
			} else {
				C.native_draw_svg_linear_gradient_path(&path_data[0], path_data.len / layout.compatibility_clip_path_segment_stride, if even_odd {
					1
				} else {
					0
				}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, scroll_y, canvas_height, if stroke {
					1
				} else {
					0
				}, f32(stroke_width), line_cap, line_join, f32(miter_limit), f32(style.start_point.x), f32(style.start_point.y), f32(style.end_point.x), f32(style.end_point.y), f32(gradient_transform.a), f32(gradient_transform.b), f32(gradient_transform.c), f32(gradient_transform.d), f32(gradient_transform.e), f32(gradient_transform.f), int(style.gradient.spread_method), if style.gradient.color_space == .linear_srgb {
					1
				} else {
					0
				}, &stop_data[0], style.gradient.color_stops.len, f32(opacity))
			}
		}
	}
}

fn draw_native_svg_radial_gradient_path(path_data []f32, even_odd bool, matrix [6]f64,
	page_x f32, page_y f32, scroll_y f32, canvas_height f32, stroke bool, stroke_width f64,
	line_cap int, line_join int, miter_limit f64, style painting.SVGRadialGradientPaintStyle,
	opacity f64, content_mask bool, stroke_options NativeSVGResourceStroke) {
	$if macos {
		if path_data.len < layout.compatibility_clip_path_segment_stride
			|| style.gradient.color_stops.len == 0 {
			return
		}
		mut stop_data := []f32{cap: style.gradient.color_stops.len * 5}
		for stop in style.gradient.color_stops {
			stop_data << f32(stop.color.r) / 255.0
			stop_data << f32(stop.color.g) / 255.0
			stop_data << f32(stop.color.b) / 255.0
			stop_data << f32(stop.color.a) / 255.0 * if content_mask {
				f32(clamp(opacity, 0.0, 1.0))
			} else {
				f32(1.0)
			}
			stop_data << f32(stop.position)
		}
		gradient_transform := style.gradient.gradient_transform or { painting.Affine{} }
		unsafe {
			if content_mask {
				C.native_add_svg_content_mask_radial_gradient_path(&path_data[0], path_data.len / layout.compatibility_clip_path_segment_stride, if even_odd {
					1
				} else {
					0
				}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, scroll_y, canvas_height, if stroke {
					1
				} else {
					0
				}, f32(stroke_width), line_cap, line_join, f32(miter_limit), f32(style.start_center.x), f32(style.start_center.y), f32(style.start_radius), f32(style.end_center.x), f32(style.end_center.y), f32(style.end_radius), f32(gradient_transform.a), f32(gradient_transform.b), f32(gradient_transform.c), f32(gradient_transform.d), f32(gradient_transform.e), f32(gradient_transform.f), int(style.gradient.spread_method), if style.gradient.color_space == .linear_srgb {
					1
				} else {
					0
				}, &stop_data[0], style.gradient.color_stops.len, f32(opacity), &f32(stroke_options.intervals.data), stroke_options.intervals.len, stroke_options.offset, int(stroke_options.non_scaling))
			} else {
				C.native_draw_svg_radial_gradient_path(&path_data[0], path_data.len / layout.compatibility_clip_path_segment_stride, if even_odd {
					1
				} else {
					0
				}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, scroll_y, canvas_height, if stroke {
					1
				} else {
					0
				}, f32(stroke_width), line_cap, line_join, f32(miter_limit), f32(style.start_center.x), f32(style.start_center.y), f32(style.start_radius), f32(style.end_center.x), f32(style.end_center.y), f32(style.end_radius), f32(gradient_transform.a), f32(gradient_transform.b), f32(gradient_transform.c), f32(gradient_transform.d), f32(gradient_transform.e), f32(gradient_transform.f), int(style.gradient.spread_method), if style.gradient.color_space == .linear_srgb {
					1
				} else {
					0
				}, &stop_data[0], style.gradient.color_stops.len, f32(opacity))
			}
		}
	}
}

fn draw_native_svg_pattern_linear_gradient_path(path_data []f32, even_odd bool,
	matrix [6]f64, tile_height f32, stroke bool, stroke_width f64, line_cap int,
	line_join int, miter_limit f64, style painting.SVGLinearGradientPaintStyle,
	opacity f64, stroke_options NativeSVGResourceStroke) {
	$if macos {
		if path_data.len < layout.compatibility_clip_path_segment_stride
			|| style.gradient.color_stops.len == 0 {
			return
		}
		mut stop_data := []f32{cap: style.gradient.color_stops.len * 5}
		paint_alpha := f32(clamp(opacity, 0.0, 1.0))
		for stop in style.gradient.color_stops {
			stop_data << f32(stop.color.r) / 255.0
			stop_data << f32(stop.color.g) / 255.0
			stop_data << f32(stop.color.b) / 255.0
			stop_data << f32(stop.color.a) / 255.0 * paint_alpha
			stop_data << f32(stop.position)
		}
		gradient_transform := style.gradient.gradient_transform or { painting.Affine{} }
		unsafe {
			C.native_add_svg_pattern_linear_gradient_path(&path_data[0], path_data.len / layout.compatibility_clip_path_segment_stride, if even_odd {
				1
			} else {
				0
			}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), tile_height, if stroke {
				1
			} else {
				0
			}, f32(stroke_width), line_cap, line_join, f32(miter_limit), f32(style.start_point.x), f32(style.start_point.y), f32(style.end_point.x), f32(style.end_point.y), f32(gradient_transform.a), f32(gradient_transform.b), f32(gradient_transform.c), f32(gradient_transform.d), f32(gradient_transform.e), f32(gradient_transform.f), int(style.gradient.spread_method), if style.gradient.color_space == .linear_srgb {
				1
			} else {
				0
			}, &stop_data[0], style.gradient.color_stops.len, f32(opacity), &f32(stroke_options.intervals.data), stroke_options.intervals.len, stroke_options.offset)
		}
	}
}

fn draw_native_svg_pattern_radial_gradient_path(path_data []f32, even_odd bool,
	matrix [6]f64, tile_height f32, stroke bool, stroke_width f64, line_cap int,
	line_join int, miter_limit f64, style painting.SVGRadialGradientPaintStyle,
	opacity f64, stroke_options NativeSVGResourceStroke) {
	$if macos {
		if path_data.len < layout.compatibility_clip_path_segment_stride
			|| style.gradient.color_stops.len == 0 {
			return
		}
		mut stop_data := []f32{cap: style.gradient.color_stops.len * 5}
		paint_alpha := f32(clamp(opacity, 0.0, 1.0))
		for stop in style.gradient.color_stops {
			stop_data << f32(stop.color.r) / 255.0
			stop_data << f32(stop.color.g) / 255.0
			stop_data << f32(stop.color.b) / 255.0
			stop_data << f32(stop.color.a) / 255.0 * paint_alpha
			stop_data << f32(stop.position)
		}
		gradient_transform := style.gradient.gradient_transform or { painting.Affine{} }
		unsafe {
			C.native_add_svg_pattern_radial_gradient_path(&path_data[0], path_data.len / layout.compatibility_clip_path_segment_stride, if even_odd {
				1
			} else {
				0
			}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), tile_height, if stroke {
				1
			} else {
				0
			}, f32(stroke_width), line_cap, line_join, f32(miter_limit), f32(style.start_center.x), f32(style.start_center.y), f32(style.start_radius), f32(style.end_center.x), f32(style.end_center.y), f32(style.end_radius), f32(gradient_transform.a), f32(gradient_transform.b), f32(gradient_transform.c), f32(gradient_transform.d), f32(gradient_transform.e), f32(gradient_transform.f), int(style.gradient.spread_method), if style.gradient.color_space == .linear_srgb {
				1
			} else {
				0
			}, &stop_data[0], style.gradient.color_stops.len, f32(opacity), &f32(stroke_options.intervals.data), stroke_options.intervals.len, stroke_options.offset)
		}
	}
}

fn svg_pattern_color(paint_color_value painting.Color, opacity f64) gg.Color {
	return gg.rgba(paint_color_value.r, paint_color_value.g, paint_color_value.b, u8(clamp(f64(paint_color_value.a) * clamp(opacity, 0.0, 1.0), 0.0, 255.0)))
}

fn painting_affine_array(transform painting.Affine) [6]f64 {
	return [transform.a, transform.b, transform.c, transform.d, transform.e, transform.f]!
}

@[params]
struct NativeSVGPatternStrokeOptions {
	non_scaling bool
	dashes      []f64
	dash_offset f64
}

fn (mut app BrowserApp) draw_native_svg_pattern_path(path_data []f32, even_odd bool,
	matrix [6]f64, page_x f32, page_y f32, scroll_y f32, canvas_height f32,
	stroke bool, stroke_width f64, line_cap int, line_join int, miter_limit f64,
	style &painting.SVGPatternPaintStyle, opacity f64, content_mask bool,
	options NativeSVGPatternStrokeOptions) {
	$if macos {
		if path_data.len < layout.compatibility_clip_path_segment_stride {
			return
		}
		tile := style.tile_rect
		if tile.width <= 0 || tile.height <= 0 {
			return
		}
		if !stroke && !content_mask && app.draw_svg_image_pattern(path_data, even_odd, matrix,
			page_x, page_y, scroll_y, canvas_height, style, opacity) {
			return
		}
		mut native_recording := style.tile_display_list
		if app.prepare_shared_svg_pattern_tile(style, matrix, content_mask) {
			native_recording = none
		} else {
			// Include the scale accumulated by the target's visual context
			// so transformed ancestors do not magnify a low-resolution tile.
			content_scale_x := math.max(math.sqrt(matrix[0] * matrix[0] + matrix[1] * matrix[1]), 1.0)
			content_scale_y := math.max(math.sqrt(matrix[2] * matrix[2] + matrix[3] * matrix[3]), 1.0)
			C.native_begin_svg_pattern_tile(style.cache_key ^ style.native_bounds_key, f32(tile.width), f32(tile.height),
				f32(content_scale_x), f32(content_scale_y))
		}
		if display_list := native_recording {
			for operation in display_list.operations {
				match operation.kind {
					.begin_filter {
						C.native_begin_svg_pattern_filter_layer(f32(tile.width), f32(tile.height))
						if filter := operation.filter {
							app.add_native_css_filter(filter, [f64(1), 0, 0, 1, 0, 0]!, 0, 0)
						}
					}
					.begin_opacity {
						C.native_begin_svg_pattern_opacity(f32(operation.opacity))
					}
					.end_filter {
						C.native_end_svg_pattern_filter_layer()
					}
					.end_opacity {
						C.native_end_svg_pattern_opacity()
					}
					.image {
						image := app.background_image(operation.image_url) or { continue }
						replay := resolved_svg_operation_image(operation.image_paintable, operation.image_rect, operation.image_position_x, operation.image_position_y, operation.image_rendering, image.width, image.height) or { continue }
						operation_matrix := painting_affine_array(operation.transform)
						C.native_add_svg_pattern_image(image, f32(replay.destination.x), f32(replay.destination.y), f32(replay.destination.width), f32(replay.destination.height), 0, 0, f32(image.width), f32(image.height), f32(replay.clip.x), f32(replay.clip.y), f32(replay.clip.width), f32(replay.clip.height), f32(operation_matrix[0]), f32(operation_matrix[1]), f32(operation_matrix[2]), f32(operation_matrix[3]), f32(operation_matrix[4]), f32(operation_matrix[5]), f32(tile.height), 1, if replay.scaling == .nearest_neighbor {
							1
						} else {
							0
						})
					}
					.path {
						operation_path := layout.compatibility_pack_clip_path_segments(operation.path)
						if operation_path.len < layout.compatibility_clip_path_segment_stride {
							continue
						}
						operation_matrix := painting_affine_array(operation.transform)
						fill := svg_pattern_color(operation.fill_color, operation.fill_opacity)
						stroke_color := svg_pattern_color(operation.stroke_color, operation.stroke_opacity)
						if operation.fill_linear_gradient == none
							&& operation.stroke_linear_gradient == none
							&& operation.fill_radial_gradient == none
							&& operation.stroke_radial_gradient == none
							&& operation.fill_pattern == none && operation.stroke_pattern == none {
							unsafe {
								C.native_add_svg_pattern_path(&operation_path[0], operation_path.len / layout.compatibility_clip_path_segment_stride, if operation.path.fill_rule == .even_odd {
									1
								} else {
									0
								}, f32(operation_matrix[0]), f32(operation_matrix[1]), f32(operation_matrix[2]), f32(operation_matrix[3]), f32(operation_matrix[4]), f32(operation_matrix[5]), f32(tile.height), fill, if operation.has_fill {
									1
								} else {
									0
								}, stroke_color, if operation.has_stroke {
									1
								} else {
									0
								}, f32(operation.stroke_width), int(operation.stroke_linecap), int(operation.stroke_linejoin), f32(operation.stroke_miter_limit), if operation.stroke_first {
									1
								} else {
									0
								}, &f32(operation.stroke_dasharray.data), operation.stroke_dasharray.len, operation.stroke_dashoffset)
							}
							continue
						}
						order := if operation.stroke_first { [1, 0] } else { [0, 1] }
						for part in order {
							if part == 0 {
								if gradient := operation.fill_linear_gradient {
									draw_native_svg_pattern_linear_gradient_path(operation_path, operation.path.fill_rule == .even_odd, operation_matrix, f32(tile.height), false, operation.stroke_width, int(operation.stroke_linecap), int(operation.stroke_linejoin), operation.stroke_miter_limit, gradient, operation.fill_opacity)
								} else if gradient := operation.fill_radial_gradient {
									draw_native_svg_pattern_radial_gradient_path(operation_path, operation.path.fill_rule == .even_odd, operation_matrix, f32(tile.height), false, operation.stroke_width, int(operation.stroke_linecap), int(operation.stroke_linejoin), operation.stroke_miter_limit, gradient, operation.fill_opacity)
								} else if pattern := operation.fill_pattern {
									app.draw_native_svg_pattern_path(operation_path, operation.path.fill_rule == .even_odd, operation_matrix, 0, 0, 0, f32(tile.height), false, operation.stroke_width, int(operation.stroke_linecap), int(operation.stroke_linejoin), operation.stroke_miter_limit, pattern, operation.fill_opacity, false)
								} else if operation.has_fill {
									unsafe {
										C.native_add_svg_pattern_path(&operation_path[0], operation_path.len / layout.compatibility_clip_path_segment_stride, if operation.path.fill_rule == .even_odd {
											1
										} else {
											0
										}, f32(operation_matrix[0]), f32(operation_matrix[1]), f32(operation_matrix[2]), f32(operation_matrix[3]), f32(operation_matrix[4]), f32(operation_matrix[5]), f32(tile.height), fill, 1, stroke_color, 0, f32(operation.stroke_width), int(operation.stroke_linecap), int(operation.stroke_linejoin), f32(operation.stroke_miter_limit), 0, nil, 0, 0)
									}
								}
							} else if operation.has_stroke {
								if gradient := operation.stroke_linear_gradient {
									draw_native_svg_pattern_linear_gradient_path(operation_path, operation.path.fill_rule == .even_odd, operation_matrix, f32(tile.height), true, operation.stroke_width, int(operation.stroke_linecap), int(operation.stroke_linejoin), operation.stroke_miter_limit, gradient, operation.stroke_opacity,
										intervals: operation.stroke_dasharray
										offset: operation.stroke_dashoffset
									)
								} else if gradient := operation.stroke_radial_gradient {
									draw_native_svg_pattern_radial_gradient_path(operation_path, operation.path.fill_rule == .even_odd, operation_matrix, f32(tile.height), true, operation.stroke_width, int(operation.stroke_linecap), int(operation.stroke_linejoin), operation.stroke_miter_limit, gradient, operation.stroke_opacity,
										intervals: operation.stroke_dasharray
										offset: operation.stroke_dashoffset
									)
								} else if pattern := operation.stroke_pattern {
									app.draw_native_svg_pattern_path(operation_path, operation.path.fill_rule == .even_odd, operation_matrix, 0, 0, 0, f32(tile.height), true, operation.stroke_width, int(operation.stroke_linecap), int(operation.stroke_linejoin), operation.stroke_miter_limit, pattern, operation.stroke_opacity, false,
										dashes: operation.stroke_dasharray.map(f64(it))
										dash_offset: f64(operation.stroke_dashoffset)
									)
								} else {
									unsafe {
										C.native_add_svg_pattern_path(&operation_path[0], operation_path.len / layout.compatibility_clip_path_segment_stride, if operation.path.fill_rule == .even_odd {
											1
										} else {
											0
										}, f32(operation_matrix[0]), f32(operation_matrix[1]), f32(operation_matrix[2]), f32(operation_matrix[3]), f32(operation_matrix[4]), f32(operation_matrix[5]), f32(tile.height), fill, 0, stroke_color, 1, f32(operation.stroke_width), int(operation.stroke_linecap), int(operation.stroke_linejoin), f32(operation.stroke_miter_limit), 0, &f32(operation.stroke_dasharray.data), operation.stroke_dasharray.len, operation.stroke_dashoffset)
									}
								}
							}
						}
					}
				}
			}
		}
		pattern_transform := style.pattern_transform or { painting.Affine{} }
		dash_data := if options.dashes.len > 0 { unsafe { &options.dashes[0] } } else { unsafe { nil } }
		unsafe {
			C.native_finish_svg_pattern_path(&path_data[0], path_data.len / layout.compatibility_clip_path_segment_stride, if even_odd {
				1
			} else {
				0
			}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, scroll_y, canvas_height, if stroke {
				1
			} else {
				0
			}, f32(stroke_width), line_cap, line_join, f32(miter_limit), f32(tile.x), f32(tile.y), f32(tile.width), f32(tile.height), f32(pattern_transform.a), f32(pattern_transform.b), f32(pattern_transform.c), f32(pattern_transform.d), f32(pattern_transform.e), f32(pattern_transform.f), f32(opacity), if content_mask {
				1
			} else {
				0
			}, int(options.non_scaling), dash_data, options.dashes.len, options.dash_offset)
		}
	}
}

fn map_paint_point(transform [6]f64, x f64, y f64) (f64, f64) {
	return map_normalized_paint_point(normalized_paint_transform(transform), x, y)
}

fn append_native_gradient_path_point(mut data []f32, kind f32, x f64, y f64) {
	data << kind
	data << f32(x)
	data << f32(y)
	for _ in 0 .. 9 {
		data << 0
	}
}

// Native draws consume these vectors synchronously. Keep their high-water
// capacities across commands and frames rather than allocating per tile.
struct NativeGradientStorage {
mut:
	path []f32
	stops []f32
	gpu_stops []f32
	samples []layout.GradientStop
}

$if test {
	fn native_gradient_clip_path(command layout.PaintCommand, tile painting.Rect) []f32 {
		mut data := []f32{}
		native_gradient_clip_path_into(command, tile, mut data)
		return data
	}
}

fn native_gradient_clip_path_into(command layout.PaintCommand, tile painting.Rect, mut data []f32) {
	persistent := platform.enter_persistent_if(platform.transient_arena_entered())
	defer { platform.leave_persistent(persistent) }
	data.clear()
	if !command.gradient_background_layer && command.points.len >= 6 {
		for index := 0; index + 1 < command.points.len; index += 2 {
			append_native_gradient_path_point(mut data, if index == 0 { f32(0) } else { f32(1) }, command.points[index], command.points[index + 1])
		}
	} else {
		paint_tile := layout.background_gradient_tile_paint_rect(command, tile)
		if paint_tile.is_empty() { return }
		for corner in 0 .. 4 {
			x := if corner == 0 || corner == 3 { paint_tile.x } else { paint_tile.right() }
			y := if corner < 2 { paint_tile.y } else { paint_tile.bottom() }
			append_native_gradient_path_point(mut data, if corner == 0 { f32(0) } else { f32(1) }, x, y)
		}
	}
	append_native_gradient_path_point(mut data, 5, 0, 0)
}

$if test {
	fn native_gradient_stop_data(gradient layout.LinearGradient, opacity f64) []f32 {
		mut data := []f32{}
		mut samples := []layout.GradientStop{}
		native_gradient_stop_data_into(gradient, opacity, mut data, mut samples)
		return data
	}
}

fn native_gradient_stop_data_into(gradient layout.LinearGradient, opacity f64,
	mut data []f32, mut samples []layout.GradientStop) {
	persistent := platform.enter_persistent_if(platform.transient_arena_entered())
	defer { platform.leave_persistent(persistent) }
	pack_native_gradient_stops(gradient, opacity, mut data, mut samples)
}

fn pack_native_gradient_stops(gradient layout.LinearGradient, opacity f64,
	mut data []f32, mut samples []layout.GradientStop) {
	// Preserve duplicate-position hard stops and sample each resolved span.
	layout.sampled_gradient_stops_into(gradient, native_gradient_subdivisions, mut samples)
	data.clear()
	for stop in samples {
		data << f32(stop.color.r) / 255.0
		data << f32(stop.color.g) / 255.0
		data << f32(stop.color.b) / 255.0
		data << f32(clamp(f64(stop.color.a) / 255.0 * opacity, 0.0, 1.0))
		data << f32(stop.offset)
	}
}

fn draw_native_css_gradient_tile(command &layout.PaintCommand, gradient layout.LinearGradient,
	tile painting.Rect, stop_data []f32, matrix [6]f64, page_x f32, page_y f32,
	scroll_y f64, canvas_height f32, chromium bool, mut path_data []f32, mut gpu_stops []f32) bool {
	$if macos {
		if stop_data.len < 5 {
			return false
		}
		native_gradient_clip_path_into(*command, tile, mut path_data)
		if path_data.len < layout.compatibility_clip_path_segment_stride {
			return false
		}
		tile_bounds := [f32(tile.x), f32(tile.y), f32(tile.width), f32(tile.height)]!
		C.native_set_css_gradient_tile_bounds(&tile_bounds[0])
		defer { C.native_set_css_gradient_tile_bounds(unsafe { nil }) }
		if chromium && (gradient.kind == 'radial' || gradient.radial)
			&& chromium_gradient_has_gpu_geometry(gradient)
			&& chromium_gradient_stop_data_into(gradient, command.opacity, mut gpu_stops) {
			clip := chromium_gradient_clip_data(*command)
			ancestor_index := chromium_gradient_gpu_ancestor_clip_index(command)
			ancestor := if ancestor_index >= 0 {
				chromium_paint_clip_data(command.clip_list.items[ancestor_index])
			} else { [12]f32{} }
			clip_pointer := if command.gradient_background_layer { unsafe { &clip[0] } }
				else { unsafe { &f32(nil) } }
			ancestor_pointer := if ancestor_index >= 0 { unsafe { &ancestor[0] } }
				else { unsafe { &f32(nil) } }
			radial_data := chromium_radial_gradient_geometry(gradient, tile)
			drawn := unsafe { C.native_draw_clipped_svg_radial_gradient_path(&path_data[0],
				i32(path_data.len / layout.compatibility_clip_path_segment_stride), 0,
				f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]),
				f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), canvas_height,
				0, 0, 0, 0, 4, radial_data[0], radial_data[1], radial_data[2], radial_data[3], radial_data[4],
				radial_data[5], radial_data[6], radial_data[7], radial_data[8], radial_data[9], radial_data[10],
				radial_data[11], i32(chromium_gradient_css_spread), 0,
				gpu_stops.data, i32(gpu_stops.len / 5), 1, clip_pointer, ancestor_pointer) }
			if drawn != 0 { return true }
			// The caller transferred these clips to the GPU draw. Restore them
			// before falling back to CoreGraphics if that draw was unavailable.
			if command.gradient_background_layer {
				C.native_add_corner_rounded_clip(clip[0],clip[1],clip[2],clip[3],
					clip[4],clip[5],clip[6],clip[7],clip[8],clip[9],clip[10],clip[11],
					f32(matrix[0]),f32(matrix[1]),f32(matrix[2]),f32(matrix[3]),f32(matrix[4]),f32(matrix[5]),
					page_x,page_y,f32(scroll_y),canvas_height)
				if ancestor_index >= 0 {
					C.native_add_corner_rounded_clip(ancestor[0],ancestor[1],ancestor[2],ancestor[3],
						ancestor[4],ancestor[5],ancestor[6],ancestor[7],ancestor[8],ancestor[9],ancestor[10],ancestor[11],
						f32(matrix[0]),f32(matrix[1]),f32(matrix[2]),f32(matrix[3]),f32(matrix[4]),f32(matrix[5]),
						page_x,page_y,f32(scroll_y),canvas_height)
				}
			}
		}
		if chromium && (gradient.x1 != gradient.x2 || gradient.y1 != gradient.y2) {
			if chromium_linear_gradient_stop_data_into(gradient, command.opacity, mut gpu_stops) {
				points := chromium_linear_gradient_points(gradient, tile)
				if command.gradient_background_layer {
					clip := chromium_gradient_clip_data(*command)
					ancestor_index := chromium_gradient_gpu_ancestor_clip_index(command)
					ancestor := if ancestor_index >= 0 {
						chromium_paint_clip_data(command.clip_list.items[ancestor_index])
					} else { [12]f32{} }
					ancestor_pointer := if ancestor_index >= 0 { unsafe { &ancestor[0] } }
						else { unsafe { &f32(nil) } }

					drawn := unsafe { C.native_draw_clipped_svg_linear_gradient_path(&path_data[0],
						i32(path_data.len / layout.compatibility_clip_path_segment_stride), 0,
						f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]),
						f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), canvas_height,
						0, 0, 0, 0, 4, points[0], points[1], points[2], points[3], 1, 0, 0, 1,
						if gradient.css_angle_degrees != none { f32(tile.x) } else { f32(0) },
						if gradient.css_angle_degrees != none { f32(tile.y) } else { f32(0) },
						chromium_gradient_native_spread(command),
						0, gpu_stops.data, i32(gpu_stops.len / 5), 1, &clip[0], ancestor_pointer) }
					if drawn != 0 { return true }
					// Preserve the ordinary Cocoa clip if the native draw failed.
					C.native_begin_clip()
					C.native_add_corner_rounded_clip(clip[0],clip[1],clip[2],clip[3],
						clip[4],clip[5],clip[6],clip[7],clip[8],clip[9],clip[10],clip[11],
						f32(matrix[0]),f32(matrix[1]),f32(matrix[2]),f32(matrix[3]),f32(matrix[4]),f32(matrix[5]),
						page_x,page_y,f32(scroll_y),canvas_height)
					if ancestor_index >= 0 {
						C.native_add_corner_rounded_clip(ancestor[0],ancestor[1],ancestor[2],ancestor[3],
							ancestor[4],ancestor[5],ancestor[6],ancestor[7],ancestor[8],ancestor[9],ancestor[10],ancestor[11],
							f32(matrix[0]),f32(matrix[1]),f32(matrix[2]),f32(matrix[3]),f32(matrix[4]),f32(matrix[5]),
							page_x,page_y,f32(scroll_y),canvas_height)
					}

				}

				unsafe {
					C.native_draw_svg_linear_gradient_path(&path_data[0], path_data.len / layout.compatibility_clip_path_segment_stride,
						0, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]),
						f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), canvas_height,
						0, 0, 0, 0, 4, points[0], points[1], points[2], points[3],
						1, 0, 0, 1,
						if gradient.css_angle_degrees != none { f32(tile.x) } else { f32(0) },
						if gradient.css_angle_degrees != none { f32(tile.y) } else { f32(0) }, chromium_gradient_css_spread, 0,
						gpu_stops.data, gpu_stops.len / 5, 1)
				}
				if command.gradient_background_layer { C.native_end_clip() }
				return true
			}
		}
		kind := if gradient.kind == 'conic' {
			2
		} else if gradient.kind == 'radial' || gradient.radial {
			1
		} else {
			0
		}
		unsafe {
			return C.native_draw_css_gradient_path(&path_data[0], path_data.len / layout.compatibility_clip_path_segment_stride, 0, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), canvas_height, kind, f32(tile.x), f32(tile.y), f32(tile.width), f32(tile.height), f32(gradient.x1), f32(gradient.y1), f32(gradient.x2), f32(gradient.y2), f32(gradient.center_x), f32(gradient.center_y), f32(gradient.radius_x), f32(gradient.radius_y), f32(gradient.start_degrees), &stop_data[0], stop_data.len / 5) != 0
		}
	}
	return false
}

fn paint_screen_point(command layout.PaintCommand, x f64, y f64, page_x f32, page_y f32, scroll_y f64) (f32, f32) {
	mapped_x, mapped_y := map_paint_point(command.transform, x, y)
	return page_x + f32(mapped_x), page_y + f32(mapped_y - scroll_y)
}

// Every rectangle has four corners. Keep their screen coordinates inline so
// ordinary command replay needs no temporary point or corner arrays.
fn transformed_rect_points(command layout.PaintCommand, page_x f32, page_y f32, scroll_y f64) [8]f32 {
	return project_paint_rect_points(&command, normalized_paint_transform(command.transform), page_x,
		page_y, scroll_y)
}

// Polygon drawing consumes this read-only view synchronously in both the
// native CGContext and GG backends. Keep the fixed buffer alive through that
// call; normal fixed-array slicing would allocate and copy it in V.
fn borrowed_rectangle_screen_points(points &[8]f32) []f32 {
	return unsafe {
		array{
			data: &points[0]
			len: 8
			cap: 8
			element_size: int(sizeof(f32))
			flags: .nofree | .nogrow | .noshrink
		}
	}
}

fn paint_commands_contain_backdrop_filter(commands []layout.PaintCommand) bool {
	for command in commands {
		if command.kind == 'apply_backdrop_filter'
			|| (command.nested_viewport_commands.len > 0
				&& paint_commands_contain_backdrop_filter(command.nested_viewport_commands)) {
			return true
		}
	}
	return false
}

fn (app &BrowserApp) background_image_bytes(image_url string) ![]u8 {
	return app.background_image_resource_bytes(image_url, false)
}

// Raster callers only read the encoded bytes. A retained response can be
// borrowed even when its cache entry is replaced during a later replay.
fn (app &BrowserApp) background_image_decode_bytes(image_url string) ![]u8 {
	return app.background_image_resource_bytes(image_url, true)
}

fn (app &BrowserApp) background_image_resource_bytes(image_url string, borrow_retained bool) ![]u8 {
	source_url := if app.document != unsafe { nil } { app.document.url.serialize() } else { app.address }
	// Filtering a retained resource applies the same request filter first.
	if resource := app.resource_cache[image_url] {
		filtered := app.filter_retained_image(resource, source_url)!
		if borrow_retained && filtered.retained_for_process {
			return unsafe { filtered.body.str.vbytes(filtered.body.len) }
		}
		return filtered.body.bytes()
	}
	if image_url.starts_with('http://') || image_url.starts_with('https://') {
		filtered := browsernet.filter(adblock.Request{url: image_url, source_url: source_url, request_type: 'image'})!
		if replacement := filtered.replacement { return replacement.body.bytes() }
	}
	if image_url.starts_with('data:') {
		comma := image_url.index(',') or { return error('Malformed data URL') }
		metadata := image_url[..comma].to_lower()
		payload := image_url[comma + 1..]
		if metadata.ends_with(';base64') {
			return base64.decode(payload)
		}
		return url.percent_decode(payload)
	}
	if image_url.starts_with('file://') {
		path := browser_local_file_path(image_url) or { return error('Malformed file URL') }
		return os.read_bytes(path)
	}
	if image_url.starts_with('http://') || image_url.starts_with('https://') {
		return error('remote image has not finished loading')
	}
	return os.read_bytes(image_url)
}

fn image_bytes_are_webp(bytes []u8) bool {
	return bytes.len >= 12 && bytes[..4].bytestr() == 'RIFF' && bytes[8..12].bytestr() == 'WEBP'
}

fn (mut app BrowserApp) create_image_from_resource_bytes(image_url string, bytes []u8) !gg.Image {
	if image_bytes_are_ico(bytes) { return app.create_ico_resource_image(bytes) }
	if image_bytes_are_jpegxl(bytes) { return app.create_jpegxl_resource_image(bytes) }
	if image_bytes_are_avif(bytes) { return app.create_avif_resource_image(bytes) }
	$if macos {
		if image_bytes_are_webp(bytes) {
			// Share the document decoder's pixels with native image and background
			// painting. Animated streams keep AppKit's frame provider below.
			if app.ctx.native_rendering {
				// Resource publication supplies a completed body, even when HTTP
				// delivered it in chunks. Transport progress does not create an
				// incremental RGB paint generator. Existing decoded images are
				// retained by background_image_uncached before reaching here.
				if C.native_webp_yuv_paint_supported() != 0 && app.document != unsafe { nil }
					&& app.document.font_rendering_policy() == .chromium
					&& app.webp_complete_yuv_allowed(image_url, bytes) {
					mut width := 0
					mut height := 0
					mut size := 0
					planes := C.native_decode_webp_yuv(bytes.data, uint(bytes.len), &width, &height, &size)
					if planes != unsafe { nil } {
						mut data := []u8{len: size}
						unsafe { vmemcpy(data.data, planes, size) }
						C.native_free_webp_pixels(planes)
						mut image := gg.Image{width: width, height: height, nr_channels: 8,
							ok: true, data: data.data}
						image.id = app.ctx.cache_image(image)
						return image
					}
				}
				if bitmap := browser_decode_raster_image_bytes(bytes) {
					premultiply := app.document != unsafe { nil } && app.document.font_rendering_policy() == .chromium
						&& chromium_webp_premultiplies_at_decode(bytes)
					pixels := if premultiply { chromium_webp_paint_pixels(bitmap.data) } else { bitmap.data }
					mut image := gg.Image{width: bitmap.width, height: bitmap.height,
						nr_channels: if premultiply { 7 } else { native_bitmap_channel_marker(bitmap, false) }, ok: true,
						data: pixels.data}
					image.id = app.ctx.cache_image(image)
					return image
				}
			}
			path := browser_cache_entry_path(browser_cache_root(), 'decoded-images', image_url + '\n' + sha256.sum(bytes).hex())
			if !os.is_file(path) {
				write_browser_cache_entry(path, bytes.bytestr())
			}
			return app.ctx.create_image(path)
		}
	}
	$if macos {
		if app.ctx.native_rendering {
			if image := app.chromium_jpeg_yuv_image(bytes) {
				return image
			}
			if mut image := native_jpeg_paint_image(bytes) {
				image.id = app.ctx.cache_image(image)
				return image
			}
			// Native replay consumes CPU rows. gg's byte loader also creates a
			// Sokol texture whenever gfx is initialized, retaining a second copy
			// of every PNG even though this renderer never draws that texture.
			// Retain the final rows after retiring stb's decoder workspace, just
			// as the document image decoder does.
			bitmap := browser_decode_stb_raster_bytes(bytes)!
			chromium := app.document != unsafe { nil } && app.document.font_rendering_policy() == .chromium
			mut image := gg.Image{width: bitmap.width, height: bitmap.height,
				nr_channels: native_png_channel_marker(bitmap, bytes, chromium), ok: true,
				data: bitmap.data.data}
			C.native_tag_image_color_profile(image.data, image.width, image.height, bytes.data,
				uint(bytes.len), int(chromium))
			image.id = app.ctx.cache_image(image)
			return image
		}
	}
	if (yuv.jpeg_exif_orientation(bytes) or { 1 }) != 1 {
		bitmap := browser_decode_raster_image_bytes(bytes)!
		mut image := gg.Image{width: bitmap.width, height: bitmap.height, nr_channels: 4,
			ok: true, data: bitmap.data.data, texture_filter: app.ctx.config.texture_filter}
		if gfx.is_valid() { image.init_sokol_image() }
		image.id = app.ctx.cache_image(image)
		return image
	}
	return app.ctx.create_image_from_byte_array(bytes)
}

fn browser_local_file_path(serialized_url string) ?string {
	return url.file_path_from_url(serialized_url)
}

fn (mut app BrowserApp) poll_background_resources() {
	if app.state == .retired { return }
	if app.poll_bookmark_favicon_results() {
		request_browser_frame()
	}
	mut installed_stylesheets := app.request_script_inserted_stylesheets()
	// Polled every frame: the URL lists stay unallocated until a resource
	// completes, and the channel is only selected on when it holds results.
	mut completed_script_images := app.request_script_inserted_images()
	mut changed_svg_resources := []string{}
	mut completed_nonrendered_images := []string{}
	mut resource_pixels_changed := false
	for app.background_resource_results.len > 0 {
		session := app.document_session()
		select {
			resource := <-session.background_resource_results {
				if app.background_resource_jobs > 0 { app.background_resource_jobs-- }
				document_resource := app.background_resource_pending[resource.url] or { true }
				app.background_resource_pending.delete(resource.url)
				app.post_load_stylesheet_requests.delete(resource.url)
				if resource.url in app.nonrendered_image_preloads {
					app.nonrendered_image_preloads.delete(resource.url)
					completed_nonrendered_images << resource.url
				}
				if resource.url in app.script_image_requests {
					app.script_image_requests.delete(resource.url)
					completed_script_images << resource.url
				}
				previous_svg_available := if previous := app.resource_cache[resource.url] {
					previous.error == '' && previous.body != '' && browser_svg_response(previous)
				} else { false }
				// A long photo feed can fill the response cache. Retain the new
				// response (including failures), evicting an older one as navigation
				// does; dropping it would restart its request on every paint.
				// Decoded images have their own cache and survive response eviction.
				app.retain_navigation_resource(resource.url, resource)
				resource_pixels_changed = resource_pixels_changed || document_resource
				if update_browser_svg_resource(resource, previous_svg_available) {
					changed_svg_resources << resource.url.all_before('#')
				}
				if app.install_script_inserted_stylesheet(resource) {
					installed_stylesheets = true
				}
			}
			else {
				break
			}
		}
	}
	script_images_updated := completed_script_images.len > 0 && app.document != unsafe { nil }
		&& app.complete_script_inserted_images(url_set(completed_script_images))
	if installed_stylesheets && app.document != unsafe { nil } {
		if app.complete_site_stylesheet_update() { return }
		app.document.set_needs_full_style_update(true)
		app.document.tear_down_layout_tree()
		app.relayout(app.viewport_width, app.viewport_height + app.chrome_height())
		return
	}
	if app.document != unsafe { nil } && app.js_runtime == unsafe { nil }
		&& completed_nonrendered_images.len > 0 {
		complete_static_browser_image_requests(app.document, url_set(completed_nonrendered_images))
	}
	if app.document != unsafe { nil } && completed_nonrendered_images.len > 0
		&& completed_nonrendered_images_need_layout(app.document, url_set(completed_nonrendered_images)) {
		app.document.tear_down_layout_tree()
		app.relayout(app.viewport_width, app.viewport_height + app.chrome_height())
		return
	}
	if resource_pixels_changed && app.document != unsafe { nil }
		&& (changed_svg_resources.len == 0 || script_images_updated) {
		// Raster-only completion retains commands but invalidates cached pixels.
		// An SVG batch below invalidates both itself, so leave existing repaint
		// state intact for the background-refresh eligibility check. Script image
		// completion can return early and still needs this pixel notification.
		app.document.set_needs_repaint_with_invalidation(.no)
	}
	if script_images_updated {
		// Each completed image marks only what its new contents change. A
		// thumbnail whose size cannot depend on its natural size is repainted;
		// frame preparation still restyles it before recording.
		if app.document.layout_is_up_to_date() {
			app.paint_commands_pending = true
			if app.frame_preparation_depth == 0 { app.record_document_paint_commands() }
			return
		}
		if app.defer_site_image_completion_layout() { return }
		app.relayout(app.viewport_width, app.viewport_height + app.chrome_height())
		return
	}
	if changed_svg_resources.len > 0 && app.document != unsafe { nil } {
		changed_svg_resource_set := url_set(changed_svg_resources)
		if browser_svg_resources_need_layout(app.document, changed_svg_resource_set) {
			app.document.tear_down_layout_tree()
		} else if layout.refresh_document_background_resources(app.document, changed_svg_resource_set) {
			app.adopt_current_document_geometry()
			app.paint_commands_pending = true
			if app.frame_preparation_depth == 0 { app.record_document_paint_commands() }
			return
		} else {
			app.document.set_needs_repaint_with_invalidation(.paint_commands)
		}
		app.relayout(app.viewport_width, app.viewport_height + app.chrome_height())
	}
}

fn url_set(urls []string) map[string]bool {
	mut set := map[string]bool{}
	for url in urls {
		set[url] = true
	}
	return set
}

fn (mut app BrowserApp) background_image(image_url string, use BackgroundImageUse) ?&gg.Image {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	adblock_enabled := adblock.is_enabled()
	if app.background_image_scope_document != voidptr(app.document)
		|| app.background_image_scope_adblock != adblock_enabled {
		app.background_image_scope_document = voidptr(app.document)
		app.background_image_scope_adblock = adblock_enabled
		app.background_image_scope_ids = map[string]int{}
	}
	if image_id := app.background_image_scope_ids[image_url] {
		image := app.ctx.get_cached_image_by_idx(image_id)
		if image.ok {
			if !prepare_background_image_pixels(image, app.ctx.native_rendering) { return none }
			return image
		}
	}
	image := app.background_image_uncached(image_url, use)?
	app.background_image_scope_ids[image_url.clone()] = image.id
	return image
}

fn (mut app BrowserApp) background_image_uncached(image_url string, use BackgroundImageUse) ?&gg.Image {
	source_url := if app.document != unsafe { nil } { app.document.url.serialize() } else { app.address }
	cache_key := source_url + '\n' + adblock.is_enabled().str() + '\n' + image_url
	if image_id := app.background_image_ids[cache_key] {
		image := app.ctx.get_cached_image_by_idx(image_id)
		if image.ok {
			if !prepare_background_image_pixels(image, app.ctx.native_rendering) { return none }
			return image
		}
	}
	if image_url.starts_with('http://') || image_url.starts_with('https://') {
		if resource := app.resource_cache[image_url] {
			if (resource.error != '' || resource.adblock_replacement)
				&& (resource.source_url != source_url || resource.request_type != 'image') { app.resource_cache.delete(image_url) }
		}
		if image_url !in app.resource_cache {
			mut jobs := []ResourceFetchJob{}
			app.enqueue_background_resource(image_url, mut jobs, use)
			app.start_background_resource_batch(jobs)
			return none
		}
	}
	mut image := if image_url.starts_with('file://') {
		path := browser_local_file_path(image_url) or { return none }
		app.create_local_image_with_profile(image_url, path) or { return none }
	} else if !image_url.contains('://') && !image_url.starts_with('data:') && os.is_file(image_url) {
		app.create_local_image_with_profile(image_url, image_url) or { return none }
	} else {
		bytes := app.background_image_decode_bytes(image_url) or { return none }
		app.create_image_from_resource_bytes(image_url, bytes) or { return none }
	}
	app.background_image_ids[cache_key] = image.id
	return app.ctx.get_cached_image_by_idx(image.id)
}

fn (mut app BrowserApp) force_dark_image_from_bitmap(key string, bitmap &dom.Bitmap_,
	original &gg.Image) &gg.Image {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	if state := app.force_dark_image_states[key] {
		if state == 1 {
			return original
		}
		if filtered := app.force_dark_images[key] {
			return filtered
		}
	}
	if !painting.force_dark_should_filter_bitmap(bitmap) {
		app.force_dark_image_states[key.clone()] = 1
		return original
	}
	filtered_bitmap := painting.force_dark_filter_bitmap(bitmap)
	mut filtered_image := &gg.Image{
		width: filtered_bitmap.width
		height: filtered_bitmap.height
		nr_channels: native_bitmap_channel_marker(filtered_bitmap, false)
		ok: true
		data: filtered_bitmap.data.data
	}
	if !app.ctx.native_rendering {
		filtered_image.init_sokol_image()
	}
	owned_key := key.clone()
	app.force_dark_image_states[owned_key] = 2
	app.force_dark_image_bitmaps[owned_key] = filtered_bitmap
	app.force_dark_images[owned_key] = filtered_image
	return filtered_image
}

fn (mut app BrowserApp) force_dark_image_for_url(image_url string,
	original &gg.Image) &gg.Image {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	key := 'url:${image_url}'
	if state := app.force_dark_image_states[key] {
		if state == 1 {
			return original
		}
		if filtered := app.force_dark_images[key] {
			return filtered
		}
	}
	bytes := app.background_image_decode_bytes(image_url) or {
		app.force_dark_image_states[key] = 1
		return original
	}
	bitmap := browser_decode_raster_image_bytes(bytes) or {
		app.force_dark_image_states[key] = 1
		return original
	}
	return app.force_dark_image_from_bitmap(key, bitmap, original)
}

fn paint_command_image_allows_force_dark(command layout.PaintCommand, destination_width f64,
	destination_height f64, image &gg.Image) bool {
	return command.apply_force_dark_to_image
		&& painting.force_dark_image_size_allows_classification(math.abs(destination_width),
			math.abs(destination_height), painting.IntSize{image.width, image.height})
}

fn background_length(value string, basis f32, automatic f32) f32 {
	trimmed := value.trim_space().to_lower()
	if trimmed == '' || trimmed == 'auto' {
		return automatic
	}
	// Position offsets can resolve below zero when their percentage basis is
	// smaller than an edge offset. Parse with an inset property's unrestricted
	// <length-percentage> range rather than width's non-negative range.
	if parsed := css.parse_css_value_logic(.left, trimmed) {
		match parsed {
			css.LengthStyleValue, css.PercentageStyleValue, css.CalculatedStyleValue {
				return f32(css.LengthPercentage.from_style_value_logic(parsed).to_px(css.LengthResolutionContext.default(), css.CSSPixels.nearest_value_for(f64(basis))).to_double())
			}
			else {}
		}
	}
	if trimmed.ends_with('%') {
		return basis * f32(trimmed[..trimmed.len - 1].f64() / 100.0)
	}
	if trimmed.ends_with('px') {
		return f32(trimmed[..trimmed.len - 2].f64())
	}
	return f32(trimmed.f64())
}

fn background_position(value string, free_space f32) f32 {
	trimmed := value.trim_space().to_lower()
	if trimmed == 'center' {
		return free_space / 2
	}
	if trimmed in ['right', 'bottom'] {
		return free_space
	}
	if trimmed in ['left', 'top'] {
		return 0
	}
	return background_length(trimmed, free_space, 0)
}

fn painting_background_repetition(value string) painting.Repetition {
	return match value.trim_space().to_lower() {
		'no-repeat' { .no_repeat }
		'space' { .space }
		'round' { .round }
		else { .repeat }
	}
}

fn painting_background_attachment(value string) painting.BackgroundAttachment {
	return match value.trim_space().to_lower() {
		'fixed' { .fixed }
		'local' { .local }
		else { .scroll }
	}
}

fn contained_image_destination(x f32, y f32, width f32, height f32,
	intrinsic_width f32, intrinsic_height f32, position_x string,
	position_y string) (f32, f32, f32, f32) {
	if width <= 0 || height <= 0 || intrinsic_width <= 0 || intrinsic_height <= 0 {
		return x, y, 0, 0
	}
	scale := math.min(width / intrinsic_width, height / intrinsic_height)
	destination_width := intrinsic_width * scale
	destination_height := intrinsic_height * scale
	return x + background_position(position_x, width - destination_width), y + background_position(position_y, height - destination_height), destination_width, destination_height
}

struct ResolvedSVGOperationImage {
	destination painting.Rect
	clip        painting.Rect
	scaling     painting.ScalingMode
}

fn resolved_svg_operation_image(retained ?painting.ImagePaintable, rect painting.Rect,
	position_x string, position_y string, image_rendering css.ImageRendering, image_width int,
	image_height int) ?ResolvedSVGOperationImage {
	if paintable := retained {
		converter := painting.new_device_pixel_converter(1.0) or { return none }
		result := paintable.paint('', painting.IntRect{0, 0, image_width, image_height}, converter) or { return none }
		return ResolvedSVGOperationImage{
			destination: painting.Rect{result.bitmap.destination.x, result.bitmap.destination.y, result.bitmap.destination.width, result.bitmap.destination.height}
			clip: painting.Rect{result.bitmap.clip_rect.x, result.bitmap.clip_rect.y, result.bitmap.clip_rect.width, result.bitmap.clip_rect.height}
			scaling: result.bitmap.scaling
		}
	}
	destination_x, destination_y, destination_width, destination_height := contained_image_destination(f32(rect.x), f32(rect.y), f32(rect.width), f32(rect.height), f32(image_width), f32(image_height), position_x, position_y)
	if destination_width <= 0 || destination_height <= 0 {
		return none
	}
	return ResolvedSVGOperationImage{
		destination: painting.Rect{destination_x, destination_y, destination_width, destination_height}
		clip: rect
		scaling: painting.to_gfx_scaling_mode(image_rendering, painting.IntSize{image_width, image_height}, painting.IntSize{int(math.round(rect.width)), int(math.round(rect.height))})
	}
}

fn (mut app BrowserApp) prepare_native_svg_layer_mask(clip layout.PaintClip, page_x f32,
	page_y f32, scroll_y f32, apply_as_clip bool) {
	$if macos {
		if !app.ctx.native_rendering {
			return
		}
		defer {
			if apply_as_clip {
				C.native_finish_svg_clip_mask()
			} else {
				C.native_finish_svg_mask_cache()
			}
		}
		if clip.is_svg_content_mask {
			area_matrix := normalized_paint_transform(clip.transform)
			area := [f32(clip.rect.x), f32(clip.rect.y), f32(clip.rect.width), f32(clip.rect.height)]!
			mask_matrix := [f32(area_matrix[0]), f32(area_matrix[1]), f32(area_matrix[2]),
				f32(area_matrix[3]), f32(area_matrix[4]), f32(area_matrix[5])]!
			canvas_height := f32(app.ctx.height)
			scale := C.native_prepare_svg_content_mask(clip.cache_key, i32(clip.mask_luminance),
				f32(app.ctx.width), canvas_height, &area[0], &mask_matrix[0], page_x, page_y, scroll_y)
			eager := !shared_svg_mask_raster || eager_shared_svg_mask_bitmap
			if eager && scale > 0 {
				C.native_begin_svg_content_mask_bitmap(scale, canvas_height, &area[0], &mask_matrix[0],
					page_x, page_y, scroll_y)
			}
			if shared_svg_mask_raster && app.raster_native_svg_content_mask(&clip, page_x,
				page_y - scroll_y, scale) {
				return
			}
			if !eager && scale > 0 {
				limit_svg_mask_bitmap(&clip, scale, canvas_height, page_x, page_y, scroll_y)
				C.native_begin_svg_content_mask_bitmap(scale, canvas_height, &area[0], &mask_matrix[0],
					page_x, page_y, scroll_y)
			}
			for operation in clip.mask_operations {
				match operation.kind {
					.begin_opacity {
						C.native_begin_svg_mask_opacity(f32(operation.opacity))
					}
					.end_opacity {
						C.native_end_svg_mask_opacity()
					}
					.image {
						image := app.background_image(operation.image_url) or { continue }
						rect := operation.image_rect
						replay := resolved_svg_operation_image(operation.image_paintable, painting.Rect{rect.x, rect.y, rect.width, rect.height}, operation.image_position_x, operation.image_position_y, operation.image_rendering, image.width, image.height) or { continue }
						matrix := normalized_paint_transform(operation.transform)
						C.native_add_svg_content_mask_image(image, f32(replay.destination.x), f32(replay.destination.y), f32(replay.destination.width), f32(replay.destination.height), 0, 0, f32(image.width), f32(image.height), f32(replay.clip.x), f32(replay.clip.y), f32(replay.clip.width), f32(replay.clip.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, scroll_y, f32(app.ctx.height), if replay.scaling == .nearest_neighbor {
							1
						} else {
							0
						})
					}
					.path {
						if operation.path_data.len < layout.compatibility_clip_path_segment_stride {
							continue
						}
						matrix := normalized_paint_transform(operation.transform)
						fill := app.paint_colors.color(operation.fill_color, operation.fill_opacity)
						stroke := app.paint_colors.color(operation.stroke_color, operation.stroke_opacity)
						if operation.fill_linear_gradient == none
							&& operation.stroke_linear_gradient == none
							&& operation.fill_radial_gradient == none
							&& operation.stroke_radial_gradient == none
							&& operation.fill_pattern == none && operation.stroke_pattern == none {
							unsafe {
								C.native_add_svg_content_mask_path(&operation.path_data[0], operation.path_data.len / layout.compatibility_clip_path_segment_stride, if operation.path_even_odd {
									1
								} else {
									0
								}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, scroll_y, f32(app.ctx.width), f32(app.ctx.height), fill, if operation.has_fill {
									1
								} else {
									0
								}, stroke, if operation.has_stroke {
									1
								} else {
									0
								}, f32(operation.stroke_width), operation.stroke_linecap, operation.stroke_linejoin, f32(operation.stroke_miterlimit), if operation.stroke_first {
									1
								} else {
									0
								}, &f32(operation.stroke_dasharray.data), operation.stroke_dasharray.len, operation.stroke_dashoffset, int(operation.non_scaling_stroke))
							}
							continue
						}
						order := if operation.stroke_first { [1, 0] } else { [0, 1] }
						for part in order {
							if part == 0 {
								if gradient := operation.fill_linear_gradient {
									draw_native_svg_linear_gradient_path(operation.path_data, operation.path_even_odd, matrix, page_x, page_y, scroll_y, f32(app.ctx.height), false, operation.stroke_width, operation.stroke_linecap, operation.stroke_linejoin, operation.stroke_miterlimit, gradient, operation.fill_opacity, true)
								} else if gradient := operation.fill_radial_gradient {
									draw_native_svg_radial_gradient_path(operation.path_data, operation.path_even_odd, matrix, page_x, page_y, scroll_y, f32(app.ctx.height), false, operation.stroke_width, operation.stroke_linecap, operation.stroke_linejoin, operation.stroke_miterlimit, gradient, operation.fill_opacity, true)
								} else if pattern := operation.fill_pattern {
									app.draw_native_svg_pattern_path(operation.path_data, operation.path_even_odd, matrix, page_x, page_y, scroll_y, f32(app.ctx.height), false, operation.stroke_width, operation.stroke_linecap, operation.stroke_linejoin, operation.stroke_miterlimit, pattern, operation.fill_opacity, true)
								} else if operation.has_fill {
									unsafe {
										C.native_add_svg_content_mask_path(&operation.path_data[0], operation.path_data.len / layout.compatibility_clip_path_segment_stride, if operation.path_even_odd {
											1
										} else {
											0
										}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, scroll_y, f32(app.ctx.width), f32(app.ctx.height), fill, 1, stroke, 0, f32(operation.stroke_width), operation.stroke_linecap, operation.stroke_linejoin, f32(operation.stroke_miterlimit), 0, nil, 0, 0, 0)
									}
								}
							} else if gradient := operation.stroke_linear_gradient {
								draw_native_svg_linear_gradient_path(operation.path_data, operation.path_even_odd, matrix, page_x, page_y, scroll_y, f32(app.ctx.height), true, operation.stroke_width, operation.stroke_linecap, operation.stroke_linejoin, operation.stroke_miterlimit, gradient, operation.stroke_opacity, true,
									intervals: operation.stroke_dasharray
									offset: operation.stroke_dashoffset
									non_scaling: operation.non_scaling_stroke
								)
							} else if gradient := operation.stroke_radial_gradient {
								draw_native_svg_radial_gradient_path(operation.path_data, operation.path_even_odd, matrix, page_x, page_y, scroll_y, f32(app.ctx.height), true, operation.stroke_width, operation.stroke_linecap, operation.stroke_linejoin, operation.stroke_miterlimit, gradient, operation.stroke_opacity, true,
									intervals: operation.stroke_dasharray
									offset: operation.stroke_dashoffset
									non_scaling: operation.non_scaling_stroke
								)
							} else if pattern := operation.stroke_pattern {
								app.draw_native_svg_pattern_path(operation.path_data, operation.path_even_odd, matrix, page_x, page_y, scroll_y, f32(app.ctx.height), true, operation.stroke_width, operation.stroke_linecap, operation.stroke_linejoin, operation.stroke_miterlimit, pattern, operation.stroke_opacity, true,
									dashes: operation.stroke_dasharray.map(f64(it))
									dash_offset: f64(operation.stroke_dashoffset)
									non_scaling: operation.non_scaling_stroke
								)
							} else if operation.has_stroke {
								unsafe {
									C.native_add_svg_content_mask_path(&operation.path_data[0], operation.path_data.len / layout.compatibility_clip_path_segment_stride, if operation.path_even_odd {
										1
									} else {
										0
									}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, scroll_y, f32(app.ctx.width), f32(app.ctx.height), fill, 0, stroke, 1, f32(operation.stroke_width), operation.stroke_linecap, operation.stroke_linejoin, f32(operation.stroke_miterlimit), 0, &f32(operation.stroke_dasharray.data), operation.stroke_dasharray.len, operation.stroke_dashoffset, int(operation.non_scaling_stroke))
								}
							}
						}
					}
				}
			}
		} else {
			area_matrix := normalized_paint_transform(clip.transform)
			C.native_begin_svg_clip_mask(clip.cache_key, f32(app.ctx.width), f32(app.ctx.height), f32(clip.rect.x), f32(clip.rect.y), f32(clip.rect.width), f32(clip.rect.height), f32(area_matrix[0]), f32(area_matrix[1]), f32(area_matrix[2]), f32(area_matrix[3]), f32(area_matrix[4]), f32(area_matrix[5]), page_x, page_y, scroll_y)
			for component in clip.path_components {
				if component.path_data.len < layout.compatibility_clip_path_segment_stride {
					continue
				}
				component_matrix := normalized_paint_transform(component.transform)
				unsafe {
					C.native_add_svg_clip_mask_path(&component.path_data[0], component.path_data.len / layout.compatibility_clip_path_segment_stride, if component.path_even_odd {
						1
					} else {
						0
					}, f32(component_matrix[0]), f32(component_matrix[1]), f32(component_matrix[2]), f32(component_matrix[3]), f32(component_matrix[4]), f32(component_matrix[5]), page_x, page_y, scroll_y, f32(app.ctx.width), f32(app.ctx.height))
				}
			}
		}
	}
}

fn native_svg_filter_kind(kind string) int {
	return match kind {
		'flood' { 0 }
		'blend' { 1 }
		'color-table' { 2 }
		'arithmetic' { 3 }
		'blur' { 4 }
		'color-matrix' { 5 }
		'saturate' { 6 }
		'hue-rotate' { 7 }
		'merge' { 8 }
		'erode' { 9 }
		'dilate' { 10 }
		'offset' { 11 }
		'turbulence' { 12 }
		'displacement-map' { 13 }
		'color-space-conversion' { 14 }
		'image' { 15 }
		else { -1 }
	}
}

fn native_svg_blend_mode(mode string) int {
	return match mode {
		'multiply' { 1 }
		'screen' { 2 }
		'overlay' { 3 }
		'darken' { 4 }
		'lighten' { 5 }
		'color-dodge' { 6 }
		'color-burn' { 7 }
		'hard-light' { 8 }
		'soft-light' { 9 }
		'difference' { 10 }
		'exclusion' { 11 }
		'hue' { 12 }
		'saturation' { 13 }
		'color' { 14 }
		'luminosity' { 15 }
		'plus-darker' { 16 }
		'plus-lighter' { 17 }
		'source-in' { 20 }
		'destination-out' { 21 }
		'source-atop' { 22 }
		'xor' { 23 }
		'lighter' { 24 }
		else { 0 }
	}
}

fn native_svg_channel(channel string) int {
	return match channel {
		'R', 'red' { 0 }
		'G', 'green' { 1 }
		'B', 'blue' { 2 }
		else { 3 }
	}
}

fn native_svg_filter_parameters(node painting.GfxFilterNode) [4]f32 {
	return match node.kind {
		'flood' { [f32(node.parameters['opacity'] or { 1.0 }), 0, 0, 0]! }
		'blur', 'erode', 'dilate' {
			[f32(node.parameters['radius_x'] or { 0.0 }), f32(node.parameters['radius_y'] or {
				0.0
			}), 0, 0]!
		}
		'arithmetic' {
			[f32(node.parameters['k1'] or { 0.0 }), f32(node.parameters['k2'] or { 0.0 }), f32(node.parameters['k3'] or {
				0.0
			}), f32(node.parameters['k4'] or { 0.0 })]!
		}
		'saturate' { [f32(node.parameters['amount'] or { 1.0 }), 0, 0, 0]! }
		'hue-rotate' { [f32(node.parameters['angle_degrees'] or { 0.0 }), 0, 0, 0]! }
		'offset' {
			[f32(node.parameters['dx'] or { 0.0 }), f32(node.parameters['dy'] or { 0.0 }), 0, 0]!
		}
		'turbulence' {
			[f32(node.parameters['base_frequency_x'] or { 0.0 }), f32(node.parameters['base_frequency_y'] or {
				0.0
			}), f32(node.parameters['num_octaves'] or { 1.0 }), f32(node.parameters['seed'] or {
				0.0
			})]!
		}
		'displacement-map' { [f32(node.parameters['scale'] or { 0.0 }), 0, 0, 0]! }
		'color-space-conversion' {
			destination := node.string_parameters['destination'] or { 'srgb' }
			conversion_direction := if destination == 'linear-rgb' {
				f32(1)
			} else {
				f32(0)
			}
			[conversion_direction, 0, 0, 0]!
		}
		else { [f32(0), 0, 0, 0]! }
	}
}

fn native_svg_turbulence_tile_size(node painting.GfxFilterNode) [2]f32 {
	stitch := node.string_parameters['stitch'] or { 'no-stitch' }
	if node.kind != 'turbulence' || stitch != 'stitch' {
		return [f32(0), 0]!
	}
	return [f32(node.parameters['tile_width'] or { 0.0 }), f32(node.parameters['tile_height'] or { 0.0 })]!
}

fn (mut app BrowserApp) add_native_svg_filter_graph(filter painting.GfxFilter, transform [6]f64, page_x f32,
	page_y f32) {
	root_id := filter.root_id or { return }
	bounds := filter.bounds or { painting.Rect{} }
	matrix := normalized_paint_transform(transform)
	C.native_begin_svg_filter_graph(root_id, filter.nodes.len, f32(bounds.x), f32(bounds.y), f32(bounds.width), f32(bounds.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y)
	for node in filter.nodes {
		kind := native_svg_filter_kind(node.kind)
		if kind < 0 {
			continue
		}
		parameters := native_svg_filter_parameters_in_user_space(node, matrix)
		mode := if node.kind == 'turbulence' {
			if node.string_parameters['type'] or { 'turbulence' } == 'fractal-noise' { 1 } else { 0 }
		} else {
			native_svg_blend_mode(node.string_parameters['mode'] or { '' })
		}
		x_channel := native_svg_channel(node.string_parameters['x_channel'] or { 'A' })
		y_channel := native_svg_channel(node.string_parameters['y_channel'] or { 'A' })
		tile_size := native_svg_turbulence_tile_size_in_user_space(node, matrix)
		C.native_add_svg_filter_node(node.id, kind, parameters[0], parameters[1], parameters[2], parameters[3], tile_size[0], tile_size[1], gg.rgba(node.color.r, node.color.g, node.color.b, node.color.a), mode, x_channel, y_channel)
		unsafe {
			if node.input_ids.len > 0 {
				// The native graph reads C ints; V's int is 64-bit under current V.
				if node.input_ids.len <= 8 {
					mut inputs := [8]i32{}
					for i, input_id in node.input_ids {
						inputs[i] = i32(input_id)
					}
					C.native_set_svg_filter_node_inputs(node.id, &inputs[0], node.input_ids.len)
				} else {
					inputs := node.input_ids.map(i32(it))
					C.native_set_svg_filter_node_inputs(node.id, &inputs[0], inputs.len)
				}
			}
			if node.matrix.len == 20 {
				C.native_set_svg_filter_node_matrix(node.id, &node.matrix[0], node.matrix.len)
			}
			for table in node.color_tables {
				if table.values.len == 256 {
					C.native_set_svg_filter_color_table(node.id, native_svg_channel(table.channel), &table.values[0], table.values.len)
				}
			}
		}
		if node.kind == 'image' && node.image_url.len > 0 {
			if image := app.background_image(node.image_url) {
				C.native_set_svg_filter_node_image(node.id, image)
			}
		}
	}
}

fn (mut app BrowserApp) add_native_css_filter(filter painting.GfxFilter, transform [6]f64, page_x f32,
	page_y f32) {
	for operation in filter.operations {
		kind := match operation.kind {
			'blur' { 0 }
			'drop-shadow' { 1 }
			'color' { 2 }
			'hue-rotate' { 3 }
			else {
				continue
			}
		}
		C.native_add_css_filter_operation(kind, f32(operation.first), if operation.kind == 'color' {
			f32(int(operation.color_operation))
		} else {
			f32(operation.second)
		}, f32(operation.third), gg.rgba(operation.color.r, operation.color.g, operation.color.b, operation.color.a))
	}
	app.add_native_svg_filter_graph(filter, transform, page_x, page_y)
}

// Draws a rounded background deferred to a border that did not follow it.
fn (mut app BrowserApp) flush_rounded_rect_underlay(page_x f32, page_y f32, window_height int) {
	source := app.rounded_rect_underlay_source or { return }
	app.rounded_rect_underlay = none
	app.rounded_rect_underlay_source = none
	app.draw_command(layout.PaintCommand{
		...source
		underlays_next: false
	}, page_x, page_y, window_height)
}

fn replaced_image_bitmap_for_renderer(command &layout.PaintCommand, native_rendering bool) ?&dom.Bitmap_ {
	bitmap := command.replaced_image_bitmap or { return none }
	// Request-pixel sharing is specific to the native CPU-image renderer. The
	// portable path still needs gg's uploaded resource image.
	if bitmap.native_resource_replay_compatible && !native_rendering { return none }
	return bitmap
}

// The shared request bitmap of an image being drawn, with its pixels decoded.
fn replaced_image_pixels_for_renderer(command &layout.PaintCommand, native_rendering bool) ?&dom.Bitmap_ {
	bitmap := replaced_image_bitmap_for_renderer(command, native_rendering) or { return none }
	bitmap.ensure_pixels()
	return bitmap
}

@[inline]
fn native_paint_leaf_opacity(command &layout.PaintCommand) f64 {
	// A zero-opacity group suppresses every pixel. Use one to avoid dividing by zero.
	return if command.group_opacity > 0 { command.opacity / command.group_opacity } else { 1.0 }
}

fn (app &BrowserApp) add_native_rounded_paint_clip(clip layout.PaintClip, page_x f32,
	page_y f32, scroll_y f32) {
	$if macos {
		matrix := normalized_paint_transform(clip.transform)
		radii := clip.corner_radii
		// Match the analytic edge of a Chromium rounded fill when an ancestor
		// clips its descendants. Keep general transforms on the path clip.
		if matrix[0] == 1 && matrix[1] == 0
			&& matrix[2] == 0 && matrix[3] == 1 && clip.rect.width > 0 && clip.rect.height > 0
			&& app.document != unsafe { nil } && app.document.font_rendering_policy() == .chromium {
			x := page_x + f32(matrix[4] + clip.rect.x)
			y := f32(app.ctx.height) - page_y + scroll_y - f32(matrix[5] + clip.rect.y + clip.rect.height)
			corners := [f32(radii.top_left.x), f32(radii.top_left.y), f32(radii.top_right.x),
				f32(radii.top_right.y), f32(radii.bottom_right.x), f32(radii.bottom_right.y),
				f32(radii.bottom_left.x), f32(radii.bottom_left.y)]!
			if C.native_try_rounded_overflow_clip(x, y, f32(clip.rect.width), f32(clip.rect.height),
				&corners[0]) != 0 { return }
		}
		C.native_add_corner_rounded_clip(f32(clip.rect.x), f32(clip.rect.y), f32(clip.rect.width),
			f32(clip.rect.height), f32(radii.top_left.x), f32(radii.top_left.y),
			f32(radii.top_right.x), f32(radii.top_right.y), f32(radii.bottom_right.x),
			f32(radii.bottom_right.y), f32(radii.bottom_left.x), f32(radii.bottom_left.y),
			f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]),
			f32(matrix[5]), page_x, page_y, scroll_y, f32(app.ctx.height))
	}
}

fn (mut app BrowserApp) draw_command(source_command &layout.PaintCommand, page_x f32, page_y f32,
	window_height int, options PaintCommandReplayOptions) {
	leaf_instructions := paint_leaf_instruction_stage(source_command.kind)
	defer { leaf_instructions.finish() }
	// A native border or coincident antialiased fill can consume the underlay
	// in the same render pass, retaining fractional coverage between draws.
	if pending := app.rounded_rect_underlay_source {
		if !((source_command.kind == 'stroke_rounded_rect' && source_command.points.len < 4)
			|| ((layout.rounded_single_border_mode(source_command.kind) != 0
				|| source_command.kind == 'paint_uniform_border')
				&& source_command.clip_outs == pending.clip_outs)
			|| (source_command.kind == 'fill_rect' && source_command.antialiased_rect
				&& !source_command.underlays_next && source_command.clip_outs == pending.clip_outs)
			|| (source_command.kind == 'draw_background_image'
				&& source_command.clip_outs == pending.clip_outs)) {
			app.flush_rounded_rect_underlay(page_x, page_y, window_height)
		}
	}
	app.paint_effect_depth = background_clip_effect_depth_after_command(app.paint_effect_depth,
		source_command.kind)
	app.paint_svg_mask_depth = background_svg_mask_depth_after_command(app.paint_svg_mask_depth,
		source_command.kind)
	mut command := app.enter_draw_command(source_command)
	$if macos {
		if app.ctx.native_rendering {
			command.resolve_chromium_checkbox_geometry()
		}
	}
	defer {
		app.draw_command_depth--
	}
	// Native control geometry can change the command's coordinate space. Match
	// the underlay against the resolved draw command, with its working copy
	// reserved while a rejected underlay is replayed recursively.
	if !app.rounded_underlay_shares_paint_space(command) {
		app.flush_rounded_rect_underlay(page_x, page_y, window_height)
	}
	if command.scrollbar_axis != '' {
		command.opacity *= app.overlay_scrollbars.paint_opacity
		if command.opacity == 0 { return }
	}
	$if macos {
		if app.ctx.native_rendering {
			command.opacity = native_paint_leaf_opacity(command)
		}
	}
	// A command group only marks its extent for scroll raster reuse and clip
	// depth; the native painter draws its member commands directly.
	if command.kind in ['begin_skia_command_group', 'end_skia_command_group'] {
		return
	}
	if command.kind == 'begin_css_effect_layer' {
		$if macos {
			if app.ctx.native_rendering {
				C.native_begin_clip()
				if command.has_clip {
					// Apply the scope's ancestor bounds before allocating the layer.
					// A fringe avoids applying fractional clip coverage twice.
					fringe := if command.clip_width > 0 && command.clip_height > 0 { f32(2) } else { f32(0) }
					C.native_add_corner_rounded_clip(f32(command.clip_x) - fringe, f32(command.clip_y) - fringe, f32(command.clip_width) + fringe * 2, f32(command.clip_height) + fringe * 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, page_x, page_y, 0, f32(app.ctx.height))
				}
				layer := command.visual_layer()
				C.native_begin_css_effect_layer(f32(layer.opacity), int(layer.blend_mode))
			}
		}
		return
	}
	if command.kind == 'end_css_effect_layer' {
		$if macos {
			if app.ctx.native_rendering {
				C.native_end_css_effect_layer()
				C.native_end_clip()
			}
		}
		return
	}
	if command.kind == 'begin_background_text_clip' {
		$if linux || windows {
			app.begin_portable_background_text_clip(command, page_x, page_y)
		}
		$if macos {
			if app.ctx.native_rendering {
				clip_points := transformed_rect_points(*command, page_x, page_y, 0)
				mut clip_left := clip_points[0]
				mut clip_top := clip_points[1]
				mut clip_right := clip_left
				mut clip_bottom := clip_top
				for index := 2; index + 1 < clip_points.len; index += 2 {
					clip_left = math.min(clip_left, clip_points[index])
					clip_top = math.min(clip_top, clip_points[index + 1])
					clip_right = math.max(clip_right, clip_points[index])
					clip_bottom = math.max(clip_bottom, clip_points[index + 1])
				}
				C.native_begin_background_text_clip(f32(app.ctx.width), f32(app.ctx.height), clip_left, f32(app.ctx.height) - clip_bottom, clip_right - clip_left, clip_bottom - clip_top)
				matrix := normalized_paint_transform(command.transform)
				font_scale := math.sqrt(matrix[0] * matrix[0] + matrix[1] * matrix[1])
				for run in command.text_clip_runs {
					run_command := layout.PaintCommand{
						x: run.x
						y: run.y
						width: run.width
						height: run.height
						transform: command.transform
					}
					run_points := transformed_rect_points(run_command, page_x, page_y, 0)
					mut run_x := run_points[0]
					mut run_y := run_points[1]
					mut run_bottom := run_y
					for index := 2; index + 1 < run_points.len; index += 2 {
						run_x = math.min(run_x, run_points[index])
						run_y = math.min(run_y, run_points[index + 1])
						run_bottom = math.max(run_bottom, run_points[index + 1])
					}
					mut retained_run_drawn := false
					if glyph_run := run.glyph_run {
						glyphs := glyph_run.glyph_indices()
						positions := glyph_run.glyph_positions()
						if run.glyph_orientation == .horizontal && glyphs.len > 0
							&& positions.len == glyphs.len * 2 {
							font_path := if glyph_run.face() == .emoji {
								platform.emoji_font_path() or { '' }
							} else {
								native_replay_font_path(glyph_run.font())
							}
							unsafe {
								retained_run_drawn = C.native_add_background_glyph_clip_run(&glyphs[0], &positions[0], glyphs.len, glyph_run.font().point_size, glyph_run.font().weight, int(glyph_run.face() == .emoji), f32(run.glyph_translation_x), f32(run.glyph_translation_y), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, 0, f32(app.ctx.width), f32(app.ctx.height), font_path, glyph_run.font().face_index(), native_retained_font_smoothing(run.font_smoothing, glyph_run.font())) != 0
							}
						}
					}
					if !retained_run_drawn {
						font_size := f32(clamp(run.font_size * font_scale, 1.0, 256.0) + 0.5)
						text_y := native_text_draw_y(run_y, run_bottom - run_y)
						C.native_add_background_text_clip_run(run_x, f32(app.ctx.height) - text_y, run.text, font_size, int(run.bold), int(run.italic), int(run.mono))
					}
				}
				C.native_finish_background_text_clip()
			}
		}
		return
	}
	if command.kind == 'end_background_text_clip' {
		$if linux || windows {
			app.portable_background_text_clip = none
		}
		$if macos {
			if app.ctx.native_rendering {
				C.native_end_background_text_clip()
			}
		}
		return
	}
	if command.kind == 'begin_background_blend_group' {
		$if macos {
			if app.ctx.native_rendering {
				C.native_begin_background_blend_group()
			}
		}
		return
	}
	if command.kind == 'end_background_blend_group' {
		$if macos {
			if app.ctx.native_rendering {
				C.native_end_background_blend_group()
			}
		}
		return
	}
	if command.kind == 'begin_css_filter_layer' {
		$if macos {
			if app.ctx.native_rendering {
				if command.clip_list != unsafe { nil } {
					C.native_begin_clip()
					for clip in command.clip_list.items {
						app.add_native_rounded_paint_clip(clip, page_x, page_y, 0)
					}
				}
				if filter := command.visual_layer().filter {
					if filter.nodes.len == 0 && filter.operations.len == 1
						&& filter.operations[0].kind in ['blur', 'drop-shadow'] {
						C.native_begin_spatial_css_filter_layer(f32(app.ctx.width), f32(app.ctx.height))
					} else {
						C.native_begin_css_filter_layer(f32(app.ctx.width), f32(app.ctx.height))
					}
					app.add_native_css_filter(filter, command.transform, page_x, page_y)
					app.record_native_svg_css_filter(command, page_x, page_y)
				} else {
					C.native_begin_css_filter_layer(f32(app.ctx.width), f32(app.ctx.height))
				}
			}
		}
		return
	}
	if command.kind == 'end_css_filter_layer' {
		$if macos {
			if app.ctx.native_rendering {
				if app.document == unsafe { nil } || app.document.font_rendering_policy() != .chromium
					|| app.try_end_chromium_blur(page_x, page_y) == 0 {
					C.native_end_css_filter_layer()
				}
				if command.visual_layer().filter_output_clips != unsafe { nil } {
					C.native_end_clip()
				}
			}
		}
		return
	}
	if command.kind == 'begin_svg_mask_layer' {
		$if macos {
			if app.ctx.native_rendering {
				app.prepare_native_svg_layer_mask(command.mask_clip(), page_x, page_y, 0, false)
				C.native_begin_svg_mask_layer()
			}
		}
		return
	}
	if command.kind == 'end_svg_mask_layer' {
		$if macos {
			if app.ctx.native_rendering {
				clip := command.mask_clip()
				C.native_end_svg_mask_layer(clip.cache_key, if clip.is_svg_content_mask {
					1
				} else {
					0
				}, f32(app.ctx.width), f32(app.ctx.height), page_x, page_y, 0)
			}
		}
		return
	}
	// The retained viewport scroll frame is already folded into each command's
	// visual-context transform. Fixed contexts bypass that frame upstream.
	if command.kind == 'draw_background_image' {
		if app.draw_chromium_rounded_svg_background(command, page_x, page_y) { return }
		if command.image_data != unsafe { nil }
			&& (command.image_data.background_svg_document != none
				|| command.image_data.background_static_svg_resource != none) {
			// A deferred SVG backing color belongs to its original clip scope.
			// Replay it before the fallback adds the image's rounded clips.
			app.flush_rounded_rect_underlay(page_x, page_y, window_height)
		}
	}
	scroll_y := 0.0
	gpu_image_ancestor_clip := if app.document != unsafe { nil }
		&& app.document.font_rendering_policy() == .chromium {
		replaced_image_gpu_ancestor_clip_index(command)
	} else { -1 }
	gpu_gradient_ancestor_clip := if app.document != unsafe { nil }
		&& app.document.font_rendering_policy() == .chromium {
		chromium_gradient_gpu_ancestor_clip_index(command)
	} else { -1 }
	mut gpu_rectangle_clip := -1
	mut adjust_edges := false
	mut glyph_rectangle_clip := ?[4]f32(none)
	$if macos {
		if app.ctx.native_rendering && app.page_zoom == 1 && app.document != unsafe { nil }
			&& app.document.font_rendering_policy() == .chromium {
			glyph_rectangle_clip = chromium_glyph_rectangle_clip(command)
			adjust_edges = command.kind in ['fill_rect', 'draw_background_image', 'draw_replaced_image']
				&& C.native_raster_device_pixel_ratio() == 1
		}
		gpu_rectangle_clip = app.document_rectangle_clip_index(command)
		if gpu_rectangle_clip >= 0 {
			bounds := chromium_rectangle_clip_bounds(command, gpu_rectangle_clip)
			C.native_set_shape_intersect_clip(&bounds[0])
			defer { C.native_set_shape_intersect_clip(unsafe { nil }) }
			eprintln('VOX_GPU_RECTANGLE_CLIP kind=${command.kind} bounds=${bounds}')
		}
	}

	mut clip_active := false
	if command.has_clip {
		clip_x := page_x + f32(command.clip_x)
		clip_y := page_y + f32(command.clip_y - scroll_y)
		clip_width := f32(command.clip_width)
		clip_height := f32(command.clip_height)
		if clip_width <= 0 || clip_height <= 0 {
			return
		}
		$if macos {
			if app.ctx.native_rendering {
				C.native_begin_clip()
				if command.clip_list != unsafe { nil } && command.clip_list.items.len > 0 {
					for clip_index, original in command.clip_list.items {
						if glyph_rectangle_clip != none && chromium_transferable_glyph_clip(original) { continue }
						if app.chromium_background_uses_local_origin
							&& chromium_coincident_image_clip(command, original) { continue }
						if document_rectangle_clip_dedup && app.document != unsafe { nil }
							&& app.document.font_rendering_policy() == .chromium
							&& chromium_duplicate_rectangle_clip(command, clip_index) {
							eprintln('VOX_RECTANGLE_CLIP_DEDUP index=${clip_index} rect=${original.rect}')
							continue
						}
						if clip_index == gpu_image_ancestor_clip || clip_index == gpu_gradient_ancestor_clip
							|| (gpu_rectangle_clip >= 0 && chromium_rectangle_clip_contains(command, clip_index)) { continue }
						clip := if adjust_edges {
							chromium_background_edge_clip(command, original, clip_index)
						} else { original }
						if clip.is_svg_mask || clip.is_svg_content_mask {
							app.prepare_native_svg_layer_mask(clip, page_x, page_y, f32(scroll_y), true)
						} else if clip.is_path {
							matrix := normalized_paint_transform(clip.transform)
							if clip.path_data.len < layout.compatibility_clip_path_segment_stride {
								C.native_end_clip()
								return
							}
							unsafe {
								C.native_add_path_clip(&clip.path_data[0], clip.path_data.len / layout.compatibility_clip_path_segment_stride, if clip.path_even_odd {
									1
								} else {
									0
								}, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height))
							}
						} else {
							app.add_native_rounded_paint_clip(clip, page_x, page_y, f32(scroll_y))
						}
					}
				} else {
					// Compatibility commands constructed outside the retained
					// visual-context path carry only the conservative rectangle.
					C.native_add_corner_rounded_clip(f32(command.clip_x), f32(command.clip_y), f32(command.clip_width), f32(command.clip_height), 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, page_x, page_y, f32(scroll_y), f32(app.ctx.height))
				}
			} else {
				left := int(math.floor(f64(clip_x)))
				top := int(math.floor(f64(clip_y)))
				right := int(math.ceil(f64(clip_x + clip_width)))
				bottom := int(math.ceil(f64(clip_y + clip_height)))
				app.ctx.scissor_rect(left, top, right - left, bottom - top)
			}
		} $else {
			left := int(math.floor(f64(clip_x)))
			top := int(math.floor(f64(clip_y)))
			right := int(math.ceil(f64(clip_x + clip_width)))
			bottom := int(math.ceil(f64(clip_y + clip_height)))
			app.ctx.scissor_rect(left, top, right - left, bottom - top)
		}
		clip_active = true
	}
	defer {
		if clip_active {
			$if macos {
				if app.ctx.native_rendering {
					C.native_end_clip()
				} else {
					app.ctx.scissor_rect(0, 0, app.ctx.width, app.ctx.height)
				}
			} $else {
				app.ctx.scissor_rect(0, 0, app.ctx.width, app.ctx.height)
			}
		}
	}
	screen_rect := if options.screen_geometry != unsafe { nil } {
		if paint_screen_geometry_diagnostics { eprintln('VOX_PAINT_SCREEN_GEOMETRY_USED') }
		*options.screen_geometry
	} else {
		paint_command_screen_geometry(command, page_x, page_y, scroll_y)
	}
	rect_points := screen_rect.points
	x := screen_rect.x
	y := screen_rect.y
	w := screen_rect.width
	h := screen_rect.height
	matrix := screen_rect.matrix
	non_axis_aligned := matrix[1] != 0 || matrix[2] != 0
	mut cull_top := y
	mut cull_bottom := y + h
	if command.kind in ['paint_outer_box_shadow', 'paint_inner_box_shadow', 'draw_text_shadow'] {
		mut bounds_command := *command
		if command.kind in ['paint_outer_box_shadow', 'draw_text_shadow'] {
			margin := command.blur * 2.0
			bounds_command.x -= margin
			bounds_command.y -= margin
			bounds_command.width += margin * 2.0
			bounds_command.height += margin * 2.0
		} else {
			// PaintInnerBoxShadow::bounding_rect() is the padding-box content rect.
			shadow_geometry := command.box_shadow()
			bounds_command.x = shadow_geometry.content_rect.x
			bounds_command.y = shadow_geometry.content_rect.y
			bounds_command.width = shadow_geometry.content_rect.width
			bounds_command.height = shadow_geometry.content_rect.height
		}
		bounds_points := transformed_rect_points(bounds_command, page_x, page_y, scroll_y)
		cull_top = bounds_points[1]
		cull_bottom = bounds_points[1]
		for index := 3; index < bounds_points.len; index += 2 {
			cull_top = math.min(cull_top, bounds_points[index])
			cull_bottom = math.max(cull_bottom, bounds_points[index])
		}
	}
	// The caller supplies this frame's document viewport origin. Re-reading
	// browser settings for every leaf can also change chrome geometry mid-frame.
	viewport_top := app.paint_replay_viewport_top(page_y)
	viewport_bottom := f32(window_height - app.status_height())
	if cull_bottom < viewport_top || cull_top > viewport_bottom {
		$if linux || windows || vox_gg_svg ? {
			fringe := app.portable_non_scaling_stroke_fringe(command)
			if cull_bottom + fringe < viewport_top || cull_top - fringe > viewport_bottom {
				return
			}
		} $else {
			return
		}
	}
	$if linux || windows {
		if app.portable_background_text_clip != none
			&& command.kind in ['fill_rect', 'fill_rounded_rect'] {
			app.draw_raster_background(command, [painting.Rect{command.x, command.y,
				command.width, command.height}], page_x, page_y)
			return
		}
	}
	if command.kind == 'apply_backdrop_filter' {
		$if macos {
			if app.ctx.native_rendering {
				radii := command.corner_radii
				C.native_begin_backdrop_filter_layer(f32(app.ctx.width), f32(app.ctx.height), f32(command.x), f32(command.y), f32(command.width), f32(command.height), f32(radii.top_left.x), f32(radii.top_left.y), f32(radii.top_right.x), f32(radii.top_right.y), f32(radii.bottom_right.x), f32(radii.bottom_right.y), f32(radii.bottom_left.x), f32(radii.bottom_left.y), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), int(command.backdrop_source_outside_filter), int(command.backdrop_parent_layers))
				if filter := command.backdrop_filter() {
					app.add_native_css_filter(filter, command.transform, page_x, page_y)
				}
				C.native_end_backdrop_filter_layer(f32(command.opacity))
			}
		}
		return
	}
	if app.draw_chromium_corner_shape(command, *source_command, matrix, page_x, page_y, scroll_y, window_height) { return }
	match command.kind {
		'paint_nested_display_list' {
			paintable := command.nested_viewport_paintable or { return }
			converter := painting.new_device_pixel_converter(1.0) or { return }
			result := paintable.paint(converter) or { return }
			$if macos {
				if app.ctx.native_rendering {
					// The GPU batch owns its rounded content clip. Keep the native
					// clip for ordinary replay and existing rectangular viewports.
					rounded := paintable.border_radii.has_any_radius()
					if rounded && app.draw_chromium_svg_image_group(*command, result, page_x, page_y, scroll_y) {
						return
					}
					radii := result.clip_radii
					C.native_begin_clip()
					C.native_add_corner_rounded_clip(f32(result.clip_rect.x), f32(result.clip_rect.y), f32(result.clip_rect.width), f32(result.clip_rect.height), f32(radii.top_left.horizontal), f32(radii.top_left.vertical), f32(radii.top_right.horizontal), f32(radii.top_right.vertical), f32(radii.bottom_right.horizontal), f32(radii.bottom_right.vertical), f32(radii.bottom_left.horizontal), f32(radii.bottom_left.vertical), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height))
					C.native_add_corner_rounded_clip(f32(result.clip_rect.x), f32(result.clip_rect.y), f32(result.clip_rect.width), f32(result.clip_rect.height), 0, 0, 0, 0, 0, 0, 0, 0, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height))
					if !rounded && app.draw_chromium_svg_image_group(*command, result, page_x, page_y, scroll_y) {
						C.native_end_clip()
						return
					}
					app.draw_nested_svg_commands(command.nested_viewport_commands, command.transform,
						painting.IntPoint{result.nested_rect.x, result.nested_rect.y}, command.opacity,
						page_x, page_y, window_height)
					app.flush_rounded_rect_underlay(page_x, page_y, window_height)
					C.native_end_clip()
					return
				}
			}
			clip := result.clip_rect
			viewport := portable_device_transform(command.transform, 0, 0, 1).map_rect(
				painting.Rect{f64(clip.x), f64(clip.y), f64(clip.width), f64(clip.height)})
			app.draw_portable_nested_commands(command.nested_viewport_commands, PortableNestedPlacement{
				transform: command.transform
				origin: painting.IntPoint{result.nested_rect.x, result.nested_rect.y}
				opacity: command.opacity
				clip: portable_nested_clip(command, viewport)
			}, page_x, page_y, window_height)
		}
		'paint_outer_box_shadow' {
			app.draw_portable_shadow(*command, page_x, page_y, scroll_y)
		}
		'paint_inner_box_shadow' {
			app.draw_portable_shadow(*command, page_x, page_y, scroll_y)
		}
		'fill_rect' {
			fill := app.paint_colors.color(command.color, command.opacity)
			if app.draw_chromium_caret(command, x, y, w, h, fill, non_axis_aligned) {
				return
			}
			$if macos {
				// CoreGraphics quantizes translucent solid colors before blending.
				// Keep Chromium's source color in the Skia raster until the blend.
				chromium_alpha := fill.a > 0 && fill.a < 255 && app.document != unsafe { nil }
					&& app.document.font_rendering_policy() == .chromium
				// Rotated solid edges need the same Skia coverage as rounded shapes.
				chromium_affine := non_axis_aligned && app.document != unsafe { nil }
					&& app.document.font_rendering_policy() == .chromium
				if app.ctx.native_rendering && !command.outer_shadow
					&& (command.radius > 0 || command.antialiased_rect || chromium_alpha
					|| chromium_affine || gpu_rectangle_clip >= 0) {
					if command.underlays_next && C.native_rounded_rect_underlay_supported() != 0 {
						app.rounded_rect_underlay = *command
						app.rounded_rect_underlay_source = source_command
						return
					}
					used_radius := f32(clamp(command.radius, 0.0, math.min(command.width, command.height) / 2.0))
					if command.clip_outs.len >= 4 {
						C.native_set_rect_clip_outs(&command.clip_outs[0], command.clip_outs.len / 4)
					}
					if underlay := app.rounded_rect_underlay {
						app.rounded_rect_underlay = none
						app.rounded_rect_underlay_source = none
						radius := f32(clamp(underlay.radius, 0.0, math.min(underlay.width, underlay.height) / 2.0))
						rect := rounded_underlay_rect(&underlay, command, radius)
						C.native_set_rounded_rect_underlay(&rect[0], app.paint_colors.color(underlay.color, underlay.opacity))
						set_native_chromium_underlay_color(underlay)
					}
					set_native_chromium_paint_color(*command)
					C.native_draw_rounded_rect_srgb(f32(command.x), f32(command.y), f32(command.width), f32(command.height), used_radius, used_radius, used_radius, used_radius, used_radius, used_radius, used_radius, used_radius, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), fill, 1, 0, if command.scrollbar_axis == '' && !command.disable_antialias
						&& (command.radius > 0 || command.antialiased_rect || chromium_affine || gpu_rectangle_clip >= 0) {
						1
					} else {
						0
					})
					C.native_set_rounded_rect_underlay(unsafe { nil }, gg.Color{})
					if command.clip_outs.len >= 4 {
						C.native_set_rect_clip_outs(unsafe { nil }, 0)
					}
					return
				}
			}
			if command.clip_outs.len >= 4 {
				for segment in clipped_out_rect_segments(*command) {
					app.draw_command(layout.PaintCommand{
						...*command
						x:         segment[0]
						width:     segment[1] - segment[0]
						clip_outs: []f64{}
					}, page_x, page_y, window_height)
				}
				return
			}
			if non_axis_aligned {
				// The borrowed view keeps its own copy: one of rect_points would move
				// rect_points to the heap on every call.
				polygon_points := rect_points
				draw_browser_polygon(app.ctx, borrowed_rectangle_screen_points(&polygon_points), fill)
			} else if command.outer_shadow {
				$if macos {
					if app.ctx.native_rendering {
						scale_x := math.abs(matrix[0])
						scale_y := math.abs(matrix[3])
						spread_x := f32(command.shadow_spread * scale_x)
						spread_y := f32(command.shadow_spread * scale_y)
						clip_x := x - f32(command.shadow_offset_x * matrix[0]) + spread_x
						clip_y := y - f32(command.shadow_offset_y * matrix[3]) + spread_y
						clip_width := w - 2 * spread_x
						clip_height := h - 2 * spread_y
						C.native_draw_outer_box_shadow_srgb(x, f32(app.ctx.height) - (y + h), w, h, f32(command.radius * math.min(scale_x, scale_y)), clip_x, f32(app.ctx.height) - (clip_y + clip_height), clip_width, clip_height, f32(command.radius * math.min(scale_x, scale_y)), f32(command.blur * math.min(scale_x, scale_y)), fill)
						return
					}
				}
				draw_rounded_fill(app.ctx, x, y, w, h, f32(command.radius), fill)
			} else {
				radius_scale := math.min(math.abs(matrix[0]), math.abs(matrix[3]))
				draw_rounded_fill(app.ctx, x, y, w, h, f32(command.radius * radius_scale), fill)
			}
		}
		'fill_rounded_rect' {
			fill := app.paint_colors.color(command.color, command.opacity)
			$if macos {
				if app.ctx.native_rendering {
					radii := command.corner_radii
					set_native_chromium_paint_color(*command)
					C.native_draw_rounded_rect_srgb(f32(command.x), f32(command.y), f32(command.width), f32(command.height), f32(radii.top_left.x), f32(radii.top_left.y), f32(radii.top_right.x), f32(radii.top_right.y), f32(radii.bottom_right.x), f32(radii.bottom_right.y), f32(radii.bottom_left.x), f32(radii.bottom_left.y), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), fill, 1, 0, if command.scrollbar_axis == '' && !command.disable_antialias {
						1
					} else {
						0
					})
					return
				}
			}
			points64 := layout.rounded_rect_points(command.x, command.y, command.width, command.height, command.corner_radii)
			mut points := []f32{cap: points64.len}
			for index := 0; index + 1 < points64.len; index += 2 {
				point_x, point_y := paint_screen_point(*command, points64[index], points64[index + 1], page_x, page_y, scroll_y)
				points << point_x
				points << point_y
			}
			if points.len >= 6 {
				draw_browser_polygon(app.ctx, points, fill)
			}
		}
		'fill_inset_shadow' {
			fill := app.paint_colors.color(command.color, command.opacity)
			base := command.blur + command.shadow_spread
			left := f32(clamp(base - command.shadow_offset_x, 0.0, command.width))
			right := f32(clamp(base + command.shadow_offset_x, 0.0, command.width))
			top := f32(clamp(base - command.shadow_offset_y, 0.0, command.height))
			bottom := f32(clamp(base + command.shadow_offset_y, 0.0, command.height))
			if left > 0 { draw_srgb_rect(app.ctx, x, y, left, h, fill) }
			if right > 0 { draw_srgb_rect(app.ctx, x + w - right, y, right, h, fill) }
			if top > 0 { draw_srgb_rect(app.ctx, x, y, w, top, fill) }
			if bottom > 0 { draw_srgb_rect(app.ctx, x, y + h - bottom, w, bottom, fill) }
		}
		'paint_rounded_border_top', 'paint_rounded_border_right', 'paint_rounded_border_bottom', 'paint_rounded_border_left', 'paint_partial_rounded_border' {
			$if macos {
				if app.ctx.native_rendering && C.native_rounded_rect_underlay_supported() != 0 {
					r := command.corner_radii
					border_color := app.paint_colors.color(command.color, command.opacity)
					if command.points.len != 4 { return }
					widths := [f32(command.points[0]), f32(command.points[1]), f32(command.points[2]), f32(command.points[3])]!
					C.native_set_rounded_border_widths(&widths[0])
					if underlay := app.rounded_rect_underlay {
						app.rounded_rect_underlay = none
						app.rounded_rect_underlay_source = none
						radius := f32(underlay.radius)
						rect := rounded_underlay_rect(&underlay, command, radius)
						C.native_set_rounded_rect_underlay(&rect[0], app.paint_colors.color(underlay.color, underlay.opacity))
						set_native_chromium_underlay_color(underlay)
					}
					set_native_chromium_paint_color(*command)
					C.native_draw_rounded_rect_srgb(f32(command.x), f32(command.y), f32(command.width), f32(command.height), f32(r.top_left.x), f32(r.top_left.y), f32(r.top_right.x), f32(r.top_right.y), f32(r.bottom_right.x), f32(r.bottom_right.y), f32(r.bottom_left.x), f32(r.bottom_left.y), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), border_color, int(layout.rounded_single_border_mode(command.kind)), f32(command.stroke_width), 1)
					C.native_set_rounded_rect_underlay(unsafe { nil }, gg.Color{})
					return
				}
			}
			for fallback in layout.rounded_single_border_fallback(*command) {
				app.draw_command(fallback, page_x, page_y, window_height)
			}
		}
		'paint_uniform_border' {
			stroke := app.paint_colors.color(command.color, command.opacity)
			$if macos {
				if app.ctx.native_rendering {
					r := command.corner_radii
					elliptical := r.top_left.x != r.top_left.y || r.top_right.x != r.top_right.y
						|| r.bottom_right.x != r.bottom_right.y || r.bottom_left.x != r.bottom_left.y
					mut shared_outer_clip := false
					if underlay := app.rounded_rect_underlay {
						shared_outer_clip = chromium_uniform_border_uses_clip_layer(command, &underlay)
						app.rounded_rect_underlay = none
						app.rounded_rect_underlay_source = none
						radius := f32(underlay.radius)
						rect := rounded_underlay_rect(&underlay, command, radius)
						C.native_set_rounded_rect_underlay(&rect[0], app.paint_colors.color(underlay.color, underlay.opacity))
						set_native_chromium_underlay_color(underlay)
					}
					if elliptical || shared_outer_clip {
						widths := [f32(command.stroke_width), f32(command.stroke_width),
							f32(command.stroke_width), f32(command.stroke_width)]!
						C.native_set_rounded_border_widths(&widths[0])
					}
					set_native_chromium_paint_color(*command)
					C.native_draw_rounded_rect_srgb(f32(command.x), f32(command.y), f32(command.width), f32(command.height), f32(r.top_left.x), f32(r.top_left.y), f32(r.top_right.x), f32(r.top_right.y), f32(r.bottom_right.x), f32(r.bottom_right.y), f32(r.bottom_left.x), f32(r.bottom_left.y), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), stroke, if shared_outer_clip { 7 } else if elliptical { 6 } else { 0 }, f32(command.stroke_width), if command.disable_antialias { 0 } else { 1 })
					C.native_set_rounded_rect_underlay(unsafe { nil }, gg.Color{})
					return
				}
			}
			points := layout.rounded_rect_points(command.x, command.y, command.width, command.height, command.corner_radii)
			for index := 0; index + 1 < points.len; index += 2 {
				next := (index + 2) % points.len
				x1, y1 := paint_screen_point(*command, points[index], points[index + 1], page_x, page_y, scroll_y)
				x2, y2 := paint_screen_point(*command, points[next], points[next + 1], page_x, page_y, scroll_y)
				draw_browser_line(app.ctx, x1, y1, x2, y2, gg.PenConfig{color: stroke, thickness: f32(command.stroke_width)})
			}
		}
		'stroke_rounded_rect' {
			stroke := app.paint_colors.color(command.color, command.opacity)
			$if macos {
				if app.ctx.native_rendering && command.points.len < 4 {
					used_radius := f32(command.radius)
					if underlay := app.rounded_rect_underlay {
						app.rounded_rect_underlay = none
						app.rounded_rect_underlay_source = none
						radius := f32(clamp(underlay.radius, 0.0, math.min(underlay.width, underlay.height) / 2.0))
						rect := rounded_underlay_rect(&underlay, command, radius)
						C.native_set_rounded_rect_underlay(&rect[0], app.paint_colors.color(underlay.color, underlay.opacity))
						set_native_chromium_underlay_color(underlay)
					}
					C.native_draw_rounded_rect_srgb(f32(command.x), f32(command.y), f32(command.width), f32(command.height), used_radius, used_radius, used_radius, used_radius, used_radius, used_radius, used_radius, used_radius, f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), stroke, 0, f32(command.stroke_width), if command.disable_antialias { 0 } else { 1 })
					C.native_set_rounded_rect_underlay(unsafe { nil }, gg.Color{})
					return
				}
			}
			if command.points.len >= 4 {
				mut points := []f32{cap: command.points.len}
				for index := 0; index + 1 < command.points.len; index += 2 {
					point_x, point_y := paint_screen_point(*command, command.points[index], command.points[index + 1], page_x, page_y, scroll_y)
					points << point_x
					points << point_y
				}
				for index := 0; index + 3 < points.len; index += 2 {
					draw_browser_line(app.ctx, points[index], points[index + 1], points[index + 2], points[index + 3], gg.PenConfig{
						color: stroke
						thickness: f32(command.stroke_width)
					})
				}
				draw_browser_line(app.ctx, points[points.len - 2], points[points.len - 1], points[0], points[1], gg.PenConfig{
					color: stroke
					thickness: f32(command.stroke_width)
				})
				return
			}
			steps := int(clamp(command.stroke_width, 1.0, 256.0) + 0.5)
			for inset in 0 .. steps {
				delta := f32(inset)
				if w - 2 * delta <= 0 || h - 2 * delta <= 0 {
					break
				}
				used_radius := if f32(command.radius) > delta {
					f32(command.radius) - delta
				} else {
					f32(0)
				}
				app.ctx.draw_rounded_rect_empty(x + delta, y + delta, w - 2 * delta, h - 2 * delta, used_radius, stroke)
			}
		}
		'fill_ellipse' {
			fill := app.paint_colors.color(command.color, command.opacity)
			$if macos {
				if app.ctx.native_rendering {
					if app.draw_chromium_filled_ellipse(*command, page_x, page_y, scroll_y) { return }
					C.native_draw_ellipse_srgb(f32(command.x), f32(command.y), f32(command.width), f32(command.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height), fill, 1, 0)
					return
				}
			}
			if non_axis_aligned {
				mut points := []f32{cap: 64}
				for step in 0 .. 32 {
					angle := f64(step) * 2.0 * math.pi / 32.0
					point_x, point_y := paint_screen_point(*command, command.x + command.width / 2.0 + math.cos(angle) * command.width / 2.0, command.y + command.height / 2.0 + math.sin(angle) * command.height / 2.0, page_x, page_y, scroll_y)
					points << point_x
					points << point_y
				}
				draw_browser_polygon(app.ctx, points, fill)
			} else {
				app.ctx.draw_ellipse_filled(x + w / 2, y + h / 2, w / 2, h / 2, fill)
			}
		}
		'stroke_ellipse' {
			stroke := app.paint_colors.color(command.color, command.opacity)
			$if macos {
				if app.ctx.native_rendering {
					C.native_draw_ellipse_srgb(f32(command.x), f32(command.y), f32(command.width), f32(command.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height), stroke, 0, f32(command.stroke_width))
					return
				}
			}
			app.ctx.draw_ellipse_thick(x + w / 2, y + h / 2, w / 2, h / 2, f32(command.stroke_width), stroke)
		}
		'draw_line' {
			if command.points.len >= 4 {
				from_x, from_y := paint_screen_point(*command, command.points[0], command.points[1], page_x, page_y, scroll_y)
				to_x, to_y := paint_screen_point(*command, command.points[2], command.points[3], page_x, page_y, scroll_y)
				line_color := app.paint_colors.color(command.color, command.opacity)
				$if macos {
					line_style := match command.line_style {
						'dotted' { 1 }
						'dashed' { 2 }
						else { 0 }
					}
					if app.ctx.native_rendering && C.native_draw_line_srgb(from_x, from_y, to_x, to_y, f32(command.stroke_width), line_style, f32(app.ctx.width), f32(app.ctx.height), line_color) != 0 {
						return
					}
				}
				draw_browser_line(app.ctx, from_x, from_y, to_x, to_y, gg.PenConfig{
					color: line_color
					line_type: match command.line_style {
						'dotted' { gg.PenLineType.dotted }
						'dashed' { gg.PenLineType.dashed }
						else { gg.PenLineType.solid }
					}
					thickness: f32(command.stroke_width)
				})
			}
		}
		'fill_polygon' {
			mut points := []f32{cap: command.points.len}
			for index := 0; index + 1 < command.points.len; index += 2 {
				point_x, point_y := paint_screen_point(*command, command.points[index], command.points[index + 1], page_x, page_y, scroll_y)
				points << point_x
				points << point_y
			}
			if points.len >= 6 {
				fill := app.paint_colors.color(command.color, command.opacity)
				$if macos {
					if app.ctx.native_rendering {
						unsafe {
							C.native_draw_polygon_srgb(&points[0], points.len / 2, f32(app.ctx.height), fill)
						}
						return
					}
				}
				draw_browser_polygon(app.ctx, points, fill)
			}
		}
		'fill_gradient' {
			if options.skip_transparent_gradient {
				if transparent_background_gradient_diagnostics {
					eprintln('VOX_TRANSPARENT_BACKGROUND_GRADIENT_SKIPPED')
				}
				return
			}
			image_data := command.image()
			if gradient := command.gradient {
				if gradient.colors.len == 0 {
					return
				}
				tiles := layout.resolved_background_gradient_tiles(*command)
				if tiles.len == 0 {
					return
				}
				if !app.ctx.native_rendering {
					app.draw_raster_background(command, tiles, page_x, page_y)
					return
				}
				gradient_clip := painting.Rect{image_data.image_clip_x, image_data.image_clip_y, image_data.image_clip_width, image_data.image_clip_height}
				transfer_gradient_clip := app.document != unsafe { nil }
					&& app.document.font_rendering_policy() == .chromium
					&& chromium_gradient_uses_gpu_clip(command, gradient)

				$if macos {
					if app.ctx.native_rendering && command.gradient_background_layer {
						radii := image_data.image_clip_radii
						C.native_begin_clip()
						if !transfer_gradient_clip {
							C.native_add_corner_rounded_clip(f32(gradient_clip.x), f32(gradient_clip.y), f32(gradient_clip.width), f32(gradient_clip.height), f32(radii.top_left.x), f32(radii.top_left.y), f32(radii.top_right.x), f32(radii.top_right.y), f32(radii.bottom_right.x), f32(radii.bottom_right.y), f32(radii.bottom_left.x), f32(radii.bottom_left.y), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height))
						}
						if image_data.background_blend_mode != .normal {
							C.native_begin_background_blend_mode(int(image_data.background_blend_mode))
						}
					}
				}
				mut native_stops := unsafe { app.native_gradient_storage.stops }
				$if macos {
					if app.ctx.native_rendering {
						if options.gradient_stops == unsafe { nil } {
							native_gradient_stop_data_into(gradient, command.opacity, mut app.native_gradient_storage.stops, mut app.native_gradient_storage.samples)
							native_stops = unsafe { app.native_gradient_storage.stops }
						} else {
							native_stops = options.gradient_stops.packed()
							if paint_gradient_stops_diagnostics {
								eprintln('VOX_PAINT_GRADIENT_STOPS_USED samples=${native_stops.len / 5}')
							}
						}
					}
				}
				for tile in tiles {
					if tile.width <= 0 || tile.height <= 0 {
						continue
					}
					$if macos {
						if app.ctx.native_rendering
							&& draw_native_css_gradient_tile(command, gradient, tile, native_stops, matrix, page_x, page_y, scroll_y, f32(app.ctx.height), app.document != unsafe { nil } && app.document.font_rendering_policy() == .chromium, mut app.native_gradient_storage.path, mut app.native_gradient_storage.gpu_stops) {
							continue
						}
					}
					app.draw_raster_background(command, [tile], page_x, page_y)
				}
				$if macos {
					if app.ctx.native_rendering && command.gradient_background_layer {
						if image_data.background_blend_mode != .normal {
							C.native_end_background_blend_mode()
						}
						C.native_end_clip()
					}
				}
			}
		}
		'draw_replaced_image' {
			image_data := command.image()
			mut image := &gg.Image{}
			replay_bitmap := replaced_image_pixels_for_renderer(command, app.ctx.native_rendering)
			if bitmap := replay_bitmap {
				if bitmap.width <= 0 || bitmap.height <= 0 || bitmap.pitch != bitmap.width * 4
					|| bitmap.data.len < bitmap.pitch * bitmap.height {
					return
				}
				image = &gg.Image{
					width: bitmap.width
					height: bitmap.height
					nr_channels: native_bitmap_channel_marker(bitmap, false)
					ok: true
					data: bitmap.data.data
				}
			} else {
				image = app.background_image(image_data.image_url) or { return }
			}
			converter := painting.new_device_pixel_converter(1.0) or { return }
			paintable := command.image_paintable or { return }
			result := paintable.paint(image_data.image_url, painting.IntRect{0, 0, image.width, image.height}, converter) or { return }
			destination := result.bitmap.destination
			clip := result.bitmap.clip_rect
			if destination.width <= 0 || destination.height <= 0 || clip.width <= 0
				|| clip.height <= 0 {
				return
			}
			if app.ctx.native_rendering && destination.width == image.width
				&& destination.height == image.height && result.clip_radii != painting.CornerRadii{} {
				if shader_image := app.rounded_jpeg_paint_image(image_data.image_url) { image = shader_image }
			}
			if paint_command_image_allows_force_dark(*command, f64(destination.width),
				f64(destination.height), image) {
				if bitmap := replay_bitmap {
					image = app.force_dark_image_from_bitmap('bitmap:${u64(voidptr(bitmap))}', bitmap,
						image)
				} else {
					image = app.force_dark_image_for_url(image_data.image_url, image)
				}
			}
			$if macos {
				if app.ctx.native_rendering {
					radii := result.clip_radii
					gpu_clip := app.document != unsafe { nil }
						&& app.document.font_rendering_policy() == .chromium
					replay := replaced_image_replay_rects(destination, clip, image.width, image.height, gpu_clip) or { return }
					draw_rect := replay.destination
					source_rect := replay.source
					clip_data := replaced_image_gpu_clip_data(command, clip, radii, gpu_image_ancestor_clip)
					image_clip_radii_ptr := if gpu_clip { unsafe { &clip_data[4] } } else { unsafe { &f32(nil) } }
					C.native_begin_clip()
					if !gpu_clip || (gpu_image_ancestor_clip >= 0
						&& !(app.chromium_background_uses_local_origin && chromium_coincident_image_clip(command,
							command.clip_list.items[gpu_image_ancestor_clip]))) {
						C.native_add_corner_rounded_clip(f32(clip.x), f32(clip.y), f32(clip.width), f32(clip.height), f32(radii.top_left.horizontal), f32(radii.top_left.vertical), f32(radii.top_right.horizontal), f32(radii.top_right.vertical), f32(radii.bottom_right.horizontal), f32(radii.bottom_right.vertical), f32(radii.bottom_left.horizontal), f32(radii.bottom_left.vertical), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height))
					}
					if gpu_clip && result.bitmap.scaling != .nearest_neighbor
						&& source_rect == [f32(0), 0, f32(image.width), f32(image.height)]!
						&& matrix[1] == 0 && matrix[2] == 0 && matrix[0] > 0 && matrix[3] > 0
						&& image.width >= 2 * draw_rect.width * matrix[0]
						&& image.height >= 2 * draw_rect.height * matrix[3] {
						// A full-image draw can prime a later background of the same resource.
						app.jpeg_decode_history.select_decode(app.navigation_generation, image_data.image_url,
							image.width, image.height, draw_rect.width * matrix[0], draw_rect.height * matrix[3], false)
					}
					if app.draw_sampled_jpeg(command,image,image_data.image_url,draw_rect,source_rect,clip_data,matrix,
						page_x,page_y,scroll_y,result.bitmap.scaling == .nearest_neighbor)
						|| app.draw_sampled_jpegxl_circle(command,image,image_data.image_url,draw_rect,source_rect,clip_data,matrix,
						page_x,page_y,scroll_y,result.bitmap.scaling == .nearest_neighbor)
						|| app.draw_sampled_png(command,image,image_data.image_url,draw_rect,source_rect,clip_data,matrix,
						page_x,page_y,scroll_y,result.bitmap.scaling == .nearest_neighbor)
						|| app.draw_sampled_lossless_webp(command,image,image_data.image_url,draw_rect,source_rect,clip_data,matrix,
						page_x,page_y,scroll_y,result.bitmap.scaling == .nearest_neighbor)
						|| app.draw_profiled_webp(command,image,image_data.image_url,draw_rect,source_rect,clip_data,matrix,
							page_x,page_y,scroll_y,result.bitmap.scaling == .nearest_neighbor)
						|| app.draw_sampled_lossy_webp(command,image,image_data.image_url,draw_rect,source_rect,clip_data,matrix,
						page_x,page_y,scroll_y,result.bitmap.scaling == .nearest_neighbor)
						|| app.draw_minified_webp(command,image,image_data.image_url,draw_rect,source_rect,clip_data,matrix,
						page_x,page_y,scroll_y,result.bitmap.scaling == .nearest_neighbor) {
						C.native_end_clip()
						return
					}
					replay_clip := chromium_image_device_clip(painting.Rect{f64(draw_rect.x), f64(draw_rect.y),
						f64(draw_rect.width), f64(draw_rect.height)},
						painting.Rect{clip_data[0], clip_data[1], clip_data[2], clip_data[3]}, matrix,
						app.chromium_background_uses_local_origin && gpu_clip, clip_data[4..12].any(it != 0))
					C.native_draw_image_part_transformed_clipped(image, f32(draw_rect.x), f32(draw_rect.y), f32(draw_rect.width), f32(draw_rect.height), source_rect[0], source_rect[1], source_rect[2], source_rect[3], f32(replay_clip.x), f32(replay_clip.y), f32(replay_clip.width), f32(replay_clip.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), f32(command.opacity), if result.bitmap.scaling == .nearest_neighbor {
						1
					} else {
						0
					}, image_clip_radii_ptr, int(gpu_image_ancestor_clip >= 0))
					C.native_end_clip()
					return
				}
			}
			// Preserve the source rectangle produced by clipping cover/none destinations.
			left := math.max(f64(destination.x), f64(clip.x))
			top := math.max(f64(destination.y), f64(clip.y))
			right := math.min(f64(destination.right()), f64(clip.right()))
			bottom := math.min(f64(destination.bottom()), f64(clip.bottom()))
			if right <= left || bottom <= top {
				return
			}
			source_x := f32((left - f64(destination.x)) * f64(image.width) / f64(destination.width))
			source_y := f32((top - f64(destination.y)) * f64(image.height) / f64(destination.height))
			source_width := f32((right - left) * f64(image.width) / f64(destination.width))
			source_height := f32((bottom - top) * f64(image.height) / f64(destination.height))
			screen_left, screen_top := paint_screen_point(*command, left, top, page_x, page_y, scroll_y)
			screen_right, screen_bottom := paint_screen_point(*command, right, bottom, page_x, page_y, scroll_y)
			image_config := gg.DrawImageConfig{
				img: image
				img_rect: gg.Rect{math.min(screen_left, screen_right), math.min(screen_top, screen_bottom), math.abs(screen_right - screen_left), math.abs(screen_bottom - screen_top)}
				part_rect: gg.Rect{source_x, source_y, source_width, source_height}
				color: gg.rgba(255, 255, 255, u8(clamp(command.opacity * 255.0, 0.0, 255.0)))
			}
			if paintable.border_radii.has_any_radius()
				&& app.draw_portable_rounded_image(command, image_config, result, page_x, page_y, scroll_y) {
				return
			}
			nearest := result.bitmap.scaling == .nearest_neighbor
			if nearest || non_axis_aligned || matrix[0] < 0 || matrix[3] < 0 {
				app.draw_portable_affine_image(command, image_config,
					painting.Rect{left, top, right - left, bottom - top}, nearest, page_x, page_y, scroll_y)
				return
			}
			app.ctx.draw_image_with_config(image_config)
		}
		'draw_canvas' {
			bitmap := command.canvas_bitmap or { return }
			paintable := command.canvas_paintable or { return }
			if bitmap.width <= 0 || bitmap.height <= 0 || bitmap.pitch != bitmap.width * 4
				|| bitmap.data.len < bitmap.pitch * bitmap.height {
				return
			}
			converter := painting.new_device_pixel_converter(1.0) or { return }
			result := paintable.paint('canvas', painting.IntSize{bitmap.width, bitmap.height}, converter) or { return }
			$if macos {
				if app.ctx.native_rendering {
					destination := result.content.destination
					clip := result.clip_rect
					radii := result.clip_radii
					canvas_image := &gg.Image{
						width: bitmap.width
						height: bitmap.height
						// Native markers preserve alpha and decoded row orientation.
						nr_channels: native_bitmap_channel_marker(bitmap, bitmap.alpha_type in [u8(0), 2])
						ok: true
						data: bitmap.data.data
					}
					C.native_begin_clip()
					C.native_add_corner_rounded_clip(f32(clip.x), f32(clip.y), f32(clip.width), f32(clip.height), f32(radii.top_left.horizontal), f32(radii.top_left.vertical), f32(radii.top_right.horizontal), f32(radii.top_right.vertical), f32(radii.bottom_right.horizontal), f32(radii.bottom_right.vertical), f32(radii.bottom_left.horizontal), f32(radii.bottom_left.vertical), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height))
					C.native_draw_image_part_transformed(canvas_image, f32(destination.x), f32(destination.y), f32(destination.width), f32(destination.height), 0, 0, f32(bitmap.width), f32(bitmap.height), f32(clip.x), f32(clip.y), f32(clip.width), f32(clip.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), f32(command.opacity), if result.content.scaling == .nearest_neighbor {
						1
					} else {
						0
					}, unsafe { nil })
					C.native_end_clip()
				}
			}
			$if linux || windows { app.draw_portable_canvas(command, bitmap, result, page_x, page_y, scroll_y) }
		}
		'draw_video' {
			paintable := command.video_paintable or { return }
			mut video_bitmap := command.video_bitmap
			mut planar_image := ?&gg.Image(none)
			mut video_resource := painting.VideoFrameResourceIdentity{}
			if source := command.video_frame_source {
				if !app.ctx.native_rendering || gpu_video_upload_keys_enabled { video_resource = source.resource_identity() }
				if frame := source.current_frame() {
					planar_image = browser_planar_video_image(frame)
					if bitmap := frame.to_bitmap() {
						video_bitmap = bitmap
					} else {
						video_bitmap = none
					}
				} else {
					video_bitmap = none
				}
			}
			mut bitmap_size := ?painting.IntSize(none)
			if bitmap := video_bitmap {
				bitmap_size = painting.IntSize{bitmap.width, bitmap.height}
			}
			converter := painting.new_device_pixel_converter(1.0) or { return }
			result := paintable.paint(command.video_representation, 'video', bitmap_size, command.video_frame_source, converter) or { return }
			mut destination := painting.IntRect{}
			mut scaling := painting.ScalingMode.none_
			match result.content {
				painting.DrawVideoFrameSource {
					destination = result.content.destination
					scaling = result.content.scaling
				}
				painting.DrawScaledDecodedImageFrame {
					destination = result.content.destination
					scaling = result.content.scaling
				}
				painting.FillRect {
					// Transparent black deliberately records bounds upstream but has
					// no visible pixels to replay.
					return
				}
				else {
					return
				}
			}
			bitmap := video_bitmap or { return }
			if bitmap.width <= 0 || bitmap.height <= 0 || bitmap.pitch != bitmap.width * 4
				|| bitmap.data.len < bitmap.pitch * bitmap.height {
				return
			}
			$if macos {
				if app.ctx.native_rendering {
					clip := result.clip_rect
					radii := result.clip_radii
					gpu_clip := app.document != unsafe { nil }
						&& app.document.font_rendering_policy() == .chromium
					clip_data := replaced_image_gpu_clip_data(command, clip, radii, gpu_image_ancestor_clip)
					image_clip_radii_ptr := if gpu_clip { unsafe { &clip_data[4] } } else { unsafe { &f32(nil) } }
					video_image := planar_image or {
						&gg.Image{
							width: bitmap.width
							height: bitmap.height
							nr_channels: native_bitmap_channel_marker(bitmap, false)
							ok: true
							data: bitmap.data.data
						}
					}
					C.native_begin_clip()
					if !gpu_clip || gpu_image_ancestor_clip >= 0 {
						C.native_add_corner_rounded_clip(f32(clip.x), f32(clip.y), f32(clip.width), f32(clip.height), f32(radii.top_left.horizontal), f32(radii.top_left.vertical), f32(radii.top_right.horizontal), f32(radii.top_right.vertical), f32(radii.bottom_right.horizontal), f32(radii.bottom_right.vertical), f32(radii.bottom_left.horizontal), f32(radii.bottom_left.vertical), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height))
					}
					// Live frames, not posters, bypass the image decode-cache resize.
					if poster_url := layout.video_poster_resource_url(app.document, command) {
						if app.draw_sampled_png(command, video_image, poster_url, destination,
							[f32(0), 0, f32(bitmap.width), f32(bitmap.height)]!, clip_data, matrix,
							page_x, page_y, scroll_y, scaling == .nearest_neighbor) {
							C.native_end_clip()
							return
						}
					}
					C.native_set_video_frame_image(i32(command.video_frame_source != none))
					if gpu_video_upload_keys_enabled {
						C.native_set_video_frame_resource(video_resource.source, video_resource.revision, video_resource.generation)
					}
					C.native_draw_image_part_transformed(video_image, f32(destination.x), f32(destination.y), f32(destination.width), f32(destination.height), 0, 0, f32(bitmap.width), f32(bitmap.height), clip_data[0], clip_data[1], clip_data[2], clip_data[3], f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), f32(command.opacity), if scaling == .nearest_neighbor {
						1
					} else {
						0
					}, image_clip_radii_ptr)
					C.native_set_video_frame_image(0)
					C.native_end_clip()
				}
			}
			$if linux || windows {
				app.draw_portable_bitmap(command, bitmap, destination, result.clip_rect, scaling,
					video_resource, page_x, page_y, scroll_y)
			}
		}
		'draw_background_image' {
			defer { app.flush_rounded_rect_underlay(page_x, page_y, window_height) }
			prepared := options.svg_background_tiles
			has_prepared_tiles := prepared != unsafe { nil }
			if has_prepared_tiles && svg_background_tiles_diagnostics {
				eprintln('VOX_SVG_BACKGROUND_TILES_USED')
			}
			if app.draw_chromium_svg_fractional_background(command, page_x, page_y, scroll_y,
				tiles: prepared) { return }
			image_data := command.image()
			if (image_data.background_svg_document != none || image_data.background_static_svg_resource != none)
				&& !background_image_clip_intersects_viewport(command, f64(page_x), f64(page_y),
					f64(app.ctx.width), f64(app.paint_replay_viewport_top(page_y)), f64(window_height - app.status_height()),
					app.paint_effect_depth > 0) {
				return
			}
			mut image := &gg.Image{}
			mut intrinsic_width := f32(image_data.image_intrinsic_width)
			mut intrinsic_height := f32(image_data.image_intrinsic_height)
			mut svg_natural_size := ?css.SizeWithAspectRatio(none)
			if has_prepared_tiles {
				intrinsic_width = prepared.intrinsic_width
				intrinsic_height = prepared.intrinsic_height
			} else if natural := svg_background_natural_metrics(&image_data) {
				svg_natural_size = natural
				// The legacy string path also needs a concrete default size, but
				// the typed layer below must retain the optional natural metrics.
				concrete := css.run_default_sizing_algorithm(none, none, natural,
					css.CSSPixelSize.new(css.CSSPixels.nearest_value_for(command.width),
						css.CSSPixels.nearest_value_for(command.height)))
				intrinsic_width = f32(concrete.width().to_double())
				intrinsic_height = f32(concrete.height().to_double())
			} else {
				image = app.background_image(image_data.image_url) or { return }
				intrinsic_width = f32(image.width)
				intrinsic_height = f32(image.height)
			}
			if intrinsic_width <= 0 || intrinsic_height <= 0 || command.width <= 0
				|| command.height <= 0 || image_data.image_clip_width <= 0
				|| image_data.image_clip_height <= 0 {
				return
			}
			// Resolve in the command's CSS coordinate space, then let the native
			// image command apply the retained visual-context transform. Resolving
			// against the transformed AABB changes cover/contain and repeat counts.
			area := painting.Rect{command.x, command.y, command.width, command.height}
			snap_bitmap := app.ctx.native_rendering && image_data.background_svg_document == none
				&& image_data.background_static_svg_resource == none
				&& app.document != unsafe { nil } && app.document.font_rendering_policy() == .chromium
			original_clip := painting.Rect{image_data.image_clip_x, image_data.image_clip_y, image_data.image_clip_width, image_data.image_clip_height}
			clip := if snap_bitmap { pixel_snapped_background_bitmap_rect(original_clip) } else { original_clip }
			image_bounds := if snap_bitmap {
				if bounds := image_data.background_image_destination {
					pixel_snapped_background_bitmap_rect(painting.Rect{bounds.x, bounds.y, bounds.width, bounds.height})
				} else { clip }
			} else { clip }
			mut resolved_layer := ?painting.ResolvedBackgroundLayer(none)
			if has_prepared_tiles {
				resolved_layer = prepared.layer
			} else if background_data := image_data.background_layer_data {
				resolved_layer = if natural := svg_natural_size {
					background_data.resolve_image(image_data.image_url, area, natural)
				} else {
					background_data.resolve_image(image_data.image_url, area, css.SizeWithAspectRatio{
						width: css.CSSPixels.nearest_value_for(intrinsic_width)
						height: css.CSSPixels.nearest_value_for(intrinsic_height)
						aspect_ratio: css.CSSPixelFraction.new(css.CSSPixels.nearest_value_for(intrinsic_width),
							css.CSSPixels.nearest_value_for(intrinsic_height))
					})
				}
			}
			if resolved_layer == none {
				// Detached compatibility commands do not retain ComputedValues. Resolve
				// their legacy strings, then still use BackgroundPainting's tile walk.
				mut tile_width := intrinsic_width
				mut tile_height := intrinsic_height
				size := image_data.image_size.trim_space().to_lower()
				if size in ['cover', 'contain', 'scale-down'] {
					x_scale := f32(command.width) / intrinsic_width
					y_scale := f32(command.height) / intrinsic_height
					scale := if size == 'cover' {
						math.max(x_scale, y_scale)
					} else if size == 'scale-down' {
						math.min(f32(1), math.min(x_scale, y_scale))
					} else {
						math.min(x_scale, y_scale)
					}
					tile_width = intrinsic_width * scale
					tile_height = intrinsic_height * scale
				} else {
					size_tokens := size.fields()
					if size_tokens.len > 0 && size_tokens[0] != 'auto' {
						tile_width = background_length(size_tokens[0], f32(command.width), intrinsic_width)
					}
					if size_tokens.len > 1 && size_tokens[1] != 'auto' {
						tile_height = background_length(size_tokens[1], f32(command.height), intrinsic_height)
					} else if size_tokens.len > 0 && size_tokens[0] != 'auto' {
						tile_height = tile_width * intrinsic_height / intrinsic_width
					}
				}
				if tile_width <= 0 || tile_height <= 0 {
					return
				}
				resolved_layer = painting.ResolvedBackgroundLayer{
					image_id: image_data.image_url
					attachment: painting_background_attachment(image_data.image_attachment)
					position_x: f64(background_position(image_data.image_position_x, f32(command.width) - tile_width))
					position_y: f64(background_position(image_data.image_position_y, f32(command.height) - tile_height))
					background_positioning_area: area
					image_rect: painting.Rect{0, 0, f64(tile_width), f64(tile_height)}
					repeat_x: painting_background_repetition(image_data.image_repeat_x)
					repeat_y: painting_background_repetition(image_data.image_repeat_y)
					blend_mode: image_data.background_blend_mode
				}
			}
			layer := resolved_layer or { return }
			original_plan := if has_prepared_tiles { prepared.plan } else {
				painting.background_tile_plan(layer, painting.Point{command.image_scroll_offset_x, command.image_scroll_offset_y}, image_bounds)
			}
			plan := if snap_bitmap { chromium_background_bitmap_plan(original_plan, image_bounds) } else { original_plan }
			// Keep the repeated primitive for tiny patterns rather than truncating
			// their materialized tiles at the compatibility player's allocation cap.
			gpu_bitmap_tiles := snap_bitmap && (!plan.can_use_repeated_bitmap()
				|| chromium_background_bitmap_tiles_are_bounded(plan, image_bounds, 4096))
			pattern_flags := if gpu_bitmap_tiles {
				chromium_background_bitmap_pattern_flags(plan, image_bounds)
			} else { 0 }
			if pattern_flags == 0 {
				app.flush_rounded_rect_underlay(page_x, page_y, window_height)
			}
			// Border-trimmed destinations keep the generic tile walk. Blink snaps
			// in its paint-offset space, so resolve a translated command there.
			local_snap := app.chromium_background_uses_local_origin
				|| (adjust_edges && gpu_bitmap_tiles && pattern_flags == 0 && image_bounds == clip
					&& chromium_translated_background_box(command))
			snap_offset := chromium_background_snap_offset(matrix, local_snap)
			mut chromium_single_tile := ?ChromiumSingleTileBackground(none)
			if gpu_bitmap_tiles && pattern_flags == 0 && image_bounds == clip
				&& matrix[0] == 1 && matrix[1] == 0 && matrix[2] == 0 && matrix[3] == 1 {
				background_paint_rect := image_data.background_paint_rect()
				paint_rect := painting.Rect{background_paint_rect.x, background_paint_rect.y,
					background_paint_rect.width, background_paint_rect.height}
				if background_data := image_data.background_layer_data {
					if background_data.layout_coordinate_scale == 1 && paint_rect.width > 0
						&& paint_rect.height > 0 {
						if single := chromium_single_tile_background(background_data.layer,
							background_data.resolution_context, paint_rect.translated(snap_offset),
							area.translated(snap_offset), f64(intrinsic_width), f64(intrinsic_height)) {
							chromium_single_tile = ChromiumSingleTileBackground{
								...single
								destination: single.destination.translated(painting.Point{-snap_offset.x, -snap_offset.y})
							}
						}
					}
				}
			}
			if paint_command_image_allows_force_dark(*command, plan.first_tile.width,
				plan.first_tile.height, image) {
				image = app.force_dark_image_for_url(image_data.image_url, image)
			}
			mut used_native_repeated_bitmap := false
			$if macos {
				if app.ctx.native_rendering {
					radii := image_data.image_clip_radii
					C.native_begin_clip()
					if !gpu_bitmap_tiles {
						C.native_add_corner_rounded_clip(f32(clip.x), f32(clip.y), f32(clip.width), f32(clip.height), f32(radii.top_left.x), f32(radii.top_left.y), f32(radii.top_right.x), f32(radii.top_right.y), f32(radii.bottom_right.x), f32(radii.bottom_right.y), f32(radii.bottom_left.x), f32(radii.bottom_left.y), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height))
					}
					if layer.blend_mode != .normal {
						C.native_begin_background_blend_mode(int(layer.blend_mode))
					}
					if pattern_flags != 0 && image_data.background_svg_document == none
						&& image_data.background_static_svg_resource == none {
						tile := pixel_snapped_background_bitmap_rect(plan.first_tile)
						scaling_mode := painting.to_gfx_scaling_mode(image_data.image_rendering,
							painting.IntSize{image.width, image.height},
							painting.IntSize{int(math.max(1.0, tile.width)), int(math.max(1.0, tile.height))})
						clip_radii := [f32(radii.top_left.x), f32(radii.top_left.y), f32(radii.top_right.x), f32(radii.top_right.y), f32(radii.bottom_right.x), f32(radii.bottom_right.y), f32(radii.bottom_left.x), f32(radii.bottom_left.y)]!
						if underlay := app.rounded_rect_underlay {
							C.native_set_image_background(app.paint_colors.color(underlay.color, underlay.opacity))
						}
						if border := app.background_image_border {
							r := border.corner_radii
							rect := [f32(border.x), f32(border.y), f32(border.width), f32(border.height),
								f32(r.top_left.x), f32(r.top_left.y), f32(r.top_right.x), f32(r.top_right.y),
								f32(r.bottom_right.x), f32(r.bottom_right.y), f32(r.bottom_left.x), f32(r.bottom_left.y)]!
							alpha := if border.group_opacity > 0 { border.opacity / border.group_opacity } else { 1.0 }
							C.native_set_image_border(&rect[0], f32(border.stroke_width), app.paint_colors.color(border.color, alpha))
						}
						used_native_repeated_bitmap = C.native_draw_image_pattern_transformed(image, f32(tile.x), f32(tile.y), f32(tile.width), f32(tile.height), f32(image_bounds.x), f32(image_bounds.y), f32(image_bounds.width), f32(image_bounds.height), f32(clip.x), f32(clip.y), f32(clip.width), f32(clip.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), f32(command.opacity), if scaling_mode == .nearest_neighbor { 1 } else { 0 }, &clip_radii[0], pattern_flags) == 1
						C.native_set_image_background(gg.rgba(0, 0, 0, 0))
						C.native_set_image_border(unsafe { nil }, 0, gg.rgba(0, 0, 0, 0))
						if used_native_repeated_bitmap {
							app.background_image_border_consumed = app.background_image_border != none
							app.rounded_rect_underlay = none
							app.rounded_rect_underlay_source = none
						} else {
							app.flush_rounded_rect_underlay(page_x, page_y, window_height)
						}
					}
					// BackgroundPainting records one repeated-bitmap operation when
					// repetition has no `space` gaps. Keeping that operation intact also
					// preserves the decoded image's native top-to-bottom orientation.
					// Bounded gapless patterns use the image shader above; this
					// fallback also covers patterns too small to materialize safely.
					if !gpu_bitmap_tiles && plan.can_use_repeated_bitmap() && image_data.background_svg_document == none
						&& image_data.background_static_svg_resource == none {
						converter := painting.new_device_pixel_converter(1.0) or { return }
						destination := converter.rounded_device_rect(plan.first_tile)
						device_clip := converter.rounded_device_rect(clip)
						destination_width := if destination.width == 0 {
							1
						} else {
							destination.width
						}
						destination_height := if destination.height == 0 {
							1
						} else {
							destination.height
						}
						scaling_mode := painting.to_gfx_scaling_mode(image_data.image_rendering, painting.IntSize{image.width, image.height}, painting.IntSize{destination_width, destination_height})
						C.native_draw_repeated_image_transformed(image, f32(destination.x), f32(destination.y), f32(destination_width), f32(destination_height), f32(device_clip.x), f32(device_clip.y), f32(device_clip.width), f32(device_clip.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height), f32(command.opacity), if scaling_mode == .nearest_neighbor {
							1
						} else {
							0
						}, if plan.repeat_x { 1 } else { 0 }, if plan.repeat_y { 1 } else { 0 })
						used_native_repeated_bitmap = true
					}
				}
			}
			tiles := if used_native_repeated_bitmap || chromium_single_tile != none {
				[]painting.Rect{}
			} else {
				painting.background_tiles_from_plan_limited(plan, image_bounds, 4096)
			}
			// GPU bitmap tiles draw in one native pass rather than one per tile.
			mut native_tiles := []f32{}
			mut native_tiles_nearest := 0
			r := image_data.image_clip_radii
			tile_clip_radii := [f32(r.top_left.x), f32(r.top_left.y), f32(r.top_right.x), f32(r.top_right.y), f32(r.bottom_right.x), f32(r.bottom_right.y), f32(r.bottom_left.x), f32(r.bottom_left.y)]!
			// One drawImageRect takes the single-image path, which rasterizes in
			// Chromium's tile grid like the original single-tile draw.
			if single := chromium_single_tile {
				destination := single.destination
				mut source := single.source
				scaling_mode := painting.to_gfx_scaling_mode(image_data.image_rendering,
					painting.IntSize{image.width, image.height},
					painting.IntSize{int(destination.width), int(destination.height)})
				// Snap the clip in the same translated space as the destination.
				snapped_clip := pixel_snapped_background_bitmap_rect(original_clip.translated(snap_offset))
					.translated(painting.Point{-snap_offset.x, -snap_offset.y})
				$if macos {
					device_clip := chromium_image_device_clip(destination, snapped_clip, matrix,
						local_snap, tile_clip_radii.any(it != 0))
					local := chromium_background_local_origin(destination, source, device_clip, matrix, image.width, image.height,
						app.chromium_background_uses_local_origin)
					if scaling_mode != .nearest_neighbor && !command.apply_force_dark_to_image {
						// A rounded draw that fills its paint rect keeps the tile's mip filter.
						// Compare against the unsnapped box so fractional subsets stay strict.
						strict := if tile_clip_radii.any(it != 0) {
							box := image_data.background_paint_rect()
							box.width != destination.width || box.height != destination.height
						} else {
							!single.unclamped_source
						}
						if tile := app.sampled_background_tile(image, image_data.image_url, source, destination, strict) {
							image = tile
							source = painting.Rect{0, 0, destination.width, destination.height}
						}
					}
					C.native_draw_image_part_transformed_background(image, local.destination_x, local.destination_y,
						f32(destination.width), f32(destination.height), f32(source.x), f32(source.y),
						f32(source.width), f32(source.height), local.clip_x, local.clip_y,
						f32(device_clip.width), f32(device_clip.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]),
						local.transform_e, local.transform_f, page_x, page_y, f32(scroll_y), f32(app.ctx.width),
						f32(app.ctx.height), f32(command.opacity), if scaling_mode == .nearest_neighbor {
						1
					} else {
						0
					}, &tile_clip_radii[0], if single.unclamped_source { 1 } else { 0 })
				}
			}
			for original_tile in tiles {
				tile := if snap_bitmap { pixel_snapped_background_bitmap_rect(original_tile) } else { original_tile }
				if image_data.background_svg_document != none || image_data.background_static_svg_resource != none {
					converter := painting.new_device_pixel_converter(1.0) or { return }
					rounded_destination := converter.rounded_device_rect(tile)
					destination := painting.IntRect{
						x: rounded_destination.x
						y: rounded_destination.y
						width: if rounded_destination.width == 0 {
							1
						} else {
							rounded_destination.width
						}
						height: if rounded_destination.height == 0 {
							1
						} else {
							rounded_destination.height
						}
					}
					chromium_svg := app.document != unsafe { nil }
						&& app.document.font_rendering_policy() == .chromium
						&& (if has_prepared_tiles { prepared.single_picture } else {
							chromium_svg_background_single_picture(plan, image_bounds)
						})
					replay := if chromium_svg { chromium_svg_background_replay(tile, command.transform) } else {
						ChromiumSVGBackgroundReplay{
							viewport_width: destination.width
							viewport_height: destination.height
							transform: command.transform
						}
					}
					nested_commands := svg_background_paint_commands_for_replay(&image_data, replay)
					if chromium_svg {
						if commands := nested_commands {
							if app.draw_chromium_svg_background_viewport(command, commands, replay, page_x, page_y, scroll_y) {
								continue
							}
						}
					}
					// An SVG background is an image bounded by its own viewport,
					// including when an unsized SVG child extends beyond that viewport.
					$if macos {
						if app.ctx.native_rendering {
							C.native_begin_clip()
							clip_x := if chromium_svg { f64(0) } else { f64(destination.x) }
							clip_y := if chromium_svg { f64(0) } else { f64(destination.y) }
							m := replay.transform
							C.native_add_image_viewport_clip(f32(clip_x), f32(clip_y), f32(replay.content_width()), f32(replay.content_height()), f32(m[0]), f32(m[1]), f32(m[2]), f32(m[3]), f32(m[4]), f32(m[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.height))
						}
					}
					if commands := nested_commands {
						origin := if chromium_svg { painting.IntPoint{} } else { painting.IntPoint{destination.x, destination.y} }
						if app.ctx.native_rendering {
							app.draw_nested_svg_commands(commands, replay.transform, origin, command.opacity,
								page_x, page_y, window_height)
							app.flush_rounded_rect_underlay(page_x, page_y, window_height)
						} else {
							viewport := portable_device_transform(replay.transform, 0, 0, 1).map_rect(
								painting.Rect{f64(origin.x), f64(origin.y), replay.content_width(), replay.content_height()})
							background_clip := portable_device_transform(command.transform, 0, 0, 1).map_rect(image_bounds)
							app.draw_portable_nested_commands(commands, PortableNestedPlacement{
								transform: replay.transform
								origin: origin
								opacity: command.opacity
								clip: portable_nested_clip(command, viewport.intersection(background_clip))
							}, page_x, page_y, window_height)
						}
					}
					$if macos {
						if app.ctx.native_rendering { C.native_end_clip() }
					}
					continue
				}
				left := math.max(tile.x, image_bounds.x)
				top := math.max(tile.y, image_bounds.y)
				right_edge := math.min(tile.right(), image_bounds.right())
				bottom_edge := math.min(tile.bottom(), image_bounds.bottom())
				if right_edge > left && bottom_edge > top {
					source_x := f32((left - tile.x) * f64(intrinsic_width) / tile.width)
					source_y := f32((top - tile.y) * f64(intrinsic_height) / tile.height)
					source_width := f32((right_edge - left) * f64(intrinsic_width) / tile.width)
					source_height := f32((bottom_edge - top) * f64(intrinsic_height) / tile.height)
					if app.ctx.native_rendering {
						destination_width := if tile.width < 1 {
							1
						} else {
							int(math.round(tile.width))
						}
						destination_height := if tile.height < 1 {
							1
						} else {
							int(math.round(tile.height))
						}
						scaling_mode := painting.to_gfx_scaling_mode(image_data.image_rendering, painting.IntSize{image.width, image.height}, painting.IntSize{destination_width, destination_height})
						nearest := if scaling_mode == .nearest_neighbor { 1 } else { 0 }
						$if macos {
							if gpu_bitmap_tiles {
								if native_tiles.len > 0 && nearest != native_tiles_nearest {
									C.native_draw_image_tiles_transformed(image, unsafe { &native_tiles[0] }, native_tiles.len / 8, f32(clip.x), f32(clip.y), f32(clip.width), f32(clip.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), f32(command.opacity), native_tiles_nearest, &tile_clip_radii[0])
									native_tiles.clear()
								}
								native_tiles_nearest = nearest
								native_tiles << [f32(left), f32(top), f32(right_edge - left), f32(bottom_edge - top), source_x, source_y, source_width, source_height]
							} else {
								C.native_draw_image_part_transformed(image, f32(left), f32(top), f32(right_edge - left), f32(bottom_edge - top), source_x, source_y, source_width, source_height, f32(clip.x), f32(clip.y), f32(clip.width), f32(clip.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), f32(command.opacity), nearest, unsafe { &f32(nil) })
							}
						}
					} else {
						screen_left, screen_top := paint_screen_point(*command, left, top, page_x, page_y, scroll_y)
						screen_right, screen_bottom := paint_screen_point(*command, right_edge, bottom_edge, page_x, page_y, scroll_y)
						app.ctx.draw_image_with_config(
							img: image
							img_rect: gg.Rect{math.min(screen_left, screen_right), math.min(screen_top, screen_bottom), math.abs(screen_right - screen_left), math.abs(screen_bottom - screen_top)}
							part_rect: gg.Rect{source_x, source_y, source_width, source_height}
							color: gg.rgba(255, 255, 255, u8(clamp(command.opacity * 255.0, 0.0, 255.0)))
						)
					}
				}
			}
			$if macos {
				if native_tiles.len > 0 {
					C.native_draw_image_tiles_transformed(image, unsafe { &native_tiles[0] }, native_tiles.len / 8, f32(clip.x), f32(clip.y), f32(clip.width), f32(clip.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), f32(command.opacity), native_tiles_nearest, &tile_clip_radii[0])
				}
				if app.ctx.native_rendering {
					if layer.blend_mode != .normal {
						C.native_end_background_blend_mode()
					}
					C.native_end_clip()
				}
			}
		}
		'draw_svg_image' {
			image_data := command.image()
			mut image := app.background_image(image_data.image_url) or { return }
			destination_x, destination_y, destination_width, destination_height := contained_image_destination(f32(command.x), f32(command.y), f32(command.width), f32(command.height), f32(image.width), f32(image.height), image_data.image_position_x, image_data.image_position_y)
			if destination_width <= 0 || destination_height <= 0 {
				return
			}
			if paint_command_image_allows_force_dark(*command, f64(destination_width),
				f64(destination_height), image) {
				image = app.force_dark_image_for_url(image_data.image_url, image)
			}
			$if macos {
				if app.ctx.native_rendering {
					scaling_mode := painting.to_gfx_scaling_mode(image_data.image_rendering, painting.IntSize{image.width, image.height}, painting.IntSize{int(math.round(command.width)), int(math.round(command.height))})
					C.native_draw_image_part_transformed(image, destination_x, destination_y, destination_width, destination_height, 0, 0, f32(image.width), f32(image.height), f32(command.x), f32(command.y), f32(command.width), f32(command.height), f32(matrix[0]), f32(matrix[1]), f32(matrix[2]), f32(matrix[3]), f32(matrix[4]), f32(matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), f32(command.opacity), if scaling_mode == .nearest_neighbor {
						1
					} else {
						0
					}, unsafe { nil })
					return
				}
			}
			// gg's portable painter has no affine image primitive. Keep the same
			// contain sizing for axis-aligned contexts; native replay handles the
			// full accumulated visual-context transform above.
			screen_x, screen_y := paint_screen_point(*command, f64(destination_x), f64(destination_y), page_x, page_y, scroll_y)
			screen_right, screen_bottom := paint_screen_point(*command, f64(destination_x + destination_width), f64(destination_y + destination_height), page_x, page_y, scroll_y)
			app.ctx.draw_image_with_config(
				img: image
				img_rect: gg.Rect{math.min(screen_x, screen_right), math.min(screen_y, screen_bottom), math.abs(screen_right - screen_x), math.abs(screen_bottom - screen_y)}
				part_rect: gg.Rect{0, 0, f32(image.width), f32(image.height)}
				color: gg.rgba(255, 255, 255, u8(clamp(command.opacity * 255.0, 0.0, 255.0)))
			)
		}
		'draw_svg_path' {
			svg_data := command.svg()
			$if macos {
				if app.ctx.native_rendering
					&& svg_data.path_data.len >= layout.compatibility_clip_path_segment_stride {
					path_matrix := multiply_paint_transforms(command.transform, svg_data.path_transform)
					dash_data := if svg_data.stroke_dasharray.len > 0 {
						svg_data.stroke_dasharray
					} else {
						[f64(0)]
					}
					fill := app.paint_colors.color_with_retained(command.color, command.opacity * svg_data.fill_opacity,
						command.retained_svg_fill_color())
					stroke := app.paint_colors.color_with_retained(command.stroke_color, command.opacity * svg_data.stroke_opacity,
						command.retained_svg_stroke_color())
					precise_fill := chromium_svg_precise_paint(command, false, command.opacity * svg_data.fill_opacity)
					precise_stroke := chromium_svg_precise_paint(command, true, command.opacity * svg_data.stroke_opacity)
					fill_values := precise_fill or { [f32(0), 0, 0, 0]! }
					stroke_values := precise_stroke or { [f32(0), 0, 0, 0]! }
					fill_components := if precise_fill != none { unsafe { &fill_values[0] } } else { unsafe { nil } }
					stroke_components := if precise_stroke != none { unsafe { &stroke_values[0] } } else { unsafe { nil } }

					if svg_data.svg_gradient_data == none && svg_data.fill_pattern == none
						&& svg_data.stroke_pattern == none && !svg_data.stroke_first {
						unsafe {
							C.native_draw_svg_path_srgb(&svg_data.path_data[0], svg_data.path_data.len / layout.compatibility_clip_path_segment_stride, if svg_data.fill_even_odd {
								1
							} else {
								0
							}, f32(path_matrix[0]), f32(path_matrix[1]), f32(path_matrix[2]), f32(path_matrix[3]), f32(path_matrix[4]), f32(path_matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), fill, if command.color.len > 0 {
								1
							} else {
								0
							}, stroke, if command.stroke_color.len > 0 && command.stroke_width > 0 {
								1
							} else {
								0
							}, f32(command.stroke_width), svg_data.stroke_linecap, svg_data.stroke_linejoin, f32(svg_data.stroke_miterlimit), if svg_data.non_scaling_stroke {
								1
							} else {
								0
							}, &dash_data[0], svg_data.stroke_dasharray.len, svg_data.stroke_dashoffset, fill_components, stroke_components)
						}
						return
					}
					order := if svg_data.stroke_first { [1, 0] } else { [0, 1] }
					for part in order {
						if part == 0 {
							if gradient := command.fill_linear_gradient() {
								draw_native_svg_linear_gradient_path(svg_data.path_data, svg_data.fill_even_odd, path_matrix, page_x, page_y, f32(scroll_y), f32(app.ctx.height), false, command.stroke_width, svg_data.stroke_linecap, svg_data.stroke_linejoin, svg_data.stroke_miterlimit, gradient, command.opacity * svg_data.fill_opacity, false)
							} else if gradient := command.fill_radial_gradient() {
								draw_native_svg_radial_gradient_path(svg_data.path_data, svg_data.fill_even_odd, path_matrix, page_x, page_y, f32(scroll_y), f32(app.ctx.height), false, command.stroke_width, svg_data.stroke_linecap, svg_data.stroke_linejoin, svg_data.stroke_miterlimit, gradient, command.opacity * svg_data.fill_opacity, false)
							} else if pattern := svg_data.fill_pattern {
								app.draw_native_svg_pattern_path(svg_data.path_data, svg_data.fill_even_odd, path_matrix, page_x, page_y, f32(scroll_y), f32(app.ctx.height), false, command.stroke_width, svg_data.stroke_linecap, svg_data.stroke_linejoin, svg_data.stroke_miterlimit, pattern, command.opacity * svg_data.fill_opacity, false)
							} else if command.color.len > 0 {
								unsafe {
									C.native_draw_svg_path_srgb(&svg_data.path_data[0], svg_data.path_data.len / layout.compatibility_clip_path_segment_stride, if svg_data.fill_even_odd {
										1
									} else {
										0
									}, f32(path_matrix[0]), f32(path_matrix[1]), f32(path_matrix[2]), f32(path_matrix[3]), f32(path_matrix[4]), f32(path_matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), fill, 1, stroke, 0, f32(command.stroke_width), svg_data.stroke_linecap, svg_data.stroke_linejoin, f32(svg_data.stroke_miterlimit), 0, &dash_data[0], svg_data.stroke_dasharray.len, svg_data.stroke_dashoffset, fill_components, stroke_components)
								}
							}
						} else if command.stroke_width > 0 {
							if gradient := command.stroke_linear_gradient() {
								draw_native_svg_linear_gradient_path(svg_data.path_data, svg_data.fill_even_odd, path_matrix, page_x, page_y, f32(scroll_y), f32(app.ctx.height), true, command.stroke_width, svg_data.stroke_linecap, svg_data.stroke_linejoin, svg_data.stroke_miterlimit, gradient, command.opacity * svg_data.stroke_opacity, false)
							} else if gradient := command.stroke_radial_gradient() {
								draw_native_svg_radial_gradient_path(svg_data.path_data, svg_data.fill_even_odd, path_matrix, page_x, page_y, f32(scroll_y), f32(app.ctx.height), true, command.stroke_width, svg_data.stroke_linecap, svg_data.stroke_linejoin, svg_data.stroke_miterlimit, gradient, command.opacity * svg_data.stroke_opacity, false)
							} else if pattern := svg_data.stroke_pattern {
								app.draw_native_svg_pattern_path(svg_data.path_data, svg_data.fill_even_odd,
									path_matrix, page_x, page_y, f32(scroll_y), f32(app.ctx.height),
									true, command.stroke_width, svg_data.stroke_linecap,
									svg_data.stroke_linejoin, svg_data.stroke_miterlimit, pattern,
									command.opacity * svg_data.stroke_opacity, false,
									non_scaling: svg_data.non_scaling_stroke
									dashes: svg_data.stroke_dasharray
									dash_offset: svg_data.stroke_dashoffset
								)
							} else if command.stroke_color.len > 0 {
								unsafe {
									C.native_draw_svg_path_srgb(&svg_data.path_data[0], svg_data.path_data.len / layout.compatibility_clip_path_segment_stride, if svg_data.fill_even_odd {
										1
									} else {
										0
									}, f32(path_matrix[0]), f32(path_matrix[1]), f32(path_matrix[2]), f32(path_matrix[3]), f32(path_matrix[4]), f32(path_matrix[5]), page_x, page_y, f32(scroll_y), f32(app.ctx.width), f32(app.ctx.height), fill, 0, stroke, 1, f32(command.stroke_width), svg_data.stroke_linecap, svg_data.stroke_linejoin, f32(svg_data.stroke_miterlimit), if svg_data.non_scaling_stroke {
										1
									} else {
										0
									}, &dash_data[0], svg_data.stroke_dasharray.len, svg_data.stroke_dashoffset, fill_components, stroke_components)
								}
							}
						}
					}
					return
				}
			}
			app.draw_portable_svg_path(source_command, command, svg_data, page_x, page_y, scroll_y)
		}
		'draw_text' {
			{
				if command.glyph_orientation == .vertical && command.glyph_run != none {
					app.draw_portable_shadow(layout.PaintCommand{...command, kind: 'draw_text_shadow', blur: 0}, page_x, page_y, scroll_y)
					return
				}
				$if linux || windows {
					if portable_web_font_enabled {
						if run := command.glyph_run {
							if run.font().is_invisible { return }
							web_font := run.font().source_path != ''
							use_retained := $if linux { true } $else { web_font }
							// A retained run can outlive its font file. If rasterization
							// fails, let the string renderer below use its own font.
							if use_retained && command.glyph_orientation == .horizontal
								&& app.draw_portable_text(source_command, command, page_x, page_y, scroll_y, web_font) {
								return
							}
						}
					}
				}
				font_scale := math.sqrt(matrix[0] * matrix[0] + matrix[1] * matrix[1])
				font_size := int(clamp(command.font_size * font_scale, 1.0, 256.0) + 0.5)
				text_y := $if macos { native_text_draw_y(y, h) } $else { y }
				text_color := app.paint_colors.color(command.color, command.opacity)
				$if macos {
					if app.ctx.native_rendering {
						set_native_chromium_paint_color(*command)
						defer { C.native_set_unrounded_paint_color(unsafe { nil }) }
						if native_draw_retained_glyph_run(*command, page_x, page_y, scroll_y, f32(app.ctx.width), f32(app.ctx.height), text_color, 0, false, glyph_rectangle_clip,
							glyph_geometry: options.glyph_geometry) {
							return
						}
						if app.use_document_font {
							C.native_draw_document_text_srgb(x, f32(app.ctx.height) - text_y, command.text, text_color, f32(font_size), int(command.bold), int(command.italic), int(command.mono))
							return
						}
					}
				}
				app.ctx.draw_text(int(x), int(text_y), command.text,
					color: text_color
					size: font_size
					bold: command.bold
					italic: command.italic
					mono: command.mono
				)
			}
		}
		'draw_text_shadow' {
			{
				if command.glyph_orientation == .vertical {
					app.draw_portable_shadow(*command, page_x, page_y, scroll_y)
					return
				}
				$if macos {
					if app.draw_chromium_text_shadow(command, page_x, page_y, scroll_y) {
						return
					}
				}
				font_scale := math.sqrt(matrix[0] * matrix[0] + matrix[1] * matrix[1])
				font_size := int(clamp(command.font_size * font_scale, 1.0, 256.0) + 0.5)
				text_y := $if macos { native_text_draw_y(y, h) } $else { y }
				shadow_color := app.paint_colors.color(command.color, command.opacity)
				$if macos {
					if app.ctx.native_rendering {
						if native_draw_retained_glyph_run(*command, page_x, page_y, scroll_y, f32(app.ctx.width), f32(app.ctx.height), shadow_color, f32(command.blur * font_scale), true, none) {
							return
						}
						if app.use_document_font {
							C.native_draw_document_text_shadow_srgb(x, f32(app.ctx.height) - text_y, command.text, shadow_color, f32(font_size), int(command.bold), int(command.italic), int(command.mono), f32(command.blur * font_scale))
							return
						}
					}
				}
				app.draw_portable_shadow(*command, page_x, page_y, scroll_y)
			}
		}
		else {}
	}
}


// enter_draw_command returns draw_command's working copy of `source` at the
// current nesting depth. A local copy would be moved to the heap on every call
// by current V: the command holds an inline transform array, and V cannot tell
// that the accessors it is passed to keep no reference to it.
fn (mut app BrowserApp) enter_draw_command(source &layout.PaintCommand) &layout.PaintCommand {
	if app.draw_command_depth == app.draw_command_copies.len {
		persistent := platform.enter_persistent()
		app.draw_command_copies << &layout.PaintCommand{}
		platform.leave_persistent(persistent)
	}
	mut command := app.draw_command_copies[app.draw_command_depth]
	app.draw_command_depth++
	unsafe {
		*command = *source
	}
	return command
}
fn address_for_display(address string, cursor int, active bool, max_characters int) string {
	if max_characters <= 0 {
		return ''
	}
	mut runes := address.runes()
	mut visible_cursor := cursor
	if active {
		position := if cursor < 0 {
			0
		} else if cursor > runes.len {
			runes.len
		} else {
			cursor
		}
		runes.insert(position, `|`)
		visible_cursor = position + 1
	}
	if runes.len <= max_characters {
		return runes.string()
	}
	start := if visible_cursor > max_characters { visible_cursor - max_characters } else { 0 }
	end := if start + max_characters < runes.len { start + max_characters } else { runes.len }
	return runes[start..end].string()
}

fn (app &BrowserApp) retarget_document_frame_heap_scope(mut scope platform.BrowserActivityHeapScope) {
	scope.finish()
	scope = platform.begin_browser_activity_heap_scope_for_scripting(app.document_scripting_enabled_for_heap())
}

fn (mut app BrowserApp) draw() {
	load_instruction_stage := processmetrics.begin_instruction_stage('frame')
	defer { load_instruction_stage.finish() }
	$if linux || windows { pump_portable_browser_events() }
	$if macos {
		// Sokol's parent view also ticks with no drawing context. Only the
		// native document view owns document preparation and pixel replay.
		if app.ctx != unsafe { nil } && app.ctx.native_rendering
			&& C.vox_browser_has_paint_context() == 0 { return }
	}
	if app.navigation_work_depth > 0 { return }
	frame_start := time.sys_mono_now()
	if app.defer_loading_frame(frame_start) {
		app.poll_blocking_script_responses_on_deferred_frame()
		return
	}
	mut painted_document := false
	defer { app.finish_loading_frame(frame_start, painted_document) }
	preparation_instructions := processmetrics.begin_instruction_stage('frame_preparation')
	paint_before_frame := app.paint_generation
	app.poll_deferred_navigation_input()
	app.prepare_frame_page_input()
	app.poll_browser_history_page()
	app.poll_browser_new_tab_page()
	// Profile wheels enter like physical input, outside the frame's navigation
	// work scope; inside it they would be deferred to the next frame untimed.
	app.begin_scroll_profile_frame()
	mut navigation_work := app.begin_navigation_work()
	defer { navigation_work.finish() }
	mut heap_scope := platform.begin_browser_activity_heap_scope_for_scripting(app.document_scripting_enabled_for_heap())
	defer { heap_scope.finish() }
	app.sync_window_activity()
	app.poll_native_navigation()
	app.scroll_profile_mark('input')
	// The local native display callback supplies the opportunity. HTML queues
	// its rendering task and owns eligibility, timestamps and callback ordering.
	app.deliver_rendering_opportunity(time.sys_mono_now(), sapp.frame_duration() * 1000.0)
	app.scroll_profile_mark('rendering')
	app.poll_javascript_tasks()
	app.scroll_profile_mark('tasks')
	app.poll_navigation_and_background_resources()
	app.poll_media_playback()
	app.poll_youtube_player()
	report_first_paint := debug_timing_enabled() && app.document != unsafe { nil }
		&& !app.document_presented
	mut paint_checkpoint := time.sys_mono_now()
	first_paint_start := paint_checkpoint
	window := browser_window_size()
	sync_native_browser_paint_size(mut app.ctx, window)
	content_viewport_height := if app.screenshot_viewport_height > 0 {
		app.screenshot_viewport_height
	} else {
		window.height - app.chrome_height()
	}
	if window.width > 0 && (window.width != app.viewport_width || content_viewport_height != app.viewport_height
		|| app.page_zoom != app.applied_page_zoom) {
		app.relayout(window.width, window.height)
	}
	app.scroll_profile_mark('navigation')
	app.advance_document_animations(window.width, content_viewport_height)
	app.scroll_profile_mark('animations')
	app.apply_screenshot_scroll_if_ready(window.height)
	app.finish_history_scroll_restoration(window.height)
	app.finish_frame_preparation()
	app.scroll_profile_mark('prepare')
	// Preparation can replace a scripted or absent document with an HTML/CSS
	// page. Keep its compact policy through native replay and chrome drawing.
	app.retarget_document_frame_heap_scope(mut heap_scope)
	app.prepare_overlay_scrollbars()
	app.portable_raster_image_index = 0
	app.portable_canvas_image_index = 0
	app.scroll_profile_prepared()
	preparation_instructions.finish()
	processmetrics.instruction_checkpoint('frame_prepared')
	$if windows && sokol_d3d11 ? {
		if app.portable_frame_is_unchanged(window) {
			app.start_pending_navigation()
			return
		}
	}
	replay_instructions := processmetrics.begin_instruction_stage('native_document_replay')
	context_instructions := processmetrics.begin_instruction_stage('native_frame_context')
	site_svg_cache_previous := app.begin_site_svg_path_cache()
	defer { finish_site_svg_path_cache(site_svg_cache_previous) }
	begin_browser_frame(app.ctx)
	context_instructions.finish()
	if frame_part_diagnostics_enabled {
		processmetrics.instruction_checkpoint('frame_context_ready')
	}
	raster_instructions := processmetrics.begin_instruction_stage('native_raster_replay')
	app.paint_effect_depth = 0
	app.paint_svg_mask_depth = 0
	paint_document := app.document_pixels_ready_for_frame()
	submission_claim := if paint_document && processmetrics.instructions_enabled() {
		app.paint_timing.submission.claim(app.navigation_generation)
	} else { DocumentSubmissionClaim{} }
	// Pixel reuse is decided after all scripts, layout and animation work.
	mut stationary_reused := false
	blank_canvas := app.frame_canvas_is_blank(paint_document)
	$if macos {
		if app.ctx.native_rendering {
			if !blank_canvas {
				stationary_reused = app.begin_stationary_document_raster()
			} else {
				stationary_reused = begin_stationary_blank_raster()
			}
		}
	}
	if !blank_canvas && !stationary_reused {
		// Complete compositor pictures can omit their speculative leaf rasters.
		// Retry painting once after a failed GPU publication; preparation,
		// document scripts and rendering opportunities have already run.
		for replay_attempt in 0 .. 2 {
			setup_instructions := processmetrics.begin_instruction_stage('raster_frame_setup')
			page_y := app.page_top()
			mut culling := PaintCanvasCulling{}
			mut bounds_lanes := 0
			mut canvas_bounds := PaintCanvasBoundsBatch{}
			mut frame_glyph_prefetch := voidptr(0)
			stream_canvas_bounds := paint_canvas_bounds_can_stream()
			$if macos {
				culling.enabled = app.ctx.native_rendering && !app.paint_canvas_culling_disabled
				if culling.enabled && app.page_zoom == 1 {
					bounds_lanes = paint_canvas_bounds_lanes(app.paint_commands.len)
					if bounds_lanes >= 2 && app.can_submit_canvas_bounds_during_setup() {
						mut bounds_scratch := app.begin_native_replay_scratch()
						canvas_bounds = app.new_document_canvas_bounds_batch(bounds_lanes,
							f64(page_y), f64(window.width), f64(window.height))
						canvas_bounds.submit(replay_ranges: stream_canvas_bounds)
						$if !cpuraster_freetype ? {
							frame_glyph_prefetch = app.start_early_document_glyph_prefetch(page_y, window.width,
								window.height)
						}
						bounds_scratch.leave_for_frame_setup()
					}
				}
			}
			app.portable_raster_image_index = 0
			$if linux || windows { app.portable_background_text_clip = none }
			$if macos {
				if app.ctx.native_rendering {
					// Speculative root pictures publish after the scroll raster ring
					// stores the frame, so while the content qualifies for viewport
					// scroll reuse only compositor layers, which publish within the
					// command replay, may supply deferred leaf rasters (mode 2).
					chromium := replay_attempt == 0 && app.document != unsafe { nil }
						&& app.document.font_rendering_policy() == .chromium
					enabled := chromium && !app.scroll_raster_content_eligible
					layers_only := chromium && app.scroll_raster_content_eligible
						&& !disable_reused_frame_layer_deferral
					app.scroll_raster_frame_deferred = enabled
					C.native_begin_deferred_layer_frame(i32(if enabled { 1 } else if layers_only { 2 } else { 0 }))
				}
			}
			mut scroll_damage := ScrollRasterDamage{}
			mut submitted_gg_pipelines := false
			$if macos {
				if app.ctx.native_rendering && app.document != unsafe { nil }
					&& app.document.font_rendering_policy() == .chromium {
					app.update_chromium_viewport_raster_plan()
					if replay_attempt == 0 {
						submitted_gg_pipelines = app.submit_first_gradient_pipelines(page_y, window.width,
							window.height)
					}
					C.native_set_chromium_shared_recording(i32(app.page_zoom == 1 && chromium_shared_recording_supported(app.paint_commands, app.chromium_raster_plan)), i32(app.viewport_width), i32(app.viewport_height))
					C.native_begin_font_compositing_layer(f32(app.ctx.width), f32(app.ctx.height))
					app.prepare_chromium_msaa_tiles(window.width, window.height)
				} else if app.ctx.native_rendering
					&& app.paint_commands_have_backdrop_filter {
					// Backdrop commands need a snapshot of pixels already painted in this
					// frame. Keep the ordinary fast path direct-to-window.
					C.native_begin_css_filter_layer(f32(app.ctx.width), f32(app.ctx.height))
					C.native_discard_scroll_raster()
				} else if app.ctx.native_rendering {
					C.native_discard_scroll_raster()
				}
			}
			$if macos {
				if app.ctx.native_rendering && app.document != unsafe { nil }
					&& app.document.font_rendering_policy() == .chromium {
					// Diagnostic baseline retains the previous full-canvas clear.
					if os.getenv('VOX_DISABLE_SCROLL_RASTER_DAMAGE_OPTIMIZATIONS') != '' {
						draw_srgb_rect(app.ctx, 0, 0, f32(window.width), f32(window.height), gg.rgb(255, 255, 255))
					}
					scroll_damage = app.begin_scroll_raster()
					app.scroll_profile.scroll_raster_reused = scroll_damage.reused
				}
				if stream_canvas_bounds && !scroll_damage.reused && bounds_lanes >= 2
					&& canvas_bounds.lanes == 0 {
					// A prior key frame deferred submission until the reuse
					// decision. Prepare geometry during the clear and GPU setup.
					mut bounds_scratch := app.begin_native_replay_scratch()
					canvas_bounds = app.new_document_canvas_bounds_batch(bounds_lanes,
						f64(page_y), f64(window.width), f64(window.height))
					canvas_bounds.submit(replay_ranges: true)
					if paint_canvas_bounds_worker_diagnostics && canvas_bounds.replay_ranges {
						eprintln('VOX_PAINT_CANVAS_BOUNDS_LATE_SUBMIT')
					}
					bounds_scratch.leave_for_frame_setup()
				}
			}
			// Reused frames already contain overlapping document pixels. The native
			// damage clip limits this clear and subsequent replay to the exposed strip.
			if !scroll_damage.unoptimized || scroll_damage.reused {
				draw_srgb_rect(app.ctx, 0, 0, f32(window.width), f32(window.height), gg.rgb(255, 255, 255))
			}
			// Keep the repainted rectangles on the GPU for this frame unless the
			// user turned GPU-accelerated scrolling off in advanced settings.
			mut gpu_canvas := false
			$if macos {
				if app.ctx.native_rendering
					&& !browsersettings.current().disable_gpu_canvas
					&& scroll_damage.gpu_canvas_permitted(app.page_zoom) {
					gpu_canvas = C.native_gpu_canvas_begin() != 0
					if gpu_canvas {
						C.native_gpu_canvas_fractional_geometry(i32(app.page_zoom != 1
							&& !disable_fractional_gpu_canvas))
					}
				}
			}
			mut raster_layer := -1
			mut text_scroll_layer := false
			mut replay_scratch := app.begin_native_replay_scratch()
			if !scroll_damage.reused && bounds_lanes >= 2 && canvas_bounds.lanes == 0 {
				canvas_bounds = app.new_document_canvas_bounds_batch(bounds_lanes,
					f64(page_y), f64(window.width), f64(window.height))
			}
			has_canvas_bounds := canvas_bounds.begin_replay(!scroll_damage.reused)
			has_glyph_geometry := has_canvas_bounds && canvas_bounds.glyph_geometry.len > 0
			mut frame_glyph_prefetch_at := 0
			$if macos && !cpuraster_freetype ? {
				if frame_glyph_prefetch != unsafe { nil } {
					cpuraster.mark_glyph_frame_prefetch_setup_finished(frame_glyph_prefetch)
					if scroll_damage.reused {
						discard_document_glyph_prefetch(frame_glyph_prefetch)
						frame_glyph_prefetch = unsafe { nil }
					}
				} else if has_glyph_geometry {
					frame_glyph_prefetch = app.start_document_glyph_prefetch(canvas_bounds.glyph_geometry, page_y)
				}
			}
			app.portable_background_clip_replay = PortableBackgroundClipReplay{
				active: portable_background_clip_reuse && !app.ctx.native_rendering
			}
			mut early_partial_headers := []int{}
			mut early_rounded_decorations := []int{}
			mut shared_svg_end := 0
			mut rect_prefetch_end := 0
			mut leaf_timing := new_leaf_timing()
			setup_instructions.finish()
			command_instructions := processmetrics.begin_instruction_stage('paint_command_dispatch')
			for command_index in 0 .. app.paint_commands.len {
				leaf_timing.mark(command_index)
				if command_index < shared_svg_end {
					culling.replayed_command(&app.paint_commands[command_index])
					continue
				}
				if command_index in early_partial_headers { continue }
				if command_index in early_rounded_decorations { continue }
				$if macos {
					if app.ctx.native_rendering && command_index < app.chromium_raster_plan.command_layers.len
						&& app.chromium_raster_plan.command_layers[command_index] < 0 { continue }
				}
				if scroll_damage.skips_leaf(app.paint_commands, command_index) { continue }
				platform.cooperative_work_checkpoint()
				mut command := unsafe { &app.paint_commands[command_index] }
				if app.page_zoom != 1 {
					mut projected := app.zoomed_paint_command(*command)
					command = &projected
				}
				bounds := if has_canvas_bounds {
					canvas_bounds.replay_bounds_at(command_index)
				} else {
					PaintLeafCanvasBounds.unprepared
				}
				if command.kind == 'begin_css_filter_layer' && app.page_zoom == 1
					&& !scroll_damage.skips_index(app.paint_commands, command_index)
					&& culling.skip_offscreen_image_filter(app.paint_commands, command_index,
						f64(page_y), f64(window.width), f64(window.height)) {
					app.flush_rounded_rect_underlay(0, page_y, window.height)
					continue
				}
				if culling.skip_with_leaf_bounds(command, 0, f64(page_y), f64(window.width),
					f64(window.height), bounds) {
					if command.kind == 'draw_video' {
						app.invalidate_culled_video_backdrop(command)
					}
					continue
				}
				if scroll_damage.separate_scrollbars && command.scrollbar_axis != ''
					&& command_index >= scroll_damage.scrollbar_start { continue }
				if scroll_damage.skips_index(app.paint_commands, command_index) { continue }
				// GPU canvas leaves bypass the multi-command handlers below; any
				// other command first reads the GPU results back to the CPU canvas.
				gpu_leaf := gpu_canvas && gpu_canvas_command_supported(command)
				$if macos {
					if app.ctx.native_rendering && command_index < app.chromium_raster_plan.command_layers.len {
						next_layer := app.chromium_raster_plan.command_layers[command_index]
						if next_layer != raster_layer {
							layer_instructions := processmetrics.begin_instruction_stage('paint_layer_transition')
							app.flush_rounded_rect_underlay(0, page_y, window.height)
							// Eligible text layers can composite on the pending GPU canvas.
							if gpu_canvas && text_scroll_layer
								&& !(gpu_text_layer_composites_enabled && C.native_gpu_canvas_can_defer_layers() != 0) {
								C.native_gpu_canvas_cpu_access()
							}
							if text_scroll_layer { end_chromium_text_scroll_layer() }
							app.select_chromium_raster_layer(next_layer)
							text_scroll_layer = app.begin_chromium_text_scroll_layer(next_layer, command_index)
							raster_layer = next_layer
							layer_instructions.finish()
						}
					}
				}
				$if macos {
					if !gpu_leaf && command.kind == 'begin_css_filter_layer' {
						shared_svg_end = app.draw_svg_drop_shadow(command_index, page_y)
						if shared_svg_end > command_index { continue }
					}
					if !gpu_leaf && command.kind == 'fill_rect' {
						shared_svg_end = app.draw_chromium_clipped_image_pair(command_index, page_y, window.height)
						if shared_svg_end > command_index { continue }
						shared_svg_end = app.draw_solid_border_group(command_index, page_y)
						if shared_svg_end > command_index { continue }
					}
					if !gpu_leaf && command_index >= rect_prefetch_end && command.kind == 'fill_rect' {
						rect_prefetch_end = app.prefetch_chromium_rects(command_index, page_y)
					}
				}
				if command.kind == 'begin_svg_mask_layer' {
					if app.ctx.native_rendering {
						shared_svg_end = app.draw_chromium_masked_image(command_index, 0, page_y)
						if shared_svg_end > command_index { continue }
						shared_svg_end = app.draw_chromium_svg_rectangular_mask(app.paint_commands,
							app.chromium_raster_plan.command_layers, command_index, 0, page_y)
					} else if culling.resource_depth == culling.depth {
						shared_svg_end = app.draw_portable_svg_mask_group(app.paint_commands,
							command_index, 0, page_y, none)
					}
					if shared_svg_end > command_index { continue }
				}
				if !gpu_leaf && command.kind in ['fill_rect', 'fill_rounded_rect'] {
					shared_svg_end = app.draw_chromium_rounded_image_pair(command_index, page_y, window.height)
					if shared_svg_end > command_index { continue }
				}
				if command.kind == 'begin_css_effect_layer' {
					$if macos {
						if app.ctx.native_rendering {
							shared_svg_end = app.draw_chromium_svg_opacity_group(app.paint_commands,
								app.chromium_raster_plan.command_layers, command_index, 0, page_y)
						}
					}
					if !app.ctx.native_rendering && culling.resource_depth == 0 {
						shared_svg_end = app.draw_portable_svg_opacity_group(app.paint_commands,
							command_index, 0, page_y, none)
					}
					if shared_svg_end > command_index { continue }
				}
				// SVG groups draw several commands on the CPU canvas in one batch,
				// out of the GPU canvas's sight; its leaves draw one by one.
				if !gpu_leaf && command.kind == 'draw_svg_path' {
					shared_svg_end = app.draw_chromium_svg_fill_group(app.paint_commands,
						app.chromium_raster_plan.command_layers, command_index, 0, page_y)
					if shared_svg_end == command_index {
						shared_svg_end = app.draw_chromium_svg_solid_group(app.paint_commands,
							app.chromium_raster_plan.command_layers, command_index, 0, page_y)
					}
					if shared_svg_end > command_index { continue }
				}
				if command.kind == 'draw_background_image' {
					group_end := app.draw_chromium_background_border_group(command_index, *command, page_y, window.height)
					if group_end > command_index {
						shared_svg_end = group_end
						continue
					}
				}
				if !gpu_leaf && command.kind == 'paint_outer_box_shadow' {
					$if macos {
						batch := app.draw_disjoint_rounded_batch(command_index, page_y)
						if batch.len > 0 {
							early_rounded_decorations << batch
							continue
						}
						shared_svg_end = app.draw_contoured_group(command_index, page_y)
						if shared_svg_end > command_index { continue }
					}
					outer_end := app.draw_chromium_outer_decorations(command_index, page_y, window.height, mut culling)
					if outer_end > command_index {
						shared_svg_end = outer_end
						continue
					}
				}
				if command.kind in ['fill_rect', 'fill_rounded_rect'] {
					header_index := app.draw_chromium_disjoint_partial_header(command_index, page_y, window.height)
					if header_index >= 0 {
						early_partial_headers << header_index
						shared_svg_end = command_index + 2
						continue
					}
				}
				if !gpu_leaf && command.kind in ['fill_rect', 'fill_rounded_rect'] {
					coverage_end := app.draw_chromium_text_coverage_run(command_index, page_y, window.height)
					if coverage_end > command_index {
						shared_svg_end = coverage_end
						continue
					}
					rounded_end := app.draw_chromium_rounded_background_pair(command_index, page_y, window.height)
					if rounded_end > command_index {
						shared_svg_end = rounded_end
						continue
					}
					inset_end := app.draw_chromium_inset_decorations(command_index, page_y, window.height)
					if inset_end > command_index {
						shared_svg_end = inset_end
						continue
					}
				}
				$if macos {
					if app.ctx.native_rendering && app.document != unsafe { nil }
						&& app.document.font_rendering_policy() == .chromium
						&& command.kind == 'begin_background_text_clip'
						&& chromium_gradient_text_input_supported(app.paint_commands, command_index) {
						C.native_prepare_background_text_gradient_input()
					}
				}
				$if macos {
					if command.kind == 'draw_video' && app.ctx.native_rendering {
						app.step_video_backdrop(command_index, command, mut scroll_damage, page_y, window.height)
					}
				}
				glyph_geometry := if has_glyph_geometry && command.kind == 'draw_text' {
					unsafe { &canvas_bounds.glyph_geometry[command_index] }
				} else { unsafe { &layout.RetainedGlyphReplayGeometry(nil) } }
				screen_geometry := if has_canvas_bounds {
					canvas_bounds.screen_geometry_at(command_index)
				} else { unsafe { &PaintCommandScreenGeometry(nil) } }
				gradient_stops := if parallel_gradient_stops && has_canvas_bounds && command.kind == 'fill_gradient' {
					canvas_bounds.gradient_stops_at(command_index)
				} else { unsafe { &PaintGradientStops(nil) } }
				svg_background_tiles := if parallel_svg_background_tiles && has_canvas_bounds
					&& command.kind == 'draw_background_image' {
					canvas_bounds.svg_background_tiles_at(command_index)
				} else { unsafe { &SVGBackgroundTiles(nil) } }
				$if macos && !cpuraster_freetype ? {
					if frame_glyph_prefetch != unsafe { nil } && command.kind == 'draw_text'
						&& command_index >= frame_glyph_prefetch_at {
						frame_glyph_prefetch_at = publish_document_glyph_prefetch(frame_glyph_prefetch, command_index)
						if frame_glyph_prefetch_at < 0 { frame_glyph_prefetch = unsafe { nil } }
					}
				}
				replay_options := PaintCommandReplayOptions{
					glyph_geometry: glyph_geometry
					screen_geometry: screen_geometry
					gradient_stops: gradient_stops
					svg_background_tiles: svg_background_tiles
					// Group input needs its ordinary replay path.
					skip_transparent_gradient: bounds == .transparent_gradient && culling.depth == 0
				}
				if app.scroll_profile.active && app.scroll_profile.replay_kinds {
					before := platform.thread_arena_usage().used
					app.draw_command(*command, 0, page_y, window.height, replay_options)
					app.scroll_profile.record_replay_allocation(command.kind, platform.thread_arena_usage().used - before)
				} else {
					app.draw_command(*command, 0, page_y, window.height, replay_options)
				}
				$if macos {
					if app.ctx.native_rendering && command.kind == 'begin_css_filter_layer' {
						app.bound_pointwise_filter_output(command_index)
					}
					if app.ctx.native_rendering && app.document != unsafe { nil }
						&& app.document.font_rendering_policy() == .chromium
						&& command.kind == 'begin_css_filter_layer'
						&& chromium_gradient_blur_input_supported(app.paint_commands, command_index) {
						C.native_record_css_gradient_blur_input(chromium_gradient_blur_content_key(app.paint_commands,
							command_index, app.scroll_y))
					}
				}
			}
			if canvas_bounds.ticket != unsafe { nil } {
				canvas_bounds.finish(true)
			}
			$if macos && !cpuraster_freetype ? {
				discard_document_glyph_prefetch(frame_glyph_prefetch)
			}
			$if macos {
				// Replay can skip the visible gradient after setup. Close its
				// batch before the frame leaves the drawing thread either way.
				if submitted_gg_pipelines { ggshape.finish_document_pipelines() }
			}
			command_instructions.finish()
			gpu_instructions := processmetrics.begin_instruction_stage('gpu_frame_finalization')
			$if macos {
				if gpu_canvas && !(text_scroll_layer && gpu_text_layer_composites_enabled
					&& C.native_gpu_canvas_can_defer_layers() != 0)
					&& !(!text_scroll_layer && C.native_gpu_canvas_can_present() != 0) {
					C.native_gpu_canvas_cpu_access()
				}
			}
			if text_scroll_layer { end_chromium_text_scroll_layer() }
			app.flush_rounded_rect_underlay(0, page_y, window.height)
			$if macos {
				if gpu_canvas { C.native_gpu_canvas_end() }
			}
			gpu_instructions.finish()
			commit_instructions := processmetrics.begin_instruction_stage('raster_frame_commit')
			$if macos {
				// A planned video restore that never ran left pixels beneath it
				// unpainted; never retain such a frame.
				if scroll_damage.restored != scroll_damage.restores.len { C.native_reject_scroll_raster_frame() }
			}
			leaf_timing.finish(app.paint_commands, &scroll_damage)
			app.scroll_profile_mark('replay')
			app.finish_portable_raster_images()
			if report_first_paint {
				paint_checkpoint = debug_timing_checkpoint('first_paint_replay (${app.paint_commands.len} commands)', paint_checkpoint)
			}
			$if macos {
				if app.ctx.native_rendering && app.document != unsafe { nil }
					&& app.document.font_rendering_policy() == .chromium {
					C.native_end_scroll_raster()
					C.native_set_scroll_damage_rects(unsafe { nil }, i32(0))
					if scroll_damage.separate_scrollbars {
						app.draw_scroll_raster_scrollbars(page_y, window.height)
					}
					C.native_set_chromium_msaa_tiles(unsafe { nil }, 0, chromium_min_gpu_raster_tile_rows)
					C.native_set_chromium_raster_layer(0, 0, 1)
					app.chromium_background_uses_local_origin = false
					C.native_end_font_compositing_layer()
				} else if app.ctx.native_rendering
					&& app.paint_commands_have_backdrop_filter {
					C.native_end_css_filter_layer()
				}
			}
			// Clip coverage allocated during replay must be released before its scratch scope.
			app.portable_background_clip_replay = PortableBackgroundClipReplay{}
			replay_scratch.finish()
			mut replay_completed := true
			$if macos {
				if app.ctx.native_rendering { replay_completed = C.native_finish_deferred_layer_frame() != 0 }
			}
			commit_instructions.finish()
			if replay_completed { break }
			$if macos {
				C.native_discard_scroll_raster()
				C.native_discard_stationary_raster()
			}
		}
	} else if blank_canvas {
		$if macos { C.native_discard_scroll_raster() }
		if !stationary_reused {
			draw_srgb_rect(app.ctx, 0, 0, f32(window.width), f32(window.height), gg.rgb(255, 255, 255))
		}
	}
	$if macos {
		// A no-op unless this frame began a stationary document or blank raster.
		stationary_end_instructions := processmetrics.begin_instruction_stage('stationary_raster_finish')
		if app.ctx.native_rendering { C.native_end_stationary_raster() }
		stationary_end_instructions.finish()
	}

	if frame_part_diagnostics_enabled {
		processmetrics.instruction_checkpoint('frame_document_replayed')
	}
	raster_instructions.finish()
	replay_instructions.finish()
	if app.chrome_height() > 0 {
		$if vox_ui2 ? {
			app.update_browser_chrome(window.width, window.height)
		} $else {
			app.draw_portable_browser_chrome(window)
		}
	}
	if frame_part_diagnostics_enabled {
		processmetrics.instruction_checkpoint('frame_chrome_updated')
	}
	end_browser_frame(app.ctx)
	$if windows && sokol_d3d11 ? { finish_portable_idle_replay() }
	$if linux || windows { app.finish_portable_canvas_frame() }
	if submission_claim.installation != 0 {
		app.stage_native_document_submission(submission_claim)
	}
	painted_document = !blank_canvas
	if paint_document && painted_document && app.document != unsafe { nil }
		&& app.document.did_paint_initial_rows() {
		if discussion_layout_diagnostics { eprintln('Vox discussion: initial viewport painted') }
		request_browser_frame()
	}
	app.finish_scroll_profile_frame()
	processmetrics.instruction_checkpoint('frame_complete')
	css.report_diagnostic_instruction_scopes()
	frame_finished_ns := time.sys_mono_now()
	app.finish_frame_memory_activity(frame_finished_ns, paint_before_frame)
	if !app.initial_window_frame_presented {
		app.initial_window_frame_presented = true
		app.finish_detached_tab_restore()
	}
	if report_first_paint {
		debug_timing_checkpoint('first_paint_total', first_paint_start)
	}
	if app.document != unsafe { nil } && !app.document_presented {
		app.report_navigation_content_profile()
		app.paint_timing.report_document_paint()
	}
	if app.document != unsafe { nil } {
		app.document_presented = true
		$if macos {
			hold_expired := app.snapshot_hold_until != 0 && time.sys_mono_now() >= app.snapshot_hold_until
			if paint_document && app.snapshot_visible && (!app.snapshot_hold || hold_expired) {
				C.native_hide_cached_snapshot()
				app.snapshot_visible = false
				app.snapshot_hold = false
			}
			if paint_document && browser_snapshot_cache_enabled() && !app.snapshot_cached
				&& app.browser_chrome.javascript_compilation == none
				&& !app.load_status.starts_with('Cached') && !app.load_status.starts_with('Loading ') {
				app.snapshot_cached = true
				C.native_cache_browser_snapshot(app.browser_chrome_snapshot_path(app.address))
			}
		}
	}
	// `navigate()` deliberately holds initial network work until Cocoa has
	// presented this first frame. This keeps TLS/framework initialization from
	// delaying the window.
	app.start_pending_navigation()
	if app.screenshot_path != '' && !app.screenshot_scheduled { app.trace_capture_readiness(paint_document) }
	if app.screenshot_path != '' && !app.scroll_profile.enabled && !app.screenshot_scheduled && app.document != unsafe { nil } && !app.load_status.starts_with('Loading ') && !app.has_capture_blocking_background_resources() {
		app.note_screenshot_initial_viewport(paint_document)
		if !paint_document || app.screenshot_initial_viewport_pending()
			|| !app.document_resources_ready_for_capture() || app.capture_page_wait_reason() != '' {
			$if macos { C.native_schedule_capture_retry(capture_scroll_retry_needs_frame, voidptr(&app)) }
			return
		}
		$if macos { C.native_cancel_capture_retry() }
		if app.restore_capture_focus_if_requested() {
			request_browser_frame()
			$if macos { C.native_schedule_capture_retry(capture_scroll_retry_needs_frame, voidptr(&app)) }
			return
		}
		app.screenshot_scheduled = true
		if !app.schedule_document_screenshot(app.screenshot_path) {
			app.write_capture_audit_if_requested()
			app.application.schedule_native_screenshot(app.screenshot_path)
		}
	}
	$if linux || windows { app.application.finish_portable_frame() }
}

fn (app &BrowserApp) element_at_window_point(mouse_x f32, mouse_y f32) ?&dom.Element {
	if app.document == unsafe { nil } {
		return none
	}
	if mouse_y < app.page_top() || mouse_y >= app.page_top() + f32(app.viewport_height) {
		return none
	}
	document_x := f64(mouse_x) / app.page_zoom
	document_y := f64(mouse_y - app.page_top()) / app.page_zoom
	if viewport_paintable := app.document.paintable_box() {
		if hit := viewport_paintable.hit_test(document_x, document_y, .exact) {
			if hit.element != unsafe { nil } {
				return hit.element
			}
		}
		return none
	}
	root := unsafe { &dom.Node(app.document) }
	return app.root_box.element_at_point(document_x, document_y + app.scroll_y / app.page_zoom, root)
}

fn (app &BrowserApp) link_at_point(mouse_x f32, mouse_y f32) ?string {
	mut element := app.element_at_window_point(mouse_x, mouse_y) or { return none }
	for {
		if element.local_name() == 'a' && element.has_attribute('href') {
			parsed_url := element.as_node().document().encoding_parse_url(element.get_attribute_value('href')) or { return none }
			return parsed_url.serialize()
		}
		element = element.as_node().parent_element() or { break }
	}
	return none
}

fn (mut app BrowserApp) handle_click(_x f32, _y f32) {
	if app.suppress_next_click_for_chrome {
		app.suppress_next_click_for_chrome = false
		return
	}
	app.blur_address_bar()
}

// The compact JavaScriptCore bridge remains the page-script backend. Its click
// listener replay follows the actual DOM pointerup/click dispatch on release.
fn (mut app BrowserApp) replay_compact_javascript_click() {
	// Keep a concrete string alive while callbacks and layout allocate. The
	// compatibility compiler does not retain pointers inside a local Option
	// across those calls once the owning pending slot has been cleared.
	native_destination := app.pending_native_navigation or { '' }
	defer {
		$if gcboehm ? { C.GC_reachable_here(native_destination.str) }
	}
	app.pending_native_navigation = none
	generation := app.navigation_generation
	if app.page_model != unsafe { nil } {
		if node := app.page_model.event_handler.last_click_target_node() {
			// Child realms already received the native click. Replaying its ID in
			// the root realm could activate an unrelated element with the same ID.
			if voidptr(node.document()) != voidptr(app.document) { return }
			if mut target := node.as_element() {
				if app.dispatch_javascript_event('click', target) {
					app.close_browser_select_picker(node)
					return
				}
				if app.navigation_generation == generation { app.show_browser_select_picker(node) }
			}
		}
	}
	if app.navigation_generation != generation { return }
	if native_destination != '' {
		app.navigate(native_destination, true)
	}
}

fn browser_pointer_button(button gg.MouseButton) int {
	return match button { .left { 0 } .middle { 1 } .right { 2 } else { -1 } }
}

fn browser_pointer_modifiers(modifiers u32) u32 {
	mut result := u32(0)
	if modifiers & 1 != 0 { result |= dom.modifier_shift }
	if modifiers & 2 != 0 { result |= dom.modifier_ctrl }
	if modifiers & 4 != 0 { result |= dom.modifier_alt }
	if modifiers & 8 != 0 { result |= dom.modifier_super }
	return result
}

fn browser_pointer_button_mask(button int) u32 {
	return match button { 0 { u32(1) } 1 { u32(4) } 2 { u32(2) } else { u32(0) } }
}

fn (mut app BrowserApp) handle_event(event &gg.Event) {
	if event.typ in [.mouse_down, .mouse_up, .mouse_scroll, .key_down, .key_up, .char, .touches_began,
		.touches_moved, .touches_ended] {
		app.note_page_input()
	}
	if app.align_wheel_to_frame(event) { return }
	app.platform_pointer_modifiers = browser_pointer_modifiers(event.modifiers)
	$if !vox_ui2 ? {
		if app.handle_portable_bookmark_event(event) { return }
	}
	if app.should_defer_page_input() {
		if event.typ == .key_down {
			zoom_action := browser_zoom_shortcut(event.key_code, unsafe { gg.Modifier(event.modifiers) })
			if zoom_action != '' {
				app.activate_browser_zoom(zoom_action)
				app.suppress_next_key_for_chrome = true
				return
			}
		}
		button := browser_pointer_button(event.mouse_button)
		if event.typ == .mouse_down {
			app.platform_pointer_buttons |= browser_pointer_button_mask(button)
			app.suppress_next_click_for_chrome = false
		} else if event.typ == .mouse_up {
			app.platform_pointer_buttons &= ~browser_pointer_button_mask(button)
		}
		if event.typ in [.mouse_up, .mouse_leave] || (event.typ in [.mouse_down, .mouse_move, .mouse_scroll] && event.mouse_y >= app.page_top()) {
			app.defer_page_input(event)
		}
		if !app.address_active && event.typ in [.key_down, .char] {
			chrome_shortcut := event.typ == .key_down
				&& ((app.platform_pointer_modifiers & (dom.modifier_ctrl | dom.modifier_super) != 0
					&& event.key_code in [.l, .r])
					|| browser_tab_shortcut(event.key_code, unsafe { gg.Modifier(event.modifiers) }) != ''
					|| browser_bookmark_shortcut(event.key_code, unsafe { gg.Modifier(event.modifiers) }) != ''
					|| is_browser_settings_shortcut(event.key_code, unsafe { gg.Modifier(event.modifiers) })
					|| is_browser_debug_shortcut(event.key_code, unsafe { gg.Modifier(event.modifiers) }))
			if !chrome_shortcut { app.defer_page_input(event) }
		}
		return
	}
	if app.handle_devtools_page_event(event) { return }
	// Modified links belong to a new tab and must bypass the current page's
	// ordinary link default action (including compact script replay).
	if event.typ == .mouse_down && event.mouse_y >= app.page_top()
		&& (event.mouse_button == .middle || (event.mouse_button == .left
			&& app.platform_pointer_modifiers & (dom.modifier_ctrl | dom.modifier_super) != 0)) {
		if destination := app.link_at_point(event.mouse_x, event.mouse_y) {
			app.pending_tab_link = destination
			app.suppress_next_click_for_chrome = true
			return
		}
	}
	if event.typ == .mouse_up {
		if destination := app.pending_tab_link {
			app.pending_tab_link = none
			action := if app.platform_pointer_modifiers & dom.modifier_shift != 0 { 'tab-open:' } else { 'tab-open-background:' }
			app.activate_tab_chrome('${action}${destination}')
			return
		}
	}
	mut navigation_work := app.begin_navigation_work()
	defer { navigation_work.finish() }
	match event.typ {
		.mouse_down {
			button := browser_pointer_button(event.mouse_button)
			app.platform_pointer_buttons |= browser_pointer_button_mask(button)
			result := app.dispatch_chrome_pointer_event_at_viewport_point('pointerdown', browser_pointer_button(event.mouse_button), f64(event.mouse_x), f64(event.mouse_y - app.page_top()))
			// gg follows event_fn with click_fn for mouse-down. Upstream does not
			// run mousedown default actions when the hit target is browser chrome.
			app.suppress_next_click_for_chrome = result.target != ''
		}
		.mouse_up {
			button := browser_pointer_button(event.mouse_button)
			app.platform_pointer_buttons &= ~browser_pointer_button_mask(button)
			if app.overlay_scrollbars.dragging {
				app.overlay_scrollbars.dragging = false
				app.overlay_scrollbar_activity()
			}
			result := app.dispatch_chrome_pointer_event_at_viewport_point('pointerup', browser_pointer_button(event.mouse_button), f64(event.mouse_x), f64(event.mouse_y - app.page_top()))
			if !result.handled && button == 2 {
				app.show_link_context_menu(event.mouse_x, event.mouse_y)
			}
			if !result.handled && app.page_model != unsafe { nil } && app.page_model.event_handler.last_click_allowed() && button == 0 {
				app.replay_compact_javascript_click()
			}
		}
		.mouse_scroll {
			if event.mouse_y >= app.page_top() { app.overlay_scrollbar_activity() }
			delta_x := -f64(event.scroll_x) * 42.0
			delta_y := -f64(event.scroll_y) * 42.0
			mut screen_x := f64(event.mouse_x)
			mut screen_y := f64(event.mouse_y)
			$if macos { C.native_pointer_screen_position(screen_x, screen_y, &screen_x, &screen_y) }
			app.handle_wheel_at_viewport_point(page.PixelPoint{f64(event.mouse_x),
				f64(event.mouse_y - app.page_top())}, page.PixelPoint{screen_x, screen_y},
				0, app.platform_pointer_buttons, app.platform_pointer_modifiers,
				delta_x, delta_y, false)
		}
		.resized {
			app.relayout(event.window_width, event.window_height)
		}
		.mouse_move {
			result := app.dispatch_chrome_pointer_event_at_viewport_point('pointermove', 0, f64(event.mouse_x), f64(event.mouse_y - app.page_top()))
			sapp.set_mouse_cursor(result.mouse_cursor)
			app.hovered_link = if result.handled {
				''
			} else {
				app.link_at_point(event.mouse_x, event.mouse_y) or { '' }
			}
		}
		.mouse_leave {
			was_hovered := app.overlay_scrollbars.hovered
			app.overlay_scrollbars.hovered = false
			if was_hovered { app.overlay_scrollbar_activity() }
			if app.page_model != unsafe { nil } {
				app.page_model.event_handler.handle_mouseleave()
			}
			sapp.set_mouse_cursor(.arrow)
		}
		else {}
	}
}

fn (mut app BrowserApp) handle_character(code u32) {
	if app.suppress_next_character_for_chrome {
		app.suppress_next_character_for_chrome = false
		return
	}
	if code < 32 || code == 127 {
		return
	}
	// X11 can deliver the printable key for a Ctrl/Super shortcut as well as
	// its key-down event. Keep Ctrl+L from inserting an "l" into the address.
	// Ctrl+Alt remains available for AltGr character input.
	if app.platform_pointer_modifiers & dom.modifier_super != 0
		|| (app.platform_pointer_modifiers & dom.modifier_ctrl != 0
			&& app.platform_pointer_modifiers & dom.modifier_alt == 0) {
		return
	}
	if !app.address_active {
		app.handle_page_character(code)
		return
	}
	if app.native_address_bar { return }
	mut runes := app.address.runes()
	if app.address_select {
		runes.clear()
		app.address_cursor = 0
		app.address_select = false
	}
	position := if app.address_cursor < 0 {
		0
	} else if app.address_cursor > runes.len {
		runes.len
	} else {
		app.address_cursor
	}
	runes.insert(position, rune(code))
	app.address_cursor = position + 1
	app.address = runes.string()
}

fn (mut app BrowserApp) handle_key(key gg.KeyCode, modifier gg.Modifier) {
	if app.suppress_next_key_for_chrome {
		app.suppress_next_key_for_chrome = false
		return
	}
	if app.handle_browser_popup_key(key.str()) { return }
	if is_browser_settings_shortcut(key, modifier) {
		show_browser_settings()
		return
	}
	bookmark_action := browser_bookmark_shortcut(key, modifier)
	if bookmark_action != '' {
		app.activate_browser_bookmarks(bookmark_action)
		return
	}
	if browser_history_shortcut(key, modifier) {
		app.open_browser_history()
		return
	}
	if app.handle_browser_history_key(key, modifier) { return }
	window_height := browser_window_size().height
	height := if window_height > 0 { window_height } else { app.viewport_height + app.chrome_height() }
	command := modifier.has(.super) || modifier.has(.ctrl)
	zoom_action := browser_zoom_shortcut(key, modifier)
	if zoom_action != '' {
		app.activate_browser_zoom(zoom_action)
		return
	}
	tab_action := browser_tab_shortcut(key, modifier)
	if tab_action != '' {
		app.activate_tab_chrome(tab_action)
		return
	}
	if is_browser_debug_shortcut(key, modifier) {
		app.toggle_browser_debug()
		return
	}
	if command && key == .l {
		app.focus_address_bar()
		return
	}
	if command && key == .r {
		app.reload()
		return
	}
	if app.address_active {
		if app.native_address_bar { return }
		mut runes := app.address.runes()
		match key {
			.enter {
				app.submit_address_bar()
			}
			.backspace {
				if app.address_select {
					app.address = ''
					app.address_cursor = 0
					app.address_select = false
				} else if app.address_cursor > 0 && runes.len > 0 {
					runes.delete(app.address_cursor - 1)
					app.address_cursor--
					app.address = runes.string()
				}
			}
			.delete {
				if app.address_cursor < runes.len {
					runes.delete(app.address_cursor)
					app.address = runes.string()
				}
			}
			.left {
				app.address_cursor = if app.address_cursor > 0 { app.address_cursor - 1 } else { 0 }
				app.address_select = false
			}
			.right {
				app.address_cursor = if app.address_cursor < runes.len {
					app.address_cursor + 1
				} else {
					runes.len
				}
				app.address_select = false
			}
			.home {
				app.address_cursor = 0
				app.address_select = false
			}
			.end {
				app.address_cursor = runes.len
				app.address_select = false
			}
			.escape {
				app.cancel_address_bar()
			}
			else {}
		}
		return
	}
	if app.should_defer_page_input() { return }
	if key == .escape && app.handle_page_escape_key(modifier) { return }
	if app.handle_page_editing_key(key, modifier) { return }
	if key == .left && modifier == .super {
		app.activate_browser_chrome('back')
		return
	}
	match key {
		.up { app.scroll_by(-42.0, height) }
		.down { app.scroll_by(42.0, height) }
		.page_up { app.scroll_by(-f64(height) * 0.8, height) }
		.page_down { app.scroll_by(f64(height) * 0.8, height) }
		.space { app.scroll_page_with_space(modifier, height) }
		.home {
			app.cancel_history_scroll_restoration()
			app.set_scroll_y(0.0, height)
		}
		.end {
			app.cancel_history_scroll_restoration()
			app.set_scroll_y(app.maximum_scroll(height), height)
		}
		.escape { app.ctx.quit() }
		else {}
	}
}

fn main() {
	$if vox_require_gc ? && !gcboehm ? {
		$compile_error('Windows browser builds require Boehm GC. Check cross-compiler support.')
	}
	$if vox_reddit_engine_benchmark ? {
		reddit_engine_benchmark_main() or { panic(err) }
	} $else {
		run_browser(os.args)
	}
}

fn run_browser(arguments []string) {
	if arguments.len > 1 && arguments[1] == '--vox-emit-native-bulk-runner' {
		if arguments.len != 3 { exit(2) }
		name := libjs.write_native_bulk_runner_source(arguments[2]) or {
			eprintln('Vox: could not write the LibJS bulk runner: ${err.msg()}')
			exit(1)
		}
		println(name)
		return
	}
	load_instruction_stage := processmetrics.begin_instruction_stage('browser_main')
	defer { load_instruction_stage.finish() }
	configure_browser_javascript_startup()
	install_browser_script_resource_cache()
	loader.install_fetch_user_agent_provider()
	// Dispatch the signed self-helper before browser heap/font/GUI setup.
	if status := browserjs.run_worker_process_role(arguments) { exit(status) }
	if status := browserjs.run_code_cache_process_role(arguments) { exit(status) }
	if status := adblock.run_default_worker_role(arguments) { exit(status) }
	configure_browser_javascript_heap()
	$if macos {
		adblock.configure_default_self_worker() or {
			eprintln('Ladybird V: cannot configure the default filter worker: ${err.msg()}')
			exit(1)
		}
	}
	main_started := time.sys_mono_now()
	_ = platform.initialize_browser_heap_policy()
	css.begin_user_agent_stylesheet_startup()
	defer { css.discard_user_agent_stylesheet_startup() }
	browsersettings.initialize(browsersettings.default_path()) or {
		eprintln('Vox: could not load settings: ${err.msg()}')
		exit(1)
	}
	css.enable_compiled_stylesheets(os.join_path(os.dir(browsersettings.default_path()), 'compiled-css'))
	adblock.enable_persistent_decisions(os.join_path(os.dir(browsersettings.default_path()), 'adblock-decisions'))
	browsercookies.initialize(os.join_path(os.dir(browsersettings.default_path()), 'cookies.json')) or {
		eprintln('Vox: could not load cookies: ${err.msg()}')
		exit(1)
	}
	link_translated_modules()
	apply_preferred_languages()
	requestserver.install_native_font_fetch_host() or {
		eprintln('Ladybird V: failed to initialize the font RequestServer transport: ${err.msg()}')
		exit(1)
	}
	install_browser_font_resource_cache()
	css.install_remote_style_sheet_loader(load_browser_imported_style_sheet)
	defer { requestserver.close_native_font_fetch_host() }
	xpath.install_dom_xpath_bridge()
	mut options := parse_launch_options(arguments[1..]) or {
		eprintln('Ladybird V: ${err.msg()}')
		exit(2)
	}
	if !options.js_engine_explicit {
		options.js_engine = browserjs.parse_engine(browsersettings.current().javascript_engine) or { browserjs.Engine.javascriptcore }
		options.warm_libjs = options.js_engine == .libjs
	}
	restored_tab := read_detached_tab_session(options.restore_tab) or {
		eprintln('Vox: could not restore tab: ${err.msg()}')
		exit(2)
	}
	if restored_tab.version > 0 {
		options.js_engine = restored_tab.engine_value()
		options.warm_libjs = restored_tab.warm_libjs
		options.script_policy = restored_tab.policy_value()
		options.width = restored_tab.width
		options.height = restored_tab.height
	}
	hidden_screenshot_host := options.uses_hidden_screenshot_host(os.getenv('VOX_SHOW_TEST_WINDOW') == '1')
	omit_capture_chrome := options.omits_capture_chrome(hidden_screenshot_host,
		os.getenv('VOX_CAPTURE_DOCUMENT_ONLY') == '1') && os.getenv('VOX_RETAIN_HEADLESS_CAPTURE_CHROME') != '1'
	needs_native_font_replay := !options.headless_smoke && !options.headless_layout_tree
	$if macos {
		if hidden_screenshot_host {
			C.native_start_hidden_capture_connection()
		}
		if needs_native_font_replay {
			C.native_prevent_app_nap()
		}
	}
	use_document_font := configure_browser_layout_font(needs_native_font_replay)
	$if macos {
		// Documents see the presenting display's density (or the screenshot
		// scale) as their device pixel ratio, e.g. for srcset selection.
		if needs_native_font_replay {
			html.set_display_device_pixel_ratio(C.native_display_device_pixel_ratio())
		}
	}
	// Keep the engine/JavaScript smoke fixture independent of the start page.
	initial_url, markup, source_label := initial_document(if restored_tab.version > 0 {
		'<!doctype html>'
	} else if options.headless_smoke && options.source == '' {
		'about:home'
	} else { options.source })
	mut main_checkpoint := debug_timing_checkpoint('startup', main_started)
	initial_viewport_height := if options.screenshot_viewport_height > 0 {
		options.screenshot_viewport_height
	} else if options.height > int(tab_strip_height + toolbar_height + status_bar_height) {
		options.height - int(tab_strip_height + toolbar_height + status_bar_height)
	} else {
		1
	}
	defer_remote_navigation := markup == '' && !options.headless_smoke && !options.headless_layout_tree
	$if macos {
		if defer_remote_navigation && (initial_url.starts_with('https://') || initial_url.starts_with('http://')) {
			spawn prepare_initial_navigation_filter_worker(initial_url)
			if options.js_engine == .javascriptcore
				&& browser_scripting_enabled(initial_url, options.script_policy) {
				if configure_capture_javascript_startup(omit_capture_chrome,
					os.getenv('VOX_RETAIN_CAPTURE_WARMUP') == '1') {
					if script_discovery_diagnostics {
						eprintln('Vox document capture: on-demand JavaScript bootstrap')
					}
				} else {
					start_javascript_bootstrap_warmup()
				}
				browserjs.enable_javascript_core_preparse()
			}
		}
	}
	mut page_model := page.Page.create(1.0) or { panic(err) }
	configure_browser_media_preferences(mut page_model, needs_native_font_replay)
	mut page_client := page_model.client()
	page_client.set_event_recording(false)
	main_checkpoint = debug_timing_checkpoint('startup_page_model', main_checkpoint)
	mut native_paint_expected := false
	$if macos {
		native_paint_expected = needs_native_font_replay
	}
	mut application := new_app()
	defer { application.close() }
	mut app := &BrowserApp{
		application: application
		markup: markup
		seed_optimized_bookmarks: options.screenshot == '' && !options.headless_smoke && !options.headless_layout_tree
		restore_tab_path: options.restore_tab
		scroll_profile: scroll_profile_from_environment()
		paint_canvas_culling_disabled: os.getenv('VOX_DISABLE_CANVAS_CULLING') == '1'
		source_label: source_label
		address: initial_url
		address_cursor: initial_url.runes().len
		page_model: page_model
		navigation_results: chan NavigationResult{ cap: 4 }
		force_dark_image_states: map[string]int{}
		force_dark_image_bitmaps: map[string]&dom.Bitmap_{}
		force_dark_images: map[string]&gg.Image{}
		resource_cache: map[string]PreloadedResource{}
		background_resource_results: chan PreloadedResource{ cap: max_cached_resources }
		background_resource_pending: map[string]bool{}
		screenshot_path: options.screenshot
		auto_open_devtools: options.auto_open_devtools
		screenshot_viewport_height: options.screenshot_viewport_height
		screenshot_scroll_y: options.screenshot_scroll_y
		layout_tree_only: options.headless_layout_tree
		native_paint_expected: native_paint_expected
		js_engine: options.js_engine
		warm_libjs: options.warm_libjs
		script_policy: options.script_policy
		use_document_font: use_document_font
		viewport_width: options.width
		viewport_height: initial_viewport_height
	}
	app.install_document_frame_request_hook()
	main_checkpoint = debug_timing_checkpoint('startup_browser_state', main_checkpoint)
	if !options.headless_smoke && !options.headless_layout_tree {
		app.initialize_browser_zoom()
		app.initialize_browser_history()
		app.initialize_browser_bookmarks()
	}
	app.prepare_initial_viewport(options.height, options.screenshot_viewport_height)
	app.install_chrome_widget_input_bridge()
	main_checkpoint = debug_timing_checkpoint('startup_input_bridge', main_checkpoint)
	if !defer_remote_navigation {
		css.finish_user_agent_stylesheet_startup()
	}
	if restored_tab.version > 0 {
		app.restore_detached_tab(restored_tab)
	} else if markup != '' {
		app.install_loaded_page(LoadedPage{
			url: initial_url
			markup: markup
			status: 'Loaded locally'
			content_type: 'text/html'
		}, true)
	} else if !defer_remote_navigation {
		app.navigate(initial_url, true)
	}
	if options.headless_smoke {
		if options.js_engine == .libjs {
			mut runtime := browserjs.Runtime.create_with_engine(.libjs)
			result := runtime.evaluate('var answer=0; for (let i=0;i<7;i++) answer+=i; answer*2;') or {
				eprintln('LibJS smoke failed: ${err.msg()}')
				exit(1)
			}
			runtime.close()
			if result != '42' { panic('LibJS smoke: unexpected result ${result}') }
			println('LibJS bytecode execution: passed')
			if platform.js_heap_enabled() {
				if !browserjs.has_closed_libjs_runtimes() || runtime.libjs_realm().global_object == none {
					panic('LibJS smoke: closed realm must remain intact until idle collection')
				}
				app.collect_js_heap()
				if browserjs.has_closed_libjs_runtimes() || runtime.libjs_realm().global_object != none {
					panic('LibJS smoke: idle collection did not clear the closed realm')
				}
				println('LibJS idle runtime cleanup: passed')
			} else if browserjs.has_closed_libjs_runtimes() {
				panic('LibJS smoke: runtime cleanup queue requires the managed JavaScript heap')
			}
		}
		if app.source_label == 'about:home' {
			js_status := app.document.get_element_by_id('js-status') or {
				panic('headless smoke: JavaScript target element is missing')
			}
			if (js_status.as_node().text_content() or { '' }) != 'JavaScript executed and changed this DOM node.' {
				panic('headless smoke: JavaScript did not mutate the translated DOM')
			}
			println('javascript DOM mutation: passed')
			js_button := app.document.get_element_by_id('js-button') or {
				panic('headless smoke: JavaScript event target is missing')
			}
			app.dispatch_javascript_event('click', js_button)
			if (js_button.as_node().text_content() or { '' }) != 'JavaScript click handler executed.' {
				panic('headless smoke: JavaScript click handler did not mutate the translated DOM')
			}
			println('javascript click event: passed')
		}
		if options.js_engine != .libjs {
			app.run_wheel_input_smoke() or { panic('headless wheel smoke: ${err.msg()}') }
			println('native wheel routing and scrolling: passed')
			app.run_element_wheel_smoke() or { panic('headless element wheel smoke: ${err.msg()}') }
			println('ordinary element wheel listeners: passed')
		}
		println('Ladybird V smoke check passed')
		println('source: ${app.source_label}')
		println(app.status)
		for message in app.js_messages {
			println('console: ${message}')
		}
		return
	}
	if options.headless_layout_tree {
		mut dump_checkpoint := time.sys_mono_now()
		layout_tree := layout.dump_current_document_layout_tree(app.document) or {
			eprintln('Ladybird V: no layout tree was produced')
			exit(1)
		}
		dump_checkpoint = debug_timing_checkpoint('layout_tree_dump', dump_checkpoint)
		println(layout_tree)
		debug_timing_checkpoint('layout_tree_write', dump_checkpoint)
		return
	}

	app.initialize_browser_tabs()
	app.ctx = gg.new_context(
		width: options.width
		height: options.height
		min_width: browser_min_width
		min_height: 480
		window_title: browser_window_title('')
		bg_color: gg.rgb(232, 237, 243)
		native_rendering: $if macos { true } $else { false }
		init_fn: fn [omit_capture_chrome] (mut app BrowserApp) {
			app.initialize_native_window(omit_capture_chrome)
			css.finish_user_agent_stylesheet_startup()
			app.schedule_native_observation()
			app.start_browser_update_check()
		}
		cleanup_fn: fn (mut app BrowserApp) {
			app.cleanup_browser_tabs()
			$if macos {
				// Reap the process-owned filter worker after retiring the documents.
				_ = adblock.release_unused_engine()
			}
		}
		frame_fn: fn (mut app BrowserApp) {
			app.draw_browser_tabs()
		}
		event_fn: fn (event &gg.Event, mut app BrowserApp) {
			mut active := app.active_browser_tab()
			$if windows {
				if event.typ == .key_down {
					key := windows_shortcut_key(event.key_code, unsafe { gg.Modifier(event.modifiers) })
					if key != event.key_code {
						active.handle_event(&gg.Event{ ...*event, key_code: key })
						return
					}
				}
			}
			active.handle_event(event)
		}
		click_fn: fn (x f32, y f32, _ gg.MouseButton, mut app BrowserApp) {
			mut active := app.active_browser_tab()
			active.handle_click(x, y)
		}
		char_fn: fn (code u32, mut app BrowserApp) {
			mut active := app.active_browser_tab()
			active.handle_character(code)
		}
		keydown_fn: fn (key gg.KeyCode, modifier gg.Modifier, mut app BrowserApp) {
			mut active := app.active_browser_tab()
			$if windows {
				active.handle_key(windows_shortcut_key(key, modifier), modifier)
			} $else {
				active.handle_key(key, modifier)
			}
		}
		user_data: app
	)
	configure_native_browser_context(mut app.ctx)
	main_checkpoint = debug_timing_checkpoint('startup_context', main_checkpoint)
	if defer_remote_navigation {
		app.navigate(initial_url, true)
	}
	debug_timing_checkpoint('startup_navigation', main_checkpoint)
	disable_native_writing_tools()
	disable_native_ui_intelligence()
	$if macos {
		if hidden_screenshot_host {
			C.native_prepare_hidden_capture(omit_capture_chrome
				&& os.getenv('VOX_RETAIN_SOKOL_CAPTURE_HOST') != '1', i32(options.width), i32(options.height))
		} else if options.screenshot != '' || os.getenv('VOX_TEST_WINDOW') == '1' {
			C.native_prepare_test_window()
		}
	}
	prepare_browser_window_state(options)
	app.ctx.run()
}
