module html

import css
import dom

fn density_of(source ImageSource) f64 {
	return (source.descriptor as PixelDensityDescriptorValue).value
}

fn test_parse_a_srcset_attribute() {
	set := parse_a_srcset_attribute('small.png 0.5x, normal.png 1x, large.png 2x')
	assert set.sources.len == 3
	assert set.sources[0].url == 'small.png'
	assert density_of(set.sources[0]) == 0.5
	assert set.sources[2].url == 'large.png'
	assert density_of(set.sources[2]) == 2.0

	widths := parse_a_srcset_attribute('small.png 320w, large.png 640w')
	assert widths.sources.len == 2
	assert (widths.sources[0].descriptor as WidthDescriptorValue).value == 320.0

	invalid := parse_a_srcset_attribute('bad.png 1x 2x, good.png 2x')
	assert invalid.sources.len == 1
	assert invalid.sources[0].url == 'good.png'
}

fn test_create_and_select_source_set() {
	set := create_source_set('default.png', 'small.png 0.5x, large.png 2x', 100.0)
	assert set.sources.len == 3
	selected := set.select_an_image_source(1)
	assert selected.source.url == 'default.png'
	assert selected.pixel_density == 1.0
	// The lowest density at least the display ratio, otherwise the greatest.
	assert set.select_an_image_source(2).source.url == 'large.png'
	assert set.select_an_image_source(1.5).source.url == 'large.png'
	assert set.select_an_image_source(0.5).source.url == 'small.png'
	assert set.select_an_image_source(3).source.url == 'large.png'

	mut widths := parse_a_srcset_attribute('small.png 100w, large.png 200w')
	widths.normalize_source_densities_with_source_size(100.0)
	assert density_of(widths.sources[0]) == 1.0
	assert density_of(widths.sources[1]) == 2.0

	document := dom.Document.create(dom.url_about_blank())
	element := document.create_element('img')!
	created := SourceSet.create(element, 'fallback.png', 'wide.png 200w', '100px', none)
	assert created.source_size is css.LengthStyleValue
	assert created.source_size.serialize(.normal) == '100px'
	assert density_of(created.sources[0]) == 2
}

fn test_create_plain_source_set_preserves_default_size_and_density() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_viewport_rect(dom.Rect{0, 0, 400, 300})
	element := document.create_element('img')!

	plain := SourceSet.create(element, 'only.png', '', '', none)
	assert plain.sources.len == 1
	assert plain.source_size.serialize(.normal) == '100vw'
	selected := plain.select_an_image_source(2)
	assert selected.source.url == 'only.png'
	assert selected.pixel_density == 1

	empty := SourceSet.create(element, '', '', '', none)
	assert empty.is_empty()
	assert empty.source_size.serialize(.normal) == '100vw'

	responsive := SourceSet.create(element, 'fallback.png', 'wide.png 800w', '', none)
	assert responsive.select_an_image_source(1).source.url == 'wide.png'
	assert density_of(responsive.sources[0]) == 2
}

fn test_normalize_source_densities_uses_the_image_document_viewport() {
	mut child_document := dom.Document.create(dom.URL{value: 'about:srcdoc'})
	child_document.set_viewport_rect(dom.Rect{0, 0, 400, 600})
	element := child_document.create_element('img')!
	mut source_set := parse_a_srcset_attribute('small.png 100w, large.png 200w')
	source_set.source_size = parse_a_sizes_attribute_style_value(element, '50vw', none)

	source_set.normalize_source_densities(element)
	assert density_of(source_set.sources[0]) == 0.5
	assert density_of(source_set.sources[1]) == 1.0
}

fn test_sizes_attribute_uses_css_parser_media_and_math_algorithms() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_viewport_rect(dom.Rect{0, 0, 800, 600})
	element := document.create_element('img')!

	assert parse_a_sizes_attribute(element, '', none) == 800
	assert parse_a_sizes_attribute(element, '(max-width: 500px) 100px, (min-width: 501px) 50vw', none) == 400
	assert parse_a_sizes_attribute(element, 'calc(50vw - 10px)', none) == 390
	assert parse_a_sizes_attribute(element, 'auto, 25vw', none) == 200
	assert parse_a_sizes_attribute(element, 'url(not-a-size)', none) == 800
	calculated := css.parse_sizes_attribute_style_value(element, 'calc(50vw - 10px)', none)
	assert calculated is css.CalculatedStyleValue
	assert calculated.serialize(.normal) == 'calc(-10px + 50vw)'

	document.set_viewport_rect(dom.Rect{0, 0, 400, 600})
	assert parse_a_sizes_attribute(element, '(max-width: 500px) 100px, (min-width: 501px) 50vw', none) == 100
}

fn test_image_source_selection_keeps_first_density_in_unsorted_lists() {
	for candidates in [
		'high 3x, low 0.5x, second-high 3x, middle 1.5x, tie 1.5x, zero 0x',
		'large 300w, small 100w, duplicate 300w, medium 200w',
		'a 1x, b 1x, c 1x',
	] {
		set := create_source_set('fallback', candidates, 100)
		for scale in [0.0, 0.25, 0.5, 1.0, 1.25, 1.5, 2.0, 3.0, 4.0] {
			expected := set.select_sorted_image_source(scale)
			actual := set.select_an_image_source(scale)
			assert actual.source.url == expected.source.url
			assert actual.pixel_density == expected.pixel_density
		}
	}
}

fn test_srcset_single_width_boundaries_and_tokenizer_fallback() {
	set := parse_a_srcset_attribute('a 000320w\t , b 0w, c 2w 3w, d 4w 2x, e 5w 6h, f 7w(foo,bar), g 1000000000w, h 999999999w\n')
	assert set.sources.map(it.url) == ['a', 'e', 'g', 'h']
	for i, expected in [320, 5, 1000000000, 999999999] {
		assert (set.sources[i].descriptor as WidthDescriptorValue).value == f64(expected)
	}
	mixed := parse_a_srcset_attribute('data:image/png,a 1w,b 2x, c, d 3w')
	assert mixed.sources.map(it.url) == ['data:image/png,a', 'b', 'c', 'd']
	assert density_of(mixed.sources[1]) == 2
	assert mixed.sources[2].descriptor is EmptyImageSourceDescriptor
	assert (mixed.sources[3].descriptor as WidthDescriptorValue).value == 3
}
