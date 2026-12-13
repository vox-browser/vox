module main

import os
import platform
import time

// A history entry retains the results. The current document alone owns the
// process, temporary movie, native decoder and decoded thumbnail identities.
struct YouTubePlayback {
mut:
	id         string
	timeline   YouTubeTimeline
	discussion YouTubeDiscussion
	process    ?&os.Process
	directory  string
	title      string
	message    string
	playing    bool
	paused     bool
	muted      bool
	stream     ?YouTubeStream
}

fn (mut playback YouTubePlayback) close() {
	playback.discussion.close()
	if mut proc := playback.process {
		if proc.is_alive() {
			proc.signal_pgkill()
			proc.wait()
		}
		proc.close()
	}
	if stream := playback.stream {
		stream.scope.cancel()
		stream.scope.release()
	}
	if playback.directory != '' { os.rmdir_all(playback.directory) or {} }
	playback = YouTubePlayback{}
}

fn (mut playback YouTubePlayback) start(video YouTubeVideo) ! {
	if !youtube_video_id(video.id) { return error('Invalid YouTube video.') }
	dir := os.join_path(os.temp_dir(), 'vox-youtube-${os.getpid()}-${time.sys_mono_now()}')
	command := youtube_stream_command(video.id, dir)!
	os.mkdir(dir, mode: 0o700) or { return error('Could not create the temporary video directory.') }
	mut proc := os.new_process(command[0])
	proc.set_args(command[1..])
	proc.use_pgroup = true
	proc.run()
	if proc.pid <= 0 {
		proc.close()
		os.rmdir_all(dir) or {}
		return error('Could not start yt-dlp.')
	}
	playback.process = proc
	playback.directory = dir
	playback.id = video.id
	playback.timeline.duration = youtube_duration_seconds(video.duration_string)
	playback.title = video.title
	playback.message = 'Buffering video…'
}

fn (mut app BrowserApp) close_youtube_video() {
	if app.youtube_player.playing && app.media_players.len > 0 {
		mut player := app.media_players[0]
		mut media := player.media
		media.pause()
		mut element := player.element
		element.remove_attribute('src')
		media.load() or {}
		player.close()
		player.local_playlist = ''
	}
	app.youtube_player.close()
}

fn (mut app BrowserApp) youtube_video_action(event string, page &YouTubePage) {
	if event == 'youtube-close' {
		app.close_youtube_video()
		return
	}
	if app.media_players.len == 0 {
		app.youtube_player.message = 'This build does not support MP4 playback.'
		return
	}
	mut media := app.media_players[0].media
	if event.starts_with('youtube-play-') {
		id := event.all_after('youtube-play-')
		for video in page.videos {
			if video.id != id { continue }
			app.close_youtube_video()
			app.youtube_player.start(video) or { app.youtube_player.message = err.msg() }
			return
		}
	}
	if !app.youtube_player.playing { return }
	match event {
		'youtube-toggle' {
			if media.paused() { media.play_from_user_interaction() } else { media.pause() }
		}
		'youtube-back' { app.youtube_seek(app.youtube_player.timeline.position - 10) }
		'youtube-forward' { app.youtube_seek(app.youtube_player.timeline.position + 10) }
		'youtube-mute' { media.set_muted(!media.muted()) }
		else { return }
	}
	app.youtube_player.paused = media.paused()
	app.youtube_player.muted = media.muted()
}

fn (mut app BrowserApp) poll_youtube_player() {
	page := app.youtube or { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut state := app.browser_ui()
	app.poll_youtube_thumbnails(page)
	mut playback := &app.youtube_player
	if playback.directory == '' { return }
	if mut proc := playback.process {
		if proc.is_alive() {
			$if macos {
				C.native_wake_browser_after(150)
			}
		} else {
			proc.wait()
			code := proc.code
			proc.close()
			playback.process = none
			if code != 0 {
				app.close_youtube_video()
				playback.message = 'Could not load this video. Check yt-dlp and FFmpeg.'
				state.version++
				return
			}
		}
	}
	if !playback.playing {
		// FFmpeg renames the playlist after the first complete segment.
		// The producer normally stays alive long after playback begins.
		path := os.join_path(playback.directory, 'stream.mp4')
		if !os.is_file(path) || os.file_size(path) == 0 {
			if playback.process == none {
				playback.close()
				playback.message = 'Video unavailable. Live streams are unsupported.'
				state.version++
			}
			return
		}
		state.version++
		mut player := app.media_players[0]
		mut element := player.element
		stream := start_youtube_stream(playback.directory) or {
			playback.close()
			playback.message = 'Could not start the local video stream.'
			return
		}
		playback.stream = stream
		player.local_playlist = stream.url
		element.set_attribute_value('src', stream.url)
		mut media := player.media
		// A user selected Play through the browser controls. Use the same
		// internal play steps as a native media control.
		media.set_muted(false)
		media.play_from_user_interaction()
		playback.playing = true
		playback.discussion.start(playback.id, playback.directory) or {
			playback.discussion.message = 'Comments unavailable.'
		}
		playback.message = ''
	}
	if playback.playing {
		if playback.discussion.poll(playback.id, playback.directory) {
			details := playback.discussion.details
			if details.title != '' { playback.title = details.title }
			if details.duration > 0 { playback.timeline.duration = details.duration }
			state.version++
		}
		app.poll_youtube_timeline()
		media := app.media_players[0].media
		if media.error() != none {
			app.close_youtube_video()
			app.youtube_player.message = 'Vox could not decode this video.'
			state.version++
		} else if playback.paused != media.paused() {
			playback.paused = media.paused()
			state.version++
		}
	}
}
