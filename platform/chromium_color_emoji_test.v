module platform

fn test_chromium_system_ui_emoji_use_the_same_strike_as_text_font_fallback() {
	$if macos {
		for size in [f32(12), 15, 19, 24] {
			base := &Font{
				family: 'Arial'
				point_size: size
				weight: 700
				font_rendering_policy: .chromium
			}
			for text in ['🎉', '🤘🏽'] {
				code := u32(text.runes()[0])
				regular := system_fallback_font(code, 'en', base) or { panic('missing emoji') }
				expected := shape_text_with_harfbuzz(0, 0, 0, text, regular, .ltr) or { panic('shape') }
				for family in ['system-ui', 'BlinkMacSystemFont'] {
					ui := &Font{ ...base, family: family }
					font := system_fallback_font(code, 'en', ui) or { panic('missing UI fallback') }
					actual := shape_text_with_harfbuzz(0, 0, 0, text, font, .ltr) or { panic('shape') }
					assert actual.glyph_run.face() == .document
					assert actual.glyph_run.width() == expected.glyph_run.width(), '${family} at ${size}px'
				}
			}
		}
	}
}

// 4chan's announcement: Blink draws 🎉 with the Apple Color Emoji face CoreText
// selects as a fallback, rather than with the bundled monochrome Noto Emoji.
fn test_chromium_emoji_shapes_with_the_selected_color_emoji_face() {
	$if macos {
		base := &Font{
			family:                'Arial'
			point_size:            19.5
			weight:                700
			font_rendering_policy: .chromium
		}
		fallback := system_fallback_font(0x1f389, '', base) or { panic('no emoji fallback') }
		assert fallback.family.contains('Apple Color Emoji')
		assert font_supplies_chromium_emoji(fallback, '🎉')
		shaped := shape_text_with_harfbuzz(0, 0, 0, '🎉', fallback, .ltr) or { panic('shaping failed') }
		assert shaped.glyph_run.face() == .document
		face := document_harfbuzz_face(fallback) or { panic('no face') }
		assert harfbuzz_face_is_bitmap_face(face)
		libweb := &Font{
			...fallback
			font_rendering_policy: .libweb
		}
		assert !font_supplies_chromium_emoji(libweb, '🎉')
	}
	assert !font_supplies_chromium_emoji(&Font{ family: 'Arial', font_rendering_policy: .chromium },
		'plain')
}
