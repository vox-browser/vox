module main

import math
import time
import ui

$if macos {
	fn C.native_media_seekable_end(voidptr) f64
}

struct YouTubeTimeline {
mut:
	position    f64
	duration    f64
	available   f64
	pending     bool
	next_poll   u64
	last_second int = -1
	was_pending bool
}

fn youtube_duration_seconds(value string) f64 {
	parts := value.split(':')
	if parts.len > 3 { return 0 }
	mut seconds := 0
	for part in parts {
		if part == '' || part.len > 6 || !part.bytes().all(it.is_digit()) { return 0 }
		seconds = seconds * 60 + part.int()
	}
	return f64(seconds)
}

fn youtube_timestamp(seconds f64) string {
	total := int(seconds)
	m := total / 60
	s := total % 60
	return if m >= 60 { '${m / 60}:${m % 60:02d}:${s:02d}' } else { '${m}:${s:02d}' }
}

fn youtube_duration_label(value string) string {
	seconds := youtube_duration_seconds(value)
	return if seconds > 0 { youtube_timestamp(seconds) } else { value }
}

fn (timeline &YouTubeTimeline) clock() string {
	end := if timeline.duration > 0 { youtube_timestamp(timeline.duration) } else { '–:––' }
	return youtube_timestamp(timeline.position) + ' / ' + end
}

fn (playback &YouTubePlayback) display_title() string {
	return if playback.timeline.pending {
		'Buffering…  ' + playback.title
	} else {
		playback.title
	}
}

fn (mut app BrowserApp) youtube_seek(seconds f64) {
	mut timeline := &app.youtube_player.timeline
	if !app.youtube_player.playing || app.media_players.len == 0 || timeline.duration <= 0
		|| !math.is_finite(seconds) {
		return
	}
	timeline.position = math.clamp(seconds, 0.0, timeline.duration)
	timeline.pending = true
	timeline.next_poll = 0
	app.poll_youtube_timeline()
	request_browser_frame()
}

// The native duration of an EVENT playlist is indefinite until ENDLIST.
// Keep the user's target while new segments arrive. Seeking outside the
// published range immediately would silently clamp to the old live edge.
fn (mut app BrowserApp) poll_youtube_timeline() {
	mut timeline := &app.youtube_player.timeline
	now := time.sys_mono_now()
	if now < timeline.next_poll { return }
	timeline.next_poll = now + u64(150 * time.millisecond)
	player := app.media_players[0]
	if !player.metadata_loaded || player.handle == unsafe { nil } { return }
	mut media := player.media
	mut available := 0.0
	mut duration := media.duration()
	$if macos || (linux && vox_gstreamer ?) {
		duration = C.native_media_duration(player.handle)
	}
	if math.is_finite(duration) && duration > 0 {
		available = duration
		if media.duration() != duration { media.set_duration(duration) }
		if timeline.duration != duration {
			timeline.duration = duration
			mut state := app.browser_ui()
			state.version++
		}
	} else {
		$if macos {
			available = C.native_media_seekable_end(player.handle)
		}
	}
	if math.is_finite(available) && available > 0 && available != timeline.available {
		media.set_seekable_prefix(available)
		timeline.available = available
	}
	if timeline.pending {
		timeline.position = math.min(timeline.position, timeline.duration)
		if timeline.available > 0 && timeline.position <= timeline.available {
			media.seek_from_media_controls(timeline.position)
			timeline.pending = false
		}
	} else if !media.seeking() {
		position := media.current_playback_position()
		if math.is_finite(position) { timeline.position = math.max(0.0, position) }
	}
	// Updating the two live values directly keeps scroll positions, keyboard
	// focus and the thumbnail views intact during playback.
	$if vox_ui2 ? {
		ui.set_slider_value('youtube-seek', timeline.position)
		if timeline.last_second != int(timeline.position) {
			timeline.last_second = int(timeline.position)
			ui.set_text('youtube-time', timeline.clock())
		}
		if timeline.was_pending != timeline.pending {
			timeline.was_pending = timeline.pending
			ui.set_text('youtube-playing', app.youtube_player.display_title())
		}
	}
}
