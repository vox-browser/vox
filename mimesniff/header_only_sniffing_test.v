module mimesniff

fn test_sniffing_without_body_bytes_preserves_header_decisions() {
	for value in ['application/octet-stream', 'application/zip', 'text/html', 'application/xhtml+xml'] {
		configuration := SniffingConfiguration{scheme: 'https', supplied_type: MimeType.parse(value)}
		assert Resource.sniff_without_resource_header(configuration)?.serialized() == value
		assert Resource.sniff([u8(0)], configuration).serialized() == value
	}
	assert Resource.sniff_without_resource_header(SniffingConfiguration{scheme: 'file', supplied_type: MimeType.parse('text/plain')})?.serialized() == 'text/plain'
	for value in ['', 'unknown/unknown', 'application/unknown', '*/*', 'text/plain'] {
		assert Resource.sniff_without_resource_header(SniffingConfiguration{scheme: 'https', supplied_type: MimeType.parse(value)}) == none
	}
	// An empty header is known to be text; an unread header has no decision yet.
	assert Resource.sniff([], SniffingConfiguration{}).serialized() == 'text/plain'
	assert Resource.sniff_without_resource_header(SniffingConfiguration{}) == none
}

fn test_header_only_sniffing_honors_context_and_no_sniff() {
	for context in [SniffingContext.image, .audio_or_video, .font, .text_or_binary] {
		assert Resource.sniff_without_resource_header(SniffingConfiguration{sniffing_context: context, supplied_type: MimeType.parse('application/octet-stream')}) == none
		assert Resource.sniff_without_resource_header(SniffingConfiguration{sniffing_context: context, no_sniff: true, supplied_type: MimeType.parse('text/plain')})?.serialized() == 'text/plain'
	}
	for context in [SniffingContext.image, .audio_or_video, .font] {
		assert Resource.sniff_without_resource_header(SniffingConfiguration{sniffing_context: context, supplied_type: MimeType.parse('text/xml')})?.serialized() == 'text/xml'
	}
	// Unknown supplied types still need identification even with no-sniff.
	assert Resource.sniff_without_resource_header(SniffingConfiguration{no_sniff: true}) == none
}
