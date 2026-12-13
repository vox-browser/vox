module layout

fn single_track_distribution_test_tracks() []GridTrack {
	return [
		GridTrack{base_size: CSSPixels.from_raw(11), growth_limit: CSSPixels.from_raw(19),
			has_growth_limit: true, fit_content_limit: CSSPixels.from_raw(25),
			has_fit_content_limit: true, fit_content_max: true, minimum_intrinsic: true,
			auto_min: true, max_content_min: true},
		GridTrack{base_size: CSSPixels.from_raw(35), auto_max: true, minimum_intrinsic: true,
			auto_min: true, min_content_min: true},
		GridTrack{base_size: CSSPixels.from_raw(31), growth_limit: CSSPixels.from_raw(48),
			has_growth_limit: true, fit_content_limit: CSSPixels.from_raw(42),
			has_fit_content_limit: true, fit_content_max: true, infinitely_growable: true},
		GridTrack{base_size: CSSPixels.from_raw(24), collapsed: true, max_content_max: true,
			minimum_intrinsic: true, max_content_min: true},
		GridTrack{base_size: CSSPixels.from_raw(12), flexible: true, minimum_intrinsic: true,
			auto_max: true},
	]
}

fn test_single_track_distribution_matches_native_group_phases() {
	for mixed in [false, true] {
		mut group := []GridSpanGroupContribution{}
		for index in 0 .. 7 {
			start := if index == 0 { -2 } else { index - 2 }
			span := if index == 0 { 3 } else { 1 }
			group << GridSpanGroupContribution{start: start, span: span, minimum: CSSPixels.from_raw(24 + 9 * index),
				min_content: CSSPixels.from_raw(42 + 6 * index), max_content: CSSPixels.from_raw(71 + 2 * index),
				limited_max_content: CSSPixels.from_raw(50 + 4 * index)}
		}
		// Check that an item shares the same planned increase rather than
		// repeatedly growing its track. Then cover lazy scratch in a mixed group.
		group << GridSpanGroupContribution{start: 0, span: 1, minimum: CSSPixels.from_raw(10),
			min_content: CSSPixels.from_raw(55), max_content: CSSPixels.from_raw(95)}
		if mixed {
			group << GridSpanGroupContribution{start: 0, span: 3, minimum: CSSPixels.from_raw(180),
				min_content: CSSPixels.from_raw(230), max_content: CSSPixels.from_raw(360)}
		}
		mut control := single_track_distribution_test_tracks()
		mut direct := control.clone()
		for phase in [GridSpanGroupPhase.minimum, .min_content, .limited_max_content, .max_content,
			.intrinsic_maximum, .max_content_maximum] {
			distribute_grid_span_group_phase(mut control, group, CSSPixels.from_raw(3), phase, false)
			distribute_grid_span_group_phase(mut direct, group, CSSPixels.from_raw(3), phase, true)
			assert control == direct, '${phase}, mixed=${mixed}'
		}
	}
}

fn test_single_track_distribution_matches_chromium_group_phases() {
	for mixed in [false, true] {
		mut group := []ChromiumGridSpanningContribution{}
		for index in 0 .. 7 {
			start := if index == 0 { -2 } else { index - 2 }
			span := if index == 0 { 3 } else { 1 }
			group << ChromiumGridSpanningContribution{start: start, span: span, minimum: CSSPixels.from_raw(24 + 9 * index),
				min_content: CSSPixels.from_raw(42 + 6 * index), max_content: CSSPixels.from_raw(71 + 2 * index)}
		}
		group << ChromiumGridSpanningContribution{start: 0, span: 1, minimum: CSSPixels.from_raw(10),
			min_content: CSSPixels.from_raw(55), max_content: CSSPixels.from_raw(95)}
		if mixed {
			group << ChromiumGridSpanningContribution{start: 0, span: 3, minimum: CSSPixels.from_raw(180),
				min_content: CSSPixels.from_raw(230), max_content: CSSPixels.from_raw(360)}
		}
		mut control := single_track_distribution_test_tracks()
		mut direct := control.clone()
		for kind in chromium_grid_contributions {
			chromium_grid_increase_tracks_for_group(mut control, group, CSSPixels.from_raw(3), kind, false)
			chromium_grid_increase_tracks_for_group(mut direct, group, CSSPixels.from_raw(3), kind, true)
			assert control == direct, '${kind}, mixed=${mixed}'
		}
	}
}
