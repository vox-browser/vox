module main

import json2
import os

const youtube_comment_limit = 20

struct YouTubeComment {
	author string
	text   string
}

struct YouTubeDetails {
	id       string
	title    string
	channel  string
	duration f64
	comments []YouTubeComment
}

struct YouTubeDiscussion {
mut:
	process ?&os.Process
	details YouTubeDetails
	message string
	visible bool
}

fn youtube_details(output string, id string) !YouTubeDetails {
	details := json2.decode[YouTubeDetails](output.trim_space())!
	if details.id != id || !youtube_video_id(id) { return error('Unexpected video') }
	mut comments := []YouTubeComment{}
	for comment in details.comments {
		body := comment.text.trim_space()
		if body == '' { continue }
		comments << YouTubeComment{comment.author.trim_space(), body}
		if comments.len == youtube_comment_limit { break }
	}
	return YouTubeDetails{ ...details, comments: comments }
}

// Keep comment extraction off the playback path. A private file avoids blocking
// either process on a full stdout pipe and is removed with the movie.
fn (mut discussion YouTubeDiscussion) start(id string, directory string) ! {
	if !youtube_video_id(id) { return error('Invalid video') }
	mut args := youtube_downloader()!
	args << ['--simulate', '--quiet', '--no-playlist', '--write-comments', '--extractor-args',
		'youtube:player_skip=js;player_client=visionos;comment_sort=top;max_comments=${youtube_comment_limit},${youtube_comment_limit},0,0',
		'--print-to-file', '%(.{id,title,channel,duration,comments})j',
		os.join_path(directory, 'comments.json'), '--', 'https://www.youtube.com/watch?v=${id}']
	mut proc := os.new_process(args[0])
	proc.set_args(args[1..])
	proc.use_pgroup = true
	proc.run()
	if proc.pid <= 0 {
		proc.close()
		return error('Could not start yt-dlp.')
	}
	discussion.process = proc
	discussion.message = 'Loading comments…'
}

fn (mut discussion YouTubeDiscussion) close() {
	if mut proc := discussion.process {
		if proc.is_alive() { proc.signal_pgkill() }
		proc.wait()
		proc.close()
		discussion.process = none
	}
}

fn (mut discussion YouTubeDiscussion) poll(id string, directory string) bool {
	mut proc := discussion.process or { return false }
	if proc.is_alive() { return false }
	discussion.close()
	discussion.message = 'Comments unavailable.'
	path := os.join_path(directory, 'comments.json')
	if proc.code != 0 || !os.is_file(path) || os.file_size(path) > 2 * 1024 * 1024 { return true }
	output := os.read_file(path) or { return true }
	discussion.details = youtube_details(output, id) or { return true }
	discussion.message = if discussion.details.comments.len == 0 {
		'No comments to show.'
	} else {
		''
	}
	return true
}
