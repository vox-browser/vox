module css

import dom
import platform

fn test_custom_cascade_does_not_keep_overridden_declaration_bridges() {
	mut owner := platform.new_retained_arena('custom cascade output')
	mut entered := owner.enter()
	defer {
		entered.finish()
		owner.release()
	}
	document := dom.Document.create(dom.url_about_blank())
	element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div')!
	subject := dom.AbstractElement.new(element, none)
	sheet := parse_css_stylesheet_with_parser('div { --color: red } div { --color: blue }', none)
	overridden := ScopedMatchingRule{rule: &MatchingRule{rule: sheet.rules.rules[0]}}
	winner := ScopedMatchingRule{rule: &MatchingRule{rule: sheet.rules.rules[1]}}
	mut rules := []ScopedMatchingRule{len: 512, init: overridden}
	rules << winner
	matches := MatchingRuleSet{author_rules: [LayerMatchingRules{rules: rules}]}

	before := owner.arena.usage().used
	install_custom_property_data_for_style(subject, matches)
	retained := owner.arena.usage().used - before
	data := subject.custom_property_data()?
	assert data.get('--color')?.css_text == 'blue'
	$if prealloc {
		assert owner.arena.contains(data.get('--color')?)
		assert retained < 8192, 'custom cascade retained ${retained} bytes'
	}
}
