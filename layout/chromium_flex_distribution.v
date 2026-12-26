module layout

import math

// Blink's LineFlexer assigns space from the end of the line. Each fraction
// uses the unfrozen weights up to that item, so earlier items divide the
// exact remainder after rounding. A tie moves away from zero for both growth
// and shrinkage. Keep the measurements in raw 1/64px units.
fn chromium_distribute_flex_space(bases []CSSPixels, frozen []bool, fractions []f64,
	free_space CSSPixels, mut targets []CSSPixels) {
	mut remaining := free_space.raw_value()
	for i := bases.len - 1; i >= 0; i-- {
		if frozen[i] { continue }
		fraction := fractions[i]
		share := if fraction == 1 {
			remaining
		} else if fraction > 0 && fraction < 1 {
			int(math.round(f64(remaining) * fraction))
		} else {
			0
		}
		targets[i] = bases[i].plus(CSSPixels.from_raw(share))
		remaining -= share
	}
}
