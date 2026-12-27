module main

import html
import layout

fn test_translucent_uniform_border_pairs_matching_outer_and_inner_backgrounds() {
	for shadows in ['none', '0 2px 8px #0001', '0 0 0 1px #0000000a,0 2px 8px #0000000a,0 4px 40px 8px #00000006'] {
	for clip in ['border-box', 'padding-box', 'content-box'] {
		mut document := html.parse_document('<!doctype html><style>
			body{margin:0}div{position:absolute;left:40px;top:40px;width:700px;height:52px;
				box-sizing:border-box;border:1px solid #00000026;border-radius:28px;
				background:white;background-clip:${clip};padding:3px;box-shadow:${shadows}}
		</style><div></div>')
		document.set_font_rendering_policy(.chromium)
		root := layout.layout_document_typed_in_viewport(document, 800, 600)
		commands := root.paint_commands()
		borders := commands.filter(it.kind == 'paint_uniform_border')
		backgrounds := commands.filter(it.kind == 'fill_rect' && it.radius > 0)
		assert borders.len == 1 && backgrounds.len == 1
		border := borders[0]
		background := backgrounds[0]
		// Content-box shadows retain their original intervening paint order.
		paired := clip != 'content-box' || shadows == 'none'
		assert background.underlays_next == paired
		assert chromium_uniform_border_shares_outer_clip(&border, &background) == (clip == 'border-box')
		assert chromium_uniform_border_shares_inner_background(&border, &background) == (clip != 'border-box')
		assert chromium_uniform_border_uses_clip_layer(&border, &background) == paired
		// The inverse path belongs to the offscreen ClipLayer; it must not
		// select MSAA for unrelated shapes in the parent raster tile.
		if paired { assert chromium_msaa_triggers(commands).len == 0 }
		mut hidden := commands.clone()
		for i, command in hidden {
			if command.kind == 'paint_uniform_border' {
				hidden[i] = layout.PaintCommand{...command,has_clip:true,clip_width:0,clip_height:20}
			}
		}
		assert chromium_msaa_triggers(hidden).len == 0
		assert !chromium_uniform_border_shares_outer_clip(&border,
			&layout.PaintCommand{...background, x: background.x + 1})
		document.finalize()
	}
	}
}

fn test_uniform_border_outer_clip_requires_matching_circular_geometry() {
	background := layout.PaintCommand{kind:'fill_rect',x:10,y:20,width:100,height:40,radius:6}
	border := layout.PaintCommand{kind:'paint_uniform_border',x:10.5,y:20.5,width:99,height:39,
		stroke_width:1,corner_radii:layout.BoxRadii{
			top_left:layout.CornerRadius{5.5,5.5},top_right:layout.CornerRadius{5.5,5.5},
			bottom_right:layout.CornerRadius{5.5,5.5},bottom_left:layout.CornerRadius{5.5,5.5}}}
	assert chromium_uniform_border_shares_outer_clip(&border, &background)
	for changed in [
		layout.PaintCommand{...border, stroke_width:0},
		layout.PaintCommand{...border, kind:'stroke_rounded_rect'},
		layout.PaintCommand{...border, corner_radii:layout.BoxRadii{top_left:layout.CornerRadius{5.5,4.5}}},
	] { assert !chromium_uniform_border_shares_outer_clip(&changed, &background) }
	assert !chromium_uniform_border_shares_outer_clip(&border,
		&layout.PaintCommand{...background,radius:0})
}

fn test_invisible_uniform_border_preserves_each_matching_background_clip() {
	for shadow in ['none', '0 2px 8px #0001'] {
		for clip in ['border-box', 'padding-box', 'content-box'] {
			mut document := html.parse_document('<!doctype html><style>
				body{margin:0}div{position:fixed;left:20px;top:40px;width:220px;height:44px;
				box-sizing:border-box;border:1px solid transparent;border-radius:999px;
				background:#f3f3f3;background-clip:${clip};padding:3px;box-shadow:${shadow}}
			</style><div></div>')
			document.set_font_rendering_policy(.chromium)
			root := layout.layout_document_typed_in_viewport(document, 1024, 768)
			commands := root.paint_commands()
			borders := commands.filter(it.kind == 'paint_uniform_border')
			backgrounds := commands.filter(it.kind == 'fill_rect' && it.radius > 0)
			assert borders.len == 1 && backgrounds.len == 1
			border := borders[0]
			background := backgrounds[0]
			// Content-box shadows retain their original intervening paint order.
		paired := clip != 'content-box' || shadow == 'none'
		assert background.underlays_next == paired
			assert chromium_uniform_border_uses_clip_layer(&border, &background) == paired
			assert !chromium_uniform_border_uses_clip_layer(
				&layout.PaintCommand{...border, color:'#000'}, &background)
			document.finalize()
		}
	}
}

fn test_rounded_border_inner_background_requires_concentric_circular_geometry() {
	border := layout.PaintCommand{
		kind:         'paint_uniform_border'
		x:            10.5
		y:            20.5
		width:        99
		height:       39
		stroke_width: 1
		color:        '#0004'
		corner_radii: layout.BoxRadii{
			top_left:     layout.CornerRadius{5.5, 5.5}
			top_right:    layout.CornerRadius{5.5, 5.5}
			bottom_right: layout.CornerRadius{5.5, 5.5}
			bottom_left:  layout.CornerRadius{5.5, 5.5}
		}
	}
	for inset in [f64(0.5), 1.5, 3.5] {
		background := layout.PaintCommand{
			kind:           'fill_rect'
			x:              10.5 + inset
			y:              20.5 + inset
			width:          99 - 2 * inset
			height:         39 - 2 * inset
			radius:         5.5 - inset
			underlays_next: true
		}
		assert chromium_uniform_border_shares_inner_background(&border, &background)
		assert chromium_uniform_border_uses_clip_layer(&border, &background)
		assert !chromium_uniform_border_shares_outer_clip(&border, &background)
		for changed in [
			layout.PaintCommand{ ...background, x: background.x + 0.25 },
			layout.PaintCommand{ ...background, y: background.y + 0.25 },
			layout.PaintCommand{ ...background, width: background.width + 0.25 },
			layout.PaintCommand{ ...background, height: background.height + 0.25 },
			layout.PaintCommand{ ...background, radius: background.radius + 0.25 },
			layout.PaintCommand{ ...background, radius: 0 },
		] {
			assert !chromium_uniform_border_shares_inner_background(&border, &changed)
		}
		assert !chromium_uniform_border_uses_clip_layer(&border,
			&layout.PaintCommand{ ...background, underlays_next: false })
		assert !chromium_uniform_border_uses_clip_layer(&layout.PaintCommand{ ...border, color: '#000' }, &background)
		assert !chromium_uniform_border_uses_clip_layer(&layout.PaintCommand{ ...border, has_clip: true, clip_width: 0, clip_height: 10 }, &background)
	}
}

fn test_rotated_rounded_background_pairs_after_local_paint_origin_resolution() {
	for clip in ['border-box', 'padding-box', 'content-box'] {
		mut document := html.parse_document('<!doctype html><style>
			body{margin:0}section{position:absolute;left:26.375px;top:64px;width:301.544px;
			height:205.022px;display:flex;align-items:center;justify-content:center}
			div{box-sizing:border-box;width:292px;height:190px;padding:6px;background:white;
			background-clip:${clip};border:1px solid rgba(0,0,0,.1);border-radius:20px;
			transform:rotate(-3deg)}</style><section><div></div></section>')
		defer { document.finalize() }
		document.set_font_rendering_policy(.chromium)
		_ = layout.layout_document_typed_in_viewport(document, 800, 600)
		commands := layout.display_list_commands(document.record_display_list() or { panic('paint') })
		borders := commands.filter(it.kind == 'paint_uniform_border')
		fills := commands.filter(it.kind == 'fill_rect' && it.radius > 0)
		assert borders.len == 1 && fills.len == 1
		border := borders[0]
		fill := fills[0]
		assert fill.transform == border.transform
		assert fill.underlays_next, clip
		assert chromium_uniform_border_uses_clip_layer(&border, &fill)
		assert chromium_uniform_border_shares_outer_clip(&border, &fill) == (clip == 'border-box')
	}
}
