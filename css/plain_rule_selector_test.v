module css

fn test_plain_rule_selector_checks_every_compound() {
	for text in ['*', '.message', 'div#chat.active', '#chat > ul li + li.body'] {
		list := parse_selector_with_parser(text, map[string]bool{}) or { panic(text) }
		assert plain_rule_selector(list.selectors[0]), text
	}
	for text in ['[role] .message', '.message[data-state="open"]', ':hover > div',
		':root', '.message:is(.a, :focus)', 'div:has(.child)', 'div::before',
		'::part(label)::after', '::slotted(.message)'] {
		list := parse_selector_with_parser(text, map[string]bool{}) or { panic(text) }
		assert !plain_rule_selector(list.selectors[0]), text
	}
}
