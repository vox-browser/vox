module infra

fn test_css_identifier_escaping_preserves_identifier_boundaries() {
	for value, expected in {
		'': ''
		'card': 'card'
		'-': '\\-'
		'0x': '\\30 x'
		'-1x': '-\\31 x'
		'a b': 'a\\ b'
		'a\x00b': 'a�b'
		'a\nb': 'a\\a b'
		'a\x7fb': 'a\\7f b'
		'card:item': 'card\\:item'
		'тест': 'тест'
	} {
		assert serialize_css_identifier(value) == expected
	}
}
