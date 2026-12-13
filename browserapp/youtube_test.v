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
	#include "@VMODROOT/native/include/native_browser_bookmarks_test_darwin.h"
	fn C.native_test_bookmark_capture(control voidptr, path &char)
	fn C.native_test_bookmark_has_favicon(control voidptr) int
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
		ffmpeg := youtube_tool('ffmpeg')!
		os.setenv('PATH', dir + ':' + path, true)
		movie := os.join_path(@VMODROOT, 'Tests', 'Browser', 'Native', 'portable-video.mp4')
		// The producer deliberately withholds the final segments and ENDLIST
		// until the test has observed actual playback of the growing playlist.
		os.write_file(dir + '/yt-dlp', '#!/bin/sh
set -eu
out="$2"
while [ "$#" -gt 0 ]; do
	if [ "$1" = "--print-to-file" ]; then
		echo \'{"id":"jNQXAC9IVRw","title":"Example","duration":14,"comments":[{"author":"@viewer","text":"This is a comment."}]}\' > "$3"
		exit 0
	fi
	last="$1"
	shift
done
case "$last" in
ytsearch*) echo "$last" > "${dir}/query"; echo \'{"id":"jNQXAC9IVRw","title":"Example"}\' ;;
*)
echo "$last" > "${dir}/played"
cd "$out"
"${ffmpeg}" -loglevel error -stream_loop 6 -i "${movie}" -c copy -f hls -hls_time 2 -hls_playlist_type event -hls_segment_filename "stream%d.ts" full.m3u8
sed \'/stream4.ts/,\$d\' full.m3u8 | sed \'\$d\' > pending
mv pending stream.mp4
while [ ! -e finish ]; do sleep 0.1; done
mv full.m3u8 stream.mp4 ;;
esac
')!
		os.chmod(dir + '/yt-dlp', 0o755)!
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
		primary := 'https://i.ytimg.com/vi/jNQXAC9IVRw/mqdefault.jpg'
		app.resource_cache[primary] = PreloadedResource{ url: primary, error: 'thumbnail unavailable' }
		thumb := 'https://img.youtube.com/vi/jNQXAC9IVRw/mqdefault.jpg'
		app.resource_cache[thumb] = PreloadedResource{ url: thumb, body: base64.decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=').bytestr(), request_type: 'image' }
		if jpeg_path := os.getenv_opt('VOX_YOUTUBE_TEST_JPEG') {
			app.resource_cache[thumb] = PreloadedResource{ url: thumb, body: os.read_file(jpeg_path)!, request_type: 'image' }
		}
		app.ctx = gg.new_context(native_rendering: true, width: 800, height: 700)
		app.poll_youtube_player()
		app.update_browser_chrome(800, 700)
		assert ui.embedded_browser_control('youtube-thumbnail-0') != unsafe { nil }
		assert C.native_test_bookmark_has_favicon(ui.embedded_browser_control('youtube-thumbnail-0')) != 0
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
		assert app.youtube_player.process != none
		assert player.local_playlist.starts_with('http://127.0.0.1:')
		assert !os.read_file(os.join_path(directory, 'stream.mp4'))!.contains('#EXT-X-ENDLIST')
		frame := player.frame or { panic('no decoded frame') }
		assert frame.width == 48 && frame.height == 32
		assert player.media.current_time() > 0.1
		app.relayout(800, 700)
		assert app.paint_commands.any(it.kind == 'draw_video' && it.video_frame_source != none && it.height > 0)
		assert app.youtube_elements(app.youtube or { panic('missing results') }, 800, 100, 700).frame.y == 400
		assert os.read_file(dir + '/played')!.trim_space() == home + 'watch?v=jNQXAC9IVRw'
		app.update_browser_chrome(800, 700)
		assert ui.text('youtube-comment-0') == 'This is a comment.'
		assert ui.text('youtube-author-0') == '@viewer'
		assert ui.embedded_browser_control('youtube-seek') != unsafe { nil }
		if capture_path := os.getenv_opt('VOX_YOUTUBE_CAPTURE') {
			C.native_test_bookmark_capture(ui.embedded_browser_control('youtube-client'), capture_path.str)
		}
		C.native_test_chrome_click(ui.embedded_browser_control('youtube-toggle'))
		assert player.media.paused()
		ui.set_slider_value('youtube-seek', 10.0)
		browser_ui_event('youtube-seek')
		assert app.youtube_player.timeline.position == 10.0
		assert app.youtube_player.timeline.pending
		os.write_file(os.join_path(directory, 'finish'), '')!
		for _ in 0 .. 500 {
			app.poll_youtube_player()
			if app.youtube_player.process == none { break }
			time.sleep(10 * time.millisecond)
		}
		assert app.youtube_player.process == none && app.youtube_player.playing
		seek_deadline := time.sys_mono_now() + u64(15) * time.second
		for time.sys_mono_now() < seek_deadline {
			platform.pump_native_events(0.02)
			app.poll_media_playback()
			app.poll_youtube_player()
			event_loop.process()
			if !app.youtube_player.timeline.pending && !player.media.seeking()
				&& player.media.current_playback_position() > 9.8 {
				break
			}
		}
		assert player.media.paused()
		assert player.media.current_playback_position() > 9.8 && player.media.current_playback_position() < 10.2
		app.update_browser_chrome(640, 700)
		C.native_test_chrome_click(ui.embedded_browser_control('youtube-discussion'))
		assert ui.text('youtube-author-0') == '@viewer'
		C.native_test_chrome_click(ui.embedded_browser_control('youtube-toggle'))
		assert !player.media.paused()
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

fn test_youtube_stream_exposes_only_published_files_for_this_player() {
	assert youtube_stream_file('/abc/stream.m3u8', '/abc/')? == 'stream.mp4'
	assert youtube_stream_file('/abc/stream10.ts', '/abc/')? == 'stream10.ts'
	for name in ['/other/stream0.ts', '/abc/stream0.ts.tmp', '/abc/stream.mp4', '/abc/../stream1.ts',
		'/abc/stream.ts'] {
		assert youtube_stream_file(name, '/abc/') == none
	}
}

fn test_youtube_duration_and_video_specific_comments() {
	assert youtube_duration_label('36') == '0:36'
	assert youtube_duration_label('4:46') == '4:46'
	assert youtube_duration_seconds('1:01:02') == 3662
	assert youtube_duration_seconds('LIVE') == 0
	data := '{"id":"jNQXAC9IVRw","comments":[{"author":"@viewer","text":"  Nice!  "},{"text":"  "}]}'
	details := youtube_details(data, 'jNQXAC9IVRw')!
	assert details.comments.len == 1
	assert details.comments[0].text == 'Nice!'
	if _ := youtube_details(data, 'abcdefghijk') {
		assert false
	}
}
