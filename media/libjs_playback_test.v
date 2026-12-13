module main

import browserjs
import dom
import html
import os
import page
import platform
import time

// Match a scripted player that inserts a video, sets its source and calls load.
fn test_libjs_created_video_loads_and_plays_through_the_native_decoder() {
	$if !macos {
		return
	}
	owner := page.Page.create(1)!
	address := dom.URL{value: 'https://created-media.example.test/'}
	document := parse_browser_navigation_document_for_page_with_response_time('<div id="root"></div>',
		address, none, none, unsafe { &dom.Page(owner) }, time.sys_mono_now())
	mut runtime := browserjs.Runtime.create_with_engine(.libjs)
	mut app := &BrowserApp{document: document, js_runtime: runtime}
	defer {
		app.close_media_playback()
		app.js_runtime.close()
	}
	movie := 'file://' + os.join_path(@VMODROOT, 'Tests', 'Browser', 'Native', 'portable-video.mp4')
	source := r'
		globalThis.video = document.createElement("video");
		globalThis.events = [];
		globalThis.result = "pending";
		for (const eventName of ["loadstart", "loadedmetadata", "playing"]) {
			video.addEventListener(eventName, function (event) { events.push(event.type); });
		}
		document.getElementById("root").appendChild(video);
		video.muted = true;
		video.volume = 0.5;
		video.setAttribute("src", "' + movie + r'");
		video.load();
		globalThis.playPromise = video.play();
		playPromise.then(() => { result = "playing"; }, error => { result = error.name; });
	'
	mut messages := []string{}
	run_document_script_sources_with_media_loader(document, address.serialize(), [
		browserjs.ScriptSource{code: source, url: address.serialize()},
	], runtime, browser_fetch_image_request, none, none, fn [app] (element &dom.Element) {
		mut browser := unsafe { &BrowserApp(app) }
		browser.install_media_playback(element)
	}, mut messages)
	assert messages == []
	assert app.media_players.len == 1
	player := app.media_players[0]
	assert player.handle != unsafe { nil }
	assert player.media.current_src() == movie
	assert app.js_runtime.evaluate_host('playPromise instanceof Promise && result === "pending"')! == 'true'
	settings := unsafe { &html.EnvironmentSettingsObject(app.document.relevant_settings_object()) }
	mut event_loop := settings.responsible_event_loop()
	deadline := time.sys_mono_now() + 10 * time.second
	for time.sys_mono_now() < deadline {
		platform.pump_native_events(0.01)
		app.poll_media_playback()
		event_loop.process()
		if player.frame != none && player.media.current_time() > 0.1 { break }
	}
	assert player.media.error() == none
	frame := player.frame or { panic('no decoded video frame') }
	assert frame.width == 48 && frame.height == 32
	assert app.js_runtime.evaluate_host('result')! == 'playing'
	assert app.js_runtime.evaluate_host('!video.paused && video.currentTime > 0')! == 'true'
	assert app.js_runtime.evaluate_host('video.videoWidth + "x" + video.videoHeight')! == '48x32'
	assert app.js_runtime.evaluate_host('video.muted && video.volume === 0.5 && video.duration === 3')! == 'true'
	assert app.js_runtime.evaluate_host('events.slice(-3).join(",")')! == 'loadstart,loadedmetadata,playing'
	assert app.js_runtime.evaluate_host('video.canPlayType("application/vnd.apple.mpegurl")')! == 'maybe'
	assert app.js_runtime.evaluate_host('video.canPlayType("application/dash+xml")')! == ''
	assert app.js_runtime.evaluate_host('video.pause(); video.currentTime = 1; video.paused')! == 'true'
	assert player.media.paused()
}
