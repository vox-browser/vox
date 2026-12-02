module css

fn test_author_family_candidates_exclude_installed_non_exact_matches() {
	// Arial is a real installed family on macOS. The author face intentionally
	// has a different weight so this exercises candidate assembly, not the
	// exact registration-key fast path.
	$if macos {
		assert platform_typefaces_with_family_name_boundary('Arial', .libweb).len > 0
		mut computer := FontComputer.create()
		mut set := FontFaceSet.create_for_font_computer(computer)
		mut face := FontFaceObject.construct_impl('Arial',
			FontFaceSource.from_string('url("author.ttf")'), FontFaceDescriptors{
				weight: '900'
			})
		face.status_ = .loaded
		face.parsed_font = &PlatformTypeface{
			family_name: 'Arial'
			source_path: 'author.ttf'
			weight_:     900
		}
		set.add(face)!
		mut matched := FontCascadeList.create()
		assert computer.append_family_fonts(mut matched, 'Arial', 400, 0, 12, FontVariationSettings{
			weight: 400
			width:  100
		}, FontFeatureData{})
		assert matched.fonts.len == 1
		assert matched.fonts[0].font.typeface.source_path == 'author.ttf'
		set.delete_(face)
		mut installed := FontCascadeList.create()
		assert computer.append_family_fonts(mut installed, 'Arial', 400, 0, 12, FontVariationSettings{
			weight: 400
			width:  100
		}, FontFeatureData{})
		assert installed.fonts[0].font.typeface.source_path != 'author.ttf'
	}
}

fn test_append_author_faces_keeps_loaded_font_order_and_pending_indexes() {
	mut before := FontFaceObject.construct_impl('Before',
		FontFaceSource.from_string('url("before.ttf")'), FontFaceDescriptors{})
	before.status_ = .loaded
	before.parsed_font = &PlatformTypeface{family_name: 'Before'}
	pending := FontFaceObject.construct_impl('Pending',
		FontFaceSource.from_string('url("pending.ttf")'), FontFaceDescriptors{unicode_range: 'U+4D'})
	mut after := FontFaceObject.construct_impl('After',
		FontFaceSource.from_string('url("after.ttf")'), FontFaceDescriptors{})
	after.status_ = .loaded
	after.parsed_font = &PlatformTypeface{family_name: 'After'}
	mut list := FontCascadeList.create()
	list.add(PlatformFont{typeface: &PlatformTypeface{family_name: 'Existing'}}, [])
	assert append_author_font_faces(mut list, [before, pending, after], 12,
		FontVariationSettings{}, ShapeFeatures{})
	assert list.fonts.map(it.font.typeface.family_name) == ['Existing', 'Before', 'After']
	assert list.pending_faces.len == 1
	assert list.pending_faces[0].font_index == 2
	assert voidptr(list.pending_faces[0].font_face) == voidptr(pending)
	assert pending_face_covers(list.pending_faces[0], u32(`M`))
}
