module main

import os

// The inline PDF.js viewer host in `dom/pdf_document_loading.v` needs the
// pdf.js runtime resources (pdf.mjs, viewer.mjs, viewer.css, locale data),
// which this repository does not bundle yet. Until they are, a PDF navigation
// is handed to the platform's default viewer instead of being parsed as HTML.

fn is_pdf_content_type(content_type string) bool {
	essence := content_type.all_before(';').trim_space().to_lower()
	return essence == 'application/pdf' || essence == 'text/pdf'
}

// Servers often send PDFs as application/octet-stream. A transport type that
// already claims HTML wins, matching the MIME sniffing rules.
fn browser_response_content_type(supplied_content_type string, body string) string {
	if body.starts_with('%PDF-') && !supplied_content_type.to_lower().contains('html') {
		return 'application/pdf'
	}
	return supplied_content_type
}

// A local file has no transport MIME type, and the browser otherwise assumes
// HTML, which feeds PDF bytes to the HTML parser.
fn local_file_content_type(path string, body string) string {
	if path.to_lower().ends_with('.pdf') || body.starts_with('%PDF-') {
		return 'application/pdf'
	}
	return 'text/html'
}

fn pdf_handoff_markup(url string, open_error string) string {
	escaped := html_escape(url)
	message := if open_error == '' {
		'<p>This PDF opened in your system PDF viewer.</p>'
	} else {
		'<p>Vox could not open this PDF in your system viewer: <code>${html_escape(open_error)}</code></p>'
	}
	return '<!doctype html><html><head><title>PDF</title><style>body{font-family:sans-serif;margin:40px;color:#172033}a{color:#1d4ed8;word-break:break-all}code{background:#f1f5f9;padding:2px 4px}</style></head><body><h1>PDF</h1>${message}<p><a href="${escaped}">${escaped}</a></p></body></html>'
}

// Prefer the plain path for file URLs: open and xdg-open accept both, while
// ShellExecuteW on Windows does not reliably parse a file URL.
fn pdf_opener_target(url string) string {
	if url.starts_with('file://') {
		if path := browser_local_file_path(url) {
			return path
		}
	}
	return url
}

// pdf_navigation_notice hands a PDF response to the platform opener and returns
// the page to show in its place. It returns none for other content types. The
// opener is injected so a test can observe the handoff without launching an
// application.
fn pdf_navigation_notice(loaded LoadedPage, open fn (string) !) ?string {
	if !is_pdf_content_type(loaded.content_type) {
		return none
	}
	open(pdf_opener_target(loaded.url)) or { return pdf_handoff_markup(loaded.url, err.msg()) }
	return pdf_handoff_markup(loaded.url, '')
}

// pdf_notice_page is the LoadedPage installed in place of a PDF response. The
// URL stays the PDF's so history and the address bar keep it reachable.
fn pdf_notice_page(loaded LoadedPage) ?LoadedPage {
	notice := pdf_navigation_notice(loaded, os.open_uri) or { return none }
	return LoadedPage{
		url:          loaded.url
		markup:       notice
		status:       'PDF opened in the system viewer'
		content_type: 'text/html'
	}
}
