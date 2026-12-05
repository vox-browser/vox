module html

import platform

fn test_module_request_line_scan_handles_bounded_views_and_mixed_line_breaks() {
	for padding in 0 .. 24 {
		prefix := '// é\x00' + 'x'.repeat(padding)
		source := prefix + "\r\nimport './first.js'\n\r\t export { value } from './second.js'\r" +
			"import('./dynamic.js')\nimport data from './data.json' with { type: 'json' }"
		backing := '!' + source + "\nimport './outside-view.js'"
		view := backing.substr_unsafe(1, 1 + source.len)
		assert module_request_line_end(view, 0) == prefix.len
		assert module_request_line_end(view, prefix.len + 1) == prefix.len + 1
		assert module_request_line_end(view, view.len - 7) == view.len
		requests := parse_module_requests(view)
		assert requests.map(it.specifier) == ['./first.js', './second.js', './data.json']
		assert requests[2].attributes == [ModuleRequestAttribute{key: 'type', value: 'json'}]
	}
}

fn test_module_attribute_scan_owns_results_without_copying_the_rest_of_a_minified_line() {
	mut owner := platform.new_arena('module request outputs')
	source_scope := platform.begin_thread_scratch('module request source')
	source := "import data from './data.json' with { type: 'json' };" + 'x'.repeat(512 * 1024)
	source_scope.leave()
	entry := owner.enter()
	before := owner.usage().used
	requests := parse_module_requests(source)
	used := owner.usage().used - before
	owner.leave(entry)
	source_scope.finish()
	assert requests.len == 1
	assert requests[0].specifier == './data.json'
	assert requests[0].attributes == [ModuleRequestAttribute{key: 'type', value: 'json'}]
	$if prealloc {
		assert used < 4096
	}
	owner.release()
}
