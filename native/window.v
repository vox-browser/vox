module main

import gg
import platform
import processmetrics
import sokol.sapp
import time

$if macos {
	import browserwindow
}

#flag darwin -framework IOSurface

fn C.native_configure_browser_drawables()
fn C.native_install_browser_layer_presentation()
fn C.native_set_opaque_browser_frames(i32)
fn C.native_set_load_stage_callbacks(fn (&char) u64, fn (u64))

// Keep GG's normal input dispatch for events that do not need its font atlas.
fn C.gg__gg_event_fn(voidptr, voidptr)

fn (app &BrowserApp) update_window_title() {
	// Sokol's X11 title setter requires a live Display and Window. Documents
	// are also installed before window creation and in non-windowed modes.
	if app.ctx == unsafe { nil } || app.document == unsafe { nil } || !app.is_active_browser_tab() { return }
	$if !macos {
		if !sapp.isvalid() { return }
	}
	$if linux { initialize_linux_window_identity() }
	title := document_title(app.document)
	gg.set_window_title(browser_window_title(title))
}

// The macOS shell draws directly into its Cocoa view. GG's default lifecycle
// also creates GPU shaders, pipelines and a FreeType atlas that this renderer
// never uses. Retain its input/frame behavior and initialize only their shared
// context state before handing control to the browser's own window callback.
fn configure_native_browser_context(mut context gg.Context) {
	// Sokol's C event layout is narrower than GG's V event on current V.
	// Convert it before GG reads dimensions on every platform.
	$if !macos {
		context.window.event_userdata_cb = dispatch_native_browser_event
	}
	$if macos {
		// Runs before the window exists; AppKit reads this when indexing it.
		browserwindow.register_window_tab_indexing_default()
		if !context.native_rendering {
			return
		}
		// A tab joining an existing window starts hidden. Keep it out of the
		// Dock and the application switcher until its group shows it;
		// initialize_native_browser_context finishes the launch.
		if joins_process_tab_group() {
			browserwindow.begin_tab_process_launch()
		}
		if processmetrics.load_stages_enabled() {
			C.native_set_load_stage_callbacks(processmetrics.begin_native_instruction_stage,
				processmetrics.finish_native_instruction_stage)
			platform.set_js_heap_collection_trace(processmetrics.begin_js_heap_collection_stage,
				processmetrics.finish_js_heap_collection_stage)
		}
		$if vox_ui2 ? {
			// UI2 supplies the top row; retain native window capabilities without
			// constructing AppKit's hidden title bar first.
			context.window.borderless_window = browserwindow.configure_window_host()
		}
		// The Cocoa child paints the browser. Its MetalKit parent still starts
		// before our init callback, so avoid allocating its unused MSAA target.
		context.window.sample_count = 1
		// Cocoa/Sokol already schedules native draws. GG's software limiter also
		// runs for the unused parent callback and can make the child wait twice.
		context.config = gg.Config{ ...context.config, swap_interval: 0 }
		C.native_install_browser_layer_presentation()
		// draw() initializes the entire native frame before end_browser_frame:
		// opaque clear/replay, restored scroll pixels, or a retained snapshot.
		C.native_set_opaque_browser_frames(1)
		context.window.init_userdata_cb = initialize_native_browser_context
		context.window.cleanup_userdata_cb = cleanup_native_browser_context
		context.window.event_userdata_cb = dispatch_native_browser_event
	}
}

fn dispatch_native_browser_event(event_pointer &sapp.Event, user_data voidptr) {
	stage := processmetrics.begin_instruction_stage('native_input_delivery')
	defer { stage.finish() }
	// Portable chrome can change hover, focus or editing state on any input.
	$if windows { C.native_request_browser_repaint() }
	// Sokol's C integer fields are 32-bit; GG's V integers can be 64-bit.
	// Copy fields instead of aliasing incompatible event layouts.
	event := gg.Event{
		frame_count: event_pointer.frame_count
		typ: event_pointer.type
		key_code: gg.KeyCode(event_pointer.key_code)
		char_code: event_pointer.char_code
		key_repeat: event_pointer.key_repeat
		modifiers: event_pointer.modifiers
		mouse_button: gg.MouseButton(event_pointer.mouse_button)
		mouse_x: event_pointer.mouse_x
		mouse_y: event_pointer.mouse_y
		mouse_dx: event_pointer.mouse_dx
		mouse_dy: event_pointer.mouse_dy
		scroll_x: event_pointer.scroll_x
		scroll_y: event_pointer.scroll_y
		num_touches: event_pointer.num_touches
		touches: event_pointer.touches
		window_width: event_pointer.window_width
		window_height: event_pointer.window_height
		framebuffer_width: event_pointer.framebuffer_width
		framebuffer_height: event_pointer.framebuffer_height
	}
	if event.typ != .resized {
		C.gg__gg_event_fn(&event, user_data)
		return
	}
	$if !macos {
		// The portable renderer owns a normal GG font atlas and resize path.
		C.gg__gg_event_fn(&event, user_data)
		return
	}
	mut context := unsafe { &gg.Context(user_data) }
	// GG's resize path unconditionally updates ft.scale. The Cocoa lifecycle
	// deliberately leaves ft nil; only the shared dimensions and scale apply.
	// Preserve GG's ordering: general event callback, cached size, resize hook.
	if context.config.event_fn != unsafe { nil } {
		context.config.event_fn(&event, context.user_data)
	} else if context.config.on_event != unsafe { nil } {
		context.config.on_event(context.user_data, &event)
	}
	context.scale = native_browser_context_scale(sapp.dpi_scale())
	context.width = event.window_width
	context.height = event.window_height
	context.window.width = event.window_width
	context.window.height = event.window_height
	if context.config.resized_fn != unsafe { nil } {
		context.config.resized_fn(&event, context.user_data)
	}
}

fn native_browser_context_scale(reported_scale f32) f32 {
	return if reported_scale < 0.1 { f32(1) } else { reported_scale }
}

fn initialize_native_browser_context(user_data voidptr) {
	stage := processmetrics.begin_instruction_stage('native_window_initialization')
	defer { stage.finish() }
	mut context := unsafe { &gg.Context(user_data) }
	if context.has_started {
		return
	}
	context.scale = native_browser_context_scale(sapp.dpi_scale())
	context.timer = time.new_stopwatch()
	context.update_timer = time.new_stopwatch()
	$if macos {
		C.native_configure_browser_drawables()
		if sapp.isvalid() {
			browserwindow.install_cooperative_termination()
		}
	}
	if context.config.init_fn != unsafe { nil } {
		context.config.init_fn(context.user_data)
	}
	context.has_started = true
	$if macos {
		if sapp.isvalid() {
			restore_browser_window_state(sapp.macos_get_window())
			install_browser_history_swipe(sapp.macos_get_window(), context.user_data)
		}
	}
	// A windowless GG lifecycle can have no BrowserApp owner (including the
	// adapter tests). Process tabs require the live Sokol window in any case.
	if context.user_data != unsafe { nil } && sapp.isvalid() {
		mut app := unsafe { &BrowserApp(context.user_data) }
		app.start_process_tabs()
	}
	$if macos {
		// A joining tab ends its accessory launch in prepare_tab_window. If it
		// did not join (or no window exists), it becomes a regular app here.
		browserwindow.finish_tab_process_launch()
	}
}

fn cleanup_native_browser_context(user_data voidptr) {
	mut context := unsafe { &gg.Context(user_data) }
	if !context.has_started {
		return
	}
	$if macos {
		browserwindow.remove_history_swipe()
		finish_browser_window_state()
	}
	if context.config.cleanup_fn != unsafe { nil } {
		context.config.cleanup_fn(context.user_data)
	}
	context.has_started = false
}
