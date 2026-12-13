module compositor

import math
import painting

fn test_programmatic_scroll_duration_uses_longer_axis_in_css_pixels() {
	for pair in [[f64(900), 0.5], [f64(3600), 1.0], [f64(1000000), 1.5]] {
		animation := new_smooth_scroll_animation(painting.Point{}, painting.Point{pair[0], 0}, 1, .smooth_scroll)!
		assert math.abs(animation.duration() - pair[1]) < 1e-9
	}
	animation := new_smooth_scroll_animation(painting.Point{100, 200}, painting.Point{-1700, -1600}, 2, .smooth_scroll)!
	assert math.abs(animation.duration() - 0.5) < 1e-9
	zero := new_smooth_scroll_animation(painting.Point{1, 2}, painting.Point{1, 2}, 1, .smooth_scroll)!
	assert zero.duration() == 0 && zero.sample(0).complete
}

fn test_programmatic_scroll_covers_most_distance_early() {
	animation := new_smooth_scroll_animation(painting.Point{}, painting.Point{900, 0}, 1, .smooth_scroll)!
	assert animation.sample(0.5 / 3).offset.x > 450
	assert animation.sample(0.5 / 3).offset.x < 900
	assert animation.sample(-1).offset.x == 0
	assert animation.sample(0.5) == SmoothScrollSample{painting.Point{900, 0}, true}
}
