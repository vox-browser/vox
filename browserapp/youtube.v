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
	thumbnail_hosts []string
mut:
	query   string
	videos  []YouTubeVideo
	message string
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
	settings := browsersettings.current()
	if !settings.faster_youtube { return none }
	mut page := &YouTubePage{ query: query, thumbnail_hosts: youtube_thumbnail_hosts(settings) }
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
		markup:       '<!doctype html><title>YouTube</title><style>body{margin:0;background:black}video{display:block;width:100%;height:50vh;object-fit:contain}</style><video id="youtube-video" playsinline></video>'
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
	return error('Install yt-dlp and FFmpeg to use the faster YouTube client.')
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
