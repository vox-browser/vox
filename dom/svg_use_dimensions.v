module dom

import math
import strconv

pub type SVGUseDimensionValidator = fn (&Document, string, string) bool

__global svg_use_dimension_validator_ ?SVGUseDimensionValidator = ?SVGUseDimensionValidator(none)

pub fn install_svg_use_dimension_validator(validator SVGUseDimensionValidator) {
	svg_use_dimension_validator_ = validator
}

fn svg_use_dimension_is_valid(document &Document, name string, value string) bool {
	if validator := svg_use_dimension_validator_ { return validator(document, name, value) }
	// DOM-only callers have no CSS parser. Accept SVG numeric lengths here;
	// CSS installs the complete presentation-attribute parser in the browser.
	mut number := value.trim_space().to_lower()
	for unit in ['rem', 'vmin', 'vmax', 'px', 'cm', 'mm', 'in', 'pt', 'pc', 'em', 'ex', 'ch', 'vw', 'vh', '%'] {
		if number.ends_with(unit) { number = number[..number.len - unit.len]; break }
	}
	parsed := strconv.atof64(number) or { return false }
	return parsed >= 0 && !math.is_inf(parsed, 0) && !math.is_nan(parsed)
}
