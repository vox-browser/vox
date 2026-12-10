module main

import adblock
import net
import os
import platform
import time

fn test_response_storage_follows_cache_control_no_store() {
	assert !browser_response_forbids_storage([]adblock.ResponseHeader{})
	assert !browser_response_forbids_storage([adblock.ResponseHeader{ name: 'Cache-Control', value: 'max-age=60, public' }])
	assert !browser_response_forbids_storage([adblock.ResponseHeader{ name: 'Pragma', value: 'no-store' }])
	assert browser_response_forbids_storage([adblock.ResponseHeader{ name: 'Cache-Control', value: 'no-store' }])
	assert browser_response_forbids_storage([adblock.ResponseHeader{ name: 'cache-control', value: 'private, NO-STORE' }])
	assert browser_response_forbids_storage([
		adblock.ResponseHeader{ name: 'CACHE-CONTROL', value: 'max-age=60' },
		adblock.ResponseHeader{ name: 'Cache-Control', value: 'no-store' },
	])
}

// Serves `count` requests; `stored` is explicitly fresh and public, every other
// path is no-store. Returns the requested paths in order.
fn serve_storage_responses(mut listener net.TcpListener, count int) []string {
	mut paths := []string{}
	for _ in 0 .. count {
		mut socket := listener.accept() or { panic(err) }
		socket.set_read_timeout(3 * time.second)
		mut bytes := []u8{len: 8192}
		length := socket.read(mut bytes) or { panic(err) }
		path := bytes[..length].bytestr().all_after(' ').all_before(' ')
		paths << path
		control := if path == '/stored' { 'Cache-Control: public, max-age=60\r\n' } else { 'Cache-Control: no-store\r\n' }
		socket.write_string('HTTP/1.1 200 OK\r\n${control}Date: ${time.utc().http_header_string()}\r\nContent-Length: 5\r\nConnection: close\r\n\r\nfresh') or { panic(err) }
		socket.close() or {}
	}
	return paths
}

fn test_no_store_resources_are_refetched_and_never_kept_on_disk() {
	previous := os.getenv_opt('LADYBIRD_CACHE_DIR')
	cache := os.join_path(os.temp_dir(), 'vox-no-store-${os.getpid()}-${time.sys_mono_now()}')
	os.setenv('LADYBIRD_CACHE_DIR', cache, true)
	defer {
		if value := previous {
			os.setenv('LADYBIRD_CACHE_DIR', value, true)
		} else {
			os.unsetenv('LADYBIRD_CACHE_DIR')
		}
		os.rmdir_all(cache) or {}
	}
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	listener.set_accept_timeout(5 * time.second)
	defer { listener.close() or {} }
	origin := 'http://${listener.addr()!}'
	server := spawn serve_storage_responses(mut listener, 3)
	// An earlier storable response for this key must not outlive a no-store one.
	replaced := '${origin}/replaced'
	cache_resource_response_headers_with_status(replaced, replaced, 'stale', []adblock.ResponseHeader{}, 200)
	assert read_cached_resource(replaced)? == 'stale'
	cache_resource_response_headers_with_status(replaced, replaced, 'fresh', [adblock.ResponseHeader{ name: 'Cache-Control', value: 'no-store' }], 200)
	assert read_cached_resource(replaced) == none
	assert disk_cached_browser_resource(replaced, origin, 'image') == none
	// Each no-store load reaches the network again; a storable one is reused.
	assert fetch_browser_resource('${origin}/private', '', origin, 'script')!.body == 'fresh'
	assert fetch_browser_resource('${origin}/private', '', origin, 'script')!.body == 'fresh'
	assert read_cached_resource('${origin}/private') == none
	assert fetch_browser_resource('${origin}/stored', '', origin, 'image')!.body == 'fresh'
	assert fetch_browser_resource('${origin}/stored', '', origin, 'image')!.body == 'fresh'
	assert read_cached_resource('${origin}/stored')? == 'fresh'
	assert server.wait() == ['/private', '/private', '/stored']
}

fn test_stored_no_store_entries_are_not_answered_from_disk() {
	previous := os.getenv_opt('LADYBIRD_CACHE_DIR')
	cache := os.join_path(os.temp_dir(), 'vox-legacy-no-store-${os.getpid()}-${time.sys_mono_now()}')
	os.setenv('LADYBIRD_CACHE_DIR', cache, true)
	defer {
		if value := previous {
			os.setenv('LADYBIRD_CACHE_DIR', value, true)
		} else {
			os.unsetenv('LADYBIRD_CACHE_DIR')
		}
		os.rmdir_all(cache) or {}
	}
	// Entries written before no-store was honored keep their header record.
	address := 'http://127.0.0.1:9/legacy.css'
	path := browser_cache_entry_path(browser_cache_root(), 'resources', address)
	assert try_write_browser_cache_entry(path, 'legacy body')
	assert try_write_browser_cache_entry(path + '.url', address)
	assert try_write_browser_cache_metadata(path + '.headers.json', '[{"name":"Cache-Control","value":"no-store"}]')
	assert read_cached_resource(address)? == 'legacy body'
	assert disk_cached_browser_resource(address, address, 'stylesheet') == none
	assert try_write_browser_cache_metadata(path + '.headers.json', '[{"name":"Cache-Control","value":"max-age=60"}]')
	// Removing no-store does not supply the missing status/receipt provenance.
	assert disk_cached_browser_resource(address, address, 'stylesheet') == none
	cache_resource_response_headers_with_status(address, address, 'new response', [
		adblock.ResponseHeader{ name: 'Cache-Control', value: 'public, max-age=60' },
		adblock.ResponseHeader{ name: 'Date', value: time.utc().http_header_string() },
	], 200)
	assert disk_cached_browser_resource(address, address, 'stylesheet')?.body == 'new response'
}

fn test_ineligible_cache_body_retires_with_lookup_and_accepted_snapshot_survives() {
	previous := os.getenv_opt('LADYBIRD_CACHE_DIR')
	cache := os.join_path(os.temp_dir(), 'vox-cache-body-owner-${os.getpid()}-${time.sys_mono_now()}')
	os.setenv('LADYBIRD_CACHE_DIR', cache, true)
	defer {
		if value := previous { os.setenv('LADYBIRD_CACHE_DIR', value, true) }
		else { os.unsetenv('LADYBIRD_CACHE_DIR') }
		os.rmdir_all(cache) or {}
	}
	address := 'https://cache.example/bundle.js'
	body := 'window.cacheOwner = 1;\n'.repeat(32768) + '\x00end'
	cache_resource_response_headers_with_status(address, address, body, [
		adblock.ResponseHeader{ name: 'Cache-Control', value: 'public, max-age=60' },
		adblock.ResponseHeader{ name: 'Vary', value: 'Origin' },
		adblock.ResponseHeader{ name: 'Date', value: time.utc().http_header_string() },
	], 200)
	// The disk keys do not contain Origin: a response that varies on it must
	// be rejected before its body reaches the caller.
	before := platform.thread_arena_usage().used
	for _ in 0 .. 8 {
		cached_browser_resource_response(address, address, address, 'script') or {
			assert err.code() == browser_cache_miss_code
			continue
		}
		panic('Origin-varying script escaped its lookup')
	}
	$if prealloc {
		growth := platform.thread_arena_usage().used - before
		if retain_rejected_cache_bodies { assert growth >= i64(8 * body.len) }
		else { assert growth < i64(body.len) / 2 }
	}
	cache_resource_response_headers_with_status(address, address, body, [
		adblock.ResponseHeader{ name: 'Cache-Control', value: 'public, max-age=60, immutable' },
		adblock.ResponseHeader{ name: 'Date', value: time.utc().http_header_string() },
	], 200)
	response := cached_browser_resource_response(address, address, address, 'script')!
	discard_browser_cache_resource(browser_cache_entry_path(cache, 'resources', address))
	assert response.body == body
	assert response.final_url == address
	assert response.response_headers.any(it.value == 'public, max-age=60, immutable')
}

// A public, fresh script is reused from disk without `immutable`, like other
// subresources. YouTube's application script is public for a year.
fn test_fresh_public_scripts_are_reused_without_immutable() {
	previous := os.getenv_opt('LADYBIRD_CACHE_DIR')
	cache := os.join_path(os.temp_dir(), 'vox-cache-fresh-script-${os.getpid()}-${time.sys_mono_now()}')
	os.setenv('LADYBIRD_CACHE_DIR', cache, true)
	defer {
		if value := previous { os.setenv('LADYBIRD_CACHE_DIR', value, true) }
		else { os.unsetenv('LADYBIRD_CACHE_DIR') }
		os.rmdir_all(cache) or {}
	}
	address := 'https://cache.example/app.js'
	cache_resource_response_headers_with_status(address, address, 'window.app = 1;', [
		adblock.ResponseHeader{ name: 'Cache-Control', value: 'public, max-age=31536000' },
		adblock.ResponseHeader{ name: 'Vary', value: 'Accept-Encoding' },
		adblock.ResponseHeader{ name: 'Date', value: time.utc().http_header_string() },
	], 200)
	assert cached_browser_resource_response(address, address, address, 'script')!.body == 'window.app = 1;'
	assert disk_cached_browser_resource(address, address, 'script')?.body == 'window.app = 1;'
	// Private, stale and no-cache responses keep their network path.
	for control in ['private, max-age=60', 'public, max-age=0', 'public, max-age=60, no-cache'] {
		cache_resource_response_headers_with_status(address, address, 'window.app = 2;', [
			adblock.ResponseHeader{ name: 'Cache-Control', value: control },
			adblock.ResponseHeader{ name: 'Date', value: time.utc().http_header_string() },
		], 200)
		assert disk_cached_browser_resource(address, address, 'script') == none, control
	}
}
