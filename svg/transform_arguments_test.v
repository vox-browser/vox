module svg

fn test_svg_transform_requires_complete_rotate_centers_and_comma_arguments() {
	for source in ['rotate(90 20)', 'rotate(90,)', 'rotate(90, 20,)',
		'translate(1,)', 'scale(2,)', 'matrix(1,0,0,1,2,3,)',
		'translate(10) rotate(90 20)'] {
		assert parse_transform(source) == none, source
	}
	for source in ['rotate(90)', 'rotate(90 )', 'rotate(90, 20, 30)',
		'rotate(90 20 30)', 'translate(1-2)', 'scale(2)', 'translate(1 2)'] {
		assert parse_transform(source) != none, source
	}
	rotation := parse_transform('rotate(90 )') or { panic('valid rotation') }
	assert rotation[0].values[0] == 90
	assert rotation[0].values[1] == 0
	assert rotation[0].values[2] == 0
	translation := parse_transform('translate(1-2)') or { panic('valid translation') }
	assert translation[0].values[0] == 1
	assert translation[0].values[1] == -2
}
