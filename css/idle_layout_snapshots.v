module css


fn idle_layout_rare_data_is_shareable(data &ComputedLayoutRareData) bool {
	// Scalar SVG geometry and transform origins have no element-owned clients.
	// Resource graphs and future rare fields must remain at their initial value.
	$for field in ComputedLayoutRareData.fields {
		$if field.name !in ['computed_values_perspective_', 'computed_values_perspective_origin_', 'computed_values_transform_box_', 'computed_values_transform_origin_', 'computed_values_transform_style_', 'computed_values_cx_', 'computed_values_cy_', 'computed_values_r_', 'computed_values_x_', 'computed_values_y_'] {
			if data.$(field.name) != initial_computed_layout_rare_data.$(field.name) {
				return false
			}
		}
	}
	return true
}

fn idle_layout_size_is_shareable(size Size) bool {
	// Calculations retain typed source graphs rather than scalar geometry.
	// Inspect the tag without following that graph or extending its lifetime
	// through the document-wide snapshot pool.
	if value := size.length_percentage_ { return !value.is_calculated() }
	return true
}

fn idle_layout_length_box_is_shareable(box LengthBox) bool {
	return !box.top_.is_calculated() && !box.right_.is_calculated()
		&& !box.bottom_.is_calculated() && !box.left_.is_calculated()
}

fn idle_layout_snapshot_is_shareable(cache &ComputedLayoutCache) bool {
	if cache.writable_owner_identity != 0 || !idle_layout_rare_data_is_shareable(cache.rare_data())
		|| cache.computed_values_background_layers_.len != 0 {
		return false
	}
	// A projection can retain an element-specific source style. Keep it local.
	$for field in ComputedLayoutCache.fields {
		$if field.typ is Size {
			if !idle_layout_size_is_shareable(cache.$(field.name)) { return false }
		}
		// Equality follows a calculation graph, which a pooled snapshot can
		// outlive (insets, margins and padding with calc() crashed on x.com).
		$if field.typ is LengthBox {
			if !idle_layout_length_box_is_shareable(cache.$(field.name)) { return false }
		}
		$if field.typ is LengthPercentage {
			if cache.$(field.name).is_calculated() { return false }
		}
		$if field.typ is LengthPercentageOrAuto {
			if cache.$(field.name).is_calculated() { return false }
		}
		$if field.typ is BorderRadiusData {
			if cache.$(field.name).horizontal_radius.is_calculated()
				|| cache.$(field.name).vertical_radius.is_calculated() { return false }
		}
		$if field.typ is GapValue {
			if cache.$(field.name).length_percentage.is_calculated() { return false }
		}
		$if field.typ is TextIndentData {
			if cache.$(field.name).length_percentage.is_calculated() { return false }
		}
		$if field.typ is TextDecorationThickness {
			if cache.$(field.name).length_percentage.is_calculated() { return false }
		}
		$if field.name == 'device_layout_projection_' {
			if voidptr(cache.$(field.name)) != unsafe { nil } { return false }
		}
	}
	return true
}

fn idle_layout_snapshots_equal(first &ComputedLayoutCache, second &ComputedLayoutCache) bool {
	// Compare every resolved field, including future additions. Only write
	// ownership, raw-graph provenance and derived edge memos are not rendered values.
	// Eligibility excludes rare resource graphs and requires empty background layers.
	$for field in ComputedLayoutCache.fields {
		$if field.name != 'resolution_provenance' && field.name != 'document_resolution_owner' && field.name != 'writable_owner_identity' && field.name != 'owner_identity' && field.name != 'owner_serial' && field.name != 'rare_data_writable_' && field.name != 'rare_data_' && field.name != 'computed_values_background_layers_' && field.name != 'device_layout_projection_' && field.name != 'resolved_edge_memo_' {
			if first.$(field.name) != second.$(field.name) { return false }
		}
	}
	first_rare := first.rare_data()
	second_rare := second.rare_data()
	$for field in ComputedLayoutRareData.fields {
		$if field.name in ['computed_values_perspective_', 'computed_values_perspective_origin_', 'computed_values_transform_box_', 'computed_values_transform_origin_', 'computed_values_transform_style_', 'computed_values_cx_', 'computed_values_cy_', 'computed_values_r_', 'computed_values_x_', 'computed_values_y_'] {
			if first_rare.$(field.name) != second_rare.$(field.name) { return false }
		}
	}
	return true
}

// Equal ordinary geometry snapshots can share storage at static idle. The
// temporary index disappears on return; it never roots a previous document.
// Raw property graphs, fonts and element contexts stay on their own styles.
pub fn share_idle_layout_snapshots(styles []&ComputedProperties) int {
	mut buckets := map[u64][]&ComputedLayoutCache{}
	mut visited := map[u64]bool{}
	mut merged_count := 0
	for style in styles {
		identity := u64(voidptr(style))
		if visited[identity] { continue }
		visited[identity] = true
		cache := style.computed_layout_cache_
		if voidptr(cache) == unsafe { nil } || !idle_layout_snapshot_is_shareable(cache) {
			continue
		}
		key := initial_layout_snapshot_key(cache)
		mut found := false
		mut bucket := buckets[key] or { []&ComputedLayoutCache{} }
		for previous in bucket {
			if voidptr(previous) == voidptr(cache) {
				found = true
				break
			}
			if !idle_layout_snapshots_equal(previous, cache) { continue }
			// A later write must copy. Without per-graph provenance, a later
			// resolve follows the complete context-aware path before publishing.
			mut snapshot := unsafe { &ComputedLayoutCache(previous) }
			snapshot.owner_serial = 0
			snapshot.owner_identity = 0
			snapshot.resolution_provenance = unsafe { nil }
			snapshot.document_resolution_owner = unsafe { nil }
			snapshot.rare_data_writable_ = false
			mut target := unsafe { &ComputedProperties(style) }
			target.computed_layout_cache_ = previous
			merged_count++
			found = true
			break
		}
		// Bound work on documents with many unique values in one coarse bucket.
		if !found && bucket.len < 256 {
			bucket << cache
			buckets[key] = bucket
		}
	}
	return merged_count
}
