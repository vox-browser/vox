module browserjs

// A classic script large enough for worker parsing: many functions, called
// by the final expression, so evaluation needs bodies the worker scanned.
fn preparse_test_script(marker string) string {
	mut parts := []string{}
	for index in 0 .. 900 {
		parts << 'function step${index}(value){var local=value*3+${index};if(local%7===0){return local-1}return local+String("${marker}").length}'
	}
	parts << 'var preparseTotal=0;for(var i=0;i<900;i++){preparseTotal+=globalThis["step"+i](i)}'
	parts << 'globalThis.preparseMarker="${marker}";preparseTotal+":"+preparseMarker'
	return parts.join('\n')
}

fn preparse_test_expected(marker string) string {
	mut total := i64(0)
	for index in 0 .. 900 {
		local := i64(index) * 3 + index
		total += if local % 7 == 0 { local - 1 } else { local + marker.len }
	}
	return '${total}:${marker}'
}

fn preparse_on_worker(code string, url string) bool {
	return preparse_javascript_core_script(code, url)
}

fn worker_preparse(code string, url string) bool {
	worker := spawn preparse_on_worker(code, url)
	return worker.wait()
}

fn test_a_worker_parse_is_evaluated_once_by_the_main_thread_with_the_same_result() {
	$if !darwin { return }
	$if vox_v8 ? { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	if !enable_javascript_core_preparse() {
		assert disable_javascript_core_preparse
		return
	}
	code := preparse_test_script('alpha')
	assert code.len >= javascript_core_preparse_minimum_bytes
	url := 'https://example.test/alpha.js'
	before := javascript_core_preparse_counts()
	assert worker_preparse(code, url)
	// The same text is parsed once.
	assert !worker_preparse(code, url)
	result := evaluate_with_javascript_core(runtime, ScriptSource{ code: code, url: url, starting_line: 1 },
		true, true)!
	assert result == preparse_test_expected('alpha')
	after := javascript_core_preparse_counts()
	assert after.parsed == before.parsed + 1
	assert after.used == before.used + 1
	// The worker's script was consumed: evaluating again parses on this thread.
	again := evaluate_with_javascript_core(runtime, ScriptSource{ code: code, url: url, starting_line: 1 },
		true, true)!
	assert again == result
	assert javascript_core_preparse_counts().used == after.used
}

fn test_the_main_thread_ignores_other_urls_lines_and_texts_and_reports_syntax_errors() {
	$if !darwin { return }
	$if vox_v8 ? { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	if !enable_javascript_core_preparse() { return }
	code := preparse_test_script('beta')
	assert worker_preparse(code, 'https://example.test/beta.js')
	used := javascript_core_preparse_counts().used
	other := evaluate_with_javascript_core(runtime, ScriptSource{ code: code, url: 'https://example.test/other.js', starting_line: 1 },
		true, true)!
	assert other == preparse_test_expected('beta')
	shifted := evaluate_with_javascript_core(runtime, ScriptSource{ code: code, url: 'https://example.test/beta.js', starting_line: 3 },
		true, true)!
	assert shifted == other
	assert javascript_core_preparse_counts().used == used
	// The source URL reaches stack traces as before.
	thrower := preparse_test_script('gamma') + '\n;(function(){try{null.x}catch(e){return e.stack.indexOf("gamma.js")>=0}})()'
	assert worker_preparse(thrower, 'https://example.test/gamma.js')
	assert evaluate_with_javascript_core(runtime, ScriptSource{ code: thrower, url: 'https://example.test/gamma.js', starting_line: 1 },
		true, true)! == 'true'
	assert javascript_core_preparse_counts().used == used + 1
	// A worker parse that fails leaves the error to the main thread's own parse.
	broken := preparse_test_script('delta') + '\nfunction ('
	failed := javascript_core_preparse_counts().failed
	assert !worker_preparse(broken, 'https://example.test/delta.js')
	assert javascript_core_preparse_counts().failed == failed + 1
	if _ := evaluate_with_javascript_core(runtime, ScriptSource{ code: broken, url: 'https://example.test/delta.js', starting_line: 1 },
		true, true) {
		assert false, 'a syntax error must be reported'
	} else {
		assert err.msg().starts_with('SyntaxError: https://example.test/delta.js:'), err.msg()
	}
}

fn test_a_text_evaluated_first_is_not_parsed_again_by_a_late_worker() {
	$if !darwin { return }
	$if vox_v8 ? { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	if !enable_javascript_core_preparse() { return }
	code := preparse_test_script('epsilon')
	url := 'https://example.test/epsilon.js'
	assert evaluate_with_javascript_core(runtime, ScriptSource{ code: code, url: url, starting_line: 1 },
		true, true)! == preparse_test_expected('epsilon')
	assert !worker_preparse(code, url)
	// Small scripts stay on the main thread's ordinary path.
	assert !worker_preparse('1+1', 'https://example.test/small.js')
}

// Workers reserve before publishing a response; the loader sees the parse
// in progress until the reservation is parsed or cancelled.
fn test_reservations_report_parsing_until_parsed_or_cancelled() {
	$if !darwin { return }
	$if vox_v8 ? { return }
	mut runtime := Runtime.create()
	defer { runtime.close() }
	if !enable_javascript_core_preparse() { return }
	code := preparse_test_script('zeta')
	url := 'https://example.test/zeta.js'
	key := javascript_core_preparse_key_for(code, url) or { panic('no key') }
	assert !key.parsing()
	claim := reserve_javascript_core_preparse(code, url) or { panic('no reservation') }
	assert key.parsing()
	assert reserve_javascript_core_preparse(code, url) == none
	worker := spawn claim.parse(code, url)
	assert worker.wait()
	assert !key.parsing()
	assert evaluate_with_javascript_core(runtime, ScriptSource{ code: code, url: url, starting_line: 1 },
		true, true)! == preparse_test_expected('zeta')
	cancelled_code := preparse_test_script('eta')
	cancelled := reserve_javascript_core_preparse(cancelled_code, 'https://example.test/eta.js') or { panic('no reservation') }
	cancelled.cancel()
	assert !(javascript_core_preparse_key_for(cancelled_code, 'https://example.test/eta.js') or { panic('no key') }).parsing()
	// A cancelled reservation leaves the text free for a later parse.
	assert worker_preparse(cancelled_code, 'https://example.test/eta.js')
	assert javascript_core_preparse_key_for('1+1', url) == none
}
