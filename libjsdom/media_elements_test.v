// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import html
import libjs

fn test_media_element_members_use_native_state_and_reject_invalid_play_calls() {
	address := dom.URL{value: 'https://media.example.test/'}
	document := html.parse_navigation_document('<audio id="track"></audio>', address,
		address.origin(), none)!
	element := document.get_element_by_id('track')?
	mut media := html.html_media_element_for_dom_element(element)?
	media.set_playback_manager_hooks(html.MediaPlaybackManagerHooks{
		buffered_ranges: fn () []html.MediaBufferedRange {
			return [html.MediaBufferedRange{start: 1.25, end: 3.75}]
		}
	})
	mut vm := libjs.VM.create()
	libjs.create_simple_execution_context(mut vm)
	mut host := Host.create(vm, vm.realm(), document, Hooks{})!
	defer { host.close() }
	mut script := libjs.Script.parse(r'
		var audio = document.getElementById("track");
		var video = document.createElement("video");
		audio.volume = 0.25;
		video.muted = true;
		var badVolume;
		try { audio.volume = 2; } catch (error) { badVolume = error; }
		var badPlay;
		var rejected = HTMLMediaElement.prototype.play.call({});
		rejected.catch(error => { badPlay = error; });
		var blockedPlay;
		audio.play().catch(error => { blockedPlay = error; });
		var ranges = audio.buffered;
		var badIndex;
		try { ranges.end(1); } catch (error) { badIndex = error; }
		audio instanceof HTMLMediaElement && video instanceof HTMLMediaElement &&
			audio.volume === 0.25 && !audio.muted && video.muted && video.volume === 1 &&
			video.videoWidth === 0 && video.videoHeight === 0 &&
			badVolume instanceof DOMException && badVolume.name === "IndexSizeError" &&
			rejected instanceof Promise && ranges instanceof TimeRanges &&
			ranges.length === 1 && ranges.start(0) === 1.25 && ranges.end(0) === 3.75 &&
			badIndex instanceof DOMException && badIndex.name === "IndexSizeError"
	', vm.realm(), 'media-elements.js', unsafe { nil })!
	assert vm.run_with_limits(mut script, libjs.ExecutionLimits{})!.as_bool()
	vm.run_queued_promise_jobs()
	media.set_playback_manager_hooks(html.MediaPlaybackManagerHooks{})
	mut result := libjs.Script.parse(r'
		badPlay instanceof TypeError && blockedPlay instanceof DOMException &&
		blockedPlay.name === "NotAllowedError" && audio.buffered.length === 0 &&
		audio.buffered !== ranges && ranges.length === 1 && ranges.end(0) === 3.75
	', vm.realm(), 'media-elements.js', unsafe { nil })!
	assert vm.run_with_limits(mut result, libjs.ExecutionLimits{})!.as_bool()
	assert host.stream_promises.len == 0
}
