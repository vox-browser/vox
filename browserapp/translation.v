module main

import browsersettings
import url

// A translation provider turns article text into translated text. The browser
// ships without one: an embedder (or a future on-device model) installs a
// provider on the app, and the default reports the missing configuration
// instead of silently returning the input.
struct TranslationRequest {
	text            string
	source_language string
	target_language string
}

struct TranslationResult {
	text string
}

type TranslationFn = fn (TranslationRequest) !TranslationResult

struct TranslationProvider {
	name      string
	translate TranslationFn
}

fn no_translation_provider_configured(_ TranslationRequest) !TranslationResult {
	return error('No translation provider configured.')
}

fn unconfigured_translation_provider() TranslationProvider {
	return TranslationProvider{
		name:      'none'
		translate: no_translation_provider_configured
	}
}

fn (app &BrowserApp) translation_provider() TranslationProvider {
	if app.translation_provider_.translate == unsafe { nil } {
		return unconfigured_translation_provider()
	}
	return app.translation_provider_
}

// A never-translate entry is a hostname. Like proxy site rules, a domain entry
// covers its subdomains at a label boundary.
fn translation_never_matches(never_sites string, address string) bool {
	if never_sites == '' { return false }
	parsed := url.parse(address) or { return false }
	host := parsed.host or { return false }
	destination := host.serialize().trim_string_right('.')
	for site in never_sites.split(', ') {
		if site == '' { continue }
		if destination == site { return true }
		if host.is_domain() && destination.ends_with('.' + site) { return true }
	}
	return false
}

// Translate the page's main article through the installed provider. Reader
// extraction is the shared article pipeline, so navigation and boilerplate are
// not sent to a provider.
fn (app &BrowserApp) translate_current_page() string {
	if app.document == unsafe { nil } { return 'No page to translate.' }
	settings := browsersettings.current()
	if translation_never_matches(settings.translation_never_sites, app.document.url_string()) {
		return 'This site is on the never-translate list.'
	}
	article := extract_reader_article(app.document) or {
		return 'No article text found to translate.'
	}
	mut parts := []string{}
	if article.title != '' { parts << article.title }
	for block in article.blocks {
		parts << block.text
	}
	if parts.len == 0 { return 'No article text found to translate.' }
	provider := app.translation_provider()
	result := provider.translate(TranslationRequest{
		text:            parts.join('\n\n')
		source_language: settings.translation_source_language
		target_language: settings.translation_target_language
	}) or { return err.msg() }
	return result.text
}
