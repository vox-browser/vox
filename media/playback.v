module main

import dom
import html
$if macos || (linux && vox_gstreamer ?) {
	import math
}
import painting
import os
import platform

const retain_native_media_paint = os.getenv('VOX_RETAIN_NATIVE_MEDIA_PAINT') != ''
const retained_native_media_paint_diagnostics = os.getenv('VOX_RETAINED_NATIVE_MEDIA_PAINT_DIAGNOSTICS') != ''
// A decoded frame can advance the playback clock while repeating its pixels.
// Keep the visual identity in that case; preserve all ordinary media callbacks.
const skip_equal_native_video_writes = os.getenv('VOX_DISABLE_EQUAL_NATIVE_VIDEO_REUSE') == ''
const equal_native_video_write_diagnostics = os.getenv('VOX_EQUAL_NATIVE_VIDEO_WRITES_DIAGNOSTICS') != ''

$if macos {
	fn C.native_scroll_raster_diagnostic_time() f64
}

#flag darwin -framework CoreVideo
#flag darwin -framework CoreMedia

$if linux && vox_gstreamer ? {
	#pkgconfig gstreamer-app-1.0 gstreamer-video-1.0
	#include "@VMODROOT/native/include/native_media_linux.h"
	fn C.vox_linux_media_supports_mp4() i32
	fn C.vox_linux_media_release_frame(voidptr)
}

fn C.native_media_open(&char) voidptr
fn C.native_media_can_play_type(&char) i32
fn C.native_media_open_webm(&char) voidptr
fn C.native_media_supports_webm() i32
fn C.native_media_close(voidptr)
fn C.native_media_status(voidptr) i32
fn C.native_media_error(voidptr) &char
fn C.native_media_time(voidptr) f64
fn C.native_media_ended(voidptr) i32
fn C.native_media_take_ended(voidptr) i32
fn C.native_media_duration(voidptr) f64
fn C.native_media_audio(voidptr) i32
fn C.native_media_width(voidptr) i32
fn C.native_media_height(voidptr) i32
fn C.native_media_buffer_count(voidptr) i32
fn C.native_media_buffer_edge(voidptr, i32, i32) f64
fn C.native_media_buffering(voidptr) i32
fn C.native_media_play(voidptr, f64)
fn C.native_media_pause(voidptr)
fn C.native_media_volume(voidptr, f64)
fn C.native_media_seek(voidptr, f64, i32)
fn C.native_media_copy_frame(voidptr, &i32, &i32) &u8
fn C.native_media_frame_planes(voidptr, &i32, &i32) &u8
fn C.native_media_free_frame(&u8)

// Both top-level sessions and hosted documents own this service. It manages
// native playback only; closing it never destroys its document or rendering.
@[heap]
struct BrowserMediaOwner {
mut:
	media_document                  &dom.Document = unsafe { nil }
	closed                          bool
	retiring                        bool
	media_players                   []&BrowserMediaPlayback
	stationary_media_revision_owner u64
	stationary_media_revision_count u64
}

fn new_browser_media_owner(document &dom.Document) &BrowserMediaOwner {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	return &BrowserMediaOwner{ media_document: document }
}

fn (owner &BrowserMediaOwner) owns(element &dom.Element) bool {
	return !owner.closed && !owner.retiring && owner.media_document != unsafe { nil }
		&& voidptr(element.document()) == voidptr(owner.media_document)
}

@[heap]
struct BrowserMediaPlayback {
	media   &html.HTMLMediaElement
	element &dom.Element
mut:
	handle          voidptr
	metadata_loaded bool
	retired         bool
	frame           ?&painting.MediaVideoFrame
	mime_type       string = 'video/mp4'
	pending_stage ?&MediaStage
	resource_directory string
	local_playlist string
}

fn browser_native_media_type(type_ string) html.CanPlayTypeResult {
	essence := type_.all_before(';').trim_space().to_lower()
	$if linux && vox_gstreamer ? {
		return if essence == 'video/mp4' && C.vox_linux_media_supports_mp4() != 0 { .maybe } else { .empty }
	}
	if essence in ['audio/ogg','application/ogg'] {
		$if macos { if C.native_media_can_play_type(type_.str) != 0 { return .maybe } }
		return .empty
	}
	if essence == 'video/webm' {
		$if macos {
			if C.native_media_supports_webm() != 0 && browser_webm_video_codecs_supported(type_) {
				return .maybe
			}
		}
		return .empty
	}
	if essence !in ['video/mp4', 'video/quicktime', 'audio/mp4', 'audio/x-m4a', 'audio/aac',
		'audio/mpeg', 'audio/mp3', 'audio/wav', 'audio/x-wav', 'audio/flac',
		'application/vnd.apple.mpegurl',
		'application/x-mpegurl', 'audio/mpegurl', 'audio/x-mpegurl'] {
		return .empty
	}
	return .maybe
}

fn (mut player BrowserMediaPlayback) close() {
	player.cancel_stage()
	$if macos || (linux && vox_gstreamer ?) {
		if player.handle != unsafe { nil } { C.native_media_close(player.handle) }
	}
	player.handle = unsafe { nil }
	if player.resource_directory != '' {
		os.rmdir_all(player.resource_directory) or {}
		player.resource_directory = ''
	}
	player.frame = none
	player.metadata_loaded = false
}

fn (player &BrowserMediaPlayback) ranges() []html.MediaBufferedRange {
	mut ranges := []html.MediaBufferedRange{}
	if player.retired { return ranges }
	$if macos || (linux && vox_gstreamer ?) {
		if player.handle == unsafe { nil } { return ranges }
		for index in 0 .. int(C.native_media_buffer_count(player.handle)) {
			ranges << html.MediaBufferedRange{
				start: C.native_media_buffer_edge(player.handle, i32(index), 0)
				end:   C.native_media_buffer_edge(player.handle, i32(index), 1)
			}
		}
	}
	return ranges
}

fn (mut player BrowserMediaPlayback) update_frame(pixels &u8, width int, height int) bool {
	return player.update_frame_with_pixel_reuse(pixels, width, height, skip_equal_native_video_writes)
}

fn (mut player BrowserMediaPlayback) update_frame_with_pixel_reuse(pixels &u8, width int,
	height int, reuse_equal_pixels bool) bool {
	// Reuse the pixel storage between frames, including in the prealloc build.
	// The document is invalidated below before retained painting reads it again.
	mut previous_generation := u64(0)
	if mut frame := player.frame {
		previous_generation = frame.generation
		if mut bitmap := frame.rgba_bitmap {
			if bitmap.width == width && bitmap.height == height {
				if reuse_equal_pixels && bitmap.data.len > 0
					&& unsafe { vmemcmp(bitmap.data.data, pixels, bitmap.data.len) == 0 } {
					$if macos {
						if equal_native_video_write_diagnostics {
							eprintln('VOX_EQUAL_NATIVE_VIDEO_WRITE reused=1 bytes=${bitmap.data.len} generation=${frame.generation} t_us=${C.native_scroll_raster_diagnostic_time():.3f}')
						}
					}
					return true
				}
				unsafe { vmemcpy(bitmap.data.data, pixels, bitmap.data.len) }
				// New pixels behind the same frame object: retained-paint
				// consumers identify them by this counter.
				frame.generation++
				return true
			}
		}
	}
	mut bytes := []u8{len: width * height * 4}
	unsafe { vmemcpy(bytes.data, pixels, bytes.len) }
	mut created := painting.MediaVideoFrame.from_bitmap(&dom.Bitmap_{
		width:                    width
		height:                   height
		pitch:                    width * 4
		data:                     bytes
		alpha_type:               $if linux { u8(3) } $else { u8(0) }
		native_rows_are_top_down: true
	})
	created.generation = previous_generation + 1
	player.frame = created
	return false
}

// Same-size decoded frames update the retained VideoFrameSource in place.
// Preserve every ordinary pixel invalidation, including the full document
// revision, but do not rebuild unchanged geometry and paint transport.
fn (mut app BrowserApp) invalidate_native_media_frame(mut document dom.Document, stable bool) {
	mut session := app.document_session()
	mut owner := session.media_owner()
	owner.invalidate_native_media_frame(mut document, stable, app.paint_generation)
}

fn (mut owner BrowserMediaOwner) invalidate_native_media_frame(mut document dom.Document, stable bool,
	paint_generation u64) {
	if owner.closed || owner.retiring { return }
	if retain_native_media_paint && stable {
		if owner.media_document != unsafe { nil } && voidptr(&document) == voidptr(owner.media_document) {
			identity := u64(document.unique_id().value())
			if owner.stationary_media_revision_owner != identity {
				owner.stationary_media_revision_owner = identity
				owner.stationary_media_revision_count = 0
			}
			owner.stationary_media_revision_count++
		}
		document.set_needs_repaint_with_invalidation(.no)
		if retained_native_media_paint_diagnostics {
			eprintln('VOX_RETAINED_NATIVE_MEDIA_PAINT generation=${paint_generation}')
		}
		return
	}
	document.set_needs_repaint_with_invalidation(.paint_commands)
}

fn (mut app BrowserApp) install_media_playback(element &dom.Element) {
	mut session := app.document_session()
	session.install_media_playback(element)
}

fn (mut session DocumentSession) install_media_playback(element &dom.Element) {
	if session.state == .retired { return }
	mut owner := session.media_owner()
	owner.install_media_playback(element)
}

fn (mut owner BrowserMediaOwner) install_media_playback(element &dom.Element) {
	if !owner.owns(element) { return }
	install_video_poster_fetch_hook(element)
	$if macos || (linux && vox_gstreamer ?) {
		if !element.is_html_element() || element.local_name() !in ['audio', 'video'] { return }
		mut media := html.html_media_element_for_dom_element(element) or { return }
		owner.install_native_media_player(element)
		// Parsed and fragment-parsed owners only now have a media model, after
		// their src attribute and insertion; run the skipped selection.
		media.queue_resource_selection_if_connected_and_empty()
	}
}

fn (mut app BrowserApp) install_native_media_player(element &dom.Element) {
	mut session := app.document_session()
	session.install_native_media_player(element)
}

fn (mut session DocumentSession) install_native_media_player(element &dom.Element) {
	if session.state == .retired { return }
	mut owner := session.media_owner()
	owner.install_native_media_player(element)
}

fn (mut owner BrowserMediaOwner) install_native_media_player(element &dom.Element) {
	if !owner.owns(element) { return }
	$if macos || (linux && vox_gstreamer ?) {
		mut media := html.html_media_element_for_dom_element(element) or { return }
		for player in owner.media_players {
			if voidptr(player.media) == voidptr(media) { return }
		}
		player := &BrowserMediaPlayback{ media: media, element: element }
		owner.media_players << player
		media.set_playback_manager_hooks(html.MediaPlaybackManagerHooks{
			can_play_type:       browser_native_media_type
			reset:               fn [player] () {
				if player.retired { return }
				mut p := unsafe { &BrowserMediaPlayback(player) }
				p.close()
			}
			play:                fn [player] () {
				if player.retired { return }
				C.native_media_play(player.handle, player.media.playback_rate())
			}
			pause:               fn [player] () {
				if player.retired { return }
				C.native_media_pause(player.handle)
			}
			set_volume:          fn [player] (volume f64) {
				if player.retired { return }
				C.native_media_volume(player.handle, volume)
			}
			set_playback_rate:   fn [player] (rate f32) {
				if player.retired { return }
				if !player.media.paused() { C.native_media_play(player.handle, rate) }
			}
			seek:                fn [player] (seconds f64, mode html.MediaPlaybackSeekMode) {
				if player.retired { return }
				C.native_media_seek(player.handle, seconds, if mode == .accurate {
					i32(0)
				} else {
					i32(1)
				})
			}
			current_time:        fn [player] () f64 {
				if player.retired { return 0 }
				return C.native_media_time(player.handle)
			}
			has_ended:           fn [player] () bool {
				return !player.retired && C.native_media_ended(player.handle) != 0
			}
			current_video_frame: fn [player] () ?&painting.MediaVideoFrame {
				if player.retired { return none }
				return player.frame
			}
			buffered_ranges:     fn [player] () []html.MediaBufferedRange { return player.ranges() }
		})
		media.set_fetch_hook(fn [player] (source dom.URL, _ u64) !html.MediaResourceResponse {
			if player.retired { return error('Media owner is closed') }
			mut p := unsafe { &BrowserMediaPlayback(player) }
			p.close()
			p.mime_type = if browser_media_source_is_webm(source, p.element) {
				'video/webm'
			} else {
				'video/mp4'
			}
			p.handle = p.open_resource(source)!
			if p.handle == unsafe { nil } && p.pending_stage == none {
				p.close()
				return error('Unsupported native media URL')
			}
			$if macos { C.native_wake_browser_after(16) }
			$if linux { if p.handle != unsafe { nil } { C.native_media_volume(p.handle, p.media.effective_media_volume()) } }
			return html.MediaResourceResponse{ mime_type: p.mime_type, metadata_pending: true }
		})
	}
}

fn (mut player BrowserMediaPlayback) open_resource(source dom.URL) !voidptr {
	$if macos || (linux && vox_gstreamer ?) {
		document_url := player.element.document().url.serialize()
		$if macos {
			if player.mime_type == 'video/webm' { return browser_open_webm_resource(source, document_url)! }
		}
		// Only the exact playlist created by this player is local. All
		// upstream traffic remains the downloader's responsibility.
		if player.local_playlist != '' && source.serialize() == player.local_playlist {
			return C.native_media_open(player.local_playlist.str)
		}
		if browser_media_requires_browser_transport(source) {
			player.pending_stage = new_media_stage(source.serialize(), document_url)
			return unsafe { nil }
		}
		return C.native_media_open(source.serialize().str)
	}
	return error('Native media playback is unavailable')
}

fn (mut app BrowserApp) install_document_media_playback() {
	mut session := app.document_session()
	session.install_document_media_playback()
}

fn (mut session DocumentSession) install_document_media_playback() {
	if session.state == .retired { return }
	mut owner := session.media_owner()
	owner.install_document_media_playback()
}

fn (mut owner BrowserMediaOwner) install_document_media_playback() {
	if owner.closed || owner.retiring || owner.media_document == unsafe { nil } { return }
	// Media inserted after load (innerHTML, script-moved parsed fragments) may
	// never get a script wrapper, so configure it from its insertion steps.
	mut document := owner.media_document
	document.set_media_element_inserted_hook(fn [owner] (element &dom.Element) {
		if owner.closed || owner.retiring { return }
		// Materializing the owner can build its controls shadow tree, so do not
		// mutate the tree from inside the insertion steps.
		html.queue_an_element_task(element, .dom_manipulation, fn [owner, element] () {
			mut media_owner := unsafe { &BrowserMediaOwner(owner) }
			if !media_owner.owns(element) || !element.as_node().is_connected() {
				return
			}
			media_owner.install_media_playback(element)
		})
	})
	root := unsafe { &dom.ParentNode(owner.media_document) }
	list := root.query_selector_all('audio,video') or { return }
	for index in 0 .. list.length() {
		node := list.item(index) or { continue }
		element := node.as_element() or { continue }
		owner.install_media_playback(element)
	}
}

fn (mut app BrowserApp) close_media_playback() {
	mut session := app.document_session()
	session.close_media_playback()
}

fn (mut session DocumentSession) close_media_playback() {
	mut owner := session.media_owner()
	owner.close()
}

fn (mut owner BrowserMediaOwner) close() {
	if owner.closed { return }
	owner.begin_retirement()
	owner.closed = true
	for mut player in owner.media_players { player.close() }
	owner.media_players = []&BrowserMediaPlayback{}
	owner.media_document = unsafe { nil }
	owner.stationary_media_revision_owner = 0
	owner.stationary_media_revision_count = 0
}

// Stop callback work at the owning document's retirement boundary. Actual
// handle closure stays ordered with realm/loader cleanup in that owner.
fn (mut owner BrowserMediaOwner) begin_retirement() {
	owner.retiring = true
	for mut player in owner.media_players {
		player.retired = true
		player.cancel_stage()
	}
}

fn (mut app BrowserApp) poll_media_playback() {
	mut session := app.document_session()
	mut owner := session.media_owner()
	owner.poll_media_playback(app.paint_generation)
}

fn (mut owner BrowserMediaOwner) poll_media_playback(paint_generation u64) {
	if owner.closed || owner.retiring { return }
	$if macos || (linux && vox_gstreamer ?) {
		// Bound simultaneous whole-file downloads per document.
		mut active := 0
		for player in owner.media_players {
			if stage := player.pending_stage {
				if stage.started { active++ }
			}
		}
		for mut player in owner.media_players {
			if owner.closed || owner.retiring { return }
			if player.retired { continue }
			mut media := player.media
			if mut stage := player.pending_stage {
				if !stage.started && active < 4 {
					stage.start()
					active++
				}
				if stage.results.len == 0 { continue }
				active--
				result := <-stage.results
				player.pending_stage = none
				stage.scope.release()
				if result.failure == '' {
					player.resource_directory = result.resource.directory
					player.handle = C.native_media_open(result.resource.url.str)
				}
				if player.handle == unsafe { nil } {
					player.close()
					media.handle_media_source_failure(media.take_pending_play_promises(),
						if result.failure == '' { 'Unsupported native media URL' } else { result.failure })
					continue
				}
				C.native_media_volume(player.handle, media.effective_media_volume())
			}
			if player.handle == unsafe { nil } { continue }
			status := C.native_media_status(player.handle)
			if status < 0 {
				message := C.native_media_error(player.handle)
				media.handle_media_source_failure(media.take_pending_play_promises(), if message == unsafe { nil } {
					'Native media playback failed'
				} else {
					unsafe { cstring_to_vstring(message).clone() }
				})
				continue
			}
			if status == 0 {
				$if macos { C.native_wake_browser_after(16) }
				continue
			}
			if !player.metadata_loaded {
				player.metadata_loaded = true
				width := C.native_media_width(player.handle)
				height := C.native_media_height(player.handle)
				duration := C.native_media_duration(player.handle)
				media.complete_pending_media_resource(html.MediaResourceResponse{
					mime_type:    player.mime_type
					duration:     duration
					buffered_end: if math.is_finite(duration) { duration } else { 0 }
					audio_tracks: if C.native_media_audio(player.handle) != 0 {
						[html.MediaTrackMetadata{ identifier: 1, name: 'Audio' }]
					} else {
						[]html.MediaTrackMetadata{}
					}
					video_tracks: if width > 0 && height > 0 {
						[html.MediaTrackMetadata{ identifier: 2, name: 'Video', pixel_width: u32(width), pixel_height: u32(height) }]
					} else {
						[]html.MediaTrackMetadata{}
					}
				})
				if !media.paused() { C.native_media_play(player.handle, media.playback_rate()) }
			}
			mut width := i32(0)
			mut height := i32(0)
			pixels := C.native_media_copy_frame(player.handle, &width, &height)
			if pixels != unsafe { nil } {
				previous_generation := if frame := player.frame { frame.generation } else { u64(0) }
				stable := player.update_frame(pixels, int(width), int(height))
				$if macos {
					mut plane_format := i32(0)
					mut plane_length := i32(0)
					planes := C.native_media_frame_planes(player.handle, &plane_format, &plane_length)
					player.update_frame_planes(planes, int(plane_length), int(plane_format), previous_generation)
					C.native_media_free_frame(pixels)
				} $else $if linux && vox_gstreamer ? {
					C.vox_linux_media_release_frame(player.handle)
				}
				mut document := media.document() or { continue }
				owner.invalidate_native_media_frame(mut document, stable, paint_generation)
			}
			media.on_playback_manager_state_change(C.native_media_buffering(player.handle) != 0)
			ended := C.native_media_take_ended(player.handle) != 0
			if ended {
				duration := C.native_media_duration(player.handle)
				if math.is_finite(duration) && duration != media.duration() {
					media.set_duration(duration)
				}
			}
			media.update_video_frame_and_timeline()
			if ended { media.reached_end_of_media_playback() }
			if !media.paused() { media.time_marches_on(.normal_playback) }
			// Continue polling while paused as well: loading, seeks and new frames
			// must complete without a playing clock or a JavaScript timer.
			$if macos { C.native_wake_browser_after(if media.paused() { 100 } else { 16 }) }
		}
	}
}
