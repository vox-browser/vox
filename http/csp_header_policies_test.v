module http

fn test_csp_headers_extract_independent_nonempty_policies() {
	for name in ['Content-Security-Policy', 'CONTENT-SECURITY-POLICY-REPORT-ONLY'] {
		header := Header{name: name, value: " ,\tdefault-src 'self', script-src 'none'\f, , malformed \" , img-src https:"}
		assert header.extract_header_values()? == ["default-src 'self'", "script-src 'none'", 'malformed "', 'img-src https:']
		assert (Header{name: name, value: ', \t,\r\n,'}).extract_header_values()? == []string{}
	}
}
