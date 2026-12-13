module main

import browsernet
import browsersettings
import json2
import net.urllib
import os

struct YouTubeVideo {
	id              string
	title           string
	channel         string
	duration_string string
}

@[heap]
struct YouTubePage {
mut:
	query   string
	videos  []YouTubeVideo
	message string
	player  ?chan bool
}

fn youtube_video_id(id string) bool {
	return id.len == 11 && id.bytes().all(it.is_letter() || it.is_digit() || it == `_` || it == `-`)
}

fn youtube_request(address string) ?(string, string) {
	parsed := urllib.parse(address) or { return none }
	host := parsed.hostname().to_lower().trim_right('.')
	if parsed.scheme !in ['http', 'https'] || host !in ['youtube.com', 'www.youtube.com',
		'm.youtube.com', 'youtu.be'] || parsed.port() !in ['',
		if parsed.scheme == 'https' { '443' } else { '80' }] {
		return none
	}
	query := parsed.query()
	path := parsed.path.trim_right('/')
	if path == '/results' && host != 'youtu.be' {
		q := query.get('search_query') or { '' }
		return q.trim_space(), ''
	}
	id := if host == 'youtu.be' {
		path.trim_left('/')
	} else if path == '/watch' {
		query.get('v') or { '' }
	} else if path.starts_with('/shorts/') || path.starts_with('/live/') || path.starts_with('/embed/') {
		path.all_after_last('/')
	} else {
		''
	}
	return '', if youtube_video_id(id) { id } else { '' }
}

// Resolved navigation URLs already have canonical lowercase hosts. A failed
// lookup stays local too, without falling through to the website.
fn youtube_navigation(address string) ?LoadedPage {
	if !address.contains('youtu') { return none }
	query, id := youtube_request(address) or { return none }
	if !browsersettings.current().faster_youtube { return none }
	mut page := &YouTubePage{ query: query }
	if id != '' {
		page.videos << YouTubeVideo{ id: id, title: 'YouTube video · ${id}' }
	} else if query != '' {
		page.videos = youtube_search(query) or {
			page.message = err.msg()
			[]YouTubeVideo{}
		}
		if page.videos.len == 0 && page.message == '' {
			page.message = 'No videos found. Try another search.'
		}
	}
	return LoadedPage{
		url:          address
		youtube:      page
		markup:       '<!doctype html><title>YouTube</title>'
		content_type: 'text/html'
		status:       'YouTube'
	}
}

fn youtube_tool(name string) !string {
	// Finder launches usually omit Homebrew from PATH.
	mut dirs := os.getenv('PATH').split(':')
	dirs << ['/opt/homebrew/bin', '/usr/local/bin', '/usr/bin']
	for dir in dirs {
		if !dir.starts_with('/') { continue }
		path := os.join_path(dir, name)
		if os.is_file(path) && os.is_executable(path) { return path }
	}
	return error('Install yt-dlp and FFmpeg with ffplay to use the faster YouTube client.')
}

fn youtube_downloader() ![]string {
	proxy := browsernet.request_proxy('https://www.youtube.com/')!
	return [youtube_tool('yt-dlp')!, '--ignore-config', '--no-warnings', '--no-progress',
		'--socket-timeout', '10', '--retries', '1', '--extractor-retries', '1', '--proxy', proxy]
}

fn youtube_results(output string) []YouTubeVideo {
	mut videos := []YouTubeVideo{}
	mut seen := map[string]bool{}
	for line in output.split_into_lines() {
		if !line.starts_with('{') { continue }
		video := json2.decode[YouTubeVideo](line) or { continue }
		if youtube_video_id(video.id) && video.id !in seen && video.title.trim_space() != '' {
			seen[video.id] = true
			videos << video
		}
	}
	return videos
}

fn youtube_search(query string) ![]YouTubeVideo {
	if query.len > 1024 || query.contains('\x00') { return error('Enter a shorter search.') }
	mut args := youtube_downloader()!
	args << ['--flat-playlist', '--print', '%(.{id,title,channel,duration_string})j', '--',
		'ytsearch20:${query}']
	result := os.exec(args)
	videos := youtube_results(result.output)
	if videos.len == 0 && result.exit_code != 0 {
		return error('Search failed. Check your connection and update yt-dlp.')
	}
	return videos
}

fn youtube_player_command(id string) ![]string {
	if !youtube_video_id(id) { return error('Invalid YouTube video.') }
	mut args := youtube_downloader()!
	// Ask for API formats that do not need the website's player script.
	// yt-dlp muxes separate tracks with FFmpeg directly into the pipe.
	args << ['--no-playlist', '--quiet', '--ffmpeg-location', youtube_tool('ffmpeg')!,
		'--downloader-args', 'ffmpeg:-loglevel error -nostats', '--extractor-args',
		'youtube:player_skip=js;player_client=visionos', '-f', 'b/bv[height<=720]+ba', '-o', '-',
		'--', 'https://www.youtube.com/watch?v=${id}']
	// The shell only connects the pipe. Pass every variable as an argv
	// entry, including paths that may contain spaces or quotes.
	return ['/bin/sh', '-c',
		r'"$@" | "$0" -loglevel error -nostats -autoexit -window_title "YouTube · Vox" -i pipe:0',
		youtube_tool('ffplay')!, ...args]
}

fn run_youtube_player(command []string, done chan bool) {
	result := os.exec(command)
	// ffplay can return zero even if extraction failed and the pipe was empty.
	done <- result.exit_code == 0 && !result.output.contains('ERROR:') && !result.output.contains('pipe:0:')
	$if macos {
		C.native_wake_browser()
	}
}
