module browserui

// The width at which Vox switches its chrome to the compact layout. It matches
// V UI's default adaptive-layout breakpoint, so a window that gets V UI's
// compact width class gets the compact browser chrome too.
pub const compact_width = 600

// Compact chrome lays out for a phone-width window: larger touch targets and
// fewer labels, never a different set of actions.
pub fn is_compact_width(width f64) bool {
	return width < compact_width
}
