module layout

fn test_grid_occupancy_handles_overlapping_areas_across_storage_boundaries() {
	mut occupied := GridOccupancy{bits: true}
	mut reference := GridOccupancy{}
	for placement in [
		GridItemPlacement{row: -1, column: -1, row_span: 2, column_span: 2},
		GridItemPlacement{row: 15, column: 63, row_span: 2, column_span: 2},
		GridItemPlacement{row: 0, column: 0, column_span: 64},
		GridItemPlacement{row: 14, column: 62, row_span: 4, column_span: 4},
	] {
		occupied.mark(placement)
		reference.mark(placement)
		for y in -2 .. 19 {
			for x in -2 .. 68 {
				assert occupied.is_free(y, x, 1, 1) == reference.is_free(y, x, 1, 1)
				assert occupied.is_free(y, x, 2, 3) == reference.is_free(y, x, 2, 3)
			}
		}
	}
	assert occupied.rows[0] == ~u64(0)
	assert occupied.rows[15] == u64(3) << 62
	assert occupied.sparse.len == 15
}
