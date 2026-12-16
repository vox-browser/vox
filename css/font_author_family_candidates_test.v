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

fn test_failed_matching_weight_does_not_select_unrelated_font_downloads() {
	mut computer := FontComputer.create()
	mut set := FontFaceSet.create_for_font_computer(computer)
	for weight in ['300', '400', '700'] {
		mut face := FontFaceObject.construct_impl('MissingWeight',
			FontFaceSource.from_string('url("${weight}.woff2")'), FontFaceDescriptors{weight: weight})
		set.add(face)!
		if weight == '400' { face.status_ = .error }
	}
	mut list := FontCascadeList.create()
	variations := FontVariationSettings{weight: 400, width: 100}
	assert !computer.append_family_fonts(mut list, 'MissingWeight', 400, 0, 12, variations,
		FontFeatureData{})
	assert list.is_empty()
	// An overlapping range still satisfies the requested weight.
	range_face := FontFaceObject.construct_impl('MissingWeight',
		FontFaceSource.from_string('url("variable.woff2")'), FontFaceDescriptors{weight: '400 600'})
	set.add(range_face)!
	assert computer.append_family_fonts(mut list, 'MissingWeight', 400, 0, 12, variations,
		FontFeatureData{})
	assert list.pending_faces.len == 1
	assert voidptr(list.pending_faces[0].font_face) == voidptr(range_face)
}

fn test_matching_font_weight_uses_css_direction_and_variable_endpoints() {
	mut candidates := []MatchingFontCandidate{}
	for bounds in [FontWeightRange{min: 200, max: 390}, FontWeightRange{min: 300, max: 350},
		FontWeightRange{min: 480, max: 480}, FontWeightRange{min: 700, max: 800}] {
		candidates << MatchingFontCandidate{key: FontFaceKey{weight: bounds}}
	}
	assert matching_font_weight(candidates, 100) == 200
	assert matching_font_weight(candidates, 320) == 320
	assert matching_font_weight(candidates, 399) == 390
	assert matching_font_weight(candidates, 400) == 480
	assert matching_font_weight(candidates, 500) == 480
	assert matching_font_weight(candidates, 501) == 700
	assert matching_font_weight(candidates, 900) == 800
}

fn test_failed_nearest_weight_falls_back_to_next_family() {
	mut computer := FontComputer.create()
	mut set := FontFaceSet.create_for_font_computer(computer)
	for weight in ['400', '600'] {
		mut face := FontFaceObject.construct_impl('Nearest',
			FontFaceSource.from_string('url("${weight}.woff2")'), FontFaceDescriptors{weight: weight})
		set.add(face)!
		if weight == '600' { face.status_ = .error }
	}
	mut list := FontCascadeList.create()
	assert !computer.append_family_fonts(mut list, 'Nearest', 550, 0, 12,
		FontVariationSettings{weight: 550, width: 100}, FontFeatureData{})
	assert list.is_empty()
}
