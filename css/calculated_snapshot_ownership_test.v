module css

import dom

fn test_calculated_dimensions_are_not_document_wide_scalar_snapshots() {
	base := computed_properties_with_initial_values()
	_ = resolve_computed_values(base)
	assert idle_layout_snapshot_is_shareable(base.computed_layout_cache())
	// fit-content also carries a LengthPercentage without SizeType.calculated.
	for size in [Size.make_calculated(CalculatedStyleValue{}),
		Size.make_fit_content(LengthPercentage.from_calculated(CalculatedStyleValue{}))] {
		$for field in ComputedLayoutCache.fields {
			$if field.typ is Size {
				mut copy := ComputedLayoutCache{ ...base.computed_layout_cache() }
				copy.$(field.name) = size
				assert !idle_layout_snapshot_is_shareable(&copy), field.name
			}
		}
	}
}

fn test_calculated_edges_radii_and_lengths_are_not_document_wide_scalar_snapshots() {
	base := computed_properties_with_initial_values()
	_ = resolve_computed_values(base)
	calculated := LengthPercentage.from_calculated(CalculatedStyleValue{})
	edge := LengthPercentageOrAuto.from_length_percentage(calculated)
	mut checked := 0
	$for field in ComputedLayoutCache.fields {
		mut copy := ComputedLayoutCache{ ...base.computed_layout_cache() }
		mut applies := true
		$if field.typ is LengthBox {
			// Any one calculated side, as in margin: 0 calc(50% - 10px).
			copy.$(field.name).left_ = edge
		} $else $if field.typ is LengthPercentage {
			copy.$(field.name) = calculated
		} $else $if field.typ is LengthPercentageOrAuto {
			copy.$(field.name) = edge
		} $else $if field.typ is BorderRadiusData {
			copy.$(field.name).vertical_radius = calculated
		} $else $if field.typ is GapValue {
			copy.$(field.name) = GapValue{ is_normal: false, length_percentage: calculated }
		} $else $if field.typ is TextIndentData {
			copy.$(field.name).length_percentage = calculated
		} $else $if field.typ is TextDecorationThickness {
			copy.$(field.name) = TextDecorationThickness{ is_auto: false, length_percentage: calculated }
		} $else {
			applies = false
		}
		if applies {
			checked++
			assert !idle_layout_snapshot_is_shareable(&copy), field.name
		}
	}
	// inset, margin, padding, overflow-clip-margin and the four radii at least.
	assert checked >= 8
}

fn calculated_snapshot_style(document &dom.Document, source string) &ComputedProperties {
	mut style := computed_properties_with_initial_values()
	style.set_property(.width, parse_css_value(ParsingParams{}, source, .width) or {
		panic('invalid calculated width')
	}, .no, .no)
	_ = resolve_computed_values_for_document(style, document)
	return style
}

fn test_calculated_dimensions_keep_style_local_storage_across_raw_graph_replacement() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_browsing_context(&dom.BrowsingContext{ active_document_: document })
	document.enable_native_storage()
	mut scope := document.enter_native_storage()
	defer {
		scope.finish()
		document.release_native_storage()
	}
	mut first := calculated_snapshot_style(document, 'calc(100% - 20px)')
	second := calculated_snapshot_style(document, 'calc(100% - 20px)')
	previous := second.computed_layout_cache()
	assert !idle_layout_snapshot_is_shareable(previous)
	assert share_idle_layout_snapshots([first, second]) == 0
	assert voidptr(first.computed_layout_cache()) != voidptr(previous)
	first.set_property(.width, parse_css_value(ParsingParams{}, 'calc(100% - 30px)', .width) or {
		panic('invalid replacement width')
	}, .no, .no)
	_ = resolve_computed_values_for_document(first, document)
	context := LengthResolutionContext.default()
	basis := CSSPixels.new(200)
	assert previous.computed_values_width_.length_percentage().to_px(context, basis).to_double() == 180
	assert first.computed_layout_cache().computed_values_width_.length_percentage().to_px(context, basis).to_double() == 170
	$if prealloc {
		computer := css_style_computer_for(document)
		for _, bucket in computer.initial_layout_snapshots_.buckets {
			for cached in bucket {
				assert !cached.computed_values_width_.is_calculated()
			}
		}
	}
}
