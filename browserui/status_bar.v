module browserui

import time
import ui

// Pin the label and cached chrome snapshots to the executable's compilation.
pub const build_timestamp = @BUILD_TIMESTAMP
const build_time_label = format_build_time(build_timestamp.i64())

fn format_build_time(timestamp i64) string {
	built := time.unix(timestamp)
	return '${built.smonth()} ${built.day} ${built.hour:02}:${built.minute:02} UTC'
}

@[params]
pub struct StatusBarOptions {
pub:
	javascript_compilation ?int
}

pub fn status_bar(frame ui.Rect, footer string, memory string, options StatusBarOptions) ui.Element {
	// A compact window keeps the footer only. The build time and memory
	// readouts would crowd a phone-width bar into unreadable fragments.
	compact := is_compact_width(frame.width)
	footer_width := if compact {
		frame.width - 24
	} else if frame.width > 304 {
		frame.width - 304
	} else {
		0.0
	}
	compilation_label_width := if options.javascript_compilation != none && !compact && footer_width >= 140 {
		140.0
	} else {
		0.0
	}
	mut children := [
		ui.label('footer', footer, ui.rect(12, 0, footer_width - compilation_label_width, frame.height),
			ui.TextStyle{ color: 0x555555, size: 12 }),
	]
	if !compact {
		children << ui.Element{
			...ui.label('build-time', build_time_label,
				ui.rect(frame.width - 280, 0, 128, frame.height),
				ui.TextStyle{ color: 0x555555, size: 12, align: .right })
			tooltip: tr('status.build-time')
			accessibility_label: tr('status.build-time')
		}
		children << ui.label('memory', memory, ui.rect(frame.width - 140, 0, 128, frame.height),
			ui.TextStyle{ color: 0x555555, size: 12, align: .right })
	}
	if percent := options.javascript_compilation {
		progress := ui.linear_progress(ui.LinearProgressConfig{
			id: 'js-compilation-progress'
			frame: ui.rect(0, 0, frame.width, 3)
			value: f64(percent)
			loading: percent == 0
			reduce_motion: true
			color: 0x2563ab
			track_color: 0xcbd5e1
			radius: 0
			accessibility_label: 'Compiling JavaScript'
		}) or { ui.Element{} }
		children << ui.Element{ ...progress, tooltip: 'Compiling JavaScript' }
		if compilation_label_width > 0 {
			children << ui.label('js-compilation-label', 'Compiling JavaScript',
				ui.rect(12 + footer_width - compilation_label_width, 0, compilation_label_width,
					frame.height), ui.TextStyle{color: 0x555555, size: 12, align: .right})
		}
	}
	return ui.view('status-bar', frame, ui.BoxStyle{ bg: 0xececec }, children)
}
