module layout

import os

const disable_sequential_grid_placement = os.getenv('VOX_DISABLE_SEQUENTIAL_GRID_PLACEMENT') == '1'

// Fully automatic unit spans leave no gaps for dense packing to fill.
// Use the same order-modified list and flow-relative lines as the cursor
// algorithm. Even with no explicit tracks it creates one implicit column.
fn sequential_grid_placement(items []&Node, line_count int, transpose bool) ?GridPlacementResult {
	for item in items {
		style := item.computed_values()
		if !style.grid_column_start().is_auto() || !style.grid_column_end().is_auto()
			|| !style.grid_row_start().is_auto() || !style.grid_row_end().is_auto() {
			return none
		}
		// A subgrid's line-name list can supply an implicit span.
		if item.display().is_grid_inside()
			&& (style.grid_template_columns().is_subgrid() || style.grid_template_rows().is_subgrid()) {
			return none
		}
	}
	width := if line_count > 1 { line_count - 1 } else { 1 }
	mut placements := []GridItemPlacement{cap: items.len}
	for index, item in items {
		major := index / width
		minor := index % width
		placements << GridItemPlacement{
			item: item
			row: if transpose { minor } else { major }
			column: if transpose { major } else { minor }
		}
	}
	if report_grid_item_placement_requests {
		eprintln('Vox grid placement: sequential items=${items.len}')
	}
	return GridPlacementResult{ placements: placements }
}
