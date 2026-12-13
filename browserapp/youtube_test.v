module main

import browsersettings
import encoding.base64
import gg
import html
import platform
import os
import page
import time
import ui

fn test_youtube_requests_only_match_youtube_and_decode_search_text() {
	for address in ['https://youtube.com.example.org/', 'https://youtube.com@example.org/',
		'https://notyoutube.com/', 'file://youtube.com/', 'https://youtube.com:9000/'] {
		if _, _ := youtube_request(address) {
			assert false
		}
	}
	q, id := youtube_request('https://m.youtube.com/results?search_query=V+%26+C%2B%2B') or { panic('search') }
	assert q == 'V & C++'
	assert id == ''
	for address in ['https://youtu.be/jNQXAC9IVRw?t=4',
		'https://www.youtube.com/watch?v=jNQXAC9IVRw&list=123', 'https://youtube.com/shorts/jNQXAC9IVRw'] {
		_, video := youtube_request(address) or { panic(address) }
		assert video == 'jNQXAC9IVRw'
	}
	assert !youtube_video_id('ab;cd123456')
}

fn test_youtube_results_skip_non_videos_and_bad_metadata() {
	rows := youtube_results('bad json\n{"id":"wrong","title":"channel"}\n{"id":"jNQXAC9IVRw","title":"A & B","channel":"Example","duration_string":"0:19"}')
	assert rows.len == 1
	assert rows[0].title == 'A & B'
	assert rows[0].duration_string == '0:19'
}

$if vox_ui2 ? {
	#include "@VMODROOT/native/include/native_address_bar_test_darwin.h"
	fn C.native_test_address_window() voidptr
	fn C.native_test_address_parent(window voidptr) voidptr
	fn C.native_test_address_close(window voidptr)
	fn C.native_test_address_submit(field voidptr)
	fn C.native_test_chrome_click(control voidptr)

	fn test_youtube_local_navigation_search_play_and_history() {
		dir := os.join_path(os.temp_dir(), 'vox-youtube-${os.getpid()}-${time.sys_mono_now()}')
		os.mkdir_all(dir)!
		path := os.getenv('PATH')
		defer {
			os.setenv('PATH', path, true)
			os.rmdir_all(dir) or {}
		}
		os.setenv('PATH', dir + ':' + path, true)
		movie := os.join_path(@VMODROOT, 'Tests', 'Browser', 'Native', 'portable-video.mp4')
		os.write_file(dir + '/yt-dlp', '#!/bin/sh\nfor arg do last="$arg"; done\ncase "$last" in\nytsearch*) echo "$last" > "${dir}/query"; echo \'{"id":"jNQXAC9IVRw","title":"Example"}\' ;;\n*) echo "$last" > "${dir}/played"; cp "${movie}" "$2/movie.mp4" ;;\nesac\n')!
		os.write_file(dir + '/ffmpeg', '#!/bin/sh\nexit 0\n')!
		for name in ['yt-dlp', 'ffmpeg'] { os.chmod(dir + '/' + name, 0o755)! }
		settings := dir + '/settings.json'
		browsersettings.initialize(settings)!
		home := 'https://www.youtube.com/'
		assert youtube_navigation(home) == none
		browsersettings.save(browsersettings.Proxy{ faster_youtube: true })!
		browsersettings.initialize(settings)!
		window := C.native_test_address_window()
		mut app := &BrowserApp{ page_model: page.Page.create(1)!, viewport_width: 800, viewport_height: 600, navigation_results: chan NavigationResult{cap: 4} }
		app.initialize_browser_tabs()
		defer {
			app.unmount_address_bar()
			app.dispose_browser_tab()
			C.native_test_address_close(window)
		}
		app.navigate(home, true)
		assert app.youtube != none
		assert !app.document.as_node().is_scripting_enabled()
		assert app.js_runtime == unsafe { nil }
		app.mount_ui2_chrome(C.native_test_address_parent(window), 800, 700)!
		field := ui.embedded_browser_control('youtube-query')
		assert field != unsafe { nil }
		query := "what's V & C++?"
		ui.set_text('youtube-query', query)
		ui.select_embedded_textbox('youtube-query')
		C.native_test_address_submit(field)
		app.update_browser_chrome(800, 700)
		assert os.read_file(dir + '/query')!.trim_space() == 'ytsearch20:' + query
		assert ui.text('youtube-title-0') == 'Example'
		thumb := 'https://i.ytimg.com/vi/jNQXAC9IVRw/mqdefault.jpg'
		app.resource_cache[thumb] = PreloadedResource{ url: thumb, body: base64.decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=').bytestr(), request_type: 'image' }
		app.ctx = gg.new_context(native_rendering: true, width: 800, height: 700)
		app.poll_youtube_player()
		app.update_browser_chrome(800, 700)
		assert ui.embedded_browser_control('youtube-thumbnail-0') != unsafe { nil }
		assert os.is_file(app.youtube_thumbnails['jNQXAC9IVRw'].path)
		play := ui.embedded_browser_control('youtube-play-jNQXAC9IVRw')
		assert play != unsafe { nil }
		C.native_test_chrome_click(play)
		directory := app.youtube_player.directory
		assert directory != ''
		settings_object := unsafe { &html.EnvironmentSettingsObject(app.document.relevant_settings_object()) }
		mut event_loop := settings_object.responsible_event_loop()
		deadline := time.sys_mono_now() + u64(15) * time.second
		assert app.media_players.len == 1
		player := app.media_players[0]
		for time.sys_mono_now() < deadline {
			app.poll_youtube_player()
			platform.pump_native_events(0.01)
			app.poll_media_playback()
			event_loop.process()
			if player.frame != none && player.media.current_time() > 0.1 { break }
		}
		assert app.youtube_player.playing, app.youtube_player.message
		frame := player.frame or { panic('no decoded frame') }
		assert frame.width == 48 && frame.height == 32
		assert player.media.current_time() > 0.1
		app.relayout(800, 700)
		assert app.paint_commands.any(it.kind == 'draw_video' && it.video_frame_source != none && it.height > 0)
		assert app.youtube_elements(app.youtube or { panic('missing results') }, 800, 100, 700).frame.y == 400
		assert os.read_file(dir + '/played')!.trim_space() == home + 'watch?v=jNQXAC9IVRw'
		app.update_browser_chrome(800, 700)
		C.native_test_chrome_click(ui.embedded_browser_control('youtube-toggle'))
		assert player.media.paused()
		C.native_test_chrome_click(ui.embedded_browser_control('youtube-mute'))
		assert player.media.muted()
		C.native_test_chrome_click(ui.embedded_browser_control('youtube-close'))
		assert player.handle == unsafe { nil }
		assert !os.exists(directory)
		C.native_test_chrome_click(ui.embedded_browser_control('youtube-play-jNQXAC9IVRw'))
		pending := app.youtube_player.directory
		assert pending != ''
		C.native_test_chrome_click(ui.embedded_browser_control('youtube-close'))
		assert !os.exists(pending)
		assert app.youtube_player.process == none
		app.ctx = unsafe { nil }
		app.history_go(-1)
		assert app.address == home
		app.history_go(1)
		restored := app.youtube or { panic('lost results') }
		assert restored.videos.len == 1
	}
}
