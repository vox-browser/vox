module main

import platform
import url

// Resource discovery keeps the serialized URL, not the parser records or its
// copied component strings. Preserve the existing fallback policy and publish
// only the resulting string into the caller's allocation owner.
fn resolve_document_reference(reference string, base string) string {
	if reference == '' { return base }
	mut work := platform.begin_thread_scratch('document reference resolution')
	defer { work.finish() }
	trimmed := reference.trim_space()
	if trimmed == '' { return base }
	resolved := resolve_document_reference_in_workspace(trimmed, base)
	work.leave()
	return resolved.clone()
}

fn resolve_document_reference_in_workspace(trimmed string, base string) string {
	if resolved := url.resolve_simple_file_reference(trimmed, base) { return resolved }
	if parsed := url.parse(trimmed) { return parsed.serialize(false) }
	base_url := url.parse(base) or { return resolve_url(trimmed, '') }
	return (url.parse_with_base(trimmed, &base_url) or { return resolve_url(trimmed, '') }).serialize(false)
}
