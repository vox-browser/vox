module main

import math
import net.urllib
import ui

const youtube_ink = 0x18202a
const youtube_red = 0xd71932
const youtube_detail = ui.TextStyle{ size: 13, color: 0x596475 }
const youtube_secondary = ui.BoxStyle{ bg: 0xeff2f6, radius: 16 }

fn youtube_icon_button(id string, label string, symbol string, frame ui.Rect, primary bool) ui.Element {
	size := if primary { 18.0 } else { 16.0 }
	icon := ui.image(id + '-icon', 'symbol:' + symbol, ui.rect((frame.width - size) / 2,
		(frame.height - size) / 2, size, size))
	box := if primary {
		ui.BoxStyle{ bg: youtube_red, radius: frame.height / 2 }
	} else {
		youtube_secondary
	}
	return ui.Element{
		...ui.button(id, '', frame, box, ui.TextStyle{})
		accessibility_label: label
		tooltip:             label
		children:            [ui.Element{
			...icon
			text_style: ui.TextStyle{
				color: if primary {
					u32(0xffffff)
				} else {
					u32(youtube_ink)
				}
			}
		}]
	}
}

fn (playback &YouTubePlayback) controls(x f64, w f64) []ui.Element {
	compact := w < 510
	y := if compact { 36.0 } else { 8.0 }
	track_x := if compact { x } else { x + 212 }
	clock_w := if playback.timeline.duration >= 3600 { 120.0 } else { 94.0 }
	title_x := if compact { x + 206 } else { x }
	title_y := if compact { y + 4 } else { 50.0 }
	return [
		youtube_icon_button('youtube-toggle', if playback.paused { 'Play' } else { 'Pause' },
			if playback.paused { 'play.fill' } else { 'pause.fill' }, ui.rect(x, y, 36, 36), true),
		ui.button('youtube-back', '−10 s', ui.rect(x + 44, y + 2, 54, 32), youtube_secondary, youtube_detail),
		ui.button('youtube-forward', '+10 s', ui.rect(x + 104, y + 2, 54, 32), youtube_secondary, youtube_detail),
		youtube_icon_button('youtube-mute', if playback.muted { 'Unmute' } else { 'Mute' },
			if playback.muted { 'speaker.slash.fill' } else { 'speaker.wave.2.fill' },
			ui.rect(x + 164, y + 2, 32, 32), false),
		ui.slider(
			id:                  'youtube-seek'
			action_id:           'youtube-seek'
			frame:               ui.rect(track_x, 10, math.max(0.0, x + w - track_x - clock_w - 10), 30)
			padding:             7
			value:               playback.timeline.position
			max:                 playback.timeline.duration
			enabled:             playback.timeline.duration > 0
			value_track:         true
			style:               ui.SliderStyle{ thumb_color: youtube_red, thumb_size: 13, value_track_color: youtube_red }
			accessibility_label: 'Seek video'
		),
		ui.label('youtube-time', playback.timeline.clock(), ui.rect(x + w - clock_w, 12, clock_w, 26),
			ui.TextStyle{ size: 12, color: youtube_ink, align: .right }),
		ui.with_tooltip(ui.label('youtube-playing', playback.display_title(),
			ui.rect(title_x, title_y, math.max(0.0, x + w - title_x - 40), 26),
			ui.TextStyle{ size: 16, bold: true, color: youtube_ink }), playback.title),
		youtube_icon_button('youtube-close', 'Close video', 'xmark', ui.rect(x + w - 28, title_y - 1, 28, 28), false),
	]
}

fn (app &BrowserApp) youtube_rows(page &YouTubePage, w f64) []ui.Element {
	mut rows := []ui.Element{cap: page.videos.len}
	thumb_w := if w < 400 {
		96.0
	} else if w < 560 {
		128.0
	} else {
		160.0
	}
	thumb_h := thumb_w * 9 / 16
	h := math.max(64.0, thumb_h) + 16
	plot := ui.rect(8, (h - thumb_h) / 2, thumb_w, thumb_h)
	text_x := thumb_w + 20
	text_w := math.max(0.0, w - text_x - 54)
	for index, video in page.videos {
		active := app.youtube_player.playing && app.youtube_player.id == video.id
		playing := active && !app.youtube_player.paused
		label := if playing { 'Pause' } else { 'Play' } + ' ' + video.title
		action := if active { 'youtube-toggle' } else { 'youtube-play-${video.id}' }
		duration := youtube_duration_label(video.duration_string)
		info := [video.channel, duration].filter(it != '').join('  ·  ')
		thumb := app.youtube_thumbnails[video.id]
		mut content := []ui.Element{}
		if thumb.path != '' {
			content << ui.image('youtube-thumbnail-${index}', thumb.path, plot)
		} else {
			content << ui.view('youtube-placeholder-${index}', plot, ui.BoxStyle{ bg: 0xe6eaf0, radius: 7 }, [
				ui.image('youtube-placeholder-icon-${index}', 'symbol:play.fill',
					ui.rect(thumb_w / 2 - 8, thumb_h / 2 - 8, 16, 16)),
			])
		}
		content << ui.with_tooltip(ui.label('youtube-title-${index}', video.title,
			ui.rect(text_x, h / 2 - 32, text_w, 40), ui.TextStyle{ size: 14, bold: true, color: youtube_ink, lines: 2 }), video.title)
		content << ui.label('youtube-info-${index}', info, ui.rect(text_x, h / 2 + 10, text_w, 20), youtube_detail)
		content << ui.with_action(youtube_icon_button('youtube-play-${video.id}', label,
			if playing { 'pause.fill' } else { 'play.fill' }, ui.rect(w - 40, h / 2 - 16, 32, 32), active), action)
		content << ui.Element{
			...ui.button('youtube-preview-${index}', '', plot, ui.BoxStyle{ transparent: true }, ui.TextStyle{})
			action_id:           action
			accessibility_label: label
		}
		rows << ui.view('youtube-row-${index}', ui.rect(0, index * (h + 4), w, h),
			ui.BoxStyle{ bg: if active { u32(0xffeff0) } else { u32(0xf7f8fa) }, radius: 10 }, content)
	}
	return rows
}

fn (discussion &YouTubeDiscussion) rows(w f64) []ui.Element {
	mut rows := []ui.Element{}
	if discussion.message != '' {
		rows << ui.label('youtube-comments-message', discussion.message, ui.rect(0, 0, w, 24), youtube_detail)
	}
	body := ui.TextStyle{ size: 14, lines: 0, color: youtube_ink, valign: .top }
	mut y := 0.0
	for i, comment in discussion.details.comments {
		author := if comment.author == '' { 'YouTube user' } else { comment.author }
		lines := ui.wrap_text_to_width(comment.text, body, w - 6)
		height := f64(math.min(8, lines.len)) * 19 + 4
		rows << ui.label('youtube-author-${i}', author, ui.rect(0, y, w, 20),
			ui.TextStyle{ size: 13, bold: true, color: youtube_ink })
		rows << ui.with_tooltip(ui.label('youtube-comment-${i}', comment.text, ui.rect(0, y + 24, w, height), body), comment.text)
		y += 36 + height
		rows << ui.view('youtube-rule-${i}', ui.rect(0, y, w, 1), ui.BoxStyle{ bg: 0xe6e9ee }, [])
		y += 12
	}
	return rows
}

fn (app &BrowserApp) youtube_elements(page &YouTubePage, width int, top f64, bottom f64) ui.Element {
	playback := &app.youtube_player
	// The document owns the top 50vh while the video is visible.
	y0 := if playback.playing { top + (bottom - top) * 0.5 } else { top }
	h := math.max(0.0, bottom - y0)
	wide := playback.playing && width >= 760
	w := math.min(if wide { 1160.0 } else { 840.0 }, math.max(0.0, f64(width) - if width < 540 {
		24
	} else {
		48
	}))
	x := (width - w) / 2
	mut elements := []ui.Element{}
	mut y := 18.0
	if playback.playing {
		elements << playback.controls(x, w)
		elements << ui.view('youtube-divider', ui.rect(0, 84, width, 1), ui.BoxStyle{ bg: 0xe1e5ec }, [])
		y = 96
	}
	left := if wide { math.floor(w * 0.60) } else { w }
	brand := !playback.playing && left >= 460
	if brand {
		elements << ui.label('youtube-heading', 'YouTube', ui.rect(x, y, 106, 34),
			ui.TextStyle{ size: 22, bold: true, color: youtube_ink })
	}
	input_x := if brand { x + 112 } else { x }
	split := playback.playing && !wide
	search_end := x + left - if split { 112 } else { 0 }
	elements << ui.Element{
		...ui.text_input(
			id:          'youtube-query'
			action_id:   'youtube-edit'
			submit_id:   'youtube-search'
			text:        page.query
			hint_text:   'Search YouTube'
			multiline:   false
			autocorrect: false
			frame:       ui.rect(input_x, y, math.max(0.0, search_end - input_x - 84), 34)
			text_style:  ui.TextStyle{ size: 14 }
		) or { panic(err) }
		accessibility_label: 'Search YouTube'
	}
	elements << ui.button('youtube-search', 'Search', ui.rect(search_end - 76, y, 76, 34),
		ui.BoxStyle{ bg: youtube_red, radius: 17 }, ui.TextStyle{ size: 14, bold: true, color: 0xffffff })
	if split {
		elements << ui.button('youtube-discussion', if playback.discussion.visible {
			'Videos'
		} else {
			'Comments'
		},
			ui.rect(x + w - 104, y, 104, 34), youtube_secondary, youtube_detail)
	}
	if wide {
		elements << ui.label('youtube-discussion-heading', 'Top comments', ui.rect(x + left + 20, y, w - left - 20, 34),
			ui.TextStyle{ size: 16, bold: true, color: youtube_ink })
	}
	y += 46
	if !playback.playing {
		message := if app.has_navigation_fetch_in_flight() {
			'Loading…'
		} else if playback.message != '' {
			playback.message
		} else {
			page.message
		}
		if message != '' {
			elements << ui.with_tooltip(ui.label('youtube-message', message, ui.rect(x, y, w - 84, 28), youtube_detail), message)
			if playback.directory != '' {
				elements << ui.button('youtube-close', 'Cancel', ui.rect(x + w - 76, y, 76, 28), youtube_secondary, youtube_detail)
			}
			y += 40
		}
	}
	list_h := math.max(0.0, h - y)
	if !split || !playback.discussion.visible {
		elements << ui.scroll('youtube-results', ui.rect(x, y, left, list_h), 0xffffff, app.youtube_rows(page, left - 14))
	}
	if wide || (split && playback.discussion.visible) {
		right := if wide { left + 20 } else { 0.0 }
		elements << ui.scroll('youtube-comments', ui.rect(x + right, y, w - right, list_h), 0xffffff,
			playback.discussion.rows(w - right - 14))
	}
	return ui.view('youtube-client', ui.rect(0, y0, width, h), ui.BoxStyle{ bg: 0xffffff }, elements)
}

fn (mut app BrowserApp) youtube_action(event string) {
	mut page := app.youtube or { return }
	if event in ['youtube-edit', 'youtube-search'] {
		page.query = ui.text('youtube-query').clone()
		if event == 'youtube-edit' { return }
		query := page.query.trim_space()
		if query == '' || app.has_navigation_fetch_in_flight() { return }
		ui.blur_embedded_textbox()
		app.navigate('https://www.youtube.com/results?search_query=' + urllib.query_escape(query), true)
		return
	}
	if event == 'youtube-seek' {
		app.youtube_seek(ui.slider_value(event))
		return
	}
	if event == 'youtube-discussion' {
		app.youtube_player.discussion.visible = !app.youtube_player.discussion.visible
	} else {
		app.youtube_video_action(event, page)
	}
	mut state := app.browser_ui()
	state.version++
	app.refresh_browser_ui()
}
