module main

import math
import net.urllib
import ui

fn (page &YouTubePage) elements(width int, top f64, bottom f64, loading bool) ui.Element {
	h := math.max(0.0, bottom - top)
	w := math.min(760.0, math.max(0.0, f64(width) - 48))
	x := (width - w) / 2
	button := ui.BoxStyle{ bg: 0xb91c1c, radius: 6 }
	label := ui.TextStyle{ size: 14, bold: true, color: 0xffffff }
	detail := ui.TextStyle{ size: 13, color: 0x525a66 }
	mut rows := []ui.Element{}
	for index, video in page.videos {
		y := f64(index) * 70
		info := [video.channel, video.duration_string].filter(it != '').join('   ·   ')
		rows << ui.view('youtube-row-${index}', ui.rect(0, y, w - 16, 66), ui.BoxStyle{ bg: 0xf6f7f9, radius: 8 }, [
			ui.with_tooltip(ui.label('youtube-title-${index}', video.title, ui.rect(14, 10, w - 132, 22), ui.TextStyle{ size: 15, bold: true, color: 0x18202a }), video.title),
			ui.label('youtube-info-${index}', info, ui.rect(14, 35, w - 132, 20), detail),
			ui.Element{
				...ui.button('youtube-play-${video.id}', 'Play', ui.rect(w - 104, 16, 74, 34), button, label)
				accessibility_label: 'Play ${video.title}'
			},
		])
	}
	return ui.view('youtube-client', ui.rect(0, top, width, h), ui.BoxStyle{ bg: 0xffffff }, [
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
		ui.label('youtube-message', if loading { 'Loading…' } else { page.message }, ui.rect(x, 68, w, 22), detail),
		ui.scroll('youtube-results', ui.rect(x, 98, w, math.max(0.0, h - 108)), 0xffffff, rows),
	])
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
	if !event.starts_with('youtube-play-') || page.player != none { return }
	id := event.all_after('youtube-play-')
	if !page.videos.any(it.id == id) { return }
	defer {
		mut state := app.browser_ui()
		state.version++
		app.refresh_browser_ui()
	}
	command := youtube_player_command(id) or {
		page.message = err.msg()
		return
	}
	page.message = 'Opening in ffplay… Press Space to pause or Q to close the player.'
	done := chan bool{cap: 1}
	page.player = done
	spawn run_youtube_player(command, done)
}

fn (mut app BrowserApp) poll_youtube_player() {
	mut page := app.youtube or { return }
	done := page.player or { return }
	select {
		ok := <-done {
			page.player = none
			page.message = if ok {
				''
			} else {
				'Playback failed. Check the video availability and update yt-dlp and FFmpeg.'
			}
			mut state := app.browser_ui()
			state.version++
		}
		else {
		}
	}
}
