module main

fn translation_test_provider(request TranslationRequest) !TranslationResult {
	return TranslationResult{ text: 'translated: ' + request.text }
}

fn test_default_translation_provider_reports_missing_configuration() {
	provider := unconfigured_translation_provider()
	assert provider.name == 'none'
	_ := provider.translate(TranslationRequest{ text: 'hello', target_language: 'fa' }) or {
		assert err.msg() == 'No translation provider configured.'
		return
	}
	assert false, 'the default provider must not pretend to translate'
}

fn test_an_installed_provider_replaces_the_default() {
	mut app := BrowserApp{}
	app.translation_provider_ = TranslationProvider{
		name:      'test'
		translate: translation_test_provider
	}
	provider := app.translation_provider()
	assert provider.name == 'test'
	result := provider.translate(TranslationRequest{ text: 'hello' }) or { panic(err) }
	assert result.text == 'translated: hello'
}

fn test_never_translate_sites_match_hosts_at_domain_boundaries() {
	never := 'example.com, other.test'
	assert translation_never_matches(never, 'https://example.com/article')
	assert translation_never_matches(never, 'https://cdn.example.com/')
	assert translation_never_matches(never, 'http://other.test:8080/')
	assert !translation_never_matches(never, 'https://notexample.com/')
	assert !translation_never_matches(never, 'https://unlisted.test/')
	assert !translation_never_matches('', 'https://example.com/')
	assert !translation_never_matches(never, 'about:blank')
}
