module browserjs

import math
import webidl

fn test_timer_long_agrees_with_webidl_at_truncation_and_wrap_boundaries() {
	for n in [0.0, -0.0, -0.99, 0.99, 1.99, -1.99, 250.0, 2147483647.99, 2147483648.0,
		-2147483648.0, -2147483648.99, -2147483649.0, 4294967297.0, -4294967297.0,
		9007199254740991.0, math.inf(1), math.inf(-1), math.nan()] {
		expected := webidl.convert_to_int(webidl.number_value(n), 32, true, .no, .no)!
		assert timer_long(n)! == i32(expected)
	}
}
