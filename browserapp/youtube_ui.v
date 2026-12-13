module main

import math
import net.urllib
import ui

fn (app &BrowserApp) youtube_elements(page &YouTubePage, width int, top f64, bottom f64) ui.Element {
	playback := app.youtube_player
	// The document video is 50vh. Keep the V UI surface below it so the
	// document compositor can publish frames without rebuilding the list.
	y0 := if playback.playing { top + (bottom - top) * 0.5 } else { top }
	h := math.max(0.0, bottom - y0)
	w := math.min(760.0, math.max(0.0, f64(width) - 48))
	x := (width - w) / 2
	button := ui.BoxStyle{ bg: 0xb91c1c, radius: 6 }
	label := ui.TextStyle{ size: 14, bold: true, color: 0xffffff }
	detail := ui.TextStyle{ size: 13, color: 0x525a66 }
	mut rows := []ui.Element{}
	for index, video in page.videos {
		y := f64(index) * 94
		info := [video.channel, video.duration_string].filter(it != '').join('   ·   ')
		mut content := [
			ui.with_tooltip(ui.label('youtube-title-${index}', video.title, ui.rect(152, 17, w - 266, 24), ui.TextStyle{ size: 15, bold: true, color: 0x18202a }), video.title),
			ui.label('youtube-info-${index}', info, ui.rect(152, 46, w - 266, 22), detail),
			ui.Element{
				...ui.button('youtube-play-${video.id}', 'Play', ui.rect(w - 104, 26, 74, 34), button, label)
				accessibility_label: 'Play ${video.title}'
			},
		]
		thumb := app.youtube_thumbnails[video.id]
		if thumb.path != '' {
			content << ui.image('youtube-thumbnail-${index}', thumb.path, ui.rect(10, 7, 128, 72))
		}
		rows << ui.view('youtube-row-${index}', ui.rect(0, y, w - 16, 86), ui.BoxStyle{ bg: 0xf6f7f9, radius: 8 }, content)
	}
	mut controls := [
		ui.label('youtube-heading', 'YouTube', ui.rect(x, 23, 108, 34), ui.TextStyle{ size: 22, bold: true, color: 0x18202a }),
		ui.Element{
			...ui.text_input(
				id:          'youtube-query'
				action_id:   'youtube-edit'
				submit_id:   'youtube-search'
				text:        page.query
				hint_text:   'Search YouTube'
				multiline:   false
				autocorrect: false
				frame:       ui.rect(x + 110, 22, w - 218, 36)
				text_style:  ui.TextStyle{ size: 15 }
			) or { panic(err) }
			accessibility_label: 'Search YouTube'
		},
		ui.button('youtube-search', 'Search', ui.rect(x + w - 98, 22, 98, 36), button, label),
		ui.scroll('youtube-results', ui.rect(x, 98, w, math.max(0.0, h - 100)), 0xffffff, rows),
	]
	if playback.playing {
		style := ui.BoxStyle{ bg: 0xe8edf2, radius: 5 }
		controls << ui.button('youtube-toggle', if playback.paused { 'Play' } else { 'Pause' }, ui.rect(x, 64, 68, 28), style, detail)
		controls << ui.button('youtube-back', '−10 s', ui.rect(x + 74, 64, 60, 28), style, detail)
		controls << ui.button('youtube-forward', '+10 s', ui.rect(x + 140, 64, 60, 28), style, detail)
		controls << ui.button('youtube-mute', if playback.muted { 'Unmute' } else { 'Mute' }, ui.rect(x + 206, 64, 76, 28), style, detail)
		controls << ui.with_tooltip(ui.label('youtube-playing', playback.title, ui.rect(x + 292, 67, w - 380, 22), detail), playback.title)
	} else {
		message := if app.has_navigation_fetch_in_flight() {
			'Loading…'
		} else if playback.message != '' {
			playback.message
		} else {
			page.message
		}
		controls << ui.with_tooltip(ui.label('youtube-message', message, ui.rect(x, 68, w - 86, 22), detail), message)
	}
	if playback.directory != '' {
		controls << ui.button('youtube-close', if playback.playing { 'Close' } else { 'Cancel' }, ui.rect(x + w - 78, 64, 78, 28), ui.BoxStyle{ bg: 0xe8edf2, radius: 5 }, detail)
	}
	return ui.view('youtube-client', ui.rect(0, y0, width, h), ui.BoxStyle{ bg: 0xffffff }, controls)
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
	app.youtube_video_action(event, page)
	mut state := app.browser_ui()
	state.version++
	app.refresh_browser_ui()
}
