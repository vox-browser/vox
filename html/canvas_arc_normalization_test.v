module html

import math

fn test_arc_delta_is_normalized_after_angles_cross_zero_twice() {
	for counterclockwise in [false, true] {
		mut path := CanvasPath.create()
		start := if counterclockwise { -5.5 } else { 5.5 }
		end := if counterclockwise { 2.5 } else { -2.5 }
		path.arc(0, 0, 10, start, end, counterclockwise)!
		arc := path.path().segments().last()
		assert arc.kind == .elliptical_arc_to
		assert arc.large_arc
		assert arc.sweep == !counterclockwise
	}
}

fn test_whole_ellipse_preserves_start_point_and_counterclockwise_winding() {
	for counterclockwise in [false, true] {
		mut path := CanvasPath.create()
		start := math.pi / 2
		end := start + if counterclockwise { -math.pi * 2 } else { math.pi * 2 }
		path.ellipse(5, 6, 4, 2, 0, start, end, counterclockwise)!
		segments := path.path().segments()
		assert segments.len == 3
		assert math.abs(segments[0].point.x - 5) < 0.000001
		assert math.abs(segments[0].point.y - 8) < 0.000001
		assert segments[2].point == segments[0].point
		for arc in segments[1..] {
			assert arc.kind == .elliptical_arc_to
			assert !arc.large_arc
			assert arc.sweep == !counterclockwise
		}
	}
}
