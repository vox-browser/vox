module dom

// The browser's minimum-font-size setting is a floor applied while a text
// style's font size is computed. Zero disables the floor.
pub fn (d &Document) minimum_font_size() f64 {
	return d.minimum_font_size_
}

pub fn (mut d Document) set_minimum_font_size(size f64) {
	if d.minimum_font_size_ == size { return }
	d.minimum_font_size_ = size
	d.bump_style_environment_version()
	d.set_needs_full_style_update(true)
}
