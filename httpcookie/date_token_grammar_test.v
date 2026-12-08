module httpcookie

fn test_cookie_date_uses_token_grammar_and_nondigit_suffixes() {
	for value in ['01:02:03 3rd December 2026', '01:02:03GMT 03 Dec 2026AD', '1:2:3 03 dEcEmBeR 26'] {
		assert parse_date_time(value)? == i64(1796259723)
	}
	for value in ['01::02:03 03 Dec 2026', '001:02:03 03 Dec 2026', '01:002:03 03 Dec 2026', '01:02:003 03 Dec 2026', '01:02:03 03 Dec 20260'] {
		assert parse_date_time(value) == none
	}
}
