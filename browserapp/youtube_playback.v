module main

import net.urllib
import os
import platform
import time

// A history entry retains the results. The current document alone owns the
// process, temporary movie, native decoder and decoded thumbnail identities.
struct YouTubePlayback {
mut:
	process     ?&os.Process
	directory   string
	title       string
	message     string
	playing     bool
	paused      bool
	muted       bool
	next_update u64
}

fn (mut playback YouTubePlayback) close() {
	if mut proc := playback.process {
		if proc.is_alive() {
			proc.signal_pgkill()
			proc.wait()
		}
		proc.close()
	}
	if playback.directory != '' { os.rmdir_all(playback.directory) or {} }
	playback = YouTubePlayback{}
}

fn (mut playback YouTubePlayback) start(video YouTubeVideo) ! {
	if !youtube_video_id(video.id) { return error('Invalid YouTube video.') }
	mut args := youtube_downloader()!
	// AVFoundation needs a seekable MP4 with compatible video and audio.
	// Let yt-dlp mux the separate API tracks without the website player JS.
	args << ['--no-playlist', '--quiet', '--ffmpeg-location', youtube_tool('ffmpeg')!,
		'--extractor-args', 'youtube:player_skip=js;player_client=visionos', '--match-filter',
		'!is_live', '--merge-output-format', 'mp4', '-f',
		'bv[height<=720][vcodec^=avc1]+ba[acodec^=mp4a]/b[ext=mp4][vcodec^=avc1][acodec^=mp4a]',
		'-o', 'movie.%(ext)s', '--', 'https://www.youtube.com/watch?v=${video.id}']
	dir := os.join_path(os.temp_dir(), 'vox-youtube-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir(dir, mode: 0o700) or { return error('Could not create the temporary video directory.') }
	mut proc := os.new_process(args[0])
	// Keep the browser on the posix_spawn path. Setting the child working
	// directory would force a fork of the multithreaded browser.
	args.insert(1, ['--paths', dir])
	proc.set_args(args[1..])
	proc.use_pgroup = true
	proc.run()
	if proc.pid <= 0 {
		proc.close()
		os.rmdir_all(dir) or {}
		return error('Could not start yt-dlp.')
	}
	playback.process = proc
	playback.directory = dir
	playback.title = video.title
	playback.message = 'Preparing video…'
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
		'youtube-back' { media.seek_from_media_controls(media.current_time() - 10) }
		'youtube-forward' { media.seek_from_media_controls(media.current_time() + 10) }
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
				C.native_wake_browser_after(200)
			}
			if time.sys_mono_now() < playback.next_update { return }
			playback.next_update = time.sys_mono_now() + u64(time.second)
			mut bytes := u64(0)
			for file in os.ls(playback.directory) or { []string{} } {
				bytes += os.file_size(os.join_path(playback.directory, file))
			}
			if bytes > 0 {
				playback.message = 'Preparing video… ${bytes / 1024} KB'
				state.version++
			}
			return
		}
		proc.wait()
		code := proc.code
		proc.close()
		playback.process = none
		state.version++
		path := os.join_path(playback.directory, 'movie.mp4')
		if code != 0 || os.file_size(path) == 0 {
			playback.close()
			playback.message = 'Could not prepare this video. Live streams are unsupported. Check yt-dlp and FFmpeg.'
			return
		}
		mut player := app.media_players[0]
		mut element := player.element
		element.set_attribute_value('src', urllib.URL{ scheme: 'file', path: path }.str())
		mut media := player.media
		// A user selected Play through the browser controls. Use the same
		// internal play steps as a native media control.
		media.set_muted(false)
		media.play_from_user_interaction()
		playback.playing = true
		playback.message = ''
	}
	if playback.playing {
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

struct YouTubeThumbnail {
	path  string
	image int
}

fn (mut app BrowserApp) poll_youtube_thumbnails(page &YouTubePage) {
	if app.ctx == unsafe { nil } || app.youtube_thumbnails.len == page.videos.len { return }
	mut state := app.browser_ui()
	mut jobs := []ResourceFetchJob{}
	for video in page.videos {
		if video.id in app.youtube_thumbnails { continue }
		address := 'https://i.ytimg.com/vi/${video.id}/mqdefault.jpg'
		if address !in app.resource_cache {
			app.enqueue_background_resource(address, mut jobs)
			continue
		}
		// Use the same decoded-image cache and V UI export as other remote
		// chrome images. Remember failures too so a bad image isn't retried.
		app.youtube_thumbnails[video.id] = YouTubeThumbnail{}
		image := app.bookmark_favicon_image(address) or { continue }
		bytes := app.bookmark_favicon_bytes(address) or { continue }
		app.youtube_thumbnails[video.id] = YouTubeThumbnail{app.browser_ui_icon_path(image.id, bytes), image.id}
		state.version++
	}
	app.start_background_resource_batch(jobs)
}
