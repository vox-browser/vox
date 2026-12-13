module css

import dom

fn svg_use_dimension_is_valid_for_dom(document &dom.Document, name string, value string) bool {
	property := if name == 'width' { PropertyID.width } else { PropertyID.height }
	parsed := parse_svg_presentation_attribute_value(document, property, value) or { return false }
	return parsed.to_keyword() != .auto
}
