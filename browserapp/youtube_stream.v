module main

import browsernet
import crypto.rand
import net
import os
import platform
import time

// Native HLS loaders expect HTTP, even when the playlist is produced locally.
// One private loopback URL serves only this player's published segments.
struct YouTubeStream {
	url   string
	scope &browsernet.RequestScope
}

fn start_youtube_stream(directory string) !YouTubeStream {
	token := rand.bytes(16)!
	prefix := '/${token.hex()}/'
	mut listener := net.listen_tcp(.ip, '127.0.0.1:0')!
	address := listener.addr() or {
		listener.close() or {}
		return err
	}
	scope := browsernet.new_request_scope()
	scope.retain()
	spawn serve_youtube_stream(mut listener, directory, prefix, scope)
	return YouTubeStream{'http://${address}${prefix}stream.m3u8', scope}
}

fn serve_youtube_stream(mut listener net.TcpListener, directory string, prefix string, scope &browsernet.RequestScope) {
	defer {
		listener.close() or {}
		scope.release()
	}
	listener.set_accept_timeout(300 * time.millisecond)
	for !scope.is_cancelled() {
		scratch := platform.begin_thread_scratch('YouTube HLS request')
		defer { scratch.finish() }
		mut conn := listener.accept() or { continue }
		defer { conn.close() or {} }
		conn.set_read_timeout(time.second)
		conn.set_write_timeout(2 * time.second)
		serve_youtube_request(mut conn, directory, prefix) or {}
	}
}

fn youtube_stream_file(target string, prefix string) ?string {
	if !target.starts_with(prefix) { return none }
	name := target[prefix.len..]
	// yt-dlp uses the selected container's suffix for the output path.
	// FFmpeg's last -f option sets its actual content to an HLS playlist.
	if name == 'stream.m3u8' { return 'stream.mp4' }
	if !name.starts_with('stream') || !name.ends_with('.ts') || name.len < 10 || name.len > 18 {
		return none
	}
	if !name[6..name.len - 3].bytes().all(it.is_digit()) { return none }
	return name
}

fn serve_youtube_request(mut conn net.TcpConn, directory string, prefix string) ! {
	mut buf := []u8{len: 8192}
	mut n := 0
	for n < buf.len {
		// Read directly into buf. A normal mutable slice would copy it.
		mut remaining := unsafe { buf[n..] }
		count := conn.read(mut remaining)!
		if count <= 0 { return }
		n += count
		if buf[..n].bytestr().contains('\r\n\r\n') { break }
	}
	line := buf[..n].bytestr().all_before('\r\n').split(' ')
	if line.len != 3 || line[0] !in ['GET', 'HEAD'] { return }
	name := youtube_stream_file(line[1], prefix) or {
		conn.write_string('HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n')!
		return
	}
	data := os.read_bytes(os.join_path(directory, name))!
	mime := if name.ends_with('.ts') { 'video/mp2t' } else { 'application/vnd.apple.mpegurl' }
	conn.write_string('HTTP/1.1 200 OK\r\nContent-Type: ${mime}\r\nContent-Length: ${data.len}\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n')!
	if line[0] == 'GET' { conn.write(data)! }
}

fn youtube_stream_command(id string, directory string) ![]string {
	mut args := youtube_downloader()!
	ffmpeg := youtube_tool('ffmpeg')!
	url := 'https://www.youtube.com/watch?v=${id}'
	socks := args.last().starts_with('socks')
	args << ['--no-playlist', '--quiet', '--ffmpeg-location', ffmpeg, '--extractor-args',
		'youtube:player_skip=js;player_client=visionos', '--match-filter', '!is_live']
	if socks {
		// FFmpeg cannot fetch through SOCKS. Feed it two concurrent native
		// yt-dlp readers instead. All variable values are literal argv entries.
		script := r'dir=$1; ff=$2; url=$3; shift 3
exec "$ff" -nostdin -v error -i <("$@" -f "bv[height<=720][vcodec^=avc1][protocol=https]" -o - -- "$url") -i <("$@" -f "ba[acodec^=mp4a][protocol=https]" -o - -- "$url") -map 0:v:0 -map 1:a:0 -c copy -f hls -hls_time 2 -hls_playlist_type event -hls_flags temp_file "$dir/stream.mp4"'
		return ['/bin/bash', '-c', script, 'vox', directory, ffmpeg, url, ...args]
	}
	// One extraction supplies both tracks. Stream-copy directly into an
	// append-only playlist, atomically publishing each completed segment.
	args.insert(1, ['--paths', directory])
	args << ['--merge-output-format', 'mp4', '-f',
		'bv[height<=720][vcodec^=avc1]+ba[acodec^=mp4a]/b[ext=mp4][vcodec^=avc1][acodec^=mp4a]',
		'--downloader', 'ffmpeg', '--downloader-args',
		'ffmpeg_o:-loglevel error -nostats -f hls -hls_time 2 -hls_playlist_type event -hls_flags temp_file',
		'--fixup', 'never', '--no-part', '-o', 'stream.mp4', '--', url]
	return args
}
