module main

import layout
import painting

fn translated_edge_test_radii() layout.BoxRadii {
	radius := layout.CornerRadius{3.2, 3.2}
	return layout.BoxRadii{radius, radius, radius, radius}
}

fn test_translated_background_preserves_shared_svg_arcs_and_only_extends_fractional_edges() {
	m := [f64(1), 0, 0, 1, 0, 0.5]!
	path := layout.compatibility_rounded_clip_path(painting.Rect{10, 20, 40, 40}, translated_edge_test_radii())
	original := path.clone()
	clip := layout.PaintClip{ is_path: true, path_data: path, transform: m }
	fill := layout.PaintCommand{
		kind:             'fill_rect'
		antialiased_rect: true
		x:                10
		y:                20
		width:            40
		height:           40
		transform:        m
	}
	image := layout.PaintCommand{
		...fill
		kind:       'draw_background_image'
		image_data: &layout.PaintImageData{
			image_clip_x:      10
			image_clip_y:      20
			image_clip_width:  40
			image_clip_height: 40
		}
	}
	assert chromium_translated_background_box(&image)
	assert !chromium_translated_background_box(&layout.PaintCommand{ ...image, width: 39 })
	assert !chromium_translated_background_box(&layout.PaintCommand{
		...image
		transform: [
			f64(1),
			0,
			0,
			1,
			0,
			1,
		]!
	})
	stride := layout.compatibility_clip_path_segment_stride
	for command in [fill, image] {
		adjusted := chromium_background_edge_clip(&command, clip, 0).path_data
		assert adjusted.len == 14 * stride
		assert adjusted[stride + 2] == 19.5 && adjusted[2 * stride + 2] == 19.5
		assert adjusted[7 * stride + 2] == 60.5 && adjusted[8 * stride + 2] == 60.5
		for i, j in [4, 6, 10, 12] {
			k := (i + 1) * 2
			assert adjusted[j * stride..(j + 1) * stride] == original[k * stride..(k + 1) * stride]
		}
		assert clip.path_data == original
	}
	mut inset := path.clone()
	inset[stride + 2] += 0.25
	for other in [
		layout.PaintClip{ ...clip, path_data: inset },
		layout.PaintClip{ ...clip, is_svg_mask: true },
		layout.PaintClip{ ...clip, transform: [f64(1), 0, 0, 1, 0, 0.25]! },
		layout.PaintClip{ ...clip, transform: [f64(2), 0, 0, 2, 0, 0.5]! },
	] {
		assert chromium_background_edge_clip(&fill, other, 0).path_data == other.path_data
	}
}

fn test_nested_overflow_keeps_the_inset_edge_and_applies_the_shared_edge_once() {
	m := [f64(1), 0, 0, 1, 0, -0.5]!
	outer := layout.PaintClip{
		rect:         layout.LayoutRect{10, 10, 40, 50}
		corner_radii: translated_edge_test_radii()
		transform:    m
	}
	inner := layout.PaintClip{ rect: layout.LayoutRect{10, 20, 40, 40}, transform: m }
	command := layout.PaintCommand{
		kind:             'fill_rect'
		antialiased_rect: true
		x:                10
		y:                20
		width:            40
		height:           40
		transform:        m
		clip_list:        &layout.PaintClipList{ items: [outer, inner] }
	}
	adjusted := chromium_background_edge_clip(&command, outer, 0)
	stride := layout.compatibility_clip_path_segment_stride
	assert adjusted.is_path && adjusted.path_data.len == 12 * stride
	assert adjusted.path_data[stride + 2] == 10
	assert adjusted.path_data[5 * stride + 2] == 60.5
	assert chromium_background_edge_clip(&command, inner, 1).rect == layout.LayoutRect{10, 20, 40, 40.5}
	for other in [
		layout.PaintClip{ ...inner, rect: layout.LayoutRect{10, 20, 40, 39.5} },
		layout.PaintClip{ ...inner, rect: layout.LayoutRect{10, 20, 0, 40} },
		layout.PaintClip{ ...inner, transform: [f64(1), 0, 0, 1, 0, 0.5]! },
	] {
		assert chromium_background_edge_clip(&command, other, 1).rect == other.rect
	}
}

fn test_only_scaled_image_pairs_with_a_shared_translated_clip_composite_together() {
	$if macos {
		clip := layout.PaintClip{
			rect:      layout.LayoutRect{0, 0, 40, 20}
			transform: [f64(1), 0, 0, 1, 3, 1.5]!
		}
		fill := layout.PaintCommand{
			kind:        'fill_rect'
			width:       40
			height:      20
			color:       '#000'
			has_clip:    true
			clip_width:  40
			clip_height: 20
			clip_list:   &layout.PaintClipList{ items: [clip, clip] }
			transform:   [f64(1.1), 0, 0, 1.1, 1, 0.5]!
		}
		image := layout.PaintCommand{
			...fill
			kind:      'draw_replaced_image'
			x:         10
			y:         10
			transform: [f64(1.1), 0, 0, 1.1, -10, -10.5]!
		}
		assert chromium_clipped_image_pair([fill, image], [1, 1], 0)
		assert !chromium_clipped_image_pair([fill, image], [1, 2], 0)
		assert !chromium_clipped_image_pair([fill, image], [1, 1], 1)
		for other in [
			layout.PaintCommand{ ...image, x: 10.25 },
			layout.PaintCommand{ ...image, opacity: 0.5 },
			layout.PaintCommand{ ...image, has_clip: false },
			layout.PaintCommand{
				...image
				clip_list: &layout.PaintClipList{
					items: [
						clip,
						layout.PaintClip{ ...clip, is_path: true },
					]
				}
			},
			layout.PaintCommand{
				...image
				clip_list: &layout.PaintClipList{
					items: [
						clip,
						layout.PaintClip{ ...clip, rect: layout.LayoutRect{0, 0, 40, 19} },
					]
				}
			},
		] {
			assert !chromium_clipped_image_pair([fill, other], [1, 1], 0)
		}
	}
}
