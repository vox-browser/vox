module html

import platform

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
