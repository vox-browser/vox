module main

struct PdfOpenerLog {
mut:
	urls    []string
	invoked bool
}

fn test_pdf_content_type_detection_accepts_parameters_and_the_legacy_type() {
	assert is_pdf_content_type('application/pdf')
	assert is_pdf_content_type('application/pdf; charset=binary')
	assert is_pdf_content_type('text/pdf')
	assert !is_pdf_content_type('text/html')
	assert !is_pdf_content_type('')
}

fn test_local_file_content_type_recognizes_the_extension_and_the_signature() {
	assert local_file_content_type('/tmp/report.pdf', '%PDF-1.7\n') == 'application/pdf'
	assert local_file_content_type('/tmp/REPORT.PDF', 'anything') == 'application/pdf'
	assert local_file_content_type('/tmp/report.bin', '%PDF-1.7\n') == 'application/pdf'
	assert local_file_content_type('/tmp/page.html', '<!doctype html>') == 'text/html'
}

fn test_response_content_type_sniffs_pdf_but_keeps_an_explicit_html_type() {
	assert browser_response_content_type('application/octet-stream', '%PDF-1.7\n') == 'application/pdf'
	assert browser_response_content_type('', '%PDF-1.7\n') == 'application/pdf'
	assert browser_response_content_type('text/html', '%PDF-1.7\n') == 'text/html'
	assert browser_response_content_type('text/html; charset=utf-8', '<p>page</p>') == 'text/html; charset=utf-8'
}

fn test_pdf_opener_target_keeps_remote_urls_and_unwraps_file_urls() {
	assert pdf_opener_target('https://example.test/report.pdf') == 'https://example.test/report.pdf'
	assert !pdf_opener_target('file:///tmp/report.pdf').starts_with('file://')
}

fn test_pdf_navigation_is_handed_to_the_injected_opener() {
	mut log := &PdfOpenerLog{}
	notice := pdf_navigation_notice(LoadedPage{
		url:          'https://example.test/report.pdf'
		content_type: 'application/pdf'
	}, fn [mut log] (url string) ! {
		log.urls << url
	}) or { panic('PDF was not handed off') }
	assert log.urls == ['https://example.test/report.pdf']
	assert notice.contains('example.test/report.pdf')
	assert notice.contains('system PDF viewer')
}

fn test_pdf_handoff_reports_an_opener_error_in_its_page() {
	notice := pdf_navigation_notice(LoadedPage{
		url:          'file:///tmp/report.pdf'
		content_type: 'application/pdf'
	}, fn (_ string) ! {
		return error('no PDF handler')
	}) or { panic('PDF handoff notice missing') }
	assert notice.contains('no PDF handler')
	assert notice.contains('file:///tmp/report.pdf')
}

fn test_non_pdf_navigation_is_not_handed_off() {
	mut log := &PdfOpenerLog{}
	assert pdf_navigation_notice(LoadedPage{
		url:          'https://example.test/'
		content_type: 'text/html'
	}, fn [mut log] (_ string) ! {
		log.invoked = true
	}) == none
	assert !log.invoked
}

fn test_pdf_notice_page_ignores_non_pdf_responses_without_opening_them() {
	if _ := pdf_notice_page(LoadedPage{ url: 'https://example.test/', content_type: 'text/html' }) {
		assert false, 'a non-PDF response produced a PDF notice page'
	}
}
