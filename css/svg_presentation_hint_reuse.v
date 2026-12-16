module css

import dom
import os

// SVG presentation attributes were parsed again, and path data parsed and
// serialized again, every time an element was styled: about 5% of the style
// pass on the archived github.com/vlang/v page, whose octicons repeat the same
// fill, width, height and d values. The parse depends only on the property,
// the attribute text and the document's quirks mode (values keep their URLs
// unresolved), so equal attributes share one parsed value for the document's
// style computer, across style batches: every style update of an icon parsed
// its unique path data again. Parsed values are immutable, as the declaration
// values every matching element shares are, and live as long as the styles
// they appear in. Outside a style batch every call parses.
const disable_svg_presentation_hint_reuse = os.getenv('VOX_DISABLE_SVG_PRESENTATION_HINT_REUSE') != ''
const format_svg_hint_keys = os.getenv('VOX_FORMAT_SVG_HINT_KEYS') == '1'
const trace_svg_hint_keys = os.getenv('VOX_TRACE_SVG_HINT_KEYS') == '1'
const svg_presentation_hint_reuse_limit = 4096

@[heap]
struct SvgHintValues {
mut:
	entries map[string]&dom.StyleValue
}

@[heap]
struct SvgPresentationHintCache {
mut:
	formatted map[string]&dom.StyleValue
	groups map[int]&SvgHintValues
	count int
}

fn svg_hint_group(property_id PropertyID, quirks bool) int {
	return int(property_id) * 2 + int(quirks)
}

fn svg_presentation_hint_value(computer &StyleComputer, element &dom.Element, property_id PropertyID, source string) ?&dom.StyleValue {
	if disable_svg_presentation_hint_reuse || computer == unsafe { nil }
		|| computer.computed_property_page_batch_depth_ == 0 {
		value := parse_svg_presentation_attribute_value(element.document(), property_id, source)?
		return dom_style_value_from_value_logic(value)
	}
	// Property and document mode select the table. The string map owns
	// inserted keys, so a hit can use even a transient source directly.
	quirks := element.document().in_quirks_mode()
	group := svg_hint_group(property_id, quirks)
	mut key := ''
	if format_svg_hint_keys {
		mode := if quirks { 'q' } else { 's' }
		key = '${mode}${int(property_id)}|${source}'
	}
	if computer.svg_presentation_hints_ != unsafe { nil } {
		if format_svg_hint_keys {
			if cached := computer.svg_presentation_hints_.formatted[key] { return cached }
		} else if values := computer.svg_presentation_hints_.groups[group] {
			if cached := values.entries[source] {
				if trace_svg_hint_keys { eprintln('Vox SVG: borrowed hint bytes ${source.len}') }
				return cached
			}
		}
	}
	value := parse_svg_presentation_attribute_value(element.document(), property_id, source)?
	boxed := dom_style_value_from_value_logic(value)
	mut owner := unsafe { &StyleComputer(computer) }
	if owner.svg_presentation_hints_ == unsafe { nil } {
		owner.svg_presentation_hints_ = &SvgPresentationHintCache{}
	}
	mut cache := owner.svg_presentation_hints_
	if cache.count < svg_presentation_hint_reuse_limit {
		if format_svg_hint_keys {
			cache.formatted[key] = boxed
			cache.count++
			return boxed
		}
		mut values := cache.groups[group] or {
			created := &SvgHintValues{}
			cache.groups[group] = created
			created
		}
		values.entries[source] = boxed
		cache.count++
	}
	return boxed
}
