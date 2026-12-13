module browserjs

import os
import time

// VOX_MODULE_HOST_TRACE=PATH appends one JSON line per module-host step:
// import resolution, fetch start (own request or a shared HTML module-map
// entry), fetch completion with its waiters, and every failure.
const module_host_trace_path = os.getenv('VOX_MODULE_HOST_TRACE')

fn module_host_trace(event string, key string, detail string) {
	if module_host_trace_path == '' { return }
	mut file := os.open_append(module_host_trace_path) or { return }
	defer { file.close() }
	escape := fn (text string) string { return text.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') }
	file.writeln('{"at_us":${time.now().unix_micro()},"event":"${event}","key":"${escape(key)}","detail":"${escape(detail)}"}') or {}
}
