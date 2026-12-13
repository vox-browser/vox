module highresolutiontime

import math

fn test_coarsening_preserves_non_finite_timestamps() {
	for isolated in [false, true] {
		assert math.is_nan(coarsen_time(math.nan(), isolated))
		assert math.is_inf(coarsen_time(math.inf(1), isolated), 1)
		assert math.is_inf(coarsen_time(math.inf(-1), isolated), -1)
	}
}

fn test_coarsening_does_not_narrow_large_buckets_to_i64() {
	for isolated in [false, true] {
		for timestamp in [f64(1e20), -1e20, 1e100, -1e100] {
			coarse := coarsen_time(timestamp, isolated)
			assert math.abs((coarse - timestamp) / timestamp) < 1e-15
			assert coarsen_time(coarse, isolated) == coarse
		}
	}
}
