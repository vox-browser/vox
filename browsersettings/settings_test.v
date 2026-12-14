module browsersettings

import os
import time

fn test_proxy_settings_validate_host_port_and_remote_dns_url() {
	for host in ['localhost', '127.0.0.1', '::1', '[::1]'] {
		proxy := Proxy{ enabled: true, host: ' ${host} ', port: ' 01080 ' }.normalized()!
		assert proxy.port == '1080'
		assert proxy.url() == if host.contains(':') {
			'socks5h://[::1]:1080'
		} else {
			'socks5h://${host}:1080'
		}
	}
	for host in ['', 'http://localhost', 'localhost:1080', 'user@localhost', 'localhost/path',
		'local host', '[::1', '[localhost]', 'abcd::xyz'] {
		if _ := (Proxy{ enabled: true, host: host }).normalized() {
			assert false, host
		}
	}
	for port in ['', '0', '-1', '65536', '99999999999999999999', '1.5', '80oops'] {
		if _ := (Proxy{ enabled: true, port: port }).normalized() {
			assert false, port
		}
	}
	assert (Proxy{ enabled: true, port: '65535' }).normalized()!.port == '65535'
	assert (Proxy{ host: '', port: '' }).normalized()!.url() == ''
}

fn test_saved_proxy_is_atomic_restored_and_can_disable_ambient_proxies() {
	directory := os.join_path(os.temp_dir(), 'vox-settings-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'settings.json')
	initialize(path)!
	assert proxy_override('https://example.com/') == none
	assert current() == Proxy{}
	save(Proxy{ enabled: true, host: 'proxy.example', port: '9050' })!
	assert proxy_override('https://example.com/') or { panic('missing override') } == 'socks5h://proxy.example:9050'
	initialize(path)!
	assert current().enabled
	assert current().host == 'proxy.example'
	before := os.read_file(path)!
	if _ := save(Proxy{ enabled: true, port: 'invalid' }) {
		assert false
	}
	assert os.read_file(path)! == before
	assert current().host == 'proxy.example'
	save(Proxy{ enabled: false, host: 'proxy.example', port: '9050' })!
	initialize(path)!
	assert proxy_override('https://example.com/') or { panic('direct mode must be explicit') } == ''
	assert current().host == 'proxy.example'
	assert os.ls(directory)!.len == 1
	// A write failure must preserve the active proxy too.
	os.rm(path)!
	os.mkdir(path)!
	if _ := save(Proxy{ enabled: true }) {
		assert false
	}
	assert proxy_override('https://example.com/') or { panic('lost override') } == ''
}

fn test_preferred_languages_normalize_validate_and_persist() {
	assert normalize_preferred_languages('')! == ''
	assert normalize_preferred_languages('  ')! == ''
	assert normalize_preferred_languages('fa')! == 'fa'
	assert normalize_preferred_languages('fa, en')! == 'fa, en'
	assert normalize_preferred_languages(' EN ,fa-IR,,en ')! == 'en, fa-IR'
	assert normalize_preferred_languages('fa, FA, fa-IR')! == 'fa, fa-IR'
	for bad in ['fa!', 'e', 'e2', 'toolongtaghere', 'en_US!', 'fa,,?', 'en;fa'] {
		if _ := normalize_preferred_languages(bad) {
			assert false, bad
		}
	}
	proxy := Proxy{ enabled: true, host: 'proxy.example', port: '9050', languages: ' FA-IR , en ' }.normalized()!
	assert proxy.languages == 'fa-IR, en'
	proxy_disabled := Proxy{ languages: 'fa' }.normalized()!
	assert proxy_disabled.languages == 'fa'
	if _ := Proxy{ languages: 'xx!' }.normalized() {
		assert false
	}
	directory := os.join_path(os.temp_dir(), 'vox-settings-languages-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'settings.json')
	initialize(path)!
	save(Proxy{ languages: 'fa, en' })!
	assert current().languages == 'fa, en'
	initialize(path)!
	assert current().languages == 'fa, en'
	// Profiles saved before the languages setting keep the system default.
	os.write_file(path, '{"enabled":true,"host":"127.0.0.1","port":"1080"}')!
	initialize(path)!
	assert current().languages == ''
}

fn test_proxy_sites_normalize_and_match_destinations_at_domain_boundaries() {
	proxy := Proxy{ enabled: true, sites: ' Example.COM.,\tother.test\nexample.com, 127.0.0.1, [2001:0db8::1], bücher.de ' }.normalized()!
	assert proxy.sites == 'example.com, other.test, 127.0.0.1, [2001:db8::1], xn--bcher-kva.de'
	for address in ['https://example.com/', 'http://EXAMPLE.COM.:8080/path',
		'https://cdn.sub.example.com/file', 'https://other.test/', 'http://127.0.0.1:8080/',
		'http://0x7f.1/', 'https://[2001:db8:0:0:0:0:0:1]/', 'https://bücher.de/',
		'https://cdn.xn--bcher-kva.de/'] {
		assert proxy.url_for(address) == proxy.url(), address
	}
	for address in ['https://notexample.com/', 'https://example.com.evil.test/',
		'https://example.com@unlisted.test/', 'https://unlisted.test/example.com', 'http://127.0.0.2/',
		'https://[2001:db8::2]/', 'data:text/plain,example.com', 'invalid'] {
		assert proxy.url_for(address) == '', address
	}
	assert (Proxy{ enabled: true }).url_for('https://any.test/') != ''
	assert (Proxy{ sites: 'example.com' }).url_for('https://example.com/') == ''
	for sites in [', ,', '*', '*.example.com', 'https://example.com', 'example.com:443',
		'example.com/path', 'user@example.com', 'example.com?x', 'example.com#x', 'bad..example.com',
		'example.com..', '[not-ipv6]', '2001::xyz', '%65xample.com', 'example.com, *'] {
		if _ := (Proxy{ enabled: true, sites: sites }).normalized() {
			assert false, sites
		}
	}
}

fn test_saved_site_scope_survives_restart_and_invalid_apply_preserves_route() {
	directory := os.join_path(os.temp_dir(), 'vox-settings-sites-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'settings.json')
	// Older profiles without a site list retain their all-sites behavior.
	os.write_file(path, '{"enabled":true,"host":"127.0.0.1","port":"1080"}')!
	initialize(path)!
	assert current().sites == ''
	assert proxy_override('https://any.test/') or { panic('missing override') } != ''
	save(Proxy{ enabled: true, sites: 'Example.com, other.test' })!
	initialize(path)!
	assert current().sites == 'example.com, other.test'
	assert proxy_override('https://cdn.example.com/') or { panic('missing override') } != ''
	assert proxy_override('https://unlisted.test/') or { panic('missing direct override') } == ''
	before := os.read_file(path)!
	if _ := save(Proxy{ enabled: true, sites: '*.test' }) {
		assert false
	}
	assert os.read_file(path)! == before
	assert current().sites == 'example.com, other.test'
	save(Proxy{ ...current(), enabled: false })!
	initialize(path)!
	assert current().sites == 'example.com, other.test'
	assert proxy_override('https://example.com/') or { panic('missing direct override') } == ''
	save(Proxy{ ...current(), enabled: true, sites: '' })!
	assert proxy_override('https://unlisted.test/') or { panic('missing override') } != ''
}

fn test_force_dark_defaults_off_and_survives_profile_reload() {
	directory := os.join_path(os.temp_dir(), 'vox-settings-force-dark-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'settings.json')
	initialize(path)!
	assert !current().force_dark_enabled
	save(Proxy{ ...current(), force_dark_enabled: true })!
	initialize(path)!
	assert current().force_dark_enabled
}

fn test_minimum_font_size_validates_and_survives_profile_reload() {
	assert (Proxy{ minimum_font_size: 14 }).normalized()!.minimum_font_size == 14
	assert (Proxy{ minimum_font_size: 72 }).normalized()!.minimum_font_size == 72
	for invalid in [-1, 73] {
		if _ := (Proxy{ minimum_font_size: invalid }).normalized() {
			assert false, invalid.str()
		}
	}
	directory := os.join_path(os.temp_dir(), 'vox-settings-min-font-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'settings.json')
	initialize(path)!
	assert current().minimum_font_size == 0
	save(Proxy{ ...current(), minimum_font_size: 18 })!
	initialize(path)!
	assert current().minimum_font_size == 18
	// Profiles saved before the floor existed keep it disabled.
	os.write_file(path, '{"enabled":true,"host":"127.0.0.1","port":"1080"}')!
	initialize(path)!
	assert current().minimum_font_size == 0
}

fn test_translation_preferences_normalize_validate_and_persist() {
	proxy := Proxy{
		translation_source_language: ' EN-us '
		translation_target_language: 'fa'
		translation_never_sites:      ' Example.com, news.test '
	}.normalized()!
	assert proxy.translation_source_language == 'en-US'
	assert proxy.translation_target_language == 'fa'
	assert proxy.translation_never_sites == 'example.com, news.test'
	assert (Proxy{ translation_source_language: '' }).normalized()!.translation_source_language == ''
	for bad in ['e2', 'fa!', 'en, fa'] {
		if _ := (Proxy{ translation_target_language: bad }).normalized() {
			assert false, bad
		}
	}
	if _ := (Proxy{ translation_never_sites: 'https://example.com' }).normalized() {
		assert false, 'never-translate entries are hostnames'
	}
	directory := os.join_path(os.temp_dir(), 'vox-settings-translation-${os.getpid()}-${time.sys_mono_now()}')
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'settings.json')
	initialize(path)!
	save(Proxy{ ...current(), translation_target_language: 'fa', translation_never_sites: 'example.com' })!
	initialize(path)!
	assert current().translation_target_language == 'fa'
	assert current().translation_never_sites == 'example.com'
}
